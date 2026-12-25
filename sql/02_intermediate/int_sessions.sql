-- int_sessions.sql
-- Layer: Intermediate
-- Grain: One row per session (unique by session_key = user_pseudo_id + ga_session_id)
-- Source: {gcp_project_id}.{staging_dataset}.stg_events
-- Target: {gcp_project_id}.{intermediate_dataset}.int_sessions

CREATE OR REPLACE TABLE `{gcp_project_id}.{intermediate_dataset}.int_sessions`
PARTITION BY session_date
CLUSTER BY device_category, traffic_channel, user_pseudo_id AS

SELECT
  session_key,
  user_pseudo_id,
  ga_session_id,
  MIN(ga_session_number) AS ga_session_number,
  DATE(MIN(event_timestamp)) AS session_date,
  MIN(event_timestamp) AS session_start_ts,
  MAX(event_timestamp) AS session_end_ts,
  TIMESTAMP_DIFF(MAX(event_timestamp), MIN(event_timestamp), SECOND) AS session_duration_sec,
  COUNT(*) AS event_count,
  COUNTIF(event_name = 'page_view') AS page_view_count,
  SUM(engagement_time_msec) AS total_engagement_time_msec,
  LOGICAL_OR(is_session_engaged) AS is_engaged_session,
  (MIN(ga_session_number) = 1 OR LOGICAL_OR(event_name = 'first_visit')) AS is_new_user_session,

  -- First-touch session attributes
  ARRAY_AGG(device_category ORDER BY event_timestamp_micros ASC LIMIT 1)[OFFSET(0)] AS device_category,
  ARRAY_AGG(device_os ORDER BY event_timestamp_micros ASC LIMIT 1)[OFFSET(0)] AS device_os,
  ARRAY_AGG(geo_country ORDER BY event_timestamp_micros ASC LIMIT 1)[OFFSET(0)] AS geo_country,
  ARRAY_AGG(traffic_channel ORDER BY event_timestamp_micros ASC LIMIT 1)[OFFSET(0)] AS traffic_channel,
  ARRAY_AGG(traffic_source_clean ORDER BY event_timestamp_micros ASC LIMIT 1)[OFFSET(0)] AS traffic_source_clean,
  ARRAY_AGG(traffic_medium_clean ORDER BY event_timestamp_micros ASC LIMIT 1)[OFFSET(0)] AS traffic_medium_clean,
  ARRAY_AGG(page_location IGNORE NULLS ORDER BY event_timestamp_micros ASC LIMIT 1)[SAFE_OFFSET(0)] AS landing_page,

  -- Open funnel stage flags within session
  LOGICAL_OR(event_name = 'session_start') AS has_session_start,
  LOGICAL_OR(event_name = 'view_item') AS has_view_item,
  LOGICAL_OR(event_name = 'add_to_cart') AS has_add_to_cart,
  LOGICAL_OR(event_name = 'begin_checkout') AS has_begin_checkout,
  LOGICAL_OR(event_name = 'purchase') AS has_purchase,

  -- Earliest timestamp per funnel stage (for sequential funnel evaluation)
  MIN(IF(event_name = 'view_item', event_timestamp_micros, NULL)) AS first_view_item_micros,
  MIN(IF(event_name = 'add_to_cart', event_timestamp_micros, NULL)) AS first_add_to_cart_micros,
  MIN(IF(event_name = 'begin_checkout', event_timestamp_micros, NULL)) AS first_begin_checkout_micros,
  MIN(IF(event_name = 'purchase', event_timestamp_micros, NULL)) AS first_purchase_micros,

  COUNTIF(event_name = 'purchase') AS raw_purchase_events,
  ROUND(SUM(IF(event_name = 'purchase', IFNULL(purchase_revenue_usd, 0), 0)), 2) AS raw_session_revenue_usd
FROM `{gcp_project_id}.{staging_dataset}.stg_events`
GROUP BY session_key, user_pseudo_id, ga_session_id;
