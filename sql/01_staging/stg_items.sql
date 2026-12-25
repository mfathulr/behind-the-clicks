-- stg_items.sql
-- Layer: Staging
-- Grain: One row per event item (event x item_position)
-- Source: {source_project}.{source_dataset}.events_*
-- Target: {gcp_project_id}.{staging_dataset}.stg_items

CREATE OR REPLACE TABLE `{gcp_project_id}.{staging_dataset}.stg_items`
PARTITION BY event_date
CLUSTER BY event_name, item_id AS

SELECT
  PARSE_DATE('%Y%m%d', event_date) AS event_date,
  TIMESTAMP_MICROS(event_timestamp) AS event_timestamp,
  event_timestamp AS event_timestamp_micros,
  event_name,
  user_pseudo_id,
  (SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'ga_session_id') AS ga_session_id,
  CONCAT(
    user_pseudo_id, '-',
    CAST((SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'ga_session_id') AS STRING)
  ) AS session_key,
  NULLIF(NULLIF(TRIM(ecommerce.transaction_id), ''), '(not set)') AS transaction_id,
  item_pos AS item_position,
  COALESCE(NULLIF(TRIM(item.item_id), ''), '(not set)') AS item_id,
  COALESCE(NULLIF(TRIM(item.item_name), ''), '(not set)') AS item_name,
  COALESCE(NULLIF(NULLIF(TRIM(item.item_brand), ''), '(not set)'), 'Unknown') AS item_brand,
  COALESCE(NULLIF(NULLIF(TRIM(item.item_category), ''), '(not set)'), 'Uncategorized') AS item_category,
  NULLIF(NULLIF(TRIM(item.item_variant), ''), '(not set)') AS item_variant,
  IFNULL(item.price_in_usd, 0.0) AS price_usd,
  IFNULL(item.quantity, 0) AS quantity,
  IFNULL(item.item_revenue_in_usd, 0.0) AS item_revenue_usd
FROM `{source_project}.{source_dataset}.events_*`,
  UNNEST(items) AS item WITH OFFSET AS item_pos;
