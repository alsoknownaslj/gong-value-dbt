-- ============================================================
-- GONG VALUE INSIGHTS — ANALYSIS QUERIES
-- ============================================================
-- These go in the analyses/ folder of the dbt project.
-- They query mart_rep_value_insights in DuckDB.
-- Run with: dbt compile then execute the compiled SQL,
-- or query DuckDB directly.
--
-- NOTE: Column names below reference the mart as described
-- in the dbt project. If your mart uses different names,
-- adjust accordingly. The comments explain what each
-- column should contain so you can map them.
-- ============================================================


-- ============================================================
-- BRANCH 1: ONBOARDING EFFICIENCY (NEW HIRES ONLY)
-- ============================================================

-- ----- 1A: Time to first deal by Gong adoption tier ----------
-- This is the headline chart for Value Slide 1.
-- Expect: top-tier adopters ramp ~15 days faster than bottom tier.

SELECT
    gong_adoption_tier_new_hires_only AS adoption_tier,
    COUNT(*) AS num_reps,
    ROUND(AVG(time_to_first_deal_days_clean), 1) AS avg_days_to_first_deal,
    ROUND(MEDIAN(time_to_first_deal_days_clean), 1) AS median_days_to_first_deal,
    ROUND(STDDEV(time_to_first_deal_days_clean), 1) AS stddev_days
FROM mart_rep_value_insights
WHERE is_new_hire = TRUE
  AND time_to_first_deal_days_clean IS NOT NULL
  AND COALESCE(dq_negative_time_to_first_deal, FALSE) = FALSE
GROUP BY gong_adoption_tier_new_hires_only
ORDER BY adoption_tier;


-- ----- 1B: Coaching intensity vs ramp time --------------------
-- Scatter plot data: each point is a new hire.
-- Use for the supporting viz on Value Slide 1.

SELECT
    rep_id,
    calls_listened_by_manager,
    peer_calls_listened,
    deal_board_access_count,
    interactivity_score,
    gong_engagement_index,
    gong_adoption_tier_new_hires_only AS adoption_tier,
    time_to_first_deal_days_clean
FROM mart_rep_value_insights
WHERE is_new_hire = TRUE
  AND time_to_first_deal_days_clean IS NOT NULL
  AND COALESCE(dq_negative_time_to_first_deal, FALSE) = FALSE
ORDER BY rep_id;


-- ----- 1C: Correlation inputs (for Python/scipy) -------------
-- Pull the raw vectors to compute Pearson r in Python.
-- Key correlations to run:
--   calls_listened_by_manager vs time_to_first_deal  (expect r ≈ -0.44)
--   peer_calls_listened vs time_to_first_deal        (expect r ≈ -0.24)
--   deal_board_access_count vs time_to_first_deal    (expect r ≈ -0.42)
--   gong_engagement_index vs time_to_first_deal      (expect r ≈ -0.40)
-- All should be negative (more engagement → fewer days).
-- Use query 1B output for this — same data.


-- ----- 1D: Onboarding value quantification -------------------
-- Calculate the "days saved" and convert to revenue.

WITH tier_stats AS (
    SELECT
        gong_adoption_tier_new_hires_only AS adoption_tier,
        AVG(time_to_first_deal_days_clean) AS avg_days
    FROM mart_rep_value_insights
    WHERE is_new_hire = TRUE
      AND time_to_first_deal_days_clean IS NOT NULL
      AND COALESCE(dq_negative_time_to_first_deal, FALSE) = FALSE
    GROUP BY gong_adoption_tier_new_hires_only
),
gap AS (
    SELECT
        MAX(CASE WHEN adoption_tier = 1 THEN avg_days END) AS bottom_tier_days,
        MAX(CASE WHEN adoption_tier = 4 THEN avg_days END) AS top_tier_days
    FROM tier_stats
)
SELECT
    ROUND(bottom_tier_days, 1) AS bottom_tier_avg_days,
    ROUND(top_tier_days, 1) AS top_tier_avg_days,
    ROUND(bottom_tier_days - top_tier_days, 1) AS days_saved_top_vs_bottom,
    -- Convert to revenue: avg daily revenue per rep from Q4
    -- (total Q4 revenue / ~90 selling days in a quarter)
    ROUND((SELECT AVG(revenue_per_rep_q4) FROM mart_rep_value_insights) / 90, 2) AS avg_daily_revenue_per_rep,
    ROUND(
        (bottom_tier_days - top_tier_days) *
        ((SELECT AVG(revenue_per_rep_q4) FROM mart_rep_value_insights) / 90),
        0
    ) AS revenue_value_of_faster_ramp_per_new_hire
