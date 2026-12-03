-- Usage counts without trackers (16.6, N.193): an account adds its counts
-- to the Lisbon day's, bad shapes are ignored, and only admins read the
-- totals.
insert into auth.users (id, email, is_anonymous) values
  ('00000000-0000-0000-0000-0000000000a1', 'owner@example.com', false),
  ('00000000-0000-0000-0000-0000000000b1', 'friend@example.com', false),
  ('00000000-0000-0000-0000-0000000000c1', null, true);
insert into public.app_admins (user_id) values ('00000000-0000-0000-0000-0000000000a1');

-- Older rows: the friend 10 days ago, the owner 100 days ago (pruned on
-- the owner's next batch).
insert into public.feature_usage (user_id, day, feature, uses) values
  ('00000000-0000-0000-0000-0000000000b1',
   (now() at time zone 'Europe/Lisbon')::date - 10, 'ad_offer', 4),
  ('00000000-0000-0000-0000-0000000000a1',
   (now() at time zone 'Europe/Lisbon')::date - 100, 'ad_offer', 9);

set local role authenticated;
set local test.jwt = '{"is_anonymous": false}';
set local test.uid = '00000000-0000-0000-0000-0000000000b1';
do $$
declare
  v_today date := (now() at time zone 'Europe/Lisbon')::date;
begin
  perform public.record_feature_usage('{"app_open": 2, "ad_offer": 1}');
  perform public.record_feature_usage('{"app_open": 1}');
  -- Ignored: a bad name, a negative or non-number count, zero, not an object.
  perform public.record_feature_usage(
    '{"Bad Name": 1, "ad_report": -3, "compare": "x", "alerts": 0}');
  perform public.record_feature_usage('[1, 2]');
  perform public.record_feature_usage(null);
  -- One batch's count is capped.
  perform public.record_feature_usage('{"deals": 999999}');

  begin
    perform 1 from public.feature_usage;
    assert false, 'an account read the usage table';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.usage_report();
    assert false, 'a non-admin read the report';
  exception when sqlstate '42501' then null;
  end;
end $$;

set local test.jwt = '{"is_anonymous": true}';
set local test.uid = '00000000-0000-0000-0000-0000000000c1';
select public.record_feature_usage('{"app_open": 1}');

set local test.jwt = '{"is_anonymous": false}';
set local test.uid = '00000000-0000-0000-0000-0000000000a1';
select public.record_feature_usage('{"app_open": 1, "ad_offer": 2}');
do $$
declare
  v_report jsonb := public.usage_report();
  v_offer jsonb;
begin
  assert (v_report ->> 'accounts')::int = 2, 'anonymous sessions are not accounts: ' || v_report;
  assert (v_report ->> 'active_7')::int = 2, v_report::text;
  assert (v_report ->> 'active_30')::int = 2, v_report::text;
  assert (v_report ->> 'visitors_30')::int = 1, v_report::text;
  assert jsonb_array_length(v_report -> 'daily') = 30, 'thirty days';
  assert (v_report -> 'daily' -> 29 ->> 'accounts')::int = 3, 'today: everyone who opened it';

  assert v_report -> 'features' -> 0 ->> 'feature' = 'deals', 'most used first';
  assert (v_report -> 'features' -> 0 ->> 'uses_30')::int = 500, 'a batch is capped at 500';
  select f into v_offer from jsonb_array_elements(v_report -> 'features') f
  where f ->> 'feature' = 'ad_offer';
  assert (v_offer ->> 'uses_30')::int = 7 and (v_offer ->> 'uses_7')::int = 3
         and (v_offer ->> 'accounts_30')::int = 2, v_offer::text;
  assert not exists (select 1 from jsonb_array_elements(v_report -> 'features') f
                     where f ->> 'feature' in ('Bad Name', 'ad_report', 'compare', 'alerts')),
    'bad shapes are not stored';
end $$;
reset role;

do $$
begin
  assert (select uses from public.feature_usage
          where user_id = '00000000-0000-0000-0000-0000000000b1'
            and feature = 'app_open') = 3, 'batches add up';
  assert not exists (select 1 from public.feature_usage
                     where day < (now() at time zone 'Europe/Lisbon')::date - 90),
    'the caller''s rows older than 90 days go';
  assert not has_table_privilege('authenticated', 'public.feature_usage', 'select');
  assert not has_function_privilege('anon', 'public.record_feature_usage(jsonb)', 'execute');
  assert not has_function_privilege('anon', 'public.usage_report()', 'execute');
end $$;

-- An account keeps at most 60 features a day: more new names are
-- dropped, the ones it already has still add up.
set local role authenticated;
set local test.jwt = '{"is_anonymous": true}';
set local test.uid = '00000000-0000-0000-0000-0000000000c1';
do $$
begin
  for i in 1..3 loop
    perform public.record_feature_usage(
      (select jsonb_object_agg('made_up_' || (i * 100 + g), 1)
       from generate_series(1, 40) g));
  end loop;
  perform public.record_feature_usage('{"app_open": 4}');
end $$;
reset role;
do $$
begin
  assert (select count(*) from public.feature_usage
          where user_id = '00000000-0000-0000-0000-0000000000c1') = 60,
    'at most 60 features a day';
  assert (select uses from public.feature_usage
          where user_id = '00000000-0000-0000-0000-0000000000c1'
            and feature = 'app_open') = 5, 'a known feature still adds up';
end $$;
