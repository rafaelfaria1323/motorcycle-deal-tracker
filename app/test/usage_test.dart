import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:motorcycle_deal_tracker/core/localization/localizations.dart';
import 'package:motorcycle_deal_tracker/features/usage/domain/usage_feature.dart';
import 'package:motorcycle_deal_tracker/features/usage/domain/usage_report.dart';
import 'package:motorcycle_deal_tracker/features/usage/domain/usage_repository.dart';
import 'package:motorcycle_deal_tracker/features/usage/domain/usage_tracker.dart';
import 'package:motorcycle_deal_tracker/features/usage/presentation/usage_text.dart';

class _Repository implements UsageRepository {
  final batches = <Map<String, int>>[];
  bool fail = false;

  @override
  Future<void> record(Map<String, int> uses) async {
    if (fail) throw StateError('offline');
    batches.add(Map.of(uses));
  }

  @override
  Future<UsageReport> report() => throw UnimplementedError();
}

void main() {
  group('usageFeatureForPath', () {
    test('maps each counted screen', () {
      expect(usageFeatureForPath('/deals'), UsageFeature.deals);
      expect(usageFeatureForPath('/deals/abc'), UsageFeature.adPage);
      expect(usageFeatureForPath('/deals/abc/photos'), UsageFeature.adPhotos);
      expect(usageFeatureForPath('/check-ad'), UsageFeature.checkAd);
      expect(usageFeatureForPath('/worth'), UsageFeature.bikeValue);
      expect(usageFeatureForPath('/accuracy'), UsageFeature.accuracy);
      expect(usageFeatureForPath('/sell'), UsageFeature.sellBike);
      expect(usageFeatureForPath('/maintenance-guide'), UsageFeature.guides);
      expect(usageFeatureForPath('/my-bike'), UsageFeature.myBikes);
      expect(usageFeatureForPath('/my-bike/maintenance'), UsageFeature.myBikes);
      expect(
        usageFeatureForPath('/shared-favourites'),
        UsageFeature.sharedList,
      );
    });

    test('leaves out the admins pages, invites and unknown addresses', () {
      for (final path in [
        '/',
        '',
        '/accounts',
        '/collection-status',
        '/usage',
        '/join',
        '/nowhere',
        '/deals/a/b/c',
      ]) {
        expect(usageFeatureForPath(path), isNull, reason: path);
      }
    });

    test('wire names fit the database check', () {
      final pattern = RegExp(r'^[a-z][a-z0-9_]{1,39}$');
      for (final feature in UsageFeature.values) {
        expect(pattern.hasMatch(feature.wire), isTrue, reason: feature.wire);
        expect(UsageFeature.fromWire(feature.wire), feature);
      }
      expect(
        UsageFeature.values.map((f) => f.wire).toSet().length,
        UsageFeature.values.length,
      );
    });
  });

  group('UsageTracker', () {
    test('counts, then sends one batch', () async {
      final repository = _Repository();
      final tracker =
          UsageTracker(repository, interval: const Duration(hours: 1))
            ..count(UsageFeature.appOpen)
            ..count(UsageFeature.appOpen)
            ..countPath('/deals')
            ..countPath('/deals')
            ..countPath('/deals/1')
            ..countPath('/usage');
      await tracker.flush();
      expect(repository.batches, [
        {'app_open': 2, 'deals': 1, 'ad_page': 1},
      ]);
      await tracker.flush();
      expect(repository.batches, hasLength(1), reason: 'nothing to send');
      tracker.dispose();
    });

    test('keeps the counts when sending fails', () async {
      final repository = _Repository()..fail = true;
      final tracker = UsageTracker(
        repository,
        interval: const Duration(hours: 1),
      )..count(UsageFeature.compare);
      await tracker.flush();
      expect(repository.batches, isEmpty);
      repository.fail = false;
      tracker.count(UsageFeature.compare);
      await tracker.flush();
      expect(repository.batches, [
        {'compare': 2},
      ]);
      tracker.dispose();
    });

    test('an account change drops the counts not sent', () async {
      final repository = _Repository();
      final changes = StreamController<void>();
      final tracker = UsageTracker(
        repository,
        interval: const Duration(hours: 1),
        accountChanges: changes.stream,
      )..count(UsageFeature.deals);
      changes.add(null);
      await Future<void>.delayed(Duration.zero);
      tracker.count(UsageFeature.alerts);
      await tracker.flush();
      expect(repository.batches, [
        {'alerts': 1},
      ]);
      tracker.dispose();
      await changes.close();
    });

    test('a return to the same address counts again after another', () async {
      final repository = _Repository();
      final tracker =
          UsageTracker(repository, interval: const Duration(hours: 1))
            ..countPath('/deals')
            ..countPath('/deals/1')
            ..countPath('/deals');
      await tracker.flush();
      expect(repository.batches.single, {'deals': 2, 'ad_page': 1});
      tracker.dispose();
    });
  });

  group('UsageReport', () {
    final report = UsageReport.fromJson(const {
      'accounts': 3,
      'active_7': 2,
      'active_30': 3,
      'visitors_30': 1,
      'daily': [
        {'day': '2026-12-02', 'accounts': 4},
        {'day': '2026-12-03', 'accounts': 2},
      ],
      'features': [
        {'feature': 'deals', 'uses_7': 10, 'uses_30': 40, 'accounts_30': 3},
        {'feature': 'future_tool', 'uses_7': 0, 'uses_30': 1, 'accounts_30': 1},
      ],
    });

    test('reads the report', () {
      expect(report.accounts, 3);
      expect(report.active7, 2);
      expect(report.visitors30, 1);
      expect(report.daily.last, (day: DateTime(2026, 12, 3), accounts: 2));
      expect(
        report.features.first,
        const FeatureUses(
          feature: 'deals',
          uses7: 10,
          uses30: 40,
          accounts30: 3,
        ),
      );
    });

    test('an empty report reads as zeros', () {
      final empty = UsageReport.fromJson(const {});
      expect(empty.accounts, 0);
      expect(empty.daily, isEmpty);
      expect(empty.features, isEmpty);
      expect(
        usageDailySummary(empty, language: AppLanguage.english),
        'Today 0; at most 0 in a day',
      );
    });

    test('text in both languages', () {
      expect(
        usageDailySummary(report, language: AppLanguage.portuguese),
        'Hoje 2; no máximo 4 num dia',
      );
      expect(
        usageFeatureLine(report.features.first, language: AppLanguage.english),
        'Uses: 40 (last 7 days: 10); accounts: 3; '
        'average per account: 13.3',
      );
      expect(
        usageFeatureLine(
          const FeatureUses(
            feature: 'deals',
            uses7: 0,
            uses30: 0,
            accounts30: 0,
          ),
          language: AppLanguage.portuguese,
        ),
        'Utilizações: 0 (últimos 7 dias: 0); contas: 0; média por conta: 0,0',
      );
      expect(
        usageFeatureLabel('deals', language: AppLanguage.portuguese),
        AppLanguage.portuguese.messages.deals,
      );
      expect(
        usageFeatureLabel('ad_page', language: AppLanguage.english),
        'Ad page',
      );
      expect(
        usageFeatureLabel('future_tool', language: AppLanguage.english),
        'future_tool',
      );
    });
  });
}
