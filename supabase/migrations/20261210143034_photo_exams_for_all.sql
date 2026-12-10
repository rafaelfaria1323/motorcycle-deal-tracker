-- Every photo of every new ad shown to the image model, not only the first 3
-- (N.227; Rafael, 2026-12-10: "All photos, let's see what happens").
-- The photo step still reads the first 3 photos of each waiting ad first
-- (fingerprints and hints, as before) and the ads someone asked for
-- (P.4); in the time left of its 5 minutes it reads every photo, up to 30,
-- of ads whose first ones were already examined, newest first. The CDN's
-- pace and the step's time limit are unchanged.

-- The ads waiting for the rest of their photos: live, of a followed model,
-- the first photos examined, more than those and not yet every one; the
-- ones someone asked for are listings_awaiting_photo_exam's.
create function public.listings_awaiting_full_exam(
  p_limit integer,
  p_photos integer,
  p_examined integer
) returns table (id uuid, images text[])
language sql
stable
security definer
set search_path = ''
as $$
  select l.id, l.images[1:p_photos]
  from public.listings l
  join public.motorcycles m on m.id = l.motorcycle_id and m.is_active
  where l.photos_examined_at is not null
    and l.photos_examined_all_at is null
    and l.photo_exam_requested_at is null
    and l.status in ('active', 'price_changed')
    and cardinality(l.images) > p_examined
  order by l.duplicate_of is null desc, l.first_seen_at desc, l.id
  limit p_limit
$$;

revoke all on function public.listings_awaiting_full_exam(integer, integer, integer)
  from public, anon, authenticated;

-- Marks every photo examined for any ad given, asked for or not; an ad
-- already marked and not asked for again counts once.
create or replace function public.finish_photo_exams(p_listings uuid[])
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  n integer;
begin
  update public.listings
  set photos_examined_all_at = now(),
      photo_exam_requested_at = null
  where id = any (p_listings)
    and (photo_exam_requested_at is not null
         or photos_examined_all_at is null);
  get diagnostics n = row_count;
  return n;
end;
$$;
