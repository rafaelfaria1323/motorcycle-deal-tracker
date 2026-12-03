import '../../../core/formatting/formatters.dart';
import '../../listings/domain/entities/listing.dart';
import '../../listings/presentation/bike_specs_text.dart';
import '../../listings/presentation/listing_card_text.dart';
import '../../listings/presentation/listing_labels.dart';
import '../../listings/presentation/score_explanation.dart';
import '../../../core/localization/localizations.dart';

/// At most this many listings side by side (columns on a phone).
const maxCompared = 3;

/// One row of the comparison: a label, one text per listing ("—" when
/// unknown) and the columns with the best value, if the row has one.
class const CompareRow(
  final String label,
  final List<String> values, {

  /// Indexes of the best values; empty when the row is not a contest, fewer
  /// than two listings have a value, or they are all equal.
  final Set<int> best = const {},

  /// The Deal Scores behind [values], one per column, shown as the app's
  /// score badge (N.189); empty for every other row.
  final List<int?> dealScores = const [],
});

/// What is unknown for every listing ("—" in each column).
const unknownValue = '—';

/// [rows] without those nobody has a value for, and those rows' labels,
/// named once under the comparison (N.189).
({List<CompareRow> known, List<String> unknown}) splitUnknownRows(
  List<CompareRow> rows,
) => (
  known: [
    for (final r in rows)
      if (!_allUnknown(r)) r,
  ],
  unknown: [
    for (final r in rows)
      if (_allUnknown(r)) r.label,
  ],
);

/// The unknown rows' labels as one list to name ("Pontuação, Extras"),
/// or null when every row has a value somewhere (N.189).
String? unknownRowsText(List<String> labels) =>
    labels.isEmpty ? null : labels.join(', ');

bool _allUnknown(CompareRow row) => row.values.every((v) => v == unknownValue);

/// The risk as its level and figure: "Baixo (18)" (N.189).
String _riskText(int? risk, AppLanguage language) => risk == null
    ? unknownValue
    : '${ScoreExplainer.riskLabel(risk, language: language)} ($risk)';

/// The indexes holding the best of [values] ([higherIsBetter] or lower).
Set<int> bestOf(List<num?> values, {required bool higherIsBetter}) {
  final known = [for (final v in values) ?v];
  if (known.length < 2) return const {};
  final top = known.reduce(
    (a, b) => higherIsBetter ? (a >= b ? a : b) : (a <= b ? a : b),
  );
  if (known.every((v) => v == top)) return const {};
  return {
    for (var i = 0; i < values.length; i++)
      if (values[i] == top) i,
  };
}

/// How far below (+) or above (−) the estimated market value the price is.
double? belowMarketPct(Listing l) =>
    (l.scoreBreakdown?['pct_below_market'] as num?)?.toDouble();

String _marketText(Listing l, {AppLanguage language = .portuguese}) =>
    marketPositionText(belowMarketPct(l), language: language) ?? unknownValue;

String _or(Object? value) => value == null ? unknownValue : '$value';

