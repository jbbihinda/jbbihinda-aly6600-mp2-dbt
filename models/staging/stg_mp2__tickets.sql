-- Staging: one row per support ticket. Cleaning, renaming and casting only.

with source as (

    select * from {{ source('mp2', 'mp2_tickets') }}

),

renamed as (

    select
        cast(ticket_id as {{ dbt.type_int() }})               as ticket_id,
        cast(account_id as {{ dbt.type_int() }})              as account_id,
        cast(opened_at as {{ dbt.type_timestamp() }})         as opened_at,
        cast(closed_at as {{ dbt.type_timestamp() }})         as closed_at,
        -- Raw values: 'High', 'high', 'URGENT', 'Medium', 'Low'
        lower(trim(priority))                                  as priority,
        trim(category)                                         as category,
        -- Raw values: 'open', 'closed', 'Closed', 'resolved'
        lower(trim(status))                                    as ticket_status,
        cast(updated_at as {{ dbt.type_timestamp() }})        as updated_at

    from source

)

select * from renamed
