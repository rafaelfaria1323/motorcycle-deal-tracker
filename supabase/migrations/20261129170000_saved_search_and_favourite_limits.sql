-- Limits on what one account keeps in saved searches and favourites
-- (N.153, security scan F4). Every visitor gets an anonymous session, which is
-- the role authenticated, and these tables' policies only check that a row
-- is the caller's own: one session could insert thousands of saved
-- searches, with a name and criteria of any size, and favourite every ad
-- with a 32 KB checklist. Each collection run's generate_alerts() matches
-- every saved search against every live ad (saved_search_matches), so
-- enough of them would take it past the service role's 60 s statement
-- timeout, and the alerts, pushes, visit reminders and recall notices
-- after it would stop for every account; the rows also stay until the
-- session has been idle for 30 days (prune_anonymous_users), on a
-- database whose space is limited.
--
-- Now an account keeps at most 50 saved searches and 300 favourites, and
-- a saved search's free text and lists have a size. Anonymous sessions
-- keep their saved searches and favourites as before, within the same
-- limits.

-- The name is typed (60 characters in the dialog) or suggested from the
-- criteria, with every model and extra written out, so 2000 leaves room
-- (a favourite's note has the same); location is the old free-text place
-- filter, which the app no longer writes (district replaced it);
-- motorcycle_ids holds catalog models; extras holds the extras' codes,
-- whose own check allows a code repeated. not valid: a row already stored
-- is not checked, so the deploy can't fail on one; every new or changed
-- row is.
alter table public.saved_searches
  add constraint saved_searches_name_length
    check (char_length(name) <= 2000) not valid,
  add constraint saved_searches_location_length
    check (char_length(location) <= 200) not valid,
  add constraint saved_searches_models_count
    check (cardinality(motorcycle_ids) <= 500) not valid,
  add constraint saved_searches_extras_count
    check (cardinality(extras) <= 100) not valid;

-- Refuses an account's 51st saved search. One insert of the account at a
-- time, so parallel requests can't pass the limit together; the count also
-- sees the rows the same statement inserted before this one (a volatile
-- trigger function), so one request with a long list stops at the limit.
create function public.limit_saved_searches()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended('saved_searches:' || new.user_id::text, 0));
  if (select count(*) from public.saved_searches s
      where s.user_id = new.user_id) >= 50 then
    raise exception 'An account keeps at most 50 saved searches'
      using errcode = '54000';
  end if;
  return new;
end;
$$;

revoke all on function public.limit_saved_searches() from public, anon, authenticated;

create trigger saved_searches_limit
before insert on public.saved_searches
for each row execute function public.limit_saved_searches();

-- The same for favourites: at most 300 per account.
create function public.limit_favourites()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended('listing_favourites:' || new.user_id::text, 0));
  if (select count(*) from public.listing_favourites f
      where f.user_id = new.user_id) >= 300
     -- an upsert of a favourite already kept adds nothing
     and not exists (select 1 from public.listing_favourites f
                     where f.user_id = new.user_id
                       and f.listing_id = new.listing_id) then
    raise exception 'An account keeps at most 300 favourites'
      using errcode = '54000';
  end if;
  return new;
end;
$$;

revoke all on function public.limit_favourites() from public, anon, authenticated;

create trigger listing_favourites_limit
before insert on public.listing_favourites
for each row execute function public.limit_favourites();
