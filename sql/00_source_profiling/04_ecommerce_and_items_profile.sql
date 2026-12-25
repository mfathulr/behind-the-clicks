-- 04_ecommerce_and_items_profile.sql
-- Purpose: Audit purchase transactions, revenue fields, duplicate transaction_ids, and items array coverage.
-- Source: {source_project}.{source_dataset}.events_*

WITH funnel_events AS (
  SELECT
    event_name,
    user_pseudo_id,
    ecommerce.transaction_id AS transaction_id,
    ecommerce.purchase_revenue AS purchase_revenue,
    ecommerce.purchase_revenue_in_usd AS purchase_revenue_in_usd,
    ecommerce.total_item_quantity AS total_item_quantity,
    ARRAY_LENGTH(items) AS item_array_len
  FROM `{source_project}.{source_dataset}.events_*`
  WHERE event_name IN (
    'session_start',
    'view_item',
    'add_to_cart',
    'begin_checkout',
    'purchase'
  )
)
SELECT
  event_name,
  COUNT(*) AS total_events,
  COUNT(DISTINCT user_pseudo_id) AS distinct_users,
  COUNTIF(item_array_len > 0) AS events_with_items,
  COUNTIF(transaction_id IS NOT NULL AND transaction_id != '' AND transaction_id != '(not set)') AS valid_transaction_id_events,
  COUNT(DISTINCT IF(transaction_id IS NOT NULL AND transaction_id != '' AND transaction_id != '(not set)', transaction_id, NULL)) AS distinct_valid_transactions,
  COUNTIF(purchase_revenue_in_usd IS NOT NULL) AS events_with_usd_revenue,
  ROUND(SUM(IFNULL(purchase_revenue_in_usd, 0)), 2) AS total_usd_revenue
FROM funnel_events
GROUP BY event_name
ORDER BY total_events DESC;
