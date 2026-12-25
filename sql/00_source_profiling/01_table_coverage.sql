-- 01_table_coverage.sql
-- Purpose: Inspect table coverage, date range, total event volume, and user identifier completeness.
-- Source: {source_project}.{source_dataset}.events_*

SELECT
  COUNT(DISTINCT _TABLE_SUFFIX) AS table_days,
  MIN(event_date) AS min_event_date,
  MAX(event_date) AS max_event_date,
  COUNT(*) AS total_events,
  COUNT(DISTINCT user_pseudo_id) AS distinct_user_pseudo_ids,
  COUNTIF(user_pseudo_id IS NULL) AS null_user_pseudo_id_events,
  COUNTIF(user_id IS NOT NULL) AS non_null_user_id_events,
  SAFE_DIVIDE(COUNTIF(user_id IS NOT NULL), COUNT(*)) AS user_id_coverage_rate
FROM `{source_project}.{source_dataset}.events_*`;
