-- A bike of 35 kW or less is never an A2 version (N.158): the text's
-- a2_limited / a2_unlocked are dropped for a model of 35 kW or less or,
-- power unknown, of 350 cc or less; read again when the model's power
-- arrives or the ad's model changes.
insert into public.motorcycles
  (brand, model, slug, min_year, olx_search, standvirtual_search,
   power_kw, engine_cc_min, engine_cc_max)
values
  ('Honda', 'ADV 350 Test', 'honda-adv-350-test', 2022, 'https://www.olx.pt/carros-motos-e-barcos/motociclos-scooters/q-adv/', 'https://www.standvirtual.com/motos/q-adv', 21.3, 297, 363),
  ('Honda', 'Fast Test', 'honda-fast-test', 2022, 'https://www.olx.pt/carros-motos-e-barcos/motociclos-scooters/q-fast/', 'https://www.standvirtual.com/motos/q-fast', 70.0, 600, 700),
  ('Honda', 'PCX Test', 'honda-pcx-test', 2022, 'https://www.olx.pt/carros-motos-e-barcos/motociclos-scooters/q-pcx/', 'https://www.standvirtual.com/motos/q-pcx', null, 113, 138),
  ('Honda', 'Forza 350 Test', 'honda-forza-350-test', 2022, 'https://www.olx.pt/carros-motos-e-barcos/motociclos-scooters/q-forza/', 'https://www.standvirtual.com/motos/q-forza', null, 315, 385),
  ('Kawasaki', 'ZX-4R Test', 'kawasaki-zx-4r-test', 2022, 'https://www.olx.pt/carros-motos-e-barcos/motociclos-scooters/q-zx/', 'https://www.standvirtual.com/motos/q-zx', null, 360, 440);

insert into public.listings (source, source_listing_id, url, brand, model, description, motorcycle_id)
select 'olx', s.slug, 'https://www.olx.pt/d/anuncio/' || s.slug || '-IDa1.html', 'Honda', s.slug,
       s.text, (select id from public.motorcycles m where m.slug = s.slug)
from (values
  ('honda-adv-350-test', 'Mota limitada, impecável.'),
  ('honda-fast-test', 'Mota limitada, impecável.'),
  ('honda-pcx-test', 'Deslimitada na marca.'),
  ('honda-forza-350-test', 'Mota limitada, impecável, sempre na garagem, revisões em dia na marca e documentos em ordem.'),
  ('kawasaki-zx-4r-test', 'Mota limitada, impecável.')) s(slug, text);

do $$
declare
  signals text[];
begin
  select text_signals into signals from public.listings where source_listing_id = 'honda-adv-350-test';
  assert not signals && array['a2_limited', 'a2_unlocked'], '21 kW: no A2 version';
  select text_signals into signals from public.listings where source_listing_id = 'honda-fast-test';
  assert 'a2_limited' = any(signals), '70 kW: the A2 version stays';
  select text_signals into signals from public.listings where source_listing_id = 'honda-pcx-test';
  assert not 'a2_unlocked' = any(signals), '125 cc, power unknown: nothing to unlock';
  select text_signals into signals from public.listings where source_listing_id = 'honda-forza-350-test';
  assert not 'a2_limited' = any(signals), 'a "350" (315-385 cc), power unknown: no A2 version';
  select text_signals into signals from public.listings where source_listing_id = 'kawasaki-zx-4r-test';
  assert 'a2_limited' = any(signals), 'a "400" (360-440 cc), power unknown: may be an A2 version';

  -- Its power arrives (the weekly specifications): read again.
  update public.motorcycles set power_kw = 30 where slug = 'kawasaki-zx-4r-test';
  select text_signals into signals from public.listings where source_listing_id = 'kawasaki-zx-4r-test';
  assert not 'a2_limited' = any(signals), '30 kW once known: no A2 version';

  -- The ad moves to a model that can be limited: read again.
  update public.listings
  set motorcycle_id = (select id from public.motorcycles where slug = 'honda-fast-test')
  where source_listing_id = 'honda-adv-350-test';
  select text_signals into signals from public.listings where source_listing_id = 'honda-adv-350-test';
  assert 'a2_limited' = any(signals), 'another model: read again';

  -- The description check still audits the text's own reading.
  select a.signals into signals
  from public.text_audit_sample(now() - interval '1 day', 100) a
  join public.listings l on l.id = a.id
  where l.source_listing_id = 'honda-forza-350-test';
  assert 'a2_limited' = any(signals), 'the audit sees the text''s A2 reading';

  -- Unmatched (no model): the text decides, as before.
  update public.listings set motorcycle_id = null where source_listing_id = 'honda-pcx-test';
  select text_signals into signals from public.listings where source_listing_id = 'honda-pcx-test';
  assert 'a2_unlocked' = any(signals), 'no model: the text alone';
end $$;
