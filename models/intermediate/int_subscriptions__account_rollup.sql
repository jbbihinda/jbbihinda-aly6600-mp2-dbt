-- Intermediate: subscriptions reshaped from one row per subscription to one row
-- per account. 18 accounts hold 2-3 active subscriptions, so aggregating
-- here keeps the account dimension from fanning out.

with subscriptions as (

    select * from {{ ref('stg_mp2__subscriptions') }}

),

rolled_up as (

    select
        account_id,
        count(*)                                                                   as total_subscriptions,
        sum(case when subscription_status = 'active'  then 1 else 0 end)           as active_subscriptions,
        sum(case when subscription_status = 'churned' then 1 else 0 end)           as churned_subscriptions,
        -- NULL MRR (placeholder rows) is skipped by SUM, so this is known MRR only
        coalesce(sum(case when subscription_status = 'active' then mrr_amount end), 0)
                                                                                   as active_mrr,
        sum(case when subscription_status = 'active' and is_mrr_placeholder
                 then 1 else 0 end)                                                as active_subscriptions_missing_mrr,
        sum(case when subscription_status = 'active' then seat_count else 0 end)   as active_seats,
        min(started_on)                                                            as first_subscription_on

    from subscriptions
    group by account_id

)

select * from rolled_up
