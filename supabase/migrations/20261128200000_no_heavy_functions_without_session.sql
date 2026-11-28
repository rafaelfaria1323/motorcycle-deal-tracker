-- N.140: the functions that read many ads are no longer callable without
-- a session (the role anon: the publishable key alone). The app always
-- has a session before it asks for them (an anonymous sign-in is the role
-- authenticated), so nothing it does changes; what goes is the way to
-- call them in a loop with the key from the page, under anon's own
-- statement timeout. Light functions, the lists' computed fields (the
-- page's first listings are read as anon), invite_status, redeem_invite
-- and receive_shared_ad (the iPhone shortcut) stay as they are. The
-- security definer functions that call these (answer_bike_value_requests,
-- record_owned_bike_values) run as their owner, so they are not affected.
revoke execute on function
  public.bike_value(uuid, integer, integer),
  public.bike_value_in_years(uuid, integer, integer, integer, integer),
  public.bike_value_parts(uuid, integer, integer, integer, integer),
  public.typed_ad_score(uuid, integer, integer, numeric, boolean, integer,
                        boolean, boolean, text, text, integer, integer,
                        text, text),
  public.price_drop_outlook(uuid, integer),
  public.price_drop_outlook_among(uuid, integer, uuid[]),
  public.listing_time_to_sale(uuid),
  public.dealer_listings(text, integer),
  public.exit_price(uuid, integer, integer, uuid),
  public.gone_deals(uuid, integer)
from anon;

-- The only one of them still open to everyone (PUBLIC): close that too,
-- keeping the sessions' and the collector's own grants.
revoke all on function
  public.bike_value_in_years(uuid, integer, integer, integer, integer)
from public;
grant execute on function
  public.bike_value_in_years(uuid, integer, integer, integer, integer)
to authenticated, service_role;
