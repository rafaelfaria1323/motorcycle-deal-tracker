import '../../../core/formatting/formatters.dart';
import '../../../core/localization/localizations.dart';
import '../domain/estimate_accuracy.dart';

/// Fewer likely sales than this in a month make no headline figure.
const accuracyMinAds = 20;

/// The month the page leads with: the latest one that has ended (an ad
/// counts in the month it was last seen, so the current one is still
/// filling); null when there is none yet.
EstimateAccuracy? accuracyHeadlineMonth(
  List<EstimateAccuracy> months,
  DateTime today,
) {
  final thisMonth = DateTime(today.year, today.month);
  for (final m in months) {
    if (m.month.isBefore(thisMonth)) return m;
  }
  return null;
}

/// "11/2026".
String accuracyMonthLabel(DateTime month) =>
    '${month.month.toString().padLeft(2, '0')}/${month.year}';

/// The page's opening paragraphs for [month] (N.197): half of the likely
/// sales within the median gap, the shares within 10 % and 20 %, and how
/// many asked more than our value. Too few sales, or none, say so instead.
List<String> accuracySummary(
  EstimateAccuracy? month, {
  AppLanguage language = .portuguese,
}) {
  final strings = language.messages;
  if (month == null) return [strings.accuracyEmpty];
  final label = accuracyMonthLabel(month.month);
  final gap = month.medianGapPct;
  if (month.ads < accuracyMinAds || gap == null) {
    return [strings.accuracyTooFew(month: label, ads: month.ads)];
  }
  String share(double? value) =>
      Formatters.percent(value ?? 0, language: language);
  return [
    strings.accuracyHeadline(
      month: label,
      ads: month.ads,
      gap: Formatters.percent(gap, decimals: 1, language: language),
    ),
    strings.accuracyWithin(
      within10: share(month.within10Pct),
      within20: share(month.within20Pct),
    ),
    strings.accuracyAbove(above: share(month.abovePct)),
  ];
}

/// "11/2026: metade a menos de 8,5 %; 120 motas", the current month
/// marked as still filling.
String accuracyMonthLine(
  EstimateAccuracy month,
  DateTime today, {
  AppLanguage language = .portuguese,
}) {
  final strings = language.messages;
  final label = accuracyMonthLabel(month.month);
  final current =
      month.month.year == today.year && month.month.month == today.month;
  final gap = month.medianGapPct;
  return strings.accuracyMonthLine(
    month: current ? strings.accuracyMonthSoFar(month: label) : label,
    gap: gap == null
        ? '—'
        : Formatters.percent(gap, decimals: 1, language: language),
    ads: month.ads,
  );
}
