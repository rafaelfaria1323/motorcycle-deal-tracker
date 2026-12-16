# Collection pipeline

What a collection run does, in detail (moved from CLAUDE.md, N.146). The fetching rules stay in CLAUDE.md.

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
pushed to the asker's devices) → visit reminders (N.65, `remindVisits`) → "Comprou esta mota?" after a visit (N.233, `askBought`) → recall notices (N.87, `noticeRecalls`) → the owners' bike reminders (N.230, `remindBikes`). The single-step commands (`collector.dart` / `make collect` among them)
were removed in N.223: `refresh.dart --site` reads one site. Every command reads its options with package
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
`other`; codes never change, the app's `photoHintLabel`; each code scored
by its best phrase, then a softmax over the codes, so a code with more
phrases gains nothing, N.222) →
`store_photo_features` (`listing_photo_features`: scores, the int8
embedding, for P.3, and `labels`, the script's `LABELS_VERSION` from its
ready line, null for P.2's first phrases; RLS, no API access; `listings.photo_hints` =
`photo_hint_codes`, share >= 0.5, the threshold lives there and in
`photo_hint_report()`, which repeats it: change both together). Without the
model, or once it fails, photos are only fingerprinted and wait. The app
shows them in Avaliação ("Mais a verificar", `MoreToCheckCard`: one
`PhotoHintsRow` line that opens them in a sheet, N.217), never in a score.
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
N.222: when the script's phrases change (`LABELS_VERSION`, v2: naked
bikes and close-ups of the chain, exhaust, disc, seat or headlight are
`ok`; keys, helmets, garages, people `other`), `bin/photos.dart` re-scores
the stored embeddings after `trainOnPhotoMarks` (`rescorePhotos`,
`photos/photo_rescore.dart`: `photo_features_to_rescore`, live listings
first, 500 at a time, at most 3000 a run; the script's `{"features": ...}`
request; `store_photo_rescores`, which refreshes the hints). No photo is
read again. Admins see how the hints do against their marks in "Estado
da recolha" ("Pistas nas fotos", `photo_hint_report()`, require_admin):
the marked photos caught and flagged (by the model's own codes per
photo; `learned`, the classifier's, is per listing and reported apart by
its accuracy), each hint with its marks (red when
marked fine more often than a problem), the classifier and the photos by
phrases.
P.4: Avaliação's `PhotoHintsRow` sheet lets signed-in accounts ask for every
photo of a live ad with more than 3 ("Examinar todas as fotos",
`photoExamOf` in `photo_exam_text.dart`; `request_photo_exam`, require_account,
5 new a day, `photo_exam_requests` RLS without API access;
`listings.photo_exam_requested_at`). With the model on, `bin/photos.dart`
reads `listings_awaiting_photo_exam` first (`maxExamsPerRun` 3, up to
`photosPerExam` 30 photos, within the step's 5 minutes, CDN only):
every photo examined, only the first 3 fingerprinted; then
`finish_photo_exams` stamps `photos_examined_all_at`.
N.227: in the time left of the 5 minutes (`PoliteFetcher.outOfTime`),
`examineEveryPhoto` does the same for every ad without asking:
`listings_awaiting_full_exam` (live, followed models, first photos
examined, more than 3, not every one yet, not asked for; non-duplicates
and newest first; `maxFullExamsPerRun` 20), up to 30 photos each read
from the first (an ad's examination is stored whole), then
`finish_photo_exams` (asked for or not). An ad cut short waits whole for
the next run; the first photos of new ads never wait for it.
P.7: a new request starts photos.yml at once (`dispatch_workflow`, which
allows `photos.yml`; a repeat starts nothing, the daily cap caps the
starts; another account asking for a waiting ad joins it, "Avisar-me
quando terminar": told too, no cap; a lost start waits for the step after the next collection); when
the exams are done, `photo_exam_answers` (service role) lists who asked,
and `tellPhotoExams` (`notify/photo_exam_push.dart`) pushes each of them
the bike and how many kinds of hint were found (a tap opens the ad).

- **Read failures**: `importBatch` keeps readable records and returns
  whether the input was clean. `refresh.dart` reports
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
  models' ads aren't read; word searches ("q-honda-forza-350") too. Every
  OLX model-filter search, banded or not, is followed by each model's word
  search within the brand (`olxWordSearch`, `<make>/q-r7/`, the year only,
  N.123, N.155): the band misses an ad filed in the wrong one (an A2 R7 as
  "126 - 500 cc"), the filter one filed under another model or the family
  (a GSX-8R as "GSX-R") or "Outro". On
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
  within its years (`in_removal_scope`). Without a manifest (a search
  folder saved without one) the whole input must be clean. The database refuses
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
  the A2 and extras rules; an unmatched ad's title is its `model`, also
  without phone-shaped numbers (N.153; the database removes them from the
  brand and model too). The commonest of those titles reach the admins in
  "Estado da recolha" (N.231, `unmatched_titles()`), where one tap adds
  a misspelling as the closest model's alias.
- **Model matching** (`ModelResolver`, shared by all sources) reads its rules
  from the catalog and prepares the normalized names, aliases, exclusions
  and families once per resolver, grouped by brand: model name and
  `aliases` spelled within the first three
  words (also without closing letters: "CBR 650" = CBR650R), Honda code
  suffixes (A, AC), an "i" after a name ending in a digit ("Forza 300i",
  N.77), per-model `excluded_words` ("tracer" for the MT-07,
  "650f", "125f"), on OLX the title read after the brand (also after sale words: "Vendo mota Honda ...", and past a form's label or the brand again: "Honda • Modelo: Honda ..."), `engine_cc_min/max` as tiebreaker and guard (a model
  without limits is never picked by engine size alone; "350cc" reads as
  "350"; on OLX an engine size the title states, "125cc" or a bare 125,
  must fit the model the text names, never picking one by itself, N.161); a brand's other lines rule a model out whatever its own rules
  (`relatedModelWords`, N.53: Yamaha tracer, trecer, xsr, xrs, niken, tenere;
  Honda transalp, xadv; never the model's own line: OLX sellers file a
  Tracer 9 or an XSR 900 under "MT-09"; a word of 5+ letters with the
  same first letter and one letter off one of them, "Tracrer", is read as
  it, unless it is a real word kept in `notLineWordMisspellings`:
  `correctLineWords`, N.169). Ambiguous stays unmatched; Standvirtual's exact-name fallback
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
  (the app's "(lido na descrição)"); the ad's own field wins, except
  when it holds the text's mileage in thousands (N.235: a field of 1-999
  km and a description of that many thousand, "22" and "22.000 km",
  `mileage_in_thousands`); an import sending the same field again is then
  no edit.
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
  listing page ("Anúncio publicado de novo") and a risk reason (see `scoring.md`).
