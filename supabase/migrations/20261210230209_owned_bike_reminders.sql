-- Reminders for the accounts' own bikes (N.230): the collector pushes
-- once when a maintenance job enters its last tenth (or is due), as the
-- bike's card shows it in "A minha mota" (N.177, N.208), and the week
-- before and on the day the registration in the buyer's name is due
-- ("Depois da compra", N.213) while it is not ticked. The Monday summary
-- lists the jobs due or near. A new notification kind, bike_reminder,
-- can be turned off like the others (N.207).
--
-- The interval rules are the app's (ownership_cost.dart,
-- maintenance_text.dart), compared by app/test/database_mirror_test.dart.

-- A fully faired sports bike, whose tyres wear sooner: per brand, the
-- start (or end) of the model's name without spaces, dashes and
-- underscores (the app's isSportBike).
create function public.is_sport_bike(p_brand text, p_model text)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select coalesce(case lower(btrim(p_brand))
    when 'yamaha' then n.name ~ '^(r\d|yzf)'
    when 'honda' then n.name ~ '^cbr'
    when 'kawasaki' then n.name ~ '^(ninja|zx\d)'
    when 'suzuki' then n.name ~ '^gsxr'
    when 'ducati' then n.name ~ '^(panigale|supersport)'
    when 'aprilia' then n.name ~ '^(rs\d|rsv)'
    when 'ktm' then n.name ~ '^rc\d'
    when 'bmw' then n.name ~ 'rr$'
    when 'triumph' then n.name ~ '^daytona'
    when 'mv agusta' then n.name ~ '^f[34]'
  end, false)
  from (select regexp_replace(lower(p_model), '[[:space:]_-]', '', 'g') as name) n
$$;
revoke all on function public.is_sport_bike(text, text) from public, anon, authenticated;

-- Each job's interval for a bike of [p_engine_cc] (null: the middle
-- table): the km (null for brake fluid) and the months (null for the
-- valves and the chain). The maker's service and valve intervals win; a
-- sports bike's tyres last 0.8 as long.
create function public.maintenance_intervals(
  p_engine_cc integer, p_sport boolean,
  p_service_km integer, p_valve_check_km integer)
returns table (job text, every_km integer, every_months integer)
language sql
immutable
set search_path = ''
as $$
  with costs (max_cc, service_km, tyres_km, chain_km, valve_km) as (
    values (400, 6000, 12000, 20000, 24000),
           (800, 10000, 10000, 20000, 30000),
           (null, 10000, 8000, 20000, 30000)
  ), t as (
    select c.* from costs c
    where c.max_cc is null or coalesce(p_engine_cc, 800) <= c.max_cc
    order by c.max_cc nulls last
    limit 1
  )
  select j.job, j.every_km, j.every_months
  from t cross join lateral (values
    ('service', coalesce(p_service_km, t.service_km), 12),
    ('valve_check', coalesce(p_valve_check_km, t.valve_km), null),
    ('brake_fluid', null, 24),
    ('tyres', case when p_sport then round(t.tyres_km * 0.8)::integer
                   else t.tyres_km end, 60),
    ('chain', t.chain_km, null)
  ) as j (job, every_km, every_months)
$$;
revoke all on function public.maintenance_intervals(integer, boolean, integer, integer)
  from public, anon, authenticated;