/// The rows of the comparison, in reading order: what decides first.
List<CompareRow> compareRows(
  List<Listing> listings, {
  DateTime? now,
  AppLanguage language = .portuguese,
}) {
  CompareRow row(
    String label,
    String Function(Listing) text, {
    num? Function(Listing)? score,
    bool higherIsBetter = false,
    bool dealScores = false,
  }) => CompareRow(
    label,
    [for (final l in listings) text(l)],
    dealScores: dealScores ? [for (final l in listings) l.dealScore] : const [],
    best: score == null
        ? const {}
        : bestOf([
            for (final l in listings) score(l),
          ], higherIsBetter: higherIsBetter),
  );

  return [
    row(
      language.messages.price,
      (l) => l.priceLabel(language: language),
      score: (l) => l.askingPrice,
    ),
    row(
      language.messages.score,
      (l) => _or(l.dealScore),
      score: (l) => l.dealScore,
      higherIsBetter: true,
      dealScores: true,
    ),
    row(
      language.messages.risk,
      (l) => _riskText(l.riskScore, language),
      score: (l) => l.riskScore,
    ),
    row(
      language.messages.againstMarket,
      (value0) => _marketText(value0, language: language),
      score: belowMarketPct,
      higherIsBetter: true,
    ),
    row(
      language.messages.yearLabel,
      (l) => _or(l.year),
      score: (l) => l.year,
      higherIsBetter: true,
    ),
    row(
      language.messages.mileage,
      (l) => Formatters.mileage(l.mileage, language: language),
      score: (l) => l.mileage,
    ),
    row(
      language.messages.priceDrop,
      (l) => l.hasPriceChanged && l.priceChange! < 0
          ? '−${Formatters.price(-l.priceChange!, language: language)}'
          : unknownValue,
    ),
    row(
      language.messages.registeredOwners,
      (l) => _or(l.registrations),
      score: (l) => l.registrations,
    ),
    row(
      language.messages.serviceBook,
      (l) => switch (l.serviceBook) {
        true => language.messages.complete,
        false => language.messages.no,
        null => unknownValue,
      },
      score: (l) => switch (l.serviceBook) {
        true => 1,
        false => 0,
        null => null,
      },
      higherIsBetter: true,
    ),
    row(
      language.messages.extras,
      (l) => extrasText(l.scoreBreakdown, language: language) ?? unknownValue,
      score: (l) => (l.scoreBreakdown?['extras'] as List?)?.length,
      higherIsBetter: true,
    ),
    ..._specRows(listings, row, language),
    row(language.messages.locationLabel, (l) => l.location ?? unknownValue),
    row(
      language.messages.seller,
      (l) => l.sellerType.label(language: language),
    ),
    row(
      language.messages.source,
      (l) => sourceLabel(l.source, language: language),
    ),
    row(
      language.messages.firstSeen,
      (l) => l.firstSeenAt == null
          ? unknownValue
          : Formatters.daysAgo(l.firstSeenAt!, now: now, language: language),
    ),
  ];
}

typedef _Row = CompareRow Function(
  String label,
  String Function(Listing) text, {
  num? Function(Listing)? score,
  bool higherIsBetter,
  bool dealScores,
});

/// The model's figures (N.75), each only when some listing has it: more
/// power and range, less weight and consumption are better; seat height
/// and tank only inform.
List<CompareRow> _specRows(
  List<Listing> listings,
  _Row row,
  AppLanguage language,
) {
  final m = language.messages;
  String decimal(num? value, String unit) => value == null
      ? unknownValue
      : '${Formatters.decimal(value.toDouble(), decimals: value % 1 == 0 ? 0 : 1, language: language)} $unit';
  double? fuel(Listing l) => l.maintenance?.fuelPer100Km;
  int? range(Listing l) => rangeKm(l.specs?.tankLitres, fuel(l));
  final specs =
      <(String, num? Function(Listing), String Function(Listing), bool?)>[
        (
          m.specPower,
          (l) => l.specs?.powerKw,
          (l) => switch (l.specs?.powerKw) {
            final kw? => powerText(kw, language: language),
            null => unknownValue,
          },
          true,
        ),
        (
          m.specWeight,
          (l) => l.specs?.weightKg,
          (l) => decimal(l.specs?.weightKg, 'kg'),
          false,
        ),
        (
          m.specSeatHeight,
          (l) => l.specs?.seatHeightMm,
          (l) => decimal(l.specs?.seatHeightMm, 'mm'),
          null,
        ),
        (
          m.specTank,
          (l) => l.specs?.tankLitres,
          (l) => decimal(l.specs?.tankLitres, 'l'),
          null,
        ),
        (m.specConsumption, fuel, (l) => decimal(fuel(l), 'l/100 km'), false),
        (
          m.specRange,
          range,
          (l) => switch (range(l)) {
            final km? => Formatters.mileage(km, language: language),
            null => unknownValue,
          },
          true,
        ),
      ];
  return [
    for (final (label, value, text, higherIsBetter) in specs)
      if (listings.any((l) => value(l) != null))
        higherIsBetter == null
            ? row(label, text)
            : row(label, text, score: value, higherIsBetter: higherIsBetter),
  ];
}

/// "?ids=a,b,c" -> ["a", "b", "c"], without repeats, at most [maxCompared].
List<String> parseCompareIds(String? ids) {
  final seen = <String>{};
  return [
    for (final id in (ids ?? '').split(','))
      if (id.trim().isNotEmpty && seen.add(id.trim())) id.trim(),
  ].take(maxCompared).toList();
}
