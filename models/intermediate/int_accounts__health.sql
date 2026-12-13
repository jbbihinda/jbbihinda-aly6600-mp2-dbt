-- Intermediate: one row per account, joining the account-grain rollups.
-- Every input below is already at account grain, so these left joins cannot
-- multiply rows. Accounts with no subscriptions (21), users or tickets are kept.

with accounts as (

    select * from {{ ref('stg_mp2__accounts') }}

),

subscriptions as (

    select * from {{ ref('int_subscriptions__account_rollup') }}

),

users as (

    select * from {{ ref('int_users__account_rollup') }}

),

tickets as (

    select
        account_id,
        count(*)                                                    as total_tickets,
        sum(case when is_open then 1 else 0 end)                    as open_tickets,
        sum(case when is_sla_breached then 1 else 0 end)            as sla_breached_tickets

    from {{ ref('int_tickets__sla_metrics') }}
    group by account_id

),

joined as (

    select
        accounts.account_id,
        accounts.company_name,
        accounts.industry,
        accounts.region,
        accounts.signup_date,

        case
            when coalesce(subscriptions.active_subscriptions, 0) > 0 then 'active'
            when coalesce(subscriptions.total_subscriptions, 0) > 0  then 'churned'
            else 'no_subscription'
        end                                                         as customer_status,

        coalesce(subscriptions.total_subscriptions, 0)              as total_subscriptions,
        coalesce(subscriptions.active_subscriptions, 0)             as active_subscriptions,
        coalesce(subscriptions.active_mrr, 0)                       as active_mrr,
        coalesce(subscriptions.active_subscriptions_missing_mrr, 0) as active_subscriptions_missing_mrr,
        coalesce(subscriptions.active_seats, 0)                     as active_seats,
        subscriptions.first_subscription_on,

        coalesce(users.total_users, 0)                              as total_users,
        coalesce(users.admin_users, 0)                              as admin_users,
        coalesce(users.active_users, 0)                             as active_users,
        users.last_user_login_on,

        coalesce(tickets.total_tickets, 0)                          as total_tickets,
        coalesce(tickets.open_tickets, 0)                           as open_tickets,
        coalesce(tickets.sla_breached_tickets, 0)                   as sla_breached_tickets

    from accounts
    left join subscriptions on accounts.account_id = subscriptions.account_id
    left join users         on accounts.account_id = users.account_id
    left join tickets       on accounts.account_id = tickets.account_id

)

select * from joined