FROM gap;


-- ============================================================
-- BRANCH 2: SALES PRODUCTIVITY (ALL REPS)
-- ============================================================

-- ----- 2A: Revenue delta by Gong adoption tier ---------------
-- This is the headline chart for Value Slide 2.
-- Expect: clear staircase — tier 1 ≈ -$10K, tier 4 ≈ +$5.5K.

SELECT
    gong_adoption_tier,
    COUNT(*) AS num_reps,
    ROUND(AVG(delta_revenue_per_rep_reported), 0) AS avg_revenue_delta,
    ROUND(MEDIAN(delta_revenue_per_rep_reported), 0) AS median_revenue_delta,
    ROUND(STDDEV(delta_revenue_per_rep_reported), 0) AS stddev_revenue_delta,
    ROUND(AVG(revenue_per_rep_q3), 0) AS avg_q3_baseline,
    ROUND(AVG(revenue_per_rep_q4), 0) AS avg_q4_revenue
FROM mart_rep_value_insights
GROUP BY gong_adoption_tier
ORDER BY gong_adoption_tier;


-- ----- 2B: Revenue delta by tier, split by new hire ----------
-- Check whether the Gong effect holds for both populations.

SELECT
    gong_adoption_tier,
    is_new_hire,
    COUNT(*) AS num_reps,
    ROUND(AVG(delta_revenue_per_rep_reported), 0) AS avg_revenue_delta,
    ROUND(MEDIAN(delta_revenue_per_rep_reported), 0) AS median_revenue_delta
FROM mart_rep_value_insights
GROUP BY gong_adoption_tier, is_new_hire
ORDER BY gong_adoption_tier, is_new_hire;


-- ----- 2C: New pitch adoption vs performance -----------------
-- Does adopting the new sales messaging drive better outcomes?
-- Expect: clear positive relationship.

SELECT
    NTILE(4) OVER (ORDER BY new_pitch_share) AS pitch_adoption_quartile,
    *
FROM (
    SELECT
        NTILE(4) OVER (ORDER BY new_pitch_share) AS pitch_quartile,
        COUNT(*) OVER (PARTITION BY NTILE(4) OVER (ORDER BY new_pitch_share)) AS num_reps,
        AVG(delta_revenue_per_rep_reported) OVER (PARTITION BY NTILE(4) OVER (ORDER BY new_pitch_share)) AS avg_revenue_delta,
        AVG(new_pitch_share) OVER (PARTITION BY NTILE(4) OVER (ORDER BY new_pitch_share)) AS avg_new_pitch_share
    FROM mart_rep_value_insights
    LIMIT 1
);
-- NOTE: Window-in-window can be tricky in DuckDB. 
-- Simpler version below — use this one:

WITH pitch_tiers AS (
    SELECT
        *,
        NTILE(4) OVER (ORDER BY new_pitch_share) AS pitch_quartile
    FROM mart_rep_value_insights
)
SELECT
    pitch_quartile,
    COUNT(*) AS num_reps,
    ROUND(AVG(new_pitch_share), 3) AS avg_new_pitch_share,
    ROUND(AVG(delta_revenue_per_rep_reported), 0) AS avg_revenue_delta,
    ROUND(MEDIAN(delta_revenue_per_rep_reported), 0) AS median_revenue_delta,
    ROUND(AVG(deal_size_q4_winsor), 0) AS avg_q4_deal_size_winsor
FROM pitch_tiers
GROUP BY pitch_quartile
ORDER BY pitch_quartile;


-- ----- 2D: Conversation quality vs deal outcomes -------------
-- Does listening more (higher interactivity, shorter monologues)
-- correlate with better outcomes?

WITH interact_tiers AS (
    SELECT
        *,
        NTILE(4) OVER (ORDER BY interactivity_score) AS interact_quartile
    FROM mart_rep_value_insights
)
SELECT
    interact_quartile,
    COUNT(*) AS num_reps,
    ROUND(AVG(interactivity_score), 3) AS avg_interactivity,
    ROUND(AVG(longest_monologue_min), 2) AS avg_longest_monologue,
    ROUND(AVG(delta_revenue_per_rep_reported), 0) AS avg_revenue_delta,
    ROUND(AVG(deal_size_q4_winsor), 0) AS avg_q4_deal_size_winsor
