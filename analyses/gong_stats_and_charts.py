"""
Gong Value Insights — Statistical Analysis & Chart Generation
=============================================================
Run this after the SQL queries have been validated.
Connects to DuckDB, pulls from mart_rep_value_insights,
runs correlations/regression, and exports charts.

Usage:
    python analyses/gong_stats_and_charts.py

Prereqs:
    pip install duckdb pandas scipy statsmodels matplotlib seaborn
"""

import duckdb
import pandas as pd
import numpy as np
from scipy import stats
import matplotlib.pyplot as plt
import seaborn as sns
import os

# -- CONFIG -----------------------------------------------------------
DB_PATH = "target/gong_value.duckdb"  # adjust to your dbt target path
OUTPUT_DIR = "analyses/charts"
os.makedirs(OUTPUT_DIR, exist_ok=True)

# -- CONNECT ----------------------------------------------------------
con = duckdb.connect(DB_PATH, read_only=True)
df = con.execute("SELECT * FROM mart_rep_value_insights").fetchdf()
con.close()

# -- PREP -------------------------------------------------------------
# Adjust these column names if your mart uses different naming
new_hires = df[
    (df["is_new_hire"] == True) &
    (df["time_to_first_deal_days_clean"].notna()) &
    (df["dq_negative_time_to_first_deal"] != True)
].copy()

print(f"Total reps: {len(df)}")
print(f"Clean new hires: {len(new_hires)}")
print()


# =====================================================================
# BRANCH 1: ONBOARDING — CORRELATIONS
# =====================================================================

print("=" * 60)
print("BRANCH 1: ONBOARDING CORRELATIONS")
print("=" * 60)

corr_cols = [
    "calls_listened_by_manager",
    "peer_calls_listened",
    "deal_board_access_count",
    "interactivity_score",
    "gong_engagement_index",
]

for col in corr_cols:
    r, p = stats.pearsonr(new_hires[col], new_hires["time_to_first_deal_days_clean"])
    sig = "***" if p < 0.001 else "**" if p < 0.01 else "*" if p < 0.05 else ""
    print(f"  {col:40s}  r = {r:+.3f}   p = {p:.4f}  {sig}")

print()


# =====================================================================
# BRANCH 1: ONBOARDING — SIMPLE REGRESSION
# =====================================================================

print("=" * 60)
print("BRANCH 1: OLS REGRESSION — Time to First Deal")
print("=" * 60)

import statsmodels.api as sm

X = new_hires[["calls_listened_by_manager", "peer_calls_listened", "deal_board_access_count"]].copy()
X = sm.add_constant(X)
y = new_hires["time_to_first_deal_days_clean"]

model = sm.OLS(y, X).fit()
print(model.summary())
print()


# =====================================================================
# BRANCH 1: CHART — Ramp Time by Adoption Tier (Bar Chart)
# =====================================================================

tier_ramp = (
    new_hires
    .groupby("gong_adoption_tier_new_hires_only")["time_to_first_deal_days_clean"]
    .agg(["median", "mean", "count"])
    .reset_index()
)
tier_ramp.columns = ["tier", "median_days", "mean_days", "n"]

fig, ax = plt.subplots(figsize=(8, 5))
colors = ["#ef4444", "#f97316", "#22c55e", "#16a34a"]
bars = ax.bar(tier_ramp["tier"].astype(str), tier_ramp["median_days"], color=colors, width=0.6, edgecolor="white", linewidth=0.5)

for bar, row in zip(bars, tier_ramp.itertuples()):
    ax.text(bar.get_x() + bar.get_width()/2, bar.get_height() + 0.8,
            f"{row.median_days:.0f} days", ha="center", va="bottom", fontsize=11, fontweight="bold")
    ax.text(bar.get_x() + bar.get_width()/2, bar.get_height() - 3,
            f"n={row.n}", ha="center", va="top", fontsize=9, color="white", alpha=0.8)

# Add the "days saved" annotation
gap = tier_ramp.iloc[0]["median_days"] - tier_ramp.iloc[-1]["median_days"]
ax.annotate(
    f"  {gap:.0f} fewer days\n  to first deal",
    xy=(3.3, tier_ramp.iloc[-1]["median_days"]),
    xytext=(3.5, tier_ramp.iloc[0]["median_days"] - 2),
    fontsize=10, color="#16a34a", fontweight="bold",
    arrowprops=dict(arrowstyle="<->", color="#16a34a", lw=2),
)

