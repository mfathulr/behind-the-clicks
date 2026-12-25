-- 01_grain_and_reconciliation.sql
-- Purpose: Automated grain uniqueness and cross-layer reconciliation checks for Phase 02 models.
-- Expected result: Every check returns status = 'PASS' and failed_rows = 0.

WITH checks AS (
  -- 1. stg_events grain uniqueness and non-empty check
  SELECT
    'stg_events_unique_event_id' AS check_name,
    (COUNT(*) - COUNT(DISTINCT event_id)) + IF(COUNT(*) = 0, 1, 0) AS failed_rows,
    CONCAT('rows=', CAST(COUNT(*) AS STRING), ', distinct_ids=', CAST(COUNT(DISTINCT event_id) AS STRING)) AS details
  FROM `{gcp_project_id}.{staging_dataset}.stg_events`

  UNION ALL

  -- 2. int_sessions grain uniqueness
  SELECT
    'int_sessions_unique_session_key' AS check_name,
    COUNT(*) - COUNT(DISTINCT session_key) AS failed_rows,
    CONCAT('rows=', CAST(COUNT(*) AS STRING), ', distinct_sessions=', CAST(COUNT(DISTINCT session_key) AS STRING)) AS details
  FROM `{gcp_project_id}.{intermediate_dataset}.int_sessions`

  UNION ALL

  -- 3. Event count reconciliation: stg_events vs sum(int_sessions.event_count)
  SELECT
    'reconcile_events_stg_vs_sessions' AS check_name,
    ABS(
      (SELECT COUNT(*) FROM `{gcp_project_id}.{staging_dataset}.stg_events`)
      - (SELECT SUM(event_count) FROM `{gcp_project_id}.{intermediate_dataset}.int_sessions`)
    ) AS failed_rows,
    CONCAT(
      'stg=', CAST((SELECT COUNT(*) FROM `{gcp_project_id}.{staging_dataset}.stg_events`) AS STRING),
      ', sessions_sum=', CAST((SELECT SUM(event_count) FROM `{gcp_project_id}.{intermediate_dataset}.int_sessions`) AS STRING)
    ) AS details

  UNION ALL

  -- 4. int_transactions grain uniqueness and non-negative revenue
  SELECT
    'int_transactions_unique_and_non_negative' AS check_name,
    (COUNT(*) - COUNT(DISTINCT transaction_key)) + COUNTIF(purchase_revenue_usd < 0) AS failed_rows,
    CONCAT(
      'rows=', CAST(COUNT(*) AS STRING),
      ', valid_id_rows=', CAST(COUNTIF(has_valid_transaction_id) AS STRING),
      ', total_rev_usd=', CAST(ROUND(SUM(purchase_revenue_usd), 2) AS STRING)
    ) AS details
  FROM `{gcp_project_id}.{intermediate_dataset}.int_transactions`

  UNION ALL

  -- 5. int_user_cohorts grain uniqueness and user count reconciliation
  SELECT
    'reconcile_users_stg_vs_cohorts' AS check_name,
    (COUNT(*) - COUNT(DISTINCT user_pseudo_id))
    + ABS(COUNT(*) - (SELECT COUNT(DISTINCT user_pseudo_id) FROM `{gcp_project_id}.{staging_dataset}.stg_events`)) AS failed_rows,
    CONCAT('cohorts=', CAST(COUNT(*) AS STRING)) AS details
  FROM `{gcp_project_id}.{intermediate_dataset}.int_user_cohorts`

  UNION ALL

  -- 6. mart_executive_kpi session and revenue reconciliation
  SELECT
    'reconcile_mart_executive_kpi' AS check_name,
    (COUNT(*) - COUNT(DISTINCT report_date))
    + ABS(SUM(sessions) - (SELECT COUNT(*) FROM `{gcp_project_id}.{intermediate_dataset}.int_sessions`))
    + ABS(SUM(deduplicated_transactions) - (SELECT COUNT(*) FROM `{gcp_project_id}.{intermediate_dataset}.int_transactions`))
    + IF(
        ABS(ROUND(SUM(purchase_revenue_usd), 2) - (SELECT ROUND(SUM(purchase_revenue_usd), 2) FROM `{gcp_project_id}.{intermediate_dataset}.int_transactions`)) > 0.01,
        1, 0
      ) AS failed_rows,
    CONCAT(
      'days=', CAST(COUNT(*) AS STRING),
      ', sessions=', CAST(SUM(sessions) AS STRING),
      ', tx=', CAST(SUM(deduplicated_transactions) AS STRING),
      ', rev_usd=', CAST(ROUND(SUM(purchase_revenue_usd), 2) AS STRING)
    ) AS details
  FROM `{gcp_project_id}.{marts_dataset}.mart_executive_kpi`

  UNION ALL

  -- 7. mart_funnel monotonic invariant: sequential stage_count <= open stage_count
  SELECT
    'mart_funnel_sequential_lte_open' AS check_name,
    COUNTIF(seq_cnt > open_cnt) AS failed_rows,
    CONCAT('checked_stage_buckets=', CAST(COUNT(*) AS STRING)) AS details
  FROM (
    SELECT
      funnel_scope,
      stage_order,
      SUM(IF(funnel_type = 'open', stage_count, 0)) AS open_cnt,
      SUM(IF(funnel_type = 'sequential', stage_count, 0)) AS seq_cnt
    FROM `{gcp_project_id}.{marts_dataset}.mart_funnel`
    GROUP BY funnel_scope, stage_order
  )
)
SELECT
  check_name,
  IF(failed_rows = 0, 'PASS', 'FAIL') AS status,
  failed_rows,
  details
FROM checks
ORDER BY check_name;