FROM interact_tiers
GROUP BY interact_quartile
ORDER BY interact_quartile;


-- ----- 2E: Scatter plot data for engagement vs revenue delta --
-- For the supporting viz. Each point is a rep.

SELECT
    rep_id,
    is_new_hire,
    gong_engagement_index,
    gong_adoption_tier,
    new_pitch_share,
    interactivity_score,
    calls_listened_by_manager,
    peer_calls_listened,
    delta_revenue_per_rep_reported,
    revenue_per_rep_q3,
    revenue_per_rep_q4,
    deal_size_q4_winsor,
    num_deals_q4_winsor
FROM mart_rep_value_insights
ORDER BY rep_id;


-- ----- 2F: Productivity lift quantification ------------------
-- Calculate the per-rep revenue gap between top and bottom tier.

WITH tier_stats AS (
    SELECT
        gong_adoption_tier,
        AVG(delta_revenue_per_rep_reported) AS avg_delta
    FROM mart_rep_value_insights
    GROUP BY gong_adoption_tier
)
SELECT
    ROUND(MAX(CASE WHEN gong_adoption_tier = 4 THEN avg_delta END), 0) AS top_tier_avg_delta,
    ROUND(MAX(CASE WHEN gong_adoption_tier = 1 THEN avg_delta END), 0) AS bottom_tier_avg_delta,
    ROUND(
        MAX(CASE WHEN gong_adoption_tier = 4 THEN avg_delta END) -
        MAX(CASE WHEN gong_adoption_tier = 1 THEN avg_delta END),
        0
    ) AS per_rep_revenue_gap_top_vs_bottom,
    -- Annualized: multiply quarterly gap by 4
    ROUND(
        (MAX(CASE WHEN gong_adoption_tier = 4 THEN avg_delta END) -
         MAX(CASE WHEN gong_adoption_tier = 1 THEN avg_delta END)) * 4,
        0
    ) AS annualized_per_rep_gap
FROM tier_stats;


-- ============================================================
-- BRANCH 3: "WHAT IF" PROJECTION (5,000 REPS)
-- ============================================================

-- ----- 3A: Scenario model inputs -----------------------------
-- Pull the building blocks for the projection.

WITH adoption_distribution AS (
    SELECT
        gong_adoption_tier,
        COUNT(*) AS reps_in_tier,
        ROUND(COUNT(*) * 1.0 / SUM(COUNT(*)) OVER (), 3) AS pct_of_total,
        ROUND(AVG(delta_revenue_per_rep_reported), 0) AS avg_quarterly_delta
    FROM mart_rep_value_insights
    GROUP BY gong_adoption_tier
),
new_hire_stats AS (
    SELECT
        COUNT(*) AS total_new_hires,
        ROUND(COUNT(*) * 1.0 / (SELECT COUNT(*) FROM mart_rep_value_insights), 3) AS new_hire_pct,
        ROUND(AVG(time_to_first_deal_days_clean), 1) AS avg_ramp_days
    FROM mart_rep_value_insights
    WHERE is_new_hire = TRUE
      AND time_to_first_deal_days_clean IS NOT NULL
      AND COALESCE(dq_negative_time_to_first_deal, FALSE) = FALSE
),
overall AS (
    SELECT
        COUNT(*) AS total_reps,
        ROUND(AVG(revenue_per_rep_q3), 0) AS avg_baseline_quarterly_rev,
        ROUND(AVG(revenue_per_rep_q4), 0) AS avg_q4_quarterly_rev
    FROM mart_rep_value_insights
)
SELECT
    'adoption_distribution' AS source,
    a.gong_adoption_tier,
    a.reps_in_tier,
    a.pct_of_total,
    a.avg_quarterly_delta,
    NULL AS new_hire_pct,
    NULL AS avg_ramp_days,
    NULL AS avg_baseline_quarterly_rev
FROM adoption_distribution a
UNION ALL
SELECT
    'new_hire_stats',
    NULL, NULL, NULL, NULL,
    n.new_hire_pct,
    n.avg_ramp_days,
    NULL
