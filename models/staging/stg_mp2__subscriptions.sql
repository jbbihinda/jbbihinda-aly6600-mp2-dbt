-- Staging: one row per subscription. Cleaning, renaming and casting only.

with source as (

    select * from {{ source('mp2', 'mp2_subscriptions') }}

),

renamed as (

    select
        cast(subscription_id as {{ dbt.type_int() }})          as subscription_id,
        cast(account_id as {{ dbt.type_int() }})               as account_id,
        trim(plan)                                              as plan_tier,
        cast(seats as {{ dbt.type_int() }})                     as seat_count,

        -- 99999 is a placeholder (see dbt_project.yml vars), so it becomes NULL
        -- and is flagged, rather than being summed as real revenue.
        case
            when mrr = {{ var('mrr_placeholder_value') }} then null
            else cast(mrr as {{ dbt.type_numeric() }})
        end                                                     as mrr_amount,
        (mrr = {{ var('mrr_placeholder_value') }})              as is_mrr_placeholder,

        -- Raw values mix 'active' (38 rows) and 'Active' (20 rows)
        lower(trim(status))                                     as subscription_status,
        cast(started_at as date)                                as started_on,
        -- Not trusted for change tracking: 8 rows were "updated" before they started
        cast(updated_at as {{ dbt.type_timestamp() }})          as updated_at

    from source

)

select * from renamed
