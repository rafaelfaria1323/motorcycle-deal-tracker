-- The app's own errors (N.234). A crash or an uncaught error in the web or
-- Android app reached nobody: only the person who saw it knew, and the
-- browser console kept the details. Now the app sends each uncaught error
-- to record_app_error, which keeps one row per kind of error (its
-- fingerprint: the message and the first lines of the stack, numbers left
-- out) with how often it happened and when, first and last. "Estado da
-- recolha" lists them for admins (app_errors_report), and once a day an
-- admin notice says how many new kinds appeared (check_app_errors).
--
-- What is kept is the error, never who saw it: no account, and the text
-- loses phone numbers, e-mail addresses, tokens and long ids on the way in
-- (app_error_text). Anyone with a session (anonymous visitors too) can
-- report, so the table is bounded: at most 50 new kinds a Lisbon day,
-- short texts, and a kind not seen for 30 days is deleted.

create table public.app_errors (
  id bigint generated always as identity primary key,
  fingerprint text not null unique,
  message text not null,
  stack text,
  route text,
  app_build text,
  platform text not null,
  times integer not null default 1,
  first_seen_at timestamptz not null default now(),
  last_seen_at timestamptz not null default now()
);

alter table public.app_errors enable row level security;
revoke all on public.app_errors from public, anon, authenticated;

comment on table public.app_errors is
  'Uncaught errors of the app, one row per kind (N.234). No API access: '
  'record_app_error (the app), app_errors_report (admins), check_app_errors '
  '(the daily admin notice and pruning).';

