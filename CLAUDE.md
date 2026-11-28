# Motorcycle Deal Tracker

Personal web app/PWA (single owner: Rafael) that watches the Portuguese used
and semi-new motorcycle market, tracks price and status history, and ranks
listings with an explainable **Deal Score** plus a separate **Risk Score**.
Alerts go to the app and to each account's devices as notifications (Web
Push; Firebase Cloud Messaging in the Android app), and so does each account's weekly summary; the
database's own warnings (watchdog, GitHub token, space and its growth, tax tables) reach
the admins' devices the same way (`admin_notices`, N.114). Others join through
invite links made in the app.

Progress lives in `docs/roadmap.status.md` (step by step) and
`docs/concept.status.md` (against the original concept). **Update both in
the same PR as the work.** Also keep the READMEs (`README.md`,
`app/README.md`, `collector/README.md`) and this file true in the same PR
when a change affects what they say (screens, commands, secrets, layout,
pipeline, rules).

Catalog (table `motorcycles`): 13 models. Each account chooses its own
models and first years in the app ("Modelos acompanhados", table
`user_models`); the collector searches every model any account follows
(`motorcycles.is_active` = someone follows it or asked
its value in the last 30 days, `min_year` = the earliest
year asked, kept by `refresh_collected_model()`), so one collection fills
the database for every account. An account may also set a last year
(`user_models.max_year`, `set_model_years`, `my_max_year`; N.108): newer
ads leave its lists, alerts and summary (`user_tracks`), never the
collection or the market figures. Collected at the switch: Yamaha MT-07,
Yamaha R7, Honda CB650R, Honda CBR650R. Available: Tracer 7, R1, R3, R9,
CB125R, CB300R, CBR500R, CB750 Hornet, CBR600RR. Any account can add more
from the app (it then follows them):
brand and model picked from `site_models` (the sites' filter lists, stored
by every import from the search pages; view `site_makes` for the brands;
both lists in name order, each opening with a search box:
`SearchablePickerField`, `core/widgets/`, `core/formatting/name_search.dart`),
optional engine size (name "Forza 350", Standvirtual `q-350`, engine range
+-10 %; a model named with a size but added without one gets that size's
range, `engine_range_from_name`), or brand and model entered by name.
Both OLX and Standvirtual are always searched: `ensure_model_searches()`
keeps existing addresses and fills missing ones with `catalog_search_url()`
(known site ids first; model words otherwise, plus the brand if its filter
is unknown). Existing single-source models are backfilled too. The form
never asks for search URLs; aliases sit under "Outros nomes do modelo".

## How to work on this project

- Rafael wants you to **make the technical decisions yourself** (best,
  most robust option) and explain them briefly, not present menus of choices.
  Ask only when a decision is really his (cost, risk he takes on, loosening
  the fetching rules).
