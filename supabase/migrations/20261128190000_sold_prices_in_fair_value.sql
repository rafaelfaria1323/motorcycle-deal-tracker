-- The likely sales in the fair value (N.139).
--
-- A listing's fair value was the median of its model's other live ads:
-- asking prices only. The ads still for sale lean dear (the well-priced
-- ones go first and the dear ones stay), so the estimate leant dear too.
-- The last price of the model's ads that left in the last 90 days and were
-- likely sold (exit_kind sold_in_text or likely_sold, as exit_price, F.11,
-- N.61) is the market's nearest figure to a sale, and the weekly score
-- check (score_check_models) has shown where those sat against the
-- estimate since N.61. It now goes into the estimate.
--
-- The blend (statistics, no AI): fair value = (1 - w) x the median of the
-- live ads + w x the median of the likely sales, each brought to the
-- listing's year, mileage and version the same way (the same tiers: the
-- same generation within 3 years from 5, else within 3 years from 5, else
-- all, counted among the sales apart). w = n / (n + 20) for n likely
-- sales, from 5 and at most 0.5 (sold_price_weight): 5 sales 20 %, 10 a
-- third, 20 or more a half. Below 5 nothing changes. The live ads still
-- decide whether there are enough to compare with (3, comparable_count).
--
-- Where it counts: listing_fair_prices (so the Deal Score's price slice,
-- the risk's price signal, the market position and the offer), the value
-- of a bike of one's own (bike_value_in_years, through bike_value_parts;
-- the range moves with the value) and the typed ad's score. The breakdown
-- keeps asking_median, sold_price, sold_count and sold_weight when sales
-- counted ("Cálculo da pontuação" names both). exit_price, gone_deals and
-- market behaviour stay as they were.

-- 1. How much the likely sales weigh, and the blend (pure).
create function public.sold_price_weight(p_sold_count integer)
returns numeric
language sql
immutable
set search_path = ''
as $$
  select case when p_sold_count >= 5
              then round(least(0.5, p_sold_count / (p_sold_count + 20.0)), 3)
              else 0
         end;
$$;

create function public.blend_fair_price(
  p_asking numeric,
  p_sold numeric,
  p_sold_count integer
)
returns numeric
language sql
immutable
set search_path = ''
as $$
  select case when p_asking is null then null
              when p_sold is null or public.sold_price_weight(p_sold_count) = 0
                then p_asking
              else round(p_asking * (1 - public.sold_price_weight(p_sold_count))
                         + p_sold * public.sold_price_weight(p_sold_count), 2)
         end;
$$;

revoke all on function public.sold_price_weight(integer) from public, anon, authenticated;
revoke all on function public.blend_fair_price(numeric, numeric, integer) from public, anon, authenticated;
grant execute on function public.sold_price_weight(integer) to anon, authenticated;
grant execute on function public.blend_fair_price(numeric, numeric, integer) to anon, authenticated;

-- 2. Fair prices: the live ads' median as before (now asking_price), the
-- likely sales' median brought to the listing the same way, and the blend
-- (fair_price). New columns go last, as a view's must.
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
models as (
  select c.motorcycle_id,
         array_agg(c.id order by c.id)         as ids,
         array_agg(c.year order by c.id)       as years,
         array_agg(c.mileage order by c.id)    as kms,
         array_agg(c.price order by c.id)      as prices,
         array_agg(c.generation order by c.id) as generations,
         array_agg(c.e_clutch order by c.id)   as e_clutches,
         array_agg(c.a2_limited order by c.id) as a2_limiteds
  from live c
  group by c.motorcycle_id
),
-- The ads that left in the last 90 days and were likely sold, at their
-- last price (as exit_price).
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
         array_agg(c.year order by c.id)       as years,
         array_agg(c.mileage order by c.id)    as kms,
         array_agg(c.price order by c.id)      as prices,
         array_agg(c.generation order by c.id) as generations,
         array_agg(c.e_clutch order by c.id)   as e_clutches,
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
select l.id as listing_id, f.comparable_count,
       public.blend_fair_price(f.fair_price, s.sold_price, s.sold_count::integer)
         as fair_price,
       case when l.e_clutch + l.a2_limited > 0 and pr.motorcycle_id is not null
            then public.version_premium_notes(
                   l.e_clutch = 1, pr.e_clutch, pr.e_clutch_ads,
                   l.a2_limited = 1, pr.a2_limited, pr.a2_limited_ads)
       end as version_premiums,
       f.fair_price as asking_price,
       s.sold_count::integer as sold_count,
       s.sold_price,
       public.sold_price_weight(s.sold_count::integer) as sold_weight
