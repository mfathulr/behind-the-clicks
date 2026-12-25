-- mart_executive_kpi.sql
-- Layer: Marts
-- Grain: One row per date (session_date)
-- Source: {gcp_project_id}.{intermediate_dataset}.int_sessions, int_transactions
-- Target: {gcp_project_id}.{marts_dataset}.mart_executive_kpi

CREATE OR REPLACE TABLE `{gcp_project_id}.{marts_dataset}.mart_executive_kpi`
PARTITION BY report_date AS

WITH daily_sessions AS (
  SELECT
    session_date AS report_date,
    COUNT(DISTINCT user_pseudo_id) AS total_users,
    COUNT(DISTINCT IF(is_new_user_session, user_pseudo_id, NULL)) AS new_users,
    COUNT(DISTINCT IF(NOT is_new_user_session, user_pseudo_id, NULL)) AS returning_users,
    COUNT(*) AS sessions,
    COUNTIF(is_engaged_session) AS engaged_sessions,
    SUM(event_count) AS total_events,
    COUNT(DISTINCT IF(has_view_item, user_pseudo_id, NULL)) AS product_view_users,
    COUNT(DISTINCT IF(has_add_to_cart, user_pseudo_id, NULL)) AS add_to_cart_users,
    COUNT(DISTINCT IF(has_begin_checkout, user_pseudo_id, NULL)) AS checkout_users,
    COUNT(DISTINCT IF(has_purchase, user_pseudo_id, NULL)) AS purchasers,
    COUNTIF(has_purchase) AS purchase_sessions
  FROM `{gcp_project_id}.{intermediate_dataset}.int_sessions`
  GROUP BY report_date
),
daily_tx AS (
  SELECT
    transaction_date AS report_date,
    COUNT(*) AS deduplicated_transactions,
    COUNTIF(has_valid_transaction_id) AS valid_id_transactions,
    ROUND(SUM(purchase_revenue_usd), 2) AS purchase_revenue_usd,
    SUM(total_item_quantity) AS total_units_sold
  FROM `{gcp_project_id}.{intermediate_dataset}.int_transactions`
  GROUP BY report_date
)
SELECT
  s.report_date,
  s.total_users,
  s.new_users,
  s.returning_users,
  s.sessions,
  s.engaged_sessions,
  ROUND(SAFE_DIVIDE(s.engaged_sessions, s.sessions), 4) AS engagement_rate,
  ROUND(SAFE_DIVIDE(s.total_events, s.sessions), 2) AS events_per_session,
  s.product_view_users,
  s.add_to_cart_users,
  s.checkout_users,
  s.purchasers,
  s.purchase_sessions,
  IFNULL(t.deduplicated_transactions, 0) AS deduplicated_transactions,
  IFNULL(t.valid_id_transactions, 0) AS valid_id_transactions,
  IFNULL(t.purchase_revenue_usd, 0.0) AS purchase_revenue_usd,
  IFNULL(t.total_units_sold, 0) AS total_units_sold,
  ROUND(SAFE_DIVIDE(IFNULL(t.purchase_revenue_usd, 0.0), NULLIF(t.deduplicated_transactions, 0)), 2) AS avg_order_value_usd,
  ROUND(SAFE_DIVIDE(s.purchasers, s.total_users), 4) AS user_conversion_rate,
  ROUND(SAFE_DIVIDE(s.purchase_sessions, s.sessions), 4) AS session_conversion_rate
FROM daily_sessions s
LEFT JOIN daily_tx t
  ON s.report_date = t.report_date;
