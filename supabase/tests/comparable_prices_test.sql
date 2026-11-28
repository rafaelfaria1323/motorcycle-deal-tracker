-- One function for the comparables' prices (N.142): comparable_prices on
-- literal arrays. The fair value, bike_value_parts and exit_price call
-- it; their own tests (fair_price_blend, bike_value, exit_price,
-- e_clutch...) cover them through it.

do $$
declare
  r record;
  a uuid := gen_random_uuid();
  b uuid := gen_random_uuid();
  c uuid := gen_random_uuid();
begin
  -- Three ads of the bike's year and mileage: the median and quartiles.
  select * into r from public.comparable_prices(
    2020, 10000, 1, 0, 0,
    array[a, b, c], array[2020, 2020, 2020], array[10000, 10000, 10000],
    array[5000, 6000, 7000]::numeric[], array[1, 1, 1], array[0, 0, 0], array[0, 0, 0],
    null, true, 0.04, 0.005, 0, 0);
  assert r.comparable_count = 3, format('three ads, got %s', r.comparable_count);
  assert r.median_price = 6000 and r.low_price = 5500 and r.high_price = 6500,
    format('median and quartiles, got %s %s %s', r.median_price, r.low_price, r.high_price);

  -- The listing itself left out.
  select * into r from public.comparable_prices(
    2020, 10000, 1, 0, 0,
    array[a, b, c], array[2020, 2020, 2020], array[10000, 10000, 10000],
    array[5000, 6000, 7000]::numeric[], array[1, 1, 1], array[0, 0, 0], array[0, 0, 0],
    c, true, 0.04, 0.005, 0, 0);
  assert r.comparable_count = 2 and r.median_price = 5500,
    format('except, got %s %s', r.comparable_count, r.median_price);

  -- No ads: none, no price.
  select * into r from public.comparable_prices(
    2020, 10000, 1, 0, 0, null, null, null, null, null, null, null,
    null, true, 0.04, 0.005, 0, 0);
  assert r.comparable_count = 0 and r.median_price is null, 'no ads';

  -- Brought to the bike: a year older, 10 000 km more, the clamp at 2.5,
  -- and the E-Clutch version's premium taken off for a plain bike.
  select * into r from public.comparable_prices(
    2020, 10000, 1, 0, 0, null, array[2019], array[10000], array[5000]::numeric[],
    array[1], array[0], array[0], null, true, 0.04, 0.005, 0, 0);
  assert r.median_price = 5204.05, format('a year older, got %s', r.median_price);
  select * into r from public.comparable_prices(
    2020, 10000, 1, 0, 0, null, array[2020], array[20000], array[5000]::numeric[],
    array[1], array[0], array[0], null, true, 0.04, 0.005, 0, 0);
  assert r.median_price = 5256.36, format('more km, got %s', r.median_price);
  select * into r from public.comparable_prices(
    2020, 10000, 1, 0, 0, null, array[1990], array[10000], array[1000]::numeric[],
    array[1], array[0], array[0], null, true, 0.15, 0.005, 0, 0);
  assert r.median_price = 2500, format('at most x2.5, got %s', r.median_price);
  select * into r from public.comparable_prices(
    2020, 10000, 1, 0, 0, null, array[2020], array[10000], array[6000]::numeric[],
    array[1], array[1], array[0], null, true, 0.04, 0.005, 0.1, 0);
  assert r.median_price = 5429.02, format('E-Clutch premium, got %s', r.median_price);
  select * into r from public.comparable_prices(
    2020, 10000, 1, 1, 0, null, array[2020], array[10000], array[6000]::numeric[],
    array[1], array[1], array[0], null, true, 0.04, 0.005, 0.1, 0);
  assert r.median_price = 6000, format('same version, got %s', r.median_price);

  -- Without a year or mileage an ad counts only when the bike has none.
  select * into r from public.comparable_prices(
    2020, 10000, 1, 0, 0, null, array[2020, null, 2020], array[10000, 10000, null],
    array[5000, 6000, 7000]::numeric[], array[1, 1, 1], array[0, 0, 0], array[0, 0, 0],
    null, true, 0.04, 0.005, 0, 0);
  assert r.comparable_count = 1, format('year and km needed, got %s', r.comparable_count);
  select * into r from public.comparable_prices(
    2020, null, 1, 0, 0, null, array[2020, null, 2020], array[10000, 10000, null],
    array[5000, 6000, 7000]::numeric[], array[1, 1, 1], array[0, 0, 0], array[0, 0, 0],
    null, true, 0.04, 0.005, 0, 0);
  assert r.comparable_count = 2, format('no km asked, got %s', r.comparable_count);

  -- Tiers: 5 of the same generation within 3 years, else 5 within 3
  -- years, else all; none when told not to.
  select * into r from public.comparable_prices(
    2020, 10000, 1, 0, 0, null,
    array[2020, 2020, 2020, 2020, 2020, 2021, 2021, 2021, 2010],
    array[10000, 10000, 10000, 10000, 10000, 10000, 10000, 10000, 10000],
    array[6000, 6000, 6000, 6000, 6000, 9000, 9000, 9000, 1000]::numeric[],
    array[1, 1, 1, 1, 1, 2, 2, 2, 1], array[0, 0, 0, 0, 0, 0, 0, 0, 0],
    array[0, 0, 0, 0, 0, 0, 0, 0, 0], null, true, 0, 0.005, 0, 0);
  assert r.comparable_count = 5 and r.median_price = 6000,
    format('same generation, got %s %s', r.comparable_count, r.median_price);
  select * into r from public.comparable_prices(
    2020, 10000, 1, 0, 0, null,
    array[2020, 2020, 2020, 2020, 2021, 2021, 2021, 2010],
    array[10000, 10000, 10000, 10000, 10000, 10000, 10000, 10000],
    array[6000, 6000, 6000, 6000, 9000, 9000, 9000, 1000]::numeric[],
    array[1, 1, 1, 1, 2, 2, 2, 1], array[0, 0, 0, 0, 0, 0, 0, 0],
    array[0, 0, 0, 0, 0, 0, 0, 0], null, true, 0, 0.005, 0, 0);
  assert r.comparable_count = 7, format('within 3 years, got %s', r.comparable_count);
  select * into r from public.comparable_prices(
    2020, 10000, 1, 0, 0, null,
    array[2020, 2020, 2020, 2020, 2021, 2021, 2021, 2010],
    array[10000, 10000, 10000, 10000, 10000, 10000, 10000, 10000],
    array[6000, 6000, 6000, 6000, 9000, 9000, 9000, 1000]::numeric[],
    array[1, 1, 1, 1, 2, 2, 2, 1], array[0, 0, 0, 0, 0, 0, 0, 0],
    array[0, 0, 0, 0, 0, 0, 0, 0], null, false, 0, 0.005, 0, 0);
  assert r.comparable_count = 8, format('no tiers, got %s', r.comparable_count);
end $$;
