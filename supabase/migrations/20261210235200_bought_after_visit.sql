-- "Did you buy it?" after a visit (N.233, Rafael: "do them all", from the
-- list of things the app could do by itself). A favourite with a planned
-- visit (N.65) whose ad then comes down most likely changed hands, maybe
-- to the account itself; until now its owner had to find "Comprou esta
-- mota?" (N.67) on the ad to keep the bike in "A minha mota". Now the
-- collector asks once: a favourite visited in the last 14 days (its
-- visit_at already past), of a catalog model, whose ad is removed or sold,
-- not asked yet, of an account with no bike kept from that ad and outside
-- its quiet hours (`pending_bought_questions`); the push opens the ad's
-- form prefilled. `mark_bought_asked` keeps it from asking twice. The
-- favourite leaves the list a day after its ad (prune_gone_favourites),
-- which now leaves no "Parecida com" search for a bike the account
-- bought from that ad.

alter table public.listing_favourites
  add column bought_asked_at timestamptz;

comment on column public.listing_favourites.bought_asked_at is
  'When the collector asked whether the visited bike was bought (N.233).';

create function public.pending_bought_questions(p_at timestamptz)
returns table (
  user_id uuid, listing_id uuid, brand text, model text, year integer,
  price numeric)
language sql
stable
security definer
set search_path = ''
as $$
  select f.user_id, f.listing_id, l.brand::text, l.model::text,
         l.year::integer, public.asking_price(l)
  from public.listing_favourites f
  join public.listings l on l.id = f.listing_id
  join auth.users u on u.id = f.user_id and not coalesce(u.is_anonymous, false)
  where f.bought_asked_at is null
    and f.visit_at <= p_at
    and f.visit_at > p_at - interval '14 days'
    and l.status in ('removed', 'sold')
    and l.motorcycle_id is not null
    and not exists (
      select 1 from public.owned_bikes b
      where b.user_id = f.user_id and b.listing_id = f.listing_id)
    and not public.account_quiet_at(f.user_id, p_at)
  order by f.visit_at, f.user_id, f.listing_id
$$;

revoke all on function public.pending_bought_questions(timestamptz)
  from public, anon, authenticated;

create function public.mark_bought_asked(p_user uuid, p_listing uuid)
returns boolean
language sql
security definer
set search_path = ''
as $$
  with marked as (
    update public.listing_favourites f
    set bought_asked_at = now()
    where f.user_id = p_user
      and f.listing_id = p_listing
      and f.bought_asked_at is null
    returning 1)
  select exists (select 1 from marked)
$$;

revoke all on function public.mark_bought_asked(uuid, uuid)
  from public, anon, authenticated;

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
          -- Not for a bike the account bought from that ad (N.233).
          and not exists (
            select 1 from public.owned_bikes b
            where b.user_id = f.user_id and b.listing_id = l.id)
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

