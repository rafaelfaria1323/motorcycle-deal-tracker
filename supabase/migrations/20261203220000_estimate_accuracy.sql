-- How close our estimates came, in public (N.197). For each Lisbon month,
-- the ads that likely sold (the seller marked them sold, or they left
-- without a relist, a twin still listed, an expiry or a one-hour life:
-- exit_kind) with a real price, no duplicate, a model and no damage or
-- missing papers in the text: how far their last asking price sat from
-- our fair value (last_pct_below_market, kept when they left). The app's
-- accuracy page reads these few numbers without an account, so it never
-- calls a function that reads many ads. Its limits are the page's own:
-- an asking price, not the price paid, and a sale we infer.
create table public.estimate_accuracy (
  month date primary key check (extract(day from month) = 1),
  ads integer not null check (ads >= 0),
  models integer not null check (models >= 0),
  median_gap_pct numeric(5, 1),
  within_10_pct numeric(4, 1),
  within_20_pct numeric(4, 1),
  above_pct numeric(4, 1),
  refreshed_at timestamptz not null default now()
);

comment on table public.estimate_accuracy is
  'Per Lisbon month, how far the last asking prices of likely-sold ads sat from our fair value (N.197). Readable by everyone; written only by refresh_estimate_accuracy().';

alter table public.estimate_accuracy enable row level security;

create policy "Estimate accuracy is readable by everyone"
  on public.estimate_accuracy
  for select
  to anon, authenticated
  using (true);

-- Recomputes this month and the one before (an ad counts in the month it
-- was last seen, so last month's figures settle a day or two after it
-- ends). median_gap_pct: the median distance either way, in % of our
-- value; within_*: the share of ads that close; above_pct: the share whose
-- last ask was above our value. Months with no such ads keep no row.
create function public.refresh_estimate_accuracy(p_today date default null)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_today date := coalesce(p_today, (pg_catalog.now() at time zone 'Europe/Lisbon')::date);
  v_from date := (pg_catalog.date_trunc('month', v_today) - interval '1 month')::date;
  v_rows integer;
begin
  delete from public.estimate_accuracy where month >= v_from;
  insert into public.estimate_accuracy
    (month, ads, models, median_gap_pct, within_10_pct, within_20_pct, above_pct)
  select g.month,
         count(*)::integer,
         count(distinct g.motorcycle_id)::integer,
         round((percentile_cont(0.5) within group (order by pg_catalog.abs(g.position)))::numeric, 1),
         round(100.0 * count(*) filter (where pg_catalog.abs(g.position) <= 10) / count(*), 1),
         round(100.0 * count(*) filter (where pg_catalog.abs(g.position) <= 20) / count(*), 1),
         round(100.0 * count(*) filter (where g.position < 0) / count(*), 1)
  from (
    select pg_catalog.date_trunc('month', l.last_seen_at at time zone 'Europe/Lisbon')::date as month,
           l.motorcycle_id,
           l.last_pct_below_market as position
    from public.listings l
    where l.status in ('removed', 'sold')
      and l.last_seen_at >= (v_from::timestamp at time zone 'Europe/Lisbon')
      and l.duplicate_of is null
      and l.motorcycle_id is not null
      and l.price >= 300
      and l.last_pct_below_market is not null
      and not coalesce(l.text_signals,
                       public.description_signals(l.variant, l.description))
              && array['possible_accident', 'needs_repair',
                       'not_legalised', 'not_legalised_outside_eu']
      and public.exit_kind(l) in ('sold_in_text', 'likely_sold')
  ) g
  where g.month <= v_today
  group by g.month;
  get diagnostics v_rows = row_count;
  return v_rows;
end;
$$;

revoke all on function public.refresh_estimate_accuracy(date)
  from public, anon, authenticated;

select cron.schedule(
  'refresh-estimate-accuracy',
  '23 4 * * *',
  $job$ select public.refresh_estimate_accuracy() $job$
);

-- The months already in the data, once: every month since the first
-- likely sale with a kept position.
do $$
declare
  v_month date;
begin
  for v_month in
    select pg_catalog.generate_series(
             pg_catalog.date_trunc('month', min(l.last_seen_at at time zone 'Europe/Lisbon')),
             pg_catalog.date_trunc('month', pg_catalog.now() at time zone 'Europe/Lisbon'),
             interval '2 months')::date
    from public.listings l
    where l.last_pct_below_market is not null
      and l.status in ('removed', 'sold')
  loop
    perform public.refresh_estimate_accuracy((v_month + interval '1 month')::date);
  end loop;
end $$;