FROM new_hire_stats n
UNION ALL
SELECT
    'overall',
    NULL, NULL, NULL, NULL, NULL, NULL,
    o.avg_baseline_quarterly_rev
FROM overall o
ORDER BY source, gong_adoption_tier;


-- ----- 3B: Projection scenarios ------------------------------
-- Three scenarios for 5,000-rep rollout.
-- Assumptions are hardcoded here — adjust as needed.
-- The key lever is: what % of reps reach top-half adoption (tier 3+4)?

WITH tier_deltas AS (
    SELECT
        gong_adoption_tier,
        AVG(delta_revenue_per_rep_reported) AS avg_quarterly_delta
    FROM mart_rep_value_insights
    GROUP BY gong_adoption_tier
),
scenario_inputs AS (
    SELECT
        -- Average quarterly lift for top-half adopters (tier 3 & 4)
        (SELECT AVG(avg_quarterly_delta) FROM tier_deltas WHERE gong_adoption_tier >= 3)
            AS avg_lift_top_half,
        -- Average quarterly lift for bottom-half (tier 1 & 2)  
        (SELECT AVG(avg_quarterly_delta) FROM tier_deltas WHERE gong_adoption_tier <= 2)
            AS avg_lift_bottom_half,
        -- Average quarterly lift across ALL tiers
        (SELECT AVG(avg_quarterly_delta) FROM tier_deltas)
            AS avg_lift_all_tiers
)
SELECT
    scenario,
    total_reps,
    pct_top_half_adopters,
    ROUND(reps_top_half * avg_lift_top_half * 4, 0) AS annual_revenue_from_top_half,
    ROUND(reps_bottom_half * avg_lift_bottom_half * 4, 0) AS annual_revenue_from_bottom_half,
    ROUND((reps_top_half * avg_lift_top_half + reps_bottom_half * avg_lift_bottom_half) * 4, 0)
        AS total_projected_annual_impact
FROM scenario_inputs,
LATERAL (
    VALUES
        ('Conservative', 5000, 0.40, 5000 * 0.40, 5000 * 0.60),
        ('Base',         5000, 0.50, 5000 * 0.50, 5000 * 0.50),
        ('Optimistic',   5000, 0.65, 5000 * 0.65, 5000 * 0.35)
) AS scenarios(scenario, total_reps, pct_top_half_adopters, reps_top_half, reps_bottom_half)
ORDER BY pct_top_half_adopters;


-- ============================================================
-- SUPPORTING: DATA QUALITY SUMMARY
-- ============================================================

-- ----- DQ1: Data quality flag counts -------------------------
-- For the methodology slide.

SELECT
    COUNT(*) AS total_reps,
    SUM(CASE WHEN is_new_hire THEN 1 ELSE 0 END) AS new_hires,
    SUM(CASE WHEN dq_negative_time_to_first_deal THEN 1 ELSE 0 END) AS negative_ramp_time_excluded,
    SUM(CASE WHEN deal_size_q4 != deal_size_q4_winsor THEN 1 ELSE 0 END) AS deal_size_winsorized,
    SUM(CASE WHEN num_deals_q4 != num_deals_q4_winsor THEN 1 ELSE 0 END) AS deal_count_winsorized,
    SUM(CASE WHEN dq_revenue_mismatch_q4 THEN 1 ELSE 0 END) AS revenue_mismatch_flagged
FROM mart_rep_value_insights;


-- ============================================================
-- SUPPORTING: ROBUSTNESS CHECK
-- ============================================================

-- ----- RC1: Same as 2A but with winsorized implied revenue ----
-- Use this to confirm the headline story holds under 
-- different metric definitions.

SELECT
    gong_adoption_tier,
    COUNT(*) AS num_reps,
    ROUND(AVG(delta_revenue_per_rep_reported), 0) AS avg_delta_reported,
    ROUND(AVG(delta_implied_revenue_q4_winsor_vs_q3), 0) AS avg_delta_winsorized,
    ROUND(MEDIAN(delta_revenue_per_rep_reported), 0) AS median_delta_reported,
    ROUND(MEDIAN(delta_implied_revenue_q4_winsor_vs_q3), 0) AS median_delta_winsorized
FROM mart_rep_value_insights
GROUP BY gong_adoption_tier
ORDER BY gong_adoption_tier;
