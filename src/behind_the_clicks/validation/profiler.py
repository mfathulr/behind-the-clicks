"""Automated source profiling runner for BigQuery GA4 discovery (Phase 01)."""

from __future__ import annotations

import argparse
from dataclasses import dataclass
from pathlib import Path
from typing import Any

import pandas as pd

from behind_the_clicks.config.settings import SQL_DIR, Settings, load_settings
from behind_the_clicks.utilities.bigquery_client import (
    estimate_query_bytes,
    get_bigquery_client,
    load_sql,
    run_query_to_dataframe,
)

PROFILING_SQL_DIR = SQL_DIR / "00_source_profiling"


@dataclass(frozen=True)
class ProfilingResult:
    name: str
    estimated_bytes: int
    dataframe: pd.DataFrame | None


def discover_profiling_queries(sql_dir: Path = PROFILING_SQL_DIR) -> list[Path]:
    """Return all .sql files in the source profiling directory in deterministic order."""
    if not sql_dir.exists():
        return []
    return sorted(sql_dir.glob("*.sql"))


def run_source_profiling(
    settings: Settings | None = None,
    sql_dir: Path = PROFILING_SQL_DIR,
    dry_run_only: bool = False,
) -> list[ProfilingResult]:
    """Run (or dry-run) all Phase 01 profiling queries with billing guards."""
    cfg = settings if settings is not None else load_settings()
    client = get_bigquery_client(cfg)
    context: dict[str, Any] = cfg.sql_context()
    results: list[ProfilingResult] = []

    for sql_file in discover_profiling_queries(sql_dir):
        rendered_sql = load_sql(sql_file, **context)
        est_bytes = estimate_query_bytes(client, rendered_sql)
        df: pd.DataFrame | None = None
        if not dry_run_only:
            df = run_query_to_dataframe(
                client,
                rendered_sql,
                max_bytes_billed=cfg.bq_max_bytes_billed,
            )
        results.append(
            ProfilingResult(
                name=sql_file.stem,
                estimated_bytes=est_bytes,
                dataframe=df,
            )
        )
    return results


def _format_mb(num_bytes: int) -> str:
    return f"{num_bytes / (1024 * 1024):.2f} MB"


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Run GA4 source profiling queries against BigQuery."
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Only estimate bytes processed without executing queries.",
    )
    args = parser.parse_args()

    results = run_source_profiling(dry_run_only=args.dry_run)
    total_bytes = sum(r.estimated_bytes for r in results)
    print(f"Discovered {len(results)} profiling queries (total est. {_format_mb(total_bytes)}).")

    for res in results:
        print(f"\n=== {res.name} (est. {_format_mb(res.estimated_bytes)}) ===")
        if res.dataframe is not None:
            print(res.dataframe.to_string(index=False))


if __name__ == "__main__":
    main()
