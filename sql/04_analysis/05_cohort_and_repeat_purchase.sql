-- 05_cohort_and_repeat_purchase.sql
-- Purpose: Summarize weekly cohort retention curve (Week 0 to Week 8) and repeat purchase metrics.
-- Source: {gcp_project_id}.{marts_dataset}.mart_retention, {intermediate_dataset}.int_user_cohorts

SELECT
  weeks_since_cohort,
  COUNT(DISTINCT cohort_week) AS cohorts_included,
  SUM(cohort_users) AS total_cohort_users,
  SUM(active_users) AS total_active_users,
  ROUND(100.0 * SAFE_DIVIDE(SUM(active_users), SUM(cohort_users)), 2) AS weighted_retention_pct,
  SUM(purchasing_users) AS purchasing_users,
  ROUND(SUM(cohort_revenue_usd), 2) AS total_cohort_revenue_usd
FROM `{gcp_project_id}.{marts_dataset}.mart_retention`
WHERE weeks_since_cohort BETWEEN 0 AND 8
GROUP BY weeks_since_cohort
ORDER BY weeks_since_cohort;
