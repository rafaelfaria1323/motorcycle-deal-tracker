# Alerts

Alerts, notifications, the weekly summary and favourites, in detail (moved from CLAUDE.md, N.146).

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
Notification types (N.207; `notification_preferences`, one owner-only
row per account, none = everything on; Mais › "Notificações neste
aparelho" › "Tipos de notificação"): the kinds of push the account turned
off (`muted`, checked against the 14 codes: the seven alert types,
`weekly_summary`, `bike_value_month`, `recall`, `visit_reminder`,
`bike_reminder` (N.230) and, for
admins, `run_health` and `admin_notice`), for all its devices. The
collector reads them (`PushStore.mutedNotifications`): an alert of a muted
type is marked notified without a push (`notify_pending`, so turning it
back on brings no backlog) and still shows in Alertas; the other senders
pass their `kind` to `pushToUsers`, which leaves those accounts out (a
muted visit reminder or recall is still marked sent). Answers to what the
person asked for (a valuation, an ad check, a photo examination, the
summary asked for with "Enviar o resumo da semana": `sendWeeklySummaries(asked:)`)
and the test notification always go. The codes are the same in the SQL check, the
collector's `notificationKinds` and the app's `NotificationKind`
(`push_test_test.dart`, `database_mirror_test.dart`).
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
sign-out; an account keeps its 10 newest devices, N.153, and the collector
reads them page by page, so no account's devices fall past the API's row
limit; on the iPhone only in the home-screen app;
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
(`user_models`, its own models from its first year, as `in_my_models`;
an account that follows none gets no summary of every model, N.159),
kept in `weekly_summaries` (one row per account, the latest; owner-only
RLS; `weeklySummaryJson`) for the app's "Resumo da semana" (`/summary`,
pushed; `weekly_summary_text.dart`) and pushed to the account's devices
(`weeklySummaryPush`, a tap opens it); non-duplicates; new = first
seen in the last 7 days, gone = removed with `last_checked_at` in them,
drop = last price this week >= 1% below the price the week started with
(live listings), best deals = live, risk < 50, by Deal Score. In the app
each deal and drop reads like a listing (N.184): its name, the drop's share
and the mileage, the price in the display font (the old one struck through
on a drop) and the Deal Score as the badge (`summaryDealPrices`,
`summaryDealFacts`).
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
(`saveSearchWithName`, `save_search_dialog.dart`). When the favourite
leaves the list, `prune_gone_favourites` saves that same search by itself
(N.228; not when the owner already saved it with the button, nor past
the account's 50 saved searches, nor for a bike the account kept from
that ad, N.233), named
"Parecida com <mota>" in the account's language; it ends 60 days on
(`saved_searches.expires_at`; the card says so with
`searchExpiryText`), unless the owner edits it, which keeps it. A favourite also holds the viewing checklist's marks
(`checklist jsonb`, `{"tyres": {"mark": "ok"|"issue", "note": ...}}`); the
items live in the app (`viewing_checklist.dart`), keys never change: 15
for every bike (the last three, "Antes de pagar", N.211: nothing paid
before seeing, the seller's ID against the papers, paying at the
registration) plus "Nesta mota" (`bikeChecklistItems`, N.64, from the
model's figures and the ad's risk reasons: valve check from 80 % of the
interval, tyre sizes, a sports bike's fairings, A2 papers, import papers,
signs of a scam first when the ad shows any (`scam_signs`, N.211),
odometer, each EU recall that applies, N.86), then "Pontos fracos deste
modelo" (`weakPointItems`, `model_weak_points.dart`, N.214, keys
`weak:<code>`): the faults a reputable source names for the model, by
brand, the model's name and its years (every one when the year is
unknown; sources in `docs/sources.md`), a marked problem noted but never
a blocker or a repair price; Favoritos embeds the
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
(`share_favourites`, `/#/share?code=…`, `AcceptSharePage`, which asks
before accepting, since the owner then sees the viewer's email, N.153;
a short question with the email as its message, N.192;
14 days, once)
for one more account (`favourite_shares`, one row per owner, RLS without
policies, no API access; `accept_favourite_share`, `my_favourite_share`,
`stop_sharing_favourites`, `favourites_shared_with_me`,
`leave_shared_favourites`), which reads the list read only
(`shared_favourites(p_owner)`: rows of `listing_favourites`, the listing
embedded; `/shared-favourites?owner=…`, `SharedFavouritesPage`,
`SharedListsButton`; titled "Lista partilhada" with "Favoritos de
{email}" on a line under the bar, and "Deixar de ver" in its menu
behind a confirmation, N.191). "Exportar (CSV)" (`favouritesCsv`,
`favourite_share_text.dart`: ";" in Portuguese, BOM, formula guard)
downloads through `core/platform/download.dart` (also the visit's .ics),
or copies in the Android app.
A favourite's planned visit (N.65, `listing_favourites.visit_at`, set
under "Para a visita", `VisitTile`, shown in Favoritos by `visitText`):
a step of `finishRun` (`remindVisits`, `notify/visit_reminder_push.dart`)
pushes the owner's devices once, from the first run within 24 h before
it and outside quiet hours (`pending_visit_reminders(p_at)`, Lisbon day
and time; `mark_visit_reminded` only for the same `visit_at`; the trigger
`listing_favourites_visit_stamp` forgets the reminder when it moves); no
device took it: the next run tries again. Push-test kind `visit_reminder`.
After the visit (N.233, `askBought`, `notify/bought_question_push.dart`,
the step after the reminders): a favourite visited in the last 14 days
whose ad then came down (removed or sold), of a catalog model, of an
account with no bike kept from that ad, is asked about once, outside
quiet hours (`pending_bought_questions(p_at)`, `mark_bought_asked`,
`listing_favourites.bought_asked_at`): "🔑 Comprou a Yamaha MT-07?",
the bike and why to keep it; a tap opens `/deals/<id>?bought=1`, the
ad on Negociar with "Comprou esta mota?"'s form filled in from it. It
follows the visit, so muting `visit_reminder` mutes it; no device took
it: the next run asks again. The favourite leaves a day after its ad
(`prune_gone_favourites`), and a bike kept from that ad leaves no
"Parecida com" search behind.
Reminders for the owner's bikes (N.230, `remindBikes`,
`notify/bike_reminder_push.dart`, a step of `finishRun` after the visit
reminders; kind `bike_reminder`, "Lembretes da sua mota"): once per job
and due point, outside quiet hours, a push lists the maintenance to book
on one of the account's bikes ("🔧 A sua Yamaha MT-07: manutenção a
marcar", each job with the km and days left, a tap opens its maintenance
log). `owned_bike_jobs_due(p_at)` is "A minha mota"'s maintenance card in
SQL (`maintenance_intervals`, `is_sport_bike`: the same tables, the
maker's service and valve intervals, the sport bikes' 0.8 tyre factor;
`database_mirror_test.dart` compares them): a job is due when the km or
days left are within a tenth of its interval, counted from its last log
entry (else the next multiple of the interval at the bike's km today,
`owned_bike_odometer`, and the purchase day for the months). And the
registration in the owner's name (the handover list's "registered" not
ticked): a week before the 60 days from purchase, and again from the
day itself to 3 days after. `pending_bike_reminders(p_at)` returns what
is due and not yet sent (`owned_bike_reminders`, one row per bike and
`job:at_km:by_day` or `registration:week|day`; no API access, gone with
the bike), `mark_bike_reminded` records it once a device took it or the
account has none. Monday's summary adds the jobs due that week as one
line ("🔧 A marcar: Yamaha MT-07 (revisão, pneus)", `bikeJobsLine`).
"Adicionar ao calendário" beside a planned visit (N.73, `visitEvent`,
`visit_calendar_text.dart`; `addToCalendar`, `core/platform/calendar.dart`):
the Android app opens the calendar app's new event through the in-repo
plugin `app/packages/calendar_event` (Java, channel
`deal_tracker/calendar_event`, `Intent.ACTION_INSERT`, no permission), the
browser downloads `visita.ics` (`icsText`, `core/calendar/calendar_event.dart`:
RFC 5545, UTC, folded at 75 octets).
Reimporting everything after a reset: create saved searches AFTER the import,
or every listing counts as new.
