-- Global winsorization thresholds from the pilot cohort (robust to fat-tail entry errors).
select
    quantile_cont(deal_size_q4, {{ var('winsor_upper_quantile') }}) as deal_size_q4_p99,
    quantile_cont(deal_size_q4, {{ var('winsor_lower_quantile') }}) as deal_size_q4_p01,
    quantile_cont(num_deals_q4, {{ var('winsor_upper_quantile') }}) as num_deals_q4_p99,
    quantile_cont(num_deals_q4, {{ var('winsor_lower_quantile') }}) as num_deals_q4_p01

from {{ ref('stg_performance') }}
