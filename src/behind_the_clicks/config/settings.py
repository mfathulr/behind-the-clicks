"""Environment-backed configuration for BigQuery and local analytics workflows."""

from __future__ import annotations

import os
from dataclasses import dataclass
from pathlib import Path

from dotenv import load_dotenv

PROJECT_ROOT = Path(__file__).resolve().parents[3]
SQL_DIR = PROJECT_ROOT / "sql"


@dataclass(frozen=True)
class Settings:
    gcp_project_id: str
    bq_location: str = "US"
    bq_source_project: str = "bigquery-public-data"
    bq_source_dataset: str = "ga4_obfuscated_sample_ecommerce"
    bq_staging_dataset: str = "btc_staging"
    bq_intermediate_dataset: str = "btc_intermediate"
    bq_marts_dataset: str = "btc_marts"
    google_application_credentials: str | None = None
    bq_max_bytes_billed: int = 1_073_741_824  # 1 GB default guard

    @property
    def source_table_pattern(self) -> str:
        return f"`{self.bq_source_project}.{self.bq_source_dataset}.events_*`"

    def validate(self) -> None:
        if not self.gcp_project_id or self.gcp_project_id == "your-gcp-project-id":
            raise ValueError(
                "GCP_PROJECT_ID is not configured. Set it in your local .env file."
            )
        if self.bq_max_bytes_billed <= 0:
            raise ValueError("BQ_MAX_BYTES_BILLED must be a positive integer.")

    def sql_context(self) -> dict[str, str]:
        """Template variables available when rendering SQL files."""
        return {
            "gcp_project_id": self.gcp_project_id,
            "source_project": self.bq_source_project,
            "source_dataset": self.bq_source_dataset,
            "staging_dataset": self.bq_staging_dataset,
            "intermediate_dataset": self.bq_intermediate_dataset,
            "marts_dataset": self.bq_marts_dataset,
        }


def load_settings(env_file: Path | None = None) -> Settings:
    """Load settings from environment variables (and optional .env file)."""
    dotenv_path = env_file if env_file is not None else PROJECT_ROOT / ".env"
    if dotenv_path.exists():
        load_dotenv(dotenv_path=dotenv_path, override=False)

    creds = os.getenv("GOOGLE_APPLICATION_CREDENTIALS", "").strip() or None
    max_bytes_raw = os.getenv("BQ_MAX_BYTES_BILLED", "1073741824").strip()

    return Settings(
        gcp_project_id=os.getenv("GCP_PROJECT_ID", "").strip(),
        bq_location=os.getenv("BQ_LOCATION", "US").strip() or "US",
        bq_source_project=os.getenv("BQ_SOURCE_PROJECT", "bigquery-public-data").strip(),
        bq_source_dataset=os.getenv(
            "BQ_SOURCE_DATASET", "ga4_obfuscated_sample_ecommerce"
        ).strip(),
        bq_staging_dataset=os.getenv("BQ_STAGING_DATASET", "btc_staging").strip(),
        bq_intermediate_dataset=os.getenv(
            "BQ_INTERMEDIATE_DATASET", "btc_intermediate"
        ).strip(),
        bq_marts_dataset=os.getenv("BQ_MARTS_DATASET", "btc_marts").strip(),
        google_application_credentials=creds,
        bq_max_bytes_billed=int(max_bytes_raw),
    )
