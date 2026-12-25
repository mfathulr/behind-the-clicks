from pathlib import Path

from behind_the_clicks.config.settings import PROJECT_ROOT, SQL_DIR, Settings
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


def test_analysis_sql_files_render_cleanly() -> None:
    settings = Settings(gcp_project_id="test-proj")
    ctx = settings.sql_context()
    analysis_files = sorted((SQL_DIR / "04_analysis").glob("*.sql"))
    assert len(analysis_files) == 7

    for path in analysis_files:
        rendered = load_sql(path, **ctx)
        assert "{gcp_project_id}" not in rendered
        assert "{intermediate_dataset}" not in rendered
        assert "{marts_dataset}" not in rendered


def test_no_em_dash_in_tracked_project_files() -> None:
    excluded_dirs = {".git", ".venv", ".pytest_cache", "__pycache__", "credentials", "local-template"}
    offending: list[str] = []
    for path in PROJECT_ROOT.rglob("*"):
        if not path.is_file():
            continue
        if any(part in excluded_dirs for part in path.parts) or path.name == "PROJECT_BRIEF.md":
            continue
        content = path.read_text(encoding="utf-8", errors="ignore")
        if "\u2014" in content:
            offending.append(str(path.relative_to(PROJECT_ROOT)))
    assert offending == [], f"Em-dash found in files: {offending}"
