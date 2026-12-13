{{ config(severity='warn') }}

{#
  CUSTOM TEST (business rule, source monitor): a user cannot log in before
  their account exists.

  This one deliberately WARNS instead of erroring, because it fails on the
  real source today: users 4, 192, 221 and 297 have last_login earlier than
  created_at. int_users__account_rollup already treats those logins as "no
  login", so the marts stay correct and the build can continue. The warning
  keeps the problem visible to whoever owns the source system instead of
  hiding it inside the cleaning logic.

  BREAKS (if the intermediate guard were removed): those users would count
  as active seats in dim_accounts.active_users even though their login
  date is impossible, overstating adoption for accounts 3, 7, 40 and 29.
  If the warning count grows, the upstream login feed is getting worse.
#}

select
    user_id,
    account_id,
    created_on,
    last_login_on

from {{ ref('stg_mp2__users') }}

where last_login_on < created_on
