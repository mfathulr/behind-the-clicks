-- 03_funnel_open_vs_sequential.sql
-- Purpose: Compute overall Open vs Sequential funnel (session-level and full-period user-level)
--          with step-to-step conversion and drop-off percentages.
-- Source: {gcp_project_id}.{intermediate_dataset}.int_sessions

WITH session_flags AS (
  SELECT
    user_pseudo_id,
    session_key,
    TRUE AS open_s1,
    has_view_item AS open_s2,
    has_add_to_cart AS open_s3,
    has_begin_checkout AS open_s4,
    has_purchase AS open_s5,
    TRUE AS seq_s1,
    (first_view_item_micros IS NOT NULL) AS seq_s2,
    (
      first_view_item_micros IS NOT NULL
      AND first_add_to_cart_micros IS NOT NULL
      AND first_add_to_cart_micros >= first_view_item_micros
    ) AS seq_s3,
    (
      first_view_item_micros IS NOT NULL
      AND first_add_to_cart_micros IS NOT NULL
      AND first_begin_checkout_micros IS NOT NULL
      AND first_add_to_cart_micros >= first_view_item_micros
      AND first_begin_checkout_micros >= first_add_to_cart_micros
    ) AS seq_s4,
    (
      first_view_item_micros IS NOT NULL
      AND first_add_to_cart_micros IS NOT NULL
      AND first_begin_checkout_micros IS NOT NULL
      AND first_purchase_micros IS NOT NULL
      AND first_add_to_cart_micros >= first_view_item_micros
      AND first_begin_checkout_micros >= first_add_to_cart_micros
      AND first_purchase_micros >= first_begin_checkout_micros
    ) AS seq_s5
  FROM `{gcp_project_id}.{intermediate_dataset}.int_sessions`
),
stages AS (
  SELECT 'session' AS funnel_scope, 'open' AS funnel_type, 1 AS stage_order, 'Session' AS stage_name, COUNTIF(open_s1) AS cnt FROM session_flags
  UNION ALL SELECT 'session', 'open', 2, 'Product View', COUNTIF(open_s2) FROM session_flags
  UNION ALL SELECT 'session', 'open', 3, 'Add to Cart', COUNTIF(open_s3) FROM session_flags
  UNION ALL SELECT 'session', 'open', 4, 'Begin Checkout', COUNTIF(open_s4) FROM session_flags
  UNION ALL SELECT 'session', 'open', 5, 'Purchase', COUNTIF(open_s5) FROM session_flags

  UNION ALL SELECT 'session', 'sequential', 1, 'Session', COUNTIF(seq_s1) FROM session_flags
  UNION ALL SELECT 'session', 'sequential', 2, 'Product View', COUNTIF(seq_s2) FROM session_flags
  UNION ALL SELECT 'session', 'sequential', 3, 'Add to Cart', COUNTIF(seq_s3) FROM session_flags
  UNION ALL SELECT 'session', 'sequential', 4, 'Begin Checkout', COUNTIF(seq_s4) FROM session_flags
  UNION ALL SELECT 'session', 'sequential', 5, 'Purchase', COUNTIF(seq_s5) FROM session_flags

  UNION ALL SELECT 'user', 'open', 1, 'Session', COUNT(DISTINCT IF(open_s1, user_pseudo_id, NULL)) FROM session_flags
  UNION ALL SELECT 'user', 'open', 2, 'Product View', COUNT(DISTINCT IF(open_s2, user_pseudo_id, NULL)) FROM session_flags
  UNION ALL SELECT 'user', 'open', 3, 'Add to Cart', COUNT(DISTINCT IF(open_s3, user_pseudo_id, NULL)) FROM session_flags
  UNION ALL SELECT 'user', 'open', 4, 'Begin Checkout', COUNT(DISTINCT IF(open_s4, user_pseudo_id, NULL)) FROM session_flags
  UNION ALL SELECT 'user', 'open', 5, 'Purchase', COUNT(DISTINCT IF(open_s5, user_pseudo_id, NULL)) FROM session_flags

  UNION ALL SELECT 'user', 'sequential', 1, 'Session', COUNT(DISTINCT IF(seq_s1, user_pseudo_id, NULL)) FROM session_flags
  UNION ALL SELECT 'user', 'sequential', 2, 'Product View', COUNT(DISTINCT IF(seq_s2, user_pseudo_id, NULL)) FROM session_flags
  UNION ALL SELECT 'user', 'sequential', 3, 'Add to Cart', COUNT(DISTINCT IF(seq_s3, user_pseudo_id, NULL)) FROM session_flags
  UNION ALL SELECT 'user', 'sequential', 4, 'Begin Checkout', COUNT(DISTINCT IF(seq_s4, user_pseudo_id, NULL)) FROM session_flags
  UNION ALL SELECT 'user', 'sequential', 5, 'Purchase', COUNT(DISTINCT IF(seq_s5, user_pseudo_id, NULL)) FROM session_flags
)
SELECT
  funnel_scope,
  funnel_type,
  stage_order,
  stage_name,
  cnt AS stage_count,
  ROUND(100.0 * SAFE_DIVIDE(cnt, FIRST_VALUE(cnt) OVER (PARTITION BY funnel_scope, funnel_type ORDER BY stage_order)), 2) AS pct_of_top,
  ROUND(100.0 * SAFE_DIVIDE(cnt, LAG(cnt) OVER (PARTITION BY funnel_scope, funnel_type ORDER BY stage_order)), 2) AS step_conv_rate_pct,
  ROUND(100.0 * (1 - SAFE_DIVIDE(cnt, LAG(cnt) OVER (PARTITION BY funnel_scope, funnel_type ORDER BY stage_order))), 2) AS step_dropoff_pct
FROM stages
ORDER BY funnel_scope, funnel_type, stage_order;
