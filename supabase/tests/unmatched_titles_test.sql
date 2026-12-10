-- The ads no model recognised, by their first words, for the admins'
-- "Títulos não reconhecidos" (N.231).
insert into auth.users (id, email, created_at, is_anonymous) values
  ('00000000-0000-0000-0000-0000000000a1', 'owner@example.com', now(), false),
  ('00000000-0000-0000-0000-0000000000b1', 'friend@example.com', now(), false);
insert into public.app_admins (user_id) values ('00000000-0000-0000-0000-0000000000a1');

insert into public.motorcycles (brand, model, slug, min_year)
values ('MV Agusta', 'Brutale 800', 'mv-agusta-brutale-800-test', 2018);

insert into public.listings (source, source_listing_id, url, brand, model, price, status, duplicate_of)
values
  -- The brand in front or not, any spelling: one group of three.
  ('olx', 'u1', 'https://x/u1', 'Yamaha', 'Yamaha MT 7 ABS como nova', 6000, 'active', null),
  ('olx', 'u2', 'https://x/u2', 'Yamaha', 'mt-7 abs 35kw', 6000, 'price_changed', null),
  ('olx', 'u3', 'https://x/u3', 'YAMAHA', 'MT 7 ABS', 6000, 'active', null),
  -- Gone: not counted.
  ('olx', 'u4', 'https://x/u4', 'Yamaha', 'MT 7 ABS', 6000, 'removed', null),
  -- Two words of brand.
  ('olx', 'u5', 'https://x/u5', 'MV Agusta', 'MV Agusta Brutale 800 RR', 9000, 'active', null),
  -- A brand the catalog doesn't have.
  ('olx', 'u6', 'https://x/u6', 'Zontes', 'Zontes 350 T2', 4000, 'active', null);

-- A duplicate of an unmatched ad is left out.
update public.listings
set duplicate_of = (select id from public.listings where source_listing_id = 'u3')
where source_listing_id = 'u2' and source = 'olx';

set local role authenticated;
set local test.jwt = '{"is_anonymous": false}';
set local test.uid = '00000000-0000-0000-0000-0000000000b1';
do $$
begin
  begin
    perform public.unmatched_titles();
    assert false, 'a non-admin read the titles';
  exception when sqlstate '42501' then null;
  end;
end $$;

set local test.uid = '00000000-0000-0000-0000-0000000000a1';
do $$
declare
  r record;
  v_heads text[];
begin
  select array_agg(t.title order by t.title) into v_heads from public.unmatched_titles() t;
  assert v_heads = array['brutale 800 rr', 'mt 7 abs'],
    format('the groups, got %s', v_heads);
  select * into r from public.unmatched_titles() t where t.title = 'mt 7 abs';
  assert r.ads = 2 and lower(r.brand) = 'yamaha', format('two live non-duplicates, got %s', r);
  assert r.example in ('Yamaha MT 7 ABS como nova', 'MT 7 ABS'), format('an example, got %s', r);
  assert (select count(*) from public.unmatched_titles(1)) = 1, 'the limit';
end $$;

