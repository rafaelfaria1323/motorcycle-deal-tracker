-- Honda's E-Clutch on an owned bike (N.168): the catalog says which models
-- and years offer it, a bike can only have it there, and its monthly value
-- adds the model's E-Clutch premium.

-- CB650R: 8 E-Clutch ads at 8 800 and 8 plain ones at 8 000, 2024, 3 000 km.
insert into public.listings (source, source_listing_id, url, motorcycle_id, brand, model,
                             variant, year, mileage, price, location, status)
select 'olx', v.sid || g, 'https://x/' || v.sid || g, m.id, m.brand, m.model,
       v.variant, 2024, 3000, v.price, 'Porto', 'active'
from public.motorcycles m,
     (values ('ec', 'CB650R E-Clutch', 8800), ('plain', 'CB650R', 8000)) v(sid, variant, price),
     generate_series(1, 8) g
where m.slug = 'honda-cb650r';

insert into auth.users (id, is_anonymous) values
  ('00000000-0000-0000-0000-0000000000c1', false);

do $$
declare
  cb  uuid := (select id from public.motorcycles where slug = 'honda-cb650r');
  mt  uuid := (select id from public.motorcycles where slug = 'yamaha-mt-07');
  v_ec    uuid;
  v_plain uuid;
  v_value numeric;
begin
  -- The catalog: both 650s from 2024, with the E-Clutch's own manual.
  assert (select e_clutch_from from public.motorcycles where id = cb) = 2024, 'CB650R';
  assert (select e_clutch_from from public.motorcycles where slug = 'honda-cbr650r') = 2024,
    'CBR650R';
  assert (select e_clutch_manual_url from public.motorcycles where id = cb)
         = 'https://www.hondamotopub.com/om/HMEPt/CB650RAC/2024', 'manual';
  assert (select clutch_play_min_mm = 10 and clutch_play_max_mm = 20
          from public.motorcycles where id = cb), 'clutch lever play';
  assert (select e_clutch_from from public.motorcycles where id = mt) is null, 'MT-07';

  -- Any year from the first one, never before it or on another model.
  insert into public.owned_bikes (id, user_id, motorcycle_id, year, mileage_at_purchase,
                                  bought_on, e_clutch)
  values (gen_random_uuid(), '00000000-0000-0000-0000-0000000000c1', cb, 2026, 3000,
          '2026-05-01', true);
  insert into public.owned_bikes (user_id, motorcycle_id, year, mileage_at_purchase,
                                  bought_on, e_clutch)
  values ('00000000-0000-0000-0000-0000000000c1', cb, 2024, 3000, '2026-05-01', true)
  returning id into v_ec;
  insert into public.owned_bikes (user_id, motorcycle_id, year, mileage_at_purchase,
                                  bought_on)
  values ('00000000-0000-0000-0000-0000000000c1', cb, 2024, 3000, '2026-05-01')
  returning id into v_plain;
  assert not (select e_clutch from public.owned_bikes where id = v_plain), 'off by default';

  begin
    insert into public.owned_bikes (user_id, motorcycle_id, year, e_clutch)
    values ('00000000-0000-0000-0000-0000000000c1', cb, 2023, true);
    raise exception 'a 2023 CB650R took the E-Clutch';
  exception when sqlstate '22023' then null;
  end;
  begin
    insert into public.owned_bikes (user_id, motorcycle_id, year, e_clutch)
    values ('00000000-0000-0000-0000-0000000000c1', mt, 2024, true);
    raise exception 'an MT-07 took the E-Clutch';
  exception when sqlstate '22023' then null;
  end;
  begin
    update public.owned_bikes set year = 2023 where id = v_ec;
    raise exception 'an E-Clutch bike moved to 2023';
  exception when sqlstate '22023' then null;
  end;

  -- The month's value: the E-Clutch's above the plain one's, as bike_value.
  perform public.record_owned_bike_values('2026-11-02 09:00+00');
  select value into v_value from public.owned_bike_values where bike_id = v_ec;
  assert v_value = (select fair_price from public.bike_value(cb, 2024, 
                      public.owned_bike_mileage(3000, '2026-05-01', 5000, '2026-11-02'), true)),
    format('E-Clutch value, got %s', v_value);
  assert v_value > (select value from public.owned_bike_values where bike_id = v_plain),
    'worth more than the plain one';
end $$;
