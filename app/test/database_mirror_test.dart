// Rules the app repeats from the database (N.141): each is read from
// supabase/schema.sql (and the photo examiner's codes from
// tool/photo_examine.py), so a migration that changes one side fails here
// until the other follows. As districts_test.dart does for the districts.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:motorcycle_deal_tracker/core/localization/localizations.dart';
import 'package:motorcycle_deal_tracker/features/collector_status/presentation/collection_text.dart';
import 'package:motorcycle_deal_tracker/features/favourites/presentation/similar_search.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/entities/listing.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/colour_text.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/photo_hints_text.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/score_explanation.dart';
import 'package:motorcycle_deal_tracker/features/settings/domain/notification_kind.dart';
import 'package:motorcycle_deal_tracker/features/valuation/presentation/care_sheet_text.dart';
import 'package:motorcycle_deal_tracker/features/valuation/presentation/handover_text.dart';
import 'package:motorcycle_deal_tracker/features/valuation/presentation/import_cost.dart';
import 'package:motorcycle_deal_tracker/features/valuation/presentation/maintenance_guide_text.dart';
import 'package:motorcycle_deal_tracker/features/valuation/presentation/maintenance_text.dart';
import 'package:motorcycle_deal_tracker/features/valuation/presentation/owned_bike_text.dart';
import 'package:motorcycle_deal_tracker/features/valuation/presentation/ownership_cost.dart';

final _schema = File('../supabase/schema.sql').readAsStringSync();

/// The body of the database function [name], between its `$$` (or `$_$`).
String _body(String name) {
  final match = RegExp(
    'CREATE FUNCTION public\\.${RegExp.escape(name)}\\('
    // pg_dump quotes a body that holds a dollar sign with $_$.
    r'[\s\S]*?AS \$(\w*)\$([\s\S]*?)\$\1\$;',
  ).firstMatch(_schema);
  expect(match, isNotNull, reason: 'public.$name is in schema.sql');
  return match!.group(2)!;
}

