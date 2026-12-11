# Database conventions (Supabase / Postgres)

The database's rules and jobs, in detail (moved from CLAUDE.md, N.146).

- Functions: `security definer`, `set search_path = ''`, fully qualified
  names, and `revoke all ... from public, anon, authenticated` unless the app
  must call them. Views: `with (security_invoker = true)`.
  A function that reads many ads is never granted to `anon` (the
  publishable key alone; N.140: `bike_value`, `typed_ad_score`,
  `price_drop_outlook`, `listing_time_to_sale`, `dealer_listings`,
  `exit_price`, `gone_deals`...): the app always has a session first (an
  anonymous one is `authenticated`). `anon` keeps only what the page's
  first request reads and the invite page
  (`session_only_functions_test.sql`; `receive_shared_ad`, the iPhone
  shortcut's, went with it in N.224).
- Rules written in both SQL and the app (collection hours, equipment and
  colour codes, ISV bands, the placeholder price, the normal yearly
  mileage, photo hint codes, districts, the makers' manual sites of
  `manual_url` and `e_clutch_manual_url`) are compared with `schema.sql` by
  `app/test/database_mirror_test.dart` and `districts_test.dart`: a
  migration that changes one fails the app's tests until the app follows.
- Table privileges: anon and authenticated have only `select` on public's
  tables (also tables made later: default privileges); authenticated writes
  only saved_searches, listing_favourites, user_home, ownership_settings,
  owned_bikes, owned_bike_services (N.208),
  inserts/updates its own listing_card_preferences, account_languages, quiet_hours
  and notification_preferences (N.207),
  deletes invites and push_subscriptions, and updates `alerts.read_at`;
  `favourite_shares` has no API access (its RPCs)
  (`20261024170000_tighten_api_grants.sql`, `api_grants_test.sql`). A new
  table the app writes needs its own `grant` (RLS still limits the rows);
  everything else goes through security definer functions.
- Deleting an account (N.209): `remove_account` (an admin, never their
  own) and `delete_my_account` (the signed-in account, refused for
  anonymous sessions and for the only admin left, one at a time by a lock
  on `app_admins`) both call `erase_account`, revoked from the API roles:
  Auth's admin API deletes the user (a 404 counts as gone; every public
  table's `user_id` cascades, `invites.used_by` is set null), then its
  `user_models` go, `workflow_starts.started_by` is set null and the
  models only it followed stop being collected (`refresh_collected_model`).
- Limits on what one account can write (N.153, from the Claude Security
  scan): at most 50 saved searches and 300 favourites (triggers
  `saved_searches_limit`, `listing_favourites_limit`, errcode 54000; a
  saved search's name, location, models and extras have a size, checks
  `not valid` so stored rows stay), 10 devices (`save_push_subscription`
  keeps the newest), 50 ad checks a day. Anonymous sessions keep saved
  searches and favourites within the same limits (Rafael, 2026-11-29). An
  RPC with an outside effect (`start_workflow`) records it first and
  refuses a read-only transaction (a GET through the API).
- Every UPDATE and DELETE in a function has a WHERE (`where id` on the
  one-row tables, `where true` for all rows): Supabase's API loads
  pg-safeupdate, which refuses them otherwise, also inside functions the
  app or the collector calls (`make sql-lint`'s safeupdate check).
- Pure scoring functions take plain values (testable with literals).
- Scoring speed: the description's signals are stored per listing
  (`text_signals` = `description_signals()`: accident, repair, scratches,
  A2 version, single owner, not legalised, signs of a scam (N.211, scored for private sellers only); `text_extras` = `listing_extras()`), filled by
  the trigger `listings_text_signals` only when the variant or description
  changes, or the model of an ad whose text speaks of a limit (N.158: the
  A2 signals are dropped for a model of 35 kW or less, `model_below_a2`,
  and `motorcycles_refresh_a2_signals` reads a model's such ads again when
  its power or engine size changes); the risk view reads them through `risk_from_signals`
  (`risk_assessment` = the same rules on raw text, for tests). A migration
  that changes one of those text functions must refresh them: `update
  public.listings set text_signals = null where ...` (the trigger fills
  them again; null is worked out on the fly meanwhile).
  `recalculate_deal_scores()` runs with `jit = off` (compiling cost more
  than it saved), reads `listing_fair_prices` once (each model's live ads
  packed into arrays, N.113) and shares the risk rules with
  `listing_risk_scores` through `listing_risk(listing, fair_price)`; it
  writes only listings whose score, risk or breakdown changed, so
  `scored_at` is when the score last changed. `mark_duplicates` skips the
  description's trigrams for pairs whose other facts can't reach the
  threshold. Computed fields the lists read per row (`in_my_models`,
  `distance_km`, `my_colour`) are written out in one function each: a
  chain of SQL functions with `set search_path` is never inlined, and
  each call costs per row. The collector's role (`service_role`) has a 60 s
  statement timeout (Supabase's default is about 8 s). Each run stores how
  long the scores took (`collector_runs.scoring_ms`, from finishRun's
  "Scored N listing(s) in X ms." line, `scoringMs`); "Estado da recolha"
  warns above 30 s.
- The service-role key is only ever used by the collector, never the app.
  Its client asks once more, 5 s later, after a lost connection or a
  gateway's 502/503/504 (`retryingClient`, N.56): keep the collector's
  writes safe to repeat (upserts, functions that give the same result
  twice). In a refresh, what still fails is one site's failure.
- `source_data_quality` (view, readable by everyone) feeds "Qualidade dos
  dados" in "Estado da recolha" (admins; F.5), including `last_seen_at` (stale after 24 h: "verifique a
  recolha") and `sharp_price_changes` (live listings whose price moved by
  50 % or more in one step in the last 30 days, between real prices
  only: a placeholder under 300 € is skipped, N.134).
- `collector_runs` is readable only by non-anonymous users. What a run
  did comes from the report refresh.dart writes (`--report`, `RunReport`,
  `pipeline/run_report.dart`, N.57: each site's outcome, error line,
  requests, read issues with their `IssueKind` and searches; the counts,
  scoring time and whether it finished), read by report_run.dart
  (`reportStatus`, `reportProblems`). Only a run that left no report, or
  one without a site, is read from its log as before (`runStatus`,
  `runProblems`, `runCounts`...: keep those log lines' wording for that
  case). `steps_ms` each step's
  milliseconds per site and `all` (N.118, `RunReport.steps`, `timeStep`;
  "Onde vai o tempo", `stepTimesText`). `requests` holds
  the requests each site used, `counts` what the run did over both sites
  (`new`, `price_changes`, `removed`, `alerts`). report_run.dart also sends a notification to the
  admins' devices (Web Push, `pushToUsers`; a tap opens "Estado da
  recolha") when a run's status differs from the previous run's (`run_health.dart`:
  the error lines of each site, or "voltou a funcionar"), never twice for
  the same problem. Status `partial` (`runStatus`): the only problems were
  `Failed:` lines (a timeout or server error after the retry), the pages
  they left unread, or a page the site served without its results (and
  the search whose missing pages are those, N.116) while
  another search of that site was read in full, and the run still
  finished; it counts as ok unless the run before also failed on the
  same site ("falhou duas vezes seguidas"), its GitHub job stays green with
  a warning, and the app shows it as "Incompleta". A refresh that got to
  "== all sites ==" without any site section failed, whatever its exit
  code (`readNoSite`, N.47). It also stores `problems` (`runProblems`, runs not
  ok), `sites` (each fetch state file's `report()`: requests today,
  paused until), `searches` (`searchesRead`: per search the pages it
  spans and the pages read, from `searches.json`'s `pages`, the ads found,
  how many are followed models, and whether it was read in full; from
  importBatch's "Search (<site>): ..." lines, keep their wording) and
  `run_url` (`githubRunUrl`), shown to admins in
  Mais › "Estado da recolha" (`collection_status_page.dart`, route
  `/collection-status`, pushed; also the last 30 days' failures by site
  and cause, `failureHistoryText`, this month's runs and GitHub minutes,
  and the data quality), with the database's size against the
  free plan's 500 MB and its 5 biggest tables (`database_usage`, admins;
  red from 80 %), and "Serviços externos": the requests the weekly steps
  sent to API Ninjas and YouTube this month and last (N.101, N.164: each client's
  `requests`, stored by `record_api_usage` per Lisbon day in `api_usage`,
  RLS, no API access; read by `api_usage()`, admins; `apiUsageText`),
  and "Pistas nas fotos" (N.222, `photo_hint_report()`, admins: photos
  by `listing_photo_features.labels`, each hint at share >= 0.5 with the
  current admins' marks, the marked photos caught and flagged, the latest
  classifier; `photoHintReportLines`), and "Títulos não reconhecidos"
  (N.231, `unmatched_titles(p_limit)`, admins: live, non-duplicate ads
  without a model, of brands the catalog has, grouped by their first three
  words after the brand, commonest first, at most 50; the app suggests the
  closest model and adds the words as an alias with `set_model_details`),
  and "Erros da app" (N.234, `app_errors_report(p_limit)`, admins: the
  kinds in `app_errors`, latest first). `listings_awaiting_full_exam`
  (collector only, N.227): the ads whose first photos were examined and
  that wait for the rest; `finish_photo_exams` marks any ad done, asked
  for or not. `photo_features_to_rescore` and
  `store_photo_rescores` (collector only) score stored embeddings again
  when the phrases change.
- What is used (16.6, N.193): `feature_usage` (account, Lisbon day,
  feature, uses; RLS, no API access) is written only by
  `record_feature_usage(jsonb)` (authenticated, the caller's own counts:
  names `^[a-z][a-z0-9_]{1,39}$`, at most 40 a batch, 500 uses each,
  100 000 a day, 60 features an account a day; the caller's rows older
  than 90 days go) and read only
  by `usage_report()` (admins, `require_admin`): accounts (not anonymous),
  active in the last 7 and 30 days, anonymous visitors in 30, sessions per
  day over 30 days and each feature's uses (7 and 30 days) and accounts.
- Schedules live in Supabase, not in the workflows (GitHub's scheduler never
  started `collect.yml`): pg_cron jobs `collect-listings` (`0 * * * *`,
  `dispatch_collection()`: only at the Lisbon hours 0, 8, 10, 12, 14, 16,
  18, 20 and 22, `collection_due`, so summer time needs no change)
  and `weekly-summary` (`52 * * * 1`, `dispatch_weekly_summary()`: only at
  08:52 Lisbon time, `weekly_summary_due`) call `dispatch_workflow()`, which
  starts the workflow through GitHub's workflow_dispatch API with pg_net and
  the Vault secret `github_dispatch_token` (fine-grained, this repo only,
  Actions read/write; created by Rafael, see `docs/hosting.md`; admins can
  also start them from the app, `start_workflow`). Change a
  schedule with a migration calling `cron.schedule` with the same job name;
  the collection's hours: `docs/hosting.md`, "Changing the schedule"
  (database, app and tests together).
- GitHub token: pg_cron job `github-token-check` (`7 8 * * *`) runs
  `check_github_token()` (GET collect.yml with the Vault token through
  `http`; state in `github_token_check`, one row, no API access; the
  expiry from GitHub's `github-authentication-token-expiration` header);
  refused or ending within 14 days keeps an admin notice once a day. Admins see
  it in "Estado da recolha" (`github_token_status`, checks again).
- Fuel prices (N.74): pg_cron job `refresh-fuel-prices` (`41 9 * * *`)
  runs `refresh_fuel_prices()`: one GET through `http` to DGEG's public
  API (precoscombustiveis.dgeg.gov.pt, no key, `docs/sources.md`) for the
  last week's national daily average of "Gasolina simples 95" (id 3201),
  upserted into `fuel_prices` (readable by everyone; over 400 days old
  deleted); a failure only warns, the app keeps the last price.
- Recalls (N.86): the collector reads the EU Safety Gate's weekly XML
  reports at the start of `finishRun`'s recalls step (N.143,
  `readSafetyGate`, `recalls/safety_gate.dart`; ec.europa.eu, no key,
  `docs/sources.md`; the list at most every 20 h, unread reports newest
  first, 3 s apart, 2 minutes a run, read once each; a failure is only
  logged) and hands each text to the database, which only parses it
  (`safety_gate_reading`, `store_safety_gate_list` / `_report` /
  `_translation`, `RecallStore`; service role; `safety_gate_reports`,
  `safety_gate_state`, no API access; before N.143 a pg_cron job made
  the requests itself, each holding a connection) ->
  `vehicle_recalls` (motorcycles, mopeds and scooters only, en and pt
  text; readable by everyone). `recall_is_of_model`: brand named, model
  or alias among the alert's words or joined neighbours (+ "a"). The
  computed field `listings.recalls` (`model_recalls`: all of the model's,
  `applies` = the bike's year within the production years + 1, or none
  given; select it explicitly). App: Avaliação's `MoreToCheckCard` (those
  that apply, a `RecallsRow`, N.217), Mercado's `MoreToExploreCard` (the others, a `RecallsRow`, N.218), `recall_text.dart`, and the checklist item
  `recall:<case number>` (a visit blocker, `isVisitBlocker`). Never a score.
  N.168: `owned_bikes.e_clutch` only for a model and year from
  `motorcycles.e_clutch_from` on (trigger `owned_bikes_e_clutch_fits`,
  22023 otherwise); `bike_value(..., p_e_clutch)` and
  `record_owned_bike_values` add the model's E-Clutch premium.
  N.170: a bike whose `motorcycle_id` changes loses its
  `owned_bike_values` (trigger `owned_bikes_model_changed`): its history
  starts again with the new model.
  N.208: `owned_bike_services`, the jobs done on a bike (one row each:
  `job` among the app's `MaintenanceKind` codes, `done_on`, and
  optionally `km` 0-500 000, `cost` 0-100 000, `workshop` ≤ 80 and
  `note` ≤ 500 characters, phone numbers removed on the way in by
  `owned_bike_services_strip_phone_numbers`); owner-only RLS that also
  requires the bike to be the account's own; gone with the bike.
  N.230: `owned_bike_jobs_due(p_at)` (the maintenance card's rule:
  `maintenance_intervals`, `is_sport_bike`), `pending_bike_reminders(p_at)`
  and `mark_bike_reminded` (table `owned_bike_reminders`, RLS on with no
  policy, no API access) for the collector's reminders (`alerts.md`).
  N.206: `owned_bikes.odometer_km` / `odometer_read_on` hold the latest
  odometer reading the owner typed (both or neither, 0 to 500 000; the
  app writes them, RLS owner-only). `owned_bike_odometer(...)` (= the
  app's `mileageNow`) is the km on a day: the reading on its day, then
  plus the owner's own pace (`owned_bike_pace`, = `ridingPace`: km from
  purchase to the reading over those days, from 60 days apart, at most
  100 000 a year; else the km a year), to 100 km; without a reading, the
  estimate from purchase (`owned_bike_mileage`).
  `record_owned_bike_values` values the bike at it and returns
  `odometer_read_on`, so the monthly push asks for new km when the
  reading is missing or over 31 days old. `database_mirror_test.dart`
  compares the 60 days, the cap and the rounding.
  N.213: `owned_bikes.handover_done` (text[], `{}` by default) holds the
  keys of the "Depois da compra" points done (the app's
  `handoverChecklist`); at most 20, each lower-case letters and `_`
  (check `owned_bikes_handover_done`, a regex on the array's text, so no
  function the check would need EXECUTE on); written by the owner through
  the table's grant and RLS.
  N.87: computed fields `recalls(owned_bikes)` (those that apply, "A minha
  mota") and `recalls(motorcycles)` (all, "Mercado por modelo"'s cards,
  `RecallsRow`, one line that opens them in a sheet, N.215); a step of `finishRun` (`noticeRecalls`,
  `notify/recall_push.dart`) pushes each account once per recall of an
  owned bike or a live favourite (`pending_recall_notices(p_at)`: stored
  after the bike was bought or made a favourite, `vehicle_recalls.stored_at`,
  published within `recall_notice_days()` = 60, outside quiet hours;
  `mark_recall_noticed`, `recall_notices`, RLS, no API access; marked when
  a device took it or there is none). Push-test kind `recall`.
