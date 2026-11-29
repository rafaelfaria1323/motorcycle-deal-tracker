-- At most 10 devices per account (N.153, security scan F5). Nothing limited
-- how many push subscriptions one account saved, and the collector read
-- them all in one request, which the API cuts at 1000 rows without saying
-- so: one account saving thousands of made-up endpoints pushed everyone
-- else's devices out of that read, and their alerts were marked sent
-- without ever reaching them. Now saving a device keeps only the
-- account's 10 newest (an older device is forgotten, as a gone one is),
-- and the collector reads the devices page by page.
create or replace function public.save_push_subscription(p_endpoint text, p_p256dh text, p_auth text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  android boolean := p_endpoint ~ '^fcm:[A-Za-z0-9_:.-]{20,}$';
begin
  perform public.require_account();

  if not android
     and (not public.push_endpoint_allowed(p_endpoint)
          or nullif(btrim(p_p256dh), '') is null
          or nullif(btrim(p_auth), '') is null) then
    raise exception 'Invalid push subscription' using errcode = '22023';
  end if;

  insert into public.push_subscriptions (endpoint, user_id, p256dh, auth)
  values (p_endpoint, auth.uid(),
          case when android then '' else btrim(p_p256dh) end,
          case when android then '' else btrim(p_auth) end)
  on conflict (endpoint) do update
  set user_id = excluded.user_id,
      p256dh = excluded.p256dh,
      auth = excluded.auth,
      created_at = now();

  -- This device and the account's 9 newest others stay.
  delete from public.push_subscriptions p
  where p.user_id = auth.uid()
    and p.endpoint in (
      select s.endpoint from public.push_subscriptions s
      where s.user_id = auth.uid() and s.endpoint <> p_endpoint
      order by s.created_at desc, s.endpoint
      offset 9);
end;
$$;

-- The accounts that already have more keep their 10 newest.
delete from public.push_subscriptions p
where p.endpoint in (
  select s.endpoint
  from (select endpoint,
               row_number() over (partition by user_id
                                  order by created_at desc, endpoint) as n
        from public.push_subscriptions) s
  where s.n > 10);