from live l
join models a on a.motorcycle_id = l.motorcycle_id
join public.model_depreciation d on d.motorcycle_id = l.motorcycle_id
left join premiums pr on pr.motorcycle_id = l.motorcycle_id
left join sold_models so on so.motorcycle_id = l.motorcycle_id
-- Comparables without year or mileage are left out when the listing has
-- them; the same generation within 3 years when 5+, else within 3 years
-- when 5+, else all.
cross join lateral (
  select count(*) filter (where abs(l.year - c.year) <= 3
                            and l.generation = c.generation) >= 5 as use_generation,
         count(*) filter (where abs(l.year - c.year) <= 3) >= 5 as use_near
  from unnest(a.ids, a.years, a.kms, a.generations) as c(id, year, mileage, generation)
  where c.id <> l.id
    and (l.year is null or c.year is not null)
    and (l.mileage is null or c.mileage is not null)
) ch
cross join lateral (
  select count(*) as comparable_count,
         round(percentile_cont(0.5) within group (
           order by c.price::double precision
                    * greatest(0.35, least(2.5, exp((
                        d.per_year * coalesce(l.year - c.year, 0)
                        - d.per_1000km * coalesce(l.mileage - c.mileage, 0) / 1000.0
                      )::double precision)))
                    -- The comparable at the listing's version.
                    * exp((
                        coalesce(pr.e_clutch, 0) * (l.e_clutch - c.e_clutch)
                        + coalesce(pr.a2_limited, 0) * (l.a2_limited - c.a2_limited)
                      )::double precision)
         )::numeric, 2) as fair_price
  from unnest(a.ids, a.years, a.kms, a.prices, a.generations,
              a.e_clutches, a.a2_limiteds)
         as c(id, year, mileage, price, generation, e_clutch, a2_limited)
  where c.id <> l.id
    and (l.year is null or c.year is not null)
    and (l.mileage is null or c.mileage is not null)
    and case when ch.use_generation
               then abs(l.year - c.year) <= 3 and l.generation = c.generation
             when ch.use_near then abs(l.year - c.year) <= 3
             else true
        end
) f
-- The likely sales: the same tiers, counted among them.
cross join lateral (
  select count(*) filter (where abs(l.year - c.year) <= 3
                            and l.generation = c.generation) >= 5 as use_generation,
         count(*) filter (where abs(l.year - c.year) <= 3) >= 5 as use_near
  from unnest(so.years, so.kms, so.generations) as c(year, mileage, generation)
  where (l.year is null or c.year is not null)
    and (l.mileage is null or c.mileage is not null)
) sch
cross join lateral (
  select count(*) as sold_count,
         round(percentile_cont(0.5) within group (
           order by c.price::double precision
                    * greatest(0.35, least(2.5, exp((
                        d.per_year * coalesce(l.year - c.year, 0)
                        - d.per_1000km * coalesce(l.mileage - c.mileage, 0) / 1000.0
                      )::double precision)))
                    * exp((
                        coalesce(pr.e_clutch, 0) * (l.e_clutch - c.e_clutch)
                        + coalesce(pr.a2_limited, 0) * (l.a2_limited - c.a2_limited)
                      )::double precision)
         )::numeric, 2) as sold_price
  from unnest(so.years, so.kms, so.prices, so.generations,
              so.e_clutches, so.a2_limiteds)
         as c(year, mileage, price, generation, e_clutch, a2_limited)
  where (l.year is null or c.year is not null)
    and (l.mileage is null or c.mileage is not null)
    and case when sch.use_generation
               then abs(l.year - c.year) <= 3 and l.generation = c.generation
             when sch.use_near then abs(l.year - c.year) <= 3
             else true
        end
) s
where f.comparable_count > 0;

