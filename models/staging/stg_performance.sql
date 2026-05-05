with source as (

    select * from {{ ref('raw_performance') }}

),

normalized as (

    select
        rep_id,
        lower(trim(new_hire)) = 'yes' as is_new_hire,
        deal_size_q3::double as deal_size_q3,
        deal_size_q4::double as deal_size_q4,
        num_deals_q3::double as num_deals_q3,
        num_deals_q4::double as num_deals_q4,
        revenue_per_rep_q3::double as revenue_per_rep_q3,
        revenue_per_rep_q4::double as revenue_per_rep_q4,
        time_to_first_deal_days::double as time_to_first_deal_days

    from source

)

select * from normalized
