# The catalog

How the models are chosen and searched (moved from CLAUDE.md, N.146).

The 13 seeded models carry their owner's manual figures (N.163: oil,
spark plug, pressures, chain slack, fluids, battery and `manual_url`,
read by hand from the makers' Portuguese manuals,
`20261202180724_model_care_sheet.sql`); a model added later gets them
only with a new migration (`docs/sources.md`). N.168 adds Honda's
E-Clutch: `e_clutch_from` (the first model year offering it, every later
year too: the CB650R and CBR650R from 2024), `e_clutch_manual_url` (the
E-Clutch version's own manual) and the clutch lever's free play
(`clutch_play_min_mm` / `clutch_play_max_mm`), in
`20261202203457_owned_bike_e_clutch.sql`.

Catalog (table `motorcycles`): 13 seeded models. Each account chooses its own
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
+-10 %; the name can then be corrected, N.171: "CB650R" for Standvirtual's
family "CB" + 650, the searches unchanged; a model named with a size but added without one gets that size's
range, `engine_range_from_name`), or brand and model entered by name.
Both OLX and Standvirtual are always searched: `ensure_model_searches()`
keeps existing addresses and fills missing ones with `catalog_search_url()`
(known site ids first; model words otherwise, plus the brand if its filter
is unknown). Existing single-source models are backfilled too. The form
never asks for search URLs; aliases sit under "Outros nomes do modelo".
Admins also see the commonest titles no model recognised in "Estado da
recolha" ("Títulos não reconhecidos", N.231, `unmatched_titles()`): the
app offers the closest model of the brand (edit distance on the first
words, `closestModel`), and a tap adds those words to its aliases
through `set_model_details`; the next run matches the ads.
A model can be corrected or removed (N.154) while no other account
follows it (`followed_by_others(motorcycles)`, a computed field; an admin
may correct any): the model's sheet, "Dados do modelo", sets its engine
size (a size becomes its +-10 % range, as when added; an untouched field
keeps the stored range) and its other names (`set_model_details`; the
next run's `rematch_listings` applies them), and "Remover modelo"
(`remove_catalog_model`, asked first) takes it out of the catalog: its
ads stay unmatched, the caller's choice of it goes with it; refused while
another account follows it, admins included (55006), or a saved search,
an owned bike or another account's recent value request uses it (2BP01).
A collection run saving that model's ads at the moment of removal fails
once (the next one reloads the catalog). "Another account follows it" is errcode 55006 (42501 is "sign
in" to the app). A wrong name is fixed by removing and adding again.
