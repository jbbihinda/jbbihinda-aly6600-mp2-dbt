-- Staging: one row per account. Cleaning, renaming and casting only.

with source as (

    select * from {{ source('mp2', 'mp2_accounts') }}

),

renamed as (

    select
        cast(account_id as {{ dbt.type_int() }})              as account_id,
        trim(company_name)                                     as company_name,
        -- 4 accounts have a blank industry; label them so they still show up in group-bys
        coalesce(nullif(trim(industry), ''), 'Unknown')        as industry,
        -- 'NA' means North America here, not "not available"
        upper(trim(region))                                    as region,
        cast(signup_date as date)                              as signup_date,
        cast(updated_at as {{ dbt.type_timestamp() }})         as updated_at

    from source

)

select * from renamed
