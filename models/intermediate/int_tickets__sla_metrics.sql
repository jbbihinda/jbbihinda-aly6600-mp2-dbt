-- Intermediate: one row per ticket, enriched with resolution time and SLA status.
-- Reshaping happens here so fct_support_tickets can stay a thin select.

{% set sla_hours = var('sla_hours') %}

with tickets as (

    select * from {{ ref('stg_mp2__tickets') }}

),

-- The data ends mid-2025, so open-ticket age is measured against the latest
-- activity in the data, not CURRENT_TIMESTAMP (which would make every open
-- ticket look a year late).
data_as_of as (

    select max(updated_at) as as_of_at from tickets

),

timed as (

    select
        tickets.*,
        (tickets.ticket_status = 'open')                                  as is_open,

        case
            when tickets.closed_at is not null
                then {{ dbt.datediff('tickets.opened_at', 'tickets.closed_at', 'hour') }}
        end                                                               as resolution_hours,

        case
            when tickets.closed_at is null
                then {{ dbt.datediff('tickets.opened_at', 'data_as_of.as_of_at', 'hour') }}
        end                                                               as open_age_hours,

        case tickets.priority
            {%- for priority, hours in sla_hours.items() %}
            when '{{ priority }}' then {{ hours }}
            {%- endfor %}
        end                                                               as sla_target_hours

    from tickets
    cross join data_as_of

),

final as (

    select
        *,
        -- Closed tickets: did it take longer than the target?
        -- Open tickets: has it already been open longer than the target?
        (coalesce(resolution_hours, open_age_hours) > sla_target_hours)   as is_sla_breached

    from timed

)

select * from final
