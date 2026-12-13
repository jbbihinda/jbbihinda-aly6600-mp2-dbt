-- Staging: one row per user. Cleaning, renaming and casting only.

with source as (

    select * from {{ source('mp2', 'mp2_users') }}

),

renamed as (

    select
        cast(user_id as {{ dbt.type_int() }})                 as user_id,
        cast(account_id as {{ dbt.type_int() }})              as account_id,
        lower(trim(email))                                     as email,
        -- Raw values mix 'admin' (75) and 'Admin' (74)
        lower(trim(role))                                      as user_role,
        cast(created_at as date)                               as created_on,
        cast(last_login as date)                               as last_login_on,
        cast(updated_at as {{ dbt.type_timestamp() }})        as updated_at

    from source

)

select * from renamed
