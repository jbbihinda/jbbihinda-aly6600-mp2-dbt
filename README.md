# Mini Project 2: SaaS Customer Health dbt Pipeline

A layered dbt project that turns four raw SaaS tables in BigQuery
(`aly6600-510203.mp2`) into tested, documented marts for account health,
subscription revenue and support SLA reporting.

## Business questions the marts answer

- How much known monthly recurring revenue (MRR) does each account bring in, and how much is unpriced?
- Which accounts are active, churned, or have never subscribed?
- How many seats are actually being used?
- Which support tickets missed their SLA, and which accounts are affected most?

## Lineage

```mermaid
flowchart LR
  subgraph source [source: mp2]
    A[mp2_accounts]; S[mp2_subscriptions]; T[mp2_tickets]; U[mp2_users]
  end
  A --> sa[stg_mp2__accounts]
  S --> ss[stg_mp2__subscriptions]
  T --> st[stg_mp2__tickets]
  U --> su[stg_mp2__users]
  ss --> isub[int_subscriptions__account_rollup]
  su --> iusr[int_users__account_rollup]
  st --> itk[int_tickets__sla_metrics]
  sa --> ih[int_accounts__health]
  isub --> ih
  iusr --> ih
  itk --> ih
  ih --> dim[dim_accounts]
  itk --> fct1[fct_support_tickets]
  ss --> fct2[fct_subscriptions]
  ss --> snap1[(snap_subscriptions)]
  sa --> snap2[(snap_accounts)]
```

| Layer | Materialization | Rule |
|---|---|---|
| `staging/` | view | One model per source table. Only layer that calls `source()`. Renames, casts, trims, lower-cases, turns the placeholder into NULL. No joins, no aggregation. |
| `intermediate/` | view | All reshaping: ticket SLA math, per-account rollups, the account join. `ref()` only. |
| `marts/` | table | Thin, query-ready selects over intermediate/staging. `ref()` only. |
| `snapshots/` | snapshot | SCD Type 2 history. |

No table name is hardcoded anywhere. Raw tables are reached through
`source('mp2', ...)`, everything else through `ref()`.

## Data issues found while profiling (and where they're handled)

| Issue in the raw data | Rows | Handled in |
|---|---|---|
| `mrr = 99999` placeholder on every plan, even 5-seat Starter | 17 of 70 subscriptions | `stg_mp2__subscriptions`: set to NULL, flagged `is_mrr_placeholder`; dim shows `active_subscriptions_missing_mrr` |
| Status casing `active` / `Active` | 38 / 20 | staging `lower()` + accepted_values |
| Priority casing `High` / `high` / `URGENT` | 600 tickets | staging `lower()` + accepted_values |
| Ticket status `closed` / `Closed` / `resolved` | 430 tickets | staging `lower()` + accepted_values |
| Role casing `admin` / `Admin` | 75 / 74 | staging `lower()` + accepted_values |
| Region `NA` = North America (read as NULL by pandas) | 17 accounts | not_null + accepted_values on region |
| Blank industry | 4 accounts | labelled `Unknown` in staging |
| Subscription `updated_at` earlier than `started_at` | 8 of 70 | snapshot uses **check** strategy, not timestamp |
| User last login before account creation | 4 users | treated as "no login" in `int_users__account_rollup`; warn-level test keeps it visible |
| Accounts with 2-3 active subscriptions (join fan-out risk) | 18 accounts | aggregated to account grain before joining; unique grain tests + MRR reconciliation test |
| Accounts with no subscriptions | 21 accounts | LEFT JOINs from accounts; `customer_status = 'no_subscription'` |

The data ends in mid-2025, so "open ticket age" and "active user" are
measured from the latest timestamp in the data, not `CURRENT_DATE`.
Otherwise every open ticket would look a year overdue.

## Snapshots and the strategy choice

**`snap_subscriptions`: check strategy** on `plan_tier, seat_count, mrr_amount, subscription_status`, `unique_key = subscription_id`.
The timestamp strategy needs `updated_at` to move forward when a row
changes. Here 8 subscriptions have an `updated_at` earlier than their own
start date, so a change could be stamped "in the past" and never picked up.
Tested: an upgrade from Team/10 seats to Enterprise/100 seats with
`updated_at` backdated to 2024 was still recorded as a new version by the
check strategy. It reads from staging so a pure casing fix in the source
(`Active` → `active`) doesn't create a fake version.

**`snap_accounts`: timestamp strategy** on `updated_at`, `unique_key = account_id`.
Here the timestamp strategy works: all 60 account rows have
`updated_at >= signup_date`, and comparing one column is cheaper than
comparing every attribute.

## Tests (35 total, all passing; 1 warning by design)

Every test is annotated in the YAML (`models/**/_*.yml`) or in the header of
the singular test file, with **WHY** (what makes it fragile in this dataset)
and **BREAKS** (the specific mart number, join or row that goes wrong).

| Type | Where it's placed (most fragile points) |
|---|---|
| `unique` / `not_null` | primary keys of every staging model and mart; **grain guards** on both intermediate rollups (fan-out risk) |
| `accepted_values` | status, priority, ticket_status, role, region, customer_status (every column that had mixed casing or drives a filter) |
| `relationships` | subscriptions, tickets and users → accounts; both facts → `dim_accounts` |
| custom: `assert_ticket_lifecycle_is_consistent` | open ⇔ no `closed_at`; `closed_at ≥ opened_at` |
| custom: `assert_dim_accounts_mrr_reconciles_to_fct_subscriptions` | active MRR and count are equal across both marts (catches fan-out and dropped rows) |
| custom: `assert_snap_subscriptions_one_current_version` | at most one current SCD2 row per subscription |
| custom (warn): `assert_user_last_login_not_before_creation` | fails on 4 real source rows; the warning stays visible while the marts are protected |

## How to run

Requires dbt 1.10 or later (tests use the `arguments:` syntax; `hard_deletes` needs 1.9+).

### dbt Cloud
1. Push this folder to a GitHub repo and connect it to your dbt Cloud project (BigQuery connection to `aly6600-510203`).
2. Set the development dataset location to match the `mp2` dataset.
3. In the IDE command bar, run each command separately and screenshot it:
   ```
   dbt run
   dbt snapshot
   dbt test
   ```
   (or `dbt build`, which runs all three in dependency order).
4. For the DAG: open `dim_accounts.sql` → **Lineage** tab and expand to show all nodes, or run `dbt docs generate` and open the lineage graph.

### dbt Core
```bash
pip install dbt-bigquery
gcloud auth application-default login
cp profiles.example.yml ~/.dbt/profiles.yml   # edit location if needed
dbt debug
dbt run && dbt snapshot && dbt test
dbt docs generate && dbt docs serve           # lineage graph for the DAG screenshot
```

`dbt test` must run after `dbt snapshot` the first time, because one test reads the snapshot table.

### Trying the SCD2 snapshot yourself
```sql
UPDATE `aly6600-510203.mp2.mp2_subscriptions`
SET plan = 'Enterprise', seats = 100
WHERE subscription_id = 8;
```
Then run `dbt snapshot` again and query `mp2_dbt_snapshots.snap_subscriptions`
for `subscription_id = 8`: the old row gets a `dbt_valid_to` and a new current row appears.
(DML needs billing enabled on the project.)
