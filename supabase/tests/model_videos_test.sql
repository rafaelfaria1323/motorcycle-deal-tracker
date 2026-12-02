-- The guides' videos (N.164): the searches due are the owned models' (never
-- asked or asked over 30 days ago, oldest first), a search's outcome
-- replaces the row, bad values are refused, accounts read them and
-- YouTube's requests are counted.
insert into auth.users (id, email, is_anonymous) values
  ('00000000-0000-0000-0000-0000000000a1', 'owner@example.com', false);

do $$
declare
  v_mt07 uuid := (select id from public.motorcycles where slug = 'yamaha-mt-07');
  v_r7 uuid := (select id from public.motorcycles where slug = 'yamaha-r7');
  r record;
begin
  assert (select count(*) from public.model_videos_to_check()) = 0,
    'no owned bike, nothing to search';

  insert into public.owned_bikes (user_id, motorcycle_id, year)
  values ('00000000-0000-0000-0000-0000000000a1', v_mt07, 2022);
  assert (select count(*) from public.model_videos_to_check(30, 100)) = 18,
    'nine guides in two languages for the owned model only';
  assert not exists (select 1 from public.model_videos_to_check(30, 100)
                     where motorcycle_id = v_r7), 'not the models nobody owns';
  select * into r from public.model_videos_to_check(30, 1);
  assert r.guide = 'chain' and r.language = 'pt' and r.brand = 'Yamaha', r::text;

  perform public.store_model_video(v_mt07, 'chain', 'pt', jsonb_build_object(
    'video_id', 'dQw4w9WgXcQ', 'title', 'MT-07 chain', 'channel', 'Garage',
    'duration_seconds', 610));
  perform public.store_model_video(v_mt07, 'oil', 'pt', null);
  assert (select count(*) from public.model_videos_to_check(30, 100)) = 16,
    'the stored searches are no longer due';

  -- Asked 40 days ago: due again, before those never asked? No: never
  -- asked first, then the oldest.
  update public.model_videos set checked_at = now() - interval '40 days'
  where motorcycle_id = v_mt07 and guide = 'chain' and language = 'pt';
  assert (select count(*) from public.model_videos_to_check(30, 100)) = 17,
    'an old search is due again';
  assert (select guide from public.model_videos_to_check(30, 100) offset 16 limit 1)
    = 'chain', 'never asked before asked long ago';

  -- None found this time: the old video goes, the row stays as asked.
  perform public.store_model_video(v_mt07, 'chain', 'pt', null);
  select * into r from public.model_videos
  where motorcycle_id = v_mt07 and guide = 'chain' and language = 'pt';
  assert r.video_id is null and r.title is null and r.channel is null
         and r.duration_seconds is null and r.checked_at = now(), r::text;

  -- A long title is cut to the column's limit.
  perform public.store_model_video(v_mt07, 'tyres', 'en', jsonb_build_object(
    'video_id', 'abcdefghij_', 'title', repeat('x', 300), 'channel', 'C',
    'duration_seconds', 300));
  assert (select char_length(title) from public.model_videos
          where guide = 'tyres' and language = 'en') = 200, 'title cut';

  begin
    perform public.store_model_video(v_mt07, 'chain', 'en', jsonb_build_object(
      'video_id', 'not a video id', 'title', 'x'));
    assert false, 'a bad video id was stored';
  exception when check_violation then null;
  end;
  begin
    perform public.store_model_video(v_mt07, 'wheelie', 'en', null);
    assert false, 'an unknown guide was stored';
  exception when check_violation then null;
  end;
  begin
    perform public.store_model_video(v_mt07, 'chain', 'fr', null);
    assert false, 'an unknown language was stored';
  exception when check_violation then null;
  end;

  perform public.record_api_usage('youtube', 101);
  assert (select requests from public.api_usage where service = 'youtube') = 101,
    'YouTube requests counted';
end $$;

-- Accounts read the videos; the functions are the collector's only.
set local role authenticated;
set local test.jwt = '{"is_anonymous": false}';
set local test.uid = '00000000-0000-0000-0000-0000000000a1';
do $$
begin
  assert (select count(*) from public.model_videos) = 3, 'accounts read them';
  begin
    perform public.model_videos_to_check();
    assert false, 'an account listed the searches';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.store_model_video(gen_random_uuid(), 'chain', 'pt', null);
    assert false, 'an account stored a video';
  exception when insufficient_privilege then null;
  end;
end $$;

set local role anon;
do $$
begin
  assert (select count(*) from public.model_videos) = 0, 'not without an account';
end $$;

-- N.165: the re-check migration's update makes every stored search due
-- again and keeps its video until the next run replaces it (the MT-07 is
-- owned since the first block).
reset role;
do $$
declare
  v_mt07 uuid := (select id from public.motorcycles where slug = 'yamaha-mt-07');
begin
  perform public.store_model_video(v_mt07, 'chain', 'en', jsonb_build_object(
    'video_id', 'dQw4w9WgXcQ', 'title', 'MT-07 chain #shorts',
    'channel', 'Garage', 'duration_seconds', 50));
  assert not exists (select 1 from public.model_videos_to_check(30, 100)
                     where guide = 'chain' and language = 'en'),
    'just searched, not due';

  update public.model_videos
  set checked_at = timestamptz '2000-01-01 00:00:00+00'
  where checked_at > timestamptz '2000-01-01 00:00:00+00';

  assert exists (select 1 from public.model_videos_to_check(30, 100)
                 where guide = 'chain' and language = 'en'),
    'due again after the re-check';
  assert (select video_id from public.model_videos
          where motorcycle_id = v_mt07 and guide = 'chain' and language = 'en')
    = 'dQw4w9WgXcQ', 'the video stays until the next run';
end $$;
