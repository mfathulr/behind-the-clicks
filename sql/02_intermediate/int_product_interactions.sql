-- int_product_interactions.sql
-- Layer: Intermediate
-- Grain: One row per user-session-product-event interaction
-- Source: {gcp_project_id}.{staging_dataset}.stg_items
-- Target: {gcp_project_id}.{intermediate_dataset}.int_product_interactions

CREATE OR REPLACE TABLE `{gcp_project_id}.{intermediate_dataset}.int_product_interactions`
PARTITION BY event_date
CLUSTER BY item_category, item_id, event_name AS

SELECT
  event_date,
  event_timestamp,
  event_name,
  user_pseudo_id,
  session_key,
  transaction_id,
  item_position,
  item_id,
  item_name,
  item_brand,
  item_category,
  item_variant,
  price_usd,
  quantity,
  item_revenue_usd
FROM `{gcp_project_id}.{staging_dataset}.stg_items`
WHERE event_name IN (
  'view_item',
  'select_item',
  'add_to_cart',
  'begin_checkout',
  'purchase'
);
