-- An account that follows no model sees every collected one (N.159).
-- Ofertas showed a signed-in account only its own models, so an account
-- that stopped following its last one (Rafael bought his bike,
-- 2026-12-02) saw "Ainda não há ofertas" though the collection goes on
-- for the other accounts' models. Now it sees what an anonymous session
-- sees: every collected model from its collected year. Following one
-- model again narrows the list to its own as before. Only the lists
-- change: "Modelos acompanhados", saved searches and alerts still follow
-- the account's own models (tracked_by_me, owner_tracks).
create or replace function public.in_my_models(l public.listings)
returns boolean
language sql
stable
set search_path = ''
as $$
  select case
    when coalesce((auth.jwt() ->> 'is_anonymous')::boolean, true)
      or not exists (select 1 from public.user_models u
                     where u.user_id = auth.uid() and u.tracked)
    then exists (select 1 from public.motorcycles m
                 where m.id = l.motorcycle_id
                   and m.is_active
                   and (l.year is null or l.year >= m.min_year))
    else exists (select 1 from public.user_models u
                 where u.user_id = auth.uid()
                   and u.motorcycle_id = l.motorcycle_id
                   and u.tracked
                   and (l.year is null or l.year >= u.min_year)
                   and (l.year is null or u.max_year is null
                        or l.year <= u.max_year))
  end
$$;

-- The models those lists offer (Ofertas' model filter, "Mercado por
-- modelo"): the ones the account follows or, while it follows none (or
-- for an anonymous session), every collected one, so the filter matches
-- the list. tracked_by_me stays the account's own choice for "Modelos
-- acompanhados".
create function public.in_my_lists(m public.motorcycles)
returns boolean
language sql
stable
set search_path = ''
as $$
  select case
    when coalesce((auth.jwt() ->> 'is_anonymous')::boolean, true)
      or not exists (select 1 from public.user_models u
                     where u.user_id = auth.uid() and u.tracked)
    then m.is_active
    else exists (select 1 from public.user_models u
                 where u.user_id = auth.uid()
                   and u.motorcycle_id = m.id
                   and u.tracked)
  end
$$;
