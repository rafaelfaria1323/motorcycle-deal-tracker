# Hosting the web app

The app is built and published to Cloudflare Pages by
`.github/workflows/deploy-web.yml` on every merge to `main` that touches
`app/` or adds a migration, and from the Actions tab ("Deploy web app" →
"Run workflow"). The web app and the APK are built while the tests and migrations run;
they must pass before anything is published.

Database migrations are applied by the same workflow, before the app: the
`migrate` job asks Supabase which migrations it is missing; if any, it tests
every migration and SQL test again on an empty Postgres, then applies them
with `tool/apply_migrations.sh` (psql through the Session pooler, each
migration in one transaction with its record in the same history table
`supabase db push` uses). It asks the database rather than looking at what
the merge added because a deploy waiting in the queue is replaced by the
next merge's: the merge that added a migration may never get its own run.
With nothing missing it skips to the app. A failure stops the app deploy (fix it with a new migration; "Run
workflow" applies whatever is missing). `make db-push` still works by hand.

Every pull request that changes `app/` also gets a preview
(`preview-web.yml`): the same build published to
`https://pr-<number>.motorcycle-deal-tracker.pages.dev`, linked in a
comment on the PR, to try on the iPhone before merging. It uses the real
database; the PR's migrations are applied only when it is merged. Each
push removes the PR's older builds, and closing or merging the PR removes
its preview (`tool/pages_previews.py`). Previews cost nothing.

## One-time setup

1. **Cloudflare account** (free plan) at dash.cloudflare.com.
2. **Account ID**: Workers & Pages → Overview, right-hand column
   ("Account ID").
3. **API token**: My Profile → API Tokens → Create Token → "Create Custom
   Token", permission *Account · Cloudflare Pages · Edit*, limited to your
   account.
4. **GitHub secrets** (repo → Settings → Secrets and variables → Actions):
   - `CLOUDFLARE_ACCOUNT_ID`
   - `CLOUDFLARE_API_TOKEN`
   - `SUPABASE_PUBLISHABLE_KEY` — Supabase dashboard → Project Settings →
     API Keys, the publishable key (the same value as in `app/env/dev.json`).
   - `SUPABASE_URL` already exists for the collector.
   - `SUPABASE_DB_URL` and `SUPABASE_DB_PASSWORD` — for the migrations:
     the URL is Supabase dashboard → Connect → "Session pooler" connection
     string, copied **exactly as shown, `[YOUR-PASSWORD]` included**
     (GitHub's runners have no IPv6, so not the direct one); the password
     is the database password as you type it (Project Settings → Database;
     reset it there if unknown). The workflow puts the password into the
     URL and encodes it (`tool/db_url.py`), so characters such as `! * ? @
     #` need nothing special. A URL with the password already in it, encoded,
     also works without `SUPABASE_DB_PASSWORD`.
5. Run "Deploy web app" once. The first run creates the Pages project
   `motorcycle-deal-tracker`; the log ends with the address
   (`https://motorcycle-deal-tracker.pages.dev`, or with a suffix if the
   name was taken).

## Scheduled runs (Supabase starts them)

GitHub's own scheduler never started `collect.yml`, so Supabase does:
pg_cron jobs `collect-listings` (at 00:00 and every 2 hours from
08:00 to 22:00, Lisbon time) and
`weekly-summary` (Mondays 08:52, Lisbon time; each account's summary to its devices)
call GitHub's "Run workflow" API.
They need one token, created once:

1. GitHub → Settings → Developer settings → Personal access tokens →
   Fine-grained tokens → Generate new token. Repository access: *Only
   select repositories* → `motorcycle-deal-tracker`. Permissions:
   *Actions: Read and write* (nothing else). Pick the longest expiry you
   are comfortable with and note the date.
2. Supabase → SQL Editor, run (with your token in place of the dots):
   `select vault.create_secret('github_pat_...', 'github_dispatch_token');`
3. Check it: `select public.dispatch_workflow('collect.yml');` starts a
   run (Actions tab), and
   `select status_code from net._http_response order by created desc limit 1;`
   shows 204.

When the token expires, make a new one and replace it:
`select vault.update_secret(id, 'github_pat_...') from vault.secrets where name = 'github_dispatch_token';`.
The app's "Mais" shows a warning when no run happened recently.
Admins' "Recolher agora" in Mais uses the same token (an expired one
shows "O GitHub recusou o pedido"). Mais › "Estado da recolha" shows the
token's expiry date, and from 14 days before it the admins' devices are
reminded once a day (pg_cron `github-token-check`, an admin notice).

### Changing the schedule

The collection's hours live in three places, which must agree: the
database (what really starts the runs), the app (the "Próxima recolha"
text) and their tests. One PR changes them together; merging it applies
the migration (`deploy-web.yml`) and deploys the app.

1. **Database.** `make db-new NAME=collection_hours_<what>` and, in the new
   migration, define `collection_due` again with the new Lisbon hours
   (never edit the migration already on `main`):

   ```sql
   create or replace function public.collection_due(p_now timestamptz)
   returns boolean
   language sql
   stable
   set search_path = ''
   as $$
     select extract(hour from p_now at time zone 'Europe/Lisbon')::integer
            = any (array[0, 8, 10, 12, 14, 16, 18, 20, 22])
   $$;
   ```

   The pg_cron job `collect-listings` runs every hour on the hour
   (`0 * * * *`) and starts `collect.yml` only when `collection_due()` is
   true, so changing the hours needs nothing else. Runs at another minute
   (say 12:30) also need the job itself rescheduled, in the same
   migration: `select cron.schedule('collect-listings', '30 * * * *',
   $job$ select public.dispatch_collection() $job$);` (the same name
   replaces the job). Lisbon hours, so summer time needs no change.
2. **App.** `collectionHours` at the top of
   `app/lib/features/collector_status/presentation/collection_text.dart`
   (the same hours; the minute is fixed at :00 in `nextCollection`).
   `tracked_models_page.dart` mentions the longest gap ("até 8 horas, de
   noite"): reword it if that changes.
3. **Tests.** `supabase/tests/schedule_test.sql` (which hours start a
   run) and `app/test/collection_text_test.dart` (the next run's time).
   `make db-test` runs the first; the second runs in CI.
4. **Watchdog.** `collection-watchdog` warns after 9 hours without a run:
   keep the longest gap between runs under that, or change the 9 in
   `check_collection_runs()` with the same migration.
5. **Light runs.** `collect.yml`'s Refresh step reads in full at 00, 08,
   14 and 20 h (R.2): keep those among the run hours, and the longest gap
   between them under `lightRunWindow` (12 h, `fetch_searches.dart`).
6. **Docs.** This file, `docs/architecture/database.md` and `workflows.md`,
   `collect.yml`'s comment and `docs/roadmap.status.md`.

The weekly summary works the same way (job `weekly-summary`, `52 * * * 1`,
checking every Monday hour; `weekly_summary_due()` lets only 08:52 Lisbon
time through; the app shows no time for it).

### Requests per run (no caps)

Since 2026-10-22 there is no request cap: each run reads every page of the
searches and every Standvirtual listing page still to read, 6-10 s apart,
for at most 30 minutes per site (except light runs, R.2: at 10, 12, 16,
18 and 22 h Lisbon time a search read in full in the last 12 h is read
newest first, only down to the ads already seen; `collect.yml`'s input
`read` forces full or light). The app shows the numbers to admins in
Mais › "Estado da recolha" (per run, per day for the last week, this
month with the average per run, today per site). To limit
them again, set the caps in `FetchPolicy`
(`collector/lib/src/fetch/polite_fetcher.dart`): `maxRequestsPerRun`,
`maxRequestsPerDay` (null = none) and `maxRunTime`; keep `collect.yml`'s
`timeout-minutes` above twice `maxRunTime` plus the imports, and update
`docs/sources.md` and the Fetching rules in `CLAUDE.md`. robots.txt is
read once a day per site, not every run: it is kept in the fetch state
for up to 24 hours (`FetchPolicy.robotsMaxAge`; the log says when the one
in use was read). Other ways to need fewer requests (light runs newest
first, fewer searches) are planned in the roadmap's "Fewer requests (R)".

### Space: old listings of models nobody follows

The free plan allows 500 MB. Every night (03:37 UTC) the pg_cron job
`prune-unfollowed-listings` checks the database's size; only from 400 MB
does it delete listings of models no account follows that left the sites
30+ days ago (never favourites, alerted ones or the earlier ad of a
relist), and tells the admins' devices (an admin notice). Postgres reuses the freed space without
shrinking the file, so the size shown in "Estado da recolha" stops growing
rather than falling.

Before that, every night (03:57 UTC) the job `check-database-growth`
keeps the day's size (`database_sizes`, 90 days) and works out how fast
it grew over the last four weeks (from a week of sizes): when 400 MB, or
500 MB once above it, is 60 days away or less, the admins get the notice
`database_growing` (at most once a week, N.144). That is the time to look
at the biggest tables in "Estado da recolha", or to plan the paid plan.

### Warnings to the admins (N.114)

The database's own warnings reach the admins' devices as notifications
(Web Push, FCM), as the collection's do; Telegram was dropped on
2026-11-16. Every hour (minute 20) the pg_cron job `collection-watchdog`
checks the last recorded run: when none started in 9 hours it keeps a
notice, again once a day while it lasts, and "As recolhas de anúncios
voltaram a começar" after the next run. The GitHub token's check (above), the space
pruning and the weekly tax-table check (`tax-tables.yml`: the Tax
Authority's yearly PDF against the app's ISV and IUC tables) keep theirs
the same way. The database can't sign a push, so each notice goes into
`admin_notices` and starts `notices.yml` (`dispatch_workflow`), whose
collector step sends it; one GitHub couldn't start goes with the next
collection's report. Tap it for "Estado da recolha".

With the GitHub token already dead nothing can be started, so that
notice waits: the token's own warning comes 14 days earlier, and the app's
Recolha line turns red 12 hours after the last run. The Vault secrets
`telegram_bot_token` and `telegram_chat_id` and the bot are no longer
used and can be deleted.

### The model specifications (API Ninjas, N.76)

`model-specs.yml` runs with Monday's summary and fills the catalog's empty
figures from API Ninjas (only the models missing one, or never checked;
a few calls a week; how many, this month and last, is in the app's
"Estado da recolha" › "Serviços externos", N.101).

1. api-ninjas.com › sign up (free tier) › "My Account" › copy the API key.
2. GitHub › Settings › Secrets and variables › Actions → new secret
   `API_NINJAS_KEY`.
3. Actions › "Model specifications" › Run workflow: the run's summary
   lists what was filled and what differs from the typed figures.

### The guides' videos (YouTube, N.164)

`videos.yml` runs with Monday's summary and keeps each maintenance
guide's best YouTube video for the models an account owns (at most 60
searches a week, well inside the free 10,000 units a day; this month's
requests are in "Estado da recolha" › "Serviços externos").

1. console.cloud.google.com › create a project (or pick one) › "APIs &
   Services" › Library › "YouTube Data API v3" › Enable.
2. "APIs & Services" › Credentials › "Create credentials" › API key; then
   edit it › "API restrictions" › "Restrict key" › only "YouTube Data API
   v3" › Save.
3. GitHub › Settings › Secrets and variables › Actions → new secret
   `YOUTUBE_API_KEY`.
4. Actions › "Guide videos" › Run workflow: the run's summary lists each
   guide's video (or none).

### The weekly backup (N.79)

Supabase's free plan keeps no backups. `backup.yml` runs with Monday's
summary: it dumps the database (`tool/backup.sh`: the schema `public` with
its data, and the accounts in `auth.users` / `auth.identities`), encrypts
the dumps with a passphrase (gpg, AES-256; they hold sellers' data, and a
public repository's artifacts can be downloaded by anyone signed in to
GitHub), keeps them as the run's artifact `database-backup` for 90 days,
then proves the copy: decrypts it again and restores it into an empty
database the migrations made, the same way as below. Not in it: the Vault
(type the secrets again, see "Replacing secrets") and pg_cron's jobs (the
migrations make them).

1. Make a long passphrase (e.g. `openssl rand -base64 32` on the Mac) and
   keep it in your password manager: **without it the backups can't be
   read**, and GitHub never shows a secret again.
2. GitHub › Settings › Secrets and variables › Actions → new secret
   `BACKUP_PASSPHRASE` (16 characters at least).
3. Actions › "Database backup" › Run workflow: the run's summary says how
   big the backup is and how the restore check went. Without the secret
   it says so and passes. Also worth running by hand before a risky
   migration.

#### Restoring a backup

On the Mac (`brew install gnupg libpq`), into a new Supabase project:

1. Actions › the latest green "Database backup" (or "Weekly summary") run
   › Artifacts › `database-backup`: unzip it, then
   `gpg -d backup-<date>.tar.gpg | tar x` (asks for the passphrase) gives
   the folder `backup`.
2. In the new project, apply every migration:
   `tool/apply_migrations.sh "<session pooler URL with the password>"`.
3. `tool/restore_backup.sh "<the same URL>" backup`: empties the public
   tables, loads the accounts (the new project's `auth.users` must be
   empty) and the data with triggers off, and compares each table's rows
   with the counts taken at the dump.
4. Point the secrets at the new project (`SUPABASE_URL`, the keys,
   `SUPABASE_DB_URL`, the app's build) and type the Vault secrets again
   (table below). Accounts keep their passwords.

### The description check (Gemini, N.55)

`text-audit.yml` runs with Monday's summary and sends up to 60 of the
week's ads (their public text, phone numbers already removed) and 40
unmatched titles to Gemini's free tier; the report is on the run's page.
Google may use what is sent on the free tier to improve its products.

1. aistudio.google.com › "Get API key" › "Create API key" (a new project is
   fine; no billing).
2. GitHub › Settings › Secrets and variables › Actions → new secret
   `GEMINI_API_KEY`.
3. Optional: a repository variable `GEMINI_MODEL` (Variables tab) naming
   the models to try, comma-separated, in order; empty uses
   `gemini-flash-lite-latest`, then `gemini-flash-latest` when it is busy,
   gone or silent (the free Flash model was overloaded on 2026-11-11).
4. Actions › "Description check" › Run workflow, and read the run's
   summary. Without the secret it says so and passes.

## On the iPhone

Open the address in Safari → Share → "Adicionar ao ecrã principal". The app
opens full screen with its own icon. Every deploy is picked up the next time
it opens.

The home-screen app keeps its own storage, separate from Safari, so it starts
as a new anonymous user: sign in from the account sheet to see your saved
searches.

## Android app

Every deploy also builds the Android app (`deploy-web.yml`, job
`android`, beside the tests; Gradle's downloads, its build cache and the
NDK are kept between deploys, `tool/android_cache_keys.sh`) and, once the
migrations and tests passed, puts it on the GitHub release `android`
(job `android-release`), replacing the previous one:
`https://github.com/rafaelfaria1323/motorcycle-deal-tracker/releases/download/android/motorcycle-deal-tracker.apk`.
On an Android phone, Mais shows "App Android". In Chrome it downloads the
app the first time; Android asks once to allow installs from Chrome. After
that the app updates itself: Mais › "App Android" says "Há uma versão
nova" when a deploy published a newer build (it reads `android.json`,
published next to the APK), and a tap downloads it inside the app and
opens Android's installer, with no browser. The first time Android asks to
allow installs from Deal Tracker (Definições › "Instalar apps
desconhecidas"); after that only its "Atualizar?" confirmation, which
Android always shows for apps not from the Play Store. The update installs
over the app: the session and data stay.

It needs a signing key, made once and kept: every version must be signed
with the same one, or Android refuses to install it over the app (losing
the key means uninstalling the app once). On the Mac, in Terminal:

```
openssl req -x509 -newkey rsa:2048 -nodes -keyout key.pem -out cert.pem \
  -days 10000 -subj "/CN=Deal Tracker"
openssl pkcs12 -export -inkey key.pem -in cert.pem -name upload \
  -out deal-tracker-android.p12      # asks for a password: remember it
rm key.pem cert.pem
base64 -i deal-tracker-android.p12 | pbcopy
```

Then in GitHub › Settings › Secrets and variables › Actions add
`ANDROID_KEYSTORE_BASE64` (paste) and `ANDROID_KEYSTORE_PASSWORD` (the
password), keep `deal-tracker-android.p12` and its password somewhere safe
(e.g. a password manager), and run "Deploy web app" once (Actions › Run
workflow) for the first APK. Without the secrets the job only warns and the
tile stays hidden.

The app's shared links (invites, "Partilhar a app") point to
`https://motorcycle-deal-tracker.pages.dev`; if Cloudflare gave the
project another address, set the repository variable `WEB_APP_URL` to it.

Shared links open the Android app (App Links, N.54): the APK claims the
web app's address (`tool/android_manifest.py`) and each deploy with the
signing key publishes `/.well-known/assetlinks.json` with the key's
SHA-256 fingerprint (`tool/asset_links.py`). Android checks it when the app
is installed or updated; a new key or address needs a deploy before the
links open the app again. Check it on the phone with Definições › Apps ›
Deal Tracker › "Abrir por predefinição" (the address listed as verified).
The iPhone's home-screen app cannot take links: iOS gives them to Safari.
### Notifications in the Android app

Web Push lives in browsers, so the Android app gets its notifications
through Firebase Cloud Messaging (free, no usage limits for this). Set up
once:

1. [console.firebase.google.com](https://console.firebase.google.com) →
   "Criar projeto" / "Create a project" (any name, e.g. `deal-tracker`;
   Google Analytics not needed).
2. In the project: add an app → Android. Package name
   `io.github.rafaelfaria1323.motorcycle_deal_tracker` (exactly), nickname
   "Deal Tracker"; skip the SHA-1 and the SDK steps. Download
   `google-services.json`.
3. GitHub › Settings › Secrets and variables › Actions → new secret
   `FIREBASE_ANDROID_CONFIG`: paste the whole content of
   `google-services.json`.
4. Firebase › Project settings (gear) › Service accounts → "Generate new
   private key". Paste the whole downloaded JSON as the secret
   `FIREBASE_SERVICE_ACCOUNT`, then delete the file (it lets anyone send
   notifications as the project). Cloud Messaging's API (V1) is on by
   default for new projects (Project settings › Cloud Messaging).
5. Run "Deploy web app" (or merge anything touching `app/`) for an APK with
   Firebase in it, update the app from Mais › "App Android", then turn on
   Mais › "Notificações neste aparelho" in the app (Android 13+ asks to
   allow them).

The collector (collect, weekly summary and test workflows) sends to the
app's devices with the service account; without the secret those devices
get nothing, and an APK built without `FIREBASE_ANDROID_CONFIG` says it
receives no notifications (keep them on in Chrome then).

## Privacy

The address is public: anyone who has it can browse the listings (as on the
listing sites themselves) but saved searches and alerts stay per user under
row-level security. Cloudflare Access (free for up to 50 users) can put an
email login in front of the whole site if that is ever needed.

The API keys (publishable key) can only read, apart from the app's own
writes on the caller's rows (roadmap S.1); `app/web/_headers` makes Pages
send HSTS, `nosniff`, a no-framing policy, a referrer policy, a
permissions policy (no camera, microphone, location or payment) and
cross-origin isolation (COOP `same-origin`, COEP `credentialless`, N.85).

## Replacing secrets

Replace a secret at once if it may have leaked (pasted somewhere, a lost
laptop, a log that showed it), and otherwise once a year, in January.
The GitHub dispatch token has its own
expiry; the admins' devices and "Estado da recolha" warn 14 days before it.

Rules for every one: make the new value first, put it everywhere it is
used, check that it works, and only then revoke the old one. Repository
secrets are in GitHub › Settings › Secrets and variables › Actions;
Vault secrets are replaced in Supabase › SQL Editor with
`select vault.update_secret(id, '<new value>') from vault.secrets where name = '<name>';`.
Never paste a value in a chat, an issue or a commit; on the Mac, also
update `collector/.env` if you run the collector there.

| Secret | Where it is used | How to replace it |
|---|---|---|
| GitHub dispatch token | Vault `github_dispatch_token` | See "Scheduled runs" above: new fine-grained token, `vault.update_secret`, check with `select public.dispatch_workflow('collect.yml');` (or "Recolher agora" in Mais), then delete the old token in GitHub. |
| Supabase secret key | Repository secret `SUPABASE_SERVICE_ROLE_KEY`; the collector copies it into Vault `service_role_key` on each run (invites use it) | Supabase › Project Settings › API Keys › Secret keys: create a new one, put it in the repository secret, run "Collect listings" (Actions › Run workflow), check the run is green and an invite can be made, then delete the old key. A project still on the legacy `service_role` JWT can't replace it alone (a new JWT secret also changes the publishable key and signs everyone out): move to the new API keys first (the same page). |
| Database password | Repository secret `SUPABASE_DB_PASSWORD` (migrations) | Supabase › Project Settings › Database › Reset database password, then the repository secret. Check with "Deploy web app" › Run workflow (the `migrate` job connects even when nothing is missing). |
| Cloudflare API token | Repository secret `CLOUDFLARE_API_TOKEN` | Cloudflare › My Profile › API Tokens › the token › "Roll", then the repository secret; check with "Deploy web app" › Run workflow. |
| Firebase service account | Repository secret `FIREBASE_SERVICE_ACCOUNT` | Firebase › Project settings › Service accounts › "Generate new private key", paste it as the secret, delete the file; check with "Enviar notificação de teste" in the Android app; then delete the old key in Google Cloud › IAM › Service accounts › the account › Keys. `FIREBASE_ANDROID_CONFIG` is not a secret worth replacing (it is inside every APK). |
| Gemini API key | Repository secret `GEMINI_API_KEY` (the description check) | Google AI Studio › API keys › create a new key, put it in the secret, delete the old one there; check with "Description check" › Run workflow. |
| API Ninjas key | Repository secret `API_NINJAS_KEY` (the model specifications) | api-ninjas.com › My Account › reset the API key, put the new one in the secret; check with "Model specifications" › Run workflow. |
| YouTube API key | Repository secret `YOUTUBE_API_KEY` (the guides' videos) | Google Cloud › APIs & Services › Credentials › the key › "Regenerate key" (or create a new one restricted to YouTube Data API v3 and delete the old), put it in the secret; check with "Guide videos" › Run workflow. |
| Backup passphrase | Repository secret `BACKUP_PASSPHRASE` (the weekly backup) | Never needed: a new one only applies to the next backups. Keep the old one as long as a backup made with it is kept (90 days), or those can no longer be read. |

Not replaced:

- **Android signing key** (`ANDROID_KEYSTORE_BASE64`, `..._PASSWORD`):
  never; a new key means everyone uninstalls the app once. Kept in a
  password manager and the repository secrets only. A leak alone does
  not reach a phone: the app installs updates only from this
  repository's release.
- **Web Push key pair** (`push_config`, Vault `vapid_private_key`): made
  by the collector, never typed anywhere. Only if it leaked: in the SQL
  Editor `delete from public.push_config where true;`,
  `delete from vault.secrets where name = 'vapid_private_key';` and
  `delete from public.push_subscriptions where endpoint not like 'fcm:%';`;
  the next collection makes a new pair, and each browser or iPhone turns
  on Mais › "Notificações neste aparelho" again.
- **Publishable key** (`SUPABASE_PUBLISHABLE_KEY`): public by design,
  inside the app; row-level security and the grants protect the data.
