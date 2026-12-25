-- 05_data_quality_checks.sql
-- Purpose: Quantify NULL/placeholder rates for key session, device, geo, and traffic dimensions.
-- Source: {source_project}.{source_dataset}.events_*

SELECT
  COUNT(*) AS total_events,
  COUNTIF(
    (SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'ga_session_id') IS NULL
  ) AS missing_ga_session_id,
  COUNTIF(device.category IS NULL OR device.category = '') AS missing_device_category,
  COUNTIF(geo.country IS NULL OR geo.country IN ('', '(not set)')) AS missing_or_not_set_country,
  COUNTIF(traffic_source.source IS NULL OR traffic_source.source IN ('', '(not set)', '<Other>', '(data deleted)')) AS placeholder_traffic_source,
  COUNTIF(traffic_source.medium IS NULL OR traffic_source.medium IN ('', '(not set)', '<Other>', '(data deleted)')) AS placeholder_traffic_medium,
  COUNTIF(event_timestamp IS NULL OR event_timestamp <= 0) AS invalid_event_timestamp
FROM `{source_project}.{source_dataset}.events_*`;
