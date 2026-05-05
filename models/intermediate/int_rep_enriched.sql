with bounds as (

    select * from {{ ref('int_metric_bounds') }}

),

perf as (

    select * from {{ ref('stg_performance') }}

),

gong as (

    select * from {{ ref('stg_gong') }}

),

joined as (

    select
        perf.rep_id,
        perf.is_new_hire,
        perf.deal_size_q3,
        perf.deal_size_q4,
        perf.num_deals_q3,
        perf.num_deals_q4,
        perf.revenue_per_rep_q3,
        perf.revenue_per_rep_q4,
        perf.time_to_first_deal_days,

        gong.manager_calls_listened,
        gong.peer_calls_listened,
        gong.deal_board_accesses,
        gong.interactivity_score,
        gong.longest_monologue_min,
        gong.competitor_mentions,
        gong.new_pitch_uses,
        gong.old_pitch_uses,

        bounds.deal_size_q4_p99,
        bounds.deal_size_q4_p01,
        bounds.num_deals_q4_p99,
        bounds.num_deals_q4_p01

    from perf
    inner join gong on perf.rep_id = gong.rep_id
    cross join bounds

),

scored as (

    select
        *,

        least(
            greatest(deal_size_q4, deal_size_q4_p01),
            deal_size_q4_p99
        ) as deal_size_q4_winsor,

        least(
            greatest(num_deals_q4, num_deals_q4_p01),
            num_deals_q4_p99
        ) as num_deals_q4_winsor,

        case
            when time_to_first_deal_days is null then null
            when time_to_first_deal_days < 0 then null
            else time_to_first_deal_days
        end as time_to_first_deal_days_clean,

        coalesce(time_to_first_deal_days < 0, false) as dq_negative_time_to_first_deal,

        coalesce(deal_size_q4 > deal_size_q4_p99, false)
            or coalesce(deal_size_q4 < deal_size_q4_p01, false) as dq_deal_size_q4_winsorized,

        coalesce(num_deals_q4 > num_deals_q4_p99, false)
            or coalesce(num_deals_q4 < num_deals_q4_p01, false) as dq_num_deals_q4_winsorized,

        deal_size_q3 * num_deals_q3 as implied_revenue_q3,
        deal_size_q4 * num_deals_q4 as implied_revenue_q4_raw,

        (
            deal_size_q4_winsor * num_deals_q4_winsor
        ) as implied_revenue_q4_winsor,

        abs(deal_size_q4 * num_deals_q4 - revenue_per_rep_q4)
            / nullif(abs(revenue_per_rep_q4), 0) > {{ var('revenue_mismatch_pct_threshold') }}
            as dq_revenue_impl_mismatch_q4,

        abs(deal_size_q3 * num_deals_q3 - revenue_per_rep_q3)
            / nullif(abs(revenue_per_rep_q3), 0) > {{ var('revenue_mismatch_pct_threshold') }}
            as dq_revenue_impl_mismatch_q3,

        (
            manager_calls_listened
            + peer_calls_listened
            + deal_board_accesses
            + interactivity_score * 50.0
        ) as gong_engagement_index

    from joined

),

tiered as (

    select
        *,
        ntile(4) over (order by gong_engagement_index) as gong_adoption_tier,
        new_pitch_uses::float / nullif(new_pitch_uses + old_pitch_uses, 0) as new_pitch_share

    from scored

),

final as (

    select
        *,

        revenue_per_rep_q4 - revenue_per_rep_q3 as delta_revenue_per_rep_reported,

        implied_revenue_q4_raw - implied_revenue_q3 as delta_implied_revenue_raw,

        implied_revenue_q4_winsor - implied_revenue_q3 as delta_implied_revenue_q4_winsor_vs_q3,

        deal_size_q4_winsor - deal_size_q3 as delta_deal_size_q4_winsor,

        num_deals_q4_winsor - num_deals_q3 as delta_num_deals_q4_winsor,

        case
            when is_new_hire then gong_adoption_tier
        end as gong_adoption_tier_new_hires_only

    from tiered

)

select * from final
