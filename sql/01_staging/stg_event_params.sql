-- stg_event_params.sql
-- Layer: Staging
-- Grain: One row per event parameter (event x param_key) for core analytical parameters
-- Source: {source_project}.{source_dataset}.events_*
-- Target: {gcp_project_id}.{staging_dataset}.stg_event_params

CREATE OR REPLACE TABLE `{gcp_project_id}.{staging_dataset}.stg_event_params`
PARTITION BY event_date
CLUSTER BY param_key, event_name AS

SELECT
  PARSE_DATE('%Y%m%d', event_date) AS event_date,
  TIMESTAMP_MICROS(event_timestamp) AS event_timestamp,
  event_name,
  user_pseudo_id,
  (SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'ga_session_id') AS ga_session_id,
  ep.key AS param_key,
  ep.value.string_value AS param_value_string,
  ep.value.int_value AS param_value_int,
  ep.value.float_value AS param_value_float,
  ep.value.double_value AS param_value_double,
  COALESCE(
    ep.value.string_value,
    CAST(ep.value.int_value AS STRING),
    CAST(ep.value.float_value AS STRING),
    CAST(ep.value.double_value AS STRING)
  ) AS param_value_coalesced
FROM `{source_project}.{source_dataset}.events_*`,
  UNNEST(event_params) AS ep
WHERE ep.key IN (
  'ga_session_id',
  'ga_session_number',
  'page_location',
  'page_title',
  'page_referrer',
  'session_engaged',
  'engagement_time_msec',
  'search_term',
  'currency',
  'value',
  'tax',
  'transaction_id',
  'payment_type',
  'shipping_tier',
  'coupon',
  'promotion_name',
  'percent_scrolled'
);
