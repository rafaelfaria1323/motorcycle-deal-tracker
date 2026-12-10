-- N.124: a favourite whose ad has been gone a day leaves the list; a live
-- ad, or one gone less than a day (maybe back on the next read), stays.
insert into auth.users (id) values ('00000000-0000-0000-0000-0000000000f4');

do $$
declare
  v_user uuid := '00000000-0000-0000-0000-0000000000f4';
  v_live uuid;
  v_gone uuid;
  v_recent uuid;
  v_sold uuid;
begin
  insert into public.listings (source, source_listing_id, url, brand, model, price, status, last_seen_at)
  values ('olx', 'pgf-live', 'https://www.olx.pt/d/a/pgf-live', 'Yamaha', 'R7', 9000, 'active', now() - interval '3 days')
  returning id into v_live;
  insert into public.listings (source, source_listing_id, url, brand, model, price, status, last_seen_at)
  values ('olx', 'pgf-gone', 'https://www.olx.pt/d/a/pgf-gone', 'Yamaha', 'R7', 9000, 'removed', now() - interval '2 days')
  returning id into v_gone;
  insert into public.listings (source, source_listing_id, url, brand, model, price, status, last_seen_at)
  values ('olx', 'pgf-recent', 'https://www.olx.pt/d/a/pgf-recent', 'Yamaha', 'R7', 9000, 'removed', now() - interval '3 hours')
  returning id into v_recent;
  insert into public.listings (source, source_listing_id, url, brand, model, price, status, last_seen_at)
  values ('olx', 'pgf-sold', 'https://www.olx.pt/d/a/pgf-sold', 'Yamaha', 'R7', 9000, 'sold', now() - interval '30 hours')
  returning id into v_sold;

  insert into public.listing_favourites (user_id, listing_id, note)
  select v_user, id, 'nota' from unnest(array[v_live, v_gone, v_recent, v_sold]) id;

  assert public.prune_gone_favourites() = 2, 'the two gone a day or more';
  assert (select array_agg(listing_id order by listing_id)
          from public.listing_favourites where user_id = v_user)
         = (select array_agg(id order by id) from unnest(array[v_live, v_recent]) id),
    'the live one and the one gone a few hours stay';
  assert exists (select 1 from public.listings where id = v_gone),
    'the listing itself stays';
  assert public.prune_gone_favourites() = 0, 'nothing more the second time';
  assert public.prune_gone_favourites(now() + interval '1 day') = 1,
    'a day on, the recent one goes too';
end $$;

do $$
begin
  assert exists (select 1 from cron.job where jobname = 'prune-gone-favourites'),
    'scheduled';
end $$;

-- N.228: a favourite that leaves the list leaves its owner a search for
-- the next bike like it, in the account's language, ending 60 days on;
-- not again when the owner already saved it, nor for an ad of no model.
insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000000f5'),
  ('00000000-0000-0000-0000-0000000000f6');

do $$
declare
  v_pt uuid := '00000000-0000-0000-0000-0000000000f5';
  v_en uuid := '00000000-0000-0000-0000-0000000000f6';
  v_model uuid;
  v_gone uuid;
  v_bare uuid;
  v_search public.saved_searches;
begin
  select id into strict v_model from public.motorcycles
  where brand = 'Honda' and model = 'CB650R';
  insert into public.listings (source, source_listing_id, url, brand, model, motorcycle_id, year, mileage, price, status, last_seen_at)
  values ('olx', 'pgf-similar', 'https://www.olx.pt/d/a/pgf-similar', 'Honda', 'CB650R', v_model, 2021, 12000, 7400, 'sold', now() - interval '2 days')
  returning id into v_gone;
  -- No price worth the name (a placeholder) and no km: those stay open.
  insert into public.listings (source, source_listing_id, url, brand, model, motorcycle_id, year, price, status, last_seen_at)
  values ('olx', 'pgf-bare', 'https://www.olx.pt/d/a/pgf-bare', 'Honda', 'CB650R', v_model, null, 1, 'removed', now() - interval '2 days')
  returning id into v_bare;
  insert into public.account_languages (user_id, language) values (v_en, 'en');
  insert into public.listing_favourites (user_id, listing_id)
  values (v_pt, v_gone), (v_en, v_gone), (v_en, v_bare);

  assert public.prune_gone_favourites() = 3, 'the three favourites go';

  select * into strict v_search from public.saved_searches where user_id = v_pt;
  assert v_search.name = 'Parecida com Honda CB650R 2021', v_search.name;
  assert v_search.motorcycle_ids = array[v_model], 'the same model';
  assert (v_search.min_year, v_search.max_year) = (2020::smallint, 2022::smallint),
    'a year either side';
  -- 7400 * 1.1 = 8140, up to 8250; 12000 + 3600 = 15600, up to 16000.
  assert v_search.max_price = 8250, v_search.max_price::text;
  assert v_search.max_mileage = 16000, v_search.max_mileage::text;
  assert v_search.expires_at = now() + interval '60 days', 'ends 60 days on';

  assert (select name from public.saved_searches
          where user_id = v_en and min_year is not null) = 'Like Honda CB650R 2021',
    'in the account''s language';
  select * into strict v_search from public.saved_searches
  where user_id = v_en and min_year is null;
  assert v_search.name = 'Like Honda CB650R', v_search.name;
  assert v_search.max_price is null and v_search.max_mileage is null
         and v_search.max_year is null,
    'what the ad does not tell stays open';

  assert public.prune_gone_favourites(now() + interval '59 days') = 0
         and (select count(*) from public.saved_searches
              where user_id in (v_pt, v_en)) = 3,
    'kept until its day';
  update public.saved_searches set expires_at = null
  where user_id = v_en and min_year is null;
  perform public.prune_gone_favourites(now() + interval '61 days');
  assert (select count(*) from public.saved_searches
          where user_id in (v_pt, v_en)) = 1,
    'then gone, but the one the owner kept stays';
