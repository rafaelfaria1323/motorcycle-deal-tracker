# Collector

Dart command line that fills the database. GitHub Actions runs it at
00:00 and every 2 hours from 08:00 to 22:00, Lisbon time
(`.github/workflows/collect.yml`, started by Supabase pg_cron); it uses the
Supabase service-role key, which the app never sees.

Use **Dart 3.14.0**, the SDK bundled with Flutter 3.50.0. The root
`.dart-version` pins standalone collector workflows and cloud sessions;
Flutter workflows read `.fvmrc`. The PR's collector/database job uses the
same production setup without downloading Flutter, then checks that the
collector starts. Setup enforces the committed lockfile instead of silently
resolving different dependencies.

## One run (`make refresh`, `bin/refresh.dart`)

For each site (Standvirtual, OLX):

1. **Plan:** the searches of the models any account follows, read from the catalog
   (models that share a search share one request).
2. **Fetch:** every page of each search (from the earliest tracked year),
   politely (see the root README), at most 30 minutes per site. A light
   run (`--light`: `collect.yml` at 10, 12, 16, 18 and 22 h Lisbon time)
   reads a search read in full in the last 12 h newest first and stops at
   the page that reaches ads 2 h older than that read; such a search
   removes nothing, the full runs (00, 08, 14 and 20 h) do.
3. **Import:** parse, match each listing to a model, store it, record price
   changes, dates and what the seller edited since (year, mileage, title,
   description, place), and mark listings that left the searches read in full
   as removed (`--full`). The brand and model lists in the search pages'
   filters are stored too (`site_models`, for the app's model picker; no
   extra requests). An OLX copy of a Standvirtual ad is skipped when the
   original is stored, else kept as an OLX ad (N.70: our Standvirtual
   searches can miss an ad; "Copies of Standvirtual ads: 8, 1 kept
   (original not stored)."). A Standvirtual word search inside a model
   filter ("/motos/honda/cbr/q-650") is also read at its models' engine
   sizes (N.71: "Honda CBR" ads with the version empty), and an OLX title
   naming only the family takes the model the description names after the
   brand. The log says, per search, the pages it spans (from its
   first page, kept in `searches.json`) and the pages read, the ads found,
   how many are a followed model and whether it was read in full
   ("Search (olx): yamaha-mt-07 · read 2 of 3 page(s) · 80 ad(s), 9
   followed · in full"), so a search that spends requests on other bikes
   shows up; an ad no followed model matched is logged with
   the site's brand and model ("unmatched \"Honda NSS 350 Forza\""; on OLX
   the model is the title, long digit runs masked), so a missed rule can
   be spotted. Each mapper prepares its catalog's normalized aliases,
   exclusions and model families once, grouped by brand, rather than
   rebuilding those rules for every listing; ambiguity and engine-size
   guards are unchanged.
4. **Details** (Standvirtual only): read the listing page of new listings
   (favourites and alerted ones first, then by Deal Score, so what waits
   for the next run when time runs out matters least).

Then, once for both sites: find duplicates, recalculate the scores,
generate the alerts and send the new ones to each account's devices (Web
Push; the Android app's through Firebase Cloud Messaging, `notify/fcm.dart`,
with the service account in env `FIREBASE_SERVICE_ACCOUNT`); the alerts of an
account in its quiet hours (23:00 to 08:00 Lisbon time unless it changed
them) wait for the first run after, and an alert of a type the account
turned off (`notification_preferences`, N.207) is marked notified without
a push; the visit reminders, recalls, the bike's monthly value, the weekly
summary (unless the account asked for it), the run reports and the admin
notices also leave out the accounts that turned them off
(`PushStore.mutedNotifications`, `pushToUsers(kind:)`). Last, it answers
the "Quanto vale a minha mota" requests whose model this run collected
(`answer_bike_value_requests`) and pushes each value to the asker's
devices (`notify/bike_value_push.dart`; for "Avaliar um anúncio", N.102,
the ad's Deal Score and Risk Score once this run found it, or a day on
that it wasn't found), then reminds each account of
a favourite's visit due within a day (`pending_visit_reminders`,
`notify/visit_reminder_push.dart`, N.65), reads Safety Gate's new weekly
recall reports (`recalls/safety_gate.dart`, N.143: the Commission's
public XML, the list every 20 hours, one request at a time 3 s apart, at
most 2 minutes; the database parses and stores them; a failure is only
logged), and tells each new EU recall
that can cover a bike it owns or a live favourite, once
(`pending_recall_notices`, `notify/recall_push.dart`, N.87).