- Guide videos (N.164): `model_videos` (one row per catalog model, guide
  and language, `pt`/`en`; the guide names are the app's
  `MaintenanceGuide`'s, `database_mirror_test.dart`; `video_id` null when
  the search found none; RLS: readable by signed-in accounts, written only
  by the collector). `model_videos_to_check(p_days, p_limit)` gives the
  guides of models an account owns never searched or searched `p_days`
  ago, never asked first; `store_model_video(model, guide, language,
  video)` replaces the row (a null video: none found). Both service role
  only (`VideosStore`, `bin/videos.dart`). The app embeds the rows in the
  owned bikes' query (`model_videos(...)` inside `motorcycles`).
  N.165's migration `20261202194429_model_videos_recheck.sql` dated every
  stored search 2000-01-01, so the tighter picking rules ran on all of them.
- Watchdog: pg_cron job `collection-watchdog` (`20 * * * *`) runs
  `check_collection_runs()`: no run recorded for 9 h keeps an admin
  notice (`collection_stopped`), repeated once a day; the next run keeps
  the recovery (`collection_resumed`). State in `collection_watchdog`
  (one row, no API access).
- Admin notices (N.114, in place of Telegram): `add_admin_notice(kind,
  details, quiet_for)` (service role; kinds `collection_stopped`,
  `collection_resumed`, `github_token_refused`, `github_token_expiring`,
  `listings_pruned`, `database_growing`, `tax_tables`, and the weekly
  checks' findings `score_check` and `spelling_check`, N.232, and the
  app's new errors `app_errors`, N.234; nothing when the same was kept within
  `quiet_for`) stores it in `admin_notices` (RLS, no API access) and
  starts `notices.yml` (`dispatch_workflow`); `bin/admin_notices.dart`
  and `report_run.dart` take the waiting ones (`take_admin_notices`, a
  10-minute lease) and push them to the admins' devices in each one's
  language (`adminNoticePush`, a tap opens "Estado da recolha";
  `mark_admin_notice_sent` when a device took it, none exists, or 24 h
  on). pg_cron `prune-admin-notices` (`47 3 * * *`) deletes those sent 90
  days ago. A dead GitHub token can't start notices.yml: its warning
  comes 14 days before, and the app's Recolha line tints after 12 h.
