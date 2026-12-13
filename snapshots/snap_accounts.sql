{#
  SCD Type 2 history of account attributes (industry, region, company name).

  Strategy: TIMESTAMP on updated_at.
  Unlike subscriptions, the accounts table supports it: every one of the 60
  rows has updated_at on or after signup_date, so updated_at moves forward
  when the row changes. Timestamp is also cheaper than check here because it
  compares one column instead of every attribute. If account updated_at ever
  starts behaving like the subscription table's, switch this to check.
#}

{% snapshot snap_accounts %}

{{
    config(
        schema='snapshots',
        unique_key='account_id',
        strategy='timestamp',
        updated_at='updated_at'
    )
}}

select
    account_id,
    company_name,
    industry,
    region,
    signup_date,
    updated_at

from {{ ref('stg_mp2__accounts') }}

{% endsnapshot %}
