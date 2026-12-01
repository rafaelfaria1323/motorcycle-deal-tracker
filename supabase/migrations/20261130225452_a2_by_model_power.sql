-- A bike of 35 kW or less is never "an A2 version" (N.158). The ad's text
-- alone decided a2_limited / a2_unlocked (power_version), so a Honda ADV
-- 350 (21 kW) whose ad said "limitado" lost 15 risk points and took the
-- A2 version's price premium, with "para ter a potência toda é preciso
-- tirar a limitação" on its page, though it has no more power to free.
-- Now neither signal is kept for a model whose own power (the maker's
-- figure, motorcycles.power_kw) is 35 kW or less or, while that is
-- unknown, whose engine is 350 cc or less: the middle of its matching
-- range, which is a size's +-10 % (some 400s pass 35 kW: the ZX-4R has
-- about 57; a few 2-stroke or sport 250-300s pass it too, until the
-- weekly specifications bring their power). A2 filters are unchanged
-- (a2_fit: 35 kW or less is 'ready' already). The weekly description
-- check compares the rules with the text itself, so it still sees the
-- text's A2 reading.

-- The model can't have an A2 (35 kW) version of its own.
create function public.model_below_a2(p_motorcycle_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(
    (select coalesce(m.power_kw <= 35,
                     (m.engine_cc_min + m.engine_cc_max) / 2.0 <= 350, false)
     from public.motorcycles m where m.id = p_motorcycle_id),
    false)
$$;

revoke all on function public.model_below_a2(uuid) from public, anon, authenticated;

-- The text's signals, without the A2 version ones for such a model; read
-- again when the ad's model changes too.
create or replace function public.fill_text_signals()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if tg_op = 'INSERT'
     or new.text_signals is null or new.text_extras is null
     or new.variant is distinct from old.variant
     or new.description is distinct from old.description
     -- Another model: only an ad that speaks of a limit can read
     -- otherwise (unmatching a model's ads stays cheap).
     or (new.motorcycle_id is distinct from old.motorcycle_id
         and concat_ws(' ', new.variant, new.description)
             ~* '(limit|35\s*kw|a2|bloque|restring)') then
    new.text_signals := public.description_signals(new.variant, new.description);
    new.text_extras := public.listing_extras(new.variant, new.description);
    if new.text_signals && array['a2_limited', 'a2_unlocked']
       and public.model_below_a2(new.motorcycle_id) then
      new.text_signals := array_remove(array_remove(
        new.text_signals, 'a2_limited'), 'a2_unlocked');
    end if;
  end if;
  return new;
end;
$$;

drop trigger listings_text_signals on public.listings;
create trigger listings_text_signals
  before insert or update of variant, description, text_signals, text_extras,
    motorcycle_id
  on public.listings
  for each row execute function public.fill_text_signals();

-- A model's power or engine size filled or corrected later (the weekly
-- specifications, N.76; "Dados do modelo", N.154): its ads that speak of
-- a limit are read again.
create function public.refresh_a2_signals()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.listings l
  set text_signals = null
  where l.motorcycle_id = new.id
    and concat_ws(' ', l.variant, l.description) ~* '(limit|35\s*kw|a2|bloque|restring)';
  return null;
end;
$$;

revoke all on function public.refresh_a2_signals() from public, anon, authenticated;

create trigger motorcycles_refresh_a2_signals
  after update of power_kw, engine_cc_min, engine_cc_max on public.motorcycles
  for each row
  when (old.power_kw is distinct from new.power_kw
        or old.engine_cc_max is distinct from new.engine_cc_max)
  execute function public.refresh_a2_signals();

-- The description check (N.55) audits the text rules: the power version
-- read from the text, not the one the model's power dropped.
create or replace function public.text_audit_sample(p_since timestamptz, p_limit integer)
returns table(id uuid, url text, variant text, description text, signals text[],
              extras text[], mileage_in_text integer)
language sql
stable
security definer
set search_path = ''
as $$
  select l.id, l.url, l.variant, left(l.description, 2000),
         array(select s from unnest(coalesce(l.text_signals,
                 public.description_signals(l.variant, l.description))) s
               where s not in ('a2_limited', 'a2_unlocked'))
           || array_remove(array[public.power_version(l.variant, l.description)], null),
         coalesce(l.text_extras, public.listing_extras(l.variant, l.description)),
         public.mileage_in_text(l.description)
  from public.listings l
  where l.motorcycle_id is not null
    and l.duplicate_of is null
    and l.first_seen_at >= p_since
    and length(l.description) >= 80
  order by md5(l.id::text)
  limit greatest(p_limit, 0)
$$;

-- The ads already marked, read again (the trigger above keeps or drops it).
update public.listings
set text_signals = null
where text_signals && array['a2_limited', 'a2_unlocked'];
