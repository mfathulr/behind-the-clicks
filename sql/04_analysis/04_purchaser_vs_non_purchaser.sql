-- 04_purchaser_vs_non_purchaser.sql
-- Purpose: Compare behavioral engagement metrics between purchasers and non-purchasers.
-- Source: {gcp_project_id}.{intermediate_dataset}.int_user_cohorts

SELECT
  IF(is_purchaser, 'Purchaser', 'Non-Purchaser') AS user_segment,
  COUNT(*) AS users,
  ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS user_share_pct,
  ROUND(AVG(total_sessions), 2) AS avg_sessions_per_user,
  ROUND(AVG(total_active_days), 2) AS avg_active_days,
  ROUND(AVG(total_events), 2) AS avg_events_per_user,
  ROUND(AVG(total_page_views), 2) AS avg_page_views_per_user,
  ROUND(AVG(total_engagement_time_msec) / 1000.0, 1) AS avg_engagement_sec,
  ROUND(100.0 * AVG(IF(is_returning_user, 1, 0)), 2) AS returning_user_pct,
  ROUND(100.0 * AVG(IF(ever_viewed_item, 1, 0)), 2) AS viewed_item_pct,
  ROUND(100.0 * AVG(IF(ever_added_to_cart, 1, 0)), 2) AS added_to_cart_pct,
  ROUND(AVG(IF(is_purchaser, deduplicated_transactions, NULL)), 2) AS avg_transactions_per_purchaser,
  ROUND(AVG(IF(is_purchaser, total_revenue_usd, NULL)), 2) AS avg_revenue_per_purchaser_usd
FROM `{gcp_project_id}.{intermediate_dataset}.int_user_cohorts`
GROUP BY user_segment
ORDER BY users DESC;
