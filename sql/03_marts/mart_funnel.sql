-- mart_funnel.sql
-- Layer: Marts
-- Grain: report_date x funnel_scope (session / user) x funnel_type (open / sequential)
--        x stage_order x stage_name x device_category x traffic_channel
-- Note: Sequential funnel requires each stage to occur at or after the prior stage's
--       first timestamp within the same session (session scope) or user journey (daily user scope).
-- Source: {gcp_project_id}.{intermediate_dataset}.int_sessions
-- Target: {gcp_project_id}.{marts_dataset}.mart_funnel

CREATE OR REPLACE TABLE `{gcp_project_id}.{marts_dataset}.mart_funnel`
PARTITION BY report_date
CLUSTER BY funnel_scope, funnel_type, device_category, traffic_channel AS

WITH session_flags AS (
  SELECT
    session_date AS report_date,
    device_category,
    traffic_channel,
    user_pseudo_id,
    session_key,

    -- Open funnel flags
    TRUE AS open_s1_session,
    has_view_item AS open_s2_view_item,
    has_add_to_cart AS open_s3_add_to_cart,
    has_begin_checkout AS open_s4_begin_checkout,
    has_purchase AS open_s5_purchase,

    -- Sequential funnel flags (within-session ordered timestamps)
    TRUE AS seq_s1_session,
    (first_view_item_micros IS NOT NULL) AS seq_s2_view_item,
    (
      first_view_item_micros IS NOT NULL
      AND first_add_to_cart_micros IS NOT NULL
      AND first_add_to_cart_micros >= first_view_item_micros
    ) AS seq_s3_add_to_cart,
    (
      first_view_item_micros IS NOT NULL
      AND first_add_to_cart_micros IS NOT NULL
      AND first_begin_checkout_micros IS NOT NULL
      AND first_add_to_cart_micros >= first_view_item_micros
      AND first_begin_checkout_micros >= first_add_to_cart_micros
    ) AS seq_s4_begin_checkout,
    (
      first_view_item_micros IS NOT NULL
      AND first_add_to_cart_micros IS NOT NULL
      AND first_begin_checkout_micros IS NOT NULL
      AND first_purchase_micros IS NOT NULL
      AND first_add_to_cart_micros >= first_view_item_micros
      AND first_begin_checkout_micros >= first_add_to_cart_micros
      AND first_purchase_micros >= first_begin_checkout_micros
    ) AS seq_s5_purchase
  FROM `{gcp_project_id}.{intermediate_dataset}.int_sessions`
),
session_open AS (
  SELECT
    report_date, device_category, traffic_channel,
    'session' AS funnel_scope, 'open' AS funnel_type,
    1 AS stage_order, 'Session' AS stage_name, COUNTIF(open_s1_session) AS stage_count
  FROM session_flags GROUP BY 1, 2, 3
  UNION ALL
  SELECT report_date, device_category, traffic_channel, 'session', 'open', 2, 'Product View', COUNTIF(open_s2_view_item) FROM session_flags GROUP BY 1, 2, 3
  UNION ALL
  SELECT report_date, device_category, traffic_channel, 'session', 'open', 3, 'Add to Cart', COUNTIF(open_s3_add_to_cart) FROM session_flags GROUP BY 1, 2, 3
  UNION ALL
  SELECT report_date, device_category, traffic_channel, 'session', 'open', 4, 'Begin Checkout', COUNTIF(open_s4_begin_checkout) FROM session_flags GROUP BY 1, 2, 3
  UNION ALL
  SELECT report_date, device_category, traffic_channel, 'session', 'open', 5, 'Purchase', COUNTIF(open_s5_purchase) FROM session_flags GROUP BY 1, 2, 3
),
session_seq AS (
  SELECT report_date, device_category, traffic_channel, 'session' AS funnel_scope, 'sequential' AS funnel_type, 1 AS stage_order, 'Session' AS stage_name, COUNTIF(seq_s1_session) AS stage_count FROM session_flags GROUP BY 1, 2, 3
  UNION ALL
  SELECT report_date, device_category, traffic_channel, 'session', 'sequential', 2, 'Product View', COUNTIF(seq_s2_view_item) FROM session_flags GROUP BY 1, 2, 3
  UNION ALL
  SELECT report_date, device_category, traffic_channel, 'session', 'sequential', 3, 'Add to Cart', COUNTIF(seq_s3_add_to_cart) FROM session_flags GROUP BY 1, 2, 3
  UNION ALL
  SELECT report_date, device_category, traffic_channel, 'session', 'sequential', 4, 'Begin Checkout', COUNTIF(seq_s4_begin_checkout) FROM session_flags GROUP BY 1, 2, 3
  UNION ALL
  SELECT report_date, device_category, traffic_channel, 'session', 'sequential', 5, 'Purchase', COUNTIF(seq_s5_purchase) FROM session_flags GROUP BY 1, 2, 3
),
user_open AS (
  SELECT report_date, device_category, traffic_channel, 'user' AS funnel_scope, 'open' AS funnel_type, 1 AS stage_order, 'Session' AS stage_name, COUNT(DISTINCT IF(open_s1_session, user_pseudo_id, NULL)) AS stage_count FROM session_flags GROUP BY 1, 2, 3
  UNION ALL
  SELECT report_date, device_category, traffic_channel, 'user', 'open', 2, 'Product View', COUNT(DISTINCT IF(open_s2_view_item, user_pseudo_id, NULL)) FROM session_flags GROUP BY 1, 2, 3
  UNION ALL
  SELECT report_date, device_category, traffic_channel, 'user', 'open', 3, 'Add to Cart', COUNT(DISTINCT IF(open_s3_add_to_cart, user_pseudo_id, NULL)) FROM session_flags GROUP BY 1, 2, 3
  UNION ALL
  SELECT report_date, device_category, traffic_channel, 'user', 'open', 4, 'Begin Checkout', COUNT(DISTINCT IF(open_s4_begin_checkout, user_pseudo_id, NULL)) FROM session_flags GROUP BY 1, 2, 3
  UNION ALL
  SELECT report_date, device_category, traffic_channel, 'user', 'open', 5, 'Purchase', COUNT(DISTINCT IF(open_s5_purchase, user_pseudo_id, NULL)) FROM session_flags GROUP BY 1, 2, 3
),
user_seq AS (
  SELECT report_date, device_category, traffic_channel, 'user' AS funnel_scope, 'sequential' AS funnel_type, 1 AS stage_order, 'Session' AS stage_name, COUNT(DISTINCT IF(seq_s1_session, user_pseudo_id, NULL)) AS stage_count FROM session_flags GROUP BY 1, 2, 3
  UNION ALL
  SELECT report_date, device_category, traffic_channel, 'user', 'sequential', 2, 'Product View', COUNT(DISTINCT IF(seq_s2_view_item, user_pseudo_id, NULL)) FROM session_flags GROUP BY 1, 2, 3
  UNION ALL
  SELECT report_date, device_category, traffic_channel, 'user', 'sequential', 3, 'Add to Cart', COUNT(DISTINCT IF(seq_s3_add_to_cart, user_pseudo_id, NULL)) FROM session_flags GROUP BY 1, 2, 3
  UNION ALL
  SELECT report_date, device_category, traffic_channel, 'user', 'sequential', 4, 'Begin Checkout', COUNT(DISTINCT IF(seq_s4_begin_checkout, user_pseudo_id, NULL)) FROM session_flags GROUP BY 1, 2, 3
  UNION ALL
  SELECT report_date, device_category, traffic_channel, 'user', 'sequential', 5, 'Purchase', COUNT(DISTINCT IF(seq_s5_purchase, user_pseudo_id, NULL)) FROM session_flags GROUP BY 1, 2, 3
)
SELECT * FROM session_open
UNION ALL SELECT * FROM session_seq
UNION ALL SELECT * FROM user_open
UNION ALL SELECT * FROM user_seq;
