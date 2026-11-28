-- Recalls per model from Safety Gate (N.86): the list and the weekly
-- reports the collector downloads (N.143) stored, the motorcycle recalls
-- kept, matched to the catalog by name and years, readable by everyone.

do $$
begin
  -- The database no longer reads Safety Gate itself (N.143).
  assert not exists (select from cron.job where jobname = 'refresh-vehicle-recalls');
  assert not exists (select from pg_proc where proname in ('refresh_vehicle_recalls', 'safety_gate_get'));

  -- Keys: words, and two or three neighbours joined.
  assert 'mt07' = any(public.recall_match_keys('Yamaha MT-07 (RM33)'));
  assert 'r7' = any(public.recall_match_keys('YZF-R7'));
  assert 'cb650r' = any(public.recall_match_keys('CB 650 R'));
  assert 'cbr650ra' = any(public.recall_match_keys('CBR650RA, CB650R'));
  assert public.recall_match_keys(null) = '{}';
  assert public.recall_model_key('MT-07') = 'mt07';
  assert public.recall_model_key(' - ') is null;

  -- Years of production.
  assert (public.recall_years('22.10.2025 - 22.10.2026')).from_year = 2025;
  assert (public.recall_years('22.10.2025 - 22.10.2026')).to_year = 2026;
  assert (public.recall_years('Vehicles manufactured in 2014 and 2015')).to_year = 2015;
  assert (public.recall_years('Serial numbers 120345 to 220500')).from_year is null;
  assert (public.recall_years('-')).from_year is null;

  assert public.safety_gate_text('null The fuel pump seal') = 'The fuel pump seal';
  assert public.safety_gate_text('  21D044' || E'\t\t') = '21D044';
  assert public.safety_gate_text('') is null;
end $$;

create temp table sg as select
  'https://ec.europa.eu/safety-gate-alerts/api/download/weeklyReport/detail/xml/'::text as base;

-- One notification of a weekly report.
create function pg_temp.notification(p_case text, p_category text, p_product text,
                                     p_brand text, p_name text, p_dates text,
                                     p_danger text, p_country text)
returns text language sql as $$
  select '<notifications xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance">'
    || '<caseNumber>' || p_case || '</caseNumber>'
    || '<publicationDate>10-11-2026</publicationDate>'
    || '<reference><![CDATA[https://ec.europa.eu/safety-gate-alerts/screen/webReport/alertDetail/1]]></reference>'
    || '<category><![CDATA[' || p_category || ']]></category>'
    || '<product><![CDATA[' || p_product || ']]></product>'
    || '<brand><![CDATA[' || p_brand || ']]></brand>'
    || '<name><![CDATA[' || p_name || ']]></name>'
    || '<type_numberOfModel><![CDATA[e13*168/2013*00071]]></type_numberOfModel>'
    || '<danger><![CDATA[' || p_danger || ']]></danger>'
    || '<URLrecall/>'
    || '<notifyingCountry>' || p_country || '</notifyingCountry>'
    || '<companyRecallCode><![CDATA[3SJ]]></companyRecallCode>'
    || '<productionDates>' || p_dates || '</productionDates>'
    || '</notifications>'
$$;

do $$
declare
  v_sg   record;
  v_mt07 uuid := (select id from public.motorcycles where slug = 'yamaha-mt-07');
  v_r7   uuid := (select id from public.motorcycles where slug = 'yamaha-r7');
  v_cb   uuid := (select id from public.motorcycles where slug = 'honda-cb650r');
  v_json jsonb;
  v_list text;
  v_45   text;
