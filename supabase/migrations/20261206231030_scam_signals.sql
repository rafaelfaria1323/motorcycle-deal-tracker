-- Signs of a scam in an ad's text, as risk signals (N.211). Fake ads are
-- the costliest thing that can happen on OLX, and their text repeats a few
-- patterns. scam_signals() reads three of them, beside the other
-- description rules (description_signals, kept in listings.text_signals):
--   asks_payment_first   a deposit ("sinal"), an advance or a money
--                        transfer service before the bike is seen;
--   seller_away_shipping the seller says they are abroad now, or the bike
--                        goes by courier (not a seller leaving: "vendo
--                        por ir trabalhar para o estrangeiro" is honest);
--   contact_off_site     contact only by e-mail, WhatsApp or Telegram, or
--                        an e-mail address in the text.
-- Denials ("não peço sinal", "não envio por transportadora") don't count.
-- The Risk Score adds 15, 15 and 10 points, for private sellers only: a
-- dealer's deposit or home delivery is ordinary trade. Rules, no AI.

create or replace function public.scam_signals(p_description text)
returns text[]
language sql
immutable
set search_path = ''
as $$
  with t as (
    select regexp_replace(
             lower(coalesce(p_description, '')),
             -- Denials, up to three words before what they deny.
             '(\mn[ãa]o\M|\msem\M|\mnunca\M|\mnem\M|nada\s+de|\mjamais\M)\s+'
             '([^\s.,!?;]+\s+){0,3}?'
             '(sinal|pagamentos?|adiantamentos?|transfer\w*|envi\w*|transportador\w*'
             '|portes|entreg\w*|e-?mails?|whats\s*app|telegram)',
             ' ', 'g') as d
  )
  select array_remove(array[
    case when d ~ ('(\mpag\w*|\mdeix\w*|\mmediante|\mexij\w*|\mexig\w*|\mpe[çc]o\M|\mpede\M'
                   '|\menvi\w*|\mtransfer\w*|\madiant\w*|\mreserv\w*)\s+([^\s.,!?;]+\s+){0,2}?sinal\M')
           or d ~ '\msinal\s+(de\s+)?\d'
           or d ~ '\d\s*(€|eur\w*)?\s+de\s+sinal\M'
           or d ~ '\mpagamento\s+([^\s.,!?;]+\s+)?(antecipad|adiantad|pr[eé]vi)'
           or d ~ '\m(antecipad|adiantad)\w*\s+(\w+\s+)?(pagamento|transfer)'
           or d ~ '\madiantamento\M'
           or d ~ '(western\s*union|money\s*gram|\mpay\s*pal\M)'
      then 'asks_payment_first' end,
    case when d ~ ('(\mestou|encontro-me|me\s+encontro|\mresido|\mvivo|\mmoro|\mausente)\s+([^\s.,!?;]+\s+){0,3}?'
                   '(no\s+estrangeiro|fora\s+do\s+pa[ií]s|fora\s+de\s+portugal'
                   '|em\s+(fran[çc]a|su[ií][çc]a|alemanha|inglaterra|reino\s+unido'
                   '|luxemburgo|b[ée]lgica|holanda|irlanda|angola|mo[çc]ambique)\M)')
           or d ~ '\mtransportadora'
           or d ~ ('\m(envi|entreg|mand)\w*\s+([^\s.,!?;]+\s+){0,3}?(por|com|via|atrav[eé]s\s+d[aeo])\s+'
                   '(\w+\s+)?(transport\w*|correio|ctt|dhl|ups|fedex|seur|gls)\M')
           or d ~ '\mportes\s+(de\s+envio|de\s+transporte|a\s+cargo|inclu[ií]dos|pagos)'
      then 'seller_away_shipping' end,
    case when d ~ ('(\ms[oó]\M|\mapenas|\msomente|\municamente|\mexclusivamente)\s+'
                   '([^\s.,!?;]+\s+){0,2}?(e-?mail|whats\s*app|telegram)\M')
           or d ~ ('\m(contact|fal|respond)\w*\s+([^\s.,!?;]+\s+){0,2}?(por|via|pelo|para\s+o)\s+'
                   '(e-?mail|telegram)\M')
           or d ~ '[a-z0-9._%+-]+@[a-z0-9-]+(\.[a-z0-9-]+)*\.[a-z]{2,}'
      then 'contact_off_site' end
  ], null)
  from t
$$;

revoke all on function public.scam_signals(text) from public, anon, authenticated;

comment on function public.scam_signals(text) is
  'Signs of a scam in an ad''s text: money before the viewing, a seller away who ships, contact off the site (N.211).';

create or replace function public.description_signals(p_variant text, p_description text)
returns text[]
language sql
immutable
set search_path = ''
as $$
  select array_remove(array[
    case when public.mentions_accident(p_description) then 'possible_accident' end,
    case when public.needs_repair(p_description) then 'needs_repair' end,
    case when public.cosmetic_damage(p_description) then 'cosmetic_damage' end,
    public.power_version(p_variant, p_description),
    case when public.single_owner_in_text(p_variant, p_description)
      then 'single_owner_in_text' end,
    public.legalisation_status(p_variant, p_description)
  ], null) || public.scam_signals(p_description)
$$;

create or replace function public.risk_from_signals(
  p_price numeric, p_market_price numeric, p_year integer, p_mileage integer,
  p_description text, p_location text, p_details_known boolean,
  p_private_seller boolean, p_registrations integer, p_service_book boolean,
  p_origin text, p_warranty_until date, p_relists integer,
  p_on_sale_since timestamp with time zone, p_text_signals text[])
returns table(risk_score smallint, reasons text[])
language sql
stable
set search_path = ''
as $$

  -- Measured against the value of the bike with its damage
  -- (damage_allowance): a damaged bike priced like one isn't suspicious.
  with pct as (
    select case
      when p_price is null or p_market_price is null or p_market_price <= 0
        then null
      else (m.value - p_price) / m.value * 100
    end as below
    from (select p_market_price
                 * (1 - public.damage_allowance(p_text_signals)) as value) m
  ),
  signals(code, points) as (
    select 'price_far_below_market'::text, 45 from pct where below >= 25
    union all
    select 'price_below_market', 25 from pct where below >= 15 and below < 25
    union all
    select 'possible_accident', 30
    where 'possible_accident' = any(p_text_signals)
    union all
    select 'needs_repair', 20
    where 'needs_repair' = any(p_text_signals)
    union all
    select 'cosmetic_damage', 5
    where 'cosmetic_damage' = any(p_text_signals)
    union all
    select 'photos_reused', 10
    where 'photos_reused' = any(p_text_signals)
    union all
    select 'stock_photos', 10
    where 'stock_photos' = any(p_text_signals)
    union all
    select 'no_mileage', 15 where p_mileage is null
    union all
    select 'no_year', 10 where p_year is null
    union all
    -- A placeholder ("0", "1", "10") on a bike three or more years old, or
    -- far more than anyone rides in a year (bikes average 3-6 000 km). The
    -- age counts from mid-year registration in days, at least one year, as
    -- expected_mileage does.
    select 'suspicious_mileage', 10
    where p_mileage is not null and p_year is not null
      and (
        (p_mileage < 100
          and p_year <= extract(year from current_date)::integer - 3)
        or p_mileage::numeric
           / greatest(1, public.decimal_year() - (p_year + 0.5))
           > 25000
      )
    union all
    -- Only meaningful once the page was read, and only for private sellers:
    -- dealers rarely write more than boilerplate.
    select 'thin_description', 10
    where p_details_known and p_private_seller
      and char_length(btrim(coalesce(p_description, ''))) < 40
    union all
    select 'no_location', 5
    where nullif(btrim(coalesce(p_location, '')), '') is null
    union all
    select 'many_owners', 15 where p_registrations >= 3
    union all
    select 'no_service_book', 10 where p_service_book = false
    union all
    -- Not yet legalised in Portugal (legalisation_status): more than
    -- imported, which it replaces.
    select v, case v when 'not_legalised_outside_eu' then 20 else 15 end
    from unnest(p_text_signals) v
    where v in ('not_legalised', 'not_legalised_outside_eu')
    union all
    select 'imported', 10 where p_origin is not null and p_origin <> 'national'
      and not coalesce(p_text_signals && array['not_legalised', 'not_legalised_outside_eu'], false)
    union all
    -- The text says something else than the ad's own fields.
    select c, 10 from unnest(public.text_contradictions(
      p_description, p_year, p_mileage, p_origin, p_service_book)) c
    union all
    -- A bike put up again after its ad went (mark_relists): it did not sell
    -- at that price. More when it happened twice or the bike has been on
    -- sale for over 90 days counting the earlier ads.
    select 'relisted_often', 10
    where p_relists >= 2
       or (p_relists = 1 and p_on_sale_since < now() - interval '90 days')
    union all
    select 'relisted', 5
    where p_relists = 1
      and (p_on_sale_since is null or p_on_sale_since >= now() - interval '90 days')
    union all
    -- An A2 (35 kW) version, still held back or unlocked (power_version).
    select v, case v when 'a2_limited' then 15 else 10 end
    from unnest(p_text_signals) v
    where v in ('a2_limited', 'a2_unlocked')
    union all
    -- The seller edited the ad after it was found, in their own favour
    -- (N.62: listings_track_facts): fewer km, or a newer year.
    select 'mileage_lowered', 15
    where 'mileage_lowered' = any(p_text_signals)
    union all
    select 'year_raised', 10
    where 'year_raised' = any(p_text_signals)
    union all
    -- Signs of a scam in a private seller's text (N.211, scam_signals):
    -- money before the viewing, a seller away who ships the bike, contact
    -- moved off the site. Dealers' deposits and deliveries are their trade.
    select v, case v when 'contact_off_site' then 10 else 15 end
    from unnest(p_text_signals) v
    where p_private_seller
      and v in ('asks_payment_first', 'seller_away_shipping', 'contact_off_site')
    union all
    -- The ad's field, or the text when the field is empty.
    select 'first_owner', -5
    where p_registrations = 1
       or (p_registrations is null
           and 'single_owner_in_text' = any(p_text_signals))
    union all
    select 'service_book', -5 where p_service_book
    union all
    select 'under_warranty', -10 where p_warranty_until >= current_date
  )
  select
    greatest(0, least(100, coalesce(sum(points), 0)))::smallint,
    coalesce(array_agg(code order by points desc, code), '{}'::text[])
  from signals
$$;

-- The ads whose text may hold one of them read again (the triggers fill
-- the signals).
update public.listings
set text_signals = null
where status in ('active', 'price_changed')
  and description ~* '(sinal|antecipad|adiantad|adiantamento|western|money\s*gram|pay\s*pal|estrangeiro|fora\s+(do\s+pa|de\s+portugal)|fran|su[ií][çc]a|alemanha|inglaterra|reino|luxemburgo|b[eé]lgica|holanda|irlanda|angola|mo[çc]ambique|transport|correio|ctt|dhl|ups|fedex|seur|gls|portes|e-?mail|whats|telegram|@)';
