-- The EU recalls read by the collector (N.143). Since N.86 the database
-- itself downloaded Safety Gate's weekly XML (pg_cron hourly, up to two
-- minutes of requests with pauses, each holding one of the free plan's
-- few connections). Now the collector downloads it at the end of each
-- run and hands the text here: the database only parses and stores it
-- (the same xmltable rules as before), so no request waits on a
-- connection. Each function gives the same result when called twice (the
-- collector's client asks again after a lost connection).

-- What to read: whether the list is due (every 20 hours) and the reports
-- not read yet, newest first.
create function public.safety_gate_reading()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'list_due', coalesce(
      (select s.list_read_at is null or s.list_read_at < now() - interval '20 hours'
       from public.safety_gate_state s where s.id), true),
    'reports', coalesce(
      (select jsonb_agg(jsonb_build_object('reference', r.reference, 'url', r.url)
                        order by r.published_on desc, r.reference desc)
       from public.safety_gate_reports r where r.read_at is null), '[]'::jsonb));
$$;

-- The list of weekly reports: the new ones are stored (from 2010, only at
-- the Commission's address); returns how many. XML that isn't a document
-- raises, and the list stays due.
create function public.store_safety_gate_list(p_xml text)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_doc xml := xmlparse(document p_xml);
  v_new integer;
begin
  insert into public.safety_gate_reports (reference, url, published_on)
  select r.reference, r.url, to_date(r.published, 'DD/MM/YYYY')
  from xmltable('/Safety-Gate/weeklyReport' passing v_doc
         columns reference text path 'reference',
                 published text path 'publicationDate',
                 url       text path 'URL') r
  where r.reference is not null
    and r.url like 'https://ec.europa.eu/safety-gate-alerts/api/download/weeklyReport/detail/xml/%'
    and r.published ~ '^\d{2}/\d{2}/\d{4}$'
    and to_date(r.published, 'DD/MM/YYYY') >= date '2010-01-01'
  on conflict (reference) do nothing;
  get diagnostics v_new = row_count;

  insert into public.safety_gate_state (id, list_read_at) values (true, now())
  on conflict (id) do update set list_read_at = excluded.list_read_at;
  return v_new;
end;
$$;

-- One weekly report (English): its motorcycle, moped and scooter recalls
-- stored, the report marked read; returns how many recalls it holds (also
-- when called again). XML that isn't a document raises, and the report
-- stays unread.
create function public.store_safety_gate_report(p_reference text, p_xml text)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_doc xml := xmlparse(document p_xml);
  v_found integer;
begin
  if not exists (select 1 from public.safety_gate_reports where reference = p_reference) then
    raise exception 'unknown Safety Gate report %', p_reference;
  end if;

  insert into public.vehicle_recalls (
    case_number, report, published_on, brand, product, name, model_type,
    production_dates, from_year, to_year, recall_code, alert_url,
    danger_en, country_en, match_keys)
  select n.case_number, p_reference,
         coalesce(to_date(n.published, 'DD-MM-YYYY'), current_date),
         n.brand, n.product, n.name, n.model_type, n.production_dates,
         y.from_year, y.to_year, n.recall_code,
         case when n.alert_url like 'https://ec.europa.eu/%' then n.alert_url end,
         n.danger, n.country,
         public.recall_match_keys(concat_ws(' ', n.product, n.name))
  from xmltable('/Safety-Gate/notifications' passing v_doc
         columns case_number      text path 'caseNumber',
                 published        text path 'publicationDate',
                 category         text path 'category',
                 product_raw      text path 'product',
                 brand_raw        text path 'brand',
                 name_raw         text path 'name',
                 model_type_raw   text path 'type_numberOfModel',
                 production_raw   text path 'productionDates',
                 recall_code_raw  text path 'companyRecallCode',
                 alert_url_raw    text path 'reference',
                 danger_raw       text path 'danger',
                 country_raw      text path 'notifyingCountry') x
  cross join lateral (
    select x.case_number, x.published,
           public.safety_gate_text(x.product_raw) as product,
           public.safety_gate_text(x.brand_raw) as brand,
           public.safety_gate_text(x.name_raw) as name,
           public.safety_gate_text(x.model_type_raw) as model_type,
           public.safety_gate_text(x.production_raw) as production_dates,
           public.safety_gate_text(x.recall_code_raw) as recall_code,
           public.safety_gate_text(x.alert_url_raw) as alert_url,
           public.safety_gate_text(x.danger_raw) as danger,
           public.safety_gate_text(x.country_raw) as country
  ) n
  cross join lateral public.recall_years(n.production_dates) y
  where x.case_number is not null
    and x.category = 'Motor vehicles'
    and x.product_raw ~* 'motor ?cycle|motorbike|moped|scooter'
    and (x.published is null or x.published ~ '^\d{2}-\d{2}-\d{4}$')
  on conflict (case_number) do nothing;

  -- Counted from the table, not the insert, so a repeat gives the same.
  select count(*) into v_found from public.vehicle_recalls where report = p_reference;
  update public.safety_gate_reports
  set read_at = now(), recalls = v_found
  where reference = p_reference;
  return v_found;
end;
$$;

-- The same report in Portuguese (Safety Gate's translation), read only
-- for reports with recalls: the danger and the country in Portuguese;
-- returns how many recalls got them.
create function public.store_safety_gate_translation(p_reference text, p_xml text)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_doc xml := xmlparse(document p_xml);
  v_done integer;
begin
  update public.vehicle_recalls r
  set danger_pt = public.safety_gate_text(x.danger),
      country_pt = public.safety_gate_text(x.country)
  from xmltable('/Safety-Gate/notifications' passing v_doc
         columns case_number text path 'caseNumber',
                 danger      text path 'danger',
                 country     text path 'notifyingCountry') x
  where r.case_number = x.case_number
    and r.report = p_reference;
  get diagnostics v_done = row_count;
  return v_done;
end;
$$;

revoke all on function public.safety_gate_reading() from public, anon, authenticated;
revoke all on function public.store_safety_gate_list(text) from public, anon, authenticated;
revoke all on function public.store_safety_gate_report(text, text) from public, anon, authenticated;
revoke all on function public.store_safety_gate_translation(text, text) from public, anon, authenticated;
grant execute on function public.safety_gate_reading() to service_role;
grant execute on function public.store_safety_gate_list(text) to service_role;
grant execute on function public.store_safety_gate_report(text, text) to service_role;
grant execute on function public.store_safety_gate_translation(text, text) to service_role;

-- The hourly job and the database's own requests go.
select cron.unschedule(j.jobname) from cron.job j where j.jobname = 'refresh-vehicle-recalls';
drop function public.refresh_vehicle_recalls(interval, double precision);
drop function public.safety_gate_get(text);
