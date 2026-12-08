-- Photo hints scored again with new descriptions, and the admins' report
-- on them (20261208202740_photo_hint_labels.sql, N.222).
update public.motorcycles set is_active = true where slug = 'yamaha-mt-07';

insert into auth.users (id, email, created_at, is_anonymous) values
  ('00000000-0000-0000-0000-0000000000a1', 'owner@example.com', now() - interval '2 days', false),
  ('00000000-0000-0000-0000-0000000000b1', 'friend@example.com', now(), false);
insert into public.app_admins (user_id) values ('00000000-0000-0000-0000-0000000000a1');

insert into public.listings (source, source_listing_id, url, motorcycle_id, brand, model,
                             year, mileage, price, description, seller_type, images, status)
select 'olx', v.sid, 'https://x/' || v.sid, m.id, m.brand, m.model,
       2020, 10000, 6000, 'Mota.', 'private', array['https://img/' || v.sid || '/1'],
       v.status::public.listing_status
from public.motorcycles m
join (values ('live', 'active'), ('gone', 'removed')) v(sid, status) on true
where m.slug = 'yamaha-mt-07';

do $$
declare
  v_live uuid := (select id from public.listings where source_listing_id = 'live');
  v_gone uuid := (select id from public.listings where source_listing_id = 'gone');
  v_rows jsonb;
begin
  -- The collector on main sends no labels (null); the new one its version.
  perform public.store_photo_features('clip-test', jsonb_build_array(
    jsonb_build_object('id', v_gone, 'photos', jsonb_build_array(
      jsonb_build_object('photo', 0, 'scores', '{"missing_parts": 0.6, "ok": 0.4}'::jsonb,
                         'features', 'AQI='))),
    jsonb_build_object('id', v_live, 'photos', jsonb_build_array(
      jsonb_build_object('photo', 0, 'scores', '{"rust": 0.7, "ok": 0.3}'::jsonb,
                         'features', 'AwQ='),
      jsonb_build_object('photo', 1, 'scores', '{"ok": 0.9, "other": 0.1}'::jsonb,
                         'features', 'BQY=', 'labels', 'v2')))));
  assert (select labels from public.listing_photo_features
          where listing_id = v_live and photo = 1) = 'v2', 'the labels kept';
  assert (select labels is null from public.listing_photo_features
          where listing_id = v_gone), 'none sent: null';

  -- Those scored with other descriptions, live listings first; the limit.
  assert array(select listing_id from public.photo_features_to_rescore('clip-test', 'v2', 10))
         = array[v_live, v_gone], 'live first, v2 left out';
  assert (select features from public.photo_features_to_rescore('clip-test', 'v2', 1)) = 'AwQ=',
    'the stored embedding';
  assert not exists (select 1 from public.photo_features_to_rescore('other-model', 'v2', 10)),
    'another model''s photos are not these';

  -- New scores: the naked bike is fine now, the hints follow.
  v_rows := jsonb_build_array(
    jsonb_build_object('listing_id', v_live, 'photo', 0,
                       'scores', '{"rust": 0.2, "ok": 0.8}'::jsonb),
    jsonb_build_object('listing_id', v_gone, 'photo', 0,
                       'scores', '{"missing_parts": 0.1, "ok": 0.9}'::jsonb),
    jsonb_build_object('listing_id', v_gone, 'photo', 2,
                       'scores', '{"crashed": 0.9}'::jsonb),
    jsonb_build_object('listing_id', v_live, 'photo', 1, 'scores', 'null'::jsonb));
  assert public.store_photo_rescores('clip-test', 'v2', v_rows) = 2,
    'the two stored photos with scores';
  assert (select photo_hints from public.listings where id = v_live) = '[]', 'no hint left';
  assert (select photo_hints from public.listings where id = v_gone) = '[]', 'nor here';
  assert not exists (select 1 from public.photo_features_to_rescore('clip-test', 'v2', 10)),
    'all done';
  assert public.store_photo_rescores('clip-test', 'v2', '[]') = 0, 'nothing';
end $$;

-- The report: admins only.
set local role authenticated;
set local test.jwt = '{"is_anonymous": false}';
set local test.uid = '00000000-0000-0000-0000-0000000000b1';
do $$
begin
  begin
    perform public.photo_hint_report();
    assert false, 'a non-admin read the report';
  exception when sqlstate '42501' then null;
  end;
end $$;

reset role;
do $$
declare
  v_live uuid := (select id from public.listings where source_listing_id = 'live');
  v_gone uuid := (select id from public.listings where source_listing_id = 'gone');
begin
  update public.listing_photo_features
  set scores = '{"rust": 0.7, "ok": 0.3}', labels = null
  where listing_id = v_live and photo = 0;
  update public.listing_photo_features
  set scores = '{"rust": 0.6, "scratches": 0.3, "ok": 0.1}'
  where listing_id = v_gone and photo = 0;
  insert into public.photo_marks (user_id, listing_id, photo, problem) values
    ('00000000-0000-0000-0000-0000000000a1', v_live, 0, false),   -- flagged, fine
    ('00000000-0000-0000-0000-0000000000a1', v_gone, 0, true),    -- flagged, a problem
    ('00000000-0000-0000-0000-0000000000a1', v_live, 1, true),    -- missed
    ('00000000-0000-0000-0000-0000000000b1', v_live, 1, false);   -- not an admin
  insert into public.photo_classifiers (model, weights, bias, samples, problems, accuracy, marks_key)
  values ('clip-test', '{0, 0}', 0, 24, 11, 0.75, 'k');
end $$;

set local role authenticated;
set local test.uid = '00000000-0000-0000-0000-0000000000a1';
do $$
declare
  r jsonb := public.photo_hint_report();
begin
  assert (r ->> 'photos')::int = 3, r::text;
  assert r -> 'labels' = '[{"labels": "v2", "photos": 2}, {"labels": "v1", "photos": 1}]', r::text;
  assert r -> 'codes' = '[{"code": "rust", "photos": 2, "marked_problem": 1, "marked_fine": 1}]',
    r::text;
  assert (r ->> 'marked_problem')::int = 2 and (r ->> 'problem_caught')::int = 1, r::text;
  assert (r ->> 'marked_fine')::int = 1 and (r ->> 'fine_flagged')::int = 1, r::text;
  assert (r -> 'classifier' ->> 'samples')::int = 24
         and (r -> 'classifier' ->> 'accuracy')::numeric = 0.75, r::text;
end $$;
