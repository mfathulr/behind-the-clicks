-- int_transactions.sql
-- Layer: Intermediate
-- Grain: One row per deduplicated transaction (unique by transaction_key)
-- Note: Phase 01 profiling found 5,692 raw purchase events = 4,786 with valid transaction_id
--       (4,451 distinct valid IDs, 335 duplicates) + 906 missing/placeholder transaction_id events.
--       Valid transaction_ids are deduplicated keeping earliest event_timestamp_micros.
--       Missing-ID purchases are preserved with has_valid_transaction_id = FALSE for transparent reconciliation.
-- Source: {gcp_project_id}.{staging_dataset}.stg_events
-- Target: {gcp_project_id}.{intermediate_dataset}.int_transactions

CREATE OR REPLACE TABLE `{gcp_project_id}.{intermediate_dataset}.int_transactions`
PARTITION BY transaction_date
CLUSTER BY has_valid_transaction_id, user_pseudo_id AS

WITH raw_purchases AS (
  SELECT
    event_id,
    event_date AS transaction_date,
    event_timestamp AS transaction_ts,
    event_timestamp_micros,
    user_pseudo_id,
    session_key,
    device_category,
    geo_country,
    traffic_channel,
    traffic_source_clean,
    traffic_medium_clean,
    transaction_id,
    (transaction_id IS NOT NULL) AS has_valid_transaction_id,
    COALESCE(
      transaction_id,
      CONCAT('MISSING_ID_', event_id)
    ) AS transaction_key,
    IFNULL(purchase_revenue_usd, 0.0) AS purchase_revenue_usd,
    IFNULL(total_item_quantity, 0) AS total_item_quantity,
    item_count
  FROM `{gcp_project_id}.{staging_dataset}.stg_events`
  WHERE event_name = 'purchase'
),
ranked AS (
  SELECT
    *,
    COUNT(*) OVER (PARTITION BY transaction_key) AS duplicate_event_count,
    ROW_NUMBER() OVER (
      PARTITION BY transaction_key
      ORDER BY event_timestamp_micros ASC, event_id ASC
    ) AS rn
  FROM raw_purchases
)
SELECT
  transaction_key,
  transaction_id,
  has_valid_transaction_id,
  transaction_date,
  transaction_ts,
  user_pseudo_id,
  session_key,
  device_category,
  geo_country,
  traffic_channel,
  traffic_source_clean,
  traffic_medium_clean,
  purchase_revenue_usd,
  total_item_quantity,
  item_count,
  duplicate_event_count
FROM ranked
WHERE rn = 1;
