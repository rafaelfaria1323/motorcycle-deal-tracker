import 'package:equatable/equatable.dart';

/// One feature's uses in the last 7 and 30 days, and how many sessions
/// used it in the last 30.
class const FeatureUses({
  required final String feature,
  required final int uses7,
  required final int uses30,
  required final int accounts30,
}) extends Equatable {
  @override
  List<Object?> get props => [feature, uses7, uses30, accounts30];
}

/// What `usage_report()` says (16.6, N.193): the accounts, those active
/// in the last 7 and 30 days, the anonymous visitors of the last 30, the
/// sessions that used the app each day (oldest first) and each feature's
/// uses, most used first.
class const UsageReport({
  required final int accounts,
  required final int active7,
  required final int active30,
  required final int visitors30,
  required final List<({DateTime day, int accounts})> daily,
  required final List<FeatureUses> features,
}) extends Equatable {
  factory UsageReport.fromJson(Map<String, dynamic> json) {
    int count(Object? value) => (value as num? ?? 0).toInt();
    return UsageReport(
      accounts: count(json['accounts']),
      active7: count(json['active_7']),
      active30: count(json['active_30']),
      visitors30: count(json['visitors_30']),
      daily: [
        for (final d in json['daily'] as List<dynamic>? ?? const [])
          (
            day: DateTime.parse((d as Map<String, dynamic>)['day'] as String),
            accounts: count(d['accounts']),
          ),
      ],
      features: [
        for (final f in json['features'] as List<dynamic>? ?? const [])
          FeatureUses(
            feature: (f as Map<String, dynamic>)['feature'] as String,
            uses7: count(f['uses_7']),
            uses30: count(f['uses_30']),
            accounts30: count(f['accounts_30']),
          ),
      ],
    );
  }

  @override
  List<Object?> get props => [
    accounts,
    active7,
    active30,
    visitors30,
    daily,
    features,
  ];
}
