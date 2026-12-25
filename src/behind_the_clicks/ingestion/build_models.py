"""Build BigQuery staging, intermediate, and mart models in dependency order (Phase 02)."""

from __future__ import annotations

import argparse
from pathlib import Path
from typing import TYPE_CHECKING

import pandas as pd

from behind_the_clicks.config.settings import SQL_DIR, Settings, load_settings
from behind_the_clicks.utilities.bigquery_client import (
    get_bigquery_client,
    load_sql,
    run_query_to_dataframe,
)

if TYPE_CHECKING:
    from google.cloud import bigquery

MODEL_EXECUTION_ORDER: list[str] = [
    # Layer 1: Staging
    "01_staging/stg_events.sql",
    "01_staging/stg_event_params.sql",
    "01_staging/stg_items.sql",
    # Layer 2: Intermediate
    "02_intermediate/int_sessions.sql",
    "02_intermediate/int_user_journey.sql",
    "02_intermediate/int_product_interactions.sql",
    "02_intermediate/int_transactions.sql",
    "02_intermediate/int_user_cohorts.sql",
    # Layer 3: Marts
    "03_marts/mart_executive_kpi.sql",
    "03_marts/mart_acquisition.sql",
    "03_marts/mart_engagement.sql",
    "03_marts/mart_funnel.sql",
    "03_marts/mart_product.sql",
    "03_marts/mart_retention.sql",
]

QUALITY_CHECK_SQL = SQL_DIR / "05_quality_checks" / "01_grain_and_reconciliation.sql"


def get_model_paths(sql_root: Path = SQL_DIR) -> list[Path]:
    """Return ordered absolute paths for all SQL models."""
    return [sql_root / rel_path for rel_path in MODEL_EXECUTION_ORDER]


def ensure_datasets(client: "bigquery.Client", settings: Settings) -> None:
    """Create staging, intermediate, and marts datasets if they do not exist."""
    from google.cloud import bigquery

    for dataset_name in (
        settings.bq_staging_dataset,
        settings.bq_intermediate_dataset,
        settings.bq_marts_dataset,
    ):
        dataset_id = f"{settings.gcp_project_id}.{dataset_name}"
        dataset = bigquery.Dataset(dataset_id)
        dataset.location = settings.bq_location
        client.create_dataset(dataset, exists_ok=True)


def build_all_models(
    settings: Settings | None = None,
    max_bytes_billed: int = 5 * 1024**3,
) -> list[tuple[str, int]]:
    """Materialize all staging, intermediate, and mart tables in BigQuery."""
    from google.cloud import bigquery

    cfg = settings if settings is not None else load_settings()
    client = get_bigquery_client(cfg)
    ensure_datasets(client, cfg)
    ctx = cfg.sql_context()

    built: list[tuple[str, int]] = []
    for sql_path in get_model_paths():
        rendered_sql = load_sql(sql_path, **ctx)
        job_config = bigquery.QueryJobConfig(maximum_bytes_billed=max_bytes_billed)
        job = client.query(rendered_sql, job_config=job_config)
        job.result()
        bytes_processed = int(job.total_bytes_processed or 0)
        built.append((sql_path.stem, bytes_processed))
        print(f"[OK] {sql_path.stem} ({bytes_processed / (1024 * 1024):.2f} MB)")
    return built


def run_quality_checks(
    settings: Settings | None = None,
    max_bytes_billed: int = 5 * 1024**3,
) -> pd.DataFrame:
    """Run cross-layer grain and reconciliation checks."""
    cfg = settings if settings is not None else load_settings()
    client = get_bigquery_client(cfg)
    rendered_sql = load_sql(QUALITY_CHECK_SQL, **cfg.sql_context())
    return run_query_to_dataframe(client, rendered_sql, max_bytes_billed=max_bytes_billed)


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Build BigQuery models and run Phase 02 quality checks."
    )
    parser.add_argument(
        "--checks-only",
        action="store_true",
        help="Skip model materialization and only execute quality checks.",
    )
    args = parser.parse_args()

    if not args.checks_only:
        built = build_all_models()
        total_mb = sum(b for _, b in built) / (1024 * 1024)
        print(f"\nMaterialized {len(built)} models (total {total_mb:.2f} MB processed).")

    checks_df = run_quality_checks()
    print("\n=== Phase 02 Quality Checks ===")
    print(checks_df.to_string(index=False))

    failed = checks_df[checks_df["status"] != "PASS"]
    if not failed.empty:
        raise SystemExit(f"Quality checks failed: {failed['check_name'].tolist()}")


if __name__ == "__main__":
    main()
