-- The ads no catalog model recognised, by the words they start with (N.231):
-- "Estado da recolha" lists the most common for admins, and the app offers
-- to add the words as another name of the closest model of the same brand
-- (set_model_details; the next run's rematch_listings applies it). Only
-- live, non-duplicate ads of a brand the catalog has; the words are the
-- site's model, or an OLX ad's title, without the brand (phone numbers are
-- already removed on the way in, N.153).
create function public.unmatched_titles(p_limit integer default 20)
returns table (brand text, title text, ads integer, example text)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform public.require_admin();

  return query
  with live as (
    select l.brand, l.model, l.last_seen_at,
           public.name_key(l.brand) as brand_key,
           regexp_split_to_array(
             btrim(regexp_replace(lower(normalize(l.model, NFC)), '[^[:alnum:]]+', ' ', 'g')),
             ' ') as words
    from public.listings l
    where l.motorcycle_id is null
      and l.duplicate_of is null
      and l.status in ('active', 'price_changed')
  ), heads as (
    -- Without the brand at the start, in one word or two ("MV Agusta").
    select v.brand, v.model, v.last_seen_at, v.brand_key,
           array_to_string((case
             when v.words[1] = v.brand_key then v.words[2:]
             when v.words[1] || coalesce(v.words[2], '') = v.brand_key then v.words[3:]
             else v.words
           end)[1:3], ' ') as head
    from live v
    where exists (select 1 from public.motorcycles m
                  where public.name_key(m.brand) = v.brand_key)
  )
  select min(h.brand), h.head, count(*)::integer,
         (array_agg(h.model order by h.last_seen_at desc))[1]
  from heads h
  where h.head <> ''
  group by h.brand_key, h.head
  order by count(*) desc, h.head
  limit least(greatest(coalesce(p_limit, 20), 1), 50);
end;
$$;

revoke all on function public.unmatched_titles(integer) from public, anon, authenticated;
grant execute on function public.unmatched_titles(integer) to authenticated;
