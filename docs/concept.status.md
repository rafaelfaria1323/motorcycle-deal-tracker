# Motorcycle Deal Tracker — Concept & Architecture (status 2026-10-31)

**Legend:** ✅ done · 🟡 partly done · ⬜ not started · ➕ added along the way · ➖ left out on purpose

Notes in *italics* describe what was actually built. Keep this file up to
date in the same PR as the work.

## 1. Concept ✅

A Web App/PWA that monitors the Portuguese used and semi-new motorcycle market, normalizes listings from different sources, tracks price/status history, and calculates an explainable Deal Score.

> “Is this motorcycle actually a good deal right now?”

*Answered for Standvirtual and OLX, with real data refreshed 9 times a day (every 2 hours from 08:00 to 22:00, and at midnight).*

## 2. Problem

Unchanged.

## 3. Objectives

- ✅ Monitor motorcycle listings.
- ✅ Detect new listings.
- ✅ Detect price reductions/increases. *Including cuts made before tracking (Standvirtual's price-drop note).*
- ✅ Detect listings that disappear. *Per search: only searches read in full remove listings.*
- ✅ Keep listing history.
- ✅ Estimate current market price. *Fair value per listing, adjusted with each model's own depreciation.*
- ✅ Compare used prices with new-bike prices. *Shown on the detail page: the median of the dealers' new bikes for sale (3 or more, N.58), else the list price an admin typed.*
- ✅ Calculate an explainable Deal Score.
- ✅ Calculate a separate Risk Score.
- ✅ Create saved searches. *Also by minimum Deal Score / maximum Risk Score.*
- ✅ Send alerts. *In the app and as notifications on each account's phone (Web Push; FCM in the Android app, signed in with Google's `googleapis_auth`, N.44), plus each account's weekly summary on Mondays (a notification that opens "Resumo da semana" in the app). An alert whose push fails is tried again on the next runs (for a day), and a device that failed isn't tried again in the same run; signing out stops a device's notifications. Only events of the last day alert (following a model doesn't bring old news), and a listing that goes, comes back and goes again alerts each time.*
- ✅ Compare motorcycles. *Up to 3 listings side by side ("Comparar" on a card, long press in Ofertas or "Comparar" on a listing), best value per row highlighted.*
- ✅ Show market trends. *Time on market, price drops, depreciation and the spread of live asking prices per model, the tracked models compared side by side ("Mercado por modelo", called "Comparar modelos" until F.3), and each model's weekly price trend there, adjusted for year and mileage (10.3); above them, two models picked side by side: what each of the last five years is worth at normal km, how fast each loses value, how fast its ads go, and what owning its typical bike costs a year (N.81). For sellers, "Quanto vale a minha mota": the value of a bike of a followed model from its year and km, the price to ask, the time to sell and a trade-in floor (16.9, free); signed-in accounts can value any brand and model, collected for the request and answered by a notification after the next collection; optional answers on its condition (accident or fall, owners, service book, warranty) adjust the value; "Avaliar um anúncio" takes an OLX or Standvirtual ad's link and gives its Deal Score and Risk Score, at once when the ad is stored, else after the collection that reads its model finds it (N.102); in the Android app, Share › Deal Tracker in the OLX or Standvirtual app opens it with the link filled in (N.103), and the link's words choose the model (N.104); an ad on Facebook Marketplace or another site the collector doesn't read is typed by hand (its price, seller and what it says of the bike) and gets the comparison with the stored ads, the offer plan, the new-bike price and the message to the seller (N.105), with its Deal Score and Risk Score worked out by the stored ads' rules, its pasted text and title included (N.107, B.1); how long it has been on sale and its price before a drop, if typed, count for the seller's urgency and the offer (N.109); the iPhone shortcut that sent Safari's ad to it (N.110) was removed in N.224, unused; a valuation or a typed ad can be compared with the ads of chosen years only (N.108); a valuation is ready as soon as 5 ads within 3 years of the bike are stored, a model named another way ("MT07") finds the catalog's, and the comparables are of the same generation when there are enough (N.106); with too few gone ads of its own, the time on the market and the chance of a drop come from bikes of the same platform (MT-07 with R7, Tracer 7, XSR700; named on the page, N.106b); next to it, what the model's ads that left the market in the last 90 days and likely sold last asked, adjusted the same way ("Último preço pedido antes de sair", F.11; only gone ads that didn't expire, come back or stay on the other site, or said "vendida", N.61; shown only, not in any score, checked weekly against the estimate and the Deal Score). For buyers, on every listing (Mercado) against its asking price (Mais › "Comprar no estrangeiro", against the value here, removed in N.224, unused): a bike seen in Spain, France or Germany, its price there plus ISV, legalisation and transport, against its value here (16.10, free; the price typed by the person, no foreign source).*

## 4. Motorcycle Models ✅

- Tracked: Yamaha MT-07, Yamaha R7, Honda CB650R, Honda CBR650R.
- ➕ Available in the app, off by default: Tracer 7, R1, R3, R9, CB125R, CB300R, CBR500R, CB750 Hornet, CBR600RR.

*Each account switches its own models on or off, changes each model's first year and, optionally, its last one (N.108: newer ads stay out of its Ofertas, alerts and summary), and adds new models, all in the app ("Modelos acompanhados"); the collection searches every model any account follows, so all accounts share the listings. New models are picked from the sites' brand/model suggestions (in name order, each list with a search box) or entered by name, with an optional engine size ("Forza" + 350 = only the Forza 350). Every model is searched on both OLX and Standvirtual: known filters are kept and missing searches use model words, with the brand included when its filter is unknown. Existing single-source models are backfilled; no copied search URLs, source choices or Standvirtual-only counts in the form. Alternative names are optional, under "Outros nomes do modelo"; unavailable suggestions show an error but never prevent manual entry. The collector searches only the models someone follows.*

## 5. Sources 🟡

