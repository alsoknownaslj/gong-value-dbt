# gong_value_dbt

dbt + DuckDB pipeline for the Gong value exercise: joined seeds, cleaning, rep-level facts, and thin slide marts.

## Setup

```bash
cd ~/Desktop/gong_value_dbt   # or your checkout path
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
```

Copy `**ve_exercise_data.xlsx**` into this folder (project root), or set `**GONG_EXCEL_PATH**` to its path. `**ve_exercise_data.xlsx` is gitignored** and will not be pushed; keep your own local copy.

Regenerate seeds from Excel:

```bash
python scripts/export_seeds_from_xlsx.py
```

Run dbt (from project root). Use project-local profiles:

```bash
export DBT_PROFILES_DIR="$(pwd)"
dbt seed --full-refresh && dbt run && dbt test
```

Interactive lineage graph (column-level detail; complements the **DAG** section below):

```bash
dbt docs generate && dbt docs serve
```

**Local database:** `gong_local.duckdb` (created next to `profiles.yml`; gitignored).

## DAG (lineage)

End-to-end flow from CSV seeds through cleaning to analyst marts. Same graph appears under **Lineage Graph** after `dbt docs generate`.

```mermaid
flowchart TB
  subgraph seeds["Seeds (CSV)"]
    RP[raw_performance]
    RG[raw_gong]
  end

  subgraph staging["Staging (views)"]
    SP[stg_performance]
    SG[stg_gong]
  end

  subgraph intermediate["Intermediate (views)"]
    IMB[int_metric_bounds]
    IRE[int_rep_enriched]
  end

  subgraph marts["Marts (tables)"]
    MRV[mart_rep_value_insights]
    MOD[mart_onboarding_drivers]
    MPT[mart_productivity_by_tier]
  end

  RP --> SP
  RG --> SG
  SP --> IMB
  SP --> IRE
  SG --> IRE
  IMB --> IRE
  IRE --> MRV
  MRV --> MOD
  MRV --> MPT
```



- `**int_metric_bounds`:** cohort percentiles for winsorizing Q4 deal size and deal count (single row, cross-joined in `int_rep_enriched`).
- `**mart_onboarding_drivers` / `mart_productivity_by_tier`:** thin rollups of `**mart_rep_value_insights`** for slide-ready aggregates.

## Models (high level)


| Layer            | Examples                                                                                |
| ---------------- | --------------------------------------------------------------------------------------- |
| **seeds**        | `raw_performance`, `raw_gong` (CSV from the workbook)                                   |
| **staging**      | `stg_performance`, `stg_gong` — typed columns                                           |
| **intermediate** | `int_metric_bounds`, `int_rep_enriched` — join, winsorization, DQ flags, tiers, deltas  |
| **marts**        | `mart_rep_value_insights` — one row per rep (wide table)                                |
| **marts**        | `mart_onboarding_drivers` — **new hires only**, metrics by `gong_adoption_tier`         |
| **marts**        | `mart_productivity_by_tier` — **all reps**, productivity deltas by `gong_adoption_tier` |


Example queries for slides / exports:

```sql
select * from main.mart_onboarding_drivers;
select * from main.mart_productivity_by_tier;
```

Adjust `main` if your DuckDB `schema` in `profiles.yml` differs.# gong-value-dbt
# gong-value-dbt
