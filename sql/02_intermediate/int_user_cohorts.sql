-- int_user_cohorts.sql
-- Layer: Intermediate
-- Grain: One row per distinct user_pseudo_id
-- Source: {gcp_project_id}.{intermediate_dataset}.int_sessions, int_transactions
-- Target: {gcp_project_id}.{intermediate_dataset}.int_user_cohorts

CREATE OR REPLACE TABLE `{gcp_project_id}.{intermediate_dataset}.int_user_cohorts`
CLUSTER BY cohort_week, is_purchaser, first_device_category AS

WITH user_sessions AS (
  SELECT
    user_pseudo_id,
    MIN(session_date) AS first_seen_date,
    MAX(session_date) AS last_seen_date,
    DATE_TRUNC(MIN(session_date), WEEK(MONDAY)) AS cohort_week,
    DATE_TRUNC(MIN(session_date), MONTH) AS cohort_month,
    COUNT(*) AS total_sessions,
    COUNTIF(is_engaged_session) AS engaged_sessions,
    COUNT(DISTINCT session_date) AS total_active_days,
    SUM(event_count) AS total_events,
    SUM(page_view_count) AS total_page_views,
    SUM(total_engagement_time_msec) AS total_engagement_time_msec,
    MIN(session_start_ts) AS first_session_ts,
    ARRAY_AGG(device_category ORDER BY session_start_ts ASC LIMIT 1)[OFFSET(0)] AS first_device_category,
    ARRAY_AGG(geo_country ORDER BY session_start_ts ASC LIMIT 1)[OFFSET(0)] AS first_country,
    ARRAY_AGG(traffic_channel ORDER BY session_start_ts ASC LIMIT 1)[OFFSET(0)] AS first_traffic_channel,
    LOGICAL_OR(has_view_item) AS ever_viewed_item,
    LOGICAL_OR(has_add_to_cart) AS ever_added_to_cart,
    LOGICAL_OR(has_begin_checkout) AS ever_began_checkout,
    LOGICAL_OR(has_purchase) AS ever_purchased
  FROM `{gcp_project_id}.{intermediate_dataset}.int_sessions`
  GROUP BY user_pseudo_id
),
user_tx AS (
  SELECT
    user_pseudo_id,
    COUNT(*) AS deduplicated_transactions,
    COUNTIF(has_valid_transaction_id) AS valid_id_transactions,
    ROUND(SUM(purchase_revenue_usd), 2) AS total_revenue_usd,
    MIN(transaction_ts) AS first_purchase_ts,
    MAX(transaction_ts) AS last_purchase_ts
  FROM `{gcp_project_id}.{intermediate_dataset}.int_transactions`
  GROUP BY user_pseudo_id
)
SELECT
  u.user_pseudo_id,
  u.first_seen_date,
  u.last_seen_date,
  u.cohort_week,
  u.cohort_month,
  u.first_device_category,
  u.first_country,
  u.first_traffic_channel,
  u.total_sessions,
  u.engaged_sessions,
  u.total_active_days,
  u.total_events,
  u.total_page_views,
  u.total_engagement_time_msec,
  (u.total_sessions > 1 OR u.total_active_days > 1) AS is_returning_user,
  u.ever_viewed_item,
  u.ever_added_to_cart,
  u.ever_began_checkout,
  (IFNULL(t.deduplicated_transactions, 0) > 0) AS is_purchaser,
  IFNULL(t.deduplicated_transactions, 0) AS deduplicated_transactions,
  IFNULL(t.valid_id_transactions, 0) AS valid_id_transactions,
  IFNULL(t.total_revenue_usd, 0.0) AS total_revenue_usd,
  t.first_purchase_ts,
  t.last_purchase_ts,
  TIMESTAMP_DIFF(t.first_purchase_ts, u.first_session_ts, HOUR) AS hours_to_first_purchase,
  (IFNULL(t.deduplicated_transactions, 0) >= 2) AS is_repeat_purchaser
FROM user_sessions u
LEFT JOIN user_tx t
  ON u.user_pseudo_id = t.user_pseudo_id;
