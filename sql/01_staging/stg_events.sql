-- stg_events.sql
-- Layer: Staging
-- Grain: One row per raw GA4 event (unique by event_id)
-- Source: {source_project}.{source_dataset}.events_*
-- Target: {gcp_project_id}.{staging_dataset}.stg_events

-- Note: Clustered (not date-partitioned) to stay compatible with BigQuery Sandbox 60-day partition expiration on 2020-2021 dates.
CREATE OR REPLACE TABLE `{gcp_project_id}.{staging_dataset}.stg_events`
CLUSTER BY event_date, event_name, user_pseudo_id AS

WITH base AS (
  SELECT
    PARSE_DATE('%Y%m%d', event_date) AS event_date,
    TIMESTAMP_MICROS(event_timestamp) AS event_timestamp,
    event_timestamp AS event_timestamp_micros,
    event_name,
    user_pseudo_id,
    (SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'ga_session_id') AS ga_session_id,
    (SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'ga_session_number') AS ga_session_number,
    (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'page_location') AS page_location,
    (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'page_title') AS page_title,
    (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'page_referrer') AS page_referrer,
    (SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'engagement_time_msec') AS engagement_time_msec,
    -- Phase 01 finding: session_engaged appears in both string_value and int_value
    COALESCE(
      (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'session_engaged'),
      CAST((SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'session_engaged') AS STRING)
    ) AS session_engaged_raw,
    COALESCE(NULLIF(TRIM(device.category), ''), 'unknown') AS device_category,
    COALESCE(NULLIF(TRIM(device.operating_system), ''), 'unknown') AS device_os,
    COALESCE(NULLIF(TRIM(device.web_info.browser), ''), 'unknown') AS device_browser,
    CASE
      WHEN geo.country IS NULL OR TRIM(geo.country) IN ('', '(not set)') THEN 'Unknown'
      ELSE TRIM(geo.country)
    END AS geo_country,
    CASE
      WHEN geo.region IS NULL OR TRIM(geo.region) IN ('', '(not set)') THEN 'Unknown'
      ELSE TRIM(geo.region)
    END AS geo_region,
    traffic_source.source AS traffic_source_raw,
    traffic_source.medium AS traffic_medium_raw,
    traffic_source.name AS traffic_campaign_raw,
    NULLIF(NULLIF(TRIM(ecommerce.transaction_id), ''), '(not set)') AS transaction_id,
    ecommerce.purchase_revenue_in_usd AS purchase_revenue_usd,
    ecommerce.total_item_quantity AS total_item_quantity,
    ARRAY_LENGTH(items) AS item_count
  FROM `{source_project}.{source_dataset}.events_*`
),
cleaned AS (
  SELECT
    *,
    CONCAT(user_pseudo_id, '-', CAST(ga_session_id AS STRING)) AS session_key,
    (session_engaged_raw = '1') AS is_session_engaged,
    CASE
      WHEN traffic_source_raw IS NULL
        OR TRIM(traffic_source_raw) IN ('', '(not set)', '<Other>', '(data deleted)')
      THEN 'Unattributed / Obfuscated'
      ELSE TRIM(traffic_source_raw)
    END AS traffic_source_clean,
    CASE
      WHEN traffic_medium_raw IS NULL
        OR TRIM(traffic_medium_raw) IN ('', '(not set)', '<Other>', '(data deleted)')
      THEN 'Unattributed / Obfuscated'
      ELSE TRIM(traffic_medium_raw)
    END AS traffic_medium_clean
  FROM base
)
SELECT
  CONCAT(
    CAST(event_date AS STRING), '-',
    user_pseudo_id, '-',
    CAST(event_timestamp_micros AS STRING), '-',
    event_name, '-',
    CAST(ROW_NUMBER() OVER (
      PARTITION BY event_date, user_pseudo_id, event_timestamp_micros, event_name
      ORDER BY ga_session_id, page_location, transaction_id
    ) AS STRING)
  ) AS event_id,
  event_date,
  event_timestamp,
  event_timestamp_micros,
  event_name,
  user_pseudo_id,
  ga_session_id,
  ga_session_number,
  session_key,
  page_location,
  page_title,
  page_referrer,
  IFNULL(engagement_time_msec, 0) AS engagement_time_msec,
  is_session_engaged,
  device_category,
  device_os,
  device_browser,
  geo_country,
  geo_region,
  traffic_source_raw,
  traffic_medium_raw,
  traffic_campaign_raw,
  traffic_source_clean,
  traffic_medium_clean,
  CASE
    WHEN traffic_source_clean = 'Unattributed / Obfuscated'
      AND traffic_medium_clean = 'Unattributed / Obfuscated' THEN 'Unattributed / Obfuscated'
    WHEN LOWER(traffic_medium_clean) = 'organic' THEN 'Organic Search'
    WHEN LOWER(traffic_medium_clean) IN ('cpc', 'ppc', 'paidsearch') THEN 'Paid Search'
    WHEN LOWER(traffic_source_clean) = '(direct)'
      AND LOWER(traffic_medium_clean) IN ('(none)', 'unattributed / obfuscated') THEN 'Direct'
    WHEN LOWER(traffic_medium_clean) = 'referral' THEN 'Referral'
    WHEN LOWER(traffic_medium_clean) = 'email' THEN 'Email'
    WHEN LOWER(traffic_medium_clean) IN ('social', 'social-network', 'social-media') THEN 'Social'
    WHEN LOWER(traffic_medium_clean) IN ('cpm', 'display', 'banner') THEN 'Display'
    ELSE 'Other'
  END AS traffic_channel,
  transaction_id,
  purchase_revenue_usd,
  total_item_quantity,
  item_count
FROM cleaned;
