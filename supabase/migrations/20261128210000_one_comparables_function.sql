-- One function for the comparables' prices (N.142).
--
-- The fair value's rules (the tiers: the same generation within 3 years
-- from 5 ads, else within 3 years from 5, else all; each price brought to
-- the bike's year and mileage with the model's rates, x0.35-2.5, and to
-- its version with the learned premiums; the median) were written out
-- three times: in listing_fair_prices (twice: the live ads and the likely
-- sales), bike_value_parts and exit_price. A change to one had to be made
-- in each by hand. comparable_prices now holds them once, on plain values
-- (pure, testable with literals), and the three call it.
--
-- It takes the comparables packed in arrays, as listing_fair_prices has
-- done since N.113 (each model's ads read once), and has no
-- `set search_path`, on purpose: a SQL function without one is inlined
-- into the query that calls it, so the view's plan stays N.113's (timed
-- on 3 900 live and 2 470 likely sold ads: as fast as before; with
-- `set search_path` it was 55 % slower). It is safe without one: it is
-- not security definer, names nothing outside pg_catalog's own
-- functions and operators, and the callers that score (recalculate_
-- deal_scores, bike_value_parts, exit_price) run with search_path ''.
--
-- What it gives is the same as before to the cent (checked row by row on
-- those ads), except where the old functions did the arithmetic in
-- numeric and this one in double precision, as the view already did: at
-- most a cent, when a median sat on half a cent.

create function public.comparable_prices(
  p_year integer,
  p_mileage integer,
  p_generation integer,
  p_e_clutch integer,
  p_a2_limited integer,
  p_ids uuid[],
  p_years integer[],
  p_kms integer[],
  p_prices numeric[],
  p_generations integer[],
  p_e_clutches integer[],
  p_a2_limiteds integer[],
  p_except uuid,
  p_tiers boolean,
  p_per_year numeric,
  p_per_1000km numeric,
  p_e_clutch_premium numeric,
  p_a2_limited_premium numeric)
returns table (comparable_count integer, median_price numeric,
               low_price numeric, high_price numeric)
language sql
immutable
parallel safe
as $$
  -- The tiers are counted on the plain columns first; the prices are
  -- worked out only for the ads chosen.
  select f.n,
         round(f.q[2]::numeric, 2),
         round(f.q[1]::numeric, 2),
         round(f.q[3]::numeric, 2)
  from (
    select p_tiers and count(*) filter (
             where abs(p_year - c.year) <= 3 and c.generation = p_generation) >= 5
             as use_generation,
           p_tiers and count(*) filter (where abs(p_year - c.year) <= 3) >= 5
             as use_near
    from unnest(p_ids, p_years, p_kms, p_generations)
           as c(id, year, mileage, generation)
    where (p_except is null or c.id is distinct from p_except)
      and (p_year is null or c.year is not null)
      and (p_mileage is null or c.mileage is not null)
  ) t
  cross join lateral (
    select count(*)::integer as n,
           percentile_cont(array[0.25, 0.5, 0.75]::float8[]) within group (order by
             c.price::float8
             * greatest(0.35::float8, least(2.5::float8, exp((
                 p_per_year * coalesce(p_year - c.year, 0)
                 - p_per_1000km * coalesce(p_mileage - c.mileage, 0) / 1000.0)::float8)))
             * exp((coalesce(p_e_clutch_premium, 0) * (p_e_clutch - c.e_clutch)
                    + coalesce(p_a2_limited_premium, 0) * (p_a2_limited - c.a2_limited))::float8))
             as q
    from unnest(p_ids, p_years, p_kms, p_prices, p_generations, p_e_clutches, p_a2_limiteds)
           as c(id, year, mileage, price, generation, e_clutch, a2_limited)
    where (p_except is null or c.id is distinct from p_except)
      and (p_year is null or c.year is not null)
      and (p_mileage is null or c.mileage is not null)
      and case when t.use_generation
                 then abs(p_year - c.year) <= 3 and c.generation = p_generation
               when t.use_near then abs(p_year - c.year) <= 3
               else true
          end
  ) f;
$$;

comment on function public.comparable_prices(integer, integer, integer, integer, integer, uuid[], integer[], integer[], numeric[], integer[], integer[], integer[], uuid, boolean, numeric, numeric, numeric, numeric) is
  'The comparables of a bike (packed in arrays) brought to its year, mileage and version: how many, the median and the quartiles (N.142). Pure; no search_path so that it is inlined.';

revoke all on function public.comparable_prices(integer, integer, integer, integer, integer, uuid[], integer[], integer[], numeric[], integer[], integer[], integer[], uuid, boolean, numeric, numeric, numeric, numeric) from public, anon, authenticated;
grant execute on function public.comparable_prices(integer, integer, integer, integer, integer, uuid[], integer[], integer[], numeric[], integer[], integer[], integer[], uuid, boolean, numeric, numeric, numeric, numeric) to anon, authenticated;

-- 1. The listings' fair values: the live ads and the likely sales, each
--    through comparable_prices (the same columns as before).
create or replace view public.listing_fair_prices
with (security_invoker = true) as
with live as (
  select l.id, l.motorcycle_id, l.year, l.mileage, l.price,
         public.model_generation(m.generation_years, l.year::integer) as generation,
         public.listing_is_e_clutch(
           coalesce(l.text_extras, public.listing_extras(l.variant, l.description)))::integer
           as e_clutch,
         public.listing_is_a2_limited(
           coalesce(l.text_signals, public.description_signals(l.variant, l.description)))::integer
           as a2_limited
  from public.listings l
  join public.motorcycles m on m.id = l.motorcycle_id
  where l.status in ('active', 'price_changed')
    and l.duplicate_of is null
    and l.price >= 300
),
-- Each model's live ads packed once (N.113).
models as (
  select c.motorcycle_id,
         array_agg(c.id order by c.id) as ids,
         array_agg(c.year::integer order by c.id) as years,
         array_agg(c.mileage order by c.id) as kms,
         array_agg(c.price order by c.id) as prices,
         array_agg(c.generation order by c.id) as generations,
         array_agg(c.e_clutch order by c.id) as e_clutches,
         array_agg(c.a2_limited order by c.id) as a2_limiteds
  from live c
  group by c.motorcycle_id
),
-- The ads gone in the last 90 days that likely sold (N.139).
sold as (
  select g.id, g.motorcycle_id, g.year, g.mileage, g.price,
         public.model_generation(m.generation_years, g.year::integer) as generation,
         public.listing_is_e_clutch(
           coalesce(g.text_extras, public.listing_extras(g.variant, g.description)))::integer
           as e_clutch,
         public.listing_is_a2_limited(
           coalesce(g.text_signals, public.description_signals(g.variant, g.description)))::integer
           as a2_limited
  from public.listings g
  join public.motorcycles m on m.id = g.motorcycle_id
  where g.status in ('removed', 'sold')
    and g.last_seen_at >= now() - interval '90 days'
    and g.duplicate_of is null
    and g.price >= 300
    and public.exit_kind(g) in ('sold_in_text', 'likely_sold')
),
sold_models as (
  select c.motorcycle_id,
         array_agg(c.year::integer order by c.id) as years,
         array_agg(c.mileage order by c.id) as kms,
         array_agg(c.price order by c.id) as prices,
         array_agg(c.generation order by c.id) as generations,
         array_agg(c.e_clutch order by c.id) as e_clutches,
         array_agg(c.a2_limited order by c.id) as a2_limiteds
  from sold c
  group by c.motorcycle_id
),
premiums as (
  select p.motorcycle_id,
         coalesce(max(p.premium) filter (where p.version = 'e_clutch'), 0) as e_clutch,
         max(p.with_count) filter (where p.version = 'e_clutch') as e_clutch_ads,
         coalesce(max(p.premium) filter (where p.version = 'a2_limited'), 0) as a2_limited,
         max(p.with_count) filter (where p.version = 'a2_limited') as a2_limited_ads
  from public.model_version_premiums p
  group by p.motorcycle_id
)
select l.id as listing_id,
       f.comparable_count::bigint as comparable_count,
       public.blend_fair_price(f.median_price, s.median_price, s.comparable_count) as fair_price,
       case when l.e_clutch + l.a2_limited > 0 and pr.motorcycle_id is not null
            then public.version_premium_notes(
                   l.e_clutch = 1, pr.e_clutch, pr.e_clutch_ads,
                   l.a2_limited = 1, pr.a2_limited, pr.a2_limited_ads)
       end as version_premiums,
       f.median_price as asking_price,
       s.comparable_count as sold_count,
       s.median_price as sold_price,
       public.sold_price_weight(s.comparable_count) as sold_weight
from live l
join models a on a.motorcycle_id = l.motorcycle_id
join public.model_depreciation d on d.motorcycle_id = l.motorcycle_id
left join premiums pr on pr.motorcycle_id = l.motorcycle_id
left join sold_models so on so.motorcycle_id = l.motorcycle_id
cross join lateral public.comparable_prices(
  l.year, l.mileage, l.generation, l.e_clutch, l.a2_limited,
  a.ids, a.years, a.kms, a.prices, a.generations, a.e_clutches, a.a2_limiteds,
  l.id, true, d.per_year, d.per_1000km, pr.e_clutch, pr.a2_limited) f
cross join lateral public.comparable_prices(
  l.year, l.mileage, l.generation, l.e_clutch, l.a2_limited,
  null, so.years, so.kms, so.prices, so.generations, so.e_clutches, so.a2_limiteds,
  null, true, d.per_year, d.per_1000km, pr.e_clutch, pr.a2_limited) s
where f.comparable_count > 0;

-- 2. A bike of one's own (bike_value_in_years, typed_ad_score): the plain
--    version's value, its range from the live ads' quartiles; no tiers
--    when the comparables' years are chosen.
create or replace function public.bike_value_parts(
  p_motorcycle_id uuid,
  p_year integer,
  p_mileage integer,
  p_from_year integer,
  p_to_year integer
)
returns table(comparable_count integer, fair_price numeric,
              low_price numeric, high_price numeric,
              asking_price numeric, sold_count integer,
              sold_price numeric, sold_weight numeric)
language sql
stable
set search_path = ''
as $$
  with model as (
    select m.generation_years as years,
           public.model_generation(m.generation_years, p_year) as generation
    from public.motorcycles m where m.id = p_motorcycle_id
  ),
  premiums as (
    select coalesce(max(p.premium) filter (where p.version = 'e_clutch'), 0) as e_clutch,
           coalesce(max(p.premium) filter (where p.version = 'a2_limited'), 0) as a2_limited
    from public.model_version_premiums p
    where p.motorcycle_id = p_motorcycle_id
  ),
  comparables as (
    select c.year::integer as year, c.mileage, c.price,
           c.status in ('removed', 'sold') as sold,
           public.model_generation(g.years, c.year::integer) as generation,
           public.listing_is_e_clutch(
             coalesce(c.text_extras, public.listing_extras(c.variant, c.description)))::integer
             as e_clutch,
           public.listing_is_a2_limited(
             coalesce(c.text_signals, public.description_signals(c.variant, c.description)))::integer
             as a2_limited
    from public.listings c
    cross join model g
    where c.motorcycle_id = p_motorcycle_id
      and c.duplicate_of is null
      and c.price >= 300
      and (p_from_year is null or c.year >= p_from_year)
      and (p_to_year is null or c.year <= p_to_year)
      and (c.status in ('active', 'price_changed')
           or (c.status in ('removed', 'sold')
               and c.last_seen_at >= now() - interval '90 days'
               and public.exit_kind(c) in ('sold_in_text', 'likely_sold')))
  ),
  packed as (
    select array_agg(c.year) filter (where not c.sold) as years,
           array_agg(c.mileage) filter (where not c.sold) as kms,
           array_agg(c.price) filter (where not c.sold) as prices,
           array_agg(c.generation) filter (where not c.sold) as generations,
           array_agg(c.e_clutch) filter (where not c.sold) as e_clutches,
           array_agg(c.a2_limited) filter (where not c.sold) as a2_limiteds,
           array_agg(c.year) filter (where c.sold) as sold_years,
           array_agg(c.mileage) filter (where c.sold) as sold_kms,
           array_agg(c.price) filter (where c.sold) as sold_prices,
           array_agg(c.generation) filter (where c.sold) as sold_generations,
           array_agg(c.e_clutch) filter (where c.sold) as sold_e_clutches,
           array_agg(c.a2_limited) filter (where c.sold) as sold_a2_limiteds
    from comparables c
  )
  select
    a.comparable_count,
    v.fair_price,
    -- The range moves with the value.
    round(a.low_price * v.fair_price / nullif(a.median_price, 0), 2),
    round(a.high_price * v.fair_price / nullif(a.median_price, 0), 2),
    a.median_price,
    s.comparable_count,
    s.median_price,
    public.sold_price_weight(s.comparable_count)
  from packed k
  cross join model g
  cross join premiums pr
  left join public.model_depreciation d on d.motorcycle_id = p_motorcycle_id
  -- The plain version (0, 0); the tiers only without chosen years.
  cross join lateral public.comparable_prices(
    p_year, p_mileage, g.generation, 0, 0,
    null, k.years, k.kms, k.prices, k.generations, k.e_clutches, k.a2_limiteds,
    null, p_from_year is null and p_to_year is null,
    coalesce(d.per_year, 0.04), coalesce(d.per_1000km, 0.002),
    pr.e_clutch, pr.a2_limited) a
  cross join lateral public.comparable_prices(
    p_year, p_mileage, g.generation, 0, 0,
    null, k.sold_years, k.sold_kms, k.sold_prices, k.sold_generations,
    k.sold_e_clutches, k.sold_a2_limiteds,
    null, p_from_year is null and p_to_year is null,
    coalesce(d.per_year, 0.04), coalesce(d.per_1000km, 0.002),
    pr.e_clutch, pr.a2_limited) s
  cross join lateral (
    select public.blend_fair_price(a.median_price, s.median_price, s.comparable_count)
             as fair_price
  ) v;
$$;

-- 3. The last price of the likely sales (exit_price): the same rules,
--    without versions, as before.
create or replace function public.exit_price(p_motorcycle_id uuid, p_year integer,
                                             p_mileage integer default null,
                                             p_except uuid default null)
returns table(gone_count integer, median_price numeric)
language sql stable
set search_path = ''
as $$
  with excepted as (
    select e.id, e.duplicate_of
    from public.listings e
    where e.id = p_except
  ),
  model as (
    select m.generation_years as years,
           public.model_generation(m.generation_years, p_year) as generation
    from public.motorcycles m where m.id = p_motorcycle_id
  ),
  packed as (
    select array_agg(c.year::integer) as years,
           array_agg(c.mileage) as kms,
           array_agg(c.price) as prices,
           array_agg(public.model_generation(g.years, c.year::integer)) as generations,
           array_agg(0) as zeros
    from public.listings c
    cross join model g
    where c.motorcycle_id = p_motorcycle_id
      and c.status in ('removed', 'sold')
      and c.last_seen_at >= now() - interval '90 days'
      and c.duplicate_of is null
      and c.price >= 300
      and public.exit_kind(c) in ('sold_in_text', 'likely_sold')
      and not exists (
        select 1 from excepted x
        where c.id = x.id or c.id = x.duplicate_of
      )
  )
  select f.comparable_count, f.median_price
  from packed k
  cross join model g
  left join public.model_depreciation d on d.motorcycle_id = p_motorcycle_id
  cross join lateral public.comparable_prices(
    p_year, p_mileage, g.generation, 0, 0,
    null, k.years, k.kms, k.prices, k.generations, k.zeros, k.zeros,
    null, true,
    coalesce(d.per_year, 0.04), coalesce(d.per_1000km, 0.002),
    0, 0) f;
$$;
