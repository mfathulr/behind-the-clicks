-- int_user_journey.sql
-- Layer: Intermediate
-- Grain: One row per user-session-event for core navigation and funnel events
-- Source: {gcp_project_id}.{staging_dataset}.stg_events
-- Target: {gcp_project_id}.{intermediate_dataset}.int_user_journey

CREATE OR REPLACE TABLE `{gcp_project_id}.{intermediate_dataset}.int_user_journey`
PARTITION BY event_date
CLUSTER BY session_key, event_name AS

WITH journey_events AS (
  SELECT
    event_id,
    event_date,
    event_timestamp,
    event_timestamp_micros,
    user_pseudo_id,
    session_key,
    event_name,
    page_location,
    page_title,
    device_category,
    traffic_channel
  FROM `{gcp_project_id}.{staging_dataset}.stg_events`
  WHERE event_name IN (
    'session_start',
    'page_view',
    'view_item',
    'add_to_cart',
    'begin_checkout',
    'add_shipping_info',
    'add_payment_info',
    'purchase'
  )
)
SELECT
  event_id,
  event_date,
  event_timestamp,
  event_timestamp_micros,
  user_pseudo_id,
  session_key,
  event_name,
  page_location,
  page_title,
  device_category,
  traffic_channel,
  ROW_NUMBER() OVER (
    PARTITION BY session_key
    ORDER BY event_timestamp_micros ASC, event_id ASC
  ) AS event_seq_in_session,
  LAG(event_name) OVER (
    PARTITION BY session_key
    ORDER BY event_timestamp_micros ASC, event_id ASC
  ) AS prev_event_name,
  LEAD(event_name) OVER (
    PARTITION BY session_key
    ORDER BY event_timestamp_micros ASC, event_id ASC
  ) AS next_event_name,
  TIMESTAMP_DIFF(
    event_timestamp,
    FIRST_VALUE(event_timestamp) OVER (
      PARTITION BY session_key
      ORDER BY event_timestamp_micros ASC, event_id ASC
    ),
    SECOND
  ) AS seconds_since_session_start,
  TIMESTAMP_DIFF(
    event_timestamp,
    LAG(event_timestamp) OVER (
      PARTITION BY session_key
      ORDER BY event_timestamp_micros ASC, event_id ASC
    ),
    SECOND
  ) AS seconds_since_prev_event
FROM journey_events;
