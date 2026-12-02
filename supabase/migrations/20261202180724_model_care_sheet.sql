-- Each model's care sheet from its official owner's manual (N.163), so
-- "A minha mota" shows the owner their own bike's figures and the
-- maintenance guides use them instead of "see the manual": the engine
-- oil's grade and quantity (after draining, and with the filter changed),
-- the spark plug, the tyre pressures (rider alone, cold), the chain slack,
-- the coolant's quantity and change interval, the brake fluid and its
-- interval, the battery, and a link to the maker's own manual page.
--
-- Facts only: the figures were read by hand from the makers' Portuguese
-- manuals (Honda's hondamotopub.com, Yamaha's library.ymcapps.net) and the
-- app links to their pages, never a copy (Honda's terms forbid one).
-- Nothing fetches them: a new model's figures come with a new migration.
-- Null means unknown (a model an account added). Read by everyone with
-- the catalog.
alter table public.motorcycles
  add column oil_grade          text
    constraint motorcycles_oil_grade check (length(oil_grade) between 3 and 60),
  add column oil_litres         numeric(3, 2)
    constraint motorcycles_oil_litres check (oil_litres between 0.5 and 9),
  add column oil_filter_litres  numeric(3, 2)
    constraint motorcycles_oil_filter_litres
      check (oil_filter_litres between 0.5 and 9),
  add column spark_plug         text
    constraint motorcycles_spark_plug
      check (length(spark_plug) between 3 and 30),
  add column tyre_front_kpa     smallint
    constraint motorcycles_tyre_front_kpa
      check (tyre_front_kpa between 100 and 400),
  add column tyre_rear_kpa      smallint
    constraint motorcycles_tyre_rear_kpa
      check (tyre_rear_kpa between 100 and 400),
  add column chain_slack_min_mm smallint,
  add column chain_slack_max_mm smallint,
  add column coolant_litres     numeric(3, 2)
    constraint motorcycles_coolant_litres check (coolant_litres between 0.2 and 9),
  add column coolant_years      smallint
    constraint motorcycles_coolant_years check (coolant_years between 1 and 10),
  add column brake_fluid        text
    constraint motorcycles_brake_fluid check (brake_fluid ~ '^DOT [345](\.1)?$'),
  add column brake_fluid_years  smallint
    constraint motorcycles_brake_fluid_years
      check (brake_fluid_years between 1 and 10),
  add column battery            text
    constraint motorcycles_battery check (length(battery) between 3 and 30),
  add column manual_url         text
    constraint motorcycles_manual_url
      check (manual_url ~ '^https://(www\.hondamotopub\.com|library\.ymcapps\.net)/'),
  add constraint motorcycles_chain_slack
    check (chain_slack_min_mm between 5 and 80
           and chain_slack_max_mm between chain_slack_min_mm and 80);

comment on column public.motorcycles.oil_grade is
  'Engine oil from the owner''s manual, e.g. SAE 10W-40, JASO MA (N.163).';
comment on column public.motorcycles.oil_litres is
  'Engine oil to refill after draining, litres (N.163).';
comment on column public.motorcycles.oil_filter_litres is
  'Engine oil with the oil filter changed, litres; null without a filter (N.163).';
comment on column public.motorcycles.tyre_front_kpa is
  'Cold front tyre pressure, rider alone, kPa (N.163).';
comment on column public.motorcycles.chain_slack_min_mm is
  'Drive chain slack, the manual''s range with chain_slack_max_mm (N.163).';
comment on column public.motorcycles.coolant_litres is
  'Coolant capacity (radiator and lines), litres (N.163).';
comment on column public.motorcycles.manual_url is
  'The maker''s own page or PDF of the owner''s manual, linked, never copied (N.163).';

-- The catalog's models, from their latest Portuguese manuals (2026).
update public.motorcycles m
set oil_grade = v.oil_grade,
    oil_litres = v.oil_l,
    oil_filter_litres = v.oil_filter_l,
    spark_plug = v.plug,
    tyre_front_kpa = v.front_kpa,
    tyre_rear_kpa = v.rear_kpa,
    chain_slack_min_mm = v.slack_min,
    chain_slack_max_mm = v.slack_max,
    coolant_litres = v.coolant_l,
    coolant_years = v.coolant_years,
    brake_fluid = 'DOT 4',
    brake_fluid_years = 2,
    battery = v.battery,
    manual_url = v.manual
from (values
  ('honda-cb125r', 'SAE 10W-30, JASO MA', 1.40, null::numeric, 'NGK MR9C-9N',
   200, 225, 55, 60, 0.50, 3, 'YTZ6V',
   'https://www.hondamotopub.com/om/HMEPt/CBF125NA%20(CB125R)/2025'),
  ('honda-cb300r', 'SAE 10W-30, JASO MA', 1.40, 1.50, 'NGK SIMR8A9',
   200, 225, 50, 55, 0.79, 3, 'YTZ8V',
   'https://www.hondamotopub.com/om/HMEPt/CBF300NA/2022'),
  ('honda-cbr500r', 'SAE 10W-30, JASO MA', 2.50, 2.70, 'NGK CPR8EA-9',
   250, 290, 25, 35, 1.32, 3, 'YTZ8V',
   'https://www.hondamotopub.com/om/HMEPt/CBR500RA/2026'),
  ('honda-cb750-hornet', 'SAE 10W-30, JASO MA', 3.30, 3.50, 'NGK SILMAR8A9S',
   250, 290, 25, 35, 1.53, 3, 'YTZ10S',
   'https://www.hondamotopub.com/om/HMEPt/CB750A/2025'),
  ('honda-cb650r', 'SAE 10W-30, JASO MA', 2.30, 2.60, 'NGK IMR9E-9HES',
   250, 290, 43, 48, 2.50, 3, 'YTZ10S',
   'https://www.hondamotopub.com/om/HMEPt/CB650R/2024'),
  ('honda-cbr650r', 'SAE 10W-30, JASO MA', 2.30, 2.60, 'NGK IMR9E-9HES',
   250, 290, 43, 48, 2.50, 3, 'YTZ10S',
   'https://www.hondamotopub.com/om/HMEPt/CBR650R/2024'),
  ('honda-cbr600rr', 'SAE 10W-30, JASO MA', 2.60, 2.70, 'NGK SILMAR9C9',
   250, 290, 30, 40, 2.76, 3, 'YTZ10S',
   'https://www.hondamotopub.com/om/HMEPt/CBR600R3/2024'),
  ('yamaha-mt-07', 'SAE 10W-40, API SG, JASO MA', 2.30, 2.60, 'NGK LMAR8A-9',
   225, 250, 51, 56, 1.60, 3, 'YTZ10S',
   'https://library.ymcapps.net/library/om/contents/pdf/10/D49-F819D-P0_06.pdf'),
  ('yamaha-tracer-7', 'SAE 10W-40, API SG, JASO MA', 2.30, 2.60, 'NGK LMAR8A-9',
   225, 250, 30, 35, 1.60, 3, 'YTZ7S',
   'https://library.ymcapps.net/library/om/contents/pdf/10/B5T-F819D-P1_06.pdf'),
  ('yamaha-r7', 'SAE 10W-40, API SG, JASO MA', 2.30, 2.60, 'NGK LMAR8A-9',
   250, 290, 45, 50, 1.60, 3, 'YTZ7S',
   'https://library.ymcapps.net/library/om/contents/pdf/10/BVA-F8199-P0_06.pdf'),
  ('yamaha-r1', 'SAE 10W-40, API SG, JASO MA', 3.90, 4.10, 'NGK LMAR9E-J',
   250, 290, 25, 35, 2.25, 3, 'YTZ7S',
   'https://library.ymcapps.net/library/om/contents/pdf/10/B3L-F8199-P0_06.pdf'),
  ('yamaha-r3', 'SAE 10W-40, API SG, JASO MA', 2.00, 2.30, 'NGK LMAR8A-9',
   200, 250, 35, 45, 0.81, 3, 'GTZ8V',
   'https://library.ymcapps.net/library/om/contents/pdf/10/B2X-F819D-P0_06.pdf'),
  ('yamaha-r9', 'SAE 10W-40, API SG, JASO MA', 2.80, 3.20, 'NGK LMAR9A-9',
   250, 250, 35, 40, 1.78, 3, 'YTZ10S',
   'https://library.ymcapps.net/library/om/contents/pdf/10/BKN-F8199-P0_06.pdf')
) v(slug, oil_grade, oil_l, oil_filter_l, plug, front_kpa, rear_kpa,
    slack_min, slack_max, coolant_l, coolant_years, battery, manual)
where m.slug = v.slug;