end $$;

-- N.228: the owner who saved it with "Avisar-me de uma parecida" (N.84)
-- gets no second one; a favourite of no model leaves none.
do $$
declare
  v_user uuid := '00000000-0000-0000-0000-0000000000f5';
  v_model uuid;
  v_gone uuid;
  v_unknown uuid;
begin
  delete from public.saved_searches where user_id = v_user;
  select id into strict v_model from public.motorcycles
  where brand = 'Honda' and model = 'CB650R';
  insert into public.listings (source, source_listing_id, url, brand, model, motorcycle_id, year, mileage, price, status, last_seen_at)
  values ('olx', 'pgf-saved', 'https://www.olx.pt/d/a/pgf-saved', 'Honda', 'CB650R', v_model, 2021, 12000, 7400, 'removed', now() - interval '2 days')
  returning id into v_gone;
  insert into public.listings (source, source_listing_id, url, brand, model, price, status, last_seen_at)
  values ('olx', 'pgf-unknown', 'https://www.olx.pt/d/a/pgf-unknown', 'Kawasaki', 'Z650', 6000, 'removed', now() - interval '2 days')
  returning id into v_unknown;
  insert into public.listing_favourites (user_id, listing_id)
  values (v_user, v_gone), (v_user, v_unknown);
  insert into public.saved_searches (user_id, name, motorcycle_ids, min_year, max_year, max_price, max_mileage)
  values (v_user, 'A minha', array[v_model], 2020, 2022, 8250, 16000);

  assert public.prune_gone_favourites() = 2, 'both favourites go';
  assert (select array_agg(name) from public.saved_searches where user_id = v_user)
         = array['A minha'], 'only the search the owner saved';
end $$;

-- N.228: an account at its 50 saved searches (N.153) gets no more, and
-- the pruning goes on, for it and everyone else; with room for one, the
-- newest gone favourite gets it.
insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000000f7'),
  ('00000000-0000-0000-0000-0000000000f8');

do $$
declare
  v_full uuid := '00000000-0000-0000-0000-0000000000f7';
  v_other uuid := '00000000-0000-0000-0000-0000000000f8';
  v_model uuid;
  v_old uuid;
  v_new uuid;
begin
  select id into strict v_model from public.motorcycles
  where brand = 'Honda' and model = 'CB650R';
  insert into public.saved_searches (user_id, name)
  select v_full, 'Pesquisa ' || i from generate_series(1, 50) i;
  insert into public.listings (source, source_listing_id, url, brand, model, motorcycle_id, year, mileage, price, status, last_seen_at)
  values ('olx', 'pgf-full-old', 'https://www.olx.pt/d/a/pgf-full-old', 'Honda', 'CB650R', v_model, 2019, 20000, 6000, 'removed', now() - interval '3 days')
  returning id into v_old;
  insert into public.listings (source, source_listing_id, url, brand, model, motorcycle_id, year, mileage, price, status, last_seen_at)
  values ('olx', 'pgf-full-new', 'https://www.olx.pt/d/a/pgf-full-new', 'Honda', 'CB650R', v_model, 2022, 8000, 8000, 'removed', now() - interval '2 days')
  returning id into v_new;
  insert into public.listing_favourites (user_id, listing_id)
  values (v_full, v_old), (v_full, v_new), (v_other, v_old);

  assert public.prune_gone_favourites() = 3, 'every favourite goes all the same';
  assert (select count(*) from public.saved_searches where user_id = v_full) = 50,
    'no room, no search';
  assert (select count(*) from public.saved_searches where user_id = v_other) = 1,
    'the other account gets its own';

  -- Room for one: the newer of two gone favourites.
  delete from public.saved_searches where user_id = v_full and name = 'Pesquisa 1';
  insert into public.listing_favourites (user_id, listing_id)
  values (v_full, v_old), (v_full, v_new);
  assert public.prune_gone_favourites() = 2, 'both go';
  assert (select count(*) from public.saved_searches where user_id = v_full) = 50,
    'up to the limit';
  assert exists (select 1 from public.saved_searches
                 where user_id = v_full and name = 'Parecida com Honda CB650R 2022'),
    'the newest one';
end $$;
