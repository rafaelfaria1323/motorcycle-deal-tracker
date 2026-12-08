-- How right the photo hints are, and better descriptions for them (N.222).
--
-- The image model's hints (P.2) were never measured, and their
-- descriptions took a naked bike's exposed engine for "missing parts" and
-- a chain or an exhaust up close for rust. tool/photo_examine.py now has
-- new descriptions (its LABELS_VERSION, 'v2'), and each photo's stored
-- embedding lets bin/photos.dart score it again without downloading it:
--
-- * listing_photo_features.labels: which descriptions scored the photo
--   (null: P.2's first ones). store_photo_features keeps each photo's
--   `labels` (none from the collector on main before this merge: null).
-- * photo_features_to_rescore(model, labels, limit): the stored photos
--   scored with other descriptions, live listings first (collector only).
-- * store_photo_rescores(model, labels, rows): their new scores, then the
--   listings' hints again (collector only).
-- * photo_hint_report(): admins only, for "Estado da recolha": the photos
--   examined by descriptions, how many each hint fires on (share >= 0.5,
--   as photo_hint_codes) and how the admins marked those, the photos
--   marked as a problem the hints caught and those marked fine they
--   flagged, and the classifier trained on the marks (P.3).

alter table public.listing_photo_features add column labels text;

comment on column public.listing_photo_features.labels is
  'Which descriptions of tool/photo_examine.py scored the photo (LABELS_VERSION; null: P.2''s first ones).';

create or replace function public.store_photo_features(p_model text, p_listings jsonb)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_ids uuid[] := array(select (e ->> 'id')::uuid from jsonb_array_elements(p_listings) e);
  n integer;
begin
  delete from public.listing_photo_features
  where listing_id = any (v_ids);

  insert into public.listing_photo_features (listing_id, photo, model, scores, features, labels)
  select (e ->> 'id')::uuid, (p ->> 'photo')::smallint, p_model,
         coalesce(p -> 'scores', '{}'), decode(p ->> 'features', 'base64'),
         p ->> 'labels'
  from jsonb_array_elements(p_listings) e
  cross join lateral jsonb_array_elements(coalesce(e -> 'photos', '[]')) p
  on conflict (listing_id, photo) do nothing;

  update public.listings
  set photos_examined_at = now()
  where id = any (v_ids);
  get diagnostics n = row_count;

  perform public.refresh_photo_hints(v_ids);
  return n;
end;
$$;

revoke all on function public.store_photo_features(text, jsonb) from public, anon, authenticated;

create function public.photo_features_to_rescore(p_model text, p_labels text, p_limit integer)
returns table (listing_id uuid, photo smallint, features text)
language sql
stable
security definer
set search_path = ''
as $$
  select f.listing_id, f.photo, encode(f.features, 'base64')
  from public.listing_photo_features f
  join public.listings l on l.id = f.listing_id
  where f.model = p_model
    and f.features is not null
    and f.labels is distinct from p_labels
  order by l.status in ('active', 'price_changed') desc, f.listing_id, f.photo
  limit greatest(p_limit, 0)
$$;

revoke all on function public.photo_features_to_rescore(text, text, integer)
  from public, anon, authenticated;

create function public.store_photo_rescores(p_model text, p_labels text, p_rows jsonb)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_ids uuid[];
  n integer;
begin
  with updated as (
    update public.listing_photo_features f
    set scores = r -> 'scores', labels = p_labels
    from jsonb_array_elements(coalesce(p_rows, '[]')) r
    where f.model = p_model
      and f.listing_id = (r ->> 'listing_id')::uuid
      and f.photo = (r ->> 'photo')::smallint
      and jsonb_typeof(r -> 'scores') = 'object'
    returning f.listing_id
  )
  select count(*)::integer, array_agg(distinct listing_id) into n, v_ids from updated;

  perform public.refresh_photo_hints(coalesce(v_ids, '{}'));
  return n;
end;
$$;

revoke all on function public.store_photo_rescores(text, text, jsonb)
  from public, anon, authenticated;

create function public.photo_hint_report()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_report jsonb;
begin
  perform public.require_admin();

  with marks as (
    -- As photo_training_set: current admins only, a disagreement is a
    -- problem.
    select m.listing_id, m.photo, bool_or(m.problem) as problem
    from public.photo_marks m
    join public.app_admins a on a.user_id = m.user_id
    group by m.listing_id, m.photo
  ),
  photos as (
    select f.listing_id, f.photo, coalesce(f.labels, 'v1') as labels,
           mk.problem,
           array(
             select s.key from jsonb_each(f.scores) s
             where s.key not in ('ok', 'other')
               and jsonb_typeof(s.value) = 'number'
               and (s.value #>> '{}')::numeric >= 0.5
           ) as hints
    from public.listing_photo_features f
    left join marks mk on mk.listing_id = f.listing_id and mk.photo = f.photo
  ),
  by_labels as (
    select coalesce(jsonb_agg(jsonb_build_object('labels', labels, 'photos', n)
                              order by n desc, labels), '[]') as j
    from (select labels, count(*)::integer as n from photos group by labels) x
  ),
  by_code as (
    select coalesce(jsonb_agg(jsonb_build_object(
             'code', code, 'photos', n,
             'marked_problem', problems, 'marked_fine', fine)
           order by n desc, code), '[]') as j
    from (
      select h.code, count(*)::integer as n,
             count(*) filter (where p.problem)::integer as problems,
             count(*) filter (where not p.problem)::integer as fine
      from photos p
      cross join lateral unnest(p.hints) h(code)
      group by h.code
    ) x
  ),
  marked as (
    select count(*) filter (where problem)::integer as problems,
           count(*) filter (where problem and cardinality(hints) > 0)::integer as caught,
           count(*) filter (where not problem)::integer as fine,
           count(*) filter (where not problem and cardinality(hints) > 0)::integer as flagged
    from photos
    where problem is not null
  )
  select jsonb_build_object(
    'photos', (select count(*)::integer from photos),
    'labels', (select j from by_labels),
    'codes', (select j from by_code),
    'marked_problem', m.problems,
    'problem_caught', m.caught,
    'marked_fine', m.fine,
    'fine_flagged', m.flagged,
    'classifier', (
      select jsonb_build_object('samples', c.samples, 'problems', c.problems,
                                'accuracy', c.accuracy, 'trained_at', c.trained_at)
      from public.photo_classifiers c
      order by c.trained_at desc
      limit 1
    )
  )
  into v_report
  from marked m;

  return v_report;
end;
$$;

revoke all on function public.photo_hint_report() from public, anon, authenticated;
grant execute on function public.photo_hint_report() to authenticated;
