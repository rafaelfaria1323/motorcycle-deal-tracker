-- The service log (20261205140238_owned_bike_services.sql, N.208): the
-- owner alone logs jobs, only on its own bikes and only known jobs, and
-- no phone number is kept.
insert into auth.users (id, is_anonymous) values
  ('00000000-0000-0000-0000-0000000008a1', false),
  ('00000000-0000-0000-0000-0000000008a2', false),
  ('00000000-0000-0000-0000-0000000008a3', true);

insert into public.owned_bikes (id, user_id, motorcycle_id, year, bought_on)
select '00000000-0000-0000-0000-00000000b8a1', '00000000-0000-0000-0000-0000000008a1',
       m.id, 2021, '2026-01-01'
from public.motorcycles m where m.slug = 'yamaha-mt-07';
insert into public.owned_bikes (id, user_id, motorcycle_id, year, bought_on)
select '00000000-0000-0000-0000-00000000b8a2', '00000000-0000-0000-0000-0000000008a2',
       m.id, 2021, '2026-01-01'
from public.motorcycles m where m.slug = 'yamaha-mt-07';

-- Only the app's jobs.
do $$
begin
  begin
    insert into public.owned_bike_services (bike_id, user_id, job, done_on)
    values ('00000000-0000-0000-0000-00000000b8a1',
            '00000000-0000-0000-0000-0000000008a1', 'wash', '2026-06-01');
    assert false, 'an unknown job is refused';
  exception when check_violation then null;
  end;
end $$;

-- The owner logs a service on its bike (the account by default).
set local role authenticated;
set local test.uid = '00000000-0000-0000-0000-0000000008a1';
set local test.jwt = '{"is_anonymous": false}';
insert into public.owned_bike_services (bike_id, job, done_on, km, cost, workshop, note)
values ('00000000-0000-0000-0000-00000000b8a1', 'service', '2026-06-01', 14200, 180,
        'Oficina Silva 912 345 678', '  ');

-- Not on someone else's bike.
do $$
begin
  begin
    insert into public.owned_bike_services (bike_id, job, done_on)
    values ('00000000-0000-0000-0000-00000000b8a2', 'chain', '2026-06-01');
    assert false, 'a job on another account''s bike is refused';
  exception when insufficient_privilege then null;
  end;
end $$;

-- Another account neither reads, changes nor deletes it.
set local test.uid = '00000000-0000-0000-0000-0000000008a2';
update public.owned_bike_services set cost = 1 where job = 'service';
delete from public.owned_bike_services where job = 'service';
do $$
begin
  assert not exists (select 1 from public.owned_bike_services),
    'another account reads no row';
end $$;

-- An anonymous session logs nothing.
set local test.uid = '00000000-0000-0000-0000-0000000008a3';
set local test.jwt = '{"is_anonymous": true}';
do $$
begin
  begin
    insert into public.owned_bike_services (bike_id, job, done_on)
    values ('00000000-0000-0000-0000-00000000b8a1', 'tyres', '2026-06-01');
    assert false, 'an anonymous session is refused';
  exception when insufficient_privilege then null;
  end;
end $$;
reset role;

do $$
declare
  v public.owned_bike_services;
begin
  select * into v from public.owned_bike_services;
  assert v.cost = 180 and v.km = 14200, 'kept as typed';
  assert v.workshop not like '%912%', 'no phone number in the workshop';
  assert v.workshop like 'Oficina Silva%', 'the workshop''s name kept';
  assert v.note is null, 'a blank note is none';
end $$;

-- A bike removed takes its log with it.
delete from public.owned_bikes where id = '00000000-0000-0000-0000-00000000b8a1';
do $$
begin
  assert not exists (select 1 from public.owned_bike_services), 'the log goes with the bike';
end $$;
