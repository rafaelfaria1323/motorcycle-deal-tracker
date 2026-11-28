-- The database's size is kept per day; a growth that reaches the next mark
-- within 60 days tells the admins, at most once a week (N.144).
do $$
declare
  v_mb constant bigint := 1024 * 1024;
  v_result jsonb;
begin
  v_result := public.check_database_growth(date '2026-11-01', 300 * v_mb);
  assert v_result ->> 'days' is null, 'one size: no growth yet';
  assert not (v_result ->> 'noticed')::boolean, 'nothing to tell';

  v_result := public.check_database_growth(date '2026-11-05', 320 * v_mb);
  assert v_result ->> 'days' is null, 'under a week of sizes: nothing worked out';

  -- 14 days on, 70 MB more: 35 MB a week, 30 MB to 400 MB: 6 days.
  v_result := public.check_database_growth(date '2026-11-15', 370 * v_mb);
  assert (v_result ->> 'mb_per_week')::numeric = 35, 'grows 35 MB a week';
  assert (v_result ->> 'limit_mb')::integer = 400, 'the pruning is next';
  assert (v_result ->> 'days')::integer = 6, '6 days to 400 MB';
  assert (v_result ->> 'noticed')::boolean, 'the admins are told';
  assert (select details from public.admin_notices where kind = 'database_growing')
         = '{"database_mb": 370, "mb_per_week": 35, "limit_mb": 400, "days": 6}'::jsonb,
    'with the figures';

  v_result := public.check_database_growth(date '2026-11-16', 372 * v_mb);
  assert not (v_result ->> 'noticed')::boolean, 'not again within the week';
  assert (select count(*) from public.admin_notices) = 1, 'one notice';

  -- The same day again replaces its size.
  perform public.check_database_growth(date '2026-11-16', 371 * v_mb);
  assert (select bytes from public.database_sizes where day = date '2026-11-16')
         = 371 * v_mb, 'one size per day, the latest';

  -- Above 400 MB the free plan's 500 MB is the mark.
  v_result := public.check_database_growth(date '2026-11-22', 410 * v_mb);
  assert (v_result ->> 'limit_mb')::integer = 500, 'above the pruning: 500 MB';

  -- Slow growth, far from the mark: nothing to tell.
  delete from public.admin_notices where true;
  delete from public.database_sizes where true;
  perform public.check_database_growth(date '2026-10-01', 100 * v_mb);
  v_result := public.check_database_growth(date '2026-10-15', 102 * v_mb);
  assert (v_result ->> 'days')::integer > 60, 'years away';
  assert not (v_result ->> 'noticed')::boolean, 'no notice';

  -- A database that shrank (after a cleanup) isn't growing.
  v_result := public.check_database_growth(date '2026-10-16', 90 * v_mb);
  assert v_result ->> 'days' is null, 'no growth';

  -- Sizes older than 90 days go.
  perform public.check_database_growth(date '2027-01-20', 90 * v_mb);
  assert not exists (select from public.database_sizes where day < date '2026-10-22'),
    'kept 90 days';

  assert exists (select from cron.job where jobname = 'check-database-growth'
                 and schedule = '57 3 * * *'), 'scheduled daily';
end $$;