void main() {
  test("the guides are model_videos' guide names (N.164)", () {
    final check = RegExp(
      r'CONSTRAINT model_videos_guide_check CHECK \(\(guide = ANY \(ARRAY\[([^\]]*)\]',
    ).firstMatch(_schema);
    expect(check, isNotNull);
    final names = {
      for (final m in RegExp(r"'([^']+)'::text").allMatches(check!.group(1)!))
        m.group(1),
    };
    expect({for (final g in MaintenanceGuide.values) g.name}, names);
  });

  test('the notification kinds are notification_preferences\' (N.207)', () {
    final check = RegExp(
      r'CONSTRAINT notification_preferences_kinds CHECK \(\(muted <@ ARRAY\[([^\]]*)\]',
    ).firstMatch(_schema);
    expect(check, isNotNull);
    final codes = [
      for (final m in RegExp(r"'([^']+)'::text").allMatches(check!.group(1)!))
        m.group(1),
    ];
    expect([for (final kind in NotificationKind.values) kind.code], codes);
  });

  test("the maintenance jobs are owned_bike_services' (N.208)", () {
    final check = RegExp(
      r'CONSTRAINT owned_bike_services_job CHECK \(\(job = ANY \(ARRAY\[([^\]]*)\]',
    ).firstMatch(_schema);
    expect(check, isNotNull);
    final codes = [
      for (final m in RegExp(r"'([^']+)'::text").allMatches(check!.group(1)!))
        m.group(1),
    ];
    expect([for (final kind in MaintenanceKind.values) kind.code], codes);
  });

  test("the service log's limits are owned_bike_services' (N.208)", () {
    for (final limit in [
      'km >= 0) AND (km <= 500000)',
      'cost >= (0)::numeric) AND (cost <= (100000)::numeric)',
      'char_length(workshop) <= 80',
      'char_length(note) <= 500',
    ]) {
      expect(_schema, contains(limit), reason: limit);
    }
    ServiceDraft? parse({String km = '', String cost = '', String text = ''}) =>
        parseService(
          job: .service,
          doneOn: DateTime(2026, 12, 5),
          km: km,
          cost: cost,
          workshop: text,
          note: text,
        );
    expect(parse(km: '500000'), isNotNull);
    expect(parse(km: '500001'), isNull);
    expect(parse(cost: '100000'), isNotNull);
    expect(parse(cost: '100001'), isNull);
    final long = parse(text: 'x' * 600);
    expect(long?.workshop, hasLength(80));
    expect(long?.note, hasLength(500));
  });

  test("the manuals' sites are motorcycles_manual_url's (N.163, N.168)", () {
    for (final column in ['manual_url', 'e_clutch_manual_url']) {
      final check = RegExp(
        'CONSTRAINT motorcycles_$column CHECK '
        r"\(\("
        '$column'
        r" ~ '\^https://\(([^)]*)\)/'",
      ).firstMatch(_schema);
      expect(check, isNotNull, reason: column);
      final hosts = {
        for (final host in check!.group(1)!.split('|'))
          host.replaceAll(r'\.', '.'),
      };
      expect(manualHosts, hosts, reason: column);
    }
  });

  test("the next run's hours are collection_due's", () {
    final array = RegExp(r'array\[([^\]]*)\]')
        .firstMatch(_body('collection_due'));
    expect(array, isNotNull);
    final hours = {
      for (final hour in array!.group(1)!.split(',')) int.parse(hour.trim()),
    };
    expect(collectionHours, hours);
  });

  test("the equipment labels are listing_extras' codes", () {
    final rules = RegExp(
      r'rules\(code, pattern\) as \(\s*values([\s\S]*)\n  \)\n  select',
    ).firstMatch(_body('listing_extras'));
    expect(rules, isNotNull);
    final codes = {
      for (final m in RegExp(
        r"^\s+\('([a-z_0-9]+)',",
        multiLine: true,
      ).allMatches(rules!.group(1)!))
        m.group(1)!,
    };
    expect(codes, hasLength(greaterThan(10)));
    expect(extraLabels().keys.toSet(), codes);
  });

  test("the colour labels are colour_code's codes", () {
    final codes = {
      for (final m in RegExp(
        r"\('[a-z]+', '([a-z]+)'\)",
      ).allMatches(_body('colour_code')))
        m.group(1)!,
    };
    expect(codes, hasLength(greaterThan(5)));
    expect(colourLabels().keys.toSet(), codes);
  });

  test("the ISV bands are motorcycle_isv's", () {
    final isv = _body('motorcycle_isv');
    final bands = <({int? maxCc, double euros})>[
      for (final m in RegExp(
        r'when p_engine_cc <= (\d+) then ([\d.]+)',
      ).allMatches(isv))
        (maxCc: int.parse(m.group(1)!), euros: double.parse(m.group(2)!)),
      (
        maxCc: null,
        euros: double.parse(RegExp(r'else ([\d.]+)').firstMatch(isv)![1]!),
      ),
    ];
    expect(bands, hasLength(greaterThan(3)));
    expect(isvBands, bands);
  });

  test("a placeholder price is the database's asking_price", () {
    final limit = RegExp(r'l\.price >= ([\d.]+)')
        .firstMatch(_body('asking_price'));
    expect(limit, isNotNull);
    expect(minRealPrice, double.parse(limit!.group(1)!));
  });

  test("the normal yearly mileage is expected_mileage's", () {
    final rule = RegExp(
      r'FUNCTION public\.expected_mileage\([^)]*p_km_per_year integer DEFAULT (\d+)',
    ).firstMatch(_schema);
    expect(rule, isNotNull);
    expect(normalKmPerYear, int.parse(rule!.group(1)!));
  });

  test("a gone favourite's search is prune_gone_favourites' (N.84, N.228)", () {
    final prune = _body('prune_gone_favourites');
    final price = RegExp(
      r'asking_price\(l\) \* \(1 \+ ([\d.]+)\)\) / (\d+)\.0\s*\) \* (\d+)',
    ).firstMatch(prune);
    final km = RegExp(
      r'l\.mileage \* ([\d.]+)\), (\d+)\)\)\s*/ (\d+)\.0\s*\) \* (\d+)\)',
    ).firstMatch(prune);
    expect(price, isNotNull);
    expect(km, isNotNull);
    expect(similarPriceMargin, double.parse(price!.group(1)!));
    expect([price.group(2), price.group(3)], ['250', '250']);
    expect(similarMileageShare, double.parse(km!.group(1)!));
    expect(similarMileageMinimum, int.parse(km.group(2)!));
    expect([km.group(3), km.group(4)], ['1000', '1000']);
    expect(prune, contains('l.year - 1 as min_year'));
    expect(prune, contains('l.year + 1 as max_year'));
    // The name, in both languages, as the button's suggestion.
    expect(
      prune,
      contains(
        "when 'en' then '${AppLanguage.english.messages.similarSearchName(bike: '')}' "
        "else '${AppLanguage.portuguese.messages.similarSearchName(bike: '')}'",
      ),
    );
  });

  test("the bikes' reminders are the cards' rules (N.230)", () {
    // Sports bikes: per brand, the same pattern on the squeezed name.
    final sport = _body('is_sport_bike');
    expect(sport, contains("'[[:space:]_-]'"));
    expect(
      {
        for (final m in RegExp(
          r"when '([^']+)' then n\.name ~ '([^']+)'",
        ).allMatches(sport))
          m.group(1)!: m.group(2)!,
      },
      {for (final e in sportModels.entries) e.key: e.value.pattern},
    );

    // The intervals: each engine size's table, the months, the sports
    // bikes' tyres.
    final intervals = _body('maintenance_intervals');
    final tables = [
      for (final m in RegExp(
        r'\((\d+|null), (\d+), (\d+), (\d+), (\d+)\)',
      ).allMatches(intervals))
        [for (var i = 1; i <= 5; i++) m.group(i)],
    ];
    List<String> row(String maxCc, RunningCostTable t) => [
      maxCc,
      '${t.serviceIntervalKm}',
      '${t.tyreLifeKm}',
      '${t.chainLifeKm}',
      '${t.valveCheckKm}',
    ];
    expect(tables, [
      row('400', smallBikeCosts),
      row('800', middleBikeCosts),
      row('null', largeBikeCosts),
    ]);
    expect(intervals, contains('coalesce(p_engine_cc, 800)'));
    expect(intervals, contains('t.tyres_km * $sportTyreLifeFactor'));
    expect(
      intervals,
      contains(
        "('service', coalesce(p_service_km, t.service_km), ${maintenanceMonths(MaintenanceKind.service)})",
      ),
    );
    expect(
      intervals,
      contains(
        "('brake_fluid', null, ${maintenanceMonths(MaintenanceKind.brakeFluid)})",
      ),
    );
    expect(
      intervals,
      contains(
        'else t.tyres_km end, ${maintenanceMonths(MaintenanceKind.tyres)})',
      ),
    );
    expect(maintenanceMonths(MaintenanceKind.valveCheck), isNull);
    expect(maintenanceMonths(MaintenanceKind.chain), isNull);

    // Near: the last tenth of either interval (maintenanceSoon).
    final due = _body('owned_bike_jobs_due');
    expect(due, contains('f.in_km * 10 <= f.every_km'));
    expect(due, contains('f.in_days * 10 <= f.every_days'));

    // The registration: its days, and the week before its deadline.
    final pending = _body('pending_bike_reminders');
    expect(pending, contains('b.bought_on + $registrationDays as deadline'));
    expect(pending, contains('r.deadline - $handoverDeadlineNearDays'));
  });

  test("the owner's pace is owned_bike_pace's (N.206)", () {
    final pace = _body('owned_bike_pace');
    final days = RegExp(r'p_odometer_read_on - p_bought_on >= (\d+)')
        .firstMatch(pace);
    final cap = RegExp(r'\), (\d+)\)::integer').firstMatch(pace);
    expect(days, isNotNull);
    expect(cap, isNotNull);
    expect(paceMinDays, int.parse(days!.group(1)!));
    expect(paceMaxKm, int.parse(cap!.group(1)!));
    expect(
      _body('owned_bike_odometer'),
      contains('/ 365.25) / $mileageStep) * $mileageStep)'),
    );
  });

  test('every photo hint the examiner or the classifier gives has words', () {
    final examiner = File('../tool/photo_examine.py').readAsStringSync();
    final codes = {
      for (final m in RegExp(
        r"^    \('([a-z_]+)', \(",
        multiLine: true,
      ).allMatches(examiner))
        m.group(1)!,
    };
    expect(codes, containsAll(['ok', 'other', 'crashed']));
    // ok and other are the alternatives, never shown (photo_hint_codes).
    expect(_body('photo_hint_codes'), contains("not in ('ok', 'other')"));
    expect(_schema, contains("'learned'"));
    for (final code in {
      ...codes.difference({'ok', 'other'}),
      'learned',
    }) {
      expect(photoHintLabel(code), isNotNull, reason: code);
    }
    expect(photoHintLabel('ok'), isNull);
    expect(photoHintLabel('other'), isNull);
  });
}
