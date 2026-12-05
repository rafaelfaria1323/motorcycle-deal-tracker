-- The odometer read by the owner (N.206). "A minha mota" only estimated a
-- bike's km: the km at purchase plus the owner's km a year
-- (`ownership_settings.km_per_year`) for the time since, so the
-- maintenance bars and the value drifted from the dash as soon as the
-- owner rode more or less than that. Rafael asked for the real km (from
-- his Honda Mapit, which has no API: the owner types what the dash or the
-- app shows instead, a few seconds).
--
-- An owned bike keeps its latest reading (`odometer_km`, read on
-- `odometer_read_on`; both or neither). The km on a day
-- (`owned_bike_odometer`, = the app's `mileageNow`) is then the reading,
-- plus the owner's own pace for the time since (`owned_bike_pace`: the km
-- ridden from purchase to the reading over those days, a year's worth,
-- once at least 60 days apart; otherwise the km a year), rounded to 100
-- km after the reading's day. Without a reading it is the estimate as
-- before (`owned_bike_mileage`). The monthly value uses it, and returns
-- the reading's day, so the monthly notification can ask for a new one
-- when the last is over a month old.

alter table public.owned_bikes
  add column odometer_km integer,
  add column odometer_read_on date,
  add constraint owned_bikes_odometer_km
    check (odometer_km between 0 and 500000),
  add constraint owned_bikes_odometer_read
    check ((odometer_km is null) = (odometer_read_on is null));

comment on column public.owned_bikes.odometer_km is
  'The latest odometer reading the owner typed, in km (N.206).';
comment on column public.owned_bikes.odometer_read_on is
  'The day of odometer_km (N.206).';

-- The owner's km a year from purchase to the reading (= the app's
-- `ridingPace`): only with the km at purchase, at most the reading, and
-- at least 60 days between them (fewer say little); otherwise
-- [p_km_per_year]. At most 100 000, the settings' own limit.
create function public.owned_bike_pace(
  p_mileage_at_purchase integer,
  p_bought_on date,
  p_odometer_km integer,
  p_odometer_read_on date,
  p_km_per_year integer
)
returns integer
language sql
immutable
set search_path = ''
as $$
  select case
    when p_mileage_at_purchase is not null
     and p_odometer_km >= p_mileage_at_purchase
     and p_odometer_read_on - p_bought_on >= 60
    then least(round((p_odometer_km - p_mileage_at_purchase) * 365.25
                     / (p_odometer_read_on - p_bought_on)), 100000)::integer
    else p_km_per_year
  end
$$;

-- A bike's km on [p_day] (= the app's `mileageNow`): the reading on its
-- day (and before), then the reading plus the owner's pace, to 100 km;
-- without a reading, the estimate from purchase.
create function public.owned_bike_odometer(
  p_mileage_at_purchase integer,
  p_bought_on date,
  p_odometer_km integer,
  p_odometer_read_on date,
  p_km_per_year integer,
  p_day date
)
returns integer
language sql
immutable
set search_path = ''
as $$
  select case
    when p_odometer_km is null or p_odometer_read_on is null
      then public.owned_bike_mileage(p_mileage_at_purchase, p_bought_on,
                                     p_km_per_year, p_day)
    when p_day <= p_odometer_read_on then p_odometer_km
    else (round((p_odometer_km
                 + public.owned_bike_pace(p_mileage_at_purchase, p_bought_on,
                                          p_odometer_km, p_odometer_read_on,
                                          p_km_per_year)
                   * (p_day - p_odometer_read_on) / 365.25) / 100) * 100)::integer
  end
$$;

revoke all on function public.owned_bike_pace(integer, date, integer, date, integer)
  from public, anon, authenticated;
revoke all on function public.owned_bike_odometer(integer, date, integer, date, integer, date)
  from public, anon, authenticated;

-- The monthly value at the bike's km by its reading, and the reading's
-- day (a new column: the collector on main reads the others by name).
drop function public.record_owned_bike_values(timestamp with time zone);

create function public.record_owned_bike_values(p_at timestamp with time zone default now())
returns table(user_id uuid, bike_id uuid, brand text, model text, year integer,
              value numeric, mileage integer, previous_value numeric, previous_month date,
              odometer_read_on date)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_day   date := (p_at at time zone 'Europe/Lisbon')::date;
  v_month date := date_trunc('month', v_day)::date;
begin
  return query
  with due as (
    select b.id, b.user_id, b.motorcycle_id, b.year::integer as year, b.e_clutch,
           public.owned_bike_odometer(b.mileage_at_purchase, b.bought_on,
                                      b.odometer_km, b.odometer_read_on,
                                      coalesce(s.km_per_year, 5000), v_day) as km
    from public.owned_bikes b
    join auth.users u on u.id = b.user_id and not coalesce(u.is_anonymous, false)
    left join public.ownership_settings s on s.user_id = b.user_id
    where b.bought_on <= v_day
      and not exists (select 1 from public.owned_bike_values v
                      where v.bike_id = b.id and v.month = v_month)
  ),
  valued as (
    select d.id, d.km, bv.fair_price, bv.comparable_count
    from due d
    cross join lateral public.bike_value(d.motorcycle_id, d.year, d.km, d.e_clutch) bv
    where bv.comparable_count >= public.owned_bike_value_min_comparables()
      and bv.fair_price > 0
  ),
  kept as (
    insert into public.owned_bike_values as v
      (bike_id, month, value, mileage, comparables, recorded_at)
    select x.id, v_month, x.fair_price, x.km, x.comparable_count, p_at
    from valued x
    on conflict on constraint owned_bike_values_pkey do nothing
    returning v.bike_id, v.value, v.mileage
  )
  select b.user_id, k.bike_id, m.brand::text, m.model::text, b.year::integer,
         k.value, k.mileage, p.value, p.month, b.odometer_read_on
  from kept k
  join public.owned_bikes b on b.id = k.bike_id
  join public.motorcycles m on m.id = b.motorcycle_id
  left join lateral (
    select e.value, e.month from public.owned_bike_values e
    where e.bike_id = k.bike_id and e.month < v_month
    order by e.month desc limit 1
  ) p on true
  order by b.user_id, k.bike_id;
end;
$$;

revoke all on function public.record_owned_bike_values(timestamptz) from public, anon, authenticated;
grant execute on function public.record_owned_bike_values(timestamptz) to service_role;
