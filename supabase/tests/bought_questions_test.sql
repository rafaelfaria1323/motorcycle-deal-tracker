-- N.233: a favourite visited in the last 14 days whose ad then came down
-- is asked about once ("Comprou esta mota?"): not before the visit, not
-- for a live ad, an ad of no model, a visit long past, a bike already kept
-- from that ad or an anonymous session; and its gone favourite leaves no
-- "Parecida com" search for a bike the account bought from that ad.
insert into auth.users (id, is_anonymous) values
  ('00000000-0000-0000-0000-0000000000b1', false),
  ('00000000-0000-0000-0000-0000000000b2', false),
  ('00000000-0000-0000-0000-0000000000b3', true);

do $$
declare
  v_user uuid := '00000000-0000-0000-0000-0000000000b1';
  v_owner uuid := '00000000-0000-0000-0000-0000000000b2';
  v_anon uuid := '00000000-0000-0000-0000-0000000000b3';
  v_model uuid;
  v_gone uuid;
  v_live uuid;
  v_bare uuid;
  v_old uuid;
  v_later uuid;
  -- Noon in Lisbon: outside the default quiet hours (23-8).
  v_at timestamptz := date_trunc('day', now()) + interval '12 hours';
  v_row record;
begin
  select id into strict v_model from public.motorcycles
  where brand = 'Honda' and model = 'CB650R';
  insert into public.listings (source, source_listing_id, url, brand, model, motorcycle_id, year, price, status, last_seen_at)
  values ('olx', 'bq-gone', 'https://www.olx.pt/d/a/bq-gone', 'Honda', 'CB650R', v_model, 2021, 7400, 'sold', now() - interval '3 hours')
  returning id into v_gone;
  insert into public.listings (source, source_listing_id, url, brand, model, motorcycle_id, year, price, status, last_seen_at)
  values ('olx', 'bq-live', 'https://www.olx.pt/d/a/bq-live', 'Honda', 'CB650R', v_model, 2021, 7400, 'active', now())
  returning id into v_live;
  insert into public.listings (source, source_listing_id, url, brand, model, price, status, last_seen_at)
  values ('olx', 'bq-bare', 'https://www.olx.pt/d/a/bq-bare', 'Ural', 'Gear Up', 9000, 'removed', now() - interval '3 hours')
  returning id into v_bare;
  insert into public.listings (source, source_listing_id, url, brand, model, motorcycle_id, year, price, status, last_seen_at)
  values ('olx', 'bq-old', 'https://www.olx.pt/d/a/bq-old', 'Honda', 'CB650R', v_model, 2020, 6900, 'removed', now() - interval '3 hours')
  returning id into v_old;
  insert into public.listings (source, source_listing_id, url, brand, model, motorcycle_id, year, price, status, last_seen_at)
  values ('olx', 'bq-later', 'https://www.olx.pt/d/a/bq-later', 'Honda', 'CB650R', v_model, 2022, 8100, 'removed', now() - interval '3 hours')
  returning id into v_later;

  insert into public.listing_favourites (user_id, listing_id, visit_at) values
    (v_user, v_gone, v_at - interval '2 days'),
    (v_user, v_live, v_at - interval '2 days'),
    (v_user, v_bare, v_at - interval '2 days'),
    (v_user, v_old, v_at - interval '20 days'),
    (v_user, v_later, v_at + interval '1 day'),
    (v_owner, v_gone, v_at - interval '1 day'),
    (v_anon, v_gone, v_at - interval '1 day');
  -- The owner already kept the bike from the ad.
  insert into public.owned_bikes (user_id, motorcycle_id, listing_id, year)
  values (v_owner, v_model, v_gone, 2021);

  select * into strict v_row from public.pending_bought_questions(v_at);
  assert v_row.user_id = v_user and v_row.listing_id = v_gone,
    'only the visited bike whose ad came down';
  assert v_row.brand = 'Honda' and v_row.model = 'CB650R'
    and v_row.year = 2021 and v_row.price = 7400, 'the bike, to name it';

  assert public.mark_bought_asked(v_user, v_gone), 'marked';
  assert not public.mark_bought_asked(v_user, v_gone), 'once';
  assert not exists (select 1 from public.pending_bought_questions(v_at)),
    'not asked twice';
  assert (select count(*) from public.pending_bought_questions(v_at + interval '2 days')) = 1,
    'the later visit, once it is past';

  -- A day on, the gone favourites leave: a "Parecida com" search for the
  -- one who didn't keep the bike, none for the owner.
  perform public.prune_gone_favourites(now() + interval '2 days');
  assert exists (select 1 from public.saved_searches
                 where user_id = v_user and v_model = any (motorcycle_ids)),
    'a search for the next one like it';
  assert not exists (select 1 from public.saved_searches where user_id = v_owner),
    'none for a bike bought from that ad';
end $$;

-- Only the collector reads and marks them.
do $$
begin
  assert not has_function_privilege('authenticated',
    'public.pending_bought_questions(timestamptz)', 'execute');
  assert not has_function_privilege('authenticated',
    'public.mark_bought_asked(uuid, uuid)', 'execute');
end $$;
