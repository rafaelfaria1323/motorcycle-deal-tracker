-- "Escrever com IA" in "Mensagem para o vendedor" too (N.226; Rafael,
-- 2026-12-09, looked for it there): a new kind, 'first', the first message
-- with its questions and no offer. With the offer switched on the app asks
-- for the existing 'offer' kind. write_seller_message() is the merged
-- N.225 function with only 'first' added (its task and no amount).

alter table public.ai_seller_messages
  drop constraint ai_seller_messages_kind_check,
  add constraint ai_seller_messages_kind_check check (kind in
    ('first', 'offer', 'offer_again', 'last_offer', 'accept', 'walk_away', 'dealer'));

create or replace function public.write_seller_message(
  p_listing uuid,
  p_kind text,
  p_language text,
  p_amount numeric default null,
  p_counter numeric default null,
  p_cheaper_count integer default null,
  p_cheaper_from numeric default null,
  p_again boolean default false
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user     uuid := auth.uid();
  v_listing  public.listings;
  v_kept     text;
  v_facts    jsonb;
  v_task     text;
  v_language text;
  v_message  text;
begin
  perform public.require_account();

  if p_kind is null or p_kind not in
       ('first', 'offer', 'offer_again', 'last_offer', 'accept', 'walk_away', 'dealer') then
    raise exception 'Unknown message kind %', p_kind using errcode = '22023';
  end if;
  if p_language is null or p_language not in ('pt', 'en', 'es', 'fr', 'de', 'it') then
    raise exception 'Unknown language %', p_language using errcode = '22023';
  end if;
  if (p_kind in ('first', 'walk_away')) <> (p_amount is null)
     or p_amount not between 50 and 1000000
     or p_counter not between 50 and 1000000
     or p_cheaper_count not between 0 and 1000
     or p_cheaper_from not between 0 and 1000000 then
    raise exception 'Amount out of range' using errcode = '22023';
  end if;

  select * into v_listing from public.listings l where l.id = p_listing;
  if not found then
    raise exception 'Unknown ad %', p_listing using errcode = 'P0002';
  end if;

  if not coalesce(p_again, false) then
    select m.message into v_kept
    from public.ai_seller_messages m
    where m.user_id = v_user
      and m.listing_id = p_listing
      and m.kind = p_kind
      and m.language = p_language
      and m.amount is not distinct from p_amount
      and m.counter is not distinct from p_counter
      and m.message is not null
    order by m.created_at desc
    limit 1;
    if v_kept is not null then
      return jsonb_build_object('message', v_kept, 'cached', true);
    end if;
  end if;

  if (select count(*) from public.ai_seller_messages m
      where m.user_id = v_user
        and m.created_at > pg_catalog.now() - interval '1 day') >= 30 then
    raise exception 'Daily limit reached' using errcode = '54000';
  end if;

  v_facts := jsonb_strip_nulls(jsonb_build_object(
    'bike', pg_catalog.concat_ws(' ', v_listing.brand, v_listing.model,
                                 public.without_phone_numbers(v_listing.variant)),
    'year', v_listing.year,
    'mileage_km', v_listing.mileage,
    'asking_price_eur', public.asking_price(v_listing),
    'first_asking_price_eur', case when v_listing.initial_price >= 300
                                    and v_listing.initial_price <> v_listing.price
                                   then v_listing.initial_price end,
    'price_drops', nullif((
      select count(*) from (
        select h.price < lag(h.price) over (order by h.observed_at) as dropped
        from public.listing_price_history h
        where h.listing_id = p_listing) d
      where d.dropped), 0),
    'days_on_sale', (pg_catalog.now()::date
                     - coalesce(v_listing.published_at, v_listing.first_seen_at)::date),
    'put_up_again_after_an_earlier_ad', case when v_listing.relisted_from is not null
                                             then true end,
    'estimated_market_value_eur', round((v_listing.score_breakdown ->> 'market_price')::numeric),
    'seller', v_listing.seller_type::text,
    'location', v_listing.location,
    'service_book', v_listing.service_book,
    'previous_registrations', v_listing.registrations,
    'origin', v_listing.origin,
    'warranty_until', v_listing.warranty_until,
    'dealer_warranty_months', v_listing.dealer_warranty_months,
    'signals_in_text', to_jsonb(v_listing.text_signals),
    'extras_in_text', to_jsonb(v_listing.text_extras),
    'description', left(public.without_phone_numbers(v_listing.description), 1500),
    'cheaper_similar_ads', p_cheaper_count,
    'cheapest_similar_eur', p_cheaper_from,
    'issues_found_at_viewing', (
      select jsonb_agg(jsonb_strip_nulls(jsonb_build_object(
               'item', c.key,
               'note', left(public.without_phone_numbers(c.value ->> 'note'), 200))))
      from public.listing_favourites f,
           jsonb_each(f.checklist) c
      where f.user_id = v_user
        and f.listing_id = p_listing
        and c.value ->> 'mark' = 'issue')
  ));

  v_language := case p_language
    when 'pt' then 'European Portuguese (Portugal, not Brazil), addressing the seller formally as "você" or without a pronoun, never "tu"'
    when 'en' then 'British English'
    when 'es' then 'Spanish (Spain)'
    when 'fr' then 'French'
    when 'de' then 'German, addressing the seller as "Sie"'
    when 'it' then 'Italian' end;

  v_task := case p_kind
    when 'first' then
      'First message to the seller: say you are interested, ask whether it is still for sale and when and where you could see it, and ask only what the facts leave open. No amount.'
    when 'offer' then pg_catalog.format(
      'First message to the seller: show interest, ask only what the facts leave open, and offer %s EUR.', round(p_amount)::bigint)
    when 'offer_again' then pg_catalog.format(
      'The seller turned down the first offer. Raise it to %s EUR, briefly saying why it is a fair price.', round(p_amount)::bigint)
    when 'last_offer' then pg_catalog.format(
      'Final offer of %s EUR: friendly but clear that it is the most you can pay.', round(p_amount)::bigint)
    when 'accept' then pg_catalog.format(
      'Accept the price of %s EUR and ask when and where to see the bike and complete the purchase, with the papers (registration transfer).', round(p_amount)::bigint)
    when 'walk_away' then
      'Thank the seller and say you will not go ahead at that price, leaving the door open if the price changes. No amount.'
    when 'dealer' then pg_catalog.format(
      'Message to a dealer: offer %s EUR and ask what they include: a service before delivery, the warranty, the registration transfer paid, and new tyres if the bike is old or has many km and the ad does not say they are new.', round(p_amount)::bigint)
  end;
  if p_counter is not null then
    v_task := v_task || pg_catalog.format(' The seller has asked for %s EUR.', round(p_counter)::bigint);
  end if;

  v_message := public.gemini_generate(
    'You write the messages a private buyer sends to the seller of a used motorcycle '
    || 'in Portugal through the chat of OLX or Standvirtual. Write in ' || v_language || '. '
    || 'Plain text only: no subject, no markdown, no placeholders in brackets, no signature. '
    || 'At most 90 words, polite, natural and direct. Use only the facts given and never '
    || 'invent any. Write every amount exactly as given, in euros, in the language''s usual format. '
    || 'Ask at most three questions, and only about what the facts and the description do not '
    || 'already answer (for example service history, owners, papers, tyres and chain, falls, '
    || 'why it is for sale). When the facts give reasons for a lower price (price drops, a long '
    || 'time on sale, cheaper similar ads, issues found at the viewing, a price above the '
    || 'estimated value), use at most two of them, briefly and without being rude.',
    v_task || E'\n\nFacts about the ad (JSON):\n' || v_facts::text
  );

  insert into public.ai_seller_messages
    (user_id, listing_id, kind, language, amount, counter, message)
  values (v_user, p_listing, p_kind, p_language, p_amount, p_counter, left(v_message, 4000));

  -- A failure is returned, not raised, so its row stays and counts.
  return jsonb_build_object('message', left(v_message, 4000), 'cached', false);
end;
$$;

