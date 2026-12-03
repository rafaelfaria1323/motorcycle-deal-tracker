import 'usage_report.dart';

abstract interface class UsageRepository {
  /// Adds [uses] (wire name to count) to the signed-in session's day.
  Future<void> record(Map<String, int> uses);

  /// The totals (admins only).
  Future<UsageReport> report();
}
