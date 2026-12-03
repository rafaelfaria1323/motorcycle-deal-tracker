-- The best month to put a bike up for sale (N.198, "Vender a minha
-- mota"). For each calendar month, across every model: the ads put up that
-- month (published, or first seen) over the last three years, at least 30
-- days ago, with a real price, a model and no duplicate, and the share of
-- them that likely sold (exit_kind: marked sold, or gone without a relist,
-- a twin still listed, an expiry or a one-hour life) within 30 days. A
-- few numbers refreshed daily by pg_cron, so the sale page never reads
-- every ad; for accounts only, as the page is.
create table public.sale_months (
  month smallint primary key check (month between 1 and 12),
  ads integer not null check (ads >= 0),
  sold_within_30 integer not null check (sold_within_30 >= 0),
  sold_pct numeric(4, 1),
  refreshed_at timestamptz not null default now()
);

comment on table public.sale_months is
  'Per calendar month (Lisbon), the ads put up in the last three years and the share that likely sold within 30 days (N.198). Readable by accounts; written only by refresh_sale_months().';

alter table public.sale_months enable row level security;

create policy "Sale months are readable by accounts"
  on public.sale_months
  for select
  to authenticated
  using (true);

-- Recomputes every month. A month with no such ads keeps no row.
create function public.refresh_sale_months(p_today date default null)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_today date := coalesce(p_today, (pg_catalog.now() at time zone 'Europe/Lisbon')::date);
  v_until timestamptz := ((v_today - 30)::timestamp at time zone 'Europe/Lisbon');
  v_from timestamptz := (((v_today - interval '3 years')::date)::timestamp at time zone 'Europe/Lisbon');
  v_rows integer;
begin
  delete from public.sale_months where true;
  insert into public.sale_months (month, ads, sold_within_30, sold_pct)
  select g.month,
         count(*)::integer,
         count(*) filter (where g.sold)::integer,
         round(100.0 * count(*) filter (where g.sold) / count(*), 1)
  from (
    select extract(month from coalesce(l.published_at, l.first_seen_at)
                              at time zone 'Europe/Lisbon')::smallint as month,
           l.status in ('removed', 'sold')
             and l.last_seen_at - coalesce(l.published_at, l.first_seen_at)
                 <= interval '30 days'
             and public.exit_kind(l) in ('sold_in_text', 'likely_sold') as sold
    from public.listings l
    where coalesce(l.published_at, l.first_seen_at) >= v_from
      and coalesce(l.published_at, l.first_seen_at) < v_until
      and l.duplicate_of is null
      and l.motorcycle_id is not null
      and l.price >= 300
  ) g
  group by g.month;
  get diagnostics v_rows = row_count;
  return v_rows;
end;
$$;

revoke all on function public.refresh_sale_months(date)
  from public, anon, authenticated;

select cron.schedule(
  'refresh-sale-months',
  '37 4 * * *',
  $job$ select public.refresh_sale_months() $job$
);

select public.refresh_sale_months();
