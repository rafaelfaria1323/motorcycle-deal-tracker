-- Likely sales in the fair value (N.139): the live ads' median blended with
-- the last price of the ads that left in the last 90 days and were likely
-- sold, weighted n / (n + 20) from 5 sales, at most a half.

do $$
begin
  assert public.sold_price_weight(null) = 0, 'no sales';
  assert public.sold_price_weight(4) = 0, 'below 5 nothing';
  assert public.sold_price_weight(5) = 0.2, format('5 sales, got %s', public.sold_price_weight(5));
  assert public.sold_price_weight(10) = 0.333, format('10 sales, got %s', public.sold_price_weight(10));
  assert public.sold_price_weight(20) = 0.5, 'a half from 20';
  assert public.sold_price_weight(200) = 0.5, 'never more than a half';

  assert public.blend_fair_price(null, 5000, 10) is null, 'no live median, no value';
  assert public.blend_fair_price(6500, null, 10) = 6500, 'no sales: the live median';
  assert public.blend_fair_price(6500, 5500, 4) = 6500, 'too few sales: the live median';
  assert public.blend_fair_price(6500, 5500, 10) = 6167,
    format('a third the sales, got %s', public.blend_fair_price(6500, 5500, 10));
end $$;

-- MT-07: 8 live ads at 6 500 and 10 dealer bikes that left 5 days ago at
-- 5 500 after 35 days on sale (likely sold), all 2022 with 10 000 km. Not
-- counted: a private ad gone at its 30 days (expired), one seen by one run,
-- one gone 100 days ago, one at a placeholder price, a duplicate.
insert into public.listings (source, source_listing_id, url, motorcycle_id, brand, model,
                             year, mileage, price, location, status, seller_type,
                             first_seen_at, last_seen_at, published_at)
select 'olx', v.sid || g, 'https://x/' || v.sid || g, m.id, m.brand, m.model,
       2022, 10000, v.price, 'Porto', v.status::public.listing_status,
       v.seller::public.seller_type,
       now() - v.first_days * interval '1 day',
       now() - v.last_days * interval '1 day',
       now() - v.published_days * interval '1 day'
from public.motorcycles m,
     (values ('live', 6500, 'active', 'dealer', 20.0, 0.0, 20.0, 8),
             ('sold', 5500, 'removed', 'dealer', 40.0, 5.0, 40.0, 10),
             ('expired', 3000, 'removed', 'private', 40.0, 10.0, 40.0, 3),
             ('once', 3000, 'removed', 'dealer', 5.0, 4.99, 5.0, 3),
             ('old', 3000, 'removed', 'dealer', 140.0, 100.0, 140.0, 3),
             ('cheap', 100, 'removed', 'dealer', 40.0, 5.0, 40.0, 3))
       v(sid, price, status, seller, first_days, last_days, published_days, n),
     generate_series(1, v.n) g
where m.slug = 'yamaha-mt-07';

update public.listings d
set duplicate_of = (select id from public.listings where source_listing_id = 'live1')
where d.source_listing_id = 'sold10';

-- R7: 6 live ads at 8 000 and only 4 likely sales at 7 000.
insert into public.listings (source, source_listing_id, url, motorcycle_id, brand, model,
                             year, mileage, price, location, status, seller_type,
                             first_seen_at, last_seen_at)
select 'olx', v.sid || g, 'https://x/' || v.sid || g, m.id, m.brand, m.model,
       2023, 5000, v.price, 'Lisboa', v.status::public.listing_status, 'dealer',
       now() - interval '40 days', now() - v.last_days * interval '1 day'
from public.motorcycles m,
     (values ('r7live', 8000, 'active', 0, 6),
             ('r7sold', 7000, 'removed', 5, 4)) v(sid, price, status, last_days, n),
     generate_series(1, v.n) g
where m.slug = 'yamaha-r7';

do $$
declare
  mt uuid := (select id from public.motorcycles where slug = 'yamaha-mt-07');
  r7 uuid := (select id from public.motorcycles where slug = 'yamaha-r7');
  f record;
  v record;
  b jsonb;
  t record;
begin
  assert (select public.exit_kind(l) from public.listings l where source_listing_id = 'sold1')
         = 'likely_sold', 'a dealer bike gone after 35 days is likely sold';
  assert (select public.exit_kind(l) from public.listings l where source_listing_id = 'expired1')
         = 'expired', 'a private ad gone at 30 days expired';

  -- 9 likely sales (the duplicate out) against 7 other live ads.
  select x.* into f from public.listing_fair_prices x
  join public.listings l on l.id = x.listing_id where l.source_listing_id = 'live1';
  assert f.comparable_count = 7, format('live comparables, got %s', f.comparable_count);
  assert f.asking_price = 6500, format('live median, got %s', f.asking_price);
  assert f.sold_count = 9, format('likely sales, got %s', f.sold_count);
  assert f.sold_price = 5500, format('sold median, got %s', f.sold_price);
  -- 9 / 29 = 0.31: 6 500 x 0.69 + 5 500 x 0.31.
  assert f.sold_weight = 0.31, format('weight, got %s', f.sold_weight);
  assert f.fair_price = 6190, format('blended fair price, got %s', f.fair_price);

  -- Below 5 likely sales: the live median alone.
  select x.* into f from public.listing_fair_prices x
  join public.listings l on l.id = x.listing_id where l.source_listing_id = 'r7live1';
  assert f.sold_count = 4, format('R7 sales, got %s', f.sold_count);
  assert f.sold_weight = 0 and f.fair_price = 8000 and f.asking_price = 8000,
    format('R7 unchanged, got %s', f.fair_price);

  -- A bike of one's own: the 8 live ads and the 9 sales (the duplicate's
  -- original is live, so it repeats an ad: out).
  select * into v from public.bike_value(mt, 2022, 10000);
  assert v.comparable_count = 8, format('valued from 8 live ads, got %s', v.comparable_count);
  assert v.fair_price = 6190, format('bike value, got %s', v.fair_price);
  assert v.low_price = 6190 and v.high_price = 6190,
    format('the range moves with the value, got %s-%s', v.low_price, v.high_price);
  select * into v from public.bike_value(r7, 2023, 5000);
  assert v.fair_price = 8000, format('R7 value unchanged, got %s', v.fair_price);

  -- The scoring run keeps the parts in the breakdown.
  perform public.recalculate_deal_scores();
  select score_breakdown into b from public.listings where source_listing_id = 'live1';
  assert (b->>'market_price')::numeric = 6190, format('market price, got %s', b->>'market_price');
  assert (b->>'asking_median')::numeric = 6500, format('asking median, got %s', b);
  assert (b->>'sold_price')::numeric = 5500, format('sold price, got %s', b);
  assert (b->>'sold_count')::integer = 9, format('sold count, got %s', b);
  assert (b->>'sold_weight')::numeric = 0.31, format('sold weight, got %s', b);
  select score_breakdown into b from public.listings where source_listing_id = 'r7live1';
  assert b->'sold_weight' = 'null'::jsonb and b->'asking_median' = 'null'::jsonb,
    format('no sales parts below 5, got %s', b);

  -- A typed ad: the same blend and parts.
  select * into t from public.typed_ad_score(mt, 2022, 10000, 6000, true);
  assert (t.breakdown->>'market_price')::numeric = 6190,
    format('typed market price, got %s', t.breakdown->>'market_price');
  assert (t.breakdown->>'sold_count')::integer = 9, format('typed sold count, got %s', t.breakdown);
  assert (t.breakdown->>'asking_median')::numeric = 6500, format('typed asking median, got %s', t.breakdown);
end $$;
