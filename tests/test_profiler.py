from behind_the_clicks.config.settings import Settings
from behind_the_clicks.utilities.bigquery_client import load_sql
from behind_the_clicks.validation.profiler import (
    PROFILING_SQL_DIR,
    discover_profiling_queries,
)


def test_discover_profiling_queries_returns_sorted_sql_files() -> None:
    queries = discover_profiling_queries(PROFILING_SQL_DIR)
    names = [q.name for q in queries]
    assert names == [
        "01_table_coverage.sql",
        "02_event_inventory.sql",
        "03_event_params_profile.sql",
        "04_ecommerce_and_items_profile.sql",
        "05_data_quality_checks.sql",
    ]


def test_all_profiling_queries_render_cleanly() -> None:
    settings = Settings(gcp_project_id="test-proj")
    ctx = settings.sql_context()
    for sql_file in discover_profiling_queries(PROFILING_SQL_DIR):
        rendered = load_sql(sql_file, **ctx)
        assert "{source_project}" not in rendered
        assert "{source_dataset}" not in rendered
        assert "bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*" in rendered
