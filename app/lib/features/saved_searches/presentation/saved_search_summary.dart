import '../../../core/formatting/formatters.dart';
import '../../listings/domain/entities/listing_filters.dart';
import '../../listings/domain/entities/motorcycle_option.dart';
import '../domain/entities/saved_search.dart';
import '../../listings/presentation/listing_labels.dart';
import '../../listings/presentation/score_criteria.dart';
import '../../listings/presentation/score_explanation.dart';
import '../../../core/localization/localizations.dart';

String searchMatchesText(int count, {AppLanguage language = .portuguese}) =>
    language.messages.matchingListingCount(count: count);

String searchNotificationText(
  SavedSearch search, {
  AppLanguage language = .portuguese,
}) {
  final kinds = [
    if (search.notifyNewListing)
      language.messages.newListingsSavedSearchSummary,
    if (search.notifyPriceReduction) language.messages.priceDrops,
    if (search.notifyExcellentDeal) language.messages.opportunities,
    if (search.notifyListingRemoved) language.messages.removedListings,
  ];
  return kinds.isEmpty
      ? language.messages.noAutomaticAlerts
      : kinds.join(' · ');
}

/// "Yamaha MT-07 · desde 2026 · até 8 000 €" from a set of filters.
String summarizeFilters(
  ListingFilters filters,
  List<MotorcycleOption> motorcycles, {
  AppLanguage language = .portuguese,
}) {
  final parts = <String>[];

  final models = modelsText(
    filters.motorcycleIds,
    motorcycles,
    language: language,
  );
  if (models.isNotEmpty) parts.add(models);
  if (filters.minYear != null) {
    parts.add(language.messages.from(minYear: filters.minYear.toString()));
  }
  if (filters.maxYear != null) {
    parts.add(language.messages.upTo(price: filters.maxYear.toString()));
  }
  if (filters.minPrice != null) {
    parts.add(
      language.messages.from(
        minYear: Formatters.price(filters.minPrice, language: language),
      ),
    );
  }
  if (filters.maxPrice != null) {
    parts.add(
      language.messages.upTo(
        price: Formatters.price(filters.maxPrice, language: language),
      ),
    );
  }
  if (filters.maxMileage != null) {
    parts.add(
      language.messages.upTo(
        price: Formatters.mileage(filters.maxMileage, language: language),
      ),
    );
  }
  if (filters.district != null) parts.add(filters.district!);
  if (filters.sellerType != null) {
    parts.add(filters.sellerType!.label(language: language));
  }
  final minScore = filters.minDealScore;
  if (minScore != null) {
    parts.add(
      language.messages.dealScoreSavedSearchSummary(
        minScore: (minScore).toString(),
      ),
    );
  }
  final maxRisk = filters.maxRiskScore;
  if (maxRisk != null) {
    parts.add(riskCriterionLabel(maxRisk, language: language));
  }
  final maxKm = filters.maxDistanceKm;
  if (maxKm != null) parts.add(maxDistanceLabel(maxKm, language: language));
  for (final code in filters.extras) {
    parts.add(extraFilterLabel(code, language: language));
  }
  if (filters.onlyMyColours) parts.add(onlyMyColoursLabel(language: language));
  if (filters.a2 case final fit?) parts.add(a2Label(fit, language: language));

  return parts.join(' · ');
}

/// "Honda CB650R ou CBR650R ou Yamaha MT-07": the models asked for, each
/// brand named once, in the catalog's order; models no longer in the
/// list are left out.
String modelsText(
  List<String> ids,
  List<MotorcycleOption> motorcycles, {
  AppLanguage language = .portuguese,
}) => [
  for (final MapEntry(key: brand, value: models) in modelsByBrand(
    motorcycles.where((m) => ids.contains(m.id)),
  ).entries)
    '$brand ${models.map((m) => m.model).join(language.messages.or)}',
].join(language.messages.or);

/// The models grouped by brand, keeping their order (the filter's chips).
Map<String, List<MotorcycleOption>> modelsByBrand(
  Iterable<MotorcycleOption> motorcycles,
) {
  final byBrand = <String, List<MotorcycleOption>>{};
  for (final m in motorcycles) {
    (byBrand[m.brand] ??= []).add(m);
  }
  return byBrand;
}

/// "Honda CB650R", or "Modelo" for a model no longer in the list.
String modelLabel(
  String id,
  List<MotorcycleOption> motorcycles, {
  AppLanguage language = .portuguese,
}) {
  final m = motorcycles.where((m) => m.id == id).firstOrNull;
  return m == null ? language.messages.model : '${m.brand} ${m.model}';
}

