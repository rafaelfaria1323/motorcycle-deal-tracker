-- Honda's E-Clutch on an owned bike (N.168). The ads already tell it
-- (N.135, the extra `e_clutch`) and price it (`model_version_premiums`),
-- but a bike in "A minha mota" was only its model and year: its value was
-- the plain version's, and its care sheet the plain manual's.
--
-- The catalog now says which models offer it and from which model year
-- (`e_clutch_from`: the CB650R and CBR650R from 2024, every year since),
-- links the E-Clutch's own owner's manual (Honda's CB650RAC / CBR650RAC,
-- one manual for both) and gives the clutch lever's free play, read by
-- hand from those manuals (10-20 mm on both versions; the E-Clutch's is
-- measured with the ignition off, the app says so). An owned bike gains
-- `e_clutch`, refused for a model or year without it, and its value
-- (`bike_value(..., p_e_clutch)`, and the monthly value) adds the model's
-- E-Clutch premium, as `typed_ad_score` does for an ad that names it.

alter table public.motorcycles
  add column e_clutch_from smallint
    constraint motorcycles_e_clutch_from check (e_clutch_from between 2000 and 2100),
  add column e_clutch_manual_url text
    constraint motorcycles_e_clutch_manual_url
      check (e_clutch_manual_url ~ '^https://(www\.hondamotopub\.com|library\.ymcapps\.net)/'),
  add column clutch_play_min_mm smallint,
  add column clutch_play_max_mm smallint,
  add constraint motorcycles_clutch_play
    check (clutch_play_min_mm between 1 and 60
           and clutch_play_max_mm between clutch_play_min_mm and 60);

comment on column public.motorcycles.e_clutch_from is
  'First model year sold with Honda''s E-Clutch as an option; null without it (N.168).';
comment on column public.motorcycles.e_clutch_manual_url is
  'The E-Clutch version''s own owner''s manual, on the maker''s site (N.168).';
comment on column public.motorcycles.clutch_play_min_mm is
  'Clutch lever free play from the owner''s manual, mm (N.168).';

update public.motorcycles m
set e_clutch_from = v.e_clutch_from,
    e_clutch_manual_url = v.manual,
    clutch_play_min_mm = 10,
    clutch_play_max_mm = 20
from (values
  ('honda-cb650r', 2024, 'https://www.hondamotopub.com/om/HMEPt/CB650RAC/2024'),
  ('honda-cbr650r', 2024, 'https://www.hondamotopub.com/om/HMEPt/CBR650RAC/2024')
) v(slug, e_clutch_from, manual)
where m.slug = v.slug;

alter table public.owned_bikes
  add column e_clutch boolean not null default false;

comment on column public.owned_bikes.e_clutch is
  'The bike has Honda''s E-Clutch; only for a model and year that offer it (N.168).';

-- A model or year without the option can't have it.
create or replace function public.owned_bike_e_clutch_fits()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.e_clutch and not exists (
    select 1 from public.motorcycles m
    where m.id = new.motorcycle_id and m.e_clutch_from <= new.year
  ) then
    raise exception 'This model and year have no E-Clutch' using errcode = '22023';
  end if;
  return new;
end;
$$;

revoke all on function public.owned_bike_e_clutch_fits() from public, anon, authenticated;

create trigger owned_bikes_e_clutch_fits
  before insert or update of e_clutch, motorcycle_id, year on public.owned_bikes
  for each row execute function public.owned_bike_e_clutch_fits();

-- The value of one's own bike, with the E-Clutch's premium when it has
-- one. A new argument with a default: the app on main still calls it with
-- three.
drop function public.bike_value(uuid, integer, integer);

create function public.bike_value(
  p_motorcycle_id uuid,
  p_year integer,
  p_mileage integer default null,
  p_e_clutch boolean default false
)
returns table(comparable_count integer, fair_price numeric, low_price numeric, high_price numeric)
language sql
stable
set search_path = ''
as $$
  select v.comparable_count,
         round(v.fair_price * f.factor, 2),
         round(v.low_price * f.factor, 2),
         round(v.high_price * f.factor, 2)
  from public.bike_value_in_years(p_motorcycle_id, p_year, p_mileage, null, null) v
  cross join (
    select exp(case when p_e_clutch
                    then coalesce(max(p.premium) filter (where p.version = 'e_clutch'), 0)
                    else 0 end) as factor
    from public.model_version_premiums p
    where p.motorcycle_id = p_motorcycle_id
  ) f;
$$;

revoke all on function public.bike_value(uuid, integer, integer, boolean) from public, anon;
grant execute on function public.bike_value(uuid, integer, integer, boolean) to authenticated;

-- The monthly value follows the bike's E-Clutch.
create or replace function public.record_owned_bike_values(p_at timestamp with time zone default now())
returns table(user_id uuid, bike_id uuid, brand text, model text, year integer,
              value numeric, mileage integer, previous_value numeric, previous_month date)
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
           public.owned_bike_mileage(b.mileage_at_purchase, b.bought_on,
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
         k.value, k.mileage, p.value, p.month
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