- Space: pg_cron job `prune-unfollowed-listings` (`37 3 * * *`) runs
  `prune_unfollowed_listings()`: only once the database reaches 400 MB
  (80 % of the free 500 MB), it deletes listings of models nobody follows
  that are gone (removed/sold) for 30+ days, from the sites, and not a
  favourite, alerted, or the earlier ad of a relist or duplicate; a
  deletion keeps an admin notice. The file doesn't shrink (the space is
  reused), so it keeps pruning daily while above. Before that, pg_cron
  `check-database-growth` (`57 3 * * *`, N.144) keeps the day's size
  (`database_sizes`, 90 days, no API access) and `check_database_growth()`
  keeps the notice `database_growing` (weekly at most) when the growth of
  the last four weeks reaches 400 MB, or 500 MB above it, within 60 days.
- The app's errors (N.234): the app sends each uncaught error to
  `record_app_error(message, stack, route, platform, build)`
  (authenticated: every session, anonymous visitors too; nothing without
  `auth.uid()`). It keeps no account: `app_error_text()` removes phone
  numbers, e-mail addresses, a token after `token=`/`key=`/`Bearer` and
  runs of 40+ letters and digits, and cuts the texts (500 characters, 30
  stack lines); the route loses its query and ids (`:id`). One row per
  kind in `app_errors` (RLS, no API access): `fingerprint` is the md5 of
  the platform, the message and the stack's first 3 lines with numbers
  left out, so a repeat (or the same error in another build) only adds to
  `times` and `last_seen_at`; at most 50 new kinds a Lisbon day. pg_cron
  `check-app-errors` (`23 18 * * *`) runs `check_app_errors()`: deletes
  the kinds not seen for 30 days, then keeps the notice `app_errors`
  (how many new kinds since the last one, at most a week back, and how
  often; never a message, since any visitor's session can write one).
- Anonymous users: pg_cron job `prune-anonymous-users` (`43 3 * * *`)
  runs `prune_anonymous_users()`: deletes anonymous users made 30+ days
  ago with no session used in 30 days (`auth.sessions`; they own nothing,
  foreign keys cascade). Accounts are never touched; a pruned visitor
  just signs in anonymously again.
- Gone favourites (N.124): pg_cron job `prune-gone-favourites`
  (`29 * * * *`) runs `prune_gone_favourites()`: deletes the favourites
  whose ad is removed or sold and was last seen a day ago or more (a run
  that missed an ad brings it back on the next full read; the note,
  checklist and visit go with it). The removal alert comes first, in the
  run that removes the ad; a relist then alerts only through alerts still
  shown (`back_on_market`). Before deleting, it saves for each such
  favourite of a catalog model the search for the next bike like it
  (N.228; the app's `similarSearchFilters`, compared by
  `database_mirror_test.dart`), named in the account's language, with
  `saved_searches.expires_at` 60 days on, unless the owner already has
  a search with those criteria (the N.84 button's) or kept a bike from
  that ad ("A minha mota", N.233), and only as many as
  the account has room for of its 50 (N.153; newest first: the limit's
  trigger would otherwise stop the pruning of every account); it first
  deletes the searches whose `expires_at` has passed. An edit in the app clears
  `expires_at` (the search is then the owner's).
- Estimate accuracy (N.197): pg_cron job `refresh-estimate-accuracy`
  (`23 4 * * *`) runs `refresh_estimate_accuracy()` (service role only):
  rewrites this month's and last month's rows of `estimate_accuracy`
  (readable by everyone, so the public page reads a few numbers and never
  a function over many ads; details in `scoring.md`).
- Sale months (N.198): pg_cron job `refresh-sale-months` (`37 4 * * *`)
  runs `refresh_sale_months()` (service role only): rewrites
  `sale_months`, per calendar month the ads put up in the last three
  years (at least 30 days ago) and the share that likely sold within 30
  days (readable by accounts only; details in `scoring.md`).
- The app's next-run time (`collection_text.dart`, `collectionHours` and
  the EU summer-time rule) mirrors `collection_due`: change both together
  (`database_mirror_test.dart` compares the hours).
- Messages to the seller (N.225, `20261209180114_ai_seller_message.sql`):
  `write_seller_message(p_listing, p_kind, p_language, p_amount, p_counter,
  p_cheaper_count, p_cheaper_from, p_again)` (accounts only) has Gemini
  write one of Negociar's messages (offer, offer again, last offer,
  accept, walk away, dealer; N.226, `20261209225925_ai_first_seller_message.sql`:
  `first`, the first message of "Mensagem para o vendedor", no amount)
  in pt, en, es, fr, de or it. The facts are
  gathered in SQL from the ad (bike, year, km, price and first price,
  price drops, days on sale, relist, estimated value, seller type, place,
  service book, owners, origin, warranty, the description's signals and
  extras, the description itself up to 1500 characters with phone numbers
  stripped) and from the caller's own visit checklist (items marked as a
  problem); the app sends only the kind, language, amounts and the
  cheaper ads' count and lowest price, so the key can't be made to write
  arbitrary text. Gemini (`gemini_model()`, `gemini-flash-lite-latest`) is
  called synchronously through the `http` extension (`gemini_generate`,
  service only; 7 s, under the authenticated role's 8 s statement timeout; the key from
  the Vault secret `gemini_api_key`, 55000 without it). Each answer is a
  row of `ai_seller_messages` (no API access; deleted with the ad or the
  account): the same request returns the kept text unless `p_again`, and
  an account gets 30 calls in any 24 hours (54000; failures count). A
  failed call returns `{"message": null}` and the app shows the fixed
  message. `ai_seller_message_test.sql` (the http extension stubbed).
- Watch out: `greatest`/`least` ignore nulls.
