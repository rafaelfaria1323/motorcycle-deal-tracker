-- "Depois da compra" (20261207135017_owned_bike_handover.sql, N.213): an
-- owned bike keeps the keys of the points done, none at first, and the
-- owner alone writes them.
insert into auth.users (id, is_anonymous) values
  ('00000000-0000-0000-0000-0000000213a1', false),
  ('00000000-0000-0000-0000-0000000213a2', false);

insert into public.owned_bikes (id, user_id, motorcycle_id, year, bought_on)
select '00000000-0000-0000-0000-0000000213b1', '00000000-0000-0000-0000-0000000213a1',
       m.id, 2021, '2026-12-01'
from public.motorcycles m where m.slug = 'yamaha-mt-07';

do $$
begin
  assert (select handover_done = '{}' from public.owned_bikes
          where id = '00000000-0000-0000-0000-0000000213b1'),
    'nothing done at first';
  begin
    update public.owned_bikes set handover_done = '{"Insurance"}'
    where id = '00000000-0000-0000-0000-0000000213b1';
    assert false, 'a key that is not lower case is refused';
  exception when check_violation then null;
  end;
  begin
    update public.owned_bikes set handover_done = '{"a,b"}'
    where id = '00000000-0000-0000-0000-0000000213b1';
    assert false, 'a comma inside a key is refused';
  exception when check_violation then null;
  end;
  begin
    update public.owned_bikes
    set handover_done = array(select 'k' || chr(96 + g) from generate_series(1, 21) g)
    where id = '00000000-0000-0000-0000-0000000213b1';
    assert false, 'more than 20 keys are refused';
  exception when check_violation then null;
  end;
end $$;

-- The owner ticks; another account changes nothing.
set local role authenticated;
set local test.uid = '00000000-0000-0000-0000-0000000213a2';
set local test.jwt = '{"is_anonymous": false}';
update public.owned_bikes set handover_done = '{"insurance"}'
where id = '00000000-0000-0000-0000-0000000213b1';
set local test.uid = '00000000-0000-0000-0000-0000000213a1';
update public.owned_bikes set handover_done = '{"insurance","sale_note"}'
where id = '00000000-0000-0000-0000-0000000213b1';
reset role;

do $$
begin
  assert (select handover_done from public.owned_bikes
          where id = '00000000-0000-0000-0000-0000000213b1') = '{"insurance","sale_note"}',
    'the owner''s ticks are kept, the other account''s are not';
end $$;
