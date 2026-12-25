-- mart_retention.sql
-- Layer: Marts
-- Grain: cohort_week x weeks_since_cohort
-- Source: {gcp_project_id}.{intermediate_dataset}.int_user_cohorts, int_sessions, int_transactions
-- Target: {gcp_project_id}.{marts_dataset}.mart_retention

CREATE OR REPLACE TABLE `{gcp_project_id}.{marts_dataset}.mart_retention`
CLUSTER BY cohort_week, weeks_since_cohort AS

WITH cohort_sizes AS (
  SELECT
    cohort_week,
    COUNT(*) AS cohort_users
  FROM `{gcp_project_id}.{intermediate_dataset}.int_user_cohorts`
  GROUP BY cohort_week
),
user_weekly_activity AS (
  SELECT
    c.cohort_week,
    DATE_DIFF(DATE_TRUNC(s.session_date, WEEK(MONDAY)), c.cohort_week, WEEK) AS weeks_since_cohort,
    COUNT(DISTINCT s.user_pseudo_id) AS active_users,
    COUNT(DISTINCT IF(s.has_purchase, s.user_pseudo_id, NULL)) AS purchasing_users
  FROM `{gcp_project_id}.{intermediate_dataset}.int_user_cohorts` c
  INNER JOIN `{gcp_project_id}.{intermediate_dataset}.int_sessions` s
    ON c.user_pseudo_id = s.user_pseudo_id
  GROUP BY c.cohort_week, weeks_since_cohort
),
user_weekly_revenue AS (
  SELECT
    c.cohort_week,
    DATE_DIFF(DATE_TRUNC(t.transaction_date, WEEK(MONDAY)), c.cohort_week, WEEK) AS weeks_since_cohort,
    ROUND(SUM(t.purchase_revenue_usd), 2) AS cohort_revenue_usd
  FROM `{gcp_project_id}.{intermediate_dataset}.int_user_cohorts` c
  INNER JOIN `{gcp_project_id}.{intermediate_dataset}.int_transactions` t
    ON c.user_pseudo_id = t.user_pseudo_id
  GROUP BY c.cohort_week, weeks_since_cohort
)
SELECT
  a.cohort_week,
  a.weeks_since_cohort,
  cs.cohort_users,
  a.active_users,
  ROUND(SAFE_DIVIDE(a.active_users, cs.cohort_users), 4) AS retention_rate,
  a.purchasing_users,
  IFNULL(r.cohort_revenue_usd, 0.0) AS cohort_revenue_usd
FROM user_weekly_activity a
INNER JOIN cohort_sizes cs
  ON a.cohort_week = cs.cohort_week
LEFT JOIN user_weekly_revenue r
  ON a.cohort_week = r.cohort_week
  AND a.weeks_since_cohort = r.weeks_since_cohort
WHERE a.weeks_since_cohort >= 0;
