from pathlib import Path

import pytest

from behind_the_clicks.config.settings import Settings, load_settings
from behind_the_clicks.utilities.bigquery_client import load_sql


def test_settings_defaults_and_source_pattern() -> None:
    settings = Settings(gcp_project_id="my-analytics-proj")
    settings.validate()
    assert (
        settings.source_table_pattern
        == "`bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`"
    )
    ctx = settings.sql_context()
    assert ctx["gcp_project_id"] == "my-analytics-proj"
    assert ctx["marts_dataset"] == "btc_marts"


def test_settings_validate_rejects_placeholder_project() -> None:
    with pytest.raises(ValueError, match="GCP_PROJECT_ID"):
        Settings(gcp_project_id="your-gcp-project-id").validate()

    with pytest.raises(ValueError, match="GCP_PROJECT_ID"):
        Settings(gcp_project_id="").validate()


def test_settings_validate_rejects_non_positive_bytes_guard() -> None:
    with pytest.raises(ValueError, match="BQ_MAX_BYTES_BILLED"):
        Settings(gcp_project_id="valid-proj", bq_max_bytes_billed=0).validate()


def test_load_settings_from_env_file(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.delenv("GCP_PROJECT_ID", raising=False)
    monkeypatch.delenv("BQ_MARTS_DATASET", raising=False)
    monkeypatch.delenv("BQ_MAX_BYTES_BILLED", raising=False)

    env_file = tmp_path / ".env"
    env_file.write_text(
        "GCP_PROJECT_ID=demo-proj\nBQ_MARTS_DATASET=custom_marts\nBQ_MAX_BYTES_BILLED=5000\n",
        encoding="utf-8",
    )

    loaded = load_settings(env_file=env_file)
    assert loaded.gcp_project_id == "demo-proj"
    assert loaded.bq_marts_dataset == "custom_marts"
    assert loaded.bq_max_bytes_billed == 5000


def test_load_sql_formats_placeholders(tmp_path: Path) -> None:
    sql_file = tmp_path / "sample.sql"
    sql_file.write_text(
        "SELECT COUNT(*) FROM `{source_project}.{source_dataset}.events_*`",
        encoding="utf-8",
    )
    rendered = load_sql(
        sql_file,
        source_project="bigquery-public-data",
        source_dataset="ga4_obfuscated_sample_ecommerce",
    )
    assert (
        rendered
        == "SELECT COUNT(*) FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`"
    )
