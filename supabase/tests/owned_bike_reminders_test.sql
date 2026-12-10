-- Reminders for the accounts' own bikes (N.230): maintenance jobs due or
-- in their last tenth (the app's maintenanceSoon), the registration's
-- deadline, each pushed once and outside quiet hours.
insert into auth.users (id, is_anonymous) values
  ('00000000-0000-0000-0000-0000000000d1', false),
  ('00000000-0000-0000-0000-0000000000d2', false);

update public.motorcycles
set engine_cc_min = 689, engine_cc_max = 689,
    service_interval_km = 10000, valve_check_km = 40000
where slug = 'yamaha-mt-07';

insert into public.owned_bikes (id, user_id, motorcycle_id, year, mileage_at_purchase,
                                bought_on, odometer_km, odometer_read_on)
select v.id::uuid, v.owner::uuid, m.id, 2020, v.km, v.bought::date, v.odo, v.read_on::date
from (values
  -- Read today at 9 600 km: the service (10 000) and the tyres near.
  ('00000000-0000-0000-0000-00000000b1d1', '00000000-0000-0000-0000-0000000000d1',
   'yamaha-mt-07', 9500, '2026-02-01', 9600, '2027-01-15'),
  -- Bought on 20 November: the registration is due by 19 January.
  ('00000000-0000-0000-0000-00000000b1d2', '00000000-0000-0000-0000-0000000000d2',
   'yamaha-mt-07', 2000, '2026-11-20', null, null),
  -- Bought on 1 October: the registration's days are over.
  ('00000000-0000-0000-0000-00000000b1d3', '00000000-0000-0000-0000-0000000000d2',
   'yamaha-r7', 2000, '2026-10-01', null, null)
) v(id, owner, slug, km, bought, odo, read_on)
join public.motorcycles m on m.slug = v.slug;

do $$
declare
  d1 constant uuid := '00000000-0000-0000-0000-0000000000d1';
  b1 constant uuid := '00000000-0000-0000-0000-00000000b1d1';
  b2 constant uuid := '00000000-0000-0000-0000-00000000b1d2';
  -- 15 January, noon in Lisbon.
  v_at constant timestamptz := '2027-01-15 12:00+00';
  v_jobs text[];
  r record;
begin
  -- Sports bikes, as the app's isSportBike.
  assert public.is_sport_bike('Yamaha', 'R7') and public.is_sport_bike('BMW', 'S 1000 RR')
         and public.is_sport_bike('MV Agusta', 'F3 800')
         and public.is_sport_bike('Kawasaki', 'ZX-6R'), 'sports bikes';
  assert not public.is_sport_bike('BMW', 'R 1250 GS') and not public.is_sport_bike('Honda', 'CB650R')
         and not public.is_sport_bike('Unknown', 'R1'), 'not sports bikes';

  -- The intervals by engine size; the maker's figures win.
  select every_km into r from public.maintenance_intervals(300, false, null, null) where job = 'service';
  assert r.every_km = 6000, 'a small bike is serviced every 6 000 km';
  select every_km into r from public.maintenance_intervals(null, false, null, null) where job = 'service';
  assert r.every_km = 10000, 'unknown engine: the middle table';
  select every_km into r from public.maintenance_intervals(1000, true, null, null) where job = 'tyres';
  assert r.every_km = 6400, 'a large sports bike''s tyres: 8 000 x 0.8';
  select every_km into r from public.maintenance_intervals(689, false, null, 40000) where job = 'valve_check';
  assert r.every_km = 40000, 'the maker''s valve interval';

  -- The service and the tyres are near (400 km left of 10 000).
  select array_agg(job order by job) into v_jobs
  from public.owned_bike_jobs_due(v_at) where bike_id = b1;
  assert v_jobs = array['service', 'tyres'], format('service and tyres near, got %s', v_jobs);
  select * into r from public.owned_bike_jobs_due(v_at) where bike_id = b1 and job = 'service';
  assert r.at_km = 10000 and r.in_km = 400 and r.by_day = '2027-02-01' and r.in_days = 17,
    format('the service''s km and day, got %s', r);

  -- Pending: the two jobs of the first bike, the registration's week of the second.
  select array_agg(reminder order by reminder) into v_jobs
  from public.pending_bike_reminders(v_at);
  assert v_jobs = array['registration:week', 'service:10000:2027-02-01',
                        'tyres:10000:2031-02-01'],
    format('pending reminders, got %s', v_jobs);
  select * into r from public.pending_bike_reminders(v_at) where bike_id = b2;
  assert r.deadline = '2027-01-19' and r.in_days = 4, format('the registration, got %s', r);

  -- Marked once: not pending again.
  assert public.mark_bike_reminded(b1, array['service:10000:2027-02-01', 'tyres:10000:2031-02-01']) = 2,
    'two marked';
  assert public.mark_bike_reminded(b1, array['service:10000:2027-02-01']) = 0, 'already marked';
  assert public.mark_bike_reminded('00000000-0000-0000-0000-000000000000', array['x']) = 0,
    'no such bike';
  assert not exists (select 1 from public.pending_bike_reminders(v_at) where bike_id = b1),
    'reminded once';

  -- The service logged: its next time is a year and 10 000 km away.
  insert into public.owned_bike_services (bike_id, user_id, job, done_on, km)
  values (b1, d1, 'service', '2027-01-10', 9550);
  assert not exists (select 1 from public.owned_bike_jobs_due(v_at)
                     where bike_id = b1 and job = 'service'), 'the logged service';

  -- On the deadline, again; ticked, never.
  perform public.mark_bike_reminded(b2, array['registration:week']);
  assert not exists (select 1 from public.pending_bike_reminders(v_at) where bike_id = b2),
    'the week''s reminder once';
  select * into r from public.pending_bike_reminders('2027-01-19 12:00+00') where bike_id = b2;
  assert r.reminder = 'registration:day' and r.in_days = 0, format('on the day, got %s', r);
  update public.owned_bikes set handover_done = array['registered'] where id = b2;
  assert not exists (select 1 from public.pending_bike_reminders('2027-01-19 12:00+00')
                     where bike_id = b2), 'registered';

  -- In quiet hours (23:00 Lisbon by default), nothing.
  assert not exists (select 1 from public.pending_bike_reminders('2027-01-19 23:30+00')),
    'quiet hours';

  -- The new kind can be turned off.
  insert into public.notification_preferences (user_id, muted) values (d1, array['bike_reminder']);
end $$;

-- A due day past the month's end carries on, as Dart's DateTime does in
-- the app's card: bought on 29 February 2024, the brake fluid (24 months)
-- is due on 1 March 2026, not 28 February.
insert into public.owned_bikes (id, user_id, motorcycle_id, year, mileage_at_purchase, bought_on)
select '00000000-0000-0000-0000-00000000b1d4', '00000000-0000-0000-0000-0000000000d1',
       m.id, 2020, 1000, '2024-02-29'
from public.motorcycles m where m.slug = 'yamaha-mt-07';

do $$
declare
  r record;
begin
  select * into r from public.owned_bike_jobs_due('2026-02-25 12:00+00')
  where bike_id = '00000000-0000-0000-0000-00000000b1d4' and job = 'brake_fluid';
  assert r.by_day = '2026-03-01' and r.in_days = 4,
    format('29 February + 24 months is 1 March, got %s', r);
end $$;
