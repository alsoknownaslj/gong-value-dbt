-- Ad-hoc rollup for methodology / appendix (`dbt compile --select 01_cohort_quality_summary`, then execute compiled SQL in DuckDB).
select
    count(*) as reps,

    sum(case when is_new_hire then 1 else 0 end) as new_hires,

    sum(case when dq_negative_time_to_first_deal then 1 else 0 end)
        as dq_negative_time_to_first_deal_rows,

    sum(case when dq_deal_size_q4_winsorized then 1 else 0 end)
        as dq_deal_size_q4_winsor_touched_rows,

    sum(case when dq_num_deals_q4_winsorized then 1 else 0 end)
        as dq_num_deals_q4_winsor_touched_rows,

    sum(case when dq_revenue_impl_mismatch_q4 then 1 else 0 end)
        as dq_revenue_impl_mismatch_q4_rows,

    sum(case when dq_revenue_impl_mismatch_q3 then 1 else 0 end)
        as dq_revenue_impl_mismatch_q3_rows

from {{ ref('mart_rep_value_insights') }}
