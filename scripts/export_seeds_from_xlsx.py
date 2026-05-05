#!/usr/bin/env python3
"""Regenerate dbt seed CSVs from the exercise spreadsheet.

Place `ve_exercise_data.xlsx` in the project root (same directory as dbt_project.yml), or set
GONG_EXCEL_PATH to an absolute path.

Requires: pandas, openpyxl (same environment you use for `dbt`).
"""

from __future__ import annotations

import os
from pathlib import Path

import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
_DEFAULT_XLSX = ROOT / "ve_exercise_data.xlsx"
XLSX = Path(os.environ.get("GONG_EXCEL_PATH", _DEFAULT_XLSX)).expanduser().resolve()
SEEDS = ROOT / "seeds"


def main() -> None:
    if not XLSX.is_file():
        raise FileNotFoundError(
            f"Excel file not found: {XLSX}\n"
            "Copy ve_exercise_data.xlsx into the project root or set GONG_EXCEL_PATH."
        )

    perf = pd.read_excel(XLSX, sheet_name="Performance Data (static)")
    gong = pd.read_excel(XLSX, sheet_name="Gong Data (static)")

    perf_out = perf.rename(
        columns={
            "Rep": "rep_id",
            "New Hire": "new_hire",
            "Deal size Q3": "deal_size_q3",
            "Deal size Q4": "deal_size_q4",
            "Number of deals Q3": "num_deals_q3",
            "Number of deals Q4": "num_deals_q4",
            "Revenue Per Rep Q3": "revenue_per_rep_q3",
            "Revenue Per Rep Q4": "revenue_per_rep_q4",
            "Time to first deal (days)": "time_to_first_deal_days",
        }
    )
    gong_out = gong.rename(
        columns={
            "Rep": "rep_id",
            "# rep's calls listened by their manager": "manager_calls_listened",
            "# peer calls rep listened to": "peer_calls_listened",
            "# times rep accessed the deal board": "deal_board_accesses",
            "Interactivity score": "interactivity_score",
            "Longest monologue (min)": "longest_monologue_min",
            "# times competitor was mentioned by the prospect": "competitor_mentions",
            "# times rep used new sales pitch": "new_pitch_uses",
            "# times rep used old sales pitch": "old_pitch_uses",
        }
    )

    SEEDS.mkdir(parents=True, exist_ok=True)
    perf_out.to_csv(SEEDS / "raw_performance.csv", index=False)
    gong_out.to_csv(SEEDS / "raw_gong.csv", index=False)
    print(f"Read: {XLSX}")
    print(f"Wrote seeds to {SEEDS}")


if __name__ == "__main__":
    main()
