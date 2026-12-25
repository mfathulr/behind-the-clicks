from behind_the_clicks.config.settings import Settings
from behind_the_clicks.ingestion.build_models import (
    QUALITY_CHECK_SQL,
    get_model_paths,
)
from behind_the_clicks.utilities.bigquery_client import load_sql


def test_all_model_sql_files_exist_and_render() -> None:
    settings = Settings(gcp_project_id="test-proj")
    ctx = settings.sql_context()
    model_paths = get_model_paths()
    assert len(model_paths) == 14

    for path in model_paths:
        assert path.exists(), f"Missing SQL model: {path}"
        rendered = load_sql(path, **ctx)
        assert "CREATE OR REPLACE TABLE" in rendered
        assert "{gcp_project_id}" not in rendered
        assert "{staging_dataset}" not in rendered
        assert "{intermediate_dataset}" not in rendered
        assert "{marts_dataset}" not in rendered


def test_quality_check_sql_exists_and_renders() -> None:
    settings = Settings(gcp_project_id="test-proj")
    rendered = load_sql(QUALITY_CHECK_SQL, **settings.sql_context())
    assert "stg_events_unique_event_id" in rendered
    assert "reconcile_mart_executive_kpi" in rendered
    assert "{gcp_project_id}" not in rendered