ax.set_xlabel("Gong Adoption Tier (1 = Lowest, 4 = Highest)", fontsize=11)
ax.set_ylabel("Median Days to First Deal", fontsize=11)
ax.set_title("New Hire Ramp Time by Gong Adoption", fontsize=14, fontweight="bold")
ax.set_ylim(0, max(tier_ramp["median_days"]) + 10)
ax.spines["top"].set_visible(False)
ax.spines["right"].set_visible(False)
plt.tight_layout()
plt.savefig(f"{OUTPUT_DIR}/branch1_ramp_by_tier.png", dpi=150, bbox_inches="tight")
print(f"Saved: {OUTPUT_DIR}/branch1_ramp_by_tier.png")


# =====================================================================
# BRANCH 1: CHART — Coaching Scatter Plot
# =====================================================================

fig, ax = plt.subplots(figsize=(8, 5))
ax.scatter(
    new_hires["calls_listened_by_manager"],
    new_hires["time_to_first_deal_days_clean"],
    alpha=0.4, s=30, color="#6366f1", edgecolors="white", linewidth=0.3,
)
# Trend line
z = np.polyfit(new_hires["calls_listened_by_manager"], new_hires["time_to_first_deal_days_clean"], 1)
p = np.poly1d(z)
x_line = np.linspace(new_hires["calls_listened_by_manager"].min(), new_hires["calls_listened_by_manager"].max(), 100)
ax.plot(x_line, p(x_line), color="#ef4444", linewidth=2, linestyle="--")

r_val = stats.pearsonr(new_hires["calls_listened_by_manager"], new_hires["time_to_first_deal_days_clean"])[0]
ax.text(0.95, 0.95, f"r = {r_val:.2f}", transform=ax.transAxes, ha="right", va="top",
        fontsize=12, fontweight="bold", color="#ef4444",
        bbox=dict(boxstyle="round,pad=0.3", facecolor="white", edgecolor="#ef4444", alpha=0.9))

ax.set_xlabel("Manager Calls Listened (Coaching Intensity)", fontsize=11)
ax.set_ylabel("Days to First Deal", fontsize=11)
ax.set_title("Manager Coaching Accelerates New Hire Ramp", fontsize=14, fontweight="bold")
ax.spines["top"].set_visible(False)
ax.spines["right"].set_visible(False)
plt.tight_layout()
plt.savefig(f"{OUTPUT_DIR}/branch1_coaching_scatter.png", dpi=150, bbox_inches="tight")
print(f"Saved: {OUTPUT_DIR}/branch1_coaching_scatter.png")


# =====================================================================
# BRANCH 2: CHART — Revenue Delta by Adoption Tier (Bar Chart)
# =====================================================================

tier_rev = (
    df
    .groupby("gong_adoption_tier")["delta_revenue_per_rep_reported"]
    .agg(["mean", "median", "count"])
    .reset_index()
)
tier_rev.columns = ["tier", "mean_delta", "median_delta", "n"]

fig, ax = plt.subplots(figsize=(8, 5))
colors = ["#ef4444" if v < 0 else "#22c55e" for v in tier_rev["mean_delta"]]
bars = ax.bar(tier_rev["tier"].astype(str), tier_rev["mean_delta"], color=colors, width=0.6, edgecolor="white", linewidth=0.5)

for bar, row in zip(bars, tier_rev.itertuples()):
    offset = 400 if row.mean_delta >= 0 else -400
    va = "bottom" if row.mean_delta >= 0 else "top"
    ax.text(bar.get_x() + bar.get_width()/2, bar.get_height() + offset,
            f"${row.mean_delta:+,.0f}", ha="center", va=va, fontsize=11, fontweight="bold")

# Gap annotation
gap = tier_rev.iloc[-1]["mean_delta"] - tier_rev.iloc[0]["mean_delta"]
ax.text(0.98, 0.02, f"Per-rep gap: ${gap:,.0f}/quarter\n(${gap*4:,.0f}/year)",
        transform=ax.transAxes, ha="right", va="bottom",
        fontsize=11, fontweight="bold", color="#16a34a",
        bbox=dict(boxstyle="round,pad=0.4", facecolor="#f0fdf4", edgecolor="#16a34a", alpha=0.9))

ax.axhline(y=0, color="gray", linewidth=0.8, linestyle="-")
ax.set_xlabel("Gong Adoption Tier (1 = Lowest, 4 = Highest)", fontsize=11)
ax.set_ylabel("Avg Revenue Change per Rep (Q3 → Q4)", fontsize=11)
ax.set_title("Revenue Impact by Gong Adoption Level", fontsize=14, fontweight="bold")
ax.spines["top"].set_visible(False)
ax.spines["right"].set_visible(False)
plt.tight_layout()
plt.savefig(f"{OUTPUT_DIR}/branch2_revenue_by_tier.png", dpi=150, bbox_inches="tight")
print(f"Saved: {OUTPUT_DIR}/branch2_revenue_by_tier.png")