-- 3. A bike of one's own: the plain version's value from the live ads and
-- the likely sales, with the parts the typed ad's breakdown names.
create function public.bike_value_parts(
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
  with generations as (
    select m.generation_years as years
    from public.motorcycles m where m.id = p_motorcycle_id
  ),
  premiums as (
    select coalesce(max(p.premium) filter (where p.version = 'e_clutch'), 0) as e_clutch,
           coalesce(max(p.premium) filter (where p.version = 'a2_limited'), 0) as a2_limited
    from public.model_version_premiums p
    where p.motorcycle_id = p_motorcycle_id
  ),
  comparables as (
    select c.year, c.mileage, c.price,
           c.status in ('removed', 'sold') as sold,
           p_year is not null and abs(p_year - c.year) <= 3 as near,
           p_year is not null and abs(p_year - c.year) <= 3
             and public.model_generation(g.years, c.year)
                 = public.model_generation(g.years, p_year) as same_generation,
           public.listing_is_e_clutch(
             coalesce(c.text_extras, public.listing_extras(c.variant, c.description)))
             as e_clutch,
           public.listing_is_a2_limited(
             coalesce(c.text_signals, public.description_signals(c.variant, c.description)))
             as a2_limited
    from public.listings c
    cross join generations g
    where c.motorcycle_id = p_motorcycle_id
      and c.duplicate_of is null
      and c.price >= 300
      and (p_year is null or c.year is not null)
      and (p_mileage is null or c.mileage is not null)
      and (p_from_year is null or c.year >= p_from_year)
      and (p_to_year is null or c.year <= p_to_year)
      and (c.status in ('active', 'price_changed')
           or (c.status in ('removed', 'sold')
               and c.last_seen_at >= now() - interval '90 days'
               and public.exit_kind(c) in ('sold_in_text', 'likely_sold')))
  ),
  -- The tiers apart for the live ads and the likely sales.
  tiers as (
    select s.sold,
           count(*) filter (where s.same_generation) >= 5 as use_generation,
           count(*) filter (where s.near) >= 5 as use_near
    from comparables s
    group by s.sold
  ),
  chosen as (
    select c.*
    from comparables c
    left join tiers t on t.sold = c.sold
    where case
      when p_from_year is not null or p_to_year is not null then true
      when t.use_generation then c.same_generation
      when t.use_near then c.near
      else true
    end
  ),
  adjusted as (
    select ch.sold,
           ch.price * public.age_mileage_factor(
             p_year - ch.year,
             p_mileage - ch.mileage,
             coalesce(d.per_year, 0.04),
             coalesce(d.per_1000km, 0.002)
           )
           / exp(pr.e_clutch * ch.e_clutch::integer
                 + pr.a2_limited * ch.a2_limited::integer) as price
    from chosen ch
    cross join premiums pr
    left join public.model_depreciation d on d.motorcycle_id = p_motorcycle_id
  ),
  parts as (
    select
      count(*) filter (where not a.sold)::integer as comparable_count,
      round((percentile_cont(0.5)  within group (order by a.price)
               filter (where not a.sold))::numeric, 2) as asking_price,
      round((percentile_cont(0.25) within group (order by a.price)
               filter (where not a.sold))::numeric, 2) as low_price,
      round((percentile_cont(0.75) within group (order by a.price)
               filter (where not a.sold))::numeric, 2) as high_price,
      count(*) filter (where a.sold)::integer as sold_count,
      round((percentile_cont(0.5)  within group (order by a.price)
               filter (where a.sold))::numeric, 2) as sold_price
    from adjusted a
  )
  select
    p.comparable_count,
    v.fair_price,
    -- The range moves with the value.
    round(p.low_price * v.fair_price / nullif(p.asking_price, 0), 2),
    round(p.high_price * v.fair_price / nullif(p.asking_price, 0), 2),
    p.asking_price,
    p.sold_count,
    p.sold_price,
    public.sold_price_weight(p.sold_count)
  from parts p
  cross join lateral (
    select public.blend_fair_price(p.asking_price, p.sold_price, p.sold_count)
             as fair_price
  ) v;
$$;

revoke all on function public.bike_value_parts(uuid, integer, integer, integer, integer) from public, anon, authenticated;
grant execute on function public.bike_value_parts(uuid, integer, integer, integer, integer) to anon, authenticated;

create or replace function public.bike_value_in_years(
  p_motorcycle_id uuid,
  p_year integer,
  p_mileage integer,
  p_from_year integer,
  p_to_year integer
)
returns table(comparable_count integer, fair_price numeric,
              low_price numeric, high_price numeric)
language sql
stable
set search_path = ''
as $$
  select v.comparable_count, v.fair_price, v.low_price, v.high_price
  from public.bike_value_parts(p_motorcycle_id, p_year, p_mileage,
                               p_from_year, p_to_year) v;
$$;

-- 4. A typed ad: the blend, and its parts in the breakdown (otherwise as in
-- 20261128150000_version_premiums.sql).
create or replace function public.typed_ad_score(p_motorcycle_id uuid, p_year integer, p_mileage integer, p_price numeric, p_private_seller boolean, p_registrations integer DEFAULT NULL::integer, p_service_book boolean DEFAULT NULL::boolean, p_warranty boolean DEFAULT false, p_damage text DEFAULT NULL::text, p_description text DEFAULT NULL::text, p_from_year integer DEFAULT NULL::integer, p_to_year integer DEFAULT NULL::integer, p_variant text DEFAULT NULL::text, p_origin text DEFAULT NULL::text) RETURNS TABLE(deal_score smallint, risk_score smallint, breakdown jsonb)
    LANGUAGE sql STABLE SECURITY DEFINER
    SET search_path TO ''
    SET jit TO 'off'
    AS $$
  with model as (
    select m.id, coalesce(m.engine_cc_max, m.engine_cc_min) as engine_cc,
           coalesce(m.new_price_from_ads, m.new_price_reference) as new_price
    from public.motorcycles m
    where m.id = p_motorcycle_id
  ),
  typed as (
    select
      md.*,
      nullif(btrim(coalesce(p_description, '')), '') as description,
      public.listing_extras(nullif(btrim(coalesce(p_variant, '')), ''), p_description) as extras,
      (select coalesce(array_agg(distinct s), '{}'::text[])
       from unnest(
         public.description_signals(nullif(btrim(coalesce(p_variant, '')), ''), p_description)
         || case p_damage
              when 'accident' then array['possible_accident']
              when 'dropped' then array['cosmetic_damage']
              else '{}'::text[]
            end) s) as signals
    from model md
  ),
  premiums as (
    select coalesce(max(p.premium) filter (where p.version = 'e_clutch'), 0) as e_clutch,
           max(p.with_count) filter (where p.version = 'e_clutch') as e_clutch_ads,
           coalesce(max(p.premium) filter (where p.version = 'a2_limited'), 0) as a2_limited,
           max(p.with_count) filter (where p.version = 'a2_limited') as a2_limited_ads
    from public.model_version_premiums p
    where p.motorcycle_id = p_motorcycle_id
  ),
  input as (
    select
      t.*,
      v.comparable_count,
      v.sold_count, v.sold_weight,
      round(v.asking_price * exp(
        pr.e_clutch * public.listing_is_e_clutch(t.extras)::integer
        + pr.a2_limited * public.listing_is_a2_limited(t.signals)::integer), 2)
        as asking_price,
      round(v.sold_price * exp(
        pr.e_clutch * public.listing_is_e_clutch(t.extras)::integer
        + pr.a2_limited * public.listing_is_a2_limited(t.signals)::integer), 2)
        as sold_price,
      round(v.fair_price * exp(
        pr.e_clutch * public.listing_is_e_clutch(t.extras)::integer
        + pr.a2_limited * public.listing_is_a2_limited(t.signals)::integer), 2)
        as fair_price,
      public.version_premium_notes(
        public.listing_is_e_clutch(t.extras), pr.e_clutch, pr.e_clutch_ads,
        public.listing_is_a2_limited(t.signals), pr.a2_limited, pr.a2_limited_ads)
        as version_premiums
    from typed t
    cross join premiums pr
    cross join lateral public.bike_value_parts(t.id, p_year, p_mileage, p_from_year, p_to_year) v
  ),
  risk as (
    select i.*, r.risk_score, r.reasons
    from input i
    cross join lateral public.risk_from_signals(
      p_price,
      case when i.comparable_count >= 3 then i.fair_price end,
      p_year, p_mileage, i.description,
      -- The place isn't asked: no "no location" sign.
      'typed',
      -- A pasted description is the ad's whole text.
      i.description is not null,
      coalesce(p_private_seller, false),
      p_registrations, p_service_book,
      -- The person says it was imported (B.6): the stored ads' sign.
      case when p_origin = 'imported' then 'imported' end,
      case when p_warranty then current_date + 1 end,
      0, null,
      i.signals) r
  ),
  scored as (
    select
      r.*,
      public.damage_allowance(r.reasons) as allowance,
      public.legalisation_cost(
        r.reasons, r.engine_cc,
        case when p_price >= 300 then p_price else r.fair_price end,
        p_year, p_mileage) as legalisation,
      case when p_year is not null
            and public.decimal_year() - (p_year + 0.5) <= 2
            and public.mileage_use_score(p_mileage, p_year) = 100
           then r.new_price
      end as near_new_price,
      coalesce(public.mileage_use_score(p_mileage, p_year),
               case when p_year is not null then 50 end) as m_score,
      public.age_score(p_year) as y_score
    from risk r
  ),
  priced as (
    select s1.*,
           case when s1.new_score > s1.market_score or s1.market_score is null
                then coalesce(s1.new_score, s1.market_score)
                else s1.market_score
           end as price_score
    from (
      select s0.*,
             case when s0.comparable_count >= 3 and s0.fair_price > 0
                  then public.price_score(p_price, greatest(s0.compared_value, 1), 2.5)
             end as market_score,
             case when s0.allowance = 0 and s0.legalisation = 0
                   and s0.near_new_price > 0
                  then public.price_score(p_price, s0.near_new_price, 2.5)
             end as new_score
      from (
        select s.*,
               s.fair_price * (1 - s.allowance) as damaged_value,
               s.fair_price * (1 - s.allowance) - s.legalisation as compared_value
        from scored s
      ) s0
    ) s1
  )
  select
    coalesce(least(c.deal_score,
                   public.damage_cap(p.reasons),
                   public.legalisation_cap(p.reasons)),
             c.deal_score),
    p.risk_score,
    c.breakdown || jsonb_build_object(
      'market_price',         p.fair_price,
      'pct_below_market',
        case when p.fair_price > 0
             then round((p.fair_price - p_price) / p.fair_price * 100, 1)
        end,
      'market_listing_count', p.comparable_count,
      'version_premiums',     p.version_premiums,
      'asking_median',
        case when p.sold_weight > 0 then round(p.asking_price) end,
      'sold_price',
        case when p.sold_weight > 0 then round(p.sold_price) end,
      'sold_count',
        case when p.sold_weight > 0 then p.sold_count end,
      'sold_weight',          nullif(p.sold_weight, 0),
      'risk_reasons',         to_jsonb(coalesce(p.reasons, '{}'::text[])),
      'extras',               to_jsonb(p.extras),
      'valued_extras',        to_jsonb(public.valued_extras(p.extras)),
      'damage_allowance',     nullif(p.allowance, 0),
      'damaged_value',
        case when p.allowance > 0 then round(p.damaged_value) end,
      'pct_below_damaged_value',
        case when p.allowance > 0 and p.damaged_value > 0
             then round((p.damaged_value - p_price) / p.damaged_value * 100, 1)
        end,
      'new_price',            round(p.near_new_price),
      'pct_below_new',
        case when p.near_new_price > 0
             then round((p.near_new_price - p_price) / p.near_new_price * 100, 1)
        end,
      'legalisation_cost',
        case when p.legalisation > 0 then round(p.legalisation) end,
      'legalised_value',
        case when p.legalisation > 0 then round(p.compared_value) end,
      'pct_below_legalised_value',
        case when p.legalisation > 0 and p.compared_value > 0
             then round((p.compared_value - p_price) / p.compared_value * 100, 1)
        end,
      'capped_for_legalisation',
        coalesce(c.deal_score > public.legalisation_cap(p.reasons), false),
      'price_from_new',
        coalesce(p.new_score > p.market_score
                 or (p.market_score is null and p.new_score is not null), false),
      'capped_for_damage',
        coalesce(c.deal_score > public.damage_cap(p.reasons), false)
    )
  from priced p
  cross join lateral public.combine_deal_score(
    p.price_score, p.m_score, p.y_score, p.risk_score,
    cardinality(public.valued_extras(p.extras)), null
  ) c
  where p_price >= 300
$$;


-- 5. The run keeps the parts in each breakdown (otherwise as in
-- 20261128150000_version_premiums.sql).
create or replace function public.recalculate_deal_scores() RETURNS integer
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    SET jit TO 'off'
    AS $$
declare
  n integer;
begin
  perform public.refresh_new_prices_from_ads();

  with dealer_counts as materialized (
    select d.dealer_key, d.bikes,
           public.dealer_problems(d.relisted, d.sharp_changes,
                                  d.missing_mileage, d.repeated) as problems
    from public.dealer_reliability d
  ),
  dealers as (
    select c.dealer_key, c.bikes,
           public.dealer_score(c.bikes, c.problems, p.rate) as score
    from dealer_counts c
    cross join (
      select sum(problems) / nullif(sum(bikes), 0) as rate
      from dealer_counts
      where bikes >= 5
    ) p
  ),
  fair as materialized (
    select f.listing_id, f.comparable_count, f.fair_price, f.version_premiums,
           f.asking_price, f.sold_count, f.sold_price, f.sold_weight
    from public.listing_fair_prices f
  ),
  scored as materialized (
    select
      l.id,
      l.price,
      f.fair_price as market_price,
      f.version_premiums,
      f.asking_price,
      f.sold_count,
      f.sold_price,
      f.sold_weight,
      public.damage_allowance(rs.reasons) as allowance,
      -- Not yet legalised in Portugal (N.52): what that costs comes off.
      public.legalisation_cost(
        rs.reasons, coalesce(m.engine_cc_max, m.engine_cc_min),
        case when l.price >= 300 then l.price else f.fair_price end,
        l.year, l.mileage) as legalisation,
      round((f.fair_price - l.price) / f.fair_price * 100, 1) as pct_below_market,
      f.comparable_count as listing_count,
      -- Nearly new (2 years or less from mid-year, at most half the normal
      -- mileage): also compared with the price of a new one (N.51).
      case when l.year is not null
            and public.decimal_year() - (l.year + 0.5) <= 2
            and public.mileage_use_score(l.mileage, l.year) = 100
           then coalesce(m.new_price_from_ads, m.new_price_reference)
      end as new_price,
      coalesce(public.mileage_use_score(l.mileage, l.year),
               -- Hidden mileage: no better than an average-to-high one.
               case when l.year is not null then 50 end) as m_score,
      public.age_score(l.year)        as y_score,
      rs.risk_score,
      rs.reasons,
      coalesce(l.text_extras,
               public.listing_extras(l.variant, l.description)) as extras,
      dl.score as seller_score,
      dl.bikes as dealer_bikes
    from public.listings l
    join public.motorcycles m on m.id = l.motorcycle_id
    left join fair f on f.listing_id = l.id
    left join lateral public.listing_risk(
      l, case when f.comparable_count >= 3 then f.fair_price end) rs on true
    left join dealers dl
      on l.seller_type = 'dealer'
     and dl.dealer_key = lower(btrim(l.seller_name))
    where l.status in ('active', 'price_changed')
      and l.duplicate_of is null
      and l.motorcycle_id is not null
  ),
  combined as (
    select
      s.id,
      s.risk_score,
      s.allowance,
      -- least ignores nulls: the lower of the caps that apply.
      coalesce(least(c.deal_score,
                     public.damage_cap(s.reasons),
                     public.legalisation_cap(s.reasons)),
               c.deal_score) as deal_score,
      c.breakdown || jsonb_build_object(
        'market_price',         s.market_price,
        'pct_below_market',     s.pct_below_market,
        'market_listing_count', s.listing_count,
        'version_premiums',     s.version_premiums,
        'asking_median',
          case when s.sold_weight > 0 then round(s.asking_price) end,
        'sold_price',
          case when s.sold_weight > 0 then round(s.sold_price) end,
        'sold_count',
          case when s.sold_weight > 0 then s.sold_count end,
        'sold_weight',          nullif(s.sold_weight, 0),
        'risk_reasons',         to_jsonb(coalesce(s.reasons, '{}'::text[])),
        'extras',               to_jsonb(s.extras),
        'valued_extras',        to_jsonb(public.valued_extras(s.extras)),
        'dealer_bikes',         s.dealer_bikes,
        'damage_allowance',     nullif(s.allowance, 0),
        'damaged_value',
          case when s.allowance > 0 then round(s.damaged_value) end,
        'pct_below_damaged_value',
          case when s.allowance > 0 and s.damaged_value > 0
               then round((s.damaged_value - s.price) / s.damaged_value * 100, 1)
          end,
        'new_price',            round(s.new_price),
        'pct_below_new',
          case when s.new_price > 0
               then round((s.new_price - s.price) / s.new_price * 100, 1)
          end,
        'legalisation_cost',
          case when s.legalisation > 0 then round(s.legalisation) end,
        'legalised_value',
          case when s.legalisation > 0 then round(s.compared_value) end,
        'pct_below_legalised_value',
          case when s.legalisation > 0 and s.compared_value > 0
               then round((s.compared_value - s.price) / s.compared_value * 100, 1)
          end,
        'capped_for_legalisation',
          coalesce(c.deal_score > public.legalisation_cap(s.reasons), false),
        'price_from_new',       coalesce(s.new_score > s.market_score
                                         or (s.market_score is null
                                             and s.new_score is not null), false),
        'capped_for_damage',
          coalesce(c.deal_score > public.damage_cap(s.reasons), false)
      ) as breakdown
    from (
      -- The price is scored against the value of the bike with its damage,
      -- so a damaged bike well below that still ranks high.
      -- A nearly new bike takes the better of that and its price against a
      -- new one's (not a damaged one: the damage is unseen; nor one still
      -- to be legalised).
      select s1.*,
             case when s1.new_score > s1.market_score
                    or s1.market_score is null
                  then coalesce(s1.new_score, s1.market_score)
                  else s1.market_score
             end as price_score
      from (
        select s0.*,
               s0.market_price * (1 - s0.allowance) as damaged_value,
               case when s0.listing_count >= 3
                    then public.price_score(s0.price,
                           greatest(s0.compared_value, 1), 2.5)
               end as market_score,
               case when s0.allowance = 0 and s0.legalisation = 0
                     and s0.new_price > 0
                    then public.price_score(s0.price, s0.new_price, 2.5)
               end as new_score
        from (
          -- The value the price is compared with: the estimate less a
          -- repair allowance and what legalising costs.
          select sc.*,
                 sc.market_price * (1 - sc.allowance) - sc.legalisation
                   as compared_value
          from scored sc
        ) s0
      ) s1
    ) s
    cross join lateral public.combine_deal_score(
      s.price_score, s.m_score, s.y_score, s.risk_score,
      cardinality(public.valued_extras(s.extras)), s.seller_score
    ) c
  )
  ,
  changed as (
    update public.listings l
    set deal_score      = c.deal_score,
        risk_score      = c.risk_score,
        score_breakdown = c.breakdown,
        scored_at       = now()
    from combined c
    where l.id = c.id
      and (l.deal_score, l.risk_score, l.score_breakdown, l.scored_at is null)
          is distinct from (c.deal_score, c.risk_score, c.breakdown, false)
    returning 1
  )
  select count(*) into n from combined;

  update public.listings
  set deal_score = null, risk_score = null,
      score_breakdown = null, scored_at = null
  where (status not in ('active', 'price_changed')
         or duplicate_of is not null
         or motorcycle_id is null)
    and (deal_score is not null or risk_score is not null
         or score_breakdown is not null);

  return n;
end;
$$;

