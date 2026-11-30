-- The pure scoring functions, with literal values: price, year and mileage
-- scores, the deal-score combiner, the age/mileage adjustment, duplicate
-- similarity and the risk signals.
do $$
declare
  this_year int := extract(year from current_date)::int;
  r record;
begin
  -- price_score: 50 at the market price, 5 points per percent, 0..100.
  assert public.price_score(10000, 10000) = 50, 'at the market price';
  assert public.price_score(9500, 10000) = 75, '5 % below';
  assert public.price_score(10500, 10000) = 25, '5 % above';
  assert public.price_score(9000, 10000) = 100, '10 % below is the top';
  -- The views use 2.5 points per percent: the top at 20 % below.
  assert public.price_score(9000, 10000, 2.5) = 75, '10 % below at 2.5 points';
  assert public.price_score(8000, 10000, 2.5) = 100, '20 % below is the top';
  assert public.price_score(5000, 10000) = 100, 'clamped at 100';
  assert public.price_score(12000, 10000) = 0, 'clamped at 0';
  assert public.price_score(null, 10000) is null, 'no price';
  assert public.price_score(9000, null) is null, 'no market price';
  assert public.price_score(9000, 0) is null, 'market price 0';

  -- year_score: 10 points a year below the reference.
  assert public.year_score(2026, 2026) = 100, 'this year';
  assert public.year_score(2020, 2026) = 40, 'six years old';
  assert public.year_score(2027, 2026) = 100, 'next year clamped';
  assert public.year_score(2010, 2026) = 0, 'old clamped';
  assert public.year_score(null, 2026) is null, 'no year';
  assert public.year_score(this_year) = 100, 'the reference defaults to this year';

  -- age_score: the same 10 points a year, counted in days from mid-year
  -- registration, so 1 January changes nothing.
  assert public.age_score(2026, 10, 2026.25) = 100, 'not yet half a year';
  assert public.age_score(2020, 10, 2026.5) = 40, 'six years old';
  assert public.age_score(2025, 10, 2026.0) = 95, 'eighteen months';
  assert public.age_score(2024, 10, 2025.999) = public.age_score(2024, 10, 2026.001),
    'no jump on 1 January';
  assert public.age_score(2027, 10, 2026.5) = 100, 'next year clamped';
  assert public.age_score(2010, 10, 2026.5) = 0, 'old clamped';
  assert public.age_score(null) is null, 'no year';

  -- mileage_score: linear from 100 at 0 km to 0 at 20 000 km.
  assert public.mileage_score(0) = 100, 'new';
  assert public.mileage_score(5000) = 75, '5 000 km';
  assert public.mileage_score(25000) = 0, 'clamped at 0';
  assert public.mileage_score(-1) is null, 'negative mileage';
  assert public.mileage_score(null) is null, 'no mileage';
  assert public.mileage_score(1000, 0) is null, 'no scale';

  -- combine_deal_score: weighted average of the slices with data.
  select * into r from public.combine_deal_score(80, 50, 100, 20);
  -- price 80*35, year/mileage (0.7*50 + 0.3*100 = 65)*20, risk (100-20)*10
  assert r.deal_score = 75, format('three slices, got %s', r.deal_score);
  assert (r.breakdown ->> 'slices_used')::int = 3, 'three slices used';
  assert (r.breakdown -> 'scores' ->> 'year_mileage')::numeric = 65, 'year/mileage blend';
  assert (r.breakdown -> 'scores' ->> 'risk')::numeric = 80, 'risk is inverted';
  assert (r.breakdown ->> 'slices_total')::int = 4, 'four slices exist';
  assert not (r.breakdown -> 'scores') ? 'seller', 'no dealer score, no seller slice';
  assert (r.breakdown ->> 'equipment_bonus')::int = 0, 'no extras, no bonus';
  -- N.126: the year/mileage slice's parts, for the page's calculation.
  assert (r.breakdown ->> 'mileage_score')::int = 50
         and (r.breakdown ->> 'year_score')::int = 100
         and (r.breakdown ->> 'mileage_share')::numeric = 0.7,
    'the mileage and year parts and the mileage share are kept';

  -- Valued extras add 1 point each, at most 3, after the average.
  select * into r from public.combine_deal_score(80, 50, 100, 20, 2);
  assert r.deal_score = 77, format('two extras, got %s', r.deal_score);
  select * into r from public.combine_deal_score(80, 50, 100, 20, 9);
  assert r.deal_score = 78, format('at most 3 points, got %s', r.deal_score);
  assert (r.breakdown ->> 'equipment_bonus')::int = 3, 'the bonus is noted';
  -- An extra never lowers a good score (as a slice it did: 90 -> 87).
  select * into r from public.combine_deal_score(100, 85, 30, 0);
  assert r.deal_score = 90, format('without extras, got %s', r.deal_score);
  select * into r from public.combine_deal_score(100, 85, 30, 0, 1);
  assert r.deal_score = 91, format('one extra raises it, got %s', r.deal_score);
  select * into r from public.combine_deal_score(100, 100, 100, 0, 5);
  assert r.deal_score = 100, 'never above 100';

  -- Only the extras worth money count; small or cosmetic ones don't.
  assert public.valued_extras(array['led_indicators', 'quickshifter', 'phone_mount',
                                    'exhaust', 'tail_tidy'])
         = array['exhaust', 'quickshifter'], 'valued extras';
  assert public.valued_extras(array['mirrors', 'levers']) = '{}'::text[], 'none valued';
  assert public.valued_extras('{}') = '{}'::text[], 'no extras';

  -- The seller slice (a dealer's score) weighs 10.
  select * into r from public.combine_deal_score(80, 50, 100, 20, 0, 100);
  -- (80*35 + 65*20 + 80*10 + 100*10) / 75 = 78.7
  assert r.deal_score = 79, format('a clean dealer, got %s', r.deal_score);
  assert (r.breakdown -> 'scores' ->> 'seller')::numeric = 100, 'seller score kept';
  assert (r.breakdown ->> 'slices_used')::int = 4, 'four slices used';
  select * into r from public.combine_deal_score(80, 50, 100, 20, 0, 0);
  assert r.deal_score = 65, format('a dealer with warning signs, got %s', r.deal_score);

  -- dealer_score: 100 minus the share of warning signs; relists and no
  -- mileage count half (dealer_problems, N.134).
  assert public.dealer_problems(1, 1, 2, 1) = 3.5, 'relisted, sharp, no km, repeated';
  assert public.dealer_problems(null, null, null, null) = 0, 'nothing known';
  assert public.dealer_score(10, 0) = 100, 'clean';
  assert public.dealer_score(10, 3.5) = 65, 'relisted, sharp, repeated, no km';
  assert public.dealer_score(5, 15) = 0, 'clamped at 0';
  assert public.dealer_score(4, 0) is null, 'too few bikes';
  assert public.dealer_score(null, 0) is null, 'no dealer';
  -- Shrunk towards the dealers' rate with the weight of 5 bikes: a small
  -- record moves more than a big one with the same share.
  assert public.dealer_score(5, 1, 0.1) = 85, '100 - 100 * (1 + 0.5) / 10';
  assert public.dealer_score(50, 10, 0.1) = 81, '100 - 100 * (10 + 0.5) / 55 = 80.9';
  assert public.dealer_score(5, 0, 0) = 100, 'a clean market keeps a clean dealer at 100';

  -- Without the price slice, at most 70.
  select * into r from public.combine_deal_score(null, 100, 100, 0, 3);
  assert r.deal_score = 70, format('no price, got %s', r.deal_score);
  assert (r.breakdown ->> 'capped_without_price')::boolean, 'the cap is noted';
  select * into r from public.combine_deal_score(null, 50, 50, 50);
  assert r.deal_score = 50 and not (r.breakdown ->> 'capped_without_price')::boolean,
    'under the cap nothing changes';

  select * into r from public.combine_deal_score(null, 40, null, null);
  assert r.deal_score = 40, 'mileage alone is the year/mileage slice';
  assert (r.breakdown ->> 'slices_used')::int = 1, 'one slice used';
  assert (r.breakdown ->> 'mileage_score')::int = 40
         and not r.breakdown ? 'year_score' and not r.breakdown ? 'mileage_share',
    'without a year only the mileage part, and no share';

  select * into r from public.combine_deal_score(null, null, null, null);
  assert r.deal_score is null, 'nothing known, no score';
  assert r.breakdown -> 'scores' = '{}'::jsonb, 'empty breakdown';

  -- age_mileage_factor: 4 %/year, 0.2 %/1000 km, kept within 0.35..2.5.
  assert public.age_mileage_factor(0, 0) = 1, 'same bike';
  assert public.age_mileage_factor(null, null) = 1, 'unknown differences';
  assert round(public.age_mileage_factor(1, 0), 4) = 1.0408, 'one year newer';
  assert round(public.age_mileage_factor(0, 10000), 4) = 0.9802, '10 000 km more';
  assert round(public.age_mileage_factor(0, 10000, 0.04, 0.01), 4) = 0.9048, 'own mileage rate';
  assert public.age_mileage_factor(-100, 0) = 0.35, 'floor';
  assert public.age_mileage_factor(100, 0) = 2.5, 'ceiling';

  -- duplicate_similarity: mileage 40, price 20, place 20, text 30, dealer 10.
  assert public.duplicate_similarity(
    12000, 12000, 10000, 10000, 'Porto', ' porto ',
    'Yamaha MT-07 impecável, revisões na marca, pneus novos, sempre em garagem.',
    'Yamaha MT-07 impecável, revisões na marca, pneus novos, sempre em garagem.',
    'Moto X', 'moto x') = 120, 'everything the same';
  assert public.duplicate_similarity(300, 300, null, null, null, null, null, null, null, null) = 10,
    'the same low mileage counts little';
  assert public.duplicate_similarity(12000, 12080, null, null, null, null, null, null, null, null) = 20,
    'mileage within 100 km';
  assert public.duplicate_similarity(null, null, 10000, 9500, null, null, null, null, null, null) = 10,
    'price within 10 %';
  assert public.duplicate_similarity(null, null, 10000, 8000, null, null, null, null, null, null) = 0,
    'price 20 % apart';
  assert public.duplicate_similarity(null, null, null, null, ' ', ' ', 'curta', 'curta', '', '') = 0,
    'blank places, short texts and blank dealers count nothing';

  -- risk_assessment
  select * into r from public.risk_assessment(7000, 10000, this_year - 1, 5000,
    'Mota impecável, sem sinistros, revisões feitas na marca.', 'Lisboa');
  assert r.risk_score = 45 and r.reasons = array['price_far_below_market'],
    format('30 %% below the market, got %s %s', r.risk_score, r.reasons);

  select * into r from public.risk_assessment(8000, 10000, this_year - 1, 5000,
    'Teve um acidente ligeiro.', 'Lisboa');
  -- 20 % below the undamaged value is only 5.9 % below the damaged one.
  assert r.risk_score = 30 and r.reasons = array['possible_accident'],
    format('20 %% below and an accident, got %s %s', r.risk_score, r.reasons);

  -- The usual ways of saying there was no accident.
  for i in 1..9 loop
    assert not public.mentions_accident((array[
      'Nunca teve acidentes.', 'Sem quedas nem acidentes.', 'Não tem qualquer sinistro.',
      'Nunca foi batida.', 'Sem qualquer acidente.', 'Livre de sinistros.',
      'Sem historial de acidentes.', 'Seguro contra todos os riscos e sinistros.',
      'Sem sinistros, sem danos.'])[i]), format('case %s is no accident', i);
  end loop;
  assert public.mentions_accident('Teve uma queda ligeira e um acidente em 2022.'), 'an accident';
  assert public.mentions_accident('Bateu de frente, carenagem nova.'), 'bateu';
  assert public.mentions_accident('Sem garantia. Teve um sinistro.'), 'a "sem" elsewhere does not hide it';

  select * into r from public.risk_assessment(null, null, null, null, null, null);
  assert r.risk_score = 30 and r.reasons = array['no_mileage', 'no_year', 'no_location'],
    format('nothing known, got %s %s', r.risk_score, r.reasons);

  select * into r from public.risk_assessment(null, null, this_year - 5, 50, null, 'Porto');
  assert r.reasons = array['suspicious_mileage'], 'a placeholder mileage on an old bike';
  select * into r from public.risk_assessment(null, null, this_year - 1, 50, null, 'Porto');
  assert r.reasons = '{}', 'a low mileage on a recent bike is fine';
  select * into r from public.risk_assessment(null, null, this_year, 30000, null, 'Porto');
  assert r.reasons = array['suspicious_mileage'], 'over 25 000 km a year';

  select * into r from public.risk_assessment(null, null, this_year - 1, 5000, 'Vendo', 'Porto', true, true);
  assert r.reasons = array['thin_description'], 'a private seller''s thin description';
  select * into r from public.risk_assessment(null, null, this_year - 1, 5000, 'Vendo', 'Porto', true, false);
  assert r.reasons = '{}', 'a dealer''s short text is not a signal';
  select * into r from public.risk_assessment(null, null, this_year - 1, 5000, 'Vendo', 'Porto', false, true);
  assert r.reasons = '{}', 'nor one whose page was not read';

  select * into r from public.risk_assessment(null, null, this_year - 1, 5000, null, 'Porto',
    false, false, 3, false, 'imported');
  assert r.risk_score = 35 and r.reasons = array['many_owners', 'imported', 'no_service_book'],
    format('owners, no book, imported, got %s %s', r.risk_score, r.reasons);

  select * into r from public.risk_assessment(null, null, this_year - 1, 5000, null, 'Porto',
    false, false, 1, true, 'national', current_date + 30);
  assert r.risk_score = 0 and r.reasons = array['first_owner', 'service_book', 'under_warranty'],
    format('reassuring signals floor at 0, got %s %s', r.risk_score, r.reasons);

  select * into r from public.risk_assessment(5000, 10000, this_year - 1, null, 'Bateu.', '',
    false, false, 4);
  assert r.risk_score = 100, format('clamped at 100, got %s', r.risk_score);

  -- Relisted: once (5), twice or on sale for over 90 days (10).
  select * into r from public.risk_assessment(null, null, this_year - 1, 5000, null, 'Porto',
    false, false, null, null, null, null, 1, now() - interval '40 days');
  assert r.risk_score = 5 and r.reasons = array['relisted'],
    format('relisted once, got %s %s', r.risk_score, r.reasons);
  select * into r from public.risk_assessment(null, null, this_year - 1, 5000, null, 'Porto',
    false, false, null, null, null, null, 1, now() - interval '91 days');
  assert r.risk_score = 10 and r.reasons = array['relisted_often'],
    format('relisted, on sale for 91 days, got %s %s', r.risk_score, r.reasons);
  select * into r from public.risk_assessment(null, null, this_year - 1, 5000, null, 'Porto',
    false, false, null, null, null, null, 2, now() - interval '40 days');
  assert r.reasons = array['relisted_often'], 'relisted twice';
  select * into r from public.risk_assessment(null, null, this_year - 1, 5000, null, 'Porto',
    false, false, null, null, null, null, 0, now() - interval '200 days');
  assert r.reasons = '{}', 'a long time on sale alone is not a relist';
end $$;

-- text_contradictions: only clear differences between the text and the fields.
do $$
declare
  r record;
begin
  assert public.text_contradictions('Mota de 2021, matrícula de 2018.', 2021, null, null, null)
         = array['text_year_mismatch'], 'registration year 3 years off';
  assert public.text_contradictions('Ano 2020, matriculada em 2021.', 2021, null, null, null)
         = '{}', 'one year off (built and registered) is fine';
  assert public.text_contradictions('Revisão feita em 2018.', 2021, null, null, null)
         = '{}', 'other years in the text are not the bike''s';
  assert public.text_contradictions('IUC e inspeção pagos até ao ano de 2027.', 2019, null, null, null)
         = '{}', 'a date still to come is no registration year';
  assert public.text_contradictions('Ano 2099.', 2019, null, null, null)
         = '{}', 'a future year is not the bike''s';

  assert public.text_contradictions('Tem 30 mil km, sempre na garagem.', 2021, 12000, null, null)
         = array['text_mileage_mismatch'], '30 mil km in the text, 12 000 in the field';
  assert public.text_contradictions('Com 30.000 km reais.', 2021, 12000, null, null)
         = array['text_mileage_mismatch'], 'dotted thousands';
  assert public.text_contradictions('Pneus com 2000 km, revisão aos 40 000 km.', 2021, 12000, null, null)
         = '{}', 'fewer km in the text are the tyres; "aos" is a service';
  assert public.text_contradictions('Tem 13 000 km.', 2021, 12000, null, null)
         = '{}', 'close enough';

  assert public.text_contradictions('Mota importada de Espanha.', null, null, 'national', null)
         = array['text_origin_mismatch'], 'imported in the text, national in the ad';
  assert public.text_contradictions('Nacional, não é importada.', null, null, 'national', null)
         = '{}', 'a denial does not count';
  assert public.text_contradictions('Mota importada.', null, null, 'imported', null)
         = '{}', 'the ad already says so';

  assert public.text_contradictions('Vendo sem livro de revisões.', null, null, null, true)
         = array['text_service_book_mismatch'], 'no book in the text, book in the ad';
  assert public.text_contradictions('Vendo sem livro.', null, null, null, false)
         = '{}', 'the ad already says so';

  assert public.text_contradictions(null, null, null, null, null) = '{}', 'nothing to compare';

  select * into r from public.risk_assessment(null, null, 2021, 12000,
    'Tem 30 mil km, matrícula de 2018.', 'Porto');
  assert r.risk_score = 20
         and r.reasons = array['text_mileage_mismatch', 'text_year_mismatch'],
    format('each contradiction is 10 points, got %s %s', r.risk_score, r.reasons);

  -- power_version: A2 (35 kW) versions, still held back or unlocked.
  for i in 1..7 loop
    assert public.power_version(null, (array[
      'Versão A2, limitada a 35 kW.', 'MT-07 35kW, ideal para carta A2.',
      'Mota limitada para A2.', 'Tem o kit A2 montado.',
      'Vendo CB650R limitada, documentos em ordem.',
      'Versão 35 kw, pode ser deslimitada.', 'A2 limitada, com 9000 km.'])[i])
      = 'a2_limited', format('case %s is held back', i);
  end loop;
  for i in 1..6 loop
    assert public.power_version(null, (array[
      'Deslimitada, documentos já atualizados.', 'Foi desbloqueada na marca.',
      'Estava limitada a 35 kW, já não está.', 'Kit A2 removido em 2023.',
      'Limitação retirada no concessionário.', 'Esteve limitada, agora com potência total.'])[i])
      = 'a2_unlocked', format('case %s was unlocked', i);
  end loop;
  for i in 1..8 loop
    assert public.power_version(null, (array[
      'Versão full, pode ser limitada a 35 kW.', 'Possibilidade de limitar para A2.',
      'Kit A2 incluído.', 'Fácil de limitar para carta A2.', 'Limitável a 35kW.',
      'Não está limitada, potência total.', 'Mota impecável, sempre na garagem.',
      'Ideal para limitar a 35 kw.'])[i])
      is null, format('case %s is a full-power bike', i);
  end loop;
  -- N.122: only whole words ("ilimitada" is not "limitada").
  for i in 1..3 loop
    assert public.power_version(null, (array[
      'Garantia de quilometragem ilimitada.', 'Espaço delimitado na garagem.',
      'Vendo Yamaha MT-07 de 2025, excelente estado. -Quilómetros: 4600km '
      '-Protetor de radiador -Manetes pretas -Cogumelos de proteção'])[i])
      is null, format('case %s names no A2 version', i);
  end loop;
  -- N.157: limited stock, units, editions or time are not a power limit
  -- (2026-11-30, a new Honda ADV 350: "Limitado ao stock existente").
  for i in 1..8 loop
    assert public.power_version('ADV350 Campanha', (array[
      'Várias cores em stock. Limitado ao stock existente. Valor não inclui documentação.',
      'Campanha limitada às unidades em stock.', 'Edição limitada, numerada.',
      'Série limitada de 500 unidades.', 'Promoção por tempo limitado.',
      'Stock limitado, aproveite.', 'Oferta limitada ao período da campanha.',
      'Quantidades limitadas.'])[i])
      is null, format('case %s limits stock, not power', i);
  end loop;
  assert public.power_version(null, 'Edição limitada. Limitada a 35 kW para A2.')
         = 'a2_limited', 'a limited edition can still be an A2 version';
  assert public.power_version(null, 'Mota limitada, stock limitado.') = 'a2_limited',
    'the bike''s own limit still counts';
  for i in 1..5 loop
    assert public.power_version(null, (array[
      'Vem de série limitada para A2.', 'Unidade em stock limitada para carta A2.',
      'Mota de stock limitada à carta A2.', 'Limitado a 48cv ate data de inspeção.',
      'Limitada a a2 temporariamente.'])[i])
      = 'a2_limited', format('case %s is still an A2 version', i);
  end loop;
  assert public.power_version('35kW', 'Mota impecável.') = 'a2_limited', 'read from the variant';
  assert public.power_version(null, null) is null, 'nothing to read';

  select * into r from public.risk_assessment(null, null, 2021, 12000,
    'Versão A2, limitada a 35 kW.', 'Porto');
  assert r.risk_score = 15 and r.reasons = array['a2_limited'],
    format('held back, got %s %s', r.risk_score, r.reasons);
  select * into r from public.risk_assessment(null, null, 2021, 12000,
    'Mota impecável.', 'Porto', p_variant => 'A2 deslimitada');
  assert r.risk_score = 10 and r.reasons = array['a2_unlocked'],
    format('unlocked, got %s %s', r.risk_score, r.reasons);
end $$;
