-- Intermediate: users reshaped to one row per account, with seat activity.

with users as (

    select
        *,
        -- 4 users (ids 4, 192, 221, 297) show a last login before the account
        -- was created. That login can't be real, so it is treated as no login.
        case
            when last_login_on < created_on then null
            else last_login_on
        end as valid_last_login_on

    from {{ ref('stg_mp2__users') }}

),

-- "Active" is measured from the latest login in the data, not today's date.
data_as_of as (

    select max(valid_last_login_on) as as_of_on from users

),

rolled_up as (

    select
        users.account_id,
        count(*)                                                          as total_users,
        sum(case when users.user_role = 'admin' then 1 else 0 end)        as admin_users,
        sum(case when users.valid_last_login_on is null then 1 else 0 end) as users_never_logged_in,
        sum(
            case
                when {{ dbt.datediff('users.valid_last_login_on', 'data_as_of.as_of_on', 'day') }}
                     <= {{ var('active_user_window_days') }}
                then 1 else 0
            end
        )                                                                 as active_users,
        max(users.valid_last_login_on)                                    as last_user_login_on

    from users
    cross join data_as_of
    group by users.account_id

)

select * from rolled_up
