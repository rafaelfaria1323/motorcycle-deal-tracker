-- The odometer read by the owner (20261205130447_odometer_readings.sql,
-- N.206): the km on a day follow the latest reading at the owner's own
-- pace, the monthly value uses them, and the owner alone writes them.
insert into auth.users (id, is_anonymous) values
  ('00000000-0000-0000-0000-0000000006e1', false),
  ('00000000-0000-0000-0000-0000000006e2', false);

-- Five live MT-07 ads.
insert into public.listings (source, source_listing_id, url, motorcycle_id, brand, model,
                             year, mileage, price)
select 'olx', 'odo' || g, 'https://x/odo' || g, m.id, m.brand, m.model,
       2020, 20000, 6000 + g * 100
from public.motorcycles m, generate_series(1, 5) g
where m.slug = 'yamaha-mt-07';

insert into public.owned_bikes (id, user_id, motorcycle_id, year, price_paid,
                                mileage_at_purchase, bought_on, odometer_km, odometer_read_on)
select '00000000-0000-0000-0000-00000000b6e1', '00000000-0000-0000-0000-0000000006e1',
       m.id, 2020, 6500, 10000, '2026-01-01', 13000, '2026-10-01'
from public.motorcycles m where m.slug = 'yamaha-mt-07';

do $$
begin
  -- The pace: 3 000 km in 273 days is 4 014 km a year.
  assert public.owned_bike_pace(10000, '2026-01-01', 13000, '2026-10-01', 5000) = 4014,
    'the owner''s pace from purchase to the reading';
  assert public.owned_bike_pace(10000, '2026-01-01', 10500, '2026-02-01', 5000) = 5000,
    'under 60 days, the km a year';
  assert public.owned_bike_pace(null, '2026-01-01', 13000, '2026-10-01', 5000) = 5000,
    'no km at purchase, the km a year';
  assert public.owned_bike_pace(14000, '2026-01-01', 13000, '2026-10-01', 5000) = 5000,
    'a reading under the km at purchase, the km a year';
  assert public.owned_bike_pace(0, '2026-01-01', 400000, '2026-03-02', 5000) = 100000,
    'at most 100 000 km a year';

  -- The km on a day.
  assert public.owned_bike_odometer(10000, '2026-01-01', 13045, '2026-10-01', 5000, '2026-10-01') = 13045,
    'the reading itself on its day';
  assert public.owned_bike_odometer(10000, '2026-01-01', 13045, '2026-10-01', 5000, '2026-09-01') = 13045,
    'the reading before its day';
  -- 13 000 + 4 014 * 92 / 365.25 = 14 011, to 100.
  assert public.owned_bike_odometer(10000, '2026-01-01', 13000, '2026-10-01', 5000, '2027-01-01') = 14000,
    'the reading plus the owner''s pace, to 100';
  assert public.owned_bike_odometer(null, '2026-01-01', 13000, '2026-10-01', 5000, '2027-01-01') = 14300,
    'without km at purchase, at the km a year';
  assert public.owned_bike_odometer(10000, '2026-01-01', null, null, 5000, '2027-01-01')
         = public.owned_bike_mileage(10000, '2026-01-01', 5000, '2027-01-01'),
    'no reading: the estimate from purchase';
end $$;

-- The monthly value is at the reading's km and gives the reading's day.
do $$
declare
  r record;
begin
  select * into r from public.record_owned_bike_values('2026-11-02 09:00+00')
  where bike_id = '00000000-0000-0000-0000-00000000b6e1';
  assert found, 'the bike is valued';
  assert r.mileage = public.owned_bike_odometer(10000, '2026-01-01', 13000, '2026-10-01',
                                                5000, '2026-11-02'),
    format('at the reading''s km, got %s', r.mileage);
  assert r.odometer_read_on = '2026-10-01', 'with the reading''s day';
end $$;

-- A reading is both the km and its day, within range.
do $$
begin
  begin
    update public.owned_bikes set odometer_read_on = null
    where id = '00000000-0000-0000-0000-00000000b6e1';
    assert false, 'km without a day is refused';
  exception when check_violation then null;
  end;
  begin
    update public.owned_bikes set odometer_km = 600000
    where id = '00000000-0000-0000-0000-00000000b6e1';
    assert false, 'over 500 000 km is refused';
  exception when check_violation then null;
  end;
end $$;

-- The owner writes the reading; another account changes nothing.
set local role authenticated;
set local test.uid = '00000000-0000-0000-0000-0000000006e2';
set local test.jwt = '{"is_anonymous": false}';
update public.owned_bikes set odometer_km = 1, odometer_read_on = '2026-12-01'
where id = '00000000-0000-0000-0000-00000000b6e1';
set local test.uid = '00000000-0000-0000-0000-0000000006e1';
update public.owned_bikes set odometer_km = 13500, odometer_read_on = '2026-12-01'
where id = '00000000-0000-0000-0000-00000000b6e1';
reset role;

do $$
begin
  assert (select odometer_km from public.owned_bikes
          where id = '00000000-0000-0000-0000-00000000b6e1') = 13500,
    'the owner''s reading is kept, the other account''s is not';
end $$;
