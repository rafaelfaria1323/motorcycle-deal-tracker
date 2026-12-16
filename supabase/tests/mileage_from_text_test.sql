-- Mileage read from the description when the ad's field is empty
-- (20261024200000_mileage_from_text.sql).
do $$
declare
  c record;
begin
  for c in
    select * from (values
      ('Mota com 12.000 km, revisões feitas.', 12000),
      (E'Vendo Honda cb650R E -clutch de setembro\n2025\nVermelha 2.750 km\n'
        'Preço 8.300\nAtenção só venda', 2750),
      ('Vendo Yamaha MT-07 de 2019. 15 mil kms. Pneus novos com 2000 km.', 15000),
      ('Quilometragem: 8500', 8500),
      -- Work done at some mileage is not the bike's mileage.
      ('Troquei a corrente com 15.000 km', null),
      ('Com 15.000 km troquei a corrente', null),
      ('Fiz o check-up com 8000 km', null),
      ('Fez os 1000 km na marca', null),
      ('Instalei o escape com 5000 km', null),
      ('Com 2000 km foi à revisão', null),
      ('Comprei com 3000 km e agora tem 9000 km', 9000),
      ('Tem 12.000 km e foi feita a revisão aos 10.000 km', 12000),
      ('A mota fez 12.000 km sem problemas', 12000),
      ('Kms: 12.345. Revisão feita aos 10.000 km', 12345),
      ('Única dona, 9 800 km, sempre na garagem', 9800),
      ('Tem 12000km. Fiz uma viagem de 300 km a Espanha.', 12000),
      ('12,5 mil km reais', 12500),
      ('Pneus com 2000 km. Revisão feita aos 10000 km.', null),
      ('Velocidade máxima 210 km/h', null),
      ('Faço 300 km por mês', null),
      ('Garantia de 2 anos ou 20000 km', null),
      ('Revisões a cada 10 000 km', null),
      ('Vendo por 12000 km ou 13000 km', null),
      ('Mota impecável', null),
      (null, null)
    ) t(description, km)
  loop
    assert public.mileage_in_text(c.description) is not distinct from c.km,
      format('%L: expected %s, got %s', c.description, c.km,
             public.mileage_in_text(c.description));
  end loop;
end $$;

insert into public.listings (source, source_listing_id, url, motorcycle_id, brand, model,
                             price, mileage, description)
select 'olx', v.sid, 'https://x/' || v.sid, m.id, m.brand, m.model, 7000, v.km, v.description
from public.motorcycles m,
     (values ('text', null::integer, 'Mota com 12.000 km.'),
             ('field', 5000, 'Mota com 12.000 km.'),
             ('later', null, null)) v(sid, km, description)
where m.slug = 'yamaha-mt-07';

do $$
begin
  assert (select mileage = 12000 and mileage_from_text
          from public.listings where source_listing_id = 'text'),
    'an empty field is filled from the text';
  assert (select mileage = 5000 and not mileage_from_text
          from public.listings where source_listing_id = 'field'),
    'the ad''s own field wins';
  assert (select mileage is null and not mileage_from_text
          from public.listings where source_listing_id = 'later'),
    'no text, no mileage';

  -- Standvirtual's listing page brings the description later.
  perform public.apply_listing_details('olx',
    '[{"source_listing_id": "later", "description": "Apenas 7 mil km."}]');
  assert (select mileage = 7000 and mileage_from_text
          from public.listings where source_listing_id = 'later'),
    'filled when the description arrives';

  update public.listings set description = 'Mota impecável.'
  where source_listing_id in ('text', 'field');
  assert (select mileage is null and not mileage_from_text
          from public.listings where source_listing_id = 'text'),
    'a mileage from the text follows the text';
  assert (select mileage = 5000 from public.listings where source_listing_id = 'field'),
    'the field''s mileage stays';
end $$;

-- A field written in thousands takes the description's mileage (N.235).
insert into public.listings (source, source_listing_id, url, motorcycle_id, brand, model,
                             price, mileage, description)
select 'olx', v.sid, 'https://x/' || v.sid, m.id, m.brand, m.model, 7000, v.km, v.description
from public.motorcycles m,
     (values ('thousands', 22, 'Honda com 22.000 km, 70kw de livrete.'),
             ('near', 22, 'Tem 22 500 km.'),
             ('other', 22, 'Tem 15.000 km.'),
             ('real', 800, 'Mota com 800 km, como nova.')) v(sid, km, description)
where m.slug = 'yamaha-mt-07';

do $$
declare
  n integer;
begin
  assert public.mileage_in_thousands(22, 22000);
  assert public.mileage_in_thousands(22, 22999);
  assert not public.mileage_in_thousands(22, 23000);
  assert not public.mileage_in_thousands(1000, 1000000);
  assert not public.mileage_in_thousands(0, 0);
  assert not public.mileage_in_thousands(22, null);

  assert (select mileage = 22000 and mileage_from_text
          from public.listings where source_listing_id = 'thousands'),
    'a field in thousands takes the text''s mileage';
  assert (select mileage = 22500 and mileage_from_text
          from public.listings where source_listing_id = 'near'),
    'any mileage in those thousands';
  assert (select mileage = 22 and not mileage_from_text
          from public.listings where source_listing_id = 'other'),
    'another number leaves the field';
  assert (select mileage = 800 and not mileage_from_text
          from public.listings where source_listing_id = 'real'),
    'an agreeing field stays the field';
  assert (select mileage_max_seen is null
          from public.listings where source_listing_id = 'thousands'),
    'the corrected value is not the field''s highest';

  -- The site sends the same 22 again: nothing to change.
  n := public.apply_listing_facts('olx',
    '[{"source_listing_id": "thousands", "mileage": 22}]');
  assert n = 0, format('the same field is not an edit, got %s', n);
  assert (select mileage = 22000 and mileage_from_text
          from public.listings where source_listing_id = 'thousands'),
    'still the text''s mileage';

  -- The seller fixes the field.
  n := public.apply_listing_facts('olx',
    '[{"source_listing_id": "thousands", "mileage": 22100}]');
  assert n = 1;
  assert (select mileage = 22100 and not mileage_from_text
          from public.listings where source_listing_id = 'thousands'),
    'a corrected field wins again';

  -- Stored before the rule: the migration's update corrects it.
  update public.listings set mileage = 22, mileage_from_text = false
  where source_listing_id = 'thousands';
  assert (select mileage = 22000 and mileage_from_text
          from public.listings where source_listing_id = 'thousands'),
    'rewriting the field corrects it';
end $$;
