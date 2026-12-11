-- The app's uncaught errors, kept by kind for the admins (N.234).
insert into auth.users (id, email, created_at, is_anonymous) values
  ('00000000-0000-0000-0000-0000000000a1', 'owner@example.com', now(), false),
  ('00000000-0000-0000-0000-0000000000b1', null, now(), true);
insert into public.app_admins (user_id) values ('00000000-0000-0000-0000-0000000000a1');

-- The daily check: old kinds go, new ones make one notice (run as the
-- database, before the role changes below).
do $$
declare
  v_result jsonb;
  v_notice public.admin_notices;
begin
  insert into public.app_errors (fingerprint, message, platform, times, first_seen_at, last_seen_at)
  values
    ('old', 'Old error', 'web', 3, now() - interval '40 days', now() - interval '31 days'),
    ('seen', 'Seen before', 'web', 2, now() - interval '9 days', now() - interval '1 day'),
    ('new1', 'Null check operator used on a null value', 'web', 5, now() - interval '2 hours', now()),
    ('new2', 'RangeError', 'android', 1, now() - interval '1 hour', now());

  v_result := public.check_app_errors();
  assert (v_result ->> 'deleted')::integer = 1, 'the kind not seen for 30 days is deleted';
  assert (v_result ->> 'new')::integer = 2, 'two new kinds this week';
  assert not exists (select 1 from public.app_errors where fingerprint = 'old'), 'old one gone';

  select * into v_notice from public.admin_notices where kind = 'app_errors';
  assert v_notice.details ->> 'errors' = '2', 'the notice counts the new kinds';
  assert v_notice.details ->> 'times' = '6', 'and how often they happened';
  assert v_notice.details ->> 'message' = 'Null check operator used on a null value',
    'and names the most frequent';

  -- Nothing new since that notice: no other one.
  v_result := public.check_app_errors();
  assert not (v_result ->> 'noticed')::boolean, 'no second notice for the same errors';
  assert (select count(*) from public.admin_notices where kind = 'app_errors') = 1, 'one notice';

  delete from public.app_errors where true;
end $$;

-- Any session (an anonymous visitor here) reports; repeats only count, and
-- the text loses phone numbers, e-mails, tokens and ids.
set local role authenticated;
set local test.jwt = '{"is_anonymous": true}';
set local test.uid = '00000000-0000-0000-0000-0000000000b1';
do $$
begin
  perform public.record_app_error(
    'Failed for rafa@example.com, call 912 345 678, access_token=abc.def',
    E'#0 ListingPage.build (package:app/listing_page.dart:120:7)\n#1 Element.rebuild (framework.dart:55:3)',
    '/deals/0b8f3c52-1a2b-4c3d-9e8f-001122334455?bought=1',
    'web Chrome',
    '812');
  -- The same error a build later (other line numbers): the same kind.
  perform public.record_app_error(
    'Failed for rafa@example.com, call 912 345 678, access_token=abc.def',
    E'#0 ListingPage.build (package:app/listing_page.dart:124:7)\n#1 Element.rebuild (framework.dart:55:3)',
    '/deals/0b8f3c52-1a2b-4c3d-9e8f-001122334455',
    'web Chrome',
    '813');
  -- Bad values are not kept as given.
  perform public.record_app_error('Other error', null, 'javascript:x', '<script>', 'v1');
  -- No message: nothing.
  perform public.record_app_error('   ', 'x', '/', 'web', '1');

  -- The table itself is closed to the API.
  begin
    perform 1 from public.app_errors;
    assert false, 'a session read the errors';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.app_errors_report();
    assert false, 'a non-admin read the report';
  exception when sqlstate '42501' then null;
  end;
end $$;

set local test.jwt = '{"is_anonymous": false}';
set local test.uid = '00000000-0000-0000-0000-0000000000a1';
do $$
declare
  v_first record;
  v_other record;
begin
  select * into v_first from public.app_errors_report() r where r.message like 'Failed%';
  assert v_first.message = 'Failed for [email], call, access_token=[…]',
    format('the message is cleaned: %s', v_first.message);
  assert v_first.times = 2, 'the repeat counted';
  assert v_first.route = '/deals/:id', format('the route without ids or query: %s', v_first.route);
  assert v_first.app_build = '813', 'the latest build';
  assert v_first.platform = 'web Chrome', 'the platform';
  assert v_first.stack like '#0 ListingPage.build (package:app/listing_page.dart:124:7)%',
    'the latest stack';

  select * into v_other from public.app_errors_report() r where r.message = 'Other error';
  assert v_other.route is null and v_other.platform = 'unknown' and v_other.app_build is null,
    'bad route, platform and build are dropped';

  assert (select count(*) from public.app_errors_report()) = 2, 'two kinds, no empty one';
end $$;

-- At most 50 new kinds a Lisbon day; repeats of known ones still count.
do $$
begin
  for i in 1..60 loop
    perform public.record_app_error('Error ' || md5(i::text));
  end loop;
  assert (select count(*) from public.app_errors_report(100)) = 50,
    format('50 kinds a day: %s', (select count(*) from public.app_errors_report(100)));
  perform public.record_app_error('Other error', null, null, null, null);
  assert (select r.times from public.app_errors_report(100) r where r.message = 'Other error') = 2,
    'a known kind still counts past the cap';
end $$;

-- The daily job.
reset role;
do $$
begin
  assert exists (select 1 from cron.job
                 where jobname = 'check-app-errors' and schedule = '23 18 * * *'),
    'the daily check is scheduled';
end $$;

-- Only sessions report; the rest is the database's own.
do $$
begin
  assert has_function_privilege('authenticated', 'public.record_app_error(text, text, text, text, text)', 'execute');
  assert not has_function_privilege('anon', 'public.record_app_error(text, text, text, text, text)', 'execute');
  assert not has_function_privilege('authenticated', 'public.check_app_errors()', 'execute');
  assert not has_function_privilege('authenticated', 'public.app_error_text(text, integer)', 'execute');
end $$;
