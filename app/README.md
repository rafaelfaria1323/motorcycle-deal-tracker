# App (Flutter Web/PWA)

The Motorcycle Deal Tracker app, in Portuguese (pt-PT) and English (en-GB).
Published to Cloudflare Pages on every merge that touches `app/`
(`.github/workflows/deploy-web.yml`: `flutter build web` beside
`flutter test`, published only when the tests pass). The same deploy builds the Android app (`app/android`
is made there, not committed) and publishes it on the GitHub release
`android`; Mais › "App Android" offers it on Android phones, and in the
Android app says when a newer version is out and installs it (the in-repo
plugin `packages/apk_installer`; `docs/hosting.md`). The Android app gets
its notifications through Firebase Cloud Messaging (the in-repo plugin
`packages/android_push`); a tap opens the page in the app. Links to the web
app (a shared ad) open in the Android app too (App Links). A planned
visit goes to the phone's calendar through the in-repo plugin
`packages/calendar_event` (no calendar permission). An ad shared from the
OLX or Standvirtual app (Share › Deal Tracker) opens "Avaliar um anúncio"
with its link filled in (the in-repo plugin `packages/share_receiver`). The ad's report PDF goes to
Android's share sheet through the in-repo plugin `packages/file_share`. A guide's video plays in a WebView of the in-repo plugin `packages/video_view` (N.164). It keeps the
sign-in encrypted with a key in the Android Keystore
(`flutter_secure_storage`) and leaves its data out of Android's backups.

## Languages

Portuguese remains the default. Mais › "Idioma" / More › "Language" changes
the interface immediately without resetting navigation, filters or notes.
Signed-in accounts save their choice in `account_languages` for their other
devices, notifications and weekly summaries; visitors save it on this device
only. Startup restores the cached choice. Changing accounts restores that
account's own preference (Portuguese when unset), never another account's;
signing out keeps the device choice. Loading and saving failures are shown
with a retry rather than silently treating a failed request as an unset choice.

Currency stays in euros and distances in kilometres. Display and numeric
input use the selected language's separators. Seller descriptions, account
names, saved-search names, notes, model/place names and technical diagnostics
remain in their original language.

Bundled messages live in `lib/l10n/app_pt.arb` and `app_en.arb`, with typed
placeholders and ICU plurals. `flutter gen-l10n` generates the ignored
`lib/l10n/generated/` files; Flutter also generates them during dependency
resolution/builds. Edit both catalogs, not generated Dart. Widgets use
`context.strings` / `context.language`; pure text helpers and formatters take
an explicit `AppLanguage`. Do not cache translated errors in state or change
the global Intl locale. The collector has its own pure-Dart notification
catalog; no translation API or runtime AI is used.

The account-language migration is applied on merge before deployment.
PR previews use the existing database without applying new migrations:
local visitor switching works there, but account persistence needs the
migration; an unavailable table is reported as a preference load/save error.

## Screens

Screen names below use the Portuguese labels; English provides the same screens.