-- The jobs of the accounts' own bikes that are due or near on [p_at]'s
-- day in Lisbon (the app's nextMaintenance and maintenanceSoon): a job
-- counts from its latest log (the latest day, then the most km), by the
-- km logged plus its interval (without them, the next multiple of the
-- interval) and the day logged plus its months (without a log, from the
-- purchase); near is the last tenth of either. The odometer is today's
-- estimate (owned_bike_odometer, with the owner's typed km a year).
create function public.owned_bike_jobs_due(p_at timestamptz)
returns table (user_id uuid, bike_id uuid, brand text, model text,
               year integer, job text, at_km integer, in_km integer,
               by_day date, in_days integer)
language sql
stable
security definer
set search_path = ''
as $$
  with bikes as (
    select b.id, b.user_id, b.year::integer as year, b.bought_on,
           m.brand, m.model, d.day,
           public.owned_bike_odometer(b.mileage_at_purchase, b.bought_on,
                                      b.odometer_km, b.odometer_read_on,
                                      coalesce(s.km_per_year, 5000), d.day) as km,
           public.is_sport_bike(m.brand, m.model) as sport,
           case when m.engine_cc_min is null or m.engine_cc_max is null
                  then coalesce(m.engine_cc_min, m.engine_cc_max)::integer
                else round((m.engine_cc_min + m.engine_cc_max) / 2.0)::integer
           end as cc,
           m.service_interval_km, m.valve_check_km
    from public.owned_bikes b
    cross join (select (p_at at time zone 'Europe/Lisbon')::date as day) d
    join public.motorcycles m on m.id = b.motorcycle_id
    left join public.ownership_settings s on s.user_id = b.user_id
    where b.bought_on <= d.day
  ), jobs as (
    select k.id, k.user_id, k.year, k.brand, k.model, k.day, k.km,
           i.job, i.every_km,
           case when k.km is not null and i.every_km > 0 then
             case when l.km is not null then l.km + i.every_km
                  when k.km % i.every_km = 0 then k.km
                  else (k.km / i.every_km + 1) * i.every_km
             end
           end as at_km,
           coalesce(l.done_on, k.bought_on) as since,
           -- As Dart's DateTime(y, m + months, d): a day past the month's
           -- end carries into the next (29 Feb + 12 months = 1 Mar).
           (pg_catalog.date_trunc('month', coalesce(l.done_on, k.bought_on))
              + pg_catalog.make_interval(months => i.every_months))::date
             + (extract(day from coalesce(l.done_on, k.bought_on))::integer - 1)
             as by_day
    from bikes k
    cross join lateral public.maintenance_intervals(
      k.cc, k.sport, k.service_interval_km, k.valve_check_km) i
    left join lateral (
      select v.done_on, v.km
      from public.owned_bike_services v
      where v.bike_id = k.id and v.job = i.job
      order by v.done_on desc, v.km desc nulls last
      limit 1) l on true
  ), lefts as (
    select j.*,
           -- greatest() ignores nulls: a job without km has no km left.
           case when j.at_km is not null then greatest(0, j.at_km - j.km) end as in_km,
           case when j.by_day is not null then greatest(0, j.by_day - j.day) end as in_days,
           j.by_day - j.since as every_days
    from jobs j
    where j.at_km is not null or j.by_day is not null
  )
  select f.user_id, f.id, f.brand, f.model, f.year, f.job, f.at_km,
         f.in_km, f.by_day, f.in_days
  from lefts f
  where f.in_km = 0 or f.in_days = 0
     or f.in_km * 10 <= f.every_km
     or f.in_days * 10 <= f.every_days
  order by f.user_id, f.id, f.job
$$;
revoke all on function public.owned_bike_jobs_due(timestamptz) from public, anon, authenticated;

-- What each bike was reminded of: a job's target ("service:20000:2027-03-01",
-- its km and day, so a logged job's next time reminds again) or the
-- registration's ("registration:week", "registration:day"). No API access.
create table public.owned_bike_reminders (
  bike_id     uuid not null references public.owned_bikes (id) on delete cascade,
  reminder    text not null,
  reminded_at timestamptz not null default now(),
  primary key (bike_id, reminder)
);

alter table public.owned_bike_reminders enable row level security;
revoke all on public.owned_bike_reminders from public, anon, authenticated;

-- The reminders to push at [p_at] (the run's time), not pushed yet, to
-- accounts out of their quiet hours: the jobs due or near, and the
-- registration (60 days from the purchase, Decreto-Lei 54/75) in the 7
-- days before its deadline and in the 3 days from it, while
-- "registered" is not ticked. [deadline] is the registration's day.
create function public.pending_bike_reminders(p_at timestamptz)
returns table (user_id uuid, bike_id uuid, brand text, model text,
               year integer, reminder text, job text, in_km integer,
               in_days integer, deadline date)
language sql
stable
security definer
set search_path = ''
as $$
  with jobs as (
    select j.user_id, j.bike_id, j.brand, j.model, j.year,
           concat_ws(':', j.job, coalesce(j.at_km::text, ''),
                     coalesce(j.by_day::text, '')) as reminder,
           j.job, j.in_km, j.in_days, null::date as deadline
    from public.owned_bike_jobs_due(p_at) j
  ), registrations as (
    select b.user_id, b.id as bike_id, m.brand, m.model, b.year::integer,
           case when d.day < r.deadline then 'registration:week'
                else 'registration:day' end as reminder,
           'registration' as job, null::integer as in_km,
           greatest(0, r.deadline - d.day) as in_days, r.deadline
    from public.owned_bikes b
    join public.motorcycles m on m.id = b.motorcycle_id
    cross join (select (p_at at time zone 'Europe/Lisbon')::date as day) d
    cross join lateral (select b.bought_on + 60 as deadline) r
    where not ('registered' = any (b.handover_done))
      and d.day between r.deadline - 7 and r.deadline + 3
  )
  select a.*
  from (select * from jobs union all select * from registrations) a
  join auth.users u on u.id = a.user_id and not coalesce(u.is_anonymous, false)
  where not exists (select 1 from public.owned_bike_reminders n
                    where n.bike_id = a.bike_id and n.reminder = a.reminder)
    and not public.account_quiet_at(a.user_id, p_at)
  order by a.user_id, a.bike_id, a.job
$$;
revoke all on function public.pending_bike_reminders(timestamptz) from public, anon, authenticated;

-- Marks [p_reminders] of [p_bike] pushed; how many were new.
create function public.mark_bike_reminded(p_bike uuid, p_reminders text[])
returns integer
language sql
security definer
set search_path = ''
as $$
  with marked as (
    insert into public.owned_bike_reminders (bike_id, reminder)
    select p_bike, r from pg_catalog.unnest(p_reminders) r
    where exists (select 1 from public.owned_bikes b where b.id = p_bike)
    on conflict do nothing
    returning 1)
  select count(*)::integer from marked
$$;
revoke all on function public.mark_bike_reminded(uuid, text[]) from public, anon, authenticated;

-- The new kind, in the full list.
alter table public.notification_preferences
  drop constraint notification_preferences_kinds,
  add constraint notification_preferences_kinds check (muted <@ array[
    'new_listing', 'back_on_market', 'price_reduction', 'price_increase',
    'target_price_reached', 'excellent_opportunity', 'listing_removed',
    'weekly_summary', 'bike_value_month', 'recall', 'visit_reminder',
    'bike_reminder', 'run_health', 'admin_notice']);