After the run is recorded, `bin/photos.dart` (`make photos`, the
workflow's "Fingerprint photos") hashes the first 3 photos of each new
listing (dHash, `photos/photo_hash.dart`, no AI) from the photo CDN only,
one at a time 2-3 s apart, at most 5 minutes; its requests are logged as
"Photo requests:", apart from the sites'. The database
(`store_photo_hashes`) links listings with the same photos, which the
next run's duplicates, relists and Risk Score (`photos_reused`; `stock_photos`
when every photo is in many other ads, N.78) use.
The same photos, from memory, go to a free image model (P.2: CLIP
ViT-B/32, `tool/photo_examine.py` with onnxruntime, its own process): it
says how much each looks like a crash, a fall, scratches, broken or
missing parts or rust, kept by `store_photo_features` and shown in the
app as hints, never a score. It runs when `PHOTO_MODEL_DIR` names the
model's folder (`tool/photo_model.sh <dir>` downloads it; `pip install -r
tool/photo_requirements.txt`; `PHOTO_PYTHON`, default `python3`);
without it the photos are only fingerprinted. With the model on, the
step first learns from the admins' marks (P.3, `photos/photo_classifier.dart`):
when they changed since the last classifier (`photo_training_set`'s
`marks_key`) and there are at least 10 photos of each kind, a logistic
regression in plain Dart (standardised, balanced, L2; 5-fold balanced
accuracy logged) is trained on the stored embeddings and kept by
`store_photo_classifier`, which refreshes every examined listing's hints
with the code `learned`. About 8 s for 300 marks; nothing when unchanged.
When `tool/photo_examine.py`'s phrases changed (`LABELS_VERSION`, N.222),
the stored embeddings are then scored again with the new ones
(`rescorePhotos`, at most 3000 photos a run, live listings first), with no
photo read again.
Then the ads someone asked to examine in full (P.4,
`listings_awaiting_photo_exam`, 3 a run, `maxExamsPerRun`) go first:
up to 30 photos each (`photosPerExam`) shown to the model, only the first
3 fingerprinted; `finish_photo_exams` marks them done, and each account
that asked is told on its devices (P.7, `photo_exam_answers`,
`tellPhotoExams`). A request starts `photos.yml` at once, so it is not
left for the next collection.

Alerts dismissed in the app keep their event history. The owner-checked
`dismiss_alert` RPC sets `dismissed_at` and marks them read and handled
(`notified_at`), preserving existing timestamps, so the collector neither
regenerates the same event nor picks it up as a pending notification, and
a dismissed alert brings no later "removed" or "back on the market" alert
for its listing.

Every catalog model has searches for both OLX and Standvirtual, including
models added before automatic source coverage. The database keeps existing
addresses and fills missing ones from known site filters or a word search
for the model (and brand when its filter is unknown). The planner applies
the same year and OLX engine-band filters to these searches; every OLX
model-filter search, banded or not, is also followed by each model's word
search within the brand (`olxWordSearch`, N.123, N.155), which finds ads
filed in the wrong band, under another model, the family or "Outro". This does not
change the fetching rules, model matching, or per-search removal safeguards.

After each scheduled run `bin/report_run.dart` records it in `collector_runs`,
from the report the run wrote (`refresh.dart --report=<file>`, JSON: each
site's outcome, error line, requests, read issues and searches, the counts
and whether it finished; `pipeline/run_report.dart`), or from its log when
it left none
(with the error lines of a run that was not ok, each search's pages and
ads, each site's requests today
and pause from its fetch state file, how long the scores took
(`scoring_ms`), each step's time per site and for the end of the run
(`steps_ms`, N.118; also the log's "Step times:" line) and the GitHub
run's address; shown
in the app's "Estado da recolha") and, when its status differs from the previous run's (ok, partial, blocked, failed),
sends one notification to the admins' devices (Web Push; a tap opens
"Estado da recolha"): what went wrong on which site
(`notify/run_health.dart`; a job that stopped before the collector
started, with no log, says nothing was collected), or that the collection works again. The same
problem is not repeated on every run. A run is `partial` when its only
problems were passing fetch failures (`Failed:` lines: a timeout or server
error after the retry, and the pages they left unread; or one page the site
served without its results while another search of it was read in full) and
it still finished scores and alerts: it is told
only when the same site fails in the next run too, and its GitHub job stays
green with a warning.

Readable records are kept even when other records cannot be read. These
`Read issue:` lines fail the run (also for a saved-file import or dry run),
while ordinary rejected/unmatched listings and mapper warnings do not.
Only trusted searches may remove missing listings; repeated Standvirtual
page offsets make that search incomplete, not artificially complete.
`--force` can override removal safeguards, but never hides read failures.

For listing details, gone pages (HTTP 404/410), unreadable individual
pages, refused addresses and redirects to another ad remain skips.
Transport failures and other HTTP errors stop enrichment, store the
details already read, then fail the run. Blocking HTTP statuses start the
24-hour pause as soon as their headers arrive, even if their body is
broken. Timed-out requests are cancelled before another request can start.

Every Monday `bin/weekly_summary.dart` (workflow `weekly-summary.yml`) makes
each account's summary of its own models' last 7 days: new listings per
model, price drops (1 % or more, biggest first), listings gone, and the 5
best live deals with a Risk Score below 50. It keeps it in
`weekly_summaries` (the app's "Resumo da semana") and sends it to the
account's devices (Web Push; a tap opens that page). Asked for in the app,
the workflow gets the account as its input (`SUMMARY_ACCOUNT`) and makes
only that one. It only reads the listings. Run for everyone, it then keeps
this month's value of every bike in "A minha mota" (N.80,
`record_owned_bike_values`: the first Monday of a month, with 3 comparables
or more) and pushes each to its owner with the change since the month before
(`notify/owned_bike_value_push.dart`), asking for the odometer's km when the
owner's last reading is missing or over 31 days old (N.206).

Beside it, `bin/text_audit.dart` (workflow `text-audit.yml`, N.55) checks
the description rules: up to 60 ads of the week (`text_audit_sample`) go to
Gemini's free tier (`audit/gemini.dart`; env `GEMINI_API_KEY`, optional
`GEMINI_MODEL`: models to try in order, by default
`gemini-flash-lite-latest` then `gemini-flash-latest`), which reads the same facts as `description_signals`,
`listing_extras` and `mileage_in_text`; up to 40 titles no model matched
(`unmatched_title_sample`) are placed among the followed models.
`audit/text_audit.dart` compares them and writes the report (stdout and
the run's summary). It writes nothing and never feeds a score; without the
key it is skipped. Each request logs a line (how long, or why it failed);
thinking is switched off (`thinkingBudget: 0`, dropped for a model that
refuses it), and after 10 minutes (`--minutes`) no new request starts.

Also beside it, `bin/score_check.dart` (workflow `score-check.yml`, N.61,
no AI) checks the estimates and the Deal Score against the ads that likely
sold (`exit_kind`: gone without expiring, coming back or staying on the
other site, or "vendida" in their text; not an ad only one run saw,
`seen_once`, N.92). `score_check_models` gives, per
model, how its ads of the last 28 days (`--days`) left and the median
market position of the likely sales against the live ads' (both against
the estimate, which blends the likely sales in since N.139), and how
many of them dropped their price 1 % or more, by how much on the median
(N.95);
`score_check_bands` gives, per Deal Score band (the last score,
`last_deal_score`), how many ads first seen 14 to 60 days ago
(`--horizon`, `--band-days`), and not before 12 Nov 2026 when those
scores began to be kept, sold within 14 days. `audit/score_check.dart`
writes the report (stdout and the run's summary) and lists what looks off:
a model whose likely sales sat more than 7 % from the estimate, or a
higher band selling less often than a lower one (each from 5).
`score_check_speed` (N.138) gives, per band, how fast its ads of the same
60 days went: how long after going up on the site the collection found
them (median and slowest tenth, and for those put up from 00:00 to 08:00
Lisbon time), how long the likely sales stayed up and how many left
within a day, how many one run saw, and when the first alert came; a
quarter of the 80-100 band's likely sales gone within a day, or a tenth
of its ads seen once, is flagged (collecting more often is Rafael's
decision). It writes nothing.

Also beside it, `bin/spelling_check.dart` (workflow `spelling-check.yml`,
N.137, no AI) looks for misspelt rule words in every matched ad of the
last 30 days (`--days`; `spelling_check_texts`, paged by id).
`audit/spelling_check.dart` finds the words written in a few ads one
letter off a word in 3+ ads (two from 8 letters), keeps the near words the
rules depend on (the text around them reads differently once they are
blanked) and asks the database's rules (`text_rule_codes`: signals,
extras and a mileage read from the text) what the text around each rare
word reads as written and corrected. A difference is a finding: the
report (stdout and the run's summary, at most `--top` 30) names the
word, the rule word, the ads that write it, what the rules miss or wrongly
read, and one ad's link. Words that are fine go in `notMisspellings`. It
writes nothing.

And `bin/model_specs.dart` (workflow `model-specs.yml`, N.76, no AI) fills
the catalog's empty figures from API Ninjas' motorcycles API (env
`API_NINJAS_KEY`; skipped without it): `model_specs_to_check` gives the
models never asked or missing a figure 30 days after the last ask
(`--days`); `specs/api_ninjas.dart` asks by brand and each of the model's
names in turn, `specs/specs_reader.dart` reads the figures by their units
from the entries that are the model (whole-word name, no excluded word,
engine within range), `store_model_specs` fills only the empty ones, and
`specs/specs_step.dart` reports what was filled and the typed figures the
API puts more than 10 % away (stdout and the run's summary). A refused key
or an exhausted month fails the run.

And `bin/videos.dart` (workflow `videos.yml`, N.164, no AI) keeps each
maintenance guide's YouTube video for the models an account owns (env
`YOUTUBE_API_KEY`; skipped without it): `model_videos_to_check` gives each
owned model's guides in pt and en never searched or searched `--days` (30)
ago, at most `--max` (60); `videos/youtube_client.dart` searches YouTube's
Data API (embeddable, safe search, the language; the key in a header, one
request a second) and reads the videos' facts; `videos/video_picker.dart`
keeps the public, embeddable, 3-45 minute ones whose title names the model
and the job in the language's words, refuses Shorts (their tags) and
titles about a fault, a price or a restriction (N.165), and picks a how-to
first, then by views and likes;
`store_model_video` keeps it, or none (`videos/video_step.dart`, report in
the run's summary). A refused key or the day's units used up stops the
run. It, `bin/model_specs.dart` and `bin/text_audit.dart`
store the requests they sent (`record_api_usage`, table `api_usage`, per
Lisbon day; N.101), which admins see in "Estado da recolha".

## Notification languages

`notify/notification_text.dart` contains bundled Portuguese/English copy and
the stable `NotificationLanguage` codes (`pt`, `en`). Alerts, test pushes,
weekly-summary pushes and collection-health notices use each recipient's
`account_languages` preference; missing rows preserve Portuguese. Preference
reads are batched by 100 accounts. Failed reads do not send fallback-language
messages or mark pending alerts handled.

Weekly summaries are stored as language-independent data before preferences
are loaded, so the app can render existing summaries in either language.
Push URLs, tags, ownership and delivery/retry rules are unchanged. Language
metadata reaches Web Push/FCM and the Android channel's display name, while
its channel ID remains `alerts`. Seller/model names and raw collection
diagnostics stay unchanged; the database's warnings to the admins
(`admin_notices`, N.114) are localized the same way. There is no translation service or AI.

## Commands

| Command | What it does |
|---|---|
| `make refresh [ARGS=--full]` | The whole run for both sites (`ARGS="--full --light"`: a light run) |
| `make refresh-olx` / `refresh-standvirtual` | The same for one site |
| `make collector-exe` | Compile `refresh`, `report_run` and `photos` to `build/bin` (12 s); `make refresh BIN=build/bin` (or `photos`) then runs them without `dart run`'s 7 s start. `collect.yml` and `photos.yml` keep them cached until the code changes (N.117) |
| `make searches SITE=olx\|standvirtual` | Write the planned searches |
| `make fetch-dry` / `fetch SITE=...` | Check, or download, the search pages |
| `make collect-dry` / `collect SOURCE=... FILE=...` | Import saved pages or a JSON file |
| `make enrich-dry` / `enrich` | Standvirtual listing details |
| `make photos-dry` / `photos [ARGS=--max=50]` | Photo fingerprints of new listings (photo CDN, 5 minutes), and their damage hints with `PHOTO_MODEL_DIR` set |
| `make push-test` | Send a test notification (Web Push) to the admins' devices (`push-test.yml` from the app: to the asking account's; `PUSH_KIND=price_reduction` etc. sends an example of that notification, `pushTestKinds`) |
| `make weekly-summary [ARGS=--dry-run]` | Make and send (or print) each account's summary of the week |
| `make text-audit [ARGS=--ads=20]` | The description check against Gemini (needs `GEMINI_API_KEY`) |
| `make score-check [ARGS=--days=14]` | The estimates and Deal Score against likely sales (N.61) |
| `make spelling-check [ARGS=--days=14]` | Misspelt rule words in the recent ads (N.137, no AI) |
| `make model-specs` | The catalog's missing figures from API Ninjas (needs `API_NINJAS_KEY`, N.76) |
| `make videos` | The guides' YouTube videos for the owned models (needs `YOUTUBE_API_KEY`, N.164; `ARGS=--max=10`) |
| `make collector-check` | Format check, analyze and test |

Secrets go in `collector/.env` (gitignored): `SUPABASE_URL`,
`SUPABASE_SERVICE_ROLE_KEY`.

## Code layout

```text
bin/        entry points (refresh, fetch, collector, enrich, photos, searches, report_run, push_test, admin_notices, weekly_summary, text_audit, score_check, spelling_check, model_specs, videos;
            `--help` lists each one's options, package args)
lib/        fetcher, site adapters and mappers, model matching, store, run steps
test/       unit tests
samples/    small listing files for trying `make collect` by hand
```

The collector remains pure Dart. `html` reads Standvirtual's
`__NEXT_DATA__` script without relying on attribute order or quoting and
cleans description fragments using HTML5 entity decoding. Paragraphs,
breaks and list markers are kept; comments, scripts, styles and known
dealer boilerplate are left out. OLX's JavaScript state still uses its
source-specific reader. Matching and phone-number removal stay in the
shared normalization pipeline. Oversized numeric entities in surrounding
HTML cannot break JSON extraction or change literal strings inside the
script. Standvirtual's exact model names cannot bypass the resolver's
engine-size guard; those listings remain unmatched.

`clock` supplies the fetcher's current time. `fake_async` tests request
spacing, run deadlines, robots-cache expiry, block cooldowns and UTC-day
rollover without real waits or network/filesystem I/O. Separate local-HTTP
tests still cover fetching pages. The fetching rules are unchanged.

Saved pages, `searches.json` and the fetch state (`.fetch_state*.json`) hold
sellers' contact details and are never committed.
