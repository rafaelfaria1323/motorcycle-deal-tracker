-- Each catalog model's care sheet from its owner's manual (N.163): filled,
-- checked on the way in, and readable by app users.

do $$
declare
  r record;
begin
  select * into r from public.motorcycles where slug = 'yamaha-mt-07';
  assert r.oil_grade = 'SAE 10W-40, API SG, JASO MA', 'MT-07 oil grade';
  assert r.oil_litres = 2.30 and r.oil_filter_litres = 2.60, 'MT-07 oil quantities';
  assert r.spark_plug = 'NGK LMAR8A-9', 'MT-07 spark plug';
  assert r.tyre_front_kpa = 225 and r.tyre_rear_kpa = 250, 'MT-07 pressures';
  assert r.chain_slack_min_mm = 51 and r.chain_slack_max_mm = 56, 'MT-07 slack';
  assert r.brake_fluid = 'DOT 4' and r.brake_fluid_years = 2, 'MT-07 brake fluid';
  assert r.manual_url like 'https://library.ymcapps.net/%_06.pdf', 'MT-07 manual (Portuguese)';

  select * into r from public.motorcycles where slug = 'honda-cb125r';
  assert r.oil_filter_litres is null, 'the CB125R has no oil filter to change';
  assert r.manual_url like 'https://www.hondamotopub.com/om/HMEPt/%', 'CB125R manual (Portuguese)';

  assert not exists (
    select 1 from public.motorcycles
    where slug in ('yamaha-mt-07', 'yamaha-r7', 'yamaha-tracer-7', 'yamaha-r1',
                   'yamaha-r3', 'yamaha-r9', 'honda-cb125r', 'honda-cb300r',
                   'honda-cbr500r', 'honda-cb750-hornet', 'honda-cb650r',
                   'honda-cbr650r', 'honda-cbr600rr')
      and (oil_grade is null or oil_litres is null or spark_plug is null
           or tyre_front_kpa is null or tyre_rear_kpa is null
           or chain_slack_min_mm is null or coolant_litres is null
           or battery is null or manual_url is null)
  ), 'every catalog model has its care sheet';
end $$;

-- A bad figure, or a manual from another site, is refused.
do $$
begin
  begin
    update public.motorcycles set chain_slack_min_mm = 40, chain_slack_max_mm = 30
    where slug = 'yamaha-r7';
    assert false, 'a slack range upside down was accepted';
  exception when check_violation then null;
  end;
  begin
    update public.motorcycles set tyre_rear_kpa = 29 where slug = 'yamaha-r7';
    assert false, 'a pressure in psi-like units was accepted';
  exception when check_violation then null;
  end;
  begin
    update public.motorcycles set manual_url = 'https://example.com/r7.pdf'
    where slug = 'yamaha-r7';
    assert false, 'a manual from another site was accepted';
  exception when check_violation then null;
  end;
  begin
    update public.motorcycles set brake_fluid = 'DOT4' where slug = 'yamaha-r7';
    assert false, 'a malformed brake fluid was accepted';
  exception when check_violation then null;
  end;
end $$;

-- The app reads them with the catalog.
set local role authenticated;
do $$
begin
  assert (select spark_plug from public.motorcycles where slug = 'honda-cb650r')
    = 'NGK IMR9E-9HES', 'app users read the care sheet';
end $$;
reset role;
