-- What one account keeps (N.153, security scan F4): at most 50 saved searches
-- and 300 favourites, and a saved search's text and lists have a size.
-- Anonymous sessions still save searches and favourites, within the limits.
insert into auth.users (id, is_anonymous) values
  ('00000000-0000-0000-0000-0000000000d1', true),    -- anonymous
  ('00000000-0000-0000-0000-0000000000d2', true),    -- anonymous, one long request
  ('00000000-0000-0000-0000-0000000000d3', false);   -- an account

insert into public.listings (source, source_listing_id, url, motorcycle_id, brand, model, price)
select 'olx', 'lim-' || g, 'https://x/lim-' || g, m.id, m.brand, m.model, 7000
from public.motorcycles m, generate_series(1, 301) g
where m.slug = 'yamaha-mt-07';

set local role authenticated;
set local test.uid = '00000000-0000-0000-0000-0000000000d1';
set local test.jwt = '{"is_anonymous": true}';
do $$
declare
  refused boolean;
begin
  insert into public.saved_searches (name) select 'Pesquisa ' || g from generate_series(1, 50) g;
  assert (select count(*) from public.saved_searches) = 50, 'an anonymous session saves 50 searches';

  refused := false;
  begin
    insert into public.saved_searches (name) values ('A mais');
  exception when sqlstate '54000' then refused := true;
  end;
  assert refused, 'the 51st search is refused';

  delete from public.saved_searches where name = 'Pesquisa 1';
  insert into public.saved_searches (name) values ('Outra');
  assert (select count(*) from public.saved_searches) = 50, 'a deleted search frees its place';

  insert into public.listing_favourites (listing_id)
  select id from public.listings where source_listing_id <> 'lim-301';
  assert (select count(*) from public.listing_favourites) = 300, 'an anonymous session keeps 300 favourites';

  refused := false;
  begin
    insert into public.listing_favourites (listing_id)
    select id from public.listings where source_listing_id = 'lim-301';
  exception when sqlstate '54000' then refused := true;
  end;
  assert refused, 'the 301st favourite is refused';
end $$;

-- One request with a long list stops at the limit and stores nothing.
set local test.uid = '00000000-0000-0000-0000-0000000000d2';
do $$
declare
  refused boolean := false;
begin
  begin
    insert into public.saved_searches (name) select 'Lote ' || g from generate_series(1, 1000) g;
  exception when sqlstate '54000' then refused := true;
  end;
  assert refused, 'a thousand searches in one request are refused';
  assert (select count(*) from public.saved_searches) = 0, 'and none of them is kept';

  refused := false;
  begin
    insert into public.listing_favourites (listing_id) select id from public.listings;
  exception when sqlstate '54000' then refused := true;
  end;
  assert refused, '301 favourites in one request are refused';
  assert (select count(*) from public.listing_favourites) = 0, 'and none of them is kept';
end $$;

-- Each account has its own limits, and a saved search's text and lists a size.
set local test.uid = '00000000-0000-0000-0000-0000000000d3';
set local test.jwt = '{"is_anonymous": false}';
do $$
declare
  refused boolean;
begin
  insert into public.saved_searches (name, extras)
  values (repeat('n', 2000), '{quickshifter,luggage}');
  insert into public.listing_favourites (listing_id)
  select id from public.listings where source_listing_id = 'lim-301';
  assert (select count(*) from public.saved_searches) = 1, 'another account still saves';
  assert (select count(*) from public.listing_favourites) = 1, 'another account still favourites';

  refused := false;
  begin
    insert into public.saved_searches (name) values (repeat('n', 2001));
  exception when check_violation then refused := true;
  end;
  assert refused, 'a name over 2000 characters is refused';

  refused := false;
  begin
    update public.saved_searches set name = repeat('n', 100000) where true;
  exception when check_violation then refused := true;
  end;
  assert refused, 'a saved search can''t grow either';

  refused := false;
  begin
    insert into public.saved_searches (name, location) values ('Sítio', repeat('l', 201));
  exception when check_violation then refused := true;
  end;
  assert refused, 'a place over 200 characters is refused';

  refused := false;
  begin
    insert into public.saved_searches (name, motorcycle_ids)
    select 'Modelos', array_agg(gen_random_uuid()) from generate_series(1, 501);
  exception when check_violation then refused := true;
  end;
  assert refused, 'more than 500 models are refused';

  refused := false;
  begin
    insert into public.saved_searches (name, extras)
    values ('Extras', array_fill('exhaust'::text, array[101]));
  exception when check_violation then refused := true;
  end;
  assert refused, 'more than 100 extras are refused';
end $$;
reset role;

do $$
begin
  assert not has_function_privilege('authenticated', 'public.limit_saved_searches()', 'execute');
  assert not has_function_privilege('anon', 'public.limit_favourites()', 'execute');
end $$;
