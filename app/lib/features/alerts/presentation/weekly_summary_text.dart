import '../../../core/formatting/formatters.dart';
import '../domain/entities/weekly_summary.dart';
import '../../listings/domain/entities/listing.dart' show minRealPrice;
import '../../../core/localization/localizations.dart';

String _day(DateTime t) =>
    '${t.day.toString().padLeft(2, '0')}/${t.month.toString().padLeft(2, '0')}';

/// "De 12/10 a 18/10": the 7 days, the last one included.
String summaryPeriodText(
  WeeklySummary s, {
  AppLanguage language = .portuguese,
}) => language.messages.fromTo(
  from: _day(s.since),
  to: _day(s.until.subtract(const Duration(days: 1))),
);

/// The week's counts, one line each.
List<String> summaryCountLines(
  WeeklySummary s, {
  AppLanguage language = .portuguese,
}) => [
  language.messages.newListingCount(count: s.newCount),
  language.messages.priceDropCount(count: s.dropCount),
  language.messages.leftMarketCount(count: s.goneCount),
  language.messages.activeListingCount(count: s.liveCount),
];

/// "Yamaha MT-07 2, Honda CB650R 1"; null without new listings.
String? newByModelText(WeeklySummary s) => s.newByModel.isEmpty
    ? null
    : s.newByModel.map((m) => '${m.bike} ${m.count}').join(', ');

/// "Yamaha MT-07 2021".
String summaryDealTitle(SummaryDeal d) =>
    [d.bike, if (d.year != null) '${d.year}'].join(' ');

/// A real price: a placeholder (under [minRealPrice]) is no price.
double? _real(double? price) => switch (price) {
  final value? when value >= minRealPrice => value,
  _ => null,
};

/// A deal's prices for its row (N.184): [now] in the display font, and
/// [before], struck through, when the price came down from it.
({String? before, String? now}) summaryDealPrices(
  SummaryDeal d, {
  AppLanguage language = .portuguese,
}) {
  final old = _real(d.oldPrice);
  final now = _real(d.price);
  return (
    before: old != null && now != null && old > now
        ? Formatters.price(old, language: language)
        : null,
    now: now == null ? null : Formatters.price(now, language: language),
  );
}

/// The small line under a deal's name: the drop's share ("−4 %") and the
/// mileage, what the listing has (N.184). The score is a badge beside it.
String summaryDealFacts(SummaryDeal d, {AppLanguage language = .portuguese}) {
  final old = _real(d.oldPrice);
  final now = _real(d.price);
  return [
    if (old != null && now != null && old > now)
      '−${Formatters.percent((old - now) / old * 100, language: language)}',
    if (d.mileage != null) Formatters.mileage(d.mileage, language: language),
  ].join(' · ');
}

/// When the summary was made, for the page's footnote.
String summaryMadeText(WeeklySummary s, {AppLanguage language = .portuguese}) =>
    language.messages.weeklySummaryCreated(
      date: Formatters.date(s.madeAt),
      time: Formatters.time(s.madeAt),
    );
