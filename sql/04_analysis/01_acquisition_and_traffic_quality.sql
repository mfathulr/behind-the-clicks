-- 01_acquisition_and_traffic_quality.sql
-- Purpose: Evaluate acquisition volume, engagement quality, and revenue by traffic channel.
-- Source: {gcp_project_id}.{intermediate_dataset}.int_sessions, int_transactions

WITH channel_sessions AS (
  SELECT
    traffic_channel,
    COUNT(DISTINCT user_pseudo_id) AS users,
    COUNT(DISTINCT IF(is_new_user_session, user_pseudo_id, NULL)) AS new_users,
    COUNT(*) AS sessions,
    COUNTIF(is_engaged_session) AS engaged_sessions,
    COUNT(DISTINCT IF(has_purchase, user_pseudo_id, NULL)) AS purchasers,
    COUNTIF(has_purchase) AS purchase_sessions
  FROM `{gcp_project_id}.{intermediate_dataset}.int_sessions`
  GROUP BY traffic_channel
),
channel_tx AS (
  SELECT
    traffic_channel,
    COUNT(*) AS deduplicated_transactions,
    ROUND(SUM(purchase_revenue_usd), 2) AS revenue_usd
  FROM `{gcp_project_id}.{intermediate_dataset}.int_transactions`
  GROUP BY traffic_channel
)
SELECT
  s.traffic_channel,
  s.users,
  s.new_users,
  s.sessions,
  ROUND(100.0 * SAFE_DIVIDE(s.engaged_sessions, s.sessions), 2) AS engagement_rate_pct,
  s.purchasers,
  ROUND(100.0 * SAFE_DIVIDE(s.purchasers, s.users), 2) AS user_conv_rate_pct,
  ROUND(100.0 * SAFE_DIVIDE(s.purchase_sessions, s.sessions), 2) AS session_conv_rate_pct,
  IFNULL(t.deduplicated_transactions, 0) AS transactions,
  IFNULL(t.revenue_usd, 0.0) AS revenue_usd,
  ROUND(SAFE_DIVIDE(IFNULL(t.revenue_usd, 0.0), s.sessions), 2) AS revenue_per_session_usd
FROM channel_sessions s
LEFT JOIN channel_tx t
  ON s.traffic_channel = t.traffic_channel
ORDER BY s.sessions DESC;
