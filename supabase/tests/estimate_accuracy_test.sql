-- N.197 (20261203220000_estimate_accuracy.sql): how close our estimates
-- came, per Lisbon month, readable by everyone, refreshed by pg_cron.

-- Gone MT-07 ads last seen in October 2026 (Lisbon), and the ones that
-- must not count: relisted, a duplicate, a placeholder price, damage in
-- the text, no kept position, a month outside the two refreshed.
insert into public.listings (source, source_listing_id, url, motorcycle_id, brand, model,
                             variant, description, year, mileage, price, status,
                             seller_type, published_at, first_seen_at, last_seen_at)
select 'olx', v.sid, 'https://x/' || v.sid, m.id, m.brand, m.model, 'MT-07',
       v.description, 2020, 20000, v.price, v.status::public.listing_status,
       'private'::public.seller_type,
       v.seen - interval '10 days', v.seen - interval '10 days', v.seen
from public.motorcycles m,
     (values ('ea-a', null, 6000, 'removed', timestamptz '2026-10-10 12:00+00'),
             ('ea-b', null, 6000, 'removed', timestamptz '2026-10-12 12:00+00'),
             ('ea-c', null, 6000, 'removed', timestamptz '2026-10-14 12:00+00'),
             ('ea-d', null, 6000, 'sold', timestamptz '2026-10-16 12:00+00'),
             ('ea-early', null, 6000, 'removed', timestamptz '2026-08-10 12:00+00'),
             ('ea-cheap', null, 250, 'removed', timestamptz '2026-10-10 12:00+00'),
             ('ea-crash', 'Teve um acidente, precisa de reparação.', 6000, 'removed',
              timestamptz '2026-10-10 12:00+00'),
             ('ea-none', null, 6000, 'removed', timestamptz '2026-10-10 12:00+00'),
             ('ea-dup', null, 6000, 'removed', timestamptz '2026-10-10 12:00+00'),
             ('ea-back', null, 6000, 'removed', timestamptz '2026-10-10 12:00+00'),
             ('ea-nov', null, 6000, 'removed', timestamptz '2026-11-02 00:30+00'))
       v(sid, description, price, status, seen)
where m.slug = 'yamaha-mt-07';

update public.listings
set last_pct_below_market = v.position
from (values ('ea-a', 5.0), ('ea-b', -8.0), ('ea-c', 15.0), ('ea-d', -25.0),
             ('ea-early', 1.0), ('ea-cheap', 1.0), ('ea-crash', 40.0),
             ('ea-dup', 1.0), ('ea-back', 1.0), ('ea-nov', 3.0)) v(sid, position)
where source_listing_id = v.sid;

update public.listings d
set duplicate_of = o.id
from public.listings o
where d.source_listing_id = 'ea-dup' and o.source_listing_id = 'ea-a';

insert into public.listings (source, source_listing_id, url, motorcycle_id, brand, model,
                             variant, year, mileage, price, relisted_from)
select 'olx', 'ea-relist', 'https://x/ea-relist', b.motorcycle_id, b.brand, b.model,
       'MT-07', 2020, 20000, 5800, b.id
from public.listings b where b.source_listing_id = 'ea-back';

do $$
declare
  r record;
begin
  -- Five days into November: October and November are refreshed.
  assert public.refresh_estimate_accuracy('2026-11-05') = 2, 'two months with sales';

  select * into r from public.estimate_accuracy where month = '2026-10-01';
  assert r.ads = 4, format('four likely sales in October, got %s', r.ads);
  assert r.models = 1, 'one model';
  assert r.median_gap_pct = 11.5, format('median of 5, 8, 15, 25 is 11.5, got %s', r.median_gap_pct);
  assert r.within_10_pct = 50.0, format('two of four within 10 %%, got %s', r.within_10_pct);
  assert r.within_20_pct = 75.0, format('three of four within 20 %%, got %s', r.within_20_pct);
  assert r.above_pct = 50.0, format('two asked above our value, got %s', r.above_pct);

  -- 00:30 UTC on 2 November is November in Lisbon too; one ad.
  assert (select ads from public.estimate_accuracy where month = '2026-11-01') = 1,
    'November so far';
  assert not exists (select 1 from public.estimate_accuracy where month = '2026-08-01'),
    'August is outside the two months refreshed';

  -- Run again in December: October stays as it was, November is redone.
  update public.estimate_accuracy set ads = 99 where month = '2026-10-01';
  perform public.refresh_estimate_accuracy('2026-12-01');
  assert (select ads from public.estimate_accuracy where month = '2026-10-01') = 99,
    'older months are kept';
  assert (select ads from public.estimate_accuracy where month = '2026-11-01') = 1,
    'November redone';
end $$;

-- Everyone may read it; nobody but the refresh may write it or run it.
do $$
begin
  assert has_table_privilege('anon', 'public.estimate_accuracy', 'select'), 'anon reads';
  assert has_table_privilege('authenticated', 'public.estimate_accuracy', 'select'),
    'accounts read';
  assert not has_table_privilege('anon', 'public.estimate_accuracy', 'insert'), 'anon writes';
  assert not has_table_privilege('authenticated', 'public.estimate_accuracy', 'update'),
    'accounts write';
  assert not has_function_privilege('anon', 'public.refresh_estimate_accuracy(date)', 'execute'),
    'anon refreshes';
  assert not has_function_privilege('authenticated',
                                    'public.refresh_estimate_accuracy(date)', 'execute'),
    'accounts refresh';
  assert (select schedule from cron.job where jobname = 'refresh-estimate-accuracy')
         = '23 4 * * *', 'scheduled daily';
end $$;
