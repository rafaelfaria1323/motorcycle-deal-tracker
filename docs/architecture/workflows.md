# Layout and workflows

Every folder and workflow in detail (moved from CLAUDE.md, N.146).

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
                                  model-specs.yml, videos.yml,
                                  tax-tables.yml and backup.yml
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
.github/workflows/videos.yml      The guides' YouTube videos (N.164,
                                  bin/videos.dart, `YOUTUBE_API_KEY`; no
                                  key: skipped): for each model an
                                  account owns, each guide in pt and en
                                  never searched or searched 30 days ago
                                  (`model_videos_to_check`, at most 60
                                  searches, 6,000 of the 10,000 free daily
                                  units); videos/video_picker.dart keeps
                                  public, embeddable, 3-45 min videos
                                  naming the model and the job (in the
                                  language's words), no Shorts or fault,
                                  price or restriction titles (N.165), and
                                  picks how-tos first, then by views and
                                  likes; `store_model_video` keeps it (or
                                  none); the picks in the run's summary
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
                                  collection message (`pushTestKinds`); its
                                  options equal start_workflow's kinds
                                  (tool/test_push_test_kinds.py, N.153)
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
.claude/settings.json             enableWorkflows (N.152: Claude Code's workflows,
                                  which the Claude Security scan needs); the hooks:
                                  session-start.sh, and the PreToolUse
                                  guard tool/claude_guard.py (N.147, N.150): refuses
                                  edits, moves, copies onto and removals of
                                  migrations on main, a new
                                  migration that doesn't sort after main's latest,
                                  and writes to .env, the fetch state and saved pages;
                                  the PostToolUse hook tool/claude_format.py (N.148):
                                  dart format on each Dart file Claude edits, when
                                  its package's dependencies are resolved
.claude/skills/new-migration/     /new-migration <name> (Rafael or Claude, on any
                                  database change, N.150): a migration with
                                  its test, schema.sql, the checks and the docs
.claude/skills/finish-step/       /finish-step [id] (Rafael or Claude, N.151): the
                                  checks changed_areas.py says the files need,
                                  /frontend-design on a look change that skipped
                                  it (N.203), the status files and docs,
                                  project-rules-reviewer,
                                  the commit, push and PR
.claude/agents/project-rules-reviewer.md  Read-only subagent (N.149): the branch's
                                  diff against CLAUDE.md's rules the checks miss,
                                  before a PR
Makefile    All commands (`make help`)
```
