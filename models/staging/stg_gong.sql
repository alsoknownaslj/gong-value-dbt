with source as (

    select * from {{ ref('raw_gong') }}

),

normalized as (

    select
        rep_id,
        manager_calls_listened::integer as manager_calls_listened,
        peer_calls_listened::integer as peer_calls_listened,
        deal_board_accesses::integer as deal_board_accesses,
        interactivity_score::double as interactivity_score,
        longest_monologue_min::double as longest_monologue_min,
        competitor_mentions::integer as competitor_mentions,
        new_pitch_uses::integer as new_pitch_uses,
        old_pitch_uses::integer as old_pitch_uses

    from source

)

select * from normalized
