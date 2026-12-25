# Behind the Clicks

*Understanding what happens between the first visit and the purchase.*

An end-to-end e-commerce digital product analytics project built on the **Google Analytics 4 (GA4) Google Merchandise Store** public dataset in **BigQuery**, covering SQL data modeling, behavioral and funnel analysis, cohort retention, and executive reporting in **Looker Studio**.

---

## Business Scope

This project investigates four core e-commerce pillars:

- **Acquisition:** New vs. returning visitors and traffic source quality.
- **Engagement:** Page navigation, product interactions, device, and geographic patterns.
- **Conversion:** User-level & session-level funnels (open vs. sequential), drop-off bottlenecks, and purchaser vs. non-purchaser behavior.
- **Retention:** Returning behavior, cohort retention, and repeat-purchase patterns.

**North Star Metric:** **Purchasers** (distinct users completing at least one valid purchase within the reporting period).

---

## Architecture

```text
GA4 Public Dataset (bigquery-public-data.ga4_obfuscated_sample_ecommerce)
  → BigQuery Staging Models       (sql/01_staging/)
  → BigQuery Intermediate Models  (sql/02_intermediate/)
  → BigQuery Analytical Marts     (sql/03_marts/)
  → SQL & Python Analysis         (sql/04_analysis/, notebooks/)
  → Looker Studio Dashboard       (4 Executive & Analytical Pages)
```

- **Storage & Processing:** BigQuery (SQL is the single source of truth for KPI and transformation logic).
- **Supporting Tooling:** Python (`google-cloud-bigquery`, `pandas`, `pytest`) & Jupyter Notebooks.
- **BI Platform:** Looker Studio connected directly to BigQuery analytical marts.

---

## Repository Structure

```text
behind-the-clicks/
├── README.md
├── LICENSE
├── .gitignore
├── pyproject.toml
├── requirements.txt
├── .env.example
├── sql/
│   ├── 00_source_profiling/
│   ├── 01_staging/
│   ├── 02_intermediate/
│   ├── 03_marts/
│   ├── 04_analysis/
│   └── 05_quality_checks/
├── notebooks/
├── src/
│   └── behind_the_clicks/
│       ├── config/
│       └── utilities/
├── dashboard/
│   └── screenshots/
└── tests/
```

---

## Local Setup

1. **Create virtual environment & install dependencies** (using `uv` or `pip`):
   ```powershell
   uv venv --python 3.12 .venv
   uv pip install -r requirements.txt
   ```
2. **Configure environment variables:**
   ```powershell
   Copy-Item .env.example .env
   ```
   Fill in `GCP_PROJECT_ID` and your BigQuery credentials path (or use Application Default Credentials).
3. **Run unit tests:**
   ```powershell
   .venv\Scripts\pytest
   ```

---

## Data Quality Baseline (Phase 01 Validated)

Profiled directly against `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*` (**2020-11-01 to 2021-01-31**, 92 daily tables):

- **Scale:** 4,295,584 events | 270,154 distinct `user_pseudo_id` | 360,129 sessions | 4,419 distinct purchasers.
- **Identity:** `user_id` is 100% NULL; user-level analysis uses `user_pseudo_id` (no cross-device stitching).
- **Sessions:** `ga_session_id` has 100% coverage; `session_engaged` appears in both `string_value` (3.68M) and `int_value` (313K) and is coalesced in `stg_events`.
- **Transactions:** 5,692 raw `purchase` events ($362,165 raw) deduplicate to 5,357 transactions ($339,457 deduplicated: 4,451 valid `transaction_id` + 906 missing-ID flagged), removing 335 duplicate transaction events ($22,708 overcount).
- **Traffic Attribution:** 33.5% of events have obfuscated/placeholder `traffic_source.source` and are preserved as `Unattributed / Obfuscated`.

---

## Project Status

- [x] **Phase 00:** Foundation & Environment Setup
- [x] **Phase 01:** Data Discovery & Profiling
- [x] **Phase 02:** SQL Engineering (Staging -> Intermediate -> Marts)
- [ ] **Phase 03:** Advanced Analytics (Funnel, Cohort, Segmentation)
- [ ] **Phase 04:** Looker Studio Dashboard & KPI Reconciliation
- [ ] **Phase 05:** Storytelling & Finalization
