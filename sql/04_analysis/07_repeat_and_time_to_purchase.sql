-- 07_repeat_and_time_to_purchase.sql
-- Purpose: Analyze repeat purchase rate and distribution of hours to first purchase among purchasers.
-- Source: {gcp_project_id}.{intermediate_dataset}.int_user_cohorts

WITH purchaser_buckets AS (
  SELECT
    CASE
      WHEN hours_to_first_purchase <= 0 THEN '01_Same_Hour (<1h)'
      WHEN hours_to_first_purchase < 24 THEN '02_Same_Day (1-23h)'
      WHEN hours_to_first_purchase < 168 THEN '03_Within_Week (1-6d)'
      ELSE '04_After_Week (7d+)'
    END AS time_to_purchase_bucket,
    is_repeat_purchaser,
    deduplicated_transactions,
    total_revenue_usd
  FROM `{gcp_project_id}.{intermediate_dataset}.int_user_cohorts`
  WHERE is_purchaser
)
SELECT
  time_to_purchase_bucket,
  COUNT(*) AS purchasers,
  ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_purchasers,
  COUNTIF(is_repeat_purchaser) AS repeat_purchasers,
  ROUND(100.0 * SAFE_DIVIDE(COUNTIF(is_repeat_purchaser), COUNT(*)), 2) AS repeat_rate_pct,
  ROUND(SUM(total_revenue_usd), 2) AS total_revenue_usd
FROM purchaser_buckets
GROUP BY time_to_purchase_bucket
ORDER BY time_to_purchase_bucket;