- **Prefer tools without AI.** AI is fine only where it is free, and a
  fixed, free tool wins whenever it can do the same job. The app and the
  collector use no AI (scores, estimates and alerts are rules and
  statistics), except the weekly description check (N.55: Gemini's free
  tier reads a sample of the week's ads; the disagreements with the rules
  are a report for fixing them with tests, never a score; beside it the
  weekly score check, N.61, and spelling check, N.137, without AI, and the model specifications,
  N.76: API Ninjas' data, no AI). Checks: analyzer rules (`*/analysis_options.yaml`, with Dart
  3.11-3.14's lints, N.40, N.112),
  `make duplication` (jscpd), `make coverage` (floors in the Makefile),
  `make lint-scripts` (actionlint, shellcheck), `make dead-code`
  (dart_code_linter, app only), `make sql-lint`
  (plpgsql_check, splinter, squawk, safeupdate), mutation testing (by
  hand), Dependabot (minor and patch updates merge themselves), the
  weekly tax-table check (N.114); no Claude workflow since N.114.
- Work in small verifiable steps: implement → test → commit. Each step ends
  with a definition of done.
- Answers to Rafael in English; **all UI text has Portuguese (pt-PT) and
  English (en-GB) resources**, Portuguese by default. Portuguese speaks to
  the user as "você" ("Verifique", "a sua conta"; never "tu", checked by
  `app/test/voice_test.dart`, including the Portuguese ARB). Code, comments
  and commit messages are in English.
- Commit style: `feat(scope): what (step id)`, e.g.
  `feat(alerts): push new alerts to the devices after each run (11.1)`.
- Flow: push to the `claude/...` branch, open a PR, Rafael merges. Once a PR
  is merged, start the next work from a fresh `origin/main`.
- **Migrations** are applied on merge: `deploy-web.yml`'s `migrate` job
  asks the database which migrations it is missing (dry run; not the
  merge's diff: a queued deploy is replaced by the next merge's, so a
  merge's own run may never happen); if any, it runs `make db-test` again, then
  `tool/apply_migrations.sh` (psql through the Session pooler, each
  migration in one transaction with its row in the CLI's
  `supabase_migrations.schema_migrations`; not `supabase db push`, which
  rewrites a pooler URL to the IPv6-only direct host; secrets
  `SUPABASE_DB_URL` + `SUPABASE_DB_PASSWORD`, joined and TLS-required by
  `tool/db_url.py`), and only then deploys the app. Never change, rename or delete a migration already on `main` (it
  may be live; add a new one); new ones must sort after main's latest
  (`tool/check_migrations.sh`, also run by `check.yml`). The collector runs
  from `main` on its own schedule, so keep a migration compatible with the
  code on `main` before the merge. `make db-push` still works by hand.
- You cannot reach Supabase from the sandbox. SQL tests live in
  `supabase/tests/*_test.sql` (`make db-test`, also run by `check.yml`):
  `tool/db_test.sh` applies every migration (each in one transaction, as
  the merge does: a new enum value can't be used in the file that adds it)
  to a fresh Postgres after
  `supabase/tests/stubs.sql` (roles, `auth`, pg_cron/pg_net/Vault
  stand-ins, Supabase's default grants), then runs each test in a
  transaction that is rolled back; a test fails by raising (`assert`).
  `set local test.uid` / `test.jwt` act as a user. `now()` is fixed inside
  a transaction, so date rows explicitly when their order matters. Add or
  extend a test with every migration that changes behaviour. Run `make schema` with
  every migration and commit `supabase/schema.sql` (today's version of
  every function, table and grant in one file; `make sql-lint` fails
  when it differs). `make sql-lint`
  must stay clean: fix a splinter finding, or allow it in
  `supabase/lint_allow.txt` with the reason.
- Flutter is not installed in the sandbox and must not be downloaded: Rafael
  tests the app. The project pins Flutter 3.50.0 (`.fvmrc`, FVM and every
  Flutter workflow) and its bundled Dart 3.14.0 (`.dart-version`, standalone
  collector jobs and the cloud session hook). Keep both aligned when
  upgrading; app and collector SDK minimums match. The collector uses
  Dart 3.13's primary constructors (`class const X({required final T a})`,
  work in field initializers or `this { ... }`) and dot shorthands
  (`site == .olx`); the app uses primary constructors too, and dot
  shorthands where the type is plain (N.39: switch cases, comparisons
  with a typed value, the `AppLanguage` defaults). Pure Dart logic in the
  app can be tested with plain Dart (`package:test`) on copies of the
  files. The deploy runs `flutter test`
  and `flutter build web --wasm --no-deprecated-js-interop` (WebAssembly
  where the browser supports it, on Chromium and Firefox 147+:
  `web/flutter_bootstrap.js`'s `wasmAllowList`, N.90; not Safari, which
  never got past the spinner with it, N.91; JavaScript otherwise; the
  build fails on `dart:html`/`dart:js_util`/`package:js`).
  Flutter 3.50 deprecated `package:flutter/material.dart`: the app imports
  `package:material_ui/material_ui.dart` (never flutter's material or
  cupertino) and its localizations come from `appLocalizationsDelegates`
  (`core/localization/localizations.dart`), not the generated list.
  `web/_headers` makes the page cross-origin
  isolated with COEP `credentialless` (N.85: skwasm draws on its own
  thread; `require-corp` would block the listing photos, whose CDN sends no
  CORP header; `tool/test_web_headers.py`).

## Layout

```
app/        Flutter Web/PWA (package name: motorcycle_deal_tracker)
collector/  Pure Dart CLI: fetch, parse, store, score, alert (service-role key)
supabase/   Migrations (Postgres: scoring, alerts, views, RLS); tests/ SQL tests;
            schema.sql: the schema they produce, to read (never applied)
docs/       sources.md (data-source decisions, keep updated), hosting.md
            (also how to replace each secret),
            roadmap.status.md, concept.status.md, code-quality.md and
            test-hardening.md (backlogs worked by hand since N.114),
            paid-plans.md (paid plans and other income: a plan, not
            started; roadmap Sprint 16), feature-review.md (the review
            of every feature, 2026-10-31: findings and their order,
            steps F.1-F.11; tick them there as they are done),
            bug-hunt.md (the second bug hunt, 2026-11-15:
            steps B.1-B.6, ticked there too), performance-hunt.md
            (2026-11-16: measured costs, steps PF.1-PF.7)
.github/workflows/collect.yml     Collection at 00:00 and every 2 h
                                  from 08:00 to 22:00 (Lisbon time),
                                  started by Supabase pg_cron (see below);
                                  in full at 00, 08, 14 and 20 h, light
                                  (R.2) otherwise (input `read`); then
                                  its job `photos` calls photos.yml
.github/workflows/photos.yml      The photo fingerprints and damage hints
                                  (`make photos`, P.1/P.2; Python and
                                  the cached CLIP model,
                                  tool/photo_model.sh; a failure warns):
                                  after each collection, and at once when
                                  an account asks for every photo of an
                                  ad (P.7); one run at a time (concurrency
                                  `photos`); its own photo state cache
.github/actions/collector         Shared steps: Dart and the collector's
                                  dependencies (collect, photos,
                                  push-test, weekly-summary); input
                                  `compiled: 'true'` (collect, photos,
                                  N.117): the programs of
                                  `make collector-exe` from the cache
                                  (key: image + the collector's code;
                                  on a hit no Dart at all), run with
                                  `BIN=build/bin`
.github/workflows/weekly-summary.yml  Mondays 08:52 Lisbon time (pg_cron): each account's
                                  summary of the week, kept for the app and
                                  pushed to its devices (bin/weekly_summary.dart);
                                  input `account`: only that one;
                                  without one, also keeps the month's value
                                  of each owned bike and pushes it (N.80,
                                  `record_owned_bike_values`), and calls text-audit.yml,
                                  score-check.yml, spelling-check.yml,
                                  model-specs.yml, tax-tables.yml and
                                  backup.yml
.github/workflows/text-audit.yml  The description check (N.55,
                                  bin/text_audit.dart): up to 60 of the
                                  week's ads (`text_audit_sample`) and 40
                                  unmatched titles (`unmatched_title_sample`)
                                  to Gemini's free tier (audit/gemini.dart,
                                  `GEMINI_API_KEY`, var `GEMINI_MODEL`:
                                  models in order, by default
                                  Flash-Lite then Flash);
                                  audit/text_audit.dart compares with the
                                  rules, report in the run's summary;
                                  writes only its request count
                                  (N.101); no key: skipped
.github/workflows/score-check.yml The score check (N.61, bin/score_check.dart,
                                  no AI): per model, how its gone ads left
                                  and where the likely sales sat against
                                  the estimate (`score_check_models`); per
                                  Deal Score band, how many sold within
                                  14 days (`score_check_bands`) and how
                                  fast its ads went: found after, at
                                  night, likely sales up for, within a
                                  day, seen once, first alert
                                  (`score_check_speed`, N.138);
                                  audit/score_check.dart flags what looks
                                  off; report in the run's summary;
                                  writes nothing
.github/workflows/spelling-check.yml  Misspelt rule words (N.137,
                                  bin/spelling_check.dart, no AI): the
                                  last 30 days' ads (`spelling_check_texts`),
                                  words a letter or two off a word the
                                  rules depend on, the text around them
                                  read as written and corrected by the
                                  database's rules (`text_rule_codes`);
                                  audit/spelling_check.dart, report in
                                  the run's summary (`notMisspellings`:
                                  words that are fine); writes nothing
.github/workflows/model-specs.yml The catalog's empty figures from API
                                  Ninjas (N.76, bin/model_specs.dart,
                                  `API_NINJAS_KEY`; no key: skipped):
                                  models never asked or missing a figure
                                  30 days on (`model_specs_to_check`),
                                  `store_model_specs` fills only empty
                                  ones; differences from the typed figures
                                  in the run's summary
.github/workflows/backup.yml      The weekly database backup (N.79):
                                  tool/backup.sh (pg_dump of public and
                                  the accounts, the database's own
                                  Postgres version), encrypted with
                                  `BACKUP_PASSPHRASE` (gpg AES-256), the
                                  artifact `database-backup` kept 90 days;
                                  then restored into an empty database
                                  the migrations made
                                  (tool/restore_backup.sh, the script a
                                  real restore uses; docs/hosting.md);
                                  no secret: skipped
.github/workflows/push-test.yml   A test notification (bin/push_test.dart) to the
                                  devices of whoever asked in the app; input
                                  `kind`: an example of one alert or
                                  collection message (`pushTestKinds`)
.github/workflows/check.yml       On every pull request to main, parallel
                                  jobs: app (`make app-analyze`, `dead-code`),
                                  app-test (0..n) and collector-test (0..n)
                                  (each a shard of its suite's test files,
                                  `make app-test-coverage` /
                                  `collector-test-coverage` with TEST_FILES;
                                  how many and which files: job `plan`,
                                  `tool/test_shard.py plan`, about 40 s of
                                  tests each, at most 8, each file weighed
                                  by its time in the last run's artifact
                                  `test-times` (this repo's runs only;
                                  bytes without one); `check` writes it),
                                  smoke (`make app-smoke`, offline Chrome
                                  flow) and collector-db (migrations,
                                  `lint-scripts`, `collector-lint`,
                                  `tool-check`, `duplication`, `sql-lint` with
                                  `db-test` on a Postgres service); the
                                  collector's jobs use the shared
                                  .github/actions/collector, collector-db
                                  checks that the collector compiles (N.117) and starts; each test
                                  runs once; only the jobs the PR's files
                                  need run (`plan`, tool/changed_areas.py,
                                  N.115: docs alone none, the collector or
                                  database alone no Flutter); the job
                                  `check` passes only when all ran or were
                                  skipped as not needed, then takes each
                                  suite that ran's coverage floor over its
                                  shards' lcov merged (`app-coverage-floor`,
                                  `collector-coverage-floor`)
.github/workflows/preview-web.yml Every PR touching app/: the app built and
                                  published to pr-<number>.<project>.pages.dev,
                                  linked in one comment on the PR (real
                                  database; the PR's migrations not applied);
                                  Lighthouse (mobile) scores, load times,
                                  largest element, biggest downloads and
                                  failed checks in that comment (report
                                  only, tool/lighthouse_summary.py; the
                                  whole report kept 14 days as the run's
                                  artifact lighthouse-pr-<number>); older builds
                                  deleted on each push, the preview deleted
                                  when the PR closes
.github/workflows/deploy-web.yml  On merges touching app/ or adding
                                  migrations: apply the migrations the
                                  database is missing (tested again
                                  first; skipped if none) while the app's
                                  tests run on the merged code and the web
                                  app and the Android APK are built (jobs
                                  web, android); only when the migrations
                                  and tests passed, publish them (deploy:
                                  Cloudflare Pages; android-release)
                                  (job android, tool/android_build.sh:
                                  app/android made by `flutter create`,
                                  never committed, fitted by
                                  tool/android_manifest.py; ~/.gradle and
                                  the NDK cached, tool/android_cache_keys.sh,
                                  android-check.yml only reads them; signed with
                                  the secrets' key; android-release puts it
                                  on the GitHub release
                                  `android` with android.json, the build
                                  number the app compares with its own)
.github/workflows/android-check.yml  PRs touching app/packages, the
                                  pubspec or the Android build scripts:
                                  the APK built (not signed or published),
                                  so a broken Android build shows before
                                  the merge
.github/workflows/mutation.yml    Mutation testing without AI (mutation_test,
                                  tool/mutation.py) on the files in
                                  */mutation_targets.txt: by hand only
                                  ("Run workflow", N.114), every target
                                  (4+4 parallel jobs). Report (run summary,
                                  HTML artifacts); fails below
                                  `MUTATION_FLOOR` (N.4, in the workflow)
.github/workflows/notices.yml     The database's warnings to the admins
                                  (N.114, bin/admin_notices.dart,
                                  notify/admin_notice_push.dart): started
                                  by add_admin_notice (dispatch_workflow);
                                  report_run.dart also sends any waiting
.github/workflows/tax-tables.yml  With Monday's summary (N.114): the year's
                                  ISV Tabela C and IUC category E from the
                                  Tax Authority's PDF (tool/tax_tables.py,
                                  pdftotext, no AI) against isvBands,
                                  iucBands, motorcycle_isv and the table
                                  years; a difference: admin notice
                                  `tax_tables` (again after 30 days)
.github/workflows/dependabot-merge.yml  Dependabot's grouped minor and
                                  patch PRs (app-minor, collector-minor,
                                  actions-minor) squash-merged once every
                                  check on their head commit passed
                                  (`--match-head-commit`); an app update
                                  then starts deploy-web.yml (a merge by
                                  the workflow's token starts no push
                                  workflow); majors wait for Rafael
.github/dependabot.yml            Weekly dependency PRs (app, collector, Actions)
                                  (not shared_preferences_android 2.4.28 or
                                  path_provider_android 2.2.23: their JNI
                                  releases fail in the release APK)
.claude/hooks/session-start.sh  Cloud sessions only: Dart SDK on PATH, collector
                                  dependencies, local Postgres (PGHOST set), so
                                  make collector-check / tool-check / db-test run
Makefile    All commands (`make help`)
```

## Commands

```
make check                     analyze + test app and collector, test tool/ (before every commit)
make coverage / duplication    coverage floors (runs the tests; app-coverage / collector-coverage
                               one side; CI runs them in shards: TEST_FILES, or SHARDS=n SHARD=i) and
                               copy-paste check (also in CI)
make lint-scripts              actionlint on the workflows, shellcheck on tool/*.sh (also in CI)
make dead-code                 unused code and files in the app (dart_code_linter; also in CI)
make app-run                   run the app in Chrome (app/env/dev.json)
make app-smoke                 offline Chrome flow; matching ChromeDriver on PATH
make db-new NAME=x / db-push   create / apply migrations (merging applies them too)
make db-test                   migrations + SQL tests on a local Postgres
make schema                    db-test, then rewrite supabase/schema.sql (tool/schema_snapshot.sh)
make sql-lint                  db-test, then plpgsql_check, splinter (supabase/lint_allow.txt),
                               squawk on new migrations (.squawk.toml) and safeupdate
                               (tool/safe_updates.py), and supabase/schema.sql up to date; also in CI
make searches SITE=olx|standvirtual   write the tracked models' searches
make fetch-dry|fetch SITE=...  download those search pages (polite, capped)
make collect-dry|collect SOURCE=manual|standvirtual|standvirtual-search|olx-search FILE=... [ARGS=--full]
make enrich-dry|enrich         read Standvirtual listing pages for details (10 by default)
make photos-dry|photos         photo fingerprints of new listings (bin/photos.dart, photo CDN,
                               5 min, 200 listings; ARGS=--max=N), and damage hints when
                               PHOTO_MODEL_DIR names the CLIP model (tool/photo_model.sh)
make refresh ARGS=--full       one process for both sites (bin/refresh.dart): searches -> fetch
                               -> import (with removal) -> enrich, then scores/alerts once
                               (ARGS="--full --light": light run, R.2)
make refresh-olx|refresh-standvirtual   the same for one site
make collector-exe             compile refresh, report_run, photos to collector/build/bin (N.117);
                               make refresh|photos BIN=build/bin runs them (collect.yml, photos.yml)
make push-test                 send a test notification to the admins' devices (Web Push)
make weekly-summary [ARGS=--dry-run]   make and send (or print) each account's weekly summary
make text-audit [ARGS=--ads=20]        the description check against Gemini (GEMINI_API_KEY)
make score-check [ARGS=--days=14]      the estimates and Deal Score against likely sales (N.61)
make spelling-check [ARGS=--days=14]   misspelt rule words in the recent ads (N.137, no AI)
make model-specs                the catalog's missing figures from API Ninjas (N.76)
make mutation PKG=collector|app FILES="lib/..."   mutation testing of those files
                               (needs `dart pub global activate mutation_test`)
```

The browser smoke uses the SDK's `integration_test`, the real `App` and
router, and in-memory repositories from
`app/integration_test/support/interface_fixture.dart` (also used by the
widget tests). It needs no Supabase credentials and does not test sign-in
or native pushes. CI runs it separately from `make check`. Collector HTML
parsing uses pure-Dart `html`; the fetcher's time comes from `clock`, with
`fake_async` for deterministic timing tests and no fetching-policy changes.

Local secrets live in `collector/.env` (gitignored, loaded by the Makefile):
`SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`. GitHub
Actions uses repository secrets with the same names, plus `SUPABASE_PUBLISHABLE_KEY`, `CLOUDFLARE_API_TOKEN` and
`CLOUDFLARE_ACCOUNT_ID` for the web deploy, `ANDROID_KEYSTORE_BASE64` and
`ANDROID_KEYSTORE_PASSWORD` for the Android app (PKCS12, alias `upload`;
the same key forever, or updates won't install), `SUPABASE_DB_URL` (Session
pooler connection string, `[YOUR-PASSWORD]` left in) and
`SUPABASE_DB_PASSWORD` for the migrations, `FIREBASE_ANDROID_CONFIG`
(the Firebase project's `google-services.json`, built into the APK) and
`FIREBASE_SERVICE_ACCOUNT` (its service account key, the collector's
sender) for the Android app's notifications, `GEMINI_API_KEY` for the
weekly description check (N.55), `API_NINJAS_KEY` for the catalog's
figures (N.76), `BACKUP_PASSPHRASE` for the weekly encrypted
database backup (N.79). Supabase's Vault holds `github_dispatch_token`
(starts the scheduled workflows and notices.yml), `vapid_private_key` (Web
Push) and `service_url` / `service_role_key` (Auth's admin API, for
invites; written by the collector on each run).

## App conventions (Flutter)

- Localization: Mais › "Idioma" / More › "Language"; bundled
  `app/lib/l10n/app_pt.arb` and `app_en.arb`, generated by `flutter gen-l10n`
  (`l10n.yaml`; generated Dart is ignored). Widgets use `context.strings`
  and `context.language`; text helpers and formatters receive `AppLanguage`,
  never a mutable global Intl locale. `LanguageCubit` follows the account
  lifecycle: cached device choice at startup, that account's own choice
  on sign-in (Portuguese when unset), device choice retained on sign-out.
  Real accounts save to owner-only `account_languages`; anonymous choices
  stay local. Load/save errors are explicit, not Portuguese fallbacks;
  only a cached code this build doesn't know reads as no choice (an
  error there would stop every start).
  Locale changes preserve the router and relocalize errors from structured
  state. Seller content, user-entered names/notes, model/place names and raw
  technical diagnostics are never translated. The collector's separate
  pure-Dart catalog localizes each account's notifications and summary;
  stored weekly-summary JSON stays language-independent. No translation
  service or runtime AI.
- Start: `main.dart` runs `Startup` (`app/startup.dart`), which draws at
  once (Android keeps its splash until the first frame): a spinner while
  Supabase (20 s at most) and the session start, then the app, or the
  reason it failed with "Tentar novamente". The first listings are asked
  for during the sign-in, not after it (no session reads as an anonymous
  one). That screen is a bare
  `Theme` + `Material`, never a `MaterialApp` (on the web its navigator
  would overwrite a notification's `/#/deals/<id>` and its `Title` the
  `theme-color`).
- Clean architecture per feature: `domain/` (entities, repository interfaces),
  `data/` (models with `fromJson`, Supabase repositories), `presentation/`
  (cubits, pages, widgets). Features (F.10): `listings` (Ofertas, the
  ad, the catalog and "Modelos acompanhados"), `alerts` (Alertas and the
  weekly summary), `saved_searches`, `favourites` (with the viewing
  checklist), `compare`, `market` (market behaviour, the model's market
  page, time to sale; "Comparar dois modelos" on that page, N.81:
  `model_comparison_text.dart`, `ModelComparisonCard`, rows shown with the
  listings comparison's `CompareRowView`), `valuation` (a bike's value, the import
  calculator, the cost of ownership, "A minha mota": `owned_bikes`,
  `OwnedBikesCubit`, "Comprei esta" on the ad's Negociar, N.67; the
  valuation page (`BikeValuePage`, one form for its three
  `ValuationMode`s, N.145) keeps only the form and its state: its queries
  in `bike_value_queries.dart`, the result under it in `BikeValueResult`,
  the form's parts in `TypedAdFields`, `ComparableYearsFields` and
  `CheckAdSourceFields`; any
  model through "Outra marca ou modelo…", N.120, without collecting it
  (N.121: only following or asking its value does); its value
  month by month, `owned_bike_values`, kept and pushed by the Monday
  summary, N.80),
  `collector_status`, `settings`
  (the "Mais" tab).
- Text built from data lives in pure functions (`*_text.dart`) with tests.
- State: flutter_bloc Cubits + Equatable states. DI: get_it. Shared cubits
  (`ListingsCubit`, `SavedSearchesCubit`, `AlertsCubit`, `CollectorStatusCubit`,
  `FavouritesCubit`, `ListingCardPreferencesCubit`, `LanguageCubit`,
  `HomePlaceCubit`, `OwnedBikesCubit`, and `SessionCubit` for the signed-in state: widgets never
  read Supabase's auth directly) are lazy singletons, provided in routes with
  `BlocProvider.value`. The shell (`AppShell`) loads `AlertsCubit` at start
  and on app resume for the unread badge on Alertas, `FavouritesCubit`
  at start for the stars on the cards (and on resume sends the checklist
  marks kept offline, `sendUnsent`), and `HomePlaceCubit` (the account's
  home) at start for the distance sort and filter. `ListingsCubit`,
  `SavedSearchesCubit`, `AlertsCubit`, `FavouritesCubit` and
  `HomePlaceCubit` inherit `AccountScopedCubit`
  (`core/auth/account_scoped_cubit.dart`): they follow `SessionCubit`'s
  account id themselves, clear and reload on account changes or sign-out,
  and ignore earlier in-flight loads and writes, including optimistic
  rollbacks and match counts. Auth widgets never reload them. The same
  account's token refresh and anonymous startup do not reset them;
  listing filters and sort survive account changes. DI closes these
  singletons and their session subscriptions.
  `ListingCardPreferencesCubit` loads on first use and follows
  `SessionCubit`'s user id itself: a different account or sign-out resets
  the cards at once, ignoring earlier in-flight loads and saves.
- Routing: go_router `StatefulShellRoute` (Ofertas / Favoritos / Pesquisas
  / Alertas / Mais; F.9, F.12: Pesquisas inside Alertas was hard to find,
  so it is its own tab again; Alertas carries the unread badge). Account, "Modelos acompanhados" and collection status live in Mais,
  in sections (Recolha de dados first, then Conta, Pessoal, Ferramentas,
  Notificações, A app; UI.6: each icon in a `SettingsIcon` square, names
  in `AppTheme.groupLabel`) plus "Administração" for admins only (`AdminTiles`; `MorePage`
  asks `isAdmin()` once per account). Recolha de dados is one line for
  everyone (`CollectionLineTile`, `collectionLine`: the last run and the
  next, tinted when the last failed, was blocked or is 12 h old; only the
  next for an anonymous session); admins tap it for "Estado da recolha"
  (F.5). Long choices (the filters' models, place, scores and equipment;
  a model's colours) fold into `CollapsibleSection` (`core/widgets/`), whose closed
  line says what is chosen (`chosenSummary`); the filters sheet keeps its
  title and Limpar/Aplicar fixed while the choices scroll.
  Switching tabs uses `context.go`; full pages outside the shell
  (`/models`, `/market`, `/worth`, `/import`, `/check-ad` (`?link=`), `/compare?ids=a,b,c`,
  `/summary`, `/my-bike`, `/ad-shortcut`, `/dealer?name=…`, `/shared-favourites?owner=…`)
  and an ad (`/deals/<id>`, from anywhere) are pushed, so back returns
  where the person was; pushed pages show their own address
  (`GoRouter.optionURLReflectsImperativeAPIs`, set in `main.dart`). The
  ad and its photos (`/deals/<id>/photos`, `extra` = `PhotoViewerArgs`,
  JSON so the browser's history keeps it) open on the root navigator
  (`parentNavigatorKey`), above the tab bar. An ad opened from a list
  (Ofertas, Favoritos, the comparison, another ad) is pushed with
  `extra: AppRoutes.fromList` and opens on the part last read; any other
  way in (a notification, an alert, a shared link) opens on Avaliação
  (F.4). Its bar names the bike once the heading scrolls away and
  carries the share button (UI.2; `ShareListingButton`) (`shareOrCopy`, `core/widgets/share_or_copy.dart`, also
  the invites' and "Partilhar a app") sends `listingLink` with
  `listingShareText`. Android's back on a tab
  other than Ofertas goes to Ofertas (`AppShell`'s `PopScope`). Every
  in-app back arrow calls `goBack` (`core/widgets/page_back_button.dart`):
  in the browser `history.back()` while the entry before is the app's
  (`core/platform/browser_back.dart`), else pop or the fallback in place
  of the current entry (`Router.neglect`); a plain pop on the web would
  add an entry, and the back swipe would reopen the page.
  The comparison picks live in `CompareCubit` (lazy singleton, max 3);
  its table is `compare_text.dart` (`compareRows`, tested).
- Formatting: `Formatters.price`, `.mileage`, `.date`, `.daysAgo`,
  `.percent` ("5,3 %": decimal comma, space before the sign)
  (`core/formatting/formatters.dart`). A listing is an "anúncio" (Ofertas
  is only the tab's name); a repeat of another listing is "duplicado".
- Auth: anonymous session on first visit; accounts sign in with email +
  password. Accounts come from invites (no SMTP, no open sign-up): an
  admin (`app_admins`, `is_admin()`, `require_admin()`; the oldest account
  was the first) creates one in Mais › Administração › "Contas e convites" (`create_invite`,
  table `invites`: one account, 14 days) and shares the link
  (`/#/join?code=…`, `core/platform/share.dart`: the phone's share sheet,
  else the link is copied); the invite page calls `redeem_invite`, which
  makes the account, already confirmed, through Supabase Auth's admin API
  (`auth_admin_request`: the `http` extension with the URL and
  service-role key the collector stores in the Vault each run,
  `store_service_access`; never writes `auth.users`), then signs in.
  Admins also list accounts (`admin_accounts`), make or unmake admins
  (`set_admin`, never themselves) and remove accounts (`remove_account`),
  and start `collect.yml` now from Mais › Administração
  (`start_workflow`: GitHub's dispatch API through `http` with the Vault
  token, at most once per 15 minutes, `workflow_starts`; the collector's
  caps still apply). Any signed-in account can also start `push-test.yml`
  (once per 30 seconds per account; Mais › "Notificações neste aparelho" ›
  "Enviar notificação de teste", which asks which: `start_workflow`'s
  `p_kind`, the workflow's input `kind`; `bin/push_test.dart` sends that
  account's devices an example of that notification, built by the real
  builders on one of its live listings and marked as a test) and
  `weekly-summary.yml` for itself ("Enviar o resumo da semana", there and
  on the summary page; the account goes as the workflow's input
  `account`, once per 2 minutes). The app's start calls share
  `start_workflow.dart`. Full pages outside the shell show
  `PageBackButton` (`core/widgets/`, `goBack`): pops, or, opened from a
  notification with nothing beneath, goes to Mais.
  Catalog
  changes go through RPCs that call `require_account()` (signed in, not
  anonymous). Models per account: lists read `listings.in_my_models` and
  `motorcycles.tracked_by_me` / `my_min_year` (computed fields: the
  caller's own list, or every collected model for an anonymous session; a
  new account follows nothing). Saved searches match only their owner's
  models (`owner_tracks`). Notifications reach each account's own devices
  (Web Push, see Alerts).
- Android app: the same code built as an APK by the deploy (`--dart-define`s
  in `core/platform/app_build.dart`: `APK_URL`, `APP_BUILD`, `WEB_URL`).
  Browser-only code sits behind conditional imports (`*_stub.dart` /
  `*_web.dart`); links to share use `webOrigin`, never `Uri.base`
  (a file in the app). Mais › "App Android" (`android_app_text.dart`,
  `android_app_tile.dart`) on Android only: in the browser it opens the
  APK; in the app it reads the release's `android.json`
  (`android_release.dart`), says whether a newer build is out, and a tap
  downloads it and opens Android's installer (no browser): the in-repo
  plugin `app/packages/apk_installer` (Java, channel
  `deal_tracker/apk_installer`, called by `core/platform/apk_installer.dart`;
  its manifest brings `REQUEST_INSTALL_PACKAGES` and the file provider).
  Android always asks to confirm the install. Notifications come through
  Firebase Cloud Messaging: the in-repo plugin `app/packages/android_push`
  (Java, channel `deal_tracker/android_push`, called by
  `core/platform/push_stub.dart`, the non-web side of `DevicePush`; its
  `DealTrackerMessagingService` shows each data message on the channel
  "Alertas" / "Alerts" (the message's language; stable channel ID `alerts`),
  also with the app closed, while switched on in Mais; a tap
  opens the message's url: `notification_link.dart`, then `appRouter.go`,
  or an ad's address outside the app). Firebase starts from resource
  strings `tool/firebase_values.py` writes at build time (secret
  `FIREBASE_ANDROID_CONFIG`; without it `PushState.nativeApp`, no
  notifications). The session is kept encrypted (`flutter_secure_storage`,
  Keystore key; `core/platform/session_storage.dart`, Supabase's
  `localStorage`; an earlier build's SharedPreferences copy is moved over
  once, `session_store.dart`), and the manifest says
  `android:allowBackup="false"` (`tool/android_manifest.py`). Links to
  the web app open the Android app (App Links, N.54): the manifest claims
  `WEB_URL`'s host (`autoVerify`, `tool/android_manifest.py`), the deploy's
  web job publishes `/.well-known/assetlinks.json` (`tool/asset_links.py`,
  the signing key's SHA-256 from keytool; upload-artifact with
  `include-hidden-files`), and go_router's redirect turns the address
  Android hands over (`/#/deals/<id>`) into that page (`appLinkLocation`,
  `notification_link.dart`). Share › Deal Tracker in another app (N.103):
  the manifest's `ACTION_SEND` text/plain filter (`tool/android_manifest.py`),
  the in-repo plugin `app/packages/share_receiver` (Java, channel
  `deal_tracker/shared_text`: `initialText` once, `shared` while running),
  `core/platform/shared_text.dart` (no-op on the web) and `openSharedText`
  (`app/router/shared_text_open.dart`): `/check-ad?link=…` with the ad's
  link (`adLinkOf`), or the text as it came, `BikeValuePage.initialLink`.
  A file to share (the ad's report PDF, N.127) goes to Android's share
  sheet through the in-repo plugin `app/packages/file_share` (Java,
  channel `deal_tracker/file_share`, `FileShareProvider` over
  `cache/shared/`, no permission; `core/platform/share_file_stub.dart`).
  The seller's ad opens through `openAd`
  (`core/platform/open_ad.dart`): in the iPhone's home-screen app it goes
  to Safari (`x-safari-https:`, `_top`), since its in-app sheet stayed
  blank behind the OLX app.
- Photos: `Image.network` with `WebHtmlElementStrategy.prefer` (the photo
  CDNs don't send CORS headers, so an `<img>` element is the only way).
  The gallery asks the CDN for at most 1280 px on the longest side
  (`photoAtSize`, `photo_url.dart`: its `;s=WxH`, proportions kept); cards
  and the comparison for the card's width in real pixels, from the screen
  (`cardPhotoBox`: steps 480/720/960/1280, N.82), Alertas' squares 480;
  only the full-screen viewer loads the original
  (`ListingPhoto.fullSize`). `web/index.html`'s early photos work out the
  same address (`cardPhotoBox` there, from the smaller of `innerWidth` and
  `screen.width`: before Flutter's viewport tag a phone reads 980 px, N.88;
  `photo_url_test.dart`).
- Lists load `ListingModel.summaryColumns`, never `*` (descriptions are big);
  the deals list is paged (40 per page, more on scroll). Back in the app
  with a list 30 minutes old or more (`AppShell`'s resume,
  `ListingsCubit.checkForNew`), Ofertas counts the ads first seen since
  it was asked for, with its filters (`countNewSince`, a count without
  rows), and shows "N anúncios novos" over the list; a tap goes to the
  top and reloads (F.7).
- Placeholder prices: an asking price under 300 € ("1 €", "consultar";
  `minRealPrice`) is no price. `Listing.askingPrice` is null for it
  (`hasPlaceholderPrice`), and every comparison, offer, strip and best
  value uses `askingPrice`; the card, the page and the comparison show
  "Preço por consultar" (`priceLabel`). The database's computed field
  `listings.asking_price` is the same: the price sorts order by it (nulls
  last) and a maximum price filters on it, as `listing_matches_search`
  does for saved searches (F.2).
- Price history (Mercado, N.128; `price_history.dart`, `PriceHistorySection`):
  placeholder prices are rows only ("Preço por consultar"), never chart
  points or a change; each row's change is against the previous real
  price; three tiles above the chart (first price, lowest, the change
  with how many changes; one height, the tallest's, N.130). The chart (N.129, `price_chart.dart`): round
  prices on the left (`priceTicks`), dates along the bottom, each stretch
  in its move's colour (drop positive, rise negative, first grey) with a
  legend, today's price labelled, a tap or the mouse shows the nearest
  price (`nearestChange`; each label's size is read before its
  `TextPainter` is disposed: reading it after threw mid-paint, N.132). Query order: postgrest's `order()` sorts
  **descending** unless told, so every `.order(` in the app and the
  collector says `ascending:` (`query_order_test.dart` in both).
- Interface: shared wordmark (`core/widgets/app_brand.dart`) and editorial
  page heading (`page_intro.dart`; Ofertas shows it only on an empty list);
  labelled filter, sort, save and comparison actions. Ofertas' header is
  one row (Filtros, the sort, the count; F.3), and "Guardar pesquisa" sits
  with the filter chips, only once there is a criterion to save. Listing
  counts say "carregados" while more pages remain.
  `AppShell` uses bottom navigation below 840px, a compact rail above it,
  and an extended sidebar from 1180px (compact with enlarged text).
  Cards size naturally on phones and with enlarged text; otherwise up to
  three columns, with aligned location/comparison footers (`ListingCard.gridHeight`
  is the grid cell: keep it in step with the card). The card (UI.1, after
  the Stitch list screen): on the photo the source and, when chosen, the
  ad's age (`listingAgeText`) as tags, and the favourite star
  (`toggleFavourite`, `favourite_widgets.dart`); name with year · km
  under it and the Deal Score tile with its band inside beside it; the
  price with its change and, on its right, whether it is above or below
  the median ("11,4 % abaixo da mediana", `cardMarketPositionText`), the
  national median for its year and mileage under the price
  ("Mediana nacional (2023, 12 000 km)", `estimatedValueText`,
  from the position; "Valor estimado" for a damaged or unlegalised bike)
  in a filled box without a border; then chips: the serious
  risk reasons (`cardWarnings`, at most two, from `Listing.riskReasons`)
  red, E-Clutch (N.135), the preferred colour and reassuring facts green,
  the rest grey;
  the footer's place and "Comparar" check box (the card opens the ad).
  The score bands are dark enough for small white text (4.5:1). The detail hero
  (UI.2, after Stitch's ad screen) splits into photo and summary at 800px
  of content width: the photo with the source and age as tags and the
  thumbnails under it (2+ photos, `photoAtSize` 160; centred when they
  all fit, N.133); `ListingHeader` a
  white box with name and price ("Preço anunciado"), spec chips
  (`heroSpecs`: year, km, engine size), seller (`sellerText`) and place,
  the market box (`cardMarketPositionText` with the gap in euros,
  `marketGapText`, then `estimatedValueText` and `comparablesText`; the
  page's query selects `market_position`) and Deal / Risk Score tiles
  (figures in the text colour, bands on the band colours); its four
  scrollable tabs keep opened sections alive, and the original-link action
  stays fixed below, beside the price, the Deal Score chip and the bike's
  name. `interface_test.dart` covers responsive layouts and
  interactions with the real bundled fonts; keep narrow and enlarged-text
  layouts free of overflow.
  Mais › "Cartões dos anúncios" chooses the card details for Ofertas and
  Favoritos (`listing_card_preferences`, one owner-only row per
  non-anonymous account; the tile says when they could not be read; not in
  Ofertas' toolbar since F.3). Defaults are the existing
  layout plus the market position (F.7: the computed field
  `listings.market_position`, the breakdown's `pct_below_market`, or
  `pct_below_damaged_value` for a damaged bike; null below 3 comparables
  or for a placeholder price; "8 % abaixo do mercado",
  `marketPositionText`, as the comparison's row); Risk Score, seller type, colour, owners / first owner, service
  book, origin, warranties, stand name, status and publication, renewal
  and first-found dates are opt-in. A known owner count takes precedence
  over the existing `first_owner` risk signal; the signal is used only
  when the count is unknown. Dates stay distinct and absent facts are
  omitted. `ListingModel.summaryColumns` and the matching startup prefetch
  in `web/index.html` include these facts, `market_position` and only
  `score_breakdown->risk_reasons` and `->extras`, never descriptions or the full score breakdown.
  Photo, model, price, removal notices and actions stay visible. Cancel
  discards the draft; "Repor predefinições" still needs "Guardar".
  This is free for all accounts today; `docs/paid-plans.md` records it
  only as a possible future subscription benefit, not a paywall.
- Look: `app/theme/app_theme.dart` (hand-made colour schemes: cool greys,
  racing-orange primary, white cards with a hairline border, no shadows or
  tints) and `app_colors.dart` (`AppColors.of(context)`: positive/negative
  and Deal Score band colours, light and dark). Never hard-code colours in
  widgets. Shared text styles live in `AppTheme` too (`tabularFigures`
  for prices and scores, `eyebrow`, `groupLabel`, `figureLabel`,
  `onPhotoLabel`, `errorText`): use them rather than setting weights and
  sizes in a widget. `theme_contrast_test.dart` checks the WCAG contrast of the
  colours (text 4.5:1, score badges 3:1): keep it green when changing them. Fonts are bundled (`assets/fonts`, Latin subset plus arrows,
  `tool/font_arrows.py`): Barlow for text, Barlow Semi Condensed
  (`AppTheme.displayFont`) for titles, prices and scores; prices use
  tabular figures. Barlow Regular is also the family "Roboto" (the web
  engine's default, else downloaded from Google). A character the fonts
  lack makes the web engine download a Google font: `make tool-check`
  (`tool/font_coverage.py`) fails on one; draw it in or reword. The
  web app downloads every font file before its first frame, so they are
  unhinted and only the weights in use (Barlow Semi Condensed: Bold
  only); `font_coverage.py` also fails on a hinted font or one the
  pubspec doesn't declare. The
  engine stays on Google's CDN: served from Pages, `skwasm.wasm` came
  1.5 MB instead of 1.2 MB (#172).
- Hosting: Cloudflare Pages (security headers in `web/_headers`: HSTS,
  nosniff, no framing, referrer and permissions policies; `index.html`
  preconnects to Google's CDN, the database (`tool/web_preconnect.sh`
  writes its address into the build) and the photos' CDN, preloads the
  app's and the engine's code at once (N.89: the build Flutter's loader
  would pick, copied from its flutter.js 3.50 with the allow-list of
  `web/flutter_bootstrap.js`, keep in step when upgrading;
  the engine version from `<meta name="flutter-engine">`, written by the
  same script from `flutter_bootstrap.js`), and draws a
  spinner (`#splash`, the theme's primary, as `Startup`'s) until Flutter's
  first frame; it also asks for the first
  page of listings and the model list and starts the first photos while
  the app downloads (for an account with its stored token, only while it
  has 2+ minutes left; `Startup` takes the answer only for the account it
  starts with, N.100), and on a phone (under 840 px) draws them as plain
  cards under the spinner (`#preview`, N.99; gone with the splash; the
  page's own viewport tag, which Flutter replaces)
  (`window.dealTrackerFirstPage`, taken by `Startup`
  through `core/platform/first_page.dart`; the script's queries must stay
  the repository's own, `test/first_page_test.dart`; the address and
  publishable key come from `<meta name="database">`, written by the same
  script), installed on the iPhone from Safari ("Adicionar
  ao ecrã principal"). Status bar: Safari 26+ ignores `theme-color` and tints
  its bars from a solid `position: fixed` element at the top/bottom edge, so
  `web/index.html` has two 12px iOS-only strips (`.edge-tint`, taps pass
  through): the top one copies the `theme-color` tag, the bottom one is the
  tab bar colour (`surfaceContainerLowest`: `#FFFFFF` / `#171A20`). Flutter
  writes each AppBar's `systemOverlayStyle.statusBarColor` into
  `theme-color`, so `AppBarTheme.systemOverlayStyle` sets it to the page
  background (`AppTheme.lightBackground` `#F4F5F7`, `darkBackground`
  `#0F1115`; Material 3's default is transparent black) and an AppBar with
  its own background sets its own (the photo viewer: black). Keep these
  colours in step with `index.html` and `web/manifest.json`. In the
  home-screen app the bottom strip is hidden (no Safari toolbar). Flutter
  web reports no safe area, so `MaterialApp.builder` adds a bottom inset
  (`iosBottomInset`, `core/platform/home_screen_app.dart`): 12px in Safari
  on iPhone/iPad (the strip's height, so it sits under the tab bar labels),
  24px in the home-screen app on iPhones with a home bar, 0 elsewhere.
  On iOS Flutter measures the page again only on `visualViewport`'s
  resize, which iOS may skip when it settles the height after a launch,
  leaving the tab bar's labels below the screen: an `index.html` script
  (iPhone/iPad only) compares the size for 10 s after each start or
  return and on window resizes, and sends that event again when it
  changed (N.131, `tool/test_web_resize.py`).

## Database conventions (Supabase / Postgres)

- Functions: `security definer`, `set search_path = ''`, fully qualified
  names, and `revoke all ... from public, anon, authenticated` unless the app
  must call them. Views: `with (security_invoker = true)`.
  A function that reads many ads is never granted to `anon` (the
  publishable key alone; N.140: `bike_value`, `typed_ad_score`,
  `price_drop_outlook`, `listing_time_to_sale`, `dealer_listings`,
  `exit_price`, `gone_deals`...): the app always has a session first (an
  anonymous one is `authenticated`). `anon` keeps only what the page's
  first request reads, the invite page and `receive_shared_ad`
  (`session_only_functions_test.sql`).
- Rules written in both SQL and the app (collection hours, equipment and
  colour codes, ISV bands, the placeholder price, the normal yearly
  mileage, photo hint codes, districts) are compared with `schema.sql` by
  `app/test/database_mirror_test.dart` and `districts_test.dart`: a
  migration that changes one fails the app's tests until the app follows.
- Table privileges: anon and authenticated have only `select` on public's
  tables (also tables made later: default privileges); authenticated writes
  only saved_searches, listing_favourites, user_home, ownership_settings,
  owned_bikes,
  inserts/updates its own listing_card_preferences, account_languages and quiet_hours,
  deletes invites and push_subscriptions, and updates `alerts.read_at`;
  `favourite_shares` has no API access (its RPCs)
  (`20261024170000_tighten_api_grants.sql`, `api_grants_test.sql`). A new
  table the app writes needs its own `grant` (RLS still limits the rows);
  everything else goes through security definer functions.
- Every UPDATE and DELETE in a function has a WHERE (`where id` on the
  one-row tables, `where true` for all rows): Supabase's API loads
  pg-safeupdate, which refuses them otherwise, also inside functions the
  app or the collector calls (`make sql-lint`'s safeupdate check).
- Pure scoring functions take plain values (testable with literals).
- Scoring speed: the description's signals are stored per listing
  (`text_signals` = `description_signals()`: accident, repair, scratches,
  A2 version, single owner, not legalised; `text_extras` = `listing_extras()`), filled by
  the trigger `listings_text_signals` only when the variant or description
  changes; the risk view reads them through `risk_from_signals`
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
  sent to API Ninjas and Gemini this month and last (N.101: each client's
  `requests`, stored by `record_api_usage` per Lisbon day in `api_usage`,
  RLS, no API access; read by `api_usage()`, admins; `apiUsageText`).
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
  given; select it explicitly). App: `RecallsCard` (Avaliação: those that
  apply; Mercado: the others), `recall_text.dart`, and the checklist item
  `recall:<case number>` (a visit blocker, `isVisitBlocker`). Never a score.
  N.87: computed fields `recalls(owned_bikes)` (those that apply, "A minha
  mota") and `recalls(motorcycles)` (all, "Mercado por modelo"'s cards,
  `RecallTile`); `finishRun`'s last step (`noticeRecalls`,
  `notify/recall_push.dart`) pushes each account once per recall of an
  owned bike or a live favourite (`pending_recall_notices(p_at)`: stored
  after the bike was bought or made a favourite, `vehicle_recalls.stored_at`,
  published within `recall_notice_days()` = 60, outside quiet hours;
  `mark_recall_noticed`, `recall_notices`, RLS, no API access; marked when
  a device took it or there is none). Push-test kind `recall`.
- Watchdog: pg_cron job `collection-watchdog` (`20 * * * *`) runs
  `check_collection_runs()`: no run recorded for 9 h keeps an admin
  notice (`collection_stopped`), repeated once a day; the next run keeps
  the recovery (`collection_resumed`). State in `collection_watchdog`
  (one row, no API access).
- Admin notices (N.114, in place of Telegram): `add_admin_notice(kind,
  details, quiet_for)` (service role; kinds `collection_stopped`,
  `collection_resumed`, `github_token_refused`, `github_token_expiring`,
  `listings_pruned`, `database_growing`, `tax_tables`; nothing when the same was kept within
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
  shown (`back_on_market`).
- Shared ads (N.110c): pg_cron job `prune-shared-ads` (`51 3 * * *`) runs
  `prune_shared_ads()`: deletes the iPhone shortcut's ads dismissed a day
  ago and every one 7+ days old (dismissing already wiped the content).
- The app's next-run time (`collection_text.dart`, `collectionHours` and
  the EU summer-time rule) mirrors `collection_due`: change both together
  (`database_mirror_test.dart` compares the hours).
- Watch out: `greatest`/`least` ignore nulls.

## Collection pipeline

`make refresh` runs `bin/refresh.dart`, one Dart process per run (Dart
starts once, the catalog is loaded once). For each site:
`planSearches` (tracked models) → `fetchSearches` saves the pages plus
`searches.json` (planned searches, search of each page) → `importBatch`:
save → markSeen → rematch → applyListingFacts → applyPriceChanges → setSearchKeys → applyPricesBeforeDrop
→ applyListingDates → saveSiteModels (one call, `store_site_models`: only
new, renamed or day-old rows are written, N.134) → (if `--full`) markRemoved; Standvirtual then reads the details of every
listing waiting for them (`enrichDetails`) with the same fetcher. Then once for all sites
(`finishRun`): markDuplicates → recalculateScores → generateAlerts →
notifications (Web Push) → bike values answered (`answer_bike_value_requests`,
pushed to the asker's devices) → visit reminders (N.65, `remindVisits`) → recall notices (N.87, `noticeRecalls`). The single-step commands (`fetch.dart`,
`collector.dart`, `enrich.dart`, `searches.dart`) reuse the same library
functions for manual work. Every command reads its options with package
`args` (`readCommandLine`, `cli/command.dart`): `--help` lists them, an
unknown or malformed one stops with exit code 64.

After the run is recorded, `collect.yml` runs `bin/photos.dart` (P.1,
`continue-on-error`): `listings_missing_photo_checks` (live, followed
models, `photos_hashed_at is null`, Standvirtual only after its listing
page; non-duplicates and newest first; then, with the model on, those
not yet `photos_examined_at`) → the first 3 photos of each
(`photosPerListing`) → dHash (`photos/photo_hash.dart`, package `image`,
64 bits, no AI) → `store_photo_hashes` (`listing_photo_hashes`, GIN on
the 8 tagged bytes `bands`; `listing_photo_matches`: within 5 bits is the
same photo, one in 5+ other ads is a banner and counts for nothing, 2
shared photos or 1 when either ad has one). Both tables: RLS without
policies, no API access. The next run's `finishRun` uses them; the photo
step itself scores nothing.
The same photos, from memory, go to the damage hints (P.2,
`photos/photo_examiner.dart` → `tool/photo_examine.py`: CLIP ViT-B/32
ONNX, onnxruntime CPU, one JSON line per photo each way; env
`PHOTO_MODEL_DIR`, `PHOTO_PYTHON`; zero-shot shares of `crashed`,
`fallen`, `scratches`, `broken_parts`, `missing_parts`, `rust`, `ok`,
`other`; codes never change, the app's `photoHintLabel`) →
`store_photo_features` (`listing_photo_features`: scores and the int8
embedding, for P.3; RLS, no API access; `listings.photo_hints` =
`photo_hint_codes`, share >= 0.5, the threshold lives there). Without the
model, or once it fails, photos are only fingerprinted and wait. The app
shows them in Avaliação (`PhotoHintsCard`), never in a score.
P.3: admins mark photos 0-2 in the full-screen photos (`FullScreenGallery`,
"Problema" / "Bem"; `set_photo_mark` (require_admin) / `my_photo_marks`;
`photo_marks`, RLS, no API access). With the model on, `bin/photos.dart`
first runs `trainOnPhotoMarks` (`photos/photo_classifier.dart`): when
`photo_training_set`'s `marks_key` differs from the stored classifier's
and there are 10+ photos of each kind (`minMarksPerClass`; current admins'
marks only, a disagreement counts as a problem), a logistic regression in
plain Dart on the stored embeddings (standardised then folded back,
balanced, L2, deterministic, 5-fold balanced accuracy logged) goes to
`store_photo_classifier` (`photo_classifiers`, one per model), which
refreshes every examined listing's hints (`refresh_photo_hints`: the code
`learned`, `photo_learned_share`, threshold 0.5; `store_photo_features`
applies it too). `prune_unfollowed_listings` may delete a marked listing
and its marks (known, accepted).
P.4: Avaliação's `PhotoHintsCard` lets signed-in accounts ask for every
photo of a live ad with more than 3 ("Examinar todas as fotos",
`photoExamOf` in `photo_exam_text.dart`; `request_photo_exam`, require_account,
5 new a day, `photo_exam_requests` RLS without API access;
`listings.photo_exam_requested_at`). With the model on, `bin/photos.dart`
reads `listings_awaiting_photo_exam` first (`maxExamsPerRun` 3, up to
`photosPerExam` 30 photos, within the step's 5 minutes, CDN only):
every photo examined, only the first 3 fingerprinted; then
`finish_photo_exams` stamps `photos_examined_all_at`.
P.7: a new request starts photos.yml at once (`dispatch_workflow`, which
allows `photos.yml`; a repeat starts nothing, the daily cap caps the
starts; another account asking for a waiting ad joins it, "Avisar-me
quando terminar": told too, no cap; a lost start waits for the step after the next collection); when
the exams are done, `photo_exam_answers` (service role) lists who asked,
and `tellPhotoExams` (`notify/photo_exam_push.dart`) pushes each of them
the bike and how many kinds of hint were found (a tap opens the ad).

- **Read failures**: `importBatch` keeps readable records and returns
  whether the input was clean. `refresh.dart` and `collector.dart` report
  a failed run for read issues (also dry runs and `--force`), without
  skipping final scores/alerts. `Read issue:` lines feed `runProblems`;
  ordinary rejections, unmatched models and mapper warnings are not read
  failures.
- **Searches** come from `motorcycles.olx_search` / `standvirtual_search` of
  the tracked models (`planSearches`). Models with the same address share one
  search, asking for the earliest `min_year` of those models (OLX
  `search[filter_float_year:from]`, Standvirtual
  `search[filter_float_first_registration_year:from]`). On OLX, whose model
  filter is a family ("R", "CB"), a search also asks for the engine-size
  band that holds all its models (`olxEngineBand`, the values of OLX's own
  filter list: up to 50, 51-125, 126-500, 501-1000, over 1000 cc), so other
  models' ads aren't read; word searches ("q-honda-forza-350") too. A
  banded family search is followed by each model's word search within the
  brand (`olxWordSearch`, `<make>/q-r7/`, the year only, N.123): the band
  misses an ad filed in the wrong one (an A2 R7 as "126 - 500 cc"). On
  Standvirtual a word search inside a model filter ("/motos/honda/cbr/q-650")
  is followed by the same filter at its models' engine sizes
  (`standvirtualEngineSearch`, `search[filter_float_engine_capacity:from/to]`,
  N.71): the words miss an ad titled only "Honda CBR", the engine size
  misses one that leaves it empty, so both are read. On OLX a title naming
  only the family takes the model the description names right after the
  brand in its first 12 words, if of the same family (`_fromDescription`).
  Every page of a
  search is read (OLX 40 listings each, Standvirtual 32, `?page=N`), except
  in light runs (`--light`, R.2; `collect.yml` reads in full at 00, 08, 14
  and 20 h Lisbon time, input `read`): a search read in full in the last
  12 h (the fetch state's `full_reads`) is read newest first (OLX
  `search[order]=created_at:desc`; Standvirtual's default order already
  is, by renewal) and stops after the page whose oldest ad, top ads aside,
  is 2 h older than that read (`lightRunCutoff`); it is in `searches.json`'s
  `newest_only`, no read issue, never read in full. Oldest models first, so when a site's run time
  (30 min) runs out the newest models' searches wait.
- **Removal is per search** (`removalPlan`): each listing stores the search
  that found it (`listings.search_key`); a run removes only listings of the
  searches it read in full. A search with a problem (unreadable page,
  missing or repeated pages, stale page, rejected record without an id) or not fetched
  keeps its listings. Listings with no search key, or one no planned
  search has any more (the address changed), are covered only when every
  planned search was read in full; the latter only for a tracked model and
  within its years (`in_removal_scope`). Without a manifest (hand-saved
  pages, manual JSON) the whole input must be clean. The database refuses
  to remove more than 50% at once unless forced.
- **Standvirtual** search pages hold everything except the description
  (including `createdAt` -> `published_at` and the bump date ->
  `site_refreshed_at`; `apply_listing_dates` keeps the earliest publication
  and latest renewal) and only one thumbnail. An ad without a price is
  rejected but counts as live, as on OLX (N.57). Listing pages are read only
  for matched, non-duplicate listings without details (`details_checked_at
  is null`), for the details and every photo (up to 30,
  `maxImages`); then for listings read before the photos were kept
  (`photos_read_at is null`); a page that failed (gone, unreadable, refused, another ad) is marked
  `details_failed_at` (`mark_details_failed`) and waits behind the
  listings never tried. Within each of those, what matters first
  (`listings_missing_details`, R.5): favourites, listings with an alert
  still shown, then by Deal Score (unscored, new this run, first), newest
  first, so what waits when the run's time is up matters least. HTTP 404/410 are gone-page skips; transport failures
  and other HTTP errors stop enrichment and fail the run after storing the
  details already read. The page's colour field is stored as
  `site_colour`. A search counts as read in full when every page
  it spans was saved, or its distinct page offsets hold the site's count
  (promoted ads never count); duplicate offsets make it incomplete. The search
  result's `priceDrop` is stored as `price_before_drop` (highest seen, never
  creates alerts).
- **OLX** search results (`__PRERENDERED_STATE__`, 40 per page, `page=N`)
  hold the full description; no listing pages. A search counts as read
  in full by its pages; ads read differing from OLX's count are only
  logged for now (N.56, `fetchSearches`). Ads with
  `partner.code = 'standvirtual'` are copies of Standvirtual ads: skipped
  when the original (its ad code, "ID8Q1m16", from `externalUrl`) is
  stored, else stored as an OLX ad (N.70, `olx_copies_to_skip`,
  `keepCopies`; a Standvirtual search can miss an ad, "q-650" one titled
  only "Honda CBR"), and duplicate detection links the two once
  Standvirtual finds it; a copy stored stays one. Ads without a price are rejected but count as live. `createdTime`
  is stored as `published_at`, `lastRefreshTime` (the date OLX shows) as
  `site_refreshed_at`. A matched ad's title (after the brand, phone-shaped
  numbers removed) is stored as `variant`, as Standvirtual's version, for
  the A2 and extras rules.
- **Model matching** (`ModelResolver`, shared by all sources) reads its rules
  from the catalog and prepares the normalized names, aliases, exclusions
  and families once per resolver, grouped by brand: model name and
  `aliases` spelled within the first three
  words (also without closing letters: "CBR 650" = CBR650R), Honda code
  suffixes (A, AC), an "i" after a name ending in a digit ("Forza 300i",
  N.77), per-model `excluded_words` ("tracer" for the MT-07,
  "650f", "125f"), on OLX the title read after the brand (also after sale words: "Vendo mota Honda ...", and past a form's label or the brand again: "Honda • Modelo: Honda ..."), `engine_cc_min/max` as tiebreaker and guard (a model
  without limits is never picked by engine size alone; "350cc" reads as
  "350"); a brand's other lines rule a model out whatever its own rules
  (`relatedModelWords`, N.53: Yamaha tracer, trecer, xsr, niken, tenere;
  Honda transalp, xadv; never the model's own line: OLX sellers file a
  Tracer 9 or an XSR 900 under "MT-09"). Ambiguous stays unmatched; Standvirtual's exact-name fallback
  cannot override an engine-size rejection. Every import re-checks the model of
  the ads it read (`rematch_listings`), so a better rule also fixes
  listings already stored. When the last account stops following a model
  its listings are unmatched at once; when one follows it again they are
  matched by their stored brand and model (a matched listing stores the
  catalog names), removed ones included.
- A stored ad follows the seller's edits (N.53): `save` only inserts, so
  each import sends what the site says now (`apply_listing_facts`: year,
  mileage, title or version, description, place, and on OLX the photos,
  N.56: new first three are fingerprinted and examined again, the admins'
  marks on them go). A fact the site doesn't
  give erases nothing; a mileage it gives replaces one read from the text.
- An empty mileage field is read from the description (trigger
  `listings_mileage_from_text`, `mileage_in_text`: "com 12.000 km",
  "Quilometragem: 12000", "Km 7.500", "25,673 km"; tyres, services, work done ("troquei a corrente com"), purchase and km/h numbers don't count,
  two different values leave it empty) and marked `mileage_from_text`
  (the app's "(lido na descrição)"); the ad's own field always wins.
- Dealer boilerplate sentences are stripped from descriptions (they caused
  false duplicates). Duplicates are detected across sources too; a removed
  listing keeps its mark (only live listings are worked out again). The
  same model and year with matching photos (`listing_photo_matches`) and
  the mileage within 1 000 km (or unknown) scores 100, whatever the text.
- Relisted ads (`mark_relists`, called at the end of `mark_duplicates`): a
  live listing that matches a gone ad (same model and year, duplicate
  similarity >= 70, or matching photos) which disappeared up to 90 days before it was first
  seen gets `relisted_from`, `relisted_since` (when the bike first went on
  sale, following earlier relists) and `relisted_price`. Shown on the
  listing page ("Anúncio publicado de novo") and a risk reason (see Scoring
  model).

## Fetching rules (do not loosen without asking Rafael)

- Only `https://www.standvirtual.com/motos/...` and
  `https://www.olx.pt/carros-motos-e-barcos/motociclos-scooters/...`,
  robots.txt read once a day: kept in the site's fetch state up to 24 h
  (`FetchPolicy.robotsMaxAge`, RFC 9309's limit; Rafael, 2026-10-22),
  forgotten on a block, so the run after the pause reads it again; read
  with a page's one retry (Rafael, 2026-11-11).
- 6-10 s between requests (counted from the end of the previous request,
  so work done in between counts), **never parallel**; one retry of a
  page, 60 s later, only after a timeout, a dropped connection or HTTP
  500/502/504 (`FetchPolicy.retryDelay`, counted as a request; Rafael,
  2026-10-27), never after 403/429/503 or a non-normal page; stop on
  403/429/503 or a non-normal page, then pause 24 h (state: requests
  today, the last block and robots.txt, in
  `collector/.fetch_state.json` and `.fetch_state.olx.json`, cached
  between Actions runs; written whole through a temporary file; a damaged
  one starts afresh, and a site still refusing pauses again at once).
  Blocking statuses are handled from the headers, before reading the body.
  A timeout (45 s for connecting and the headers, 60 s for the page)
  cancels the active request/response before the next request.
- No request caps since 2026-10-22 (Rafael: remove them, show the amounts,
  adjust later): a run reads every page of the searches and every
  Standvirtual listing page still waiting, at most 30 minutes per site
  (`FetchPolicy.maxRunTime`, from robots.txt; Standvirtual's searches and
  listing pages share one fetcher). `FetchPolicy` still takes
  `maxRequestsPerRun` / `maxRequestsPerDay` (null = none) to bring caps
  back. Requests are counted per run (`collector_runs.requests`) and per
  site and day (the state file's `report()`), and shown to admins in
  "Estado da recolha" (per run, day and month).
  Reaching the run time (or a cap) is not a failure: what was saved is
  imported. A request that fails (a timeout), a page our rules refuse or
  a block after some pages were saved also imports them, but the run still
  counts as failed; a search with a page missing is not read in full, so
  it removes nothing. The single-step commands take an optional cap
  (`fetch.dart --max`, `enrich.dart --max`, 10 by default).
- Photos (P.1; Rafael, 2026-10-28: no more requests to the sites, not
  slower): only `https://ireland.apollo.olxcdn.com/v1/files/...` (the CDN
  both sites serve photos from), `FetchSite.photos` with its own state
  `.fetch_state.photos.json` (cached with the others): 2-3 s apart,
  never parallel, at most 5 minutes a run, the same stops and 24 h pause
  (a reply that isn't an image is a block); robots.txt obeyed when there
  is one (`robotsRequired: false`: a 4xx means no rules); as on the
  sites, the longest matching Allow/Disallow line decides (RFC 9309,
  compared percent-decoded: `%5B` is `[`; `$` ends a rule only as its
  last character; any port but 443 is refused), and
  a photo it refuses stops the step without marking any listing checked
  (`FetchDisallowed`). 3 photos per listing, once, and again when the
  seller replaces them (N.56). Counted apart ("Photo requests:", never "Requests
  used:"). Only hashes and the image model's scores and embeddings
  are kept, never the photos.
- Honest user agent. Saved pages, manifests, generated search lists and
  fetch state are never committed (they contain sellers' contact details).
- Never store private sellers' names or anyone's phone numbers. A phone
  number a seller writes in the description, version or dealer name is
  removed by the database on the way in (trigger
  `listings_a_strip_phone_numbers`, `without_phone_numbers()`, N.43).

## Scoring model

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
  version's; `typed_ad_score` adds the versions its text names.
  `bike_value(model, year, km)` applies the same rules to a bike of one's
  own (Mais › "Quanto vale a minha mota", `/worth`, `bike_value_text.dart`:
  the asking price adds the model's typical drop, 3-8 %, else 5 %;
  trade-in 80 %; the owner's optional answers on its condition adjust
  the value, app only and not part of the request: an accident -15 %, a
  fall with cosmetic damage -5 %, first owner +3 %, 3+ owners -5 %, no
  service book -5 %, factory warranty +3 %, `ConditionFactor`). Signed-in accounts can value any brand and model:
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
  else `request_ad_check` makes a bike value request with `ad_url` (same
  cap; the same ad again is the same request), answered by the run that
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
  `SellerMessageCard` on a listing built in the app (`typedAdListing`,
  `typed_ad.dart`, source `typed`, `Listing.isTyped`: no favourite, a
  comparison of the stored ads only; the model's new-bike price from
  `CatalogRepository.getModels` for `NewPriceCard`), never stored; its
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
  `AdShortcutPage`, signed-in accounts): a personal key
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
  (`ImportComparison.listing`) (16.10, `import_cost.dart`, `import_cost_text.dart`, `ImportCostCard`;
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
  Switzerland or Norway; either replaces `imported`); reassuring: first owner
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
  left, else stayed. App: "Esperar ou comprar já?" in Negociar after the
  offer (`PriceDropOutlookCard`, `price_drop_outlook_text.dart`,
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
  `FinancingCard` after "Quanto oferecer", folded like the import
  calculator: `FoldedCard`, `CalculatorField`; app only, nothing saved):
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
- Dealer figures (`dealer_reliability` view, per dealer name trimmed and
  case-folded, both sites; shown as "O stand" on dealer listings): bikes,
  live, relisted, sharp price changes (between real prices, N.134),
  missing mileage, repeated used bikes on the same site, price dropped
  (to a real price). Scored as the Deal Score's seller
  slice (`dealer_score`, see Scoring model). Its button opens the
  dealer's page (N.72, `/dealer?name=…`, `DealerPage`, pushed): the
  figures, then every ad of it on both sites, live first, then the gone
  ones (`dealer_listings(p_name)`: repeats left out, 100 by default, at most 200, index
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
  per account).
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
  `model-specs.yml`), read by the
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
  version, `power_version` = `a2_limited`; `restrictable` up to 70 kW,
  which the law lets be limited to 35 kW; else null). Ofertas' filter
  (`ListingFilters.a2`, `A2Fit`) and saved searches' `a2` ('restrictable'
  also takes ready bikes); never part of any score.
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

## Alerts

Pesquisas and Alertas use native `SwipeActions` (`core/widgets/`): right
edits, left confirms deletion, with options menus kept as an accessible
alternative. An alert edits its source saved search (`ListingAlert.searchId`)
through the shared `editSavedSearch` action; favourites and deleted source
searches have no edit action. The editor opens on the root navigator, above
the shell and its snack bars.

Deleting an alert hides it, never removes its event history:
`dismiss_alert` requires a real account and its own alert, sets
`dismissed_at`, `read_at` and `notified_at` only where absent, and leaves
deduplication intact. The app loads only `dismissed_at is null`; direct
alert deletion and writes beyond `read_at` remain forbidden (no delete
policy either). The collector's
pending query already excludes handled notifications. Alert refreshes and
failed read writes must not bring dismissed rows back. A deleted alert
brings no later `listing_removed` or `back_on_market` for its listing:
those follow only alerts still shown (and favourites). "Eliminar os lidos"
(F.6, Alertas' bar) hides every read alert of the account at once, loaded
or not (`dismiss_read_alerts`, the same rules; unread ones stay).
Alertas loads 40 at a time (`AlertsCubit.pageSize`, newest first, then
by id), more as the list scrolls (offset = alerts shown; a refresh
reloads as many as are shown); chips show one kind (`AlertFilter`: Novos
= new and back on the market, Baixas de preço = drops and target price,
Excelentes, Removidos). The unread count is the server's
(`countUnread`, every kind), so the tab's badge stays right with a kind
chosen or pages not loaded; "Marcar todos como lidos" also covers them.

Types: `price_increase` (N.125: a rise of 1 % or more of a followed bike,
one per person and price-history row: a favourite, risen after it became
one, or an ad an active saved search alerted about, alert still shown;
from a real price, 300 € or more; rises of the last day only;
`generate_price_increase_alerts`, the 📈 push, Alertas' chip "Subidas"),
`target_price_reached` (a favourite's `target_price`, set from
"Quanto oferecer": the listing is live at that price or less, at a price
seen after `target_set_at` (stamped by a trigger); old_price = the target,
one alert per target), `new_listing`, `price_reduction` (>= 1% drop, one per price-history
row), `excellent_opportunity` (score >= 80, risk < 50, one per user/listing,
`excellent_since`), `listing_removed` (only for listings the user was already
alerted about; one per removal: a listing that comes back and goes again
alerts again), `back_on_market` (a relist of an ad the person followed:
favourite or alerted by an active saved search; once per person and new
ad; relists first seen in the last 14 days). Only events after the saved search was created
and in the last day (a listing first seen, a drop or a removal older than
that, e.g. of a model just followed, never alerts). Saved
searches can also require a minimum Deal Score / maximum Risk Score,
a year range and a price range (`min_year`/`max_year`,
`min_price`/`max_price`; placeholder prices never match either), a
district,
several models (`motorcycle_ids`, empty: any; as Ofertas'
`ListingFilters.motorcycleIds`), a maximum distance from the owner's home, equipment (`extras`, all
required; `listing_extras` codes) and only the owner's colours of each
model (`only_my_colours`) and an A2 licence fit (`a2`); all in
`saved_search_matches`.
Quiet hours (`quiet_hours`, one owner-only row per account, none = on,
23:00 to 08:00 Lisbon time; Mais › "Notificações neste aparelho" ›
"Horas de silêncio"): `pending_notifications(p_limit, p_at)` leaves out
the alerts of accounts in their quiet hours at `p_at` (the collector's
time; null leaves nobody out, as the SQL tests use it), so they go with
the first run after; only alerts wait, never the other pushes.
`notified_at` marks alerts already sent (only real accounts; up to 200
a run, oldest first; kept for the next run when the push keys can't be
read, and while no device took a push that failed, for 24 h; older ones
are marked without a push; a device whose push failed isn't tried again
in the same run; one notification per account and listing a run, the
strongest type's (`planAlertPushes`, `alertTypeOrder`: a new ad that is
also excellent, or matches two searches, arrives once; an excellent
opportunity brought by a drop shows the drop), and past 4 listings the
best 3 plus one summary, "Mais N alertas", that opens Alertas
(`alertsSummaryMessage`, `pushesPerAccount`; the best sent last, on top);
every alert covered is marked): to the account's devices by Web Push, or FCM
for the Android app (`push_subscriptions`, only at the browsers' own
push services: `push_endpoint_allowed` = the collector's
`pushServiceHosts`, N.57; saved from Mais ›
"Notificações neste aparelho", saved again on each visit, removed on
sign-out; on the iPhone only in the home-screen app;
no longer to Telegram since 2026-10-21, nor anything since N.114). The collector sends them itself
(`notify/web_push.dart`: RFC 8291 encryption and RFC 8292 VAPID with
pointycastle, no third party; every push is Declarative Web Push,
`declarativePush`: `{web_push: 8030, notification: {title, body, navigate,
tag}}`, which iOS 18.4+ shows and opens itself, also moving an app that is
already open; other browsers pass it to `push_sw.js`); its key pair is made on the first run
(`store_push_keys`: public key in `push_config`, private in Vault
`vapid_private_key`). The app's `web/push.js` (subscribe, state) and
`web/push_sw.js` (shows the notification elsewhere; a tap opens `/#/deals/<id>`: an
open app is focused and sent the address, also left in Cache Storage for
`push.js` to read when the app is shown, which puts it in the hash,
since the worker can't navigate a page it doesn't control;
registered in its own scope `/push/`: Flutter's worker at `/` unregisters
itself on each start and would take the subscription with it) are plain JS called from `core/platform/push.dart`; gone devices (404/410)
are deleted. The Android app's device is a row with endpoint
`fcm:<registration token>` and empty keys (`save_push_subscription`);
`WebPushSender` hands those to `notify/fcm.dart` (FCM HTTP v1: Google's
`googleapis_auth` signs in with the service account from env
`FIREBASE_SERVICE_ACCOUNT`, one access token per run; the
same {title, body, url, tag} as a data message; UNREGISTERED is gone;
without the secret they fail and the alert waits as for any failed push).
Weekly summary (Mondays, `weekly_summary.dart`, pure logic in
`notify/weekly_summary.dart` and `send_weekly_summaries.dart`): per account
(`user_models`, its own models from its first year, as `in_my_models`),
kept in `weekly_summaries` (one row per account, the latest; owner-only
RLS; `weeklySummaryJson`) for the app's "Resumo da semana" (`/summary`,
pushed; `weekly_summary_text.dart`) and pushed to the account's devices
(`weeklySummaryPush`, a tap opens it); non-duplicates; new = first
seen in the last 7 days, gone = removed with `last_checked_at` in them,
drop = last price this week >= 1% below the price the week started with
(live listings), best deals = live, risk < 50, by Deal Score.
Favourites (`listing_favourites`: user, listing, private note; owner-only
RLS) alert their owner without a saved search (`saved_search_id` null):
`generate_favourite_alerts()` gives every `price_reduction` (>= 1%) and the
`listing_removed` after the listing became a favourite; a unique index
keeps one alert per price change, and a removal already alerted to the
person since the listing was last seen isn't alerted again, when a saved
search also covers it. A gone favourite leaves the list a day after the
ad was last seen (N.124, `prune_gone_favourites`); until then it offers "Avisar-me de uma parecida"
(N.84, `similarSearchFilters`, `favourites/presentation/similar_search.dart`):
a saved search for the same model, a year either side, up to 10 % dearer
and 30 % (at least 3 000) more km, through Ofertas' save flow
(`saveSearchWithName`, `save_search_dialog.dart`). A favourite also holds the viewing checklist's marks
(`checklist jsonb`, `{"tyres": {"mark": "ok"|"issue", "note": ...}}`); the
items live in the app (`viewing_checklist.dart`), keys never change: 12
for every bike plus "Nesta mota" (`bikeChecklistItems`, N.64, from the
model's figures and the ad's risk reasons: valve check from 80 % of the
interval, tyre sizes, a sports bike's fairings, A2 papers, import papers,
odometer, each EU recall that applies, N.86); Favoritos embeds the
model's `maintenanceColumns` and the listing's `recalls` for them.
Without a connection (N.66) a checklist save that fails for any reason
but a `StateError` (refused) stays on the device (SharedPreferences
`unsent_checklists:<account id>`, `ChecklistSave.kept`) and is sent
before the next load, after the next save that works and on resume;
each load keeps `favourites_copy:<account id>`, shown when a load fails
with nothing on screen (`FavouritesState.fromDevice`). The web app
still needs a connection to start.
What changed since a favourite was last opened (N.97): `listing_favourites.seen_at`,
`seen_price`, `seen_mileage`, `seen_status`, the ad then, filled by the trigger
`listing_favourites_seen_stamp` (adding it, or the app writing `seen_at`; the
database's time); opening the ad marks it (`FavouritesCubit.markSeen`, after the
first frame); `favouriteChangesText` (`FavouriteChangesLine`) under the card in
Favoritos and once on the ad's page.
Shared list (16.11): Favoritos' menu (`FavouritesMenu`,
`favourite_sharing.dart`) "Partilhar a lista" makes a link
(`share_favourites`, `/#/share?code=…`, `AcceptSharePage`; 14 days, once)
for one more account (`favourite_shares`, one row per owner, RLS without
policies, no API access; `accept_favourite_share`, `my_favourite_share`,
`stop_sharing_favourites`, `favourites_shared_with_me`,
`leave_shared_favourites`), which reads the list read only
(`shared_favourites(p_owner)`: rows of `listing_favourites`, the listing
embedded; `/shared-favourites?owner=…`, `SharedFavouritesPage`,
`SharedListsButton`). "Exportar (CSV)" (`favouritesCsv`,
`favourite_share_text.dart`: ";" in Portuguese, BOM, formula guard)
downloads through `core/platform/download.dart` (also the visit's .ics),
or copies in the Android app.
A favourite's planned visit (N.65, `listing_favourites.visit_at`, set
under "Para a visita", `VisitTile`, shown in Favoritos by `visitText`):
`finishRun`'s last step (`remindVisits`, `notify/visit_reminder_push.dart`)
pushes the owner's devices once, from the first run within 24 h before
it and outside quiet hours (`pending_visit_reminders(p_at)`, Lisbon day
and time; `mark_visit_reminded` only for the same `visit_at`; the trigger
`listing_favourites_visit_stamp` forgets the reminder when it moves); no
device took it: the next run tries again. Push-test kind `visit_reminder`.
"Adicionar ao calendário" beside a planned visit (N.73, `visitEvent`,
`visit_calendar_text.dart`; `addToCalendar`, `core/platform/calendar.dart`):
the Android app opens the calendar app's new event through the in-repo
plugin `app/packages/calendar_event` (Java, channel
`deal_tracker/calendar_event`, `Intent.ACTION_INSERT`, no permission), the
browser downloads `visita.ics` (`icsText`, `core/calendar/calendar_event.dart`:
RFC 5545, UTC, folded at 75 octets).
Reimporting everything after a reset: create saved searches AFTER the import,
or every listing counts as new.
