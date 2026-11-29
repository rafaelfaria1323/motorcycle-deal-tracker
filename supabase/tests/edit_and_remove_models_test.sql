-- A model can be corrected (engine size, other names) or removed while no
-- other account follows it; an admin may correct one anyone follows
-- (N.154).
insert into auth.users (id, is_anonymous) values
  ('00000000-0000-0000-0000-0000000000d1', false),
  ('00000000-0000-0000-0000-0000000000d2', false),
  ('00000000-0000-0000-0000-0000000000d3', false);
insert into public.app_admins (user_id) values ('00000000-0000-0000-0000-0000000000d3')
on conflict do nothing;

set local role authenticated;
set local test.jwt = '{"is_anonymous": false}';
set local test.uid = '00000000-0000-0000-0000-0000000000d1';
select public.add_catalog_model('Honda', 'Forza 300', 2021, null, null, '{}', 270, 330);

-- Alone with it: D1 corrects the engine size and the other names.
do $$
declare
  v_id uuid := (select id from public.motorcycles where slug = 'honda-forza-300');
begin
  assert not (select public.followed_by_others(m) from public.motorcycles m
              where m.id = v_id), 'nobody else follows it';
  perform public.set_model_details(v_id, 315, 385, array[' Forza ', 'forza', '', 'Forza']);
  assert (select engine_cc_min = 315 and engine_cc_max = 385
                 and aliases = '{Forza,forza}'
          from public.motorcycles where id = v_id),
    'range saved, names trimmed without blanks or repeats';
  perform public.set_model_details(v_id, null, null, '{}');
  assert (select engine_cc_min is null and engine_cc_max is null and aliases = '{}'
          from public.motorcycles where id = v_id), 'every engine size';
  begin
    perform public.set_model_details(v_id, 400, 300, '{}');
    assert false, 'an upside-down range';
  exception when invalid_parameter_value then null;
  end;
  begin
    perform public.set_model_details(v_id, 300, null, '{}');
    assert false, 'half a range';
  exception when invalid_parameter_value then null;
  end;
end $$;

-- D2 follows it too: D1 can no longer change it, the admin can.
set local test.uid = '00000000-0000-0000-0000-0000000000d2';
select public.set_model_tracked(
  (select id from public.motorcycles where slug = 'honda-forza-300'), true);
set local test.uid = '00000000-0000-0000-0000-0000000000d1';
do $$
declare
  v_id uuid := (select id from public.motorcycles where slug = 'honda-forza-300');
begin
  assert (select public.followed_by_others(m) from public.motorcycles m
          where m.id = v_id), 'D2 follows it';
  begin
    perform public.set_model_details(v_id, 315, 385, '{}');
    assert false, 'changed a model someone else follows';
  exception when object_in_use then null;
  end;
  begin
    perform public.remove_catalog_model(v_id);
    assert false, 'removed a model someone else follows';
  exception when object_in_use then null;
  end;
end $$;
set local test.uid = '00000000-0000-0000-0000-0000000000d3';
select public.set_model_details(
  (select id from public.motorcycles where slug = 'honda-forza-300'), 315, 385, '{}');
do $$
begin
  begin
    perform public.remove_catalog_model(
      (select id from public.motorcycles where slug = 'honda-forza-300'));
    assert false, 'an admin took a model from the accounts that follow it';
  exception when object_in_use then null;
  end;
end $$;

-- D2 stops following: D1 may remove it, but not while its saved search
-- or its bike uses it.
set local test.uid = '00000000-0000-0000-0000-0000000000d2';
select public.set_model_tracked(
  (select id from public.motorcycles where slug = 'honda-forza-300'), false);
set local test.uid = '00000000-0000-0000-0000-0000000000d1';
insert into public.saved_searches (name, motorcycle_ids)
values ('Forza', array[(select id from public.motorcycles where slug = 'honda-forza-300')]);
do $$
declare
  v_id uuid := (select id from public.motorcycles where slug = 'honda-forza-300');
begin
  begin
    perform public.remove_catalog_model(v_id);
    assert false, 'removed a model a saved search uses';
  exception when dependent_objects_still_exist then
    assert sqlerrm = 'A saved search uses this model', sqlerrm;
  end;
end $$;
delete from public.saved_searches where name = 'Forza';

-- D2's value request of it, this month, also keeps it.
reset role;
insert into public.bike_value_requests (user_id, motorcycle_id, year, waited)
values ('00000000-0000-0000-0000-0000000000d2',
        (select id from public.motorcycles where slug = 'honda-forza-300'), 2022, true);
set local role authenticated;
set local test.uid = '00000000-0000-0000-0000-0000000000d1';
do $$
begin
  begin
    perform public.remove_catalog_model(
      (select id from public.motorcycles where slug = 'honda-forza-300'));
    assert false, 'removed a model another account asked the value of';
  exception when dependent_objects_still_exist then null;
  end;
end $$;
reset role;
delete from public.bike_value_requests
where user_id = '00000000-0000-0000-0000-0000000000d2';

reset role;
insert into public.listings (source, source_listing_id, url, brand, model, motorcycle_id)
values ('olx', 'forza-1', 'https://www.olx.pt/d/anuncio/forza-IDf1.html', 'Honda',
        'Forza 300', (select id from public.motorcycles where slug = 'honda-forza-300'));
set local role authenticated;
set local test.uid = '00000000-0000-0000-0000-0000000000d1';
select public.remove_catalog_model(
  (select id from public.motorcycles where slug = 'honda-forza-300'));
reset role;
do $$
begin
  assert not exists (select from public.motorcycles where slug = 'honda-forza-300'),
    'the model left the catalog';
  assert not exists (select from public.user_models u
                     where not exists (select from public.motorcycles m
                                       where m.id = u.motorcycle_id)),
    'every account''s choice of it went with it';
  assert (select motorcycle_id is null and model = 'Forza 300'
          from public.listings where source_listing_id = 'forza-1'),
    'its ad stays, unmatched, with its names';
end $$;

-- Anonymous sessions can't change the catalog.
set local role authenticated;
set local test.jwt = '{"is_anonymous": true}';
do $$
begin
  begin
    perform public.remove_catalog_model(
      (select id from public.motorcycles where slug = 'yamaha-mt-07'));
    assert false, 'an anonymous session removed a model';
  exception when insufficient_privilege then null;
  end;
end $$;
