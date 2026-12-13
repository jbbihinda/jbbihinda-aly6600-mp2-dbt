{#
  SCD Type 2 history of each subscription's commercial terms.

  Strategy: CHECK, not TIMESTAMP.
  The timestamp strategy trusts updated_at to move forward whenever a row
  changes. In this source it doesn't: 8 of 70 subscriptions carry an
  updated_at earlier than their own started_at, so updated_at is not a
  reliable change signal. A plan upgrade whose updated_at lands "in the past"
  would never become a new version. Check compares the columns that matter
  directly, so it detects the change whatever updated_at says.

  Change columns: plan_tier, seat_count, mrr_amount, subscription_status.
  These are the attributes revenue and churn reporting depend on.
  updated_at is left out on purpose so a bare timestamp touch doesn't
  create a version.

  The snapshot reads the staging model rather than the raw source: staging
  lowercases status, so a source-side fix from 'Active' to 'active' isn't
  recorded as a fake status change. hard_deletes='invalidate' closes the
  current version if a subscription disappears from the source.
#}

{% snapshot snap_subscriptions %}

{{
    config(
        schema='snapshots',
        unique_key='subscription_id',
        strategy='check',
        check_cols=['plan_tier', 'seat_count', 'mrr_amount', 'subscription_status'],
        hard_deletes='invalidate'
    )
}}

select
    subscription_id,
    account_id,
    plan_tier,
    seat_count,
    mrr_amount,
    is_mrr_placeholder,
    subscription_status,
    started_on

from {{ ref('stg_mp2__subscriptions') }}

{% endsnapshot %}
