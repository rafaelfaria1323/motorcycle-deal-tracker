-- Limits on an ad check (N.153, security scan F6). request_ad_check kept
-- the link as sent, of any length, and its only limit (3 a day) applied to
-- requests that wait for a collection: a link to an ad already stored was
-- answered at once and kept every time, so one account could fill the
-- database with padded links. Now a link is at most 2000 characters, and
-- an account makes at most 50 ad checks a day.
create or replace function public.request_ad_check(
  p_url text,
  p_motorcycle_id uuid,
  p_year integer,
  p_mileage integer default null
)
returns table(request_id uuid, listing_id uuid)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_url text := btrim(p_url);
  v_listing uuid;
  v_id uuid;
begin
  perform public.require_account();

  if char_length(v_url) > 2000 then
    raise exception 'The ad link is too long' using errcode = '22023';
  end if;
  if public.ad_link_source(v_url) is null then
    raise exception 'Not an OLX or Standvirtual ad link' using errcode = '22023';
  end if;
  -- Kept without the query and fragment (tracking, the site's own state).
  v_url := regexp_replace(v_url, '[?#].*$', '');
  if not exists (select 1 from public.motorcycles m where m.id = p_motorcycle_id) then
    raise exception 'Unknown model %', p_motorcycle_id using errcode = 'P0002';
  end if;
  if p_year < 1990 or p_year > extract(year from now())::integer + 1 then
    raise exception 'Year % is out of range', p_year using errcode = '22023';
  end if;
  if p_mileage < 0 then
    raise exception 'Mileage % is invalid', p_mileage using errcode = '22023';
  end if;

  if (select count(*) from public.bike_value_requests r
      where r.user_id = auth.uid() and r.ad_url is not null
        and r.requested_at > now() - interval '1 day') >= 50 then
    -- Its own code (configuration_limit_exceeded): 54000 is the waiting
    -- requests' cap, which the app explains otherwise.
    raise exception 'At most 50 ad checks a day' using errcode = '53400';
  end if;

  select l.id into v_listing
  from public.listings l
  where l.id = public.listing_for_ad(v_url)
    and l.scored_at is not null;

  if v_listing is null then
    select r.id into v_id
    from public.bike_value_requests r
    where r.user_id = auth.uid()
      and public.ad_link_source(r.ad_url) = public.ad_link_source(v_url)
      and public.ad_link_code(r.ad_url) = public.ad_link_code(v_url)
      and r.answered_at is null
    limit 1;
    if v_id is not null then
      return query select v_id, null::uuid;
      return;
    end if;

    if (select count(*) from public.bike_value_requests r
        where r.user_id = auth.uid() and r.waited
          and r.requested_at > now() - interval '1 day') >= 3 then
      raise exception 'At most 3 requests that wait for a collection a day'
        using errcode = '54000';
    end if;
  end if;

  insert into public.bike_value_requests
    (motorcycle_id, year, mileage, waited, answered_at, ad_url)
  values
    (p_motorcycle_id, p_year, p_mileage, v_listing is null,
     case when v_listing is not null then now() end, v_url)
  returning id into v_id;

  perform public.refresh_collected_model(p_motorcycle_id);

  return query select v_id, v_listing;
end;
$$;
