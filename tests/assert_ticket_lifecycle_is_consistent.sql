{#
  CUSTOM TEST (business rule): a ticket's status and timestamps must agree.
    - an 'open' ticket has no closed_at
    - a 'closed' or 'resolved' ticket has a closed_at
    - closed_at is never before opened_at

  WHY: fct_support_tickets uses status to decide whether a ticket is open
  (is_open) and uses the timestamps to measure it (resolution_hours vs
  open_age_hours). If the two disagree, a ticket is measured on the wrong
  clock. All 600 rows pass today, but this is a classic help-desk failure:
  a reopened ticket keeps its old closed_at, or a bulk "resolve" job sets
  the status without stamping closed_at.

  BREAKS:
    - open ticket with a closed_at -> counted in dim_accounts.open_tickets but
      given a resolution_hours, so its SLA is judged as if it had been closed.
    - closed ticket without closed_at -> resolution_hours is NULL; it falls
      back to open_age_hours and keeps ageing toward an SLA breach it can
      never escape, inflating dim_accounts.sla_breached_tickets.
    - closed_at before opened_at -> negative resolution_hours, which drags
      down average resolution time on any support dashboard.

  Returns the offending rows; zero rows = pass.
#}

select
    ticket_id,
    ticket_status,
    opened_at,
    closed_at

from {{ ref('fct_support_tickets') }}

where (is_open and closed_at is not null)
   or (not is_open and closed_at is null)
   or closed_at < opened_at
