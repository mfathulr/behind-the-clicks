-- 06_product_and_time_to_purchase.sql
-- Purpose: Top 10 product categories by revenue and view-to-cart interaction efficiency.
-- Source: {gcp_project_id}.{marts_dataset}.mart_product

SELECT
  item_category,
  SUM(view_item_events) AS view_item_events,
  SUM(add_to_cart_events) AS add_to_cart_events,
  SUM(purchase_events) AS purchase_events,
  SUM(units_purchased) AS units_purchased,
  ROUND(SUM(item_revenue_usd), 2) AS item_revenue_usd,
  ROUND(100.0 * SAFE_DIVIDE(SUM(add_to_cart_events), NULLIF(SUM(view_item_events), 0)), 2) AS cart_to_view_event_pct
FROM `{gcp_project_id}.{marts_dataset}.mart_product`
GROUP BY item_category
ORDER BY item_revenue_usd DESC
LIMIT 12;
