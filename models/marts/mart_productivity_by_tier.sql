-- All reps: productivity deltas and pitch mix by Gong adoption tier (slide-ready aggregates).
select
    gong_adoption_tier,
    count(*) as rep_count,
    avg(delta_revenue_per_rep_reported) as avg_delta_revenue_per_rep_reported,
    median(delta_revenue_per_rep_reported) as median_delta_revenue_per_rep_reported,
    avg(delta_implied_revenue_q4_winsor_vs_q3) as avg_delta_implied_revenue_winsor_vs_q3,
    avg(delta_deal_size_q4_winsor) as avg_delta_deal_size_q4_winsor,
    avg(delta_num_deals_q4_winsor) as avg_delta_num_deals_q4_winsor,
    avg(new_pitch_share) as avg_new_pitch_share

from {{ ref('mart_rep_value_insights') }}
group by gong_adoption_tier
order by gong_adoption_tier
