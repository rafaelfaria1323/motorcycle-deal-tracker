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
pipeline, rules), and the page of `docs/architecture/` the change belongs
to (below): this file holds the rules, those pages the details.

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
  N.76: API Ninjas' data, no AI; the guides' videos, N.164: YouTube's
  data API, picked by rules). Checks: analyzer rules (`*/analysis_options.yaml`, with Dart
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
- Flow: push to the `claude/...` branch, run the `project-rules-reviewer`
  subagent on the branch and fix what it finds (see "Claude Code: hooks,
  skills and agents"), open a PR, Rafael merges. Once a PR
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

## Claude Code: hooks, skills and agents

Use these without being asked, at these moments (N.150):

- **Hooks run by themselves** (`.claude/settings.json`). Don't work around them:
  - **The guard** (`tool/claude_guard.py`) refuses edits, moves, copies onto
    and removals of a migration already on main, a new migration that is
    misnamed or sorts too early, and writes to `.env`, the fetch state and
    saved pages. It catches the file tools and the usual shell writes
    (`rm`, `mv`, `cp`, `dd`, `sed -i`, redirections...), not every program,
    so the rules hold even where it can't see. When it refuses, follow its
    reason (add a new migration, leave the file to Rafael). Never retry
    through another tool.
  - **The formatter** (`tool/claude_format.py`) runs `dart format` on each
    edited Dart file whose package is resolved. A parse error it reports
    is yours to fix.
  - **The session start** (`.claude/hooks/session-start.sh`) sets up cloud
    sessions only.
- **`/new-migration <name>`** (skill): whenever the work changes the
  database (a table, column, function, view, grant, RLS policy, pg_cron
  job or a rule in SQL). Use it before writing the file and follow it to
  the end: the test, `make schema`, `make sql-lint`, the docs.
- **`/finish-step [id]`** (skill): when a step's work is done. It runs the
  checks the changed files need (`tool/changed_areas.py`), the status
  files and docs, the reviewer below, the commit, the push and the PR, in
  that order.
- **`project-rules-reviewer`** (subagent): once the branch's work is
  committed, before opening a PR and before pushing more to an open one.
  Fix what it reports under "Breaks a rule" and "Docs to update". Bring
  "Needs Rafael" to Rafael before the PR. Skip it only for a push that
  only answers CI or a review.
- Where the session has them (plugins, not this repository):
  - **`/code-review`**: also before a PR that changes collector or app
    logic or SQL functions, for correctness bugs (the reviewer covers the
    rules, not bugs).
  - **`/security-review`**: for a change to auth, invites, RLS, grants,
    secrets, workflows or what the collector fetches.
  - **`/frontend-design`** (N.203): for any UI or UX work in the app (a
    new screen, section, card, sheet or list row, or a change to how one
    looks), before writing the widgets. Plan the layout, hierarchy,
    spacing, icons and wording with it, within `AppTheme` /
    `AppColors.of(context)` and the app's own patterns (`SectionCard`,
    `AppSheet`...), then check the result against the plan at narrow
    width and with enlarged text. Its plan decides the look; Rafael sees
    it in the PR, or before when he asks. The step's roadmap entry says
    it was reviewed with it.
  - **The Claude Security scan** (`claude-security`): only when Rafael
    asks, since it is long and costly.

## Layout

```
app/        Flutter Web/PWA and Android app (package motorcycle_deal_tracker);
            in-repo Android plugins in app/packages/
collector/  Pure Dart CLI: fetch, parse, store, score, alert (service-role key)
supabase/   Migrations (scoring, alerts, views, RLS, pg_cron jobs); tests/ SQL
            tests; schema.sql: the schema they produce, to read (never applied)
docs/       architecture/ (the details, below), sources.md (data-source
            decisions, keep updated), hosting.md (also how to replace each
            secret), roadmap.status.md, concept.status.md, code-quality.md,
            test-hardening.md, paid-plans.md, feature-review.md, bug-hunt.md,
            performance-hunt.md (backlogs and reviews, ticked as done)
tool/       Build, check and database scripts (make tool-check tests them)
.github/    collect.yml (collection, started by pg_cron) -> photos.yml;
            weekly-summary.yml (Mondays) -> text-audit, score-check,
            spelling-check, model-specs, videos, tax-tables, backup;
            push-test.yml;
            notices.yml (admin notices); check.yml (every PR, sharded,
            only the jobs the files need); preview-web.yml (PR previews);
            deploy-web.yml (migrations, then web and Android on merge);
            android-check.yml; mutation.yml (by hand); dependabot-merge.yml;
            actions/collector (shared steps). Each: docs/architecture/workflows.md
.claude/hooks/session-start.sh  Cloud sessions only: Dart SDK on PATH,
            collector dependencies, local Postgres (PGHOST set)
.claude/settings.json  enableWorkflows (the Claude Security scan, N.152); also the PreToolUse guard (tool/claude_guard.py,
            N.147): no edits to migrations on main, no writes to secrets,
            fetch state or saved pages; PostToolUse: dart format on edited
            Dart files of resolved packages (tool/claude_format.py, N.148)
.claude/skills/new-migration/  /new-migration: a migration the project's way (Claude uses it too)
.claude/skills/finish-step/  /finish-step: checks, docs, review, commit and PR at a step's end
.claude/agents/project-rules-reviewer.md  the diff against these rules, before a PR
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
make videos [ARGS=--max=10]    the guides' YouTube videos for the owned models (N.164)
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
figures (N.76), `YOUTUBE_API_KEY` for the guides' videos (N.164),
`BACKUP_PASSPHRASE` for the weekly encrypted
database backup (N.79). Supabase's Vault holds `github_dispatch_token`
(starts the scheduled workflows and notices.yml), `vapid_private_key` (Web
Push) and `service_url` / `service_role_key` (Auth's admin API, for
invites; written by the collector on each run).

## Rules to keep in mind

App (details: `docs/architecture/app.md`):
- Clean architecture per feature (`domain/`, `data/`, `presentation/`);
  text built from data in pure `*_text.dart` functions with tests; state in
  flutter_bloc Cubits with Equatable states, DI by get_it; shared cubits
  are lazy singletons, and the account-scoped ones (`AccountScopedCubit`)
  follow `SessionCubit` themselves: widgets never read Supabase's auth.
- UI text from `context.strings` (pt-PT and en-GB ARBs); formatters take
  `AppLanguage`, never a global Intl locale; seller content and names are
  never translated. Formatting through `Formatters`; an ad is an
  "anúncio", a repeat a "duplicado".
- Colours only from `AppTheme` / `AppColors.of(context)`, text styles from
  `AppTheme`; `theme_contrast_test.dart` stays green; a character the
  bundled fonts lack fails `make tool-check` (`font_coverage.py`).
- Lists load `ListingModel.summaryColumns`, never `*`; computed fields
  (`distance_km`, `my_colour`, `recalls`, ...) are selected explicitly.
- No dialogs: questions, forms and confirmations are bottom sheets
  (`showAppSheet` / `AppSheet`, N.199, one common greatest height, N.200;
  `app_sheet_test.dart`).
- Every `.order(` in the app and the collector says `ascending:`
  (`query_order_test.dart`).
- Placeholder prices (under 300 €, `minRealPrice`) are no price
  (`askingPrice` null), in the app and the database alike.
- Browser-only code behind conditional imports (`*_stub.dart` /
  `*_web.dart`); links to share use `webOrigin`; in-app back arrows call
  `goBack`. Keep narrow and enlarged-text layouts free of overflow
  (`interface_test.dart`).

Database (details: `docs/architecture/database.md`):
- Functions `security definer`, `set search_path = ''`, fully qualified
  names, `revoke all ... from public, anon, authenticated` unless the app
  must call them; views `security_invoker`. A function that reads many ads
  is never granted to `anon` (`session_only_functions_test.sql`).
- anon and authenticated only `select` on public's tables; a table the app
  writes needs its own `grant` (RLS still limits the rows); everything else
  goes through security definer functions (`api_grants_test.sql`).
- Every UPDATE and DELETE has a WHERE (pg-safeupdate; `make sql-lint`).
- Rules written in both SQL and the app are compared by
  `app/test/database_mirror_test.dart` and `districts_test.dart`: change
  both sides together.
- A migration that changes a description rule refreshes `text_signals`
  (`update public.listings set text_signals = null where ...`).
- Schedules live in pg_cron, not the workflows (`dispatch_workflow()`).
- The service-role key is only ever used by the collector, never the app;
  the collector's writes stay safe to repeat (its client retries once).
- Never store private sellers' names or anyone's phone numbers.
- Scores, estimates and alerts are rules and statistics; market behaviour,
  recalls, photo hints, colours and specifications are never a score slice.
  `greatest`/`least` ignore nulls.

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
  number a seller writes in the description, version, dealer name, brand
  or model (an unmatched OLX title) is removed by the database on the way
  in (trigger `listings_a_strip_phone_numbers`, `without_phone_numbers()`,
  N.43, N.153).

## Where the details live

`docs/architecture/` holds what each part does, in the words this file
used to carry; read the page before changing that part, and keep it true
in the same PR:

- `catalog.md`: the models, who follows them, their searches.
- `workflows.md`: every folder and workflow in detail.
- `app.md`: start, features, routing, auth, Android, photos, the card and
  the ad's page, the look, hosting.
- `database.md`: functions, grants, scoring speed, run reports, pg_cron
  jobs (watchdog, GitHub token, fuel, recalls, admin notices, space,
  pruning).
- `pipeline.md`: a collection run, photos, searches, removal, the sites,
  model matching, duplicates and relists.
- `scoring.md`: fair value, Deal and Risk Score, market behaviour, time to
  sale, exit prices, the offer, valuation, costs, colours, specifications.
- `alerts.md`: alert types, saved searches, quiet hours, pushes, the
  weekly summary, favourites and visits.
