-- Mart: account dimension, one row per account. Query-ready; logic lives upstream.

select
    account_id,
    company_name,
    industry,
    region,
    signup_date,
    customer_status,
    total_subscriptions,
    active_subscriptions,
    active_mrr,
    active_subscriptions_missing_mrr,
    active_seats,
    first_subscription_on,
    total_users,
    admin_users,
    active_users,
    last_user_login_on,
    total_tickets,
    open_tickets,
    sla_breached_tickets

from {{ ref('int_accounts__health') }}
