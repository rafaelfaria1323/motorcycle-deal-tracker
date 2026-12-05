-- Notification types (20261205132159_notification_preferences.sql, N.207):
-- an account turns kinds off for itself only, and only known kinds.
insert into auth.users (id, is_anonymous) values
  ('00000000-0000-0000-0000-0000000007a1', false),
  ('00000000-0000-0000-0000-0000000007a2', false),
  ('00000000-0000-0000-0000-0000000007a3', true);

-- Only the kinds the collector sends can be turned off.
do $$
begin
  begin
    insert into public.notification_preferences (user_id, muted)
    values ('00000000-0000-0000-0000-0000000007a1', '{test}');
    assert false, 'an unknown kind is refused';
  exception when check_violation then null;
  end;
end $$;

-- The owner writes its own row (the id defaults to the account).
set local role authenticated;
set local test.uid = '00000000-0000-0000-0000-0000000007a1';
set local test.jwt = '{"is_anonymous": false}';
insert into public.notification_preferences (muted)
values ('{price_increase,weekly_summary}');
-- Another account neither reads nor changes it.
set local test.uid = '00000000-0000-0000-0000-0000000007a2';
update public.notification_preferences set muted = '{}'
where user_id = '00000000-0000-0000-0000-0000000007a1';
do $$
begin
  assert not exists (select 1 from public.notification_preferences),
    'another account reads no row';
end $$;
reset role;

do $$
begin
  assert (select muted from public.notification_preferences
          where user_id = '00000000-0000-0000-0000-0000000007a1')
         = '{price_increase,weekly_summary}',
    'the owner''s choice is kept';
end $$;

-- An anonymous session keeps none.
set local role authenticated;
set local test.uid = '00000000-0000-0000-0000-0000000007a3';
set local test.jwt = '{"is_anonymous": true}';
do $$
begin
  begin
    insert into public.notification_preferences (muted) values ('{recall}');
    assert false, 'an anonymous session is refused';
  exception when insufficient_privilege then null;
  end;
end $$;
reset role;
