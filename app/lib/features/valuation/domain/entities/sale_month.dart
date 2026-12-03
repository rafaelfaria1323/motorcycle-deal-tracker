import 'package:equatable/equatable.dart';

/// One calendar month of `sale_months` (N.198): the ads put up in that
/// month over the last three years ([ads]) and how many of them likely
/// sold within 30 days ([soldWithin30], [soldPct] of 0-100).
class const SaleMonth({
  /// 1 (January) to 12.
  required final int month,
  required final int ads,
  required final int soldWithin30,
  final double? soldPct,
}) extends Equatable {
  /// A row as the table gives it; null when it can't be read.
  static SaleMonth? fromRow(Map<String, dynamic> row) {
    final month = (row['month'] as num?)?.toInt();
    if (month == null || month < 1 || month > 12) return null;
    return SaleMonth(
      month: month,
      ads: (row['ads'] as num? ?? 0).toInt(),
      soldWithin30: (row['sold_within_30'] as num? ?? 0).toInt(),
      soldPct: (row['sold_pct'] as num?)?.toDouble(),
    );
  }

  @override
  List<Object?> get props => [month, ads, soldWithin30, soldPct];
}
