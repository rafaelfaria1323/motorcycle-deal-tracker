-- The guides' videos picked again under the tighter rules (N.165): the
-- first run (2026-12-02) kept Shorts and videos about a fault, a price or
-- an A2 restriction. Every stored search is made due at once, so the next
-- "Guide videos" run asks again; a row keeps its video until that run
-- replaces it (or finds none), so the guides never go empty meanwhile.
update public.model_videos
set checked_at = timestamptz '2000-01-01 00:00:00+00'
where checked_at > timestamptz '2000-01-01 00:00:00+00';
