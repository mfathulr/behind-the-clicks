-- mart_engagement.sql
-- Layer: Marts
-- Grain: session_date x device_category x geo_country x user_type
-- Source: {gcp_project_id}.{intermediate_dataset}.int_sessions
-- Target: {gcp_project_id}.{marts_dataset}.mart_engagement

CREATE OR REPLACE TABLE `{gcp_project_id}.{marts_dataset}.mart_engagement`
PARTITION BY report_date
CLUSTER BY device_category, geo_country, user_type AS

SELECT
  session_date AS report_date,
  device_category,
  geo_country,
  IF(is_new_user_session, 'New', 'Returning') AS user_type,
  COUNT(DISTINCT user_pseudo_id) AS users,
  COUNT(*) AS sessions,
  COUNTIF(is_engaged_session) AS engaged_sessions,
  ROUND(SAFE_DIVIDE(COUNTIF(is_engaged_session), COUNT(*)), 4) AS engagement_rate,
  SUM(event_count) AS total_events,
  SUM(page_view_count) AS total_page_views,
  ROUND(SUM(total_engagement_time_msec) / 1000.0, 2) AS total_engagement_time_sec,
  ROUND(SAFE_DIVIDE(SUM(event_count), COUNT(*)), 2) AS events_per_session,
  ROUND(SAFE_DIVIDE(SUM(page_view_count), COUNT(*)), 2) AS page_views_per_session,
  COUNT(DISTINCT IF(has_purchase, user_pseudo_id, NULL)) AS purchasers,
  COUNTIF(has_purchase) AS purchase_sessions
FROM `{gcp_project_id}.{intermediate_dataset}.int_sessions`
GROUP BY report_date, device_category, geo_country, user_type;