# =====================================================================
# BRANCH 2: CHART — New Pitch Adoption vs Revenue Delta
# =====================================================================

df["pitch_quartile"] = pd.qcut(df["new_pitch_share"], 4, labels=[1, 2, 3, 4])

pitch_rev = (
    df
    .groupby("pitch_quartile", observed=True)
    .agg(
        avg_delta=("delta_revenue_per_rep_reported", "mean"),
        avg_pitch_share=("new_pitch_share", "mean"),
        n=("rep_id", "count"),
    )
    .reset_index()
)

fig, ax = plt.subplots(figsize=(8, 5))
colors = ["#ef4444" if v < 0 else "#22c55e" for v in pitch_rev["avg_delta"]]
bars = ax.bar(pitch_rev["pitch_quartile"].astype(str), pitch_rev["avg_delta"], color=colors, width=0.6, edgecolor="white", linewidth=0.5)

for bar, row in zip(bars, pitch_rev.itertuples()):
    offset = 400 if row.avg_delta >= 0 else -400
    va = "bottom" if row.avg_delta >= 0 else "top"
    ax.text(bar.get_x() + bar.get_width()/2, bar.get_height() + offset,
            f"${row.avg_delta:+,.0f}", ha="center", va=va, fontsize=11, fontweight="bold")
    ax.text(bar.get_x() + bar.get_width()/2, 200 if row.avg_delta >= 0 else -200,
            f"avg share: {row.avg_pitch_share:.0%}", ha="center", va="bottom" if row.avg_delta >= 0 else "top",
            fontsize=8, color="gray")

ax.axhline(y=0, color="gray", linewidth=0.8, linestyle="-")
ax.set_xlabel("New Pitch Adoption Quartile (1 = Lowest, 4 = Highest)", fontsize=11)
ax.set_ylabel("Avg Revenue Change per Rep (Q3 → Q4)", fontsize=11)
ax.set_title("Reps Who Adopted New Messaging Outperformed", fontsize=14, fontweight="bold")
ax.spines["top"].set_visible(False)
ax.spines["right"].set_visible(False)
plt.tight_layout()
plt.savefig(f"{OUTPUT_DIR}/branch2_pitch_adoption.png", dpi=150, bbox_inches="tight")
print(f"Saved: {OUTPUT_DIR}/branch2_pitch_adoption.png")


# =====================================================================
# SUMMARY TABLE — For the What If slide
# =====================================================================

print()
print("=" * 60)
print("PROJECTION INPUTS")
print("=" * 60)

tier_deltas = df.groupby("gong_adoption_tier")["delta_revenue_per_rep_reported"].mean()
top_half_lift = tier_deltas[tier_deltas.index >= 3].mean()
bottom_half_lift = tier_deltas[tier_deltas.index <= 2].mean()

print(f"  Avg quarterly lift — top-half adopters (tier 3-4):    ${top_half_lift:+,.0f}")
print(f"  Avg quarterly lift — bottom-half adopters (tier 1-2): ${bottom_half_lift:+,.0f}")
print(f"  New hire % of population: {len(new_hires)/len(df):.1%}")
print(f"  Avg ramp time (top tier new hires): {new_hires[new_hires['gong_adoption_tier_new_hires_only']==4]['time_to_first_deal_days_clean'].median():.0f} days")
print(f"  Avg ramp time (bottom tier new hires): {new_hires[new_hires['gong_adoption_tier_new_hires_only']==1]['time_to_first_deal_days_clean'].median():.0f} days")
print()

scenarios = [
    ("Conservative", 5000, 0.40),
    ("Base", 5000, 0.50),
    ("Optimistic", 5000, 0.65),
]

print(f"  {'Scenario':<15} {'Reps':>6} {'% Top Half':>10} {'Annual Impact':>15}")
print(f"  {'-'*50}")
for name, reps, pct_top in scenarios:
    top_reps = reps * pct_top
    bottom_reps = reps * (1 - pct_top)
    annual = (top_reps * top_half_lift + bottom_reps * bottom_half_lift) * 4
    print(f"  {name:<15} {reps:>6,} {pct_top:>9.0%} ${annual:>14,.0f}")

print()
print("Done. Charts saved to:", OUTPUT_DIR)