- **Ofertas:** listings of your models (from your years; every collected model while
  you follow none, N.159; a newcomer first answers licence, budget and district and sees the best deals at once, N.194; its top bar carries "Avaliar anúncio", whose ad opens with its report ready to send, N.195; without an answer from the database, or none after 1.5 s, it shows the last list saved on the device, dated, with "Atualizar" and no next pages, N.201), sorted by Deal Score (or
  newest, cheapest, most expensive, nearest), with filters shown as chips
  (including several models at once, picked by brand, e.g. two of the
  Hondas; year and price from and to; the district, picked from the
  list; "Distância máxima" from your home and equipment: 19 kinds,
  e.g. quickshifter, escape, malas, proteções, suporte de matrícula curto,
  bolha, and "Só nas suas cores": each model's favourite colours; with
  "Mais barato" that is the best price in your colour) and paged 40 at a
  time. Without a home set, "Mais perto" and "Distância máxima" ask for
  one first; ads priced under 300 € read "Preço por consultar" and sort
  after every real price. Filtros, the sort and the count share one row
  above the results (on most phones the count takes a short line below);
  while more pages remain, the count reads "40+ anúncios".
  "Guardar pesquisa" sits with the filter chips once a criterion is
  chosen, so the first ad starts in the top quarter of a phone. An empty
  list shows no controls, only "Ainda não há anúncios", what to do (follow
  a model), "Escolher modelos" and when the next collection runs (N.176).
  Back in the app after 30 minutes or more, "3 anúncios novos" over the
  list counts the ads found since, with the same filters; a tap brings
  the list to the top and shows them.
  By default, photo-led cards show the source as a tag on the photo, a
  star on it to add or remove the favourite, the Deal Score tile with its
  band inside ("MUITO BOM") beside the name, year and mileage on one line,
  the price with its change and, on its right, the position against the
  median ("▼ 11,4 % abaixo da mediana") with that value under the
  price ("Mediana nacional (2023, 12 000 km): 8 000 €": the median brought to the bike's year and mileage, so two bikes of one year differ; "Valor estimado" for a
  damaged or not yet legalised bike) in a light box, place and distance
  from your home, and the preferred colour as a green chip, with a
  "Comparar" check box (the whole card opens the ad); serious risk
  reasons ("Por legalizar", "Acidente referido", at most two) show as red
  chips under the price, and every other chosen fact as a chip (green
  when reassuring: first owner, service book, warranties; the Risk
  Score with a dot in its colour). The publication date, when chosen,
  is the ad's age on the photo ("HÁ 2 H"). Mais › "Cartões dos anúncios"
  lets each signed-in
  account show or hide these details, or add Risk Score, seller type,
  colour, owners / first owner, service book, origin, factory and seller
  warranties, the stand's name, status, and publication, renewal and
  first-found dates. Publication is the site's date, never our discovery
  date; first-owner information also uses the ad's existing risk signal
  when no owner count is known. Missing facts are omitted. Choices apply to
  Ofertas and Favoritos, are saved across devices, and can be reset to the
  defaults. Photo, model, price, removal notices, favourite star and
  comparison actions stay visible; the listing page, filters, scores and
  alerts are unchanged.
  The grid grows to three columns; phone and enlarged-text layouts use
  naturally sized cards.
