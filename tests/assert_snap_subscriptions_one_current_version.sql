{#
  CUSTOM TEST (SCD2 integrity): each subscription has at most one current
  version (dbt_valid_to IS NULL) in snap_subscriptions.

  WHY: the snapshot is only correct if unique_key really is unique and the
  check strategy closes the old version when it opens a new one. A duplicate
  subscription_id in the source, or a changed unique_key, leaves two "current"
  rows.

  BREAKS: any "MRR as of today" or point-in-time query on the snapshot
  (where dbt_valid_to is null) counts that subscription twice, so historical
  MRR and churn trends drift away from fct_subscriptions.

  Run after `dbt snapshot` (dbt build does this in the right order).
#}

select
    subscription_id,
    count(*) as current_versions

from {{ ref('snap_subscriptions') }}

where dbt_valid_to is null

group by subscription_id

having count(*) > 1
