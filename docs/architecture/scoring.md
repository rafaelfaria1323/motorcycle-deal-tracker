# Scoring model

The Deal Score, the Risk Score, the market figures and the valuation, in detail (moved from CLAUDE.md, N.146).

- Fair value per listing (`listing_fair_prices`): median of the OTHER live
  listings of the same model (only those of the same generation within 3
  years when there are at least 5 of them, else those within 3 years when
  at least 5, else all; `motorcycles.generation_years`, the first model
  year of each, `model_generation()`, N.106; empty: no generations; the
  same tiers in `bike_value` and `exit_price`: one pure function,
  `comparable_prices`, N.142, with no search_path so it is inlined; ads
  under 300 € never count), each
  adjusted with `age_mileage_factor` (x0.35-2.5) using
  the model's own rates (`model_depreciation`): least-squares fit of
  ln(price) on year and mileage over its live listings (ads under 300 € left out), from 30 listings,
  clamped (0-15 %/year, 0-1 %/1000 km) and blended with the general rates
  (4 %/year, 0.2 %/1000 km) weighted by count; below 30 the general rates.
  The mileage rate is never below 0.5 %/1000 km (a buyer's minimum: asking
  prices understate mileage); the yearly rate is the best fit given the
  mileage rate used (`(cov(year, ln p) + k cov(year, km)) / var(year)`), so
  age isn't counted twice. Comparables without year or mileage are left
  out when the listing has them. The app says the estimate comes from
  asking prices. Likely sales (N.139): the model's ads gone in the last
  90 days that likely sold (as `exit_price`), brought to the listing the
  same way (tiers counted among them), blend in: fair value = (1 - w) x
  the live median + w x theirs, w = n / (n + 20) from 5, at most 0.5
  (`sold_price_weight`, `blend_fair_price`); the live ads still give the
  3 comparables. `listing_fair_prices` keeps `asking_price`,
  `sold_count`, `sold_price`, `sold_weight`; `bike_value_in_years`
  (`bike_value_parts`) and `typed_ad_score` blend too; the breakdown's
  `asking_median`, `sold_price`, `sold_count`, `sold_weight` ("Cálculo da
  pontuação", `_blendDetails`).
  Versions (N.136): `model_version_premiums` learns per model the price
  difference of the E-Clutch (`listing_is_e_clutch`) and the A2-limited
  version (`listing_is_a2_limited`): log prices brought to one year and
  mileage, median of the version's ads minus the others' within its years,
  from 5 of each, shrunk by n / (n + 5), within ±25 %; each comparable is
  brought to the listing's version (outside the 0.35-2.5 factor) and the
  breakdown's `version_premiums` (`version_premium_notes`) names them
  ("Cálculo da pontuação", `versionLabels`). `bike_value` is the plain
  version's unless `p_e_clutch` (N.168: an owned bike with the E-Clutch,
  today's and the monthly value, `record_owned_bike_values`) multiplies it
  by the model's E-Clutch premium, as `typed_ad_score` adds the versions
  its text names. `bike_value(model, year, km)` applies the same rules to a bike of one's
  own (Mais › "Quanto vale a minha mota", `/worth`, `bike_value_text.dart`:
  the asking price adds the model's typical drop, 3-8 %, else 5 %;
  trade-in 80 %; the owner's optional answers on its condition adjust
  the value, app only and not part of the request: an accident -15 %, a
  fall with cosmetic damage -5 %, first owner +3 %, 3+ owners -5 %, no
  service book -5 %, factory warranty +3 %, `ConditionFactor`). After "Calcular" (or "Avaliar") the form folds into
  one line, "Honda CB650R · 2021 · 18 000 km" with "Alterar" to open it
  again (`askedBikeLine`), and the page scrolls to the value (N.188). Signed-in accounts can value any brand and model:
  `bike_value_model` finds it (also by letters and digits or an alias,
  `name_key`: "MT07" is the MT-07) or adds it (followed by nobody, both sites'
  searches), `request_bike_value` (table `bike_value_requests`, owner
  reads only; at most 3 waiting a day) answers at once when the model is
  already collected for that year (its years reach the year minus 3, or 5+
  live ads within 3 years are stored, with a mileage when the bike has
  one: `near_comparable_count`, N.106, B.5),
  else collects it from the year minus 3
  (`collected_since`) and waits for the next scheduled collection (no
  extra dispatch); `finishRun` answers it and pushes the value
  (`bike_value_push.dart`, opens `/worth?request=<id>`). pg_cron
  `expire-bike-value-models` (`29 3 * * *`) stops collecting such models
  30 days after the last request. Mais › "Avaliar um anúncio" (N.102,
  `/check-ad`, the same page, `ValuationMode.checkingAd`): an OLX or Standvirtual
  ad's link (`adLinkOf`, `ad_link.dart` = `ad_link_source` /
  `ad_link_code`) with model, year and km (the model chosen from the
  link's title words when they name one, `ad_link_model.dart`, N.104:
  the collected models, else the sites' lists through `bike_value_model`); a stored, scored ad opens at
  once (`listing_for_ad`: site + ad code, index `listings_ad_code`, also
  for anonymous sessions),
  else `request_ad_check` makes a bike value request with `ad_url` (a
  link of at most 2000 characters, at most 50 ad checks a day, N.153,
  errcode 53400, `AdCheckDailyLimit`; same cap; the same ad again is the same request), answered by the run that
  saw the ad (`answer_bike_value_requests`' `is_ad`, `listing_id`,
  `deal_score`, `risk_score`; push opens `/deals/<id>`) or a day on as not
  found (the value, `/worth?request=<id>`); computed field `ad_listing`.
  "Comparar com anúncios de" (N.108, `comparable_years.dart`): optional
  first and last years of the comparables, `bike_value_in_years` (what
  `bike_value` calls with none; a range skips the generation tiers) and
  `typed_ad_score`'s `p_from_year` / `p_to_year`; not for a linked ad.
  An ad on another site (N.105, the switch "O anúncio é de outro site":
  Facebook Marketplace, CustoJusto) is typed instead: its price, seller
  and condition answers, then the value and Negociar's `OfferCard` and
  `SellerMessageRow` on a listing built in the app (`typedAdListing`,
  `typed_ad.dart`, source `typed`, `Listing.isTyped`: no favourite, a
  comparison of the stored ads only; the model's new-bike price from
  `CatalogRepository.getModels` for `NewPriceCard`; on a stored ad the same lines sit in Mercado's `ThisPriceCard`, N.218), never stored; its
  Deal Score and Risk Score (N.107, `typed_ad_score`: the stored ads'
  rules on the typed facts, the optional pasted text and title
  (`p_variant`, B.1), "Mota importada" as `p_origin` (B.6), no seller
  slice; `scoreTypedAd`, `ListingScoreTiles`, `ScoreExplanationCard`),
  valued and scored at once even while its year is still collected; its
  optional time on sale ("5 semanas", "há 2 meses", "1 year ago"; B.3) and price before a drop (N.109,
  `typed_ad_history.dart`) date it and give its first price, for the
  seller's urgency and the offer. The
  message to a private seller also asks about a reservation of ownership;
  every seller is asked for the frame number (VIN, N.135): no site or
  free source gives it, and a brand's dealer finds the bike's service
  history and recalls by it.
  The iPhone shortcut (N.110, Mais › "Atalho do iPhone", `/ad-shortcut`,
  `AdShortcutPage`, signed-in accounts; it opens with the three steps of
  use and a note on what the shortcut reads and never reads, N.186): a personal key
  (`create_ad_import_key`, `ad_import_keys`: its sha256 only; shown once,
  inside `sharedAdScript`, `shortcut_script.dart`, with the address and
  publishable key from `core/config/supabase_config.dart`; or, N.110b,
  pasted into the shared shortcut installed from `sharedAdShortcutLink`,
  whose script has no key: the header `x-deal-tracker-key`); Safari's
  share sheet runs the script on the page it shows and posts to
  `receive_shared_ad(p_key, p_ad)` (anon; `shared_ads`, RLS, no API
  access: https only, phone numbers stripped, 20 an hour / 100 a day /
  10 waiting, 7 days, counted under an advisory lock on the account;
  photos only from Facebook's, CustoJusto's and OLX's hosts,
  `shared_photo_host_allowed`, the others counted in the reply, B.6;
  the address stored and compared without tracking,
  `shared_ad_url`, B.2; the reply's `message` is the notification, and
  says when `shared_ad_script_version()`, = `sharedAdScriptVersion`, is
  newer); "Avaliar um anúncio" lists `my_shared_ads` (`SharedAdsInbox`),
  "Usar" fills the typed form (`sharedAdFacts`, `shared_ad_text.dart`:
  also the description, `old_price` as the price before a drop and the
  condition answers, `sharedAdCondition`, from script 3's `page_text`,
  the page's text after "Ver mais" up to the seller, N.110c; script 4
  sends the opened description whole, line breaks kept; the title
  fills "Título do anúncio")
  and `dismiss_shared_ad`s it (its content wiped at once; the job
  `prune-shared-ads` deletes the rows). Android: a shared non-OLX/Standvirtual
  link switches to the typed form.
  No ad page is ever read. Mais › "Comprar no estrangeiro"
  (`/import`, the same page, `ValuationMode.importing`): the same value, then the
  import calculator above it; also on every listing with a price, in
  Mercado, against its asking price, the engine size filled in
  (`ImportComparison.listing`) (16.10, `import_cost.dart`, `import_cost_text.dart`, `ImportCalculator`: in `ImportCostCard` on the page, behind `ImportCostRow`'s sheet in Mercado's "Mais a explorar", N.218;
  app only, the foreign price typed by the person): price + ISV (Tabela
  C by engine size, `isvBands`, without the used-vehicle reduction; checked
  weekly with `iucBands` by tax-tables.yml) + legalisation (inspection 95 €,
  registration 100 €, plates 30 €) + transport (Spain 350, France 550,
  Germany 700 €, or a quote), against `conditionEstimate`; a bike of this
  year or the last with 6 000 km or less warns of VAT paid here.
  Nearly new (N.51): a bike of 2 years or less from mid-year with at
  most half the normal mileage (`mileage_use_score` = 100) and no damage
  in the text is also priced against the new-bike price (same 2.5
  points per %); the price slice takes the better (breakdown `new_price`,
  `pct_below_new`, `price_from_new`), also without comparables. Only
  the slice: fair value, offer and risk signals stay on the market.
  Not yet legalised (N.52, the risk codes above): the price slice compares
  the price with the estimate (less any repair allowance) less
  `legalisation_cost` (ISV by the model's engine size, `motorcycle_isv` =
  the app's `isvBands`, checked weekly by tax-tables.yml; inspection 95, registration
  100, plates 30 €; from outside the EU + 30 % of the price for duty and
  VAT; from the EU, this year's or last year's with 6 000 km or less + 23 %
  VAT), the score is at most 79 (`legalisation_cap`, `capped_for_legalisation`),
  no near-new comparison; breakdown `legalisation_cost`, `legalised_value`,
  `pct_below_legalised_value` (the market position's and the offer's
  reference, which sets no floor).
  Price score (2.5 points per %: 0 / 100 at 20 % above / below) and the
  risk's price signal need >= 3 comparables; so does the app's offer.
- Deal score = weighted average of the available slices: price 35,
  year/mileage 20 (70% mileage, judged against the bike's age:
  `mileage_use_score`, normal = 5 000 km a year from mid-year registration,
  at least one year's, age counted in days (`decimal_year`, so nothing
  jumps on 1 January) (`expected_mileage`); 100 up to half the normal, 75
  at it, 50 at 1.5x, 0 from 2.5x; no mileage but a year: 50; the app's
  `mileageForAge` says the same in words, keep both in step; the year part
  is `age_score`, 10 points a year of age counted the same way), risk 10
  (inverted), seller 10 (`dealer_score`: dealers with 5+ bikes only, 100
  minus 100 x (problems + 5 x rate) / (bikes + 5), N.134: problems =
  `dealer_problems`, sharp changes + repeated + half the relisted + half
  the ads without mileage; rate = every scored dealer's problems per
  bike, so a small dealer's record is shrunk towards the others'; private
  sellers and smaller dealers skip it; the app's `sellerLine`); then + 1 point per extra worth money
  (`valued_extras`: quickshifter, exhaust, luggage, heated grips, upgraded
  suspension, cruise control, steering damper, new tyres, Honda's
  E-Clutch), at most + 3, so
  extras only break ties (never more than about a year newer), never above
  100 (all extras are still read, shown and filterable; `listing_extras`: keywords in variant/description for quickshifter,
  exhaust, luggage, heated grips, protection (also "cogumelos", engine
  covers, heel guards), new tyres, short plate holder, tinted or sport
  screen, adjustable levers (also by maker: "manetes Gilles", the plate
  holder's "Lightech"), bar-end
  mirrors, phone mount/USB, alarm/tracker, steering damper, centre stand,
  cruise control, upgraded suspension, LED indicators, passenger grab
  handles, original parts included (so it can go back to stock), Honda's
  E-Clutch (`e_clutch`, N.135: "E-Clutch", "eclutch", "embraiagem
  eletrónica", misspelt "e cluch", "e-cluth"; the card's green chip, `Listing.eClutch`); codes
  never change, the app's `extraLabels` and the saved-search check list the
  same). Extras are a bonus, not a slice: as a slice they lowered good
  scores. Without the price slice the score is at most 70
  (`capped_without_price`). With an accident or a repair in the text
  (`possible_accident`, `needs_repair`) the price slice and the risk's
  price signals compare the price with the estimate less a repair
  allowance (`damage_allowance`: accident 15 %, repair 10 %, both 20 %;
  the breakdown's `damaged_value`, `pct_below_damaged_value`, while
  `market_price` stays the undamaged estimate), and the score is at most
  79 (`damage_cap`, `capped_for_damage`: never an excellent opportunity,
  the damage is unseen). Missing slices are skipped. The breakdown keeps
  `scores` and `weights` per slice used, `equipment_bonus`, the caps and,
  since N.126, the year/mileage parts (`mileage_score`, `year_score`,
  `mileage_share`); Avaliação's "Cálculo da pontuação" shows it all
  (`ScoreBreakdownCard`, `scoreBreakdownOf` in `score_breakdown_text.dart`,
  whose rule lines repeat the price, mileage and year rules: keep them in
  step).
- Risk signals: price far below market (against the damaged value for
  a damaged bike), possible accident (text,
  `mentions_accident`: also falls and knocks, "caiu", "foi ao chão", "teve
  um toque", "danos de queda"; "nunca teve acidentes", "livre de sinistros", "macia ao
  toque", "o preço caiu" and insurance wording don't count), repairs or
  missing/broken parts (`needs_repair` 20: "precisa do suporte", "falta o
  pisca", "necessita de travão", "para peças"; not "não precisa de nada", "precisa de carta",
  "partida elétrica"), scratches (`cosmetic_damage` 5), missing
  mileage/year/location, thin description (only private sellers with details
  read, or on OLX, whose results hold the whole description), 3+ owners, no service book, imported, implausible mileage (under
  100 km on a bike 3+ years old, or over 25 000 km a year), relisted (5;
  `relisted_often` 10: twice, or on sale for over 90 days counting the
  earlier ads), photos reused (`photos_reused` 10: an ad first seen
  earlier with the same photos is another model, or a dealer's on a
  private ad), stock photos only (`stock_photos` 10, N.78:
  `listings.stock_photos`, `refresh_stock_photos`, kept by
  `store_photo_hashes`: every fingerprinted photo is in 5+ other ads of
  3+ other bikes, by year and km; not a dealer's bike of 100 km or less),
  the seller's edits in their own favour after the ad was
  found (N.62, `fact_edit_signals`: `mileage_lowered` 15, the ad's own
  mileage 1 000 km or more under the highest it showed,
  `listings.mileage_max_seen`, unless that highest was over 25 000 km a
  year, a typo put right, N.134; `year_raised` 10, newer than the first
  year shown, `year_first_seen`; both kept by the trigger
  `listings_track_facts`, never from km read in the text; the page says
  what it showed before), the text contradicting the ad's fields
  (`text_contradictions`: year 2+ apart (not a year still to come or after
  "até"), more km, imported, no service
  book; 10 each), an A2 (35 kW) version (`power_version`, whole words, N.122, on variant and
  description: `a2_limited` 15, still held back; `a2_unlocked` 10; "pode
  ser limitada", "kit A2 incluído" count nothing), not yet legalised in
  Portugal (`legalisation_status`: "por legalizar", "proceder à
  legalização", or a foreign registration not said to be legalised;
  `not_legalised` 15, `not_legalised_outside_eu` 20 for the UK,
  Switzerland or Norway; either replaces `imported`), signs of a scam in
  a private seller's text (N.211, `scam_signals`, in `text_signals` for
  every ad but points for private sellers only, since a dealer's deposit
  or delivery is their trade: `asks_payment_first` 15, a deposit, "sinal",
  payment in advance, Western Union, MoneyGram or PayPal, not "sinais de
  uso"; `seller_away_shipping` 15, a seller abroad now or a bike sent by
  courier, not "vendo por ir trabalhar no estrangeiro" nor "importada de
  França"; `contact_off_site` 10, contact only by e-mail, WhatsApp or
  Telegram, or an e-mail address; denials such as "não peço sinal" don't
  count; one "Possível burla" chip on the card); reassuring: first owner
  (the field, or `single_owner_in_text` when it is empty: "primeiro /
  único dono", "1ª mão", "first owner"; denials don't count), service
  book, factory warranty (negative points, floor 0).
- Market behaviour per model (`model_market_behaviour`): time until leaving
  the market (Kaplan-Meier median of the gone ads and those still for sale,
  `median_days_remaining`; null until half have gone; the offer's and the
  seller urgency's "typical time"), share and size of price drops (measured from the higher of the
  first price seen and `price_before_drop`), depreciation rates. Show "ainda
  poucos dados" below 5 data points. These three time-on-market figures
  (this, `listing_time_to_sale`, `price_drop_outlook`) leave out the gone
  ads one run saw (under an hour between first and last seen, N.93).
  Similar models (N.106b): `motorcycles.similar_group` (the same
  platform: Yamaha CP2 MT-07/R7/Tracer 7/XSR700, CP3, MT-03/R3, Honda's
  650 four and 500 twin; by brand and name, `similar_group_of`, also for
  models added later: trigger `motorcycles_similar_group`, B.4),
  `similar_motorcycle_ids()` (the model first): with under 5 gone ads of
  its own (`minMarketData`, `market_behaviour.dart`), these three figures
  use the group's ads (the view's `similar_gone_count`,
  `similar_median_days_to_gone`; `listing_time_to_sale` and
  `price_drop_outlook`, through `price_drop_outlook_among`, fall back
  themselves) and return `similar_models`, named in the app's line.
  Prices never borrow: fair value, exit prices and gone deals stay the
  model's own.
- Time to sale per listing (`listing_time_to_sale`, 10.4; security
  invoker, readable by everyone): Kaplan-Meier over the model's other
  non-duplicate ads (gone = removed/sold after its days, live = lasted at
  least its age; `median_days_remaining`, pure), conditioned on this ad's
  age; by price band (`market_band`: >= 5 % below / near / >= 5 % above
  the estimate) once 5+ of the band's ads are gone, else the whole model;
  nothing below 5 gone. `listings.last_pct_below_market` (trigger
  `listings_keep_market_position`) keeps a gone ad's last position, since
  its scores are cleared. App: `time_to_sale_text.dart`, in "Mercado
  deste modelo". Never a score slice.
- Waiting or buying now (N.83): `price_drop_outlook(p_listing_id,
  p_days = 30)` (security invoker, readable by everyone; a live ad with a
  model and a real price only): the model's other non-duplicate ads (not
  this one or what it repeats) still for sale at this ad's age, counted
  from `first_seen_at`, and followed for the whole window after it; each
  either dropped 1 %+ to a real price in the window (median drop), else
  left, else stayed. App: "Esperar ou comprar já?" in Negociar's "Preparar a compra"
  (a line that opens a sheet, N.216; `PriceDropOutlookRow`, `price_drop_outlook_text.dart`,
  `outlookAdvice`: wait from 40 % dropped when more dropped than left,
  buy now from 40 % left), from 5 ads. Never a score.
- How a gone ad left (N.61): neither site says a bike sold, so the
  status `sold` is never set and `removed` keeps meaning gone (alerts and
  a relist's return rely on it). `exit_kind(listing)` (computed field,
  readable by everyone; null while live) works it out: `sold_in_text`
  (`sold_marked_at`, kept by the trigger `listings_sold_marked` from
  `sold_in_text()`: "VENDIDA" / "reservada" alone in OLX's title or the
  description's first 60 characters, "já vendida" / "está reservada"
  anywhere; not "vendida com garantia", "vendido no estado", "não está
  vendida"), `relisted` (a later ad's `relisted_from`), `still_listed` (a
  live duplicate of it, or of what it repeats), `expired` (private ads
  only: gone 28-31 days, or a multiple of 30 +-2, after publication or
  the last renewal, `ended_at_expiry`; both sites run an ad 30 days),
  `seen_once` (under an hour between first and last seen: one run saw
  it, N.92), else `likely_sold`. `listings.last_deal_score` (trigger
  `listings_keep_last_deal_score`) keeps a gone ad's last Deal Score.
- Exit prices (`exit_price(model, year, km, except)`, F.11; readable by
  everyone): the median last price of the model's ads gone in the last 90
  days that likely sold (`exit_kind` `sold_in_text` or `likely_sold`, N.61),
  not duplicates, 300 € or more, adjusted as `bike_value`; `except` leaves
  out an ad and the one it repeats. App (`exit_price_text.dart`, from 5):
  "Último preço pedido antes de sair" in "Mercado deste modelo" (with how
  the ad's price compares) and in "Quanto vale a minha mota" (adjusted to
  the condition). Never a score slice; the same likely sales blend into
  the fair value since N.139 (see Scoring model), and the weekly score
  check (`score-check.yml`, `score_check_models` / `score_check_bands`,
  service role only; the bands only ads first seen since `p_since`, when
  last Deal Scores began to be kept) measures them against that blended
  estimate.
- Accuracy in public (N.197): `estimate_accuracy`, one row per Lisbon
  month (readable by everyone; `refresh_estimate_accuracy()`, daily by
  pg_cron, redoes this month and the one before): the likely sales gone
  that month (as the score check's: real price, no duplicate, a model, a
  kept `last_pct_below_market`, no accident, repair or papers signal),
  their models, the median absolute gap between the last asking price and
  the fair value, the shares within 10 % and 20 % and the share asking
  above. App: "Quão certas são as estimativas" (`accuracy_text.dart`; a
  headline from 20 likely sales in the last month ended). Never a score.
- Best month to sell (N.198): `sale_months`, one row per calendar month
  (Lisbon) across every model: the ads put up that month (published, or
  first seen) over the last three years and at least 30 days ago, with a
  real price, a model and no duplicate, and the share that likely sold
  (`exit_kind` `sold_in_text` or `likely_sold`) within 30 days.
  `refresh_sale_months()`, daily by pg_cron. App: "Quando anunciar" on
  "Vender a minha mota" (`sale_text.dart`: the best month from 30 ads,
  against the counted months' average; the price to ask is Quanto vale's,
  the least to accept the cheaper quarter of the comparables or the
  trade-in, whichever is more). Never a score.
- Good deals that went fast (N.68): `gone_deals(model, days)` (readable
  by everyone): the model's gone ads that likely sold in the last 90 days
  (as `exit_price`, not adjusted), with `last_deal_score` and the days on
  sale (from the earliest of `relisted_since`, `published_at` and
  `first_seen_at`). App (`gone_deals_text.dart`): those at Deal Score 80+
  (`goodDealMinScore`), their median days from 5 (the others' too, from
  5), and the three quickest, in "Mercado deste modelo". Never a score.
- Price trends (`model_price_trend`): per model and week (last 12), the ads
  seen that week at their price by its end (no duplicates, none under
  300 €), plain and adjusted median (each price brought to the model's
  typical year and mileage of today with its own depreciation rates). The
  app's `priceTrendLine` compares the adjusted medians of weeks with 5+ ads,
  up to 4 weeks apart. Market behaviour is never a Deal Score slice (4.7).
- Price to offer (`offer_text.dart`, app only; none for asking prices under
  300 €, placeholders): ceiling = asking price or
  the estimated value when asking is > 2 % above it; opening 6 % (private) /
  3 % (dealer) below it, more for long on sale (+3/5/7 % past 1x/2x/3x the
  model's typical time), relisted (+2 %), a model whose sellers often
  drop, high risk; less after a drop and less by however far the asking
  price is already below the estimate; 1-10 %, and never under 90 % of the
  estimated value; a bike whose text tells of an accident or a repair
  (`damageReasons`) is judged against its `damaged_value` (ceiling,
  "already below"), gets +5 %, up to 15 %, and that value sets no floor
  (the real damage is unknown); scratches +2 %; rounded down to 50 €. The plan: the opening, one offer
  halfway ("Se recusar") and the ceiling as the last, each with a message
  to copy; "O vendedor pediu" answers a counter-offer (accept up to the
  second offer, propose halfway up to the ceiling, above it offer the
  ceiling and walk away) with the message to send. The whole analysis of
  one ad to share ("Relatório do anúncio", 16.8, after the
  checklist: `listing_report_text.dart`, `ListingReportCard`; N.127: an
  A4 PDF laid out as the ad's page, `listing_report_pdf.dart`, package
  `pdf`, deferred, the app's fonts and light colours, built from the
  same parts as the text, `listingReportOf` / `ListingReport`, and made
  before the tap (Safari shares only from a fresh tap); `shareFile`,
  `core/platform/share_file.dart`: the browser's share sheet with the
  file, else a download, Android's through `app/packages/file_share`,
  else the text through `shareOrCopy`, also "Partilhar como texto"; the
  market figures and cheaper ads come from
  `offerContextOf`, `offer_context.dart`, shared with `OfferCard`, so the
  tap shares at once; never the private note). Arguments to quote
  (`negotiation_text.dart`, strongest first): problems marked at the visit,
  price above the estimate, the cheaper live ads of the same model
  (year +-1, no more km: `getCheaperSimilar`, up to 50; under it "Ver as
  N motas", a sheet of their cards, each under its gap to this ad,
  `cheaperVersusText`, N.96, and "Comparar com as 2 mais
  baratas", `compareWithCheaper`, N.94), km above normal, risk
  reasons, long on sale, an earlier drop, tyres of a 5+ year-old bike.
  Visit: a checklist item marked "Problema" takes its repair cost
  (`repairCost`, tyres/chain/service/valve check from the running costs)
  off the opening and the ceiling; documents, registry, cold start, test
  ride and the bike's own papers and odometer are blockers, not prices. Also shown: "Pressa do vendedor"
  (`sellerUrgency`: past the model's typical time 1 point, twice it 2,
  three times it 3, an earlier drop 1, relisted 1 / often 2, an ad 30+
  days old renewed on the site in the last 30 days 1; 3+ alta, 1-2 média,
  else baixa)
  and, for dealers, what to ask for besides the price (`dealerAsks`:
  service, tyres when due, written warranty, registration paid) with a
  message.
- Paying in instalments (N.69, `financing.dart`, `financing_text.dart`,
  `FinancingRow` in "Preparar a compra" (N.216), its calculator in a
  sheet (`showToolSheet`, `CalculatorField`); app only, nothing saved):
  price (the ad's, changeable), deposit, term (12-84 months) and the
  quote's TAEG, an effective yearly rate (the month's rate is its twelfth
  root) -> instalment, total paid, interest; then the same loan at the
  offer's most to pay after the visit (`listingVisitFindings`, shared
  with `OfferCard`), from 50 € below the price.
- Distance from home: `places` (towns, municipalities, districts with
  coordinates; GeoNames CC BY 4.0), `user_home` (one place per account,
  set in Mais), `place_key()` (= the app's `placeKey`, keep them equal),
  and the computed field `listings.distance_km` (from the caller's home;
  select it explicitly, it is never part of `*`). Saved searches have
  `max_distance_km`, matched against the search owner's home. Without a
  home (`HomePlaceCubit`'s `noHome`, known only once read) "Mais perto"
  says so and asks for one before it applies, and the filter's distance is
  off with a button; both open the town search in place (`pickHomePlace`,
  `home_place_tile.dart`, also Mais's tile).
  Districts (F.11): `places.district` (one of `district_names()`, the
  18 districts and the Açores and Madeira; = the app's
  `portugueseDistricts`, `districts_test.dart` reads `schema.sql`),
  `place_district()` and the computed field `listings.district`: Ofertas'
  and saved searches' district picker (`ListingFilters.district`,
  `saved_searches.district`); an ad whose place is unknown matches none.
- Is the trip worth it (N.212, `trip_text.dart`, `TripRow` in Negociar's
  "Preparar a compra", the verdict on its line and the figures in a sheet,
  app only): for an ad 40 km or more from home in a straight line
  (`tripMinDistanceKm`), the road is taken as 1.3 times that
  (`tripRoadFactor`, to 5 km) at 80 km/h; there and back by car at
  6.5 l/100 km with DGEG's latest petrol 95 (`FuelPriceRepository`) plus
  tolls at 0.07 €/km; the saving is the estimated value less the asking
  price (from `market_position`). Worth it at three times the trip's
  cost, "only if as described" from once (and the most a risky ad gets:
  Risk Score 50 or more, or a scam sign), else not worth it; without a
  place in the market only the cost. The ride home is the bike's own
  petrol (the maker's figure or `fuelConsumptionEstimate`). No card near
  home, without a home or a fuel price.
- Dealer figures (`dealer_reliability` view, per dealer name trimmed and
  case-folded, both sites; shown as "O stand" on dealer listings): bikes,
  live, relisted, sharp price changes (between real prices, N.134),
  missing mileage, repeated used bikes on the same site, price dropped
  (to a real price). Scored as the Deal Score's seller
  slice (`dealer_score`, see Scoring model). Its line in Avaliação's
  "Mais a verificar" (`DealerRow`, N.217: the name and how many kinds of
  warning sign, `dealerRowLine`) opens the
  dealer's page (N.72, `/dealer?name=…`, `DealerPage`, pushed): the
  figures, then every ad of it on both sites, live first as cards, then
  the gone ones as compact rows (photo, name, last price, days on sale
  from `published_at`, else `first_seen_at`, to `last_seen_at`;
  `goneAdLine`) in one section closed until asked for (N.190)
  (`dealer_listings(p_name)`: repeats left out, 100 by default, at most 200, index
  `listings_dealer_key`; readable by everyone).
- Cost of ownership (`ownership_cost.dart`, app only): per year =
  average depreciation over the years kept (model's curve at the owner's
  km/year) + IUC (category E table by the model's engine size, nothing
  under 10 €; `iucBands` checked weekly by tax-tables.yml) + the owner's insurance
  (until entered, `insuranceEstimate`: third-party by engine size,
  `insuranceBands`, +30 % for a sports bike, `isSportBike` by brand and
  model name) + tyres, services, valve checks and chain kit
  (`runningCostsFor`): by the model's own figures where the catalog has
  them (N.60, `motorcycles.front_tyre` / `rear_tyre` priced by width,
  `tyrePriceByWidth`, + fitting; `cylinders` for the service's and the
  valve check's price; the maker's `service_interval_km` and
  `valve_check_km`; the listing page's query reads them,
  `Listing.maintenance`), else by engine size (`smallBikeCosts`...);
  a sports bike's tyres 15 % dearer, 20 % shorter-lived; + fuel (N.74):
  km / 100 x the maker's `motorcycles.fuel_l_per_100km` (else
  `fuelConsumptionEstimate` by engine size) x the latest national price
  of petrol 95 (`fuel_prices`, `FuelPriceRepository`; no line without
  one). Models added from the app have none of them until the weekly
  API Ninjas step (N.76) or a migration fills them (the maintenance
  intervals: only a migration). The owner's figures live in `ownership_settings` (one row
  per account). The owner's manual figures (N.163: oil, spark plug,
  pressures, chain slack, fluids, battery, `manual_url`) are shown in
  "A minha mota" and never enter a cost or a score.
- Favourite colours: `listings.colour` (a code: `colour_code()` of
  Standvirtual's `site_colour`, else `colour_in_text()`: a colour word in
  the variant before "com", or after "cor" in the description; trigger
  `listings_colour`), `user_models.colours` (per account and model, set in
  "Modelos acompanhados" through `set_model_colours`, read as
  `motorcycles.my_colours`; the codes = the app's `colourLabels`) and the
  computed field `listings.my_colour` (`likes_colour`: the listing's colour
  is one of the caller's for its model; select it explicitly). A plus shown
  on the card, the facts and the explanation, the Ofertas filter "Só nas
  suas cores" (`ListingFilters.onlyMyColours`), saved searches'
  `only_my_colours`, and alerts' "na sua cor" (`pending_notifications.
  my_colour`); never part of any score.
- Specifications (N.75): `motorcycles.torque_nm`, `weight_kg` (wet),
  `seat_height_mm`, `tank_l` (the makers' figures, with `power_kw` and
  `fuel_l_per_100km`; empty ones filled weekly from API Ninjas, N.76,
  `model-specs.yml`; `matchSpecs` prefers entries named just the model,
  and takes a figure they lack from one named the model and its engine
  size, "GSX-8R 800", N.156), read by the
  ad's query (`ListingModel.specColumns`, `Listing.specs`): "Ficha
  técnica" in Detalhes (`specFacts`, `bike_specs_text.dart`; range = tank
  at the maker's consumption, `rangeKm`), the comparison's rows (each
  only when some listing has it) and "Cabe-me?" (`SeatFitCard`, signed-in
  accounts: `seatReach`, the inside leg as 47 % of the height;
  `ownership_settings.rider_height_cm`, saved only by `saveRiderHeight`,
  never by `save`). Never part of any score.
- A2 licence (N.63): `motorcycles.power_kw` (the maker's figure; models
  added from the app have none) and the computed field `listings.a2`
  (`a2_fit`: `ready` at 35 kW or less or when the ad says it is the A2
  version, `power_version` = `a2_limited`: "limitada", "35 kW", "versão
  A2"..., not what could be done, nor a limit on stock, units, an edition
  or time, "limitado ao stock existente", "edição limitada", N.157;
  never kept, nor `a2_unlocked`, for a model of 35 kW or less or, power
  unknown, whose engine range's middle is 350 cc or less (a few 2-stroke
  or sport 250-300s pass 35 kW until their power is known),
  `model_below_a2`, N.158: `fill_text_signals`
  drops them, and an ad is read again when its model changes or the
  model's power or engine size changes, `motorcycles_refresh_a2_signals`;
  `restrictable` up to 70 kW,
  which the law lets be limited to 35 kW; else null). Ofertas' filter
  (`ListingFilters.a2`, `A2Fit`) and saved searches' `a2` ('restrictable'
  also takes ready bikes); never part of any score, but the model's power
  or engine size decides whether the A2 version's risk points (15, 10
  unlocked) and price premium apply (N.158).
- New-bike price (N.58): `motorcycles.new_price_from_ads` and
  `new_price_ad_count`, the median of the model's live dealer ads for a
  new bike (`new_bike_ad`: this year or last, <= 100 km, 300 € or more,
  no damage or legalisation signals; not duplicates) from 3 such ads,
  refreshed by `refresh_new_prices_from_ads()` at the start of every
  `recalculate_deal_scores()`; else `new_price_reference` (+ checked
  date), typed by admins only (`set_model_new_price`, require_admin).
  Used by the near-new slice and shown on the detail page ("Mediana de N
  motas novas à venda nos stands", or the date checked) and in "Modelos
  acompanhados"; hidden when the model has neither.
