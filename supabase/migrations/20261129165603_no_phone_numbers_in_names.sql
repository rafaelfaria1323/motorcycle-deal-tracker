-- No phone numbers in a listing's brand or model either (N.153). An OLX ad
-- no followed model matches is stored under its title as the model
-- (OlxMapper), and only a matched ad's title lost its phone numbers, so
-- "Tracer 7 912 345 678" was kept as typed, readable by everyone. The
-- collector now removes them from that title too, and N.43's guard
-- (listings_a_strip_phone_numbers) covers the brand and the model as well,
-- whatever the source; the rows already stored are cleaned once.

-- Brand and model are required: one that was only a phone number is left
-- empty, not null (a missing one still fails as before).
create or replace function public.strip_phone_numbers()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  new.description := public.without_phone_numbers(new.description);
  new.variant := public.without_phone_numbers(new.variant);
  new.seller_name := public.without_phone_numbers(new.seller_name);
  if new.brand is not null then
    new.brand := coalesce(public.without_phone_numbers(new.brand), '');
  end if;
  if new.model is not null then
    new.model := coalesce(public.without_phone_numbers(new.model), '');
  end if;
  return new;
end;
$$;

revoke all on function public.strip_phone_numbers()
  from public, anon, authenticated;

-- Still "listings_a_": the first of the listing triggers (name order).
drop trigger listings_a_strip_phone_numbers on public.listings;
create trigger listings_a_strip_phone_numbers
  before insert or update of description, variant, seller_name, brand, model
  on public.listings
  for each row execute function public.strip_phone_numbers();

-- The rows already stored (the trigger cleans them).
update public.listings
set brand = brand,
    model = model
where brand ~ '[29][0-9 .-]{7,12}[0-9]'
   or model ~ '[29][0-9 .-]{7,12}[0-9]';
