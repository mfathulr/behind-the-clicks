"""BigQuery client helpers with built-in dry-run estimation and billing guards."""

from __future__ import annotations

from pathlib import Path
from typing import TYPE_CHECKING, Any

from behind_the_clicks.config.settings import Settings

if TYPE_CHECKING:
    import pandas as pd
    from google.cloud import bigquery


def load_sql(sql_path: str | Path, **params: Any) -> str:
    """Read a .sql file and optionally format template placeholders."""
    path = Path(sql_path)
    query = path.read_text(encoding="utf-8")
    if params:
        query = query.format(**params)
    return query


def get_bigquery_client(settings: Settings) -> "bigquery.Client":
    """Create an authenticated BigQuery client for the configured GCP project."""
    from google.cloud import bigquery

    settings.validate()
    if settings.google_application_credentials:
        return bigquery.Client.from_service_account_json(
            settings.google_application_credentials,
            project=settings.gcp_project_id,
            location=settings.bq_location,
        )
    return bigquery.Client(
        project=settings.gcp_project_id,
        location=settings.bq_location,
    )


def estimate_query_bytes(client: "bigquery.Client", sql: str) -> int:
    """Run a BigQuery dry-run to estimate bytes processed before executing."""
    from google.cloud import bigquery

    job_config = bigquery.QueryJobConfig(dry_run=True, use_query_cache=False)
    job = client.query(sql, job_config=job_config)
    return int(job.total_bytes_processed or 0)


def run_query_to_dataframe(
    client: "bigquery.Client",
    sql: str,
    max_bytes_billed: int = 1_073_741_824,
) -> "pd.DataFrame":
    """Execute a SQL query with a maximum_bytes_billed safety guard."""
    from google.cloud import bigquery

    job_config = bigquery.QueryJobConfig(maximum_bytes_billed=max_bytes_billed)
    return client.query(sql, job_config=job_config).to_dataframe()
