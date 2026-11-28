-- The database's growth warned in time (N.144). Until now the admins heard
-- about space only once the database reached 400 MB and the pruning began
-- (listings_pruned). Now a daily job keeps the database's size per Lisbon
-- day and, from a week of sizes, works out how fast it grows over the last
-- four weeks: when the next mark (400 MB, the pruning; above it 500 MB,
-- the free plan's end) is 60 days away or less, the admins are told, at
-- most once a week.

create table public.database_sizes (
  day date primary key,
  bytes bigint not null,
  stored_at timestamptz not null default now()
);

alter table public.database_sizes enable row level security;
revoke all on public.database_sizes from public, anon, authenticated;

alter table public.admin_notices
  drop constraint admin_notices_kind_check,
  add constraint admin_notices_kind_check check (kind in (
    'collection_stopped', 'collection_resumed', 'github_token_refused',
    'github_token_expiring', 'listings_pruned', 'tax_tables',
    'database_growing'));

-- Keeps today's size (p_day and p_bytes stand in for the day and the size
-- in tests) and returns what it worked out: the size, the growth per week,
-- the next mark and the days until it (null without a week of sizes or
-- without growth), and whether a notice was kept.
create function public.check_database_growth(
  p_day date default null,
  p_bytes bigint default null
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_mb constant bigint := 1024 * 1024;
  v_day date := coalesce(p_day, (now() at time zone 'Europe/Lisbon')::date);
  v_bytes bigint := coalesce(p_bytes,
    pg_catalog.pg_database_size(pg_catalog.current_database()));
  v_first public.database_sizes;
  v_per_day double precision;
  v_limit bigint;
  v_days integer;
  v_notice bigint;
begin
  insert into public.database_sizes (day, bytes) values (v_day, v_bytes)
  on conflict (day) do update set bytes = excluded.bytes, stored_at = now();
  delete from public.database_sizes s where s.day < v_day - 90;

  -- The oldest size of the last four weeks, at least a week back.
  select s.* into v_first
  from public.database_sizes s
  where s.day between v_day - 28 and v_day - 7
  order by s.day
  limit 1;

  if v_first.day is not null and v_bytes > v_first.bytes then
    v_per_day := (v_bytes - v_first.bytes)::double precision / (v_day - v_first.day);
    v_limit := case when v_bytes < 400 * v_mb then 400 * v_mb else 500 * v_mb end;
    v_days := ceil((v_limit - v_bytes) / v_per_day)::integer;
  end if;

  if v_days is not null and v_days between 0 and 60 and not exists (
    select 1 from public.admin_notices n
    where n.kind = 'database_growing' and n.created_at > now() - interval '7 days') then
    v_notice := public.add_admin_notice('database_growing', jsonb_build_object(
      'database_mb', v_bytes / v_mb,
      'mb_per_week', greatest(1, round(v_per_day * 7 / v_mb)),
      'limit_mb', v_limit / v_mb,
      'days', v_days));
  end if;

  return jsonb_build_object(
    'database_mb', v_bytes / v_mb,
    'mb_per_week', case when v_per_day is not null then round((v_per_day * 7 / v_mb)::numeric, 1) end,
    'limit_mb', v_limit / v_mb,
    'days', v_days,
    'noticed', v_notice is not null);
end;
$$;

revoke all on function public.check_database_growth(date, bigint)
  from public, anon, authenticated;

select cron.schedule(
  'check-database-growth',
  '57 3 * * *',
  $job$ select public.check_database_growth() $job$
);
