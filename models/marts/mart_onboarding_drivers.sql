-- New hires only: ramp outcome + Gong driver metrics by adoption tier (slide-ready aggregates).
select
    gong_adoption_tier,
    count(*) as rep_count,
    count(time_to_first_deal_days_clean) as rep_count_with_ramp_time,
    avg(time_to_first_deal_days_clean) as avg_time_to_first_deal_days,
    median(time_to_first_deal_days_clean) as median_time_to_first_deal_days,
    avg(manager_calls_listened) as avg_manager_calls_listened,
    avg(peer_calls_listened) as avg_peer_calls_listened,
    avg(deal_board_accesses) as avg_deal_board_accesses,
    avg(interactivity_score) as avg_interactivity_score,
    avg(gong_engagement_index) as avg_gong_engagement_index

from {{ ref('mart_rep_value_insights') }}
where is_new_hire
group by gong_adoption_tier
order by gong_adoption_tier