- **Favoritos** (a tab): the listings you starred (star on a listing's
  page; empty, it offers "Ver ofertas", N.180), newest first, each with what changed since you last opened it
  (a drop, gone or back, the mileage, a renewal on the site; N.97),
  your private note, the problems found on the viewing checklist and the
  planned visit ("Para a visita" on the ad: a day and time, reminded on
  your devices the day before, and "Adicionar ao calendário": the Android
  app opens the calendar's new event, the browser downloads an .ics); "Para a visita" on each favourite opens
  the checklist (ending, for the models that have them, with "Pontos
  fracos deste modelo": the faults MCN or the owners' club name, N.214),
  which keeps its marks on the device without a
  connection and sends them once there is one (the list itself shows the
  last copy kept on the device when it can't load);
  removed ones stay, marked, with "Avisar-me de uma parecida": a saved
  search for the same model, a year either side, up to 10 % dearer and
  with up to 30 % more km, so the next one like it is an alert. A
  favourite always alerts you about price drops and its removal.
  Its menu: "Partilhar a lista" (accounts) sends a link that shows your
  favourites, with notes, visits and checklist, to one more account,
  read only (the people icon opens a list shared with you, titled
  "Lista partilhada" with the owner's email under the bar; "Deixar de
  ver", in its menu, leaves it after a confirmation), and "Exportar (CSV)" downloads them for a
  spreadsheet (copied in the Android app). Both free (16.11).
- **Comparar:** up to 3 listings side by side ("Comparar" on a card in
  Ofertas, long press the card, or "Comparar" on a listing's page), the best
  value of each row marked; the models' power, weight, seat height, tank,
  consumption and range once any of them has a figure. The bikes' names
  stay pinned under the bar as the rows scroll.
- **Listing page:** one of the 20 ads opened lately shows at once while its fresh copy loads (N.201); photo gallery (on a phone edge to edge from the top, under a bar that collapses over it, its back, share and star buttons light on a top shade, solid past the photo; full screen on a tap; there pinch, the
  mouse wheel or a double tap zooms; admins also mark each of the first 3
  photos "Problema" or "Bem", which the collector learns from, P.3); in
  Avaliação, what the photos may show (a line of "Mais a verificar" that
  opens them in a sheet, N.217) and "Examinar todas as fotos" (every
  photo examined at once, P.4/P.7; 5 a day; "Avisar-me quando terminar"
  joins a request already waiting, to be told too); the photo
  with its site and age as tags and the thumbnails under it; a summary
  box with the model, the asking price, year, km and engine size, the
  seller and the place, how far the price is above or below the national
  median (in % and euros, with how many ads it came from) and the Deal
  Score and Risk Score tiles; removed / duplicate / relisted notices;
  your note when it is a favourite. Photos and summary sit side by side
  on wide screens and stack on phones, with a visible fullscreen control.
  The title bar has no title while the model's name is in view; once it
  scrolls away, it names the bike, with its year below.
  "Comparar" is a labelled button under the summary ("Retirar da
  comparação" once added). The title bar has a share button (the app's link to the ad, with
  the bike, its km, its price and the seller's ad; copied where the
  device has no share sheet) beside the star. The original-listing
  button stays at the bottom, beside the price and, under it, where the
  price sits against the market ("8,2 % abaixo da mediana").
  Below, four parts picked using scrollable tabs (an ad opened from
  Ofertas, Favoritos, the comparison or another ad opens on the part
  last read; from a notification, an alert or a shared link, on
  Avaliação; by a link, a visitor without an account also gets "Tem outro
  anúncio em vista?" at its end, N.195):
  - **Avaliação:** opened from "Avaliar um anúncio", first the ad's
    report ready to send (then not on Negociar, N.195); then why this score (the reasons and the risk), how it
    was worked out ("Cálculo da pontuação": each part's score, weight
    and points, the weighted average, the equipment bonus, any cap), then
    "Mais a verificar" (N.217: one card, a line each, only those with
    something to say): the EU
    recalls of the model that may cover this bike's year (one line with
    their count, "2 recolhas na UE podem abranger esta mota", and what to
    ask the dealer; a tap opens them in a sheet, from the European
    Commission's Safety Gate: the danger, the maker's code, a tap opens
    the alert, N.215; each also asks "Recolha X feita?" in "Para a
    visita"), "O que as fotos podem mostrar" (below) and "O stand" for
    dealers (what we have seen of its ads
    on both sites: relists, sharp price changes, missing mileage, repeated
    ads, price drops; from 5 bikes it also counts in the Deal Score, and
    the reasons say how the dealer scored; its line, "Motos Lda: 2 sinais
    de alerta", opens its page: every ad of it we have seen, for sale first, then
    the ones gone as compact rows with their last price and days on sale
    under one closed heading; with none, "Ver ofertas", N.192), then the same
    bike on the other site. "O que as fotos podem mostrar" is its hint, or
    their count, and opens them in a sheet: a free image model's hints of damage in the photos, and
    "Parecida com fotos marcadas como problema" once the admins' marks
    trained a classifier (a tap opens the photo; never part of a score).
  - **Detalhes:** the bike's facts, "Ficha técnica" (the model's power,
    torque, weight, seat height, tank, consumption and range on a full
    tank), "Cabe-me?" (signed-in accounts: the seat height against your
    height, saved to your account), the seller's description, the ad's
    facts (only those the ad gives, no dashes; places as "Queluz e
    Belas").
  - **Mercado** (four cards, N.218): "Este preço" (where the asking
    price sits among the model's live listings, the comparison with a
    new one, then the price history: first price, lowest and change
    over the chart, whose stretches take their move's colour, with
    prices and dates on its axes and a tap showing any price;
    placeholder prices only as rows), "Mercado deste modelo" (what the
    model's ads that left the market in the last 90 days last asked
    against this one's price, its market behaviour, and about how many
    days this ad has left on the market, from the model's ads at a
    similar price), "Custo de ter esta mota" (yearly cost:
    depreciation, IUC, your insurance or its estimate by engine size
    (more for a sports bike), tyres (priced by the model's sizes), services
    and valve checks (by its cylinders and the maker's intervals), chain,
    fuel (the maker's consumption at DGEG's national price of petrol 95); "Alterar"
    sets your insurance, km per year and years to keep, saved to your
    account; once "A minha mota"'s odometer readings give your own km a
    year, that counts instead of the typed one, here and in "Comparar
    dois modelos", N.229), and "Mais a explorar": the model's EU recalls of other
    years (one line that opens them, N.215) and "E se a comprar no
    estrangeiro?" (one line that opens the calculator in a sheet: the
    same bike's price in Spain, France or Germany, the engine size
    filled in, plus ISV, legalisation and transport, against this ad's
    price).
  - **Negociar:** "Quanto oferecer" (where to start, a second offer if
    refused, the most to pay, each with a message to copy; "Argumentos" to
    quote to the seller; "O vendedor pediu": type the seller's counter-offer
    and it says whether to accept or what to propose, with the message to
    send; "Escrever mensagem com IA": Gemini writes any of these messages
    from the ad's details, in the language chosen, only when pressed
    (N.225; also "Escrever com IA" in "Mensagem para o vendedor", N.226); problems marked at the visit come off the offer; how keen the
    seller seems ("Pressa do vendedor"); for a dealer, what to ask for
    besides the price, with a message; for a
    favourite, "O seu preço": an alert when the ad drops to it),
    "Preparar a compra" (N.216: one line each, with its gist, that opens
    it in a sheet: "Esperar ou comprar já?" (of the model's ads on sale as
    long as this one, how many dropped their price, left or stayed the
    same in the next 30 days, and whether waiting looks worth it), "Vale
    a viagem?" for a bike 40 km or more away (the trip there and back by
    car against the saving on the market, the ride home on the bike),
    "Mensagem para o vendedor" (a first message with the questions the ad
    leaves open, optionally with the suggested offer; "Copiar" pinned at the bottom,
    and "Escrever com IA" for Gemini's version, N.226;
    also on "Avaliar um anúncio"), "E se pagar a prestações?" (deposit,
    term and the quote's TAEG give the instalment, the total paid and the
    interest, and the same loan at the most to pay) and "Comprou esta
    mota?"), "Para a visita" for favourites (15 points to check when
    seeing the bike, each "Está bem" or "Problema" with a note),
    "Relatório do anúncio" (the whole analysis as one text to share or
    copy: the scores and their reasons, the market, the offer plan, the
    checklist's marks and notes, the recalls; for a mechanic or whoever
    goes to see the bike).
- **Pesquisas** (its own tab, between Favoritos and Alertas; F.12):
  one line on what the page does (N.181), then the saved searches as
  Stitch's cards (UI.3): "Pesquisa 1", the name and
  "N anúncios encontrados", the alert types in a tinted box (a tap edits
  them), each criterion as a labelled chip ("Ano  De 2020 a 2023", the
  minimum Deal Score in green), and when it was made beside "Ver
  resultados". Tap the card or that button to apply it; the options menu
  edits or deletes it; swipe right to edit, left to confirm deletion.
  "Nova pesquisa", in the title bar, creates one (Ofertas
  can also save its current filters; filters already saved read "Pesquisa
  guardada", and the same search is never saved twice).
- **Alertas:** new listings, price drops, excellent opportunities, bikes
  you followed back on the market in a new ad ("Voltou ao mercado") and
  removed listings, grouped by day, with the unread count in a badge above
  them (empty, "Ver pesquisas" and when the next collection runs, N.180); the tab also shows the unread count. Each alert is a card (UI.4):
  the ad's photo with its site and an unread dot, the kind in its colour
  ("BAIXA DE PREÇO (-600 €)") and the time, the bike, its place, mileage
  and engine size, the prices (the earlier one struck out) and, for a drop
  or a rise, its share in green or red ("−8 %", N.192) with the Deal
  Score, and the saved search that sent it; a removed ad is greyed out. Swipe left to confirm deletion, or
  right to edit the saved search that created the alert; the same actions
  are in its options menu. Without a source search, only deletion is
  available. Deleted alerts leave the list and unread count but retain
  their database history, so the same event cannot be generated again;
  pending notifications are marked handled without a push, and the
  listing's later removal or return no longer alerts because of them.
  Chips show one kind (Todos, Novos, Baixas de preço, Excelentes,
  Removidos); "Eliminar os lidos" in the bar deletes every read alert,
  also those not loaded yet. The list loads 40 alerts at a time and more
  as it scrolls; the unread count always covers every alert.
- **Mais:** in sections (Recolha de dados first, then Conta, Pessoal, Ferramentas, Notificações, A app; "Administração" for admins only: "Contas e convites", "Estado da recolha", "Utilização" (accounts, those active in 7 and 30 days, visitors, sessions per day and each screen or tool's uses, its accounts and the average per account, counted without trackers, N.193, N.196), "Recolher agora"): account (signing out, and "Eliminar a conta": the account and everything in it, after a confirming sheet, N.209), "Idioma", "Cartões dos anúncios" (the same card display choices as Ofertas), "Quão certas são as estimativas" (for everyone: how far last month's likely sales were last asking from our estimates, month by month, with what the figure doesn't say, N.197), "Partilhar a app" (the app's link), "Notificações neste aparelho" (with "Horas de silêncio": the hours, Portugal time, when alerts wait for the next collection, 23:00 to 08:00 unless changed, for all the account's devices; "Tipos de notificação": a switch for each kind of notification (each alert type, the weekly summary, the bike's monthly value, recalls, visit reminders, your bike's reminders (maintenance to book and the deadline to register it, N.230), and for admins the collection's and the database's notices), for all the account's devices, alerts turned off still listed in Alertas, N.207; "Enviar notificação de teste", an example of any alert or collection message, and "Enviar o resumo da semana"), "Resumo da semana" (your models' last 7 days, made every Monday and sent as a notification that opens it: counts, new listings per model, the best deals and the biggest drops, the maintenance to book on your bikes (N.230), each with its price, the old one struck through on a drop, and its Deal Score badge (N.184), opening its listing), "A sua localidade" (your home town: every listing
  shows its distance from it), "Modelos acompanhados" (your own models; a one-sentence intro with the rest under "Como funciona", one line per model with its years and new-bike price, the sites it is searched on in its sheet (N.183): switch on/off, first
  year, favourite colours of each (listings in them are marked "Cor
  preferida", never scored), new-bike price (the median of 3+ new bikes for
  sale at dealers when there are, else the list price, typed by admins), add models: brand and model picked from the sites'
  lists (in name order, with a search box) or entered by name, with optional engine size; both OLX and
  Standvirtual are searched automatically, without copied URLs; alternative
  model names are tucked under "Outros nomes do modelo"; a model's "Dados do
  modelo" correct its engine size and other names, and "Remover modelo"
  takes it out of the list, while no other account follows it), "Mercado por modelo"
  (your models side by side, every collected model while you follow none,
  N.159: typical asking
  price, large, with its spread under it (N.185), the typical bike, time until leaving the market,
  price drops, depreciation, the price trend of the last weeks adjusted for
  year and km, with a small chart; cheapest first; above them "Comparar
  dois modelos": two of them picked side by side; each model's EU recalls (one line that opens them, N.215), with what each of the
  last five years is worth at normal km, the loss per year and per
  10 000 km, the time to sale, the drops and the yearly cost of owning the
  typical bike, the lower loss and cost in green), "Vender a minha mota" (from each owned bike's card: the price to ask and the least to accept, the best month to advertise, the costly jobs due soon ("Antes de anunciar", N.210), then "Preparar a venda", a line each that opens a sheet (N.219): photo and paper checklists, the ad's text to copy with the jobs logged, the service history to send a buyer (N.210), and Ofertas from its value plus 1 000-3 000 €, N.198), "Quanto vale a minha
  mota" (a bike of one of your models, or with an account any brand and
  model, collected for the request and answered by a notification after
  the next collection, from its year and km: the price to ask, the
  market value and a dealer's trade-in as three tiles, a bar of where
  most comparable ads sit, all adjusted to its condition when you say it
  (falls or accidents, owners, service book, warranty, each shown in
  euros), what the model's ads that left the market in the last 90 days
  and likely sold last asked ("Último preço pedido antes de sair": not
  those that expired, came back or are still on the other site) and the
  time to sell; your last
  requests below), "Avaliar um anúncio" (paste an OLX or Standvirtual
  ad's link and say its year and km, and its model unless the link's
  words already chose it: a stored ad opens at once;
  otherwise its model is collected and a notification gives the ad's
  Deal Score and Risk Score once a collection finds it, or a day on the
  value of a bike of that year; an ad on Facebook Marketplace or another
  site: "O anúncio é de outro site", then its price, seller, condition
  and optionally its text give its Deal Score and Risk Score with why,
  the value, the offer plan with the cheaper stored ads and the
  message to the seller), "A minha mota" (the bikes you
  bought: "Comprou esta mota?" in an ad's Negociar (Preparar a compra), or added by hand, of any
  catalog model or any other ("Outra marca ou modelo…"), and moved to
  another model by editing it, which starts its monthly values again); what each
  is worth today at its km against what you paid (the km you read on
  the odometer, "Atualizar km", carried on at your own pace, or else
  estimated from purchase, N.206), for the first 90 days "Depois da
  compra" (what to do on the day you collect it and after: insurance,
  the registration request, a note of the sale, papers and keys, the
  registration by its date, IUC, a first service, ticked and kept with
  the account, N.213), its value
  month by month (a line opening a sheet, N.221; also pushed once a month with the change), and its
  two most urgent jobs, each as a bar of its interval (amber in its last
  tenth, red when due) with what is left, when and its cost, N.177;
  "Manutenção e histórico" lists every job (the service by km or every
  12 months, the valve check, brake fluid every 2 years, tyres by km or
  at 5 years, the chain kit) with "Registar" under each, and the jobs
  you logged (day, km, cost, workshop, note; deleted from the list):
  each bar counts from its last log, and a job logged with the latest
  km updates the odometer, N.208; and the EU recalls that may
  cover it (one line that opens them, N.215), also pushed when a new one is published; the card ends with a line each (N.221): "Manutenção e histórico" and "Guias de manutenção" (their pages), "Valores do manual" and "Valor mês a mês" (sheets, the latest month on its line), the recalls and "Vender esta mota"; "Guias de
  manutenção": nine written guides, with "Como fazer" under the next
  service and valve check, and "Ver vídeos no YouTube", a search for the
  bike and the job opened outside the app, N.162; in each guide the video
  chosen each week for the bike's model, played in the app, with "Abrir
  no YouTube" and "Procurar mais vídeos", N.164; "Onde comprar" at each
  guide's end, the brand's dealer first and the cheapest last, N.202, each shop opening its search for the guide's part, N.205; each guide is "Antes de começar" (when, what it needs, the care to take), the bike's figures, the video, the steps and "Mais ajuda" (the YouTube search and "Onde comprar" as lines, the shops in a sheet), N.220; "Valores do manual":
  the bike's oil, spark plug, tyre pressures, chain slack, fluids and
  battery from its official owner's manual, also in its guides, and
  "Abrir o manual oficial", N.163; "Com E-Clutch" in the purchase form
  for a CB650R or CBR650R from 2024 on, on when the ad names it: the
  card's title says it, the value adds the E-Clutch's premium, and the
  E-Clutch manual, the clutch lever's play with the ignition off and a
  "Com E-Clutch" section in the tyres, chain and service guides, N.168), the collection in one line (when the last run was and the next is, tinted when the last failed, a site blocked it or it is 12 h old; admins tap it, or Administração's tile, for "Estado da recolha": the last runs with what they found, their requests, errors and how long the scores took, where the time goes (each step's median over the last runs, slowest first, N.118), the last 30 days' failures by site and cause, each site's requests today and pause, each search's pages read and ads found in the last run, this month's runs and GitHub minutes, the data quality per site (live listings, unmatched, duplicates, missing year/km/location, when listings were last seen, sudden price changes), the GitHub token's expiry, the database's size against the free plan's 500 MB, the calls sent this month and last to API Ninjas and YouTube (N.101, N.164), and "Pistas nas fotos": how the photo hints do against the admins' marks, each hint with its marks (red when it misfires), the classifier and the photos by the phrases that scored them (N.222), and "Títulos não reconhecidos": the commonest titles no model recognised, with the model each looks like; a tap adds the words to its other names (N.231), and "Erros da app": the app's uncaught errors of the last 30 days by kind, how often, where and when, a tap shows and copies the whole error (N.234); "Recolher agora").

## Running it

Use **Flutter 3.50.0 / Dart 3.14.0**. The root `.fvmrc` pins the SDK for
FVM and all app workflows (checks, smoke, preview, web/Android builds), and
`make mutation`. With FVM, run `fvm use 3.50.0` from the repository root
and put `.fvm/flutter_sdk/bin` first on `PATH` for the `make` commands.

```sh
cp env/dev.example.json env/dev.json   # SUPABASE_URL + SUPABASE_PUBLISHABLE_KEY
make app-run                           # from the repo root: Chrome
make app-check                         # analyze and test
make app-smoke                         # offline Chrome flow; matching ChromeDriver on PATH
make app-serve                         # release build on http://localhost:8080
```

The `intl` constraint accepts 0.20.2, pinned by Flutter 3.44's
`flutter_localizations`, as well as compatible newer patch releases.
Keep that lower bound compatible with the supported Flutter SDK when
updating dependencies; `go_router` also brings in the SDK localizations.

`make app-smoke` uses Flutter's SDK `integration_test` with the real app and
router and the widget tests' in-memory repositories. It applies a saved
search, changes and saves its filters, opens a listing, then opens an alert
and returns to Alertas through browser history. It switches between English
and Portuguese and checks the browser's document language without losing
the current route. No Supabase credentials,
live data, sign-in or native notification delivery are involved. It needs
Chrome and a matching ChromeDriver on PATH; the runner starts and cleans up
its own driver on an automatically allocated port. `check.yml` runs it
separately from `make check`.

Visitors get an anonymous session. Accounts come from invites: an admin
(Mais › Administração › "Contas e convites") creates a link and shares it, and
whoever opens it (`/#/join?code=…`) chooses an email and password; the
account is made at once (Supabase Auth's admin API, called by the
database). Admins also see the accounts, make other admins and remove
accounts. "Partilhar a app" sends the app's link to anyone.

## Code layout

```text
lib/app/        App widget, theme, router (go_router, one shell with 5 tabs; ads and their
                photos above it, pushed), DI (get_it)
lib/core/       Formatting, shared widgets
lib/l10n/       Portuguese/English ARB catalogs; ignored generated localizations
lib/features/   listings, alerts, saved_searches, favourites, compare, market,
                valuation, collector_status, settings
  <feature>/domain/        entities, repository interfaces
  <feature>/data/          models (fromJson), Supabase repositories
  <feature>/presentation/  cubits, pages, widgets, *_text.dart (text built from data)
test/           unit tests for the cubits and *_text.dart functions; responsive
                widget and interaction regressions in interface_test.dart
integration_test/  offline browser smoke and shared in-memory interface fixtures
test_driver/    Flutter browser integration driver
```

The five tabs share editorial headings (`core/widgets/page_intro.dart`).
A compact wordmark with the app logo (`app_brand.dart`,
`assets/brand/app_logo.png`) anchors Ofertas and the
desktop navigation. Bottom navigation on
phones becomes a compact rail on tablets and an extended sidebar on
desktops. Empty/error messages scroll when space is short or text is
enlarged. Widget regressions use the actual bundled fonts, not test
substitutes (`integration_test/support/interface_fixture.dart`, also used by
the browser smoke).

The look lives in `lib/app/theme/`: `AppTheme` (light and dark colour
schemes, component styles) and `AppColors` (good/bad and Deal Score
colours). Fonts are bundled in `assets/fonts`: Barlow for text and Barlow
Semi Condensed for titles, prices and scores (SIL Open Font License),
with arrows drawn in by `tool/font_arrows.py`; Barlow Regular is also
registered as "Roboto", the web engine's default font, which it would
otherwise download from Google. `tool/font_coverage.py` (`make tool-check`)
fails when the app writes a character the fonts lack, when a font keeps
TrueType hinting (the web app downloads every font before it draws; the
command to strip it is in the script) or when a font file isn't declared
in `pubspec.yaml`. Only the weights the app uses are bundled.

The start (`lib/app/startup.dart`) asks for the first listings while it
signs in, and `web/index.html` opens the connections it needs early
(Google's CDN for the engine, the photos' CDN, and the database, whose
address the deploy writes in with `tool/web_preconnect.sh`). It also
asks at once for the app's and the engine's code (`main.dart.wasm` and
skwasm where the browser has dart2wasm's WebAssembly features: Chromium
and Firefox 147+, which `web/flutter_bootstrap.js` allows, N.90; not
Safari, N.91; else `main.dart.js` and CanvasKit, the choice Flutter's loader
makes), instead of after `flutter_bootstrap.js` has run; the engine's address uses the build's
`<meta name="flutter-engine">`, which the same script writes from
`flutter_bootstrap.js` (N.89; `tool/test_web_preconnect.py`). `web/index.html` also asks for the
first page of listings (for a signed-in account with its stored token,
while that has two minutes or more left; the start takes the answer only
for the account it starts with, N.100) and the model list while the app downloads, and
starts the first cards' photos; on a phone it draws those first cards in
plain HTML under the spinner until Flutter's first frame (N.99). The start takes that answer
(`core/platform/first_page.dart`) instead of asking again. Its queries
are the app's own, checked by `test/first_page_test.dart`.

State uses Cubits (flutter_bloc) with Equatable states. Shared listings,
saved searches, alerts and favourites follow the account through
`SessionCubit` and `core/auth/account_scoped_cubit.dart`, not through
callbacks in the sign-in or invite screens. Account changes and sign-out
clear their cached data before reloading; late reads, writes and failed
optimistic rollbacks cannot restore the earlier account's data. The same
account's token refresh and anonymous startup keep the current data;
listing filters and sort are preserved.

Photos use
`Image.network` with `WebHtmlElementStrategy.prefer`, because the photo
sites send no CORS headers. The gallery asks the photo CDN for at most
1280 px on the longest side (`photoAtSize`); cards and the comparison for
the card's width in real pixels, rounded up to 480, 720, 960 or 1280 px
(`cardPhotoBox`, worked out the same way by `web/index.html` for its early
photos); the full-screen viewer loads the original, for zoom.
