-- N.198 (20261203230000_sale_months.sql): per calendar month, the ads put
-- up and the share that likely sold within 30 days, for accounts only.

-- MT-07 ads put up in May 2026 (Lisbon): one sold in 10 days, one marked
-- sold in 20, one gone after 50 days, one still live, one relisted (not a
-- sale). And the ones that must not count: a duplicate, a placeholder
-- price, one put up less than 30 days before the refresh, one too old.
insert into public.listings (source, source_listing_id, url, motorcycle_id, brand, model,
                             variant, year, mileage, price, status, seller_type,
                             published_at, first_seen_at, last_seen_at)
select 'olx', v.sid, 'https://x/' || v.sid, m.id, m.brand, m.model, 'MT-07',
       2020, 20000, v.price, v.status::public.listing_status,
       'dealer'::public.seller_type,
       v.listed, v.listed, v.listed + v.life
from public.motorcycles m,
     (values ('sm-fast', 6000, 'removed', timestamptz '2026-05-10 12:00+00', interval '10 days'),
             ('sm-marked', 6000, 'sold', timestamptz '2026-05-12 12:00+00', interval '20 days'),
             ('sm-slow', 6000, 'removed', timestamptz '2026-05-14 12:00+00', interval '50 days'),
             ('sm-live', 6000, 'active', timestamptz '2026-05-16 12:00+00', interval '5 days'),
             ('sm-back', 6000, 'removed', timestamptz '2026-05-18 12:00+00', interval '5 days'),
             ('sm-dup', 6000, 'removed', timestamptz '2026-05-18 12:00+00', interval '5 days'),
             ('sm-cheap', 250, 'removed', timestamptz '2026-05-18 12:00+00', interval '5 days'),
             ('sm-recent', 6000, 'removed', timestamptz '2026-11-20 12:00+00', interval '5 days'),
             ('sm-old', 6000, 'removed', timestamptz '2023-06-01 12:00+00', interval '5 days'),
             -- 23:30 UTC on 30 June is 1 July in Lisbon.
             ('sm-july', 6000, 'removed', timestamptz '2026-06-30 23:30+00', interval '5 days'))
       v(sid, price, status, listed, life)
where m.slug = 'yamaha-mt-07';

update public.listings d
set duplicate_of = o.id
from public.listings o
where d.source_listing_id = 'sm-dup' and o.source_listing_id = 'sm-fast';

insert into public.listings (source, source_listing_id, url, motorcycle_id, brand, model,
                             variant, year, mileage, price, relisted_from)
select 'olx', 'sm-relist', 'https://x/sm-relist', b.motorcycle_id, b.brand, b.model,
       'MT-07', 2020, 20000, 5800, b.id
from public.listings b where b.source_listing_id = 'sm-back';

do $$
declare
  r record;
begin
  assert public.refresh_sale_months('2026-12-03') = 2, 'May and July';

  select * into r from public.sale_months where month = 5;
  assert r.ads = 5, format('five May ads, got %s', r.ads);
  assert r.sold_within_30 = 2, format('two sold within 30 days, got %s', r.sold_within_30);
  assert r.sold_pct = 40.0, format('two of five, got %s', r.sold_pct);

  assert (select ads from public.sale_months where month = 7) = 1, 'July in Lisbon';
  assert not exists (select 1 from public.sale_months where month in (6, 11)),
    'June is July in Lisbon; November is too recent';

  -- Run again: the same rows, not twice.
  perform public.refresh_sale_months('2026-12-03');
  assert (select count(*) from public.sale_months) = 2, 'replaced, not added';
end $$;

-- Accounts read it; nobody else, and nobody but the refresh writes it.
do $$
begin
  assert has_table_privilege('authenticated', 'public.sale_months', 'select'), 'accounts read';
  assert not has_table_privilege('authenticated', 'public.sale_months', 'insert'),
    'accounts write';
  assert not exists (
    select 1 from pg_catalog.pg_policies
    where schemaname = 'public' and tablename = 'sale_months' and 'anon' = any(roles)
  ), 'no rows for anon';
  assert not has_function_privilege('authenticated', 'public.refresh_sale_months(date)',
                                    'execute'), 'accounts refresh';
  assert not has_function_privilege('anon', 'public.refresh_sale_months(date)', 'execute'),
    'anon refreshes';
  assert (select schedule from cron.job where jobname = 'refresh-sale-months')
         = '37 4 * * *', 'scheduled daily';
end $$;
