-- 02_event_inventory.sql
-- Purpose: Profile all distinct event_name values, event counts, user reach, and event share.
-- Source: {source_project}.{source_dataset}.events_*

WITH event_counts AS (
  SELECT
    event_name,
    COUNT(*) AS event_count,
    COUNT(DISTINCT user_pseudo_id) AS distinct_users
  FROM `{source_project}.{source_dataset}.events_*`
  GROUP BY event_name
)
SELECT
  event_name,
  event_count,
  distinct_users,
  ROUND(100.0 * event_count / SUM(event_count) OVER (), 2) AS pct_of_events
FROM event_counts
ORDER BY event_count DESC;
