-- A favourite whose ad is gone now leaves a search for the next bike like
-- it (N.228, Rafael: "do them all", from the list of things the app could
-- do by itself). Until now "Avisar-me de uma parecida" (N.84) was a button
-- shown for the day before the favourite left the list (N.124): missed,
-- the trail was lost. When prune_gone_favourites takes a favourite out,
-- it first saves, for its owner, the search that button saves: the same
-- model, a year either side, at most 10 % dearer than its last price
-- (rounded up to 250 €) and up to 30 % more km (at least 3 000 more,
-- rounded up to 1 000), named "Parecida com <bike>" in the account's
-- language. It ends by itself 60 days on (`expires_at`; the app keeps it
-- once the owner edits it), unless the owner already saved that same
-- search with the button, or the account has no room left of its 50
-- saved searches (N.153). The rule is the app's similarSearchFilters
-- (app/test/database_mirror_test.dart compares them).

alter table public.saved_searches
  add column expires_at timestamptz;

comment on column public.saved_searches.expires_at is
  'A search the app made by itself (N.228) ends then; null: kept.';

create or replace function public.prune_gone_favourites(p_at timestamptz default now())
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_count integer;
begin
  -- The app's own searches whose time is up (N.228), first: they make
  -- room for the new ones.
  delete from public.saved_searches
  where expires_at < p_at;

  -- The searches of the favourites about to go (N.228), within the
  -- account's 50 (limit_saved_searches would refuse the whole insert, and
  -- with it the pruning of every account): the account's room, newest
  -- first.
  insert into public.saved_searches (
    user_id, name, motorcycle_ids, min_year, max_year, max_price,
    max_mileage, expires_at)
  select r.user_id, r.name, r.motorcycle_ids, r.min_year, r.max_year,
         r.max_price, r.max_mileage, p_at + interval '60 days'
  from (
    select n.*,
           pg_catalog.row_number() over (
             partition by n.user_id order by n.last_seen_at desc, n.name
           ) as rank,
           50 - (select count(*) from public.saved_searches c
                 where c.user_id = n.user_id) as room
    from (
      select distinct on (s.user_id, s.name, s.motorcycle_ids, s.min_year,
                          s.max_year, s.max_price, s.max_mileage) s.*
      from (
        select f.user_id,
               l.last_seen_at,
               case coalesce(al.language, 'pt')
                 when 'en' then 'Like ' else 'Parecida com '
               end
               || pg_catalog.concat_ws(' ', l.brand, l.model, l.year::text) as name,
               array[l.motorcycle_id] as motorcycle_ids,
               l.year - 1 as min_year,
               l.year + 1 as max_year,
               pg_catalog.ceil(
                 pg_catalog.round(public.asking_price(l) * (1 + 0.10)) / 250.0
               ) * 250 as max_price,
               (pg_catalog.ceil(
                 (l.mileage + greatest(pg_catalog.round(l.mileage * 0.30), 3000))
                 / 1000.0
               ) * 1000)::integer as max_mileage
        from public.listing_favourites f
        join public.listings l on l.id = f.listing_id
        left join public.account_languages al on al.user_id = f.user_id
        where l.status in ('removed', 'sold')
          and l.last_seen_at < p_at - interval '1 day'
          and l.motorcycle_id is not null
      ) s
      where not exists (
        select 1 from public.saved_searches o
        where o.user_id = s.user_id
          and o.motorcycle_ids = s.motorcycle_ids
          and o.min_year is not distinct from s.min_year
          and o.max_year is not distinct from s.max_year
          and o.max_price is not distinct from s.max_price
          and o.max_mileage is not distinct from s.max_mileage
      )
      order by s.user_id, s.name, s.motorcycle_ids, s.min_year, s.max_year,
               s.max_price, s.max_mileage, s.last_seen_at desc
    ) n
  ) r
  where r.rank <= r.room;

  delete from public.listing_favourites f
  using public.listings l
  where l.id = f.listing_id
    and l.status in ('removed', 'sold')
    and l.last_seen_at < p_at - interval '1 day';
  get diagnostics v_count = row_count;
  return v_count;
end;
$$;

revoke all on function public.prune_gone_favourites(timestamptz)
  from public, anon, authenticated;
