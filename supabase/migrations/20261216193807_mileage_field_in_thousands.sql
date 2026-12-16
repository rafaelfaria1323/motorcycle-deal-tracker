-- Some sellers type the mileage in thousands in the site's field: an OLX
-- CBR650R of 2024 showed "22 km" while its description said "22.000 km",
-- and was compared with the market as a 22 km bike (Deal Score 93). When
-- the field holds 1-999 km and the description's mileage is that number in
-- thousands (22 -> 22 000 to 22 999 km), the description wins and
-- mileage_from_text says so (the app's "(lido na descrição)"). Any other
-- disagreement still leaves the ad's own field (N.235).

-- True when a field's mileage is the text's mileage written in thousands.
create function public.mileage_in_thousands(p_field integer, p_text integer)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select coalesce(p_field between 1 and 999 and p_text / 1000 = p_field, false)
$$;

revoke all on function public.mileage_in_thousands(integer, integer)
  from public, anon, authenticated;

-- Fills an empty mileage from the description, on insert (OLX's results
-- hold the description) and when the description arrives or changes
-- (Standvirtual's listing page, apply_listing_details). A mileage read
-- from the text is read again when the text changes. A field written in
-- thousands takes the text's mileage too.
create or replace function public.fill_mileage_from_text()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_text integer;
begin
  if new.mileage is null or new.mileage_from_text then
    new.mileage := public.mileage_in_text(new.description);
    new.mileage_from_text := new.mileage is not null;
  elsif new.mileage between 1 and 999 then
    v_text := public.mileage_in_text(new.description);
    if public.mileage_in_thousands(new.mileage, v_text) then
      new.mileage := v_text;
      new.mileage_from_text := true;
    end if;
  end if;
  return new;
end;
$$;

revoke all on function public.fill_mileage_from_text()
  from public, anon, authenticated;

-- As before, but a field in thousands that the text already corrected is
-- not an edit: without this every import would write the field again and
-- the trigger would correct it again.
create or replace function public.apply_listing_facts(p_source text, p_facts jsonb)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  n integer;
begin
  -- Marks belong to the photos they were made on.
  delete from public.photo_marks k
  using public.listings l, jsonb_to_recordset(p_facts) as f(
    source_listing_id text,
    images            text[]
  )
  where k.listing_id = l.id
    and l.source = p_source
    and l.source_listing_id = f.source_listing_id
    and cardinality(f.images) > 0
    and f.images[1:3] is distinct from l.images[1:3];

  update public.listings l
  set year        = coalesce(f.year, l.year),
      mileage     = coalesce(f.mileage, l.mileage),
      mileage_from_text = l.mileage_from_text and f.mileage is null,
      variant     = coalesce(f.variant, l.variant),
      description = coalesce(f.description, l.description),
      location    = coalesce(f.location, l.location),
      images      = case when f.new_photos then f.images else l.images end,
      photos_hashed_at = case
        when f.new_photos and f.images[1:3] is distinct from l.images[1:3]
        then null else l.photos_hashed_at end,
      photos_examined_at = case
        when f.new_photos and f.images[1:3] is distinct from l.images[1:3]
        then null else l.photos_examined_at end,
      photos_examined_all_at = case
        when f.new_photos then null else l.photos_examined_all_at end
  from (
    -- As the phone-number trigger stores them, so an unchanged text
    -- compares equal.
    select r.source_listing_id, r.year, r.mileage,
           public.without_phone_numbers(r.variant) as variant,
           public.without_phone_numbers(r.description) as description,
           r.location, r.images,
           coalesce(cardinality(r.images) > 0
                    and r.images is distinct from s.images, false) as new_photos
    from jsonb_to_recordset(p_facts) as r(
      source_listing_id text,
      year              smallint,
      mileage           integer,
      variant           text,
      description       text,
      location          text,
      images            text[]
    )
    left join public.listings s
      on s.source = p_source and s.source_listing_id = r.source_listing_id
  ) f
  where l.source = p_source
    and l.source_listing_id = f.source_listing_id
    and (   (f.year is not null and f.year is distinct from l.year)
         or (f.mileage is not null
             and (f.mileage is distinct from l.mileage or l.mileage_from_text)
             and not (l.mileage_from_text
                      and public.mileage_in_thousands(f.mileage, l.mileage)))
         or (f.variant is not null and f.variant is distinct from l.variant)
         or (f.description is not null
             and f.description is distinct from l.description)
         or (f.location is not null and f.location is distinct from l.location)
         or f.new_photos);

  get diagnostics n = row_count;
  return n;
end;
$$;

-- The listings already stored (the next run scores them again; the
-- trigger corrects the mileage).
update public.listings
set mileage = mileage
where mileage between 1 and 999
  and not mileage_from_text
  and public.mileage_in_thousands(mileage, public.mileage_in_text(description));