/// The choices of the distance filter, in km.
const maxDistanceOptions = [25, 50, 100, 200, 300];

/// "até 50 km de casa".
String maxDistanceLabel(int km, {AppLanguage language = .portuguese}) =>
    language.messages.withinOfHome(
      mileage: Formatters.mileage(km, language: language),
    );

String onlyMyColoursLabel({AppLanguage language = .portuguese}) =>
    language.messages.inYourColours;

/// "para carta A2", "para carta A2 (ou limitável)".
String a2Label(A2Fit fit, {AppLanguage language = .portuguese}) =>
    switch (fit) {
      .ready => language.messages.forA2Licence,
      .restrictable => language.messages.forA2LicenceOrRestrictable,
    };

/// The filter's choices: "Pronta para A2", "Pronta ou limitável a 35 kW".
String a2OptionLabel(A2Fit fit, {AppLanguage language = .portuguese}) =>
    switch (fit) {
      .ready => language.messages.a2Ready,
      .restrictable => language.messages.a2ReadyOrRestrictable,
    };

/// "com quickshifter".
String extraFilterLabel(String code, {AppLanguage language = .portuguese}) =>
    language.messages.withExtra(
      extra: extraLabels(language: language)[code] ?? code,
    );

/// One applied filter as a removable chip: its label and the filters
/// without it.
typedef FilterChipData = ({String label, ListingFilters without});

/// The applied filters, in the order of [(value0, value1) => summarizeFilters(value0, value1, language: language)], each with the
/// filters that remain when it is removed.
List<FilterChipData> filterChips(
  ListingFilters f,
  List<MotorcycleOption> motorcycles, {
  AppLanguage language = .portuguese,
}) {
  ListingFilters copy({
    String? withoutModel,
    bool year = true,
    bool maxYear = true,
    bool minPrice = true,
    bool price = true,
    bool mileage = true,
    bool district = true,
    bool seller = true,
    bool score = true,
    bool risk = true,
    bool distance = true,
    String? withoutExtra,
    bool colours = true,
    bool a2 = true,
    bool activeOnly = false,
  }) => ListingFilters(
    motorcycleIds: [
      for (final id in f.motorcycleIds)
        if (id != withoutModel) id,
    ],
    minYear: year ? f.minYear : null,
    maxYear: maxYear ? f.maxYear : null,
    minPrice: minPrice ? f.minPrice : null,
    maxPrice: price ? f.maxPrice : null,
    maxMileage: mileage ? f.maxMileage : null,
    district: district ? f.district : null,
    sellerType: seller ? f.sellerType : null,
    minDealScore: score ? f.minDealScore : null,
    maxRiskScore: risk ? f.maxRiskScore : null,
    maxDistanceKm: distance ? f.maxDistanceKm : null,
    extras: [
      for (final e in f.extras)
        if (e != withoutExtra) e,
    ],
    onlyMyColours: colours && f.onlyMyColours,
    a2: a2 ? f.a2 : null,
    activeOnly: activeOnly || f.activeOnly,
  );

  final minScore = f.minDealScore;
  final maxRisk = f.maxRiskScore;
  final maxKm = f.maxDistanceKm;

  return [
    for (final id in f.motorcycleIds)
      (
        label: modelLabel(id, motorcycles, language: language),
        without: copy(withoutModel: id),
      ),
    if (f.minYear != null)
      (
        label: language.messages.from(minYear: f.minYear.toString()),
        without: copy(year: false),
      ),
    if (f.maxYear != null)
      (
        label: language.messages.upTo(price: f.maxYear.toString()),
        without: copy(maxYear: false),
      ),
    if (f.minPrice != null)
      (
        label: language.messages.from(
          minYear: Formatters.price(f.minPrice, language: language),
        ),
        without: copy(minPrice: false),
      ),
    if (f.maxPrice != null)
      (
        label: language.messages.upTo(
          price: Formatters.price(f.maxPrice, language: language),
        ),
        without: copy(price: false),
      ),
    if (f.maxMileage != null)
      (
        label: language.messages.upTo(
          price: Formatters.mileage(f.maxMileage, language: language),
        ),
        without: copy(mileage: false),
      ),
    if (f.district != null)
      (label: f.district!, without: copy(district: false)),
    if (f.sellerType != null)
      (
        label: f.sellerType!.label(language: language),
        without: copy(seller: false),
      ),
    if (minScore != null)
      (
        label: language.messages.dealScoreSavedSearchSummary(
          minScore: (minScore).toString(),
        ),
        without: copy(score: false),
      ),
    if (maxRisk != null)
      (
        label: riskCriterionLabel(maxRisk, language: language),
        without: copy(risk: false),
      ),
    if (maxKm != null)
      (
        label: maxDistanceLabel(maxKm, language: language),
        without: copy(distance: false),
      ),
    for (final code in f.extras)
      (
        label: extraFilterLabel(code, language: language),
        without: copy(withoutExtra: code),
      ),
    if (f.onlyMyColours)
      (
        label: onlyMyColoursLabel(language: language),
        without: copy(colours: false),
      ),
    if (f.a2 case final fit?)
      (label: a2Label(fit, language: language), without: copy(a2: false)),
    if (!f.activeOnly)
      (
        label: language.messages.includesRemovedListings,
        without: copy(activeOnly: true),
      ),
  ];
}

