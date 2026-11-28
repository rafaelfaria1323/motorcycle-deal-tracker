# The catalog

How the models are chosen and searched (moved from CLAUDE.md, N.146).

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
