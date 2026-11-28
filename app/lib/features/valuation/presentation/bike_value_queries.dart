import '../../listings/domain/entities/catalog_model.dart';
import '../../listings/domain/entities/listing.dart';
import '../../listings/domain/repositories/catalog_repository.dart';
import '../../market/domain/entities/exit_price.dart';
import '../../market/domain/entities/market_behaviour.dart';
import '../../market/domain/entities/model_market.dart';
import '../../market/domain/repositories/market_behaviour_repository.dart';
import '../domain/entities/bike_value.dart';
import 'ad_link_model.dart';
import 'comparable_years.dart';

/// What "Calcular" gave: the value, or null while the request waits for a
/// collection ([ad]: an ad check waiting for its ad; [signIn]: an ad not
/// stored, asked by an anonymous session, which can't wait for it;
/// [typed]: the ad typed by hand, N.105, with its model's catalog row
/// [catalog] for the new-bike price; [waiting]: its model is still being
/// collected for that year, so the value comes from the ads stored so far).
typedef BikeValueOutcome = ({
  bool ad,
  bool signIn,
  bool waiting,
  TypedAdFacts? typed,
  String name,
  int year,
  int? mileage,
  ComparableYears years,
  BikeValue? value,
  MarketBehaviour? market,
  ExitPrice? exit,
  CatalogModel? catalog,
});

/// The model, price, seller and pasted text of an ad typed by hand, and
/// how long it has been on sale and its price before a drop (N.109).
typedef TypedAdFacts = ({
  String motorcycleId,
  double price,
  SellerType seller,
  String? title,
  String? description,
  int? daysListed,
  double? initialPrice,
});

/// The value of [motorcycleId] ([name]) for [year] and [mileage], with the
/// model's market, its exit price and, for a typed ad, its catalog row;
/// no value while the request waits (but a typed ad, valued at once from
/// the ads stored so far) or when the person must sign in first.
Future<BikeValueOutcome> loadBikeValue(
  MarketBehaviourRepository market,
  CatalogRepository catalog,
  String motorcycleId,
  String name, {
  required int year,
  required int? mileage,
  bool waiting = false,
  bool ad = false,
  bool signIn = false,
  TypedAdFacts? typed,
  ComparableYears years = (from: null, to: null),
}) async {
  if ((waiting && typed == null) || signIn) {
    return (
      ad: ad,
      signIn: signIn,
      waiting: waiting,
      typed: typed,
      name: name,
      year: year,
      mileage: mileage,
      years: years,
      value: null,
      market: null,
      exit: null,
      catalog: null,
    );
  }
  final (value, behaviour, exit, model) = await (
    market.getBikeValue(
      motorcycleId,
      year: year,
      mileage: mileage,
      fromYear: years.from,
      toYear: years.to,
    ),
    market.getForModel(motorcycleId),
    // Extra: without it the value still shows.
    market
        .getExitPrice(motorcycleId, year: year, mileage: mileage)
        .then<ExitPrice?>((e) => e, onError: (Object _) => null),
    // The typed ad's new-bike price; extra too.
    typed == null
        ? Future<CatalogModel?>.value()
        : catalog.getModels().then<CatalogModel?>(
            (models) => models.where((m) => m.id == motorcycleId).firstOrNull,
            onError: (Object _) => null,
          ),
  ).wait;
  return (
    ad: false,
    signIn: false,
    waiting: waiting,
    typed: typed,
    name: name,
    year: year,
    mileage: mileage,
    years: years,
    value: value,
    market: behaviour,
    exit: exit,
    catalog: model,
  );
}

/// The model [words] name (N.104): a collected one of [models], else, for
/// a signed-in account, one of the sites' lists, found or added as "Outra
/// marca ou modelo…" does, only while [mayAdd] still says so. Null when
/// none fits.
Future<({String id, String name})?> modelNamedBy(
  List<String> words, {
  required List<ModelMarket> models,
  required bool signedIn,
  required MarketBehaviourRepository market,
  required CatalogRepository catalog,
  required bool Function() mayAdd,
}) async {
  final tracked = modelInWords(
    words,
    models,
    brand: (m) => m.brand,
    model: (m) => m.model,
  );
  if (tracked != null) return (id: tracked.motorcycleId, name: tracked.name);
  if (!signedIn) return null;
  final make = makeInWords(words, await catalog.getSiteMakes());
  final site = make == null
      ? null
      : siteModelInWords(words, make, await catalog.getSiteModels(make.id));
  if (site == null || !mayAdd()) return null;
  final id = await market.bikeValueModel(
    brand: site.brand,
    model: site.model,
    olxSearch: site.olxSearch,
    standvirtualSearch: site.standvirtualSearch,
  );
  return (id: id, name: '${site.brand} ${site.model}');
}
