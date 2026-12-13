-- Mart: support ticket fact, one row per ticket. Joins to dim_accounts on account_id.

select
    ticket_id,
    account_id,
    opened_at,
    closed_at,
    cast(opened_at as date)  as opened_on,
    priority,
    category,
    ticket_status,
    is_open,
    resolution_hours,
    open_age_hours,
    sla_target_hours,
    is_sla_breached

from {{ ref('int_tickets__sla_metrics') }}
