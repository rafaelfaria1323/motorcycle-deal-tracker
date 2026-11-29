-- A model in "Modelos acompanhados" can be corrected or removed (N.154).
-- Until now a model added with the wrong engine size, or one no longer
-- wanted, stayed in everyone's list for good: the switch only stops
-- following it. Models are shared by every account, so both changes are
-- allowed only while no other account follows the model (an admin always
-- may correct one).
--
-- * set_model_details: the engine size range and the other names, which
--   decide which ads match the model. The collection re-checks every ad
--   it reads (rematch_listings), so the next run applies them.
-- * remove_catalog_model: the model leaves the catalog. Its ads stay,
--   unmatched (a model added again matches them by name, as when a
--   model is followed again); the caller's choice of it goes with it.
--   Refused while another account follows it (an admin too: it would
--   take the model from them), or a saved search, an owned bike or
--   another account's recent value request uses it.

-- Whether an account other than the caller follows the model (computed
-- field of motorcycles, for the page to show what can be changed).
create function public.followed_by_others(m public.motorcycles)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.user_models u
    where u.motorcycle_id = m.id
      and u.tracked
      and u.user_id is distinct from auth.uid())
$$;

revoke all on function public.followed_by_others(public.motorcycles) from public;
grant execute on function public.followed_by_others(public.motorcycles)
  to anon, authenticated;

-- The caller may change the shared model: an admin, or nobody else
-- follows it.
create function public.require_model_editable(p_motorcycle_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public.require_account();
  if not exists (select 1 from public.motorcycles m where m.id = p_motorcycle_id) then
    raise exception 'Unknown model %', p_motorcycle_id using errcode = 'P0002';
  end if;
  if not public.is_admin() and exists (
       select 1 from public.user_models u
       where u.motorcycle_id = p_motorcycle_id
         and u.tracked
         and u.user_id <> auth.uid()) then
    -- object_in_use: 42501 already means "signed in" to the app.
    raise exception 'Other accounts follow this model' using errcode = '55006';
  end if;
end;
$$;

revoke all on function public.require_model_editable(uuid)
  from public, anon, authenticated;

create function public.set_model_details(
  p_motorcycle_id uuid,
  p_engine_cc_min integer,
  p_engine_cc_max integer,
  p_aliases text[]
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_aliases text[];
begin
  perform public.require_model_editable(p_motorcycle_id);

  if (p_engine_cc_min is null) <> (p_engine_cc_max is null)
     or p_engine_cc_min not between 1 and 3000
     or p_engine_cc_max not between 1 and 3000
     or p_engine_cc_min > p_engine_cc_max then
    raise exception 'Engine size range %-% is invalid',
      p_engine_cc_min, p_engine_cc_max using errcode = '22023';
  end if;

  -- Trimmed, without blanks or repeats, in the order given.
  select coalesce(array_agg(a.name order by a.first), '{}') into v_aliases
  from (select btrim(x) as name, min(n) as first
        from unnest(coalesce(p_aliases, '{}')) with ordinality as t(x, n)
        where btrim(x) <> ''
        group by btrim(x)) a;
  if cardinality(v_aliases) > 20
     or exists (select 1 from unnest(v_aliases) x where char_length(x) > 60) then
    raise exception 'At most 20 other names of 60 characters' using errcode = '22023';
  end if;

  update public.motorcycles
  set engine_cc_min = p_engine_cc_min,
      engine_cc_max = p_engine_cc_max,
      aliases = v_aliases,
      updated_at = now()
  where id = p_motorcycle_id;
end;
$$;

revoke all on function public.set_model_details(uuid, integer, integer, text[])
  from public, anon;
grant execute on function public.set_model_details(uuid, integer, integer, text[])
  to authenticated;

create function public.remove_catalog_model(p_motorcycle_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_unmatched integer;
begin
  perform public.require_model_editable(p_motorcycle_id);
  perform 1 from public.motorcycles m where m.id = p_motorcycle_id for update;

  -- Not even an admin takes a model from the accounts that follow it.
  if exists (select 1 from public.user_models u
             where u.motorcycle_id = p_motorcycle_id
               and u.tracked
               and u.user_id <> auth.uid()) then
    raise exception 'Other accounts follow this model' using errcode = '55006';
  end if;

  if exists (select 1 from public.saved_searches s
             where s.motorcycle_id = p_motorcycle_id
                or p_motorcycle_id = any(s.motorcycle_ids)) then
    raise exception 'A saved search uses this model' using errcode = '2BP01';
  end if;
  if exists (select 1 from public.owned_bikes b
             where b.motorcycle_id = p_motorcycle_id) then
    raise exception 'An owned bike is this model' using errcode = '2BP01';
  end if;
  -- Another account's value request also keeps the model collected.
  if exists (select 1 from public.bike_value_requests r
             where r.motorcycle_id = p_motorcycle_id
               and r.user_id is distinct from auth.uid()
               and r.requested_at > now()
                   - pg_catalog.make_interval(days => public.bike_value_request_days())) then
    raise exception 'Another account asked this model''s value' using errcode = '2BP01';
  end if;

  -- The ads stay, unmatched (their brand and model names are kept); a
  -- model nobody followed has none matched already.
  update public.listings set motorcycle_id = null
  where motorcycle_id = p_motorcycle_id;
  get diagnostics v_unmatched = row_count;
  -- user_models and the caller's value requests go with it (on delete
  -- cascade).
  delete from public.motorcycles where id = p_motorcycle_id;

  if v_unmatched > 0 then
    perform public.recalculate_deal_scores();
  end if;
end;
$$;

revoke all on function public.remove_catalog_model(uuid) from public, anon;
grant execute on function public.remove_catalog_model(uuid) to authenticated;