begin
  select * into v_sg from sg;

  -- Nothing read yet: the list is due, no report waits.
  v_json := public.safety_gate_reading();
  assert v_json = '{"list_due": true, "reports": []}'::jsonb, v_json::text;

  -- The list: three reports since 2010 (one with a damaged date), one
  -- from 2009 and one elsewhere.
  v_list := '<?xml version="1.0" encoding="UTF-8"?><!-- About --><Safety-Gate>'
   || '<weeklyReport><reference>Report-2026-45</reference><publicationDate>13/11/2026</publicationDate>'
   || '<URL>' || v_sg.base || '45?language=en&amp;search=WEB_REPORT%7C:%7C45,</URL></weeklyReport>'
   || '<weeklyReport><reference>Report-2026-44</reference><publicationDate>06/11/2026</publicationDate>'
   || '<URL>' || v_sg.base || '44?language=en&amp;search=WEB_REPORT%7C:%7C44,</URL></weeklyReport>'
   || '<weeklyReport><reference>Report-2015-02</reference><publicationDate>16/01/2015</publicationDate>'
   || '<URL>' || v_sg.base || '15?language=en&amp;search=x</URL></weeklyReport>'
   || '<weeklyReport><reference>Report-2015-01</reference><publicationDate>9 Jan 2015</publicationDate>'
   || '<URL>' || v_sg.base || '14?language=en</URL></weeklyReport>'
   || '<weeklyReport><reference>Report-2009-50</reference><publicationDate>11/12/2009</publicationDate>'
   || '<URL>' || v_sg.base || '9?language=en</URL></weeklyReport>'
   || '<weeklyReport><reference>Report-X</reference><publicationDate>11/12/2020</publicationDate>'
   || '<URL>https://example.com/x</URL></weeklyReport>'
   || '</Safety-Gate>';

  -- Not XML: refused, the list stays due.
  begin
    perform public.store_safety_gate_list('<html>busy');
    assert false, 'stored a list that is not XML';
  exception when invalid_xml_document or invalid_xml_content then null;
  end;
  assert (select list_read_at from public.safety_gate_state) is null;

  assert public.store_safety_gate_list(v_list) = 3;
  assert public.store_safety_gate_list(v_list) = 0, 'a repeat stores nothing new';
  assert (select list_read_at from public.safety_gate_state) is not null;
  -- Not due again within 20 h; the reports newest first, the address unescaped.
  v_json := public.safety_gate_reading();
  assert not (v_json ->> 'list_due')::boolean, v_json::text;
  assert (select array_agg(r ->> 'reference') from jsonb_array_elements(v_json -> 'reports') r)
    = array['Report-2026-45', 'Report-2026-44', 'Report-2015-02'], v_json::text;
  assert v_json -> 'reports' -> 0 ->> 'url' = v_sg.base || '45?language=en&search=WEB_REPORT%7C:%7C45,',
    v_json::text;
  update public.safety_gate_state set list_read_at = now() - interval '21 hours' where id;
  assert (public.safety_gate_reading() ->> 'list_due')::boolean, 'due after 20 h';

  -- Week 45: an MT-07 and R7 recall, a car and a children's scooter
  -- (not motor vehicles), a Honda CRF; and its Portuguese.
  v_45 := '<?xml version="1.0"?><Safety-Gate><report_week>45</report_week>'
   || pg_temp.notification('SR/1/26', 'Motor vehicles', 'Motorcycle', 'Yamaha',
        'MT-07, YZF-R7', '01.03.2024 - 30.06.2025', 'The rear brake may fail.', 'Germany')
   || pg_temp.notification('SR/2/26', 'Motor vehicles', 'Passenger car', 'Ford',
        'Ranger', '2025', 'Fire.', 'Germany')
   || pg_temp.notification('SR/3/26', 'Toys', 'Scooter', 'Yamaha', 'MT07 kids', '', 'Falls.', 'Spain')
   || pg_temp.notification('SR/4/26', 'Motor vehicles', 'Motorcycle', 'Honda',
        'CRF250R/RWE/RX, CRF450R/RWE/RX. ', '22.10.2025 - 22.10.2026', 'Handlebar.', 'Portugal')
   || '</Safety-Gate>';

  -- Not XML: refused, the report stays unread; an unknown report too.
  begin
    perform public.store_safety_gate_report('Report-2026-45', 'busy');
    assert false, 'stored a report that is not XML';
  exception when invalid_xml_document or invalid_xml_content then null;
  end;
  assert (select read_at from public.safety_gate_reports where reference = 'Report-2026-45') is null;
  begin
    perform public.store_safety_gate_report('Report-1999-01', v_45);
    assert false, 'stored a report not in the list';
  exception when raise_exception then null;
  end;

  assert public.store_safety_gate_report('Report-2026-45', v_45) = 2;
  assert public.store_safety_gate_report('Report-2026-45', v_45) = 2, 'a repeat counts the same';
  assert public.store_safety_gate_translation('Report-2026-45',
   '<?xml version="1.0"?><Safety-Gate>'
   || pg_temp.notification('SR/1/26', 'Veículos motorizados', 'Motociclos', 'Yamaha',
        'MT-07, YZF-R7', '01.03.2024 - 30.06.2025', 'O travão traseiro pode falhar.', 'Alemanha')
   || '</Safety-Gate>') = 1;
  -- Week 44: nothing for motorcycles.
  assert public.store_safety_gate_report('Report-2026-44',
   '<?xml version="1.0"?><Safety-Gate>'
   || pg_temp.notification('SR/5/26', 'Cosmetics', 'Cream', 'X', 'Y', '', 'Z.', 'France')
   || '</Safety-Gate>') = 0;
  -- 2015, old style: the model in the product, no years.
  assert public.store_safety_gate_report('Report-2015-02',
   '<?xml version="1.0"?><Safety-Gate>'
   || pg_temp.notification('0158/15', 'Motor vehicles', 'Motorcycle/moped Honda CB 650 R', 'HONDA',
        '', '-', 'null The chain may break.', 'Spain')
   || '</Safety-Gate>') = 1;

  assert (select array_agg(case_number order by case_number) from public.vehicle_recalls)
    = array['0158/15', 'SR/1/26', 'SR/4/26'];
  assert (select recalls from public.safety_gate_reports where reference = 'Report-2026-45') = 2;
  assert (select recalls from public.safety_gate_reports where reference = 'Report-2026-44') = 0;
  assert (select danger_pt from public.vehicle_recalls where case_number = 'SR/1/26')
    = 'O travão traseiro pode falhar.';
  assert (select country_pt from public.vehicle_recalls where case_number = 'SR/1/26') = 'Alemanha';
  assert (select danger_pt from public.vehicle_recalls where case_number = '0158/15') is null;
  assert (select danger_en from public.vehicle_recalls where case_number = '0158/15') = 'The chain may break.';
  assert (select from_year from public.vehicle_recalls where case_number = 'SR/1/26') = 2024;
  assert (select published_on from public.vehicle_recalls where case_number = 'SR/1/26') = date '2026-11-10';
  assert (select alert_url from public.vehicle_recalls where case_number = 'SR/1/26')
    = 'https://ec.europa.eu/safety-gate-alerts/screen/webReport/alertDetail/1';

  -- Nothing left to read.
  assert public.safety_gate_reading() -> 'reports' = '[]'::jsonb;

  -- Matching: MT-07 and R7 share the first; CB650R the old-style one.
  v_json := public.model_recalls(v_mt07);
  assert jsonb_array_length(v_json) = 1, v_json::text;
  assert v_json -> 0 ->> 'case_number' = 'SR/1/26';
  assert v_json -> 0 ->> 'name' = 'MT-07, YZF-R7', v_json::text;
  assert v_json -> 0 ->> 'recall_code' = '3SJ';
  assert jsonb_array_length(public.model_recalls(v_r7)) = 1;
  assert public.model_recalls(v_cb) -> 0 ->> 'case_number' = '0158/15';
  assert public.model_recalls(v_cb) -> 0 ->> 'name' = 'Motorcycle/moped Honda CB 650 R';
  -- The CRF is no catalog model; a CBR650R recall isn't the CB650R's.
  assert not exists (select from public.motorcycles m, public.vehicle_recalls r
                     where r.case_number = 'SR/4/26' and public.recall_is_of_model(r, m));
  assert jsonb_array_length(public.model_recalls(
    (select id from public.motorcycles where slug = 'honda-cbr650r'))) = 0;

  -- By year: made 2024-2025, so 2024 to 2026 may have it.
  assert (v_json -> 0 ->> 'applies')::boolean;
  assert not (public.model_recalls(v_mt07, 2023) -> 0 ->> 'applies')::boolean;
  assert (public.model_recalls(v_mt07, 2024) -> 0 ->> 'applies')::boolean;
  assert (public.model_recalls(v_mt07, 2026) -> 0 ->> 'applies')::boolean;
  assert not (public.model_recalls(v_mt07, 2027) -> 0 ->> 'applies')::boolean;
  -- No years named: every year.
  assert (public.model_recalls(v_cb, 2012) -> 0 ->> 'applies')::boolean;
