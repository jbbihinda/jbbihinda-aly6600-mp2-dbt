-- Mart: subscription fact, one row per subscription. Joins to dim_accounts on account_id.
-- mrr_amount is NULL where the source held the 99999 placeholder.

select
    subscription_id,
    account_id,
    plan_tier,
    seat_count,
    mrr_amount,
    is_mrr_placeholder,
    subscription_status,
    (subscription_status = 'active')  as is_active,
    started_on

from {{ ref('stg_mp2__subscriptions') }}
