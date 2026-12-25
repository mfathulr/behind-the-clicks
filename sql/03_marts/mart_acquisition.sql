-- mart_acquisition.sql
-- Layer: Marts
-- Grain: session_date x traffic_channel x traffic_source_clean x traffic_medium_clean x device_category
-- Source: {gcp_project_id}.{intermediate_dataset}.int_sessions, int_transactions
-- Target: {gcp_project_id}.{marts_dataset}.mart_acquisition

CREATE OR REPLACE TABLE `{gcp_project_id}.{marts_dataset}.mart_acquisition`
PARTITION BY report_date
CLUSTER BY traffic_channel, device_category AS

WITH session_agg AS (
  SELECT
    session_date AS report_date,
    traffic_channel,
    traffic_source_clean,
    traffic_medium_clean,
    device_category,
    COUNT(DISTINCT user_pseudo_id) AS users,
    COUNT(DISTINCT IF(is_new_user_session, user_pseudo_id, NULL)) AS new_users,
    COUNT(DISTINCT IF(NOT is_new_user_session, user_pseudo_id, NULL)) AS returning_users,
    COUNT(*) AS sessions,
    COUNTIF(is_engaged_session) AS engaged_sessions,
    COUNT(DISTINCT IF(has_purchase, user_pseudo_id, NULL)) AS purchasers,
    COUNTIF(has_purchase) AS purchase_sessions
  FROM `{gcp_project_id}.{intermediate_dataset}.int_sessions`
  GROUP BY report_date, traffic_channel, traffic_source_clean, traffic_medium_clean, device_category
),
tx_agg AS (
  SELECT
    transaction_date AS report_date,
    traffic_channel,
    traffic_source_clean,
    traffic_medium_clean,
    device_category,
    COUNT(*) AS deduplicated_transactions,
    ROUND(SUM(purchase_revenue_usd), 2) AS purchase_revenue_usd
  FROM `{gcp_project_id}.{intermediate_dataset}.int_transactions`
  GROUP BY report_date, traffic_channel, traffic_source_clean, traffic_medium_clean, device_category
)
SELECT
  s.report_date,
  s.traffic_channel,
  s.traffic_source_clean,
  s.traffic_medium_clean,
  s.device_category,
  s.users,
  s.new_users,
  s.returning_users,
  s.sessions,
  s.engaged_sessions,
  ROUND(SAFE_DIVIDE(s.engaged_sessions, s.sessions), 4) AS engagement_rate,
  s.purchasers,
  s.purchase_sessions,
  IFNULL(t.deduplicated_transactions, 0) AS deduplicated_transactions,
  IFNULL(t.purchase_revenue_usd, 0.0) AS purchase_revenue_usd,
  ROUND(SAFE_DIVIDE(s.purchase_sessions, s.sessions), 4) AS session_conversion_rate
FROM session_agg s
LEFT JOIN tx_agg t
  ON s.report_date = t.report_date
  AND s.traffic_channel = t.traffic_channel
  AND s.traffic_source_clean = t.traffic_source_clean
  AND s.traffic_medium_clean = t.traffic_medium_clean
  AND s.device_category = t.device_category;
