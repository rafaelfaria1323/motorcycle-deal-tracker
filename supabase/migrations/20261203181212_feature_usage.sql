-- Usage counts without trackers (16.6, N.193). The app counts which
-- screens and tools each session used and sends the counts in small
-- batches; they are kept per account, Lisbon day and feature, as numbers
-- only: no ad, no search, no page address, no device. Admins read the
-- totals (accounts, active accounts, each feature's uses and accounts) to
-- see what is used before the app grows. No third-party script, no cookie.
create table public.feature_usage (
  user_id uuid not null references auth.users (id) on delete cascade,
  day date not null,
  feature text not null check (feature ~ '^[a-z][a-z0-9_]{1,39}$'),
  uses integer not null check (uses > 0),
  primary key (user_id, day, feature)
);

comment on table public.feature_usage is
  'Uses of each app feature per account and Lisbon day (16.6, N.193). No API access: record_feature_usage (the app), usage_report (admins).';

alter table public.feature_usage enable row level security;
revoke all on public.feature_usage from anon, authenticated;

-- Adds the caller's counts ({"feature": uses, ...}) to today's (Lisbon).
-- A batch keeps at most 40 features and 500 uses each, and an account at
-- most 60 features a day (more new names are dropped), so a broken or
-- hostile client can't flood the table; unknown shapes are ignored. The
-- caller's rows older than 90 days go: enough for the 30-day figures,
-- and no longer history per account than that.
create function public.record_feature_usage(p_uses jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_today date := (now() at time zone 'Europe/Lisbon')::date;
  v_room integer;
begin
  if v_uid is null or p_uses is null or jsonb_typeof(p_uses) <> 'object' then
    return;
  end if;
  v_room := 60 - (select count(*) from public.feature_usage f
                  where f.user_id = v_uid and f.day = v_today);
  insert into public.feature_usage (user_id, day, feature, uses)
  select v_uid, v_today, e.key, least((e.value)::integer, 500)
  from (
    select b.key, b.value,
           b.known, row_number() over (partition by b.known order by b.key) as n
    from (
      select j.key, j.value,
             exists (select 1 from public.feature_usage f
                     where f.user_id = v_uid and f.day = v_today
                       and f.feature = j.key) as known
      from jsonb_each_text(p_uses) j
      where j.key ~ '^[a-z][a-z0-9_]{1,39}$'
        and j.value ~ '^[0-9]{1,6}$'
        and (j.value)::integer > 0
      order by j.key
      limit 40
    ) b
  ) e
  where e.known or e.n <= v_room
  on conflict (user_id, day, feature) do update
    set uses = least(public.feature_usage.uses + excluded.uses, 100000);
  delete from public.feature_usage
  where user_id = v_uid and day < v_today - 90;
end;
$$;

revoke all on function public.record_feature_usage(jsonb) from public, anon;
grant execute on function public.record_feature_usage(jsonb) to authenticated;

-- Admins only: accounts (not anonymous ones), those active in the last 7
-- and 30 days, the anonymous visitors of the last 30, active accounts per
-- day over 30 days, and each feature's uses and accounts in the last 7
-- and 30 days, most used first.
create function public.usage_report()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_today date := (now() at time zone 'Europe/Lisbon')::date;
begin
  perform public.require_admin();
  return jsonb_build_object(
    'accounts', (select count(*) from auth.users u
                 where not coalesce(u.is_anonymous, false)),
    'active_7', (select count(distinct f.user_id)
                 from public.feature_usage f
                 join auth.users u on u.id = f.user_id
                 where not coalesce(u.is_anonymous, false)
                   and f.day > v_today - 7),
    'active_30', (select count(distinct f.user_id)
                  from public.feature_usage f
                  join auth.users u on u.id = f.user_id
                  where not coalesce(u.is_anonymous, false)
                    and f.day > v_today - 30),
    'visitors_30', (select count(distinct f.user_id)
                    from public.feature_usage f
                    join auth.users u on u.id = f.user_id
                    where coalesce(u.is_anonymous, false)
                      and f.day > v_today - 30),
    'daily', (select jsonb_agg(jsonb_build_object('day', d.day, 'accounts', d.accounts)
                               order by d.day)
              from (
                select g.day::date as day,
                       (select count(distinct f.user_id)
                        from public.feature_usage f
                        where f.day = g.day::date) as accounts
                from pg_catalog.generate_series(v_today - 29, v_today, interval '1 day') g(day)
              ) d),
    'features', coalesce((
      select jsonb_agg(jsonb_build_object(
               'feature', s.feature, 'uses_7', s.uses_7,
               'uses_30', s.uses_30, 'accounts_30', s.accounts_30)
             order by s.uses_30 desc, s.feature)
      from (
        select f.feature,
               coalesce(sum(f.uses) filter (where f.day > v_today - 7), 0) as uses_7,
               sum(f.uses) as uses_30,
               count(distinct f.user_id) as accounts_30
        from public.feature_usage f
        where f.day > v_today - 30
        group by f.feature
      ) s
    ), '[]'::jsonb)
  );
end;
$$;

revoke all on function public.usage_report() from public, anon;
grant execute on function public.usage_report() to authenticated;
