-- Limits from the security scan (N.153): at most 10 devices per account,
-- and ad checks with a link of at most 2000 characters, 50 a day.
insert into auth.users (id, is_anonymous) values
  ('00000000-0000-0000-0000-0000000000a1', false),
  ('00000000-0000-0000-0000-0000000000b1', false);

-- A has 12 devices already, the oldest first; B has one.
insert into public.push_subscriptions (endpoint, user_id, p256dh, auth, created_at)
select 'https://fcm.googleapis.com/a' || lpad(n::text, 2, '0'),
       '00000000-0000-0000-0000-0000000000a1', 'k', 'a',
       now() - interval '1 day' * (20 - n)
from generate_series(1, 12) n;
insert into public.push_subscriptions (endpoint, user_id, p256dh, auth, created_at)
values ('https://fcm.googleapis.com/b', '00000000-0000-0000-0000-0000000000b1',
        'k', 'a', now() - interval '30 days');

set local role authenticated;
set local test.jwt = '{"is_anonymous": false}';
set local test.uid = '00000000-0000-0000-0000-0000000000a1';
select public.save_push_subscription('https://fcm.googleapis.com/new', 'k', 'a');
reset role;
do $$
begin
  assert (select count(*) from public.push_subscriptions
          where user_id = '00000000-0000-0000-0000-0000000000a1') = 10,
    'an account keeps 10 devices';
  assert exists (select from public.push_subscriptions
                 where endpoint = 'https://fcm.googleapis.com/new'), 'the new one stays';
  assert not exists (select from public.push_subscriptions
                     where endpoint in ('https://fcm.googleapis.com/a01',
                                        'https://fcm.googleapis.com/a02',
                                        'https://fcm.googleapis.com/a03')),
    'the oldest go';
  assert exists (select from public.push_subscriptions
                 where endpoint = 'https://fcm.googleapis.com/b'),
    'another account''s device is untouched';
end $$;

-- Ad checks: a padded link is refused, and the 51st check of the day.
insert into public.bike_value_requests
  (user_id, motorcycle_id, year, waited, answered_at, ad_url)
select '00000000-0000-0000-0000-0000000000a1',
       (select m.id from public.motorcycles m order by m.id limit 1),
       2019, false, now(), 'https://www.olx.pt/d/anuncio/x-IDHk3aB.html'
from generate_series(1, 50);

set local role authenticated;
set local test.uid = '00000000-0000-0000-0000-0000000000b1';
do $$
declare
  v_model uuid := (select m.id from public.motorcycles m order by m.id limit 1);
begin
  begin
    perform public.request_ad_check(
      'https://www.olx.pt/d/anuncio/' || repeat('x', 2000) || '-IDHk3aB.html',
      v_model, 2019);
    assert false, 'a padded link was kept';
  exception when sqlstate '22023' then
    assert sqlerrm = 'The ad link is too long', sqlerrm;
  end;
end $$;

set local test.uid = '00000000-0000-0000-0000-0000000000a1';
do $$
declare
  v_model uuid := (select m.id from public.motorcycles m order by m.id limit 1);
begin
  begin
    perform public.request_ad_check(
      'https://www.olx.pt/d/anuncio/y-IDHk3aC.html', v_model, 2019);
    assert false, 'a 51st ad check in a day';
  exception when sqlstate '53400' then
    assert sqlerrm = 'At most 50 ad checks a day', sqlerrm;
  end;
end $$;