end $$;

-- The computed field on a listing: its model's recalls, marked for its year.
do $$
declare
  v_listing uuid;
begin
  insert into public.listings (source, source_listing_id, url, brand, model, motorcycle_id, year, price)
  values ('manual', 'recall-1', 'https://example.com/recall-1', 'Yamaha', 'MT-07',
          (select id from public.motorcycles where slug = 'yamaha-mt-07'), 2025, 6500)
  returning id into v_listing;
  assert (select public.recalls(l) -> 0 ->> 'applies' from public.listings l where id = v_listing) = 'true';
  update public.listings set year = 2020 where id = v_listing;
  assert (select public.recalls(l) -> 0 ->> 'applies' from public.listings l where id = v_listing) = 'false';
  update public.listings set motorcycle_id = null where id = v_listing;
  assert (select public.recalls(l) from public.listings l where id = v_listing) = '[]';
end $$;

-- Everyone reads the recalls; the reports and the reading are the
-- database's own.
set local role anon;
do $$
begin
  assert (select count(*) from public.vehicle_recalls) = 3;
  assert jsonb_array_length(public.model_recalls(
    (select id from public.motorcycles where slug = 'yamaha-mt-07'))) = 1;
  begin
    perform count(*) from public.safety_gate_reports;
    assert false, 'anon read the reports';
  exception when insufficient_privilege then null;
  end;
  begin
    insert into public.vehicle_recalls (case_number, report, published_on)
    values ('x', 'Report-2026-45', current_date);
    assert false, 'anon wrote a recall';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.safety_gate_reading();
    assert false, 'anon read the reading';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.store_safety_gate_list('<Safety-Gate/>');
    assert false, 'anon stored a list';
  exception when insufficient_privilege then null;
  end;
end $$;
reset role;

-- Only the collector stores them: an account can't.
set local role authenticated;
do $$
begin
  perform public.store_safety_gate_report('Report-2026-45', '<Safety-Gate/>');
  assert false, 'an account stored a report';
exception when insufficient_privilege then null;
end $$;
reset role;