-- An error's text as it may be kept: without phone numbers, e-mail
-- addresses (and the space a removed number leaves before a comma), a
-- token after "token=", "key=" or "Bearer", and runs of 40 or
-- more letters and digits (a JWT's parts, keys); at most p_max characters.
create function public.app_error_text(p_text text, p_max integer)
returns text
language sql
immutable
set search_path = ''
as $$
  select nullif(btrim(left(
    regexp_replace(
      regexp_replace(
        regexp_replace(
          regexp_replace(public.without_phone_numbers(p_text), ' +([,.;:])', '\1', 'g'),
          '[[:alnum:]._%+-]+@[[:alnum:].-]+\.[[:alpha:]]{2,}', '[email]', 'g'),
        '((?:token|key|secret|password|code)=|bearer\s+)[^&\s"'']+', '\1[…]', 'gi'),
      '[A-Za-z0-9_-]{40,}', '[…]', 'g'),
    p_max)), '')
$$;

revoke all on function public.app_error_text(text, integer) from public, anon, authenticated;

-- Called by the app for each uncaught error (granted to authenticated:
-- every session, anonymous visitors included). p_route is the page's path
-- (ids become ":id", the query is dropped), p_platform "web Chrome",
-- "android"..., p_build the deploy's run number. Repeats of a kind only
-- count; a new kind beyond the day's 50 is dropped.
create function public.record_app_error(
  p_message text,
  p_stack text default null,
  p_route text default null,
  p_platform text default null,
  p_build text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_message text := public.app_error_text(p_message, 500);
  v_stack text := public.app_error_text(
    array_to_string((string_to_array(p_stack, E'\n'))[1:30], E'\n'), 3000);
  v_route text;
  v_platform text := case
    when p_platform ~ '^[a-z]{2,12}( [A-Za-z]{2,20})?$' then p_platform
    else 'unknown' end;
  v_build text := case when p_build ~ '^[0-9]{1,8}$' then p_build end;
  v_fingerprint text;
  v_today timestamptz := ((now() at time zone 'Europe/Lisbon')::date)::timestamp
    at time zone 'Europe/Lisbon';
begin
  if auth.uid() is null or v_message is null then
    return;
  end if;

  if p_route ~ '^/' then
    v_route := left(regexp_replace(
      split_part(split_part(p_route, '?', 1), '#', 1),
      '[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}|[0-9]{3,}',
      ':id', 'gi'), 200);
  end if;

  v_fingerprint := md5(
    split_part(v_platform, ' ', 1) || E'\n'
    || regexp_replace(v_message, '[0-9]+', '0', 'g') || E'\n'
    || regexp_replace(
         coalesce(array_to_string((string_to_array(v_stack, E'\n'))[1:3], E'\n'), ''),
         '[0-9]+', '0', 'g'));

  update public.app_errors e
  set times = least(e.times + 1, 1000000),
      last_seen_at = now(),
      message = v_message,
      stack = coalesce(v_stack, e.stack),
      route = coalesce(v_route, e.route),
      app_build = coalesce(v_build, e.app_build),
      platform = v_platform
  where e.fingerprint = v_fingerprint;
  if found then
    return;
  end if;

  if (select count(*) from public.app_errors e where e.first_seen_at >= v_today) >= 50 then
    return;
  end if;

  insert into public.app_errors (fingerprint, message, stack, route, app_build, platform)
  values (v_fingerprint, v_message, v_stack, v_route, v_build, v_platform)
  on conflict (fingerprint) do update
    set times = least(public.app_errors.times + 1, 1000000),
        last_seen_at = now();
end;
$$;

revoke all on function public.record_app_error(text, text, text, text, text) from public, anon, authenticated;
grant execute on function public.record_app_error(text, text, text, text, text) to authenticated;

-- "Estado da recolha" (admins): the kinds of error, latest first.
create function public.app_errors_report(p_limit integer default 30)
returns table (
  message text,
  stack text,
  route text,
  app_build text,
  platform text,
  times integer,
  first_seen_at timestamptz,
  last_seen_at timestamptz
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform public.require_admin();

  return query
  select e.message, e.stack, e.route, e.app_build, e.platform, e.times,
         e.first_seen_at, e.last_seen_at
  from public.app_errors e
  order by e.last_seen_at desc, e.id desc
  limit least(greatest(coalesce(p_limit, 30), 1), 100);
end;
$$;

revoke all on function public.app_errors_report(integer) from public, anon, authenticated;
grant execute on function public.app_errors_report(integer) to authenticated;

-- Once a day: deletes the kinds not seen for 30 days, then keeps an admin
-- notice when new kinds appeared since the last one (at most a week back):
-- how many, how often they happened, and the most frequent one's message.
create function public.check_app_errors()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_since timestamptz;
  v_new integer;
  v_times integer;
  v_message text;
  v_deleted integer;
  v_notice bigint;
begin
  delete from public.app_errors e where e.last_seen_at < now() - interval '30 days';
  get diagnostics v_deleted = row_count;

  select greatest(max(n.created_at), now() - interval '7 days') into v_since
  from public.admin_notices n
  where n.kind = 'app_errors';
  v_since := coalesce(v_since, now() - interval '7 days');

  select count(*)::integer, coalesce(sum(e.times), 0)::integer,
         (array_agg(left(e.message, 120) order by e.times desc, e.id))[1]
  into v_new, v_times, v_message
  from public.app_errors e
  where e.first_seen_at > v_since;

  if v_new > 0 then
    v_notice := public.add_admin_notice('app_errors', jsonb_build_object(
      'errors', v_new, 'times', v_times, 'message', v_message));
  end if;

  return jsonb_build_object('new', v_new, 'deleted', v_deleted,
                            'noticed', v_notice is not null);
end;
$$;

revoke all on function public.check_app_errors() from public, anon, authenticated;

alter table public.admin_notices
  drop constraint admin_notices_kind_check,
  add constraint admin_notices_kind_check check (kind in (
    'collection_stopped', 'collection_resumed', 'github_token_refused',
    'github_token_expiring', 'listings_pruned', 'tax_tables',
    'database_growing', 'score_check', 'spelling_check', 'app_errors'));

select cron.schedule(
  'check-app-errors',
  '23 18 * * *',
  $job$ select public.check_app_errors() $job$
);
