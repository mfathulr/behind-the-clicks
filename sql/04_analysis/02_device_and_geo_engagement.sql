-- 02_device_and_geo_engagement.sql
-- Purpose: Compare engagement and conversion performance across devices and top geographies.
-- Source: {gcp_project_id}.{intermediate_dataset}.int_sessions, int_transactions

WITH device_sessions AS (
  SELECT
    'device' AS segment_type,
    device_category AS segment_value,
    COUNT(DISTINCT user_pseudo_id) AS users,
    COUNT(*) AS sessions,
    COUNTIF(is_engaged_session) AS engaged_sessions,
    SUM(event_count) AS total_events,
    SUM(page_view_count) AS total_page_views,
    COUNT(DISTINCT IF(has_purchase, user_pseudo_id, NULL)) AS purchasers,
    COUNTIF(has_purchase) AS purchase_sessions
  FROM `{gcp_project_id}.{intermediate_dataset}.int_sessions`
  GROUP BY device_category
),
device_tx AS (
  SELECT
    device_category AS segment_value,
    COUNT(*) AS transactions,
    ROUND(SUM(purchase_revenue_usd), 2) AS revenue_usd
  FROM `{gcp_project_id}.{intermediate_dataset}.int_transactions`
  GROUP BY device_category
),
geo_sessions AS (
  SELECT
    'country' AS segment_type,
    geo_country AS segment_value,
    COUNT(DISTINCT user_pseudo_id) AS users,
    COUNT(*) AS sessions,
    COUNTIF(is_engaged_session) AS engaged_sessions,
    SUM(event_count) AS total_events,
    SUM(page_view_count) AS total_page_views,
    COUNT(DISTINCT IF(has_purchase, user_pseudo_id, NULL)) AS purchasers,
    COUNTIF(has_purchase) AS purchase_sessions
  FROM `{gcp_project_id}.{intermediate_dataset}.int_sessions`
  GROUP BY geo_country
  ORDER BY sessions DESC
  LIMIT 10
),
geo_tx AS (
  SELECT
    geo_country AS segment_value,
    COUNT(*) AS transactions,
    ROUND(SUM(purchase_revenue_usd), 2) AS revenue_usd
  FROM `{gcp_project_id}.{intermediate_dataset}.int_transactions`
  GROUP BY geo_country
)
SELECT
  d.segment_type,
  d.segment_value,
  d.users,
  d.sessions,
  ROUND(100.0 * SAFE_DIVIDE(d.engaged_sessions, d.sessions), 2) AS engagement_rate_pct,
  ROUND(SAFE_DIVIDE(d.total_events, d.sessions), 2) AS events_per_session,
  d.purchasers,
  ROUND(100.0 * SAFE_DIVIDE(d.purchase_sessions, d.sessions), 2) AS session_conv_rate_pct,
  IFNULL(t.transactions, 0) AS transactions,
  IFNULL(t.revenue_usd, 0.0) AS revenue_usd
FROM device_sessions d
LEFT JOIN device_tx t ON d.segment_value = t.segment_value

UNION ALL

SELECT
  g.segment_type,
  g.segment_value,
  g.users,
  g.sessions,
  ROUND(100.0 * SAFE_DIVIDE(g.engaged_sessions, g.sessions), 2) AS engagement_rate_pct,
  ROUND(SAFE_DIVIDE(g.total_events, g.sessions), 2) AS events_per_session,
  g.purchasers,
  ROUND(100.0 * SAFE_DIVIDE(g.purchase_sessions, g.sessions), 2) AS session_conv_rate_pct,
  IFNULL(t.transactions, 0) AS transactions,
  IFNULL(t.revenue_usd, 0.0) AS revenue_usd
FROM geo_sessions g
LEFT JOIN geo_tx t ON g.segment_value = t.segment_value
ORDER BY segment_type, sessions DESC;
