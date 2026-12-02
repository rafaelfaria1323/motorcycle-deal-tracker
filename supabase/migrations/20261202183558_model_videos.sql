-- The maintenance guides' videos (N.164): one YouTube video per catalog
-- model, guide and language, chosen each week by the collector's video
-- step (YouTube Data API, env YOUTUBE_API_KEY; rules, no AI) for the
-- models an account owns, searched again after 30 days, and played inside
-- the guides of "A minha mota". A row without a video is a search that
-- found none good enough (asked again after the same 30 days). Only a
-- video's public facts are kept: its id, title, channel and length.
create table public.model_videos (
  motorcycle_id uuid not null
    references public.motorcycles (id) on delete cascade,
  -- The app's MaintenanceGuide names (database_mirror_test.dart).
  guide text not null check (guide in (
    'chain', 'oil', 'tyres', 'brakes', 'coolant', 'battery', 'airFilter',
    'service', 'valves')),
  language text not null check (language in ('pt', 'en')),
  video_id text check (video_id ~ '^[A-Za-z0-9_-]{11}$'),
  title text check (char_length(title) between 1 and 200),
  channel text check (char_length(channel) between 1 and 100),
  duration_seconds integer check (duration_seconds between 1 and 7200),
  checked_at timestamptz not null default now(),
  primary key (motorcycle_id, guide, language),
  constraint model_videos_found check (
    (video_id is null) = (title is null)
    and (video_id is not null or (channel is null and duration_seconds is null)))
);

alter table public.model_videos enable row level security;

create policy "Guide videos are readable by accounts"
  on public.model_videos
  for select
  to authenticated
  using (true);

-- The (model, guide, language) searches due: never asked, or asked more
-- than p_days ago, for the models some account owns; the oldest first, at
-- most p_limit (each search costs 100 of YouTube's 10,000 daily units).
create function public.model_videos_to_check(
  p_days integer default 30,
  p_limit integer default 60
)
returns table (
  motorcycle_id uuid,
  brand text,
  model text,
  aliases text[],
  guide text,
  language text
)
language sql
stable
security definer
set search_path = ''
as $$
  select m.id, m.brand, m.model, m.aliases, g.guide, l.language
  from public.motorcycles m
  cross join unnest(array[
    'chain', 'oil', 'tyres', 'brakes', 'coolant', 'battery', 'airFilter',
    'service', 'valves']) with ordinality g(guide, n)
  cross join unnest(array['pt', 'en']) with ordinality l(language, n)
  left join public.model_videos v
    on v.motorcycle_id = m.id and v.guide = g.guide and v.language = l.language
  where exists (select 1 from public.owned_bikes o where o.motorcycle_id = m.id)
    and (v.checked_at is null
         or v.checked_at < pg_catalog.now() - pg_catalog.make_interval(days => p_days))
  order by v.checked_at nulls first, m.brand, m.model, g.n, l.n
  limit greatest(p_limit, 0);
$$;

revoke all on function public.model_videos_to_check(integer, integer)
  from public, anon, authenticated;
grant execute on function public.model_videos_to_check(integer, integer)
  to service_role;

-- One search's outcome (p_video null: none found): replaces the row, so the
-- same search stored twice changes nothing but the time.
create function public.store_model_video(
  p_motorcycle_id uuid,
  p_guide text,
  p_language text,
  p_video jsonb
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id text := p_video ->> 'video_id';
begin
  insert into public.model_videos as v
    (motorcycle_id, guide, language, video_id, title, channel,
     duration_seconds, checked_at)
  values (
    p_motorcycle_id, p_guide, p_language, v_id,
    case when v_id is not null then left(p_video ->> 'title', 200) end,
    case when v_id is not null then nullif(left(p_video ->> 'channel', 100), '') end,
    case when v_id is not null then (p_video ->> 'duration_seconds')::integer end,
    pg_catalog.now())
  on conflict (motorcycle_id, guide, language) do update
    set video_id = excluded.video_id,
        title = excluded.title,
        channel = excluded.channel,
        duration_seconds = excluded.duration_seconds,
        checked_at = excluded.checked_at;
end;
$$;

revoke all on function public.store_model_video(uuid, text, text, jsonb)
  from public, anon, authenticated;
grant execute on function public.store_model_video(uuid, text, text, jsonb)
  to service_role;

-- YouTube's requests are counted with the other APIs' (N.101).
alter table public.api_usage
  drop constraint api_usage_service_check,
  add constraint api_usage_service_check
    check (service in ('api_ninjas', 'gemini', 'youtube'));

create or replace function public.api_usage()
returns table (
  service text,
  month_requests integer,
  last_month_requests integer,
  last_used_on date
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_month date := date_trunc('month', now() at time zone 'Europe/Lisbon')::date;
begin
  perform public.require_admin();
  return query
  select s.service,
         coalesce(sum(u.requests) filter (where u.day >= v_month), 0)::integer,
         coalesce(sum(u.requests) filter (
           where u.day >= v_month - interval '1 month' and u.day < v_month), 0)::integer,
         max(u.day)
  from unnest(array['api_ninjas', 'gemini', 'youtube']) s(service)
  left join public.api_usage u on u.service = s.service
  group by s.service
  order by s.service;
end;
$$;
