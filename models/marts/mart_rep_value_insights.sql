-- Analyst-facing wide table for onboarding + productivity analyses and exports to BI.
select
    rep_id,
    is_new_hire,

    -- Raw performance
    deal_size_q3,
    deal_size_q4,
    num_deals_q3,
    num_deals_q4,
    revenue_per_rep_q3,
    revenue_per_rep_q4,
    time_to_first_deal_days,

    -- Cleaned / derived performance
    deal_size_q4_winsor,
    num_deals_q4_winsor,
    time_to_first_deal_days_clean,
    implied_revenue_q3,
    implied_revenue_q4_raw,
    implied_revenue_q4_winsor,

    delta_revenue_per_rep_reported,
    delta_implied_revenue_raw,
    delta_implied_revenue_q4_winsor_vs_q3,
    delta_deal_size_q4_winsor,
    delta_num_deals_q4_winsor,

    -- Gong usage
    manager_calls_listened,
    peer_calls_listened,
    deal_board_accesses,
    interactivity_score,
    longest_monologue_min,
    competitor_mentions,
    new_pitch_uses,
    old_pitch_uses,
    new_pitch_share,
    gong_engagement_index,
    gong_adoption_tier,
    gong_adoption_tier_new_hires_only,

    -- Data quality
    dq_negative_time_to_first_deal,
    dq_deal_size_q4_winsorized,
    dq_num_deals_q4_winsorized,
    dq_revenue_impl_mismatch_q3,
    dq_revenue_impl_mismatch_q4,

    -- Bounds used (for methodology transparency)
    deal_size_q4_p01,
    deal_size_q4_p99,
    num_deals_q4_p01,
    num_deals_q4_p99

from {{ ref('int_rep_enriched') }}
