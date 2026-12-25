-- mart_product.sql
-- Layer: Marts
-- Grain: event_date x item_id x item_name x item_category x item_brand
-- Source: {gcp_project_id}.{intermediate_dataset}.int_product_interactions
-- Target: {gcp_project_id}.{marts_dataset}.mart_product

CREATE OR REPLACE TABLE `{gcp_project_id}.{marts_dataset}.mart_product`
PARTITION BY report_date
CLUSTER BY item_category, item_id AS

SELECT
  event_date AS report_date,
  item_id,
  item_name,
  item_category,
  item_brand,
  COUNTIF(event_name = 'view_item') AS view_item_events,
  COUNT(DISTINCT IF(event_name = 'view_item', user_pseudo_id, NULL)) AS view_item_users,
  COUNTIF(event_name = 'add_to_cart') AS add_to_cart_events,
  COUNT(DISTINCT IF(event_name = 'add_to_cart', user_pseudo_id, NULL)) AS add_to_cart_users,
  COUNTIF(event_name = 'begin_checkout') AS begin_checkout_events,
  COUNTIF(event_name = 'purchase') AS purchase_events,
  COUNT(DISTINCT IF(event_name = 'purchase', user_pseudo_id, NULL)) AS purchase_users,
  SUM(IF(event_name = 'purchase', quantity, 0)) AS units_purchased,
  ROUND(SUM(IF(event_name = 'purchase', item_revenue_usd, 0.0)), 2) AS item_revenue_usd,
  ROUND(SAFE_DIVIDE(
    COUNT(DISTINCT IF(event_name = 'add_to_cart', user_pseudo_id, NULL)),
    NULLIF(COUNT(DISTINCT IF(event_name = 'view_item', user_pseudo_id, NULL)), 0)
  ), 4) AS view_to_cart_user_rate
FROM `{gcp_project_id}.{intermediate_dataset}.int_product_interactions`
GROUP BY report_date, item_id, item_name, item_category, item_brand;