/// Localizes only the fallback, never the owner's name.
String savedSearchName(
  SavedSearch search, {
  AppLanguage language = .portuguese,
}) {
  final name = search.name;
  return name == null || name.trim().isEmpty
      ? language.messages.unnamedSearch
      : name;
}

/// Said when a search would repeat [existing].
String alreadySavedText(
  SavedSearch existing, {
  AppLanguage language = .portuguese,
}) => language.messages.thisSearchIsAlreadySavedAs(
  displayName: savedSearchName(existing, language: language),
);

/// One criterion of a saved search on its card: what it is ("Ano") and
/// what it asks ("De 2020 a 2023"); [positive] for the Deal Score's
/// minimum, shown in the good colour.
typedef SearchCriterion = ({String label, String value, bool positive});

/// The criteria of [filters] as label and value, in the order of
/// [summarizeFilters]: a range is one criterion ("De 2020 a 2023").
List<SearchCriterion> searchCriteria(
  ListingFilters filters,
  List<MotorcycleOption> motorcycles, {
  AppLanguage language = .portuguese,
}) {
  final m = language.messages;
  SearchCriterion plain(String label, String value) =>
      (label: label, value: value, positive: false);
  String? range(String? from, String? to) => switch ((from, to)) {
    (final from?, final to?) => m.fromTo(from: from, to: to),
    (final from?, null) => m.from(minYear: from),
    (null, final to?) => m.upTo(price: to),
    _ => null,
  };
  String? price(double? value) =>
      value == null ? null : Formatters.price(value, language: language);

  final models = modelsText(
    filters.motorcycleIds,
    motorcycles,
    language: language,
  );
  final years = range(filters.minYear?.toString(), filters.maxYear?.toString());
  final prices = range(price(filters.minPrice), price(filters.maxPrice));
  final minScore = filters.minDealScore;
  final maxRisk = filters.maxRiskScore;
  final maxKm = filters.maxDistanceKm;
  final labels = extraLabels(language: language);

  return [
    if (models.isNotEmpty) plain(m.models, models),
    if (years != null) plain(m.yearLabel, years),
    if (prices != null) plain(m.price, prices),
    if (filters.maxMileage != null)
      plain(
        m.mileage,
        m.upTo(
          price: Formatters.mileage(filters.maxMileage, language: language),
        ),
      ),
    if (filters.district != null) plain(m.district, filters.district!),
    if (filters.sellerType != null)
      plain(m.seller, filters.sellerType!.label(language: language)),
    if (minScore != null)
      (
        label: m.dealScore,
        value: dealScoreOptionLabel(minScore, language: language),
        positive: true,
      ),
    if (maxRisk != null)
      plain(m.risk, riskCriterionLabel(maxRisk, language: language)),
    if (maxKm != null)
      plain(m.distanceLabel, maxDistanceLabel(maxKm, language: language)),
    if (filters.extras.isNotEmpty)
      plain(
        m.equipment,
        [for (final code in filters.extras) labels[code] ?? code].join(', '),
      ),
    if (filters.onlyMyColours) plain(m.colourLabel, m.yourColours),
    if (filters.a2 case final fit?)
      plain(m.a2Licence, a2OptionLabel(fit, language: language)),
  ];
}

/// "Criada há 3 dias".
String searchCreatedText(
  SavedSearch search, {
  DateTime? now,
  AppLanguage language = .portuguese,
}) => language.messages.searchCreated(
  when: Formatters.daysAgo(search.createdAt, now: now, language: language),
);

/// For a search the app made when a favourite left the market (N.228):
/// "Criada pela app quando a favorita saiu do mercado. Termina a
/// 08/02/2027; edite-a para a manter." Null for the owner's own searches.
String? searchExpiryText(
  SavedSearch search, {
  AppLanguage language = .portuguese,
}) => switch (search.expiresAt) {
  final at? => language.messages.searchExpires(date: Formatters.date(at)),
  null => null,
};
