import 'package:equatable/equatable.dart';

/// One Lisbon month of `estimate_accuracy` (N.197): the ads that likely
/// sold that month ([ads], of [models] models) and how far their last
/// asking price sat from our fair value: the median distance either way
/// ([medianGapPct]), the share within 10 % and 20 % of it, and the share
/// that asked more than our value ([abovePct]). Percentages run 0-100.
class const EstimateAccuracy({
  required final DateTime month,
  required final int ads,
  required final int models,
  final double? medianGapPct,
  final double? within10Pct,
  final double? within20Pct,
  final double? abovePct,
}) extends Equatable {
  /// A row as the table gives it; null when it can't be read.
  static EstimateAccuracy? fromRow(Map<String, dynamic> row) {
    final month = DateTime.tryParse(row['month'] as String? ?? '');
    if (month == null) return null;
    double? pct(Object? value) => (value as num?)?.toDouble();
    return EstimateAccuracy(
      month: month,
      ads: (row['ads'] as num? ?? 0).toInt(),
      models: (row['models'] as num? ?? 0).toInt(),
      medianGapPct: pct(row['median_gap_pct']),
      within10Pct: pct(row['within_10_pct']),
      within20Pct: pct(row['within_20_pct']),
      abovePct: pct(row['above_pct']),
    );
  }

  @override
  List<Object?> get props => [
    month,
    ads,
    models,
    medianGapPct,
    within10Pct,
    within20Pct,
    abovePct,
  ];
}
