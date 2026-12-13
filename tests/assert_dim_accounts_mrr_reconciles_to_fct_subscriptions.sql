{#
  CUSTOM TEST (business rule): total active MRR is the same number in every mart.
  The sum of dim_accounts.active_mrr and active_subscriptions must equal the
  active MRR and count in fct_subscriptions.

  WHY: the two marts reach MRR by different paths (fct directly from staging;
  dim through a per-account rollup and three LEFT JOINs). This pipeline has
  two real ways to make them disagree:
    - fan-out: 18 accounts hold 2-3 active subscriptions; any join that
      multiplies those rows inflates dim MRR.
    - drop-out: a subscription whose account is missing from mp2_accounts
      never reaches dim_accounts.

  BREAKS: finance would see one MRR figure on the account dashboard and a
  different one on the subscription dashboard, with no way to tell which is
  right. This test fails the build before either is published.

  Returns a row only when the totals differ; zero rows = pass.
#}

with dim_totals as (

    select
        sum(active_mrr)            as dim_active_mrr,
        sum(active_subscriptions)  as dim_active_subscriptions
    from {{ ref('dim_accounts') }}

),

fct_totals as (

    select
        coalesce(sum(case when is_active then mrr_amount end), 0) as fct_active_mrr,
        sum(case when is_active then 1 else 0 end)                as fct_active_subscriptions
    from {{ ref('fct_subscriptions') }}

)

select *
from dim_totals
cross join fct_totals
where dim_active_mrr <> fct_active_mrr
   or dim_active_subscriptions <> fct_active_subscriptions