- ✅ Standvirtual (every page of each search, from the first tracked year, + listing pages for details, low-volume personal fetcher; a word search inside a model filter is also read at its models' engine sizes, N.71).
- ✅ OLX (search result pages, which hold the full description; Standvirtual copies skipped; each search asks for the engine-size band of its models, so other models' ads aren't read, and each model is also searched by name in case the seller chose the wrong band, N.123; a title naming only the family takes the model from the description's start, N.71; a form-like title's label and repeated brand are skipped, and an "i" after the engine size is read, N.77; pages OLX serves without their results make a run incomplete, not failed, N.116).
- ⬜ Future: CustoJusto, dealerships, European marketplaces, imports.

*robots.txt checked, read once a day and kept up to 24 h (roadmap R.4), the longest matching Allow/Disallow line deciding (RFC 9309, P.5; compared percent-decoded, N.42; phone numbers written in descriptions removed by the database, N.43); same polite rules per site (6-10 s apart, one at a time, 24 h pause on a refusal; since N.22 one retry a minute later after a timeout or a passing server error, never after a refusal); no request caps since 2026-10-22, at most 30 min per site and run, the requests shown per run, day and month. A run that reads no site counts as failed (N.47: from 31 October to 4 November the scheduled runs read nothing and said ok). Fewer requests (roadmap R): each run records each search's pages and ads (R.1, shown in "Estado da recolha"); when a run's time runs out, the listing pages left for the next one are those that matter least (favourites, alerted ads, then by Deal Score first: R.5); light runs (R.2) read each search read in full in the last 12 h newest first and stop at ads already seen, with full runs at 00:00, 08:00, 14:00 and 20:00. One Standvirtual search per brand (R.3) is not possible: its model filter takes one model. Reading quiet searches less often (R.6) isn't worth it: a light run reads each search on one page (8 OLX requests on 2026-11-12), and skipping would delay alerts by 2 h. Terms of use read on 2026-10-28 (`docs/sources.md`): neither site grants automated collection (Standvirtual names repeated, systematic download; OLX sharing aggregated data with third parties; today only Rafael uses the app), so the basis stays personal use at the owner's risk; the current versions' verbatim clauses and a request for permission or OLX's API are still open.*

## 6. Platform

- Phase 1 — Flutter Web/PWA ✅ *Hosted on Cloudflare Pages, installed on the iPhone Home Screen; deployed on every merge, with the migrations the database is missing applied first (Security S.3). UI/UX redesign done (roadmap Sprint 13: Mais tab, Ofertas, listing page, Pesquisas/Alertas, its own look and fonts, one voice in pt-PT); models per account (Sprint 14); accounts from invite links made in the app (14.3); the database's warnings reach the admins' devices since N.114 (Telegram before); admins can start a collection from Mais (14.5), any account its own weekly summary (14.4d) and see each run's errors, the sites' requests and pauses and the GitHub token's expiry in "Estado da recolha" (14.6; since N.101 the calls sent to API Ninjas and YouTube too (Gemini until N.223); checked from the app since 14.6b, with the database's size too; since N.23 each run's scoring time and the last 30 days' failures by cause, and a passing fetch failure alerts only when it repeats; since N.32 a run that stopped before collecting says so, and every PR runs the collection's own setup). Start speed: each PR's preview is measured by Lighthouse, which now shows what the download is made of (roadmap N.13); the first load no longer fetches fonts from Google (N.14), and asks for the first listings while it signs in, with its connections opened early (N.15); a loading screen shows while the app downloads (N.16), and the first listings and photos are asked for during the download (N.17); the fonts are smaller (N.18); what is left is the app's own size (N.19); the engine draws on its own thread where the browser allows (N.85); the app's and the engine's code are asked for as soon as the page arrives (N.89); on a phone the first cards are drawn while it downloads (N.99), for a signed-in account too (N.100).*
- Phase 2 — Flutter iOS/Android 🟡 *Android ✅: every deploy builds a signed APK and replaces it on the GitHub release `android`; Mais offers it on Android phones, and the app updates itself from there (it says when a newer build is out, downloads it and opens Android's installer; roadmap 12.5). Notifications too, through Firebase Cloud Messaging (roadmap 12.6), a tap opening the page in the app. Android's back gesture and the browser's back/forward follow the screens the person went through (roadmap 12.7). A shared ad's link opens the Android app (App Links, N.54). iPhone: not needed, a native build requires a paid Apple Developer account.*

*Responsive visual refinement (13.7): shared wordmark (with the app logo since 15.29) and editorial headings, restrained orange accents, clearer price/score hierarchy, bottom navigation on phones and a sidebar on desktop. Natural-height layouts and scrollable states preserve usability with enlarged text. Lighter screens (14.4k): Mais in sections (Conta, Pessoal, Ferramentas, Notificações, A app, Recolha de dados), the admin tools apart in "Administração" (admins only), and the long choices of the filters and of a model's colours folded into sections that say what is chosen. Photos at the size shown (14.4l): the gallery asks the photo CDN for at most 1280 px, cards and the comparison for the card's width in real pixels (480-1280 px, N.82; `index.html`'s early photos the same), the full-screen viewer for the original.*

## 7. Stack

- Frontend: Flutter Web, Dart ✅ *Flutter 3.50.0 and its bundled Dart
  3.14.0 are pinned for local FVM use and CI (`.fvmrc`, `.dart-version`;
  roadmap N.33, N.35, N.90, N.91 (Safari kept on JavaScript); the collector written with 3.13's primary
  constructors and dot shorthands, N.36; the app too, N.38; and its dot shorthands, N.39; both on the 3.11-3.13 lints, N.40, and 3.14's, N.112; both lockfiles enforced in CI, N.41), not floating stable releases. The collector/database PR
  job uses standalone Dart and the production setup/startup smoke, with
  no full Flutter installation or duplicate setup job.*
- Backend: Supabase, PostgreSQL ✅, Supabase Auth ✅ *(anonymous + owner email/password)*; scheduled jobs ➕ *on GitHub Actions instead of Edge Functions (a Dart CLI collector, one process per run, 9 times a day at fixed Lisbon hours), started by Supabase pg_cron (GitHub's own scheduler never started them). Measured at 8x today's ads, a run's scores, fair prices and duplicates take about a third of the time they did, and only changed listings are written (N.113; the performance hunt's document was removed in N.223, git history keeps it).*
- Hosting: Cloudflare Pages ✅
- Repository: GitHub ✅ *(stays public, Rafael 2026-10-21: free Actions minutes for the whole pipeline)*; ➕ automatic code-quality review by Claude after every 5 merged PRs (until N.114: removed; checks without AI remain, mutation testing by hand, and Dependabot's minor and patch updates merge themselves once every check passed; since N.115 a PR runs only the checks its files need: documentation alone none)
- Notifications: Web push ✅ *(each account's alerts on its devices (in the Android app through Firebase Cloud Messaging), the admins' when the collection breaks or recovers, sent by the collector itself; one per bike a run, the strongest alert's, and past 4 bikes the best 3 plus one summary that opens Alertas (F.1); a tap opens the listing in the app; quiet hours per account, 23:00 to 08:00 by default (alerts then wait for the next collection; roadmap 14.4j); "Enviar notificação de teste" in Mais checks a device with an example of any notification; stays on after the app is closed; the weekly summary on Mondays, kept in the app's "Resumo da semana"; one account's summary, asked from the app, reads only that account's data, N.37)*; ➕ Telegram bot ✅ (alerts until 2026-10-21, the weekly summary until 14.4d, the database's warnings until N.114: now those reach the admins' devices too, with the yearly tax tables' check)

## 8. Architecture ✅

```text
Tracked models (catalog) → searches → Collectors / Adapters → Normalization → PostgreSQL / Supabase
   → Deal Engine · Price History · Status Tracking → Flutter Web/PWA → Alerts (app + Web Push / FCM)
```

*Each source has its own adapter + mapper (`standvirtual-search`, `olx-search`; the `manual` JSON and saved `standvirtual` pages were removed in N.223); model matching (`ModelResolver`) and everything after normalization are shared. Matching rules are prepared once per resolver and indexed by normalized brand, not rebuilt for each listing (roadmap N.34); matching and fetching rules are unchanged. A brand's other lines filed under a model's filter (a Tracer 9 or an XSR 900 under OLX's "MT-09") are ruled out for every model, also those added in the app, and a stored ad now follows the seller's edits (mileage, year, title, description, place) on every import (N.53).*

*The app's shared listings, searches, alerts and favourites follow the
session's account identity themselves (`AccountScopedCubit`, roadmap N.20),
not the auth screens. Account changes clear their caches before reloading,
even offline; late loads, writes and failed optimistic rollbacks cannot
restore the previous account's private state. Filters and sort survive,
and anonymous startup keeps its public prefetch.*

*The app's `intl` constraint accepts the Flutter SDK's pinned 0.20.2
alongside compatible newer patch releases, keeping dependency resolution
working on Flutter 3.44 / Dart 3.12 (roadmap N.21).*

*Portuguese (Portugal) and English are bundled throughout the interface,
including dynamic explanations, forms, errors and summary rendering
(roadmap N.24). Mais › "Idioma" / More › "Language" changes the current
screen without resetting navigation. Portuguese is the default; accounts
persist their own choice in owner-only `account_languages`, visitors keep
a device choice, and stale account operations cannot replace the current
language. Notifications and weekly-summary pushes follow each recipient,
including mixed-language admin notices. Stored summary data stays neutral;
failed preference reads never masquerade as an unset preference or mark
pending alerts handled. A cached code the build doesn't know reads as
no choice, so it can't stop the app from starting (roadmap N.25). Original seller content, names/notes, model/place
names and technical diagnostics remain unchanged. Typed ARB resources (named by
purpose, placeholders by what they hold, counts as ICU plurals: roadmap N.30),
regional formatting and a pure-Dart notification catalog need no translation
service or runtime AI.*

*The collector remains pure Dart: `html` selects Standvirtual's JSON script
and decodes HTML description fragments without hand-maintained entity
tables. Formatting and dealer-boilerplate removal are preserved; invisible
comments/scripts/styles are excluded. `clock` and `fake_async` cover exact
fetch timing and expiry boundaries without real delays, alongside the
local-HTTP tests. No fetching or privacy rules change. The app also has an
offline Chrome smoke (`make app-smoke`, SDK `integration_test`) using its
real router and in-memory repositories: saved filters, listing navigation,
alert read state and browser back. CI runs it separately from the unit
tests; it does not cover Supabase authentication or native pushes. The app's
and the collector's unit tests each run in parallel CI jobs, as many as they need (about 40 s
each, from each file's time in the last run), split by file, with the
coverage floors taken over all of them (N.48).*

*Collector safety follow-up: repeated Standvirtual pages never count as
complete removal input, engine-size rejections stay unmatched, and malformed
numeric entities outside the JSON script do not damage extraction. Blocks
take effect from HTTP headers; timed-out requests are cancelled. Partial
imports and enrichment preserve valid data but report read/transport
failures instead of success; missing individual ads remain skips. Fetching
rules are unchanged, and the unused direct `args` dependency is removed.*

## 9. Listing Data Model ✅

All fields exist. ➕ Added: `initial_price`, `price_before_drop`, `duplicate_of`/`duplicate_score`, `score_breakdown`, `excellent_since`, `registrations`, `service_book`, `origin`, `warranty_until`, `dealer_warranty_months`, `published_at`, `details_checked_at`, `search_key`.

## 10. Listing Status ✅

`active`, `price_changed`, `removed` used; `sold` exists but can't be told apart from a withdrawal, so departures count as "left the market". Last check vs last confirmed sighting are tracked separately, and removal needs the listing's search to be read in full.

## 11. Price History ✅

Initial price, current price, every change with date, percentage, and time online are tracked and shown; the listing page charts the price over real time, with the site's earlier price when it reported one.

## 12. Deal Score ✅

| Factor | Weight | Status |
|---|---:|---|
| Price vs market | 35% | ✅ fair value adjusted for age and mileage (per-model rates, comparables within 3 years when enough), from 3 comparables; without it the score is at most 70 (15.18); the yearly rate fitted given the mileage rate used, so age isn't counted twice (15.33); a nearly new bike (2 years or less, at most half the normal km) takes the better of that and its price against a new one (N.51); a bike not yet legalised is judged against the estimate less what legalising costs (N.52); the comparables brought to the bike's version (N.136); the likely sales' last prices weigh up to half (N.139) |
| Year / mileage | 20% | ✅ both counted in days (15.18, 15.33: nothing jumps on 1 January) |
| Version / equipment | 15% | 🔄 a bonus instead (15.18): +1 point per extra worth money named in the ad (quickshifter, exhaust, luggage, heated grips, suspension, cruise control, steering damper, new tyres, E-Clutch since N.135), at most +3 (15.21; as a weighted slice it lowered good scores, at +2 each up to +10 five small extras outweighed a year newer); the version itself is not a slice, but since N.136 a bike is priced against its own version: each model's learnt price difference for the E-Clutch and the A2-limited version (from 5 ads of each) brings the comparables to the bike's version; every extra is still read and shown, makers' names included (N.50) |
| Seller / confidence | 10% | ✅ dealers with 5+ bikes, from their ads' warning signs (15.7); private sellers and small dealers skip the slice |
| Market / listing behaviour | 10% | ➖ left out on purpose (roadmap 4.7, 2026-10-28): a long time on sale, drops and relists already set the price to offer and "Pressa do vendedor", and relists are a risk reason; as a slice it would score a fresh ad below the same bike at the same price listed for months. Shown in "Mercado deste modelo" (time to sale, drops, trends) |
| Risk indicators | 10% | ✅ |

Labels (Excelente / Muito bom / Interessante / Normal / Fraco) ✅. Weights are parameters of one SQL function ✅. *All live listings are scored again after each collection in one call (about 3 s for 1 500 listings since N.22: the description's signals are worked out once per text, not every run).*

➕ Favourite colours (15.23): each account picks its colours per model (blue MT-07, red CBR650R); a listing in one is marked and explained as a plus, can be filtered ("Só nas suas cores", with the cheapest sort: the best price in that colour) and alerted on by saved searches ("Novo anúncio na sua cor"), but never scored (an older bike or one with more km must not win on colour).

➕ ✅ A2 licence filter (N.63): Ofertas and saved searches can ask for bikes ready for an A2 licence (35 kW or less by the model's power, or an ad that says it is the A2 version) or also those that can be limited to it (up to 70 kW). Never a score.

➕ ✅ The bike's own points in the viewing checklist (N.64): "Nesta mota" adds the valve check near the model's interval, the original tyre sizes, a sports bike's fairings, and the papers or the odometer when the ad's risk reasons call for them; repairs come off the offer, papers block.

➕ ✅ The model's known weak points in the viewing checklist (N.214): a last section, "Pontos fracos deste modelo", for the models a reputable source names faults for (MT-07, Tracer 700, R7, R1, R3, CB650R, CBR650R, CB125R, CBR600RR: corrosion, steering bearings, starter switch, the 2015 R1's second gear and others, by model year), each hint saying how to check it and where it comes from; noted, never blocking the offer. None for a model without a sourced point.

➕ ✅ The EU recalls in one line (N.215): the ad's page, "A minha mota" and Mercado show their count ("2 recolhas na UE podem abranger esta mota", with what to ask the dealer), and a tap opens the list in a sheet, instead of a card of long tiles.

➕ ✅ Messages to the seller written by Gemini (N.225): on Negociar, "Escrever mensagem com IA" writes any of the plan's messages (each offer, the reply to the seller's counter-offer, walking away, the dealer's) from the ad's details and the visit's problems, in Portuguese, English, Spanish, French, German or Italian, only when pressed; kept per ad, 30 a day per account; the fixed message stays when Gemini can't answer. The app's only AI; it never feeds a score.

➕ ✅ A mileage typed in thousands (N.235): an ad saying "22 km" whose description says "22.000 km" takes the description's mileage (marked as read there), so it is no longer compared with near-new bikes.

➕ ✅ The app's own error log (N.234): errors the app didn't handle reach the admins, in "Estado da recolha" ("Erros da app", one row per kind with how often, the device and the page, the whole error to copy) and in a daily notification when new ones appear; no outside service, no account kept.

➕ ✅ "Did you buy it?" after a visit (N.233): when a favourite you visited comes off the market, a notification asks whether you bought it and opens the form to keep it in "A minha mota", filled in.

➕ ✅ The weekly checks on the admins' devices (N.232): when the score check or the spelling check finds something to look at, the admins get a notification saying what.

➕ ✅ Unrecognised titles (N.231): admins see the commonest ad titles no model recognised, with the model each looks like, and add one as that model's other name in a tap.

➕ ✅ Reminders for your bike (N.230): a notification when a service, the tyres, the chain, the brake fluid or the valves come due on a bike you own, and before the deadline to register it in your name; Monday's summary lists the maintenance to book.

➕ ✅ Your own km a year in the costs (N.229): once your odometer readings give your own pace, the cost of owning a bike and the model comparison use it instead of the km a year you typed, which stays for when there is none.

➕ ✅ A search for the next one (N.228): when a favourite's ad is gone for good, the app saves the search for a bike like it by itself (same model, a year either side, a little dearer and more km), for 60 days unless you edit it, so the trail isn't lost when the favourite leaves the list.

➕ ✅ Every photo of each ad (N.227): after the first 3 photos of each new ad, the photo step spends its time left showing every photo (up to 30) of the ads already seen to the image model, newest first, so damage further down an ad's photos is found without asking.

➕ ✅ Every sheet the standard one (N.226): all bottom sheets have scrolling content with their buttons pinned and clear of the iPhone's home bar, so nothing is cut off; "Mensagem para o vendedor" can also be written by Gemini ("Escrever com IA": a first message, or the opening offer's).

➕ ✅ Negociar with fewer cards (N.216): the tools around the offer (wait or buy now, the trip, the message to the seller, instalments, "Comprou esta mota?") are one card, "Preparar a compra", a line each that opens it in a sheet; the tab is four cards instead of eight.

➕ ✅ Avaliação with fewer cards (N.217): the EU recalls, what the photos may show and the dealer are one card, "Mais a verificar", a line each ("Motos Lda: 2 sinais de alerta") that opens a sheet or the dealer's page.

➕ ✅ Mercado with fewer cards (N.218): "Este preço" compares the asking price with the live ads, a new bike and its own history in one card; the recalls of other years and the import calculator are lines of "Mais a explorar" that open sheets; four cards instead of six.
➕ ✅ "Vender a minha mota" with fewer cards (N.219): the price, "Antes de anunciar" and "Quando anunciar" stay; the checklists, the texts to copy and "Trocar por outra" are lines of "Preparar a venda" that open sheets.
➕ ✅ A maintenance guide with fewer cards (N.220): "Antes de começar" (when, what it needs, the warning), the bike's figures with the E-Clutch notes, the video, the steps and "Mais ajuda" (the YouTube search and the shops as lines); five cards at most instead of nine.
➕ ✅ A tidier bike card in "A minha mota" (N.221): the figures stay on the card; the maintenance page, the guides, the manual's figures, the recalls, the value month by month and the sale are a line each at its end, the lists in sheets.

➕ ✅ Visit planning with a reminder (N.65): a favourite's visit day and time, set from "Para a visita" and shown in Favoritos; the day before (the first collection within 24 h, outside quiet hours) a notification names the bike and points to the checklist, or warns that the ad is gone.

➕ ✅ The viewing checklist without a connection (N.66): marks made without signal stay on the device and are sent once there is a connection; Favoritos shows the last copy kept on the device when it can't load, and each favourite opens its checklist from there.

➕ ✅ A price chart that reads at a glance (N.129): round prices and dates on its axes, each stretch coloured by its move, today's price labelled, a tap shows any price with its date and change.
➕ ✅ The price history's three tiles of one height (N.130).
➕ ✅ The tab bar's labels on screen at every launch of the iPhone's home-screen app: the page measured again when iOS settles its height (N.131).
➕ ✅ A tap on the price chart shows its whole bubble and leaves the page painted (N.132).
➕ ✅ The ad's thumbnails centred under the photo when they all fit (N.133).
➕ ✅ Honda's E-Clutch read from the ad: a green chip on the card, a point like the quickshifter, and a choice in the equipment filter; the first message asks every seller for the VIN, to check the history at a dealer (N.135).
➕ ✅ Each bike priced against its own version: the fair value learns per model what the E-Clutch and the A2-limited version are worth (statistics over the model's ads, from 5 of each) and brings the comparables to the bike's version; "Cálculo da pontuação" says so (N.136).
➕ ✅ The likely sales in the fair value: the last price of the model's bikes that left in the last 90 days and likely sold weighs up to half of the estimate (from 5 of them), beside the median of the ads for sale, which lean dear; "Cálculo da pontuação" shows both (N.139).
➕ ✅ Misspelt rule words found every week: every ad of the last 30 days read for words a letter or two off one the description rules depend on ("e cluch" for E-Clutch) which the rules read differently once corrected, in a report on the run's page, no AI (N.137).
➕ ✅ How fast good deals go, measured every week: per Deal Score band, how long after going up the collection finds an ad (also at night), how long the likely sales stay up and how many go within a day, how many one run sees, and when the first alert comes; flagged when the best ones go faster than the collection, which would mean collecting more often (Rafael's decision, N.138).
➕ ✅ The fair value's comparables worked out by one function, used by the listings' scores, the value of a bike of one's own and the exit prices: a change to the rules is made once (N.142).
➕ ✅ The EU recalls downloaded by the collector at the end of each run, no longer by the database itself, whose few connections are kept for the app and the collection (N.143).
➕ ✅ The admins told when the database's growth will reach 400 MB (the pruning) or 500 MB (the free plan's end) within 60 days, from its size kept every day (N.144).
➕ ✅ The valuation page (a bike's value, buying abroad, checking an ad) split into its form, its result and the form's parts, so each use can change without the others (N.145).
➕ ✅ The working notes for Claude cut to the rules (325 lines from 1 859), with what each part does in `docs/architecture/`, one page per part (N.146).
➕ ✅ Claude Code refuses to change a migration already on main, or to write secrets, the fetch state or saved pages, at the edit rather than in CI; `/new-migration` walks a database change through the project's rules and checks (N.147).
➕ ✅ Dart files formatted as Claude Code edits them, in the packages whose dependencies are resolved, so the format check no longer fails on its work (N.148).
➕ ✅ A reviewer that checks a change against the project's own rules the tests can't (fetching limits, privacy, migrations, conventions, the docs of the same PR) before a PR goes up (N.149).
➕ ✅ CLAUDE.md says when Claude uses each hook, skill and agent: the migration skill on every database change, the rules reviewer before every PR, the plugins' reviews where they fit (N.150).
➕ ✅ The end of every step done the same way: the checks its files need, the docs of the same PR, the rules review, then the PR (N.151).
➕ ✅ Claude Code's workflows on for this repository, so the Claude Security scan can run when Rafael asks (N.152).
➕ ✅ The security scan's 8 findings fixed: no phone numbers in unmatched ads' names, workflow starts always counted, limits on what one account writes (saved searches, favourites, devices, ad checks), invites that can't test emails, and a shared list that asks before showing your email (N.153).
➕ ✅ A followed model can be corrected (engine size, other names) or removed from the list while no other account follows it (N.154).
➕ ✅ OLX ads filed by the seller under the wrong model or the family are found by the model's name, for every followed model (N.155).
➕ ✅ Power and torque found for models whose API entry under the plain name lacks them, from the entry named with the engine size (N.156).
➕ ✅ An ad that says its offer is limited to the stock (or an edition, units, time) is no longer taken for an A2 version (N.157).
➕ ✅ A bike of 35 kW or less (or 350 cc, power unknown) is never taken for an A2 version, whatever its ad says (N.158).
➕ ✅ An account that follows no model sees every collected model in Ofertas instead of an empty list (N.159).
➕ ✅ An OLX ad of another bike filed under a model by its seller ("XRS 125" under MT-07) is no longer counted as that model (N.161).
➕ ✅ A misspelt line name in the title ("Tracrer 7" filed under MT-07) is read as that line, so the ad is a Tracer 7, not an MT-07 (N.169).
➕ ✅ The account's e-mail in Mais stays on one line, lined up with the other settings (N.160).
➕ ✅ Each maintenance guide of "A minha mota" shows a YouTube video chosen each week for the bike's model, by rules, and plays it inside the app (N.164); Shorts and videos about a fault, a price or a restriction are left out, how-tos first (N.165); with a video, it comes before the steps, its whole still plays it and its length is on it (N.166); every way into a bike's guides keeps the bike, so its video shows (N.167).
➕ ✅ "A minha mota" shows each bike's own figures from its official owner's manual (oil, spark plug, tyre pressures, chain slack, coolant, brake fluid, battery), in its guides too, with a link to the maker's manual (N.163).
➕ ✅ In the web app on the iPhone, the back swipe moves back once, with Safari's animation only; the in-app back arrows keep the app's (N.172); pages still slide in as on the iPhone (N.173), and the list stays still once the swipe ends (N.174).
➕ ✅ The ad's page has no generic title ("O anúncio" read as "0 anúncio"), its top bar names the bike and the bottom bar keeps the price, where it sits against the market and the site's button, without repeating each other, compares through a labelled "Comparar" button, leaves out facts the ad doesn't give instead of dashes, and places read "Queluz e Belas", not "Queluz E Belas" (N.175).
➕ ✅ An empty Ofertas hides Filtros and the sort, says why it is empty and what to tap ("Escolher modelos"), and when the next collection runs (N.176).
➕ ✅ A minha mota shows the next service and valve check as bars of their intervals, amber when close and red when due, with "Como fazer" under each (N.177).
➕ ✅ Mais is calmer: no eyebrow over "A sua garagem", and its group names in sentence case (N.178).
➕ ✅ On a phone the ad's photo runs edge to edge under a bar that collapses over it, its buttons light on a top shade, solid again past the photo (N.179).
➕ ✅ Counts read "40+ anúncios", labels are in sentence case (capitals only for a page's eyebrow and tags), empty Alertas and Favoritos say what to do, and Comparar keeps the bikes' names pinned (N.180).
➕ ✅ Pesquisas names itself once, in its bar, and opens on one line about what it does (N.181).
➕ ✅ No page has a caps eyebrow any more; a page names itself once, in its bar or its heading (N.182).
➕ ✅ Modelos acompanhados is shorter: one sentence, a "Como funciona" expander, one line per model; the sites are on the model's sheet (N.183).
➕ ✅ The weekly summary's deals and drops show the Deal Score badge and the price, the old one struck through (N.184).
➕ ✅ Each model's market card leads with the typical asking price, large, the middle half and range under it and the trend chart beside it (N.185).
➕ ✅ The iPhone shortcut's page opens with three numbered steps of use and a short note on what it reads and never reads (N.186; the shortcut was removed in N.224).
➕ ✅ "Mercado por modelo" says what its prices are before the cards and where recalls come from once, at the end; the weekly summary's footnote is plainer (N.187).
➕ ✅ "Quanto vale a minha mota", "Avaliar um anúncio" and "Comprar no estrangeiro" fold the form into one line after "Calcular" and scroll to the value (N.188).
➕ ✅ The comparison shows the Deal Score badges, the risk as a level, and names once the rows no ad has a value for (N.189).
➕ ✅ The dealer's page lists the ads that already left as compact rows (photo, last price, days on sale) under one closed heading (N.190).
➕ ✅ A shared list is titled "Lista partilhada" with the owner's email under the bar, and leaving it is in its menu behind a confirmation (N.191).
➕ ✅ Accepting a shared list asks a short question with the email consequence under it; an alert's drop or rise shows its share after the prices in green or red; an empty dealer page offers "Ver ofertas" (N.192).
➕ ✅ What is used, without trackers: each account's screens and tools counted per day as numbers only, and admins' "Utilização" page with accounts, active accounts, visitors, sessions per day and each feature's uses (16.6, N.193).
➕ ✅ The first minute: a new visitor answers licence, budget and district and sees the best deals at once, from the ads already collected (N.194).
➕ ✅ "Avaliar um anúncio" is in Ofertas' top bar, a checked ad opens with its report ready to send, and a visitor who came by a shared ad is offered to check another (N.195).
➕ ✅ "Utilização" shows each feature's total uses, its accounts and the average per account (N.196).
➕ ✅ "Quão certas são as estimativas", for everyone: each month, how far the last asking prices of likely sales sat from our estimates, with the figure's limits (N.197).
➕ ✅ "Vender a minha mota" from each owned bike: the price to ask and the least to accept, the best month to advertise, photo and paper checklists, the ad's text to paste and what the bike's value buys with a little more (N.198); the ad lists the jobs logged, the whole service log is a text to send a buyer, and the costly jobs due soon are flagged before advertising (N.210).
➕ ✅ "Depois da compra" in A minha mota for the first 90 days: 7 points to tick for the handover day and the weeks after (insurance before riding home, the registration request and a note of the sale signed by both, papers and keys, the registration within 60 days with its date, in red from a week before, the IUC, a first service), kept with the account (N.213).
➕ ✅ "Vale a viagem?" on a far bike's Negociar: the trip there and back by car (road km, hours, petrol and tolls) against what the bike saves on the market, a verdict (worth it, only if as described, not worth it; never better than "only if as described" on a risky ad), the ride home on the bike and, on a risky ad, a call before going (N.212).
➕ ✅ Questions, forms and confirmations open as bottom sheets with the buttons within the thumb's reach, not dialogs (N.199), all ending at one common height (N.200).
➕ ✅ An ad opened again shows at once while it refreshes, and Ofertas opens with the last list saved on the device, dated, when the database is slow or out of reach (N.201).
➕ ✅ Each maintenance guide says where to buy what it needs, the most trusted first: the brand's dealer, then Louis, Motea, Motocard (N.204) and SportsBikeShop, Motardinn last for price (N.202).
➕ ✅ Every change to how the app looks is planned with the frontend-design skill first, and the pre-PR checks catch one that wasn't (N.203).
➕ ✅ Motocard joins the guides' shops, after Motea: Rafael has bought there without trouble and it has stores in Portugal (N.204).
➕ ✅ Each shop in a guide opens its own search for that guide's part, such as brake pads for the brakes, not its home page; Motocard keeps its home page, since its app shows a search link as a missing page (N.205).
➕ ✅ The km of a bike of one's own follow the odometer: "Atualizar km" keeps today's reading, the km carry on at the owner's own pace, the maintenance bars and the value follow them, and the monthly notification asks for new km once a month (N.206; Honda's Mapit has no public API).
➕ ✅ A minha mota keeps a service log: "Registar" under each job (the day, km, cost, workshop, note), each bar counting from its last log, and the jobs that fall due by time (the yearly service, brake fluid every 2 years, tyres at 5 years) shown even to someone who rides little; the card keeps the two most urgent and "Manutenção e histórico" holds every bar and the log (N.208).
➕ ✅ Each account turns each kind of notification on or off for all its devices (every alert type, the weekly summary, the bike's value, recalls, visit reminders, the admins' notices); alerts turned off still show in Alertas (N.207).
➕ ✅ The bike's model is found by typing it in a search box, and a model picked from the sites' lists can be given its exact name ("CB650R" for the site's "CB" + 650) (N.171).
➕ ✅ A bike of one's own is picked from the whole catalog, followed or not, and editing it can change its model, which starts its monthly values again (N.170).
➕ ✅ A bike of one's own can have Honda's E-Clutch (the CB650R and CBR650R from 2024 on, every later year): a switch in the purchase form, on when the bike comes from an ad that names it; its value adds the model's E-Clutch premium, and its care sheet and guides follow the E-Clutch manual (clutch play with the ignition off, tyres, sprockets, pulling away in first) (N.168).
➕ ✅ "A minha mota" has maintenance guides (chain, oil, tyres, brakes, coolant, battery, air filter, service, valves) with steps in both languages and a YouTube search for videos of the job on the bike (N.162).
➕ ✅ The app's copies of the database's rules are checked against it (N.141): collection hours, equipment and colour codes, ISV bands, the placeholder price, the normal yearly mileage and the photo hints; a test fails as soon as one side changes alone.
➕ ✅ A fairer dealer score and cheaper reads (N.134): placeholder prices no longer count as sharp changes, relists count half, a small dealer is weighed against the others, a typo's mileage put right is no warning, and the dealer figures and the sites' model lists cost a fraction.
➕ ✅ A clearer price history (N.128): the first, lowest and change at a glance, placeholder prices left out of the chart, each change against the previous real price, and every query's order stated.
➕ ✅ The ad's report as a PDF (N.127): laid out as the ad's page, with the app's fonts and colours, to the phone's share sheet (or downloaded), the text kept as a second choice.
➕ ✅ The whole Deal Score calculation on the ad (N.126): each part's score, weight and points, why a part doesn't count, the weighted average, the equipment bonus, any cap and the score.

➕ ✅ Price rises alert (N.125): a favourite, or an ad a saved search already alerted about, whose price goes up 1 % or more sends a notification with the old and new price, and shows in Alertas under "Subidas".

➕ ✅ Gone favourites leave the list (N.124): a favourite whose ad was removed goes by itself a day after the ad was last seen, after its removal alert; the day keeps a bike a run missed.

➕ ✅ What changed since a favourite was last opened (N.97): under each favourite and on its page, a drop or rise, gone or back on the market, the mileage edited and a renewal on the site, until the ad is opened again.

➕ ✅ After the purchase (N.67): "Comprei esta" on the ad keeps the bike in "A minha mota", with its value today against what was paid and the next service and valve check by its estimated km; once a month its value is kept and pushed with the change since the month before (N.80), and the card lists the last 6 months. Any brand and model, followed or not (N.120: "Outra marca ou modelo…"; owning it collects nothing, N.121: its value only from ads already stored or when asked).
➕ ✅ Good deals that went fast (N.68): the ad's market card says how long the model's good deals (Deal Score 80+) that likely sold in the last 90 days stayed on sale, against its other sales, and lists the three quickest to go, each opening its ad. Never a score.
➕ ✅ A dealer's page (N.72): "O stand" on a dealer's ad opens every ad of that dealer we have seen on both sites, those for sale first and then the gone ones, under its figures, so a dealer that keeps relisting is easy to see.
➕ ✅ The visit in the calendar (N.73): "Adicionar ao calendário" beside a planned visit; the Android app opens the calendar app's new event filled in (the person saves it; no permission), the browser downloads an .ics (an hour at the ad's place, the price, the app's and the seller's links, an alarm an hour before).
➕ ✅ The model's specifications (N.75): "Ficha técnica" on the ad (power, torque, weight, seat height, tank, consumption and range on a full tank, the makers' figures in the catalog), in the comparison, and "Cabe-me?": the seat height against the account's height.
➕ ✅ The catalog's figures from API Ninjas (N.76): a weekly step fills the figures a model lacks (a model added from the app included) from API Ninjas' motorcycles API and lists where it disagrees with the typed ones.
➕ ✅ Fuel in the cost of ownership (N.74): the maker's consumption per model (an estimate by engine size otherwise) at DGEG's national average price of petrol 95, read by the database once a day from DGEG's public API.
➕ ✅ What paying in instalments costs (N.69): on the ad's Negociar tab, a deposit, a term and the quote's TAEG give the instalment, the total paid and the interest, and the same loan at the most to pay of "Quanto oferecer". App only, nothing saved.

## 13. Explainable Score ✅

*Each score lists: % and € versus the estimated value for that age and mileage, the estimated value itself, mileage, model year, risk signals, and reassuring facts (first owner, service book, factory warranty).*

## 14. Risk Score ✅

- ✅ Price significantly below market.
- ✅ Suspicious mileage. *Under 100 km on a bike three or more years old (a placeholder), or more than 25 000 km a year.*
- ➕ ✅ The text contradicts the ad (15.6). *The year, mileage, origin or service book written in the description against the ad's fields; only clear cases (two or more years apart, more km in the text, "importada" on a national ad, "sem livro" with a service book).*
- ✅ Inconsistent description. *Accident, repair and scratch wording, and the text contradicting the ad's fields (15.6, above).*
- ✅ Missing information.
- ✅ Possible accident. *Accident, fall and knock wording (15.24: "teve um toque", "caiu", "foi ao chão"), with denials left out; repairs and missing or broken parts (`needs_repair`, 20) and scratches (`cosmetic_damage`, 5) too. An accident or repair in the text: the price is judged against the estimate less a repair allowance (15.34: accident 15 %, repair 10 %, both 20 %) and the Deal Score is at most 79.*
- ➖ Duplicate listing. *Left out on purpose: a duplicate is the same bike, detected across sources too (text, photos) and merged into the earlier ad, which alone is scored; what is suspicious about a repeat, the same bike put up again, is the relist risk reason (15.5).*
- ✅ Suspicious seller behaviour. *Relisted ads are detected (the same bike taken down and listed again), shown with the first date on sale and the earlier price, and count as risk (15.5): 5 points, 10 when relisted twice or on sale for over 90 days counting the earlier ads. Each dealer's figures (relisted, sharp price changes, missing mileage, repeated ads, price drops) are shown on its listings (15.7) and score the Deal Score's seller slice. Photo fingerprints (P.1, no AI) find the same photos across ads: a duplicate or relist whatever the text, and a risk reason when an earlier ad of another model or a dealer's has them. A free local image model (P.2, CLIP) points out photos that may show a crash, a fall, scratches, broken or missing parts or rust: "O que as fotos podem mostrar" on the listing page, hints only, never a score. Admins' marks on those photos ("Problema" / "Bem", P.3) train a small classifier in plain Dart on the model's stored embeddings, which adds "Parecida com fotos marcadas como problema". Admins see how the hints do against their marks in "Estado da recolha" ("Pistas nas fotos", N.222), and better phrases (naked bikes and close-ups no longer read as missing parts or rust) were applied to the stored photos without reading them again. Any account can ask for every photo of an ad to be examined, not only the first 3 ("Examinar todas as fotos", P.4; 5 a day): the request starts the photo step at once and the account is told on its devices when it is done (P.7). The photo step warns on the run's page when it fails (P.6).*
- ✅ Unclear ownership/history. *3+ owners, no service book, imported.*
- ➕ ✅ The seller edits the ad in their favour (N.62). *Fewer km (1 000 or more under the highest the ad's own field showed: 15 points) or a newer year than first shown (10), kept from the moment the ad is found; the page names the earlier value ("de 31 000 km para 13 000 km") and the card warns "Km baixados" / "Ano alterado". More km or an older year is a correction against the seller and counts nothing.*
- ➕ ✅ Not yet legalised in Portugal (N.52). *"Por legalizar", "proceder à legalização" or a foreign registration not said to be legalised: 15 points (20 from outside the EU), in place of imported; the price is judged against the estimate less what legalising costs (ISV, fees; duty and VAT from outside the EU, VAT on a nearly new bike from the EU) and the Deal Score is at most 79.*
- ➕ ✅ A2 version (15.22). *An A2 (35 kW) bike still held back (15 points: the full power needs the kit off and the papers changed) or unlocked (10: check the papers show the full power); read from the variant (Standvirtual's version, OLX's title, shown above the description since N.122) and description as whole words, ads that only say it can be held back count nothing. Also an argument in "Quanto oferecer".*
- ➕ ✅ Signs of a scam (N.211). *A private seller's text asking for a deposit or payment before the viewing (15 points), saying they are abroad or will send the bike by courier (15), or moving the contact to e-mail, WhatsApp or Telegram (10); denials and honest reasons to sell ("vendo por ir trabalhar no estrangeiro") don't count, and dealers get no points. Each line says what to do; the card shows "Possível burla" first; the viewing checklist ends with "Antes de pagar" (nothing paid before seeing, the seller's ID against the papers, pay at the registration) and, on such an ad, "Sinais de burla neste anúncio"; a problem marked on any of them stops the offer, as the papers do.*
- ✅ Excessively edited or reused images. *Reused ✅: photo fingerprints (P.1) find the same photos in an earlier ad of another model or a dealer's (`photos_reused`, 10), and an ad whose every photo is in 5 or more other ads of 3 or more other bikes shows nothing of its own bike (`stock_photos`, 10, N.78: catalogue photos or other bikes'; not for a dealer's new bike, where press photos are normal); the card warns "Só fotos de catálogo". Edited ➖: the photo CDN strips the files' metadata (the editing software's name), and telling a retouched photo apart without it needs an image model trained for that; the damage hints (P.2) and the admins' marks (P.3) already look at what the photos show.*

➕ Reassuring facts lower risk: first owner (the ad's field, or the text when the field is empty: "primeiro / único dono", "1ª mão", "first owner"), service book, factory warranty.

## 15. Saved Searches ✅

All criteria (➕ plus minimum Deal Score and maximum Risk Score) and all four notification preferences, with configured alert types and "N anúncios encontrados" shown on each card. Tap the card to apply it; edit and delete are in its options menu, or swipe right to edit and left to confirm deletion (15.32). Created from Ofertas (current filters) or from Pesquisas ("Nova pesquisa"; its own tab again since F.12).

## 16. Alerts ✅

All four types, each at most once per event, only for events after the search was created. ➕ Favourites alert their owner about price drops and removal without a saved search (once per event, also when a search covers the listing). ➕ "Chegou ao seu preço": a favourite's target price reached (15.19). Delivered to each account's devices (Web Push / FCM). In the app: grouped by day, unread count on the Alertas tab. ➕ Swipe left to confirm deletion or right to edit the originating saved search, also available in the options menu (15.32); no edit action without a source search. Dismissed alerts leave the list and unread badge, and pending delivery is marked handled, while their history remains to prevent repeated events. A dismissed alert brings no later "removed" or "back on the market" alert for its listing (roadmap N.26). ➕ Chips for one kind (new, price drops, excellent, removed), "Eliminar os lidos" for every read alert at once, and 40 alerts at a time with more on scroll, the unread count still covering all of them (F.6).

## 17. Dashboard ✅

✅ Best deals sorted by Deal Score (or newest, cheapest, most expensive); only tracked models; filters for model (➕ several at once, also in saved searches, 15.28), price (➕ from and to, F.11), mileage, year (➕ from and to, F.11), district (➕ picked from the list since F.11, the free text matched "Porto de Mós" for "Porto"), seller type, Deal Score, Risk Score, active only, shown as removable chips; filters already saved show "Pesquisa guardada" instead of a second save (15.30). ➕ Distance from the owner's home on every listing, a maximum-distance filter (also for saved searches) and a nearest-first sort (15.11); without a home both ask for it first (F.2). ➕ Placeholder prices (under 300 €, "consultar") read "Preço por consultar", sort after every real price and never match a maximum price (F.2). ➕ Equipment filter (quickshifter, exhaust, luggage, heated grips, protection, new tyres and, since 15.15, short plate holder, screen, levers, mirrors, phone mount, alarm, steering damper, centre stand, cruise control, suspension, LED indicators, passenger grab handles, original parts included; Honda's E-Clutch since N.135), also for saved searches (15.13). ➕ Collection status (last run, duration, what it found, requests, next run; a warning card when a run failed or was blocked) in Mais. ➕ Favourites: a star on cards of starred listings; "Favoritos" lists them with the owner's notes (a tab since F.9; Pesquisas its own tab too since F.12).

*13.7: visible filter, sort, save and comparison actions; removable wrapping filter chips; explicit loaded-result counts while another page remains; pull to refresh. Photo-led cards show the source and a labelled Deal Score; up to three columns on desktop, natural heights on phones or with enlarged text.*

*15.32: loaded-result counts and "Compare até 3 anúncios" align on their text baseline, still wrapping on narrow screens and with enlarged text.*

*F.3: a compact Ofertas header: the intro only on an empty list; Filtros, the sort and the count on one row (two buttons fit a 360 px phone); "Guardar pesquisa" with the filter chips, only once there is a criterion; the "Compare até 3 anúncios" hint dropped (the card's "Comparar" says it, and a fourth pick says the limit). The first ad now starts in a phone's top quarter.*

*F.7: back in the app after 30 minutes or more, Ofertas counts the ads found since ("3 anúncios novos", a tap shows them), and the cards say where the price sits against the estimated value ("8 % abaixo do mercado"), on by default.*

*UI.1: the card after the Stitch design: the Deal Score and its band beside the name, year and km on one line, the price and market position on one row in a light box, serious risk reasons (not legalised, accident, repair, reused photos, contradictions, A2) as red chips; then (2026-11-07) Stitch's details for the chosen facts: source and age tags and a favourite star on the photo, the band inside the score tile, the estimated value under the price, facts as chips, "Comparar" check box; later the footer lost "Ver análise" (the card opens the ad) and the price box says "Mediana nacional (<ano>, <km>)", the bike's own year and mileage, since the median is adjusted to both.*

*UI.2: the ad's page after the Stitch design: site and age tags and thumbnails on the photo; one summary box with the asking price, year / km / engine-size chips, the seller and place, the position against the national median in % and euros with how many ads it came from, and Deal / Risk Score tiles; the fixed bar shows the price, the Deal Score and the bike, sharing sits in the title bar.*

*UI.3: Pesquisas after the Stitch design: each search a card with its number, name and ads found, its alerts in a tinted box that opens the editor, every criterion as a labelled chip (ranges in one, the minimum Deal Score in green), when it was made and "Ver resultados"; "Nova pesquisa" in the title bar instead of a floating button.*

*UI.4: Alertas after the Stitch design: each alert a card with the ad's photo, site and unread dot, the kind of alert as a coloured tag with the size of a drop, the time, the bike with its place, mileage and engine size, the prices (the earlier struck out) and the Deal Score; a removed ad greyed out; the unread count as a badge.*

*UI.5: Quanto vale a minha mota after the Stitch design: the editorial heading and the form in a card; the answer as three tiles (price to ask, market value, trade-in), a bar of where most ads sit with the value marked, the exit price in a tinted box, and how the value was reached with each condition answer in euros.*
*UI.6: Mais after the Stitch design: the collection's state first, each line's icon in a rounded tinted square (the bike's value in the primary colour) and the section names as small capitals.*

➕ Card details per account ✅ (15.31): Mais › "Cartões dos anúncios" (also in Ofertas' toolbar until F.3) selects the details shown in Ofertas and Favoritos, saved to the account across devices. The current layout is the default; additional choices cover Risk Score, seller type, colour, owners / first owner, service book, origin, factory and seller warranties, stand name, status, and publication, renewal and first-found dates. A first-owner statement can come from the existing ad-text signal when no owner count is known; publication, renewal and discovery stay distinct, and missing facts are omitted. Photo, model, price, removal notices and actions stay visible. Cancel and reset-to-defaults are available; anonymous visitors retain the default layout.

## 18. Listing Detail Page ✅

✅ Photos (gallery, full screen; every photo of the ad, up to 30, 14.4h), price, year, mileage (read from the description when the ad's field is empty, 14.4i), location, seller, seller type, source, original link, Deal Score, Risk Score, explanation, estimated value, price history, first/last seen, status, new-motorcycle comparison. ➕ Owners, service book, origin, colour (marked when it is one of the person's favourites, 15.23), warranty, publication date, full description, market behaviour card (with depreciation, where the asking price sits among the model's live listings, and how much longer this ad is likely to stay up, from the model's ads at a similar price: 10.4), "also listed as" duplicates. *The Deal Score and its verdict sit beside the price; below, four parts picked at the top (Avaliação, Detalhes, Mercado, Negociar, 15.17; Detalhes second since 15.27) instead of one long list of cards; the button to the ad stays at the bottom of the screen.*

*13.7: photo and summary side by side on wide screens, stacked on phones; explicit fullscreen photo control; scrollable section tabs retaining opened content; fixed original-listing action with the price beside it on wide screens.*

*F.4: once the heading scrolls away the title bar names the bike, with its year and price; a share button beside "Ver no …" sends the app's link to the ad with the bike, its km, its price and the seller's ad (copied where there is no share sheet); an ad opened from a list keeps the part last read, any other way in (a notification, an alert, a shared link) opens on Avaliação; in Mercado, "E se a comprar no estrangeiro?" is one closed line until tapped.*

## 19. New Motorcycle Comparison ✅

Shown on the detail page and in "Modelos acompanhados". The new-bike price is the median of the model's live dealer ads for a new bike (this year or last, 100 km or less) once there are 3 (N.58), refreshed with every scoring, so every model, the newer ones included, gets one from the market; until then the price admins type in the app, with the date it was checked. A nearly new bike is also priced against it in the Deal Score (N.51); a model with neither hides the comparison.

## 20. Deduplication ✅

✅ Within and across sources: mileage, price, location, description, seller. Original links preserved. OLX copies of Standvirtual ads skipped when the original is stored, else kept as OLX ads (N.70).
✅ Images: photo fingerprints (P.1, no AI) make the same model and year with matching photos and close mileage a duplicate whatever the text, and a relist.

## 21. Data Quality ✅

✅ Collection runs and blocks are tracked. ✅ Requests used per run, run duration, next run and monthly usage shown in the app (since F.5 to admins in "Estado da recolha"; everyone else sees one line in Mais: when the last run was and the next is, tinted when it failed, was blocked or is old). ✅ Per site, in "Estado da recolha" since F.5: live listings, tracked/unmatched/duplicate shares, missing year, mileage and location, Standvirtual pages still to read, when listings were last seen on each site (warns after 24 h) and sudden price changes of 50 % or more in the last 30 days (view `source_data_quality`). ➖ Per-field confidence: left out on purpose; the facts come from the sites' own fields, and the guessed ones say so where they are shown (mileage read from the description: "(lido na descrição)"; a colour read from the text is only a plus, never a score). ✅ Each run's log says, per search, how many of the ads it read are a followed model (9.10c), so searches that spend requests on other bikes show up; unmatched ads are logged with their brand and model. ✅ Near the free plan's limit (400 of 500 MB), old gone listings of models nobody follows are deleted (9.10d).

➖ *Removed in N.223 (2026-12-09): its reports stopped leading to fixes; the rules are checked by the weekly score check (N.61) and spelling check (N.137), without AI.* Before: the description rules were checked every week against a free LLM (Gemini, N.55): a sample of the week's ads is read by both, and the disagreements (and unmatched titles of a followed model) are a report on the run's page for fixing the rules with tests; the LLM never feeds a score. The first run's misses are fixed (mileage formats, extras, "danos de queda", brakes needed, "PCX" titles).

✅ The collector survives a lost connection to the database (one more try, then only that site fails), and an OLX ad's photos follow the seller's edits (N.56). A run's status comes from a report the run writes, not from the wording of its log, and notifications go only to the browsers' own push services (N.57). Each step's time is kept with the run, and "Estado da recolha" shows where the time goes: each step's median over the last runs, slowest first (N.118).

✅ Gone ads are told apart (N.61): expired (private ads at 30 days), relisted, still on the other site, said "vendida" in the text, or likely sold. Only likely sales count for "Último preço pedido antes de sair", and every Monday a report on the run's page (no AI) compares the estimates and the Deal Score with them: where each model's sales sat against the estimate, and whether higher scores sold sooner. An ad only one run saw is no sale (N.92) and counts in no time on the market (N.93), and the bands count only ads found since last Deal Scores were kept (12 Nov).

## 22. Privacy 🟡

Private sellers' names and all phone numbers are never stored; saved pages and fetch state are no longer committed. The repo stays public (Rafael, 2026-10-21: the free pipeline is worth more); old saved pages with phone numbers remain in its git history. The API roles may write only where the app does, and the site sends security headers (roadmap S.1); anonymous users idle for 30 days are deleted (S.2); personal data is owner-only by row level security and encrypted at rest by Supabase. How to replace each secret, and when, is written down in `docs/hosting.md` (roadmap S.4). The Android app keeps its session encrypted with a Keystore key and its data out of backups (S.5). The weekly database backup (N.79) is encrypted before it leaves GitHub's runner (gpg AES-256, a passphrase only Rafael holds) and kept 90 days. The functions that read many ads need a session (N.140): the publishable key alone no longer calls them. Anyone can delete their own account and everything in it from the account sheet (N.209; GDPR's right to erasure), except the only admin left.

## 23. Future Features 🟡

Comparison ✅ (listings side by side), buying assistant ✅ (15.2, 15.19; the whole analysis of one ad as a text to share with a mechanic, 16.8, and as a PDF laid out as the ad's page, N.127; the favourites with their notes and checklist shown to one more account, read only, and exported as CSV, 16.11), checklists ✅ (15.3, N.64; the EU recalls that may cover the bike, N.86, pushed for an own bike or a favourite, N.87), cost calculators ✅ (15.4, financing N.69), price prediction 🟡 (time to sale, last asking prices before leaving the market, how often ads like this one dropped or left in the next 30 days: "Esperar ou comprar já?", N.83), weekly ranking ✅ (the weekly summary's best deals, 14.4d), smart alerts ✅ (saved searches with scores, equipment, colours, distance, quiet hours; target price; a search for one like a gone favourite, N.84; a new EU recall of an own bike or a favourite, N.87), model price history ✅ (15.8), imports ✅ (the import calculator, 16.10), dealer integration 🟡 (each dealer's page and figures, N.72; no feed from dealers). ➕ Depreciation tracking ✅ (per-model rates fitted from data). ➕ Time to sale per listing ✅ (10.4: survival of the model's ads at a similar price, from this ad's age; a first step of price prediction).

Planned in roadmap Sprint 15 ("Deciding and buying"): ➕ favourites with private notes ✅ (15.1; a favourite always alerts on price drops and removal), price to offer (buying assistant, 15.2; more room for a bike with damage in its text, 15.26) ✅, ➕ negotiation arguments (the cheaper similar ads listed and compared with the ad, N.94, each with its Deal Score, risk and distance against it, N.96), visit repairs off the offer, messages per step and a target price alert (15.19) ✅, ➕ "back on the market" alert for followed bikes (15.14) ✅, ➕ message to the seller (15.12) ✅, viewing checklist (15.3) ✅, cost of ownership (cost calculator, 15.4; insurance estimated by engine size and sports bikes, N.59; tyres, services and valve checks by the model's sizes, cylinders and maker's intervals, N.60; fuel at DGEG's national price, N.74) ✅, relists as a risk signal (15.5) ✅, text contradictions as risk signals (15.6) ✅, dealer reliability (15.7) ✅ (figures shown and scored), price trends (model price history, 15.8) ✅, more sources and imports (15.9) ⬜ (European sites ruled out by their robots.txt, 2026-11-14), web push (15.10) ✅.

➕ Paid plans ⬜: planned in roadmap Sprint 16 and `docs/paid-plans.md`. The plan covers free and paid features, a purchase pass, one-ad reports, seller valuation, an import calculator, affiliate links and a stand plan. On hold: Rafael decided (2026-10-22) to charge only if the sites give us their data through an API or a licence (the collection is personal and non-commercial today); until then the app stays free for invited accounts. The business, legal pages and infrastructure decisions come only then.

Card customization (15.31) is a possible Pro/Passe benefit in that plan,
not a decided restriction: every account can use it for free today, and
the standard card layout would remain free.

## 24. Product Philosophy ✅

Simple, explainable, incremental, testable (Dart unit tests, mutation testing, and SQL tests on a real Postgres in CI, the schema the migrations produce kept in one file to read (`supabase/schema.sql`, F.8), the app split into smaller features (F.10), each suite run once, in parallel jobs, the Android build cached, builds beside the tests: roadmap N.27-N.29), data-driven. The core idea is validated on real data from two sources.

## 25. Final Vision

> “What is the best motorcycle opportunity in the Portuguese market right now, considering my budget and criteria?”

*Answered for Standvirtual and OLX, for the models the owner chooses.*
