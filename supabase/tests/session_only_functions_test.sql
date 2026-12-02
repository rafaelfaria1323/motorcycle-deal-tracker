-- N.140: the functions that read many ads need a session: anon (the
-- publishable key alone) can't call them, a signed-in or anonymous
-- session (authenticated) still can, and the lists' computed fields the
-- page's first request reads stay open to anon.
do $$
declare
  v_fn text;
begin
  foreach v_fn in array array[
    'public.bike_value(uuid, integer, integer, boolean)',
    'public.bike_value_in_years(uuid, integer, integer, integer, integer)',
    'public.bike_value_parts(uuid, integer, integer, integer, integer)',
    'public.typed_ad_score(uuid, integer, integer, numeric, boolean, integer, boolean, boolean, text, text, integer, integer, text, text)',
    'public.price_drop_outlook(uuid, integer)',
    'public.price_drop_outlook_among(uuid, integer, uuid[])',
    'public.listing_time_to_sale(uuid)',
    'public.dealer_listings(text, integer)',
    'public.exit_price(uuid, integer, integer, uuid)',
    'public.gone_deals(uuid, integer)'
  ] loop
    assert not has_function_privilege('anon', v_fn, 'execute'),
      format('anon may still call %s', v_fn);
    assert has_function_privilege('authenticated', v_fn, 'execute'),
      format('a session may no longer call %s', v_fn);
  end loop;

  foreach v_fn in array array[
    'public.in_my_models(public.listings)',
    'public.distance_km(public.listings)',
    'public.my_colour(public.listings)',
    'public.market_position(public.listings)',
    'public.tracked_by_me(public.motorcycles)',
    'public.receive_shared_ad(text, jsonb)',
    'public.invite_status(text)'
  ] loop
    assert has_function_privilege('anon', v_fn, 'execute'),
      format('anon lost %s', v_fn);
  end loop;
end $$;

-- As anon, a call is refused.
set local role anon;
do $$
begin
  perform public.bike_value(gen_random_uuid(), 2020, 10000);
  raise exception 'anon called bike_value';
exception when insufficient_privilege then null;
end $$;
reset role;
