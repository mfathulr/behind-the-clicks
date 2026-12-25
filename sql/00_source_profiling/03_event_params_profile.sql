-- 03_event_params_profile.sql
-- Purpose: Inspect nested event_params keys and value type distributions.
-- Source: {source_project}.{source_dataset}.events_*

SELECT
  ep.key AS param_key,
  COUNT(*) AS occurrences,
  COUNTIF(ep.value.string_value IS NOT NULL) AS string_values,
  COUNTIF(ep.value.int_value IS NOT NULL) AS int_values,
  COUNTIF(ep.value.float_value IS NOT NULL) AS float_values,
  COUNTIF(ep.value.double_value IS NOT NULL) AS double_values
FROM `{source_project}.{source_dataset}.events_*`,
  UNNEST(event_params) AS ep
GROUP BY param_key
ORDER BY occurrences DESC
LIMIT 30;
