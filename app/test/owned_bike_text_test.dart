import 'package:flutter_test/flutter_test.dart';
import 'package:motorcycle_deal_tracker/core/formatting/formatters.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/entities/catalog_model.dart';
import 'package:motorcycle_deal_tracker/features/valuation/data/repositories/supabase_owned_bikes_repository.dart';
import 'package:motorcycle_deal_tracker/features/valuation/domain/entities/bike_value.dart';
import 'package:motorcycle_deal_tracker/features/valuation/domain/entities/guide_video.dart';
import 'package:motorcycle_deal_tracker/features/valuation/domain/entities/owned_bike.dart';
import 'package:motorcycle_deal_tracker/features/valuation/presentation/owned_bike_text.dart';
import 'package:motorcycle_deal_tracker/features/valuation/presentation/ownership_cost.dart';

OwnedBikeDraft _bike({int? km = 12000, int? paid = 5600, DateTime? on}) =>
    OwnedBikeDraft(
      motorcycleId: 'mt07',
      year: 2021,
      boughtOn: on ?? DateTime(2026, 1, 1),
      pricePaid: paid,
      mileageAtPurchase: km,
    );

String _price(double v) => Formatters.price(v);
String _km(int v) => Formatters.mileage(v);

CatalogModel _model(String id, String brand, String model) => CatalogModel(
  id: id,
  brand: brand,
  model: model,
  minYear: 2020,
  isTracked: false,
);

void main() {
  group('ownedBikeModels (N.170)', () {
    final catalog = [
      _model('r7', 'Yamaha', 'R7'),
      _model('cb650r', 'Honda', 'CB650R'),
      _model('mt07', 'Yamaha', 'MT-07'),
    ];

    test('the whole catalog, followed or not, by name', () {
      expect(ownedBikeModels(catalog), [
        (id: 'cb650r', name: 'Honda CB650R'),
        (id: 'mt07', name: 'Yamaha MT-07'),
        (id: 'r7', name: 'Yamaha R7'),
      ]);
    });

    test("keeps the bike's own model once", () {
      expect(
        ownedBikeModels(catalog, current: (id: 'mt07', name: 'Yamaha MT-07')),
        hasLength(3),
      );
      expect(
        ownedBikeModels(const [], current: (id: 'cb650', name: 'Honda CB 650')),
        [(id: 'cb650', name: 'Honda CB 650')],
      );
    });
  });

  group('mileageNow', () {
    test('adds the km a year for the time since, to the nearest 100', () {
      // Half a year (182 days) at 5 000 km a year: about 2 500.
      expect(
        mileageNow(_bike(), kmPerYear: 5000, today: DateTime(2026, 7, 2)),
        14500,
      );
    });

    test('the km at purchase on the day, or a date still to come', () {
      expect(
        mileageNow(_bike(), kmPerYear: 5000, today: DateTime(2026, 1, 1)),
        12000,
      );
      expect(
        mileageNow(_bike(), kmPerYear: 5000, today: DateTime(2025, 12, 1)),
        12000,
      );
    });

    test('unknown without the km at purchase', () {
      expect(
        mileageNow(
          _bike(km: null),
          kmPerYear: 5000,
          today: DateTime(2027, 1, 1),
        ),
        isNull,
      );
    });
  });

  group('odometer readings (N.206)', () {
    // Bought on 1/1/2026 with 12 000 km; 3 000 km ridden by 1/10 (273
    // days): 4 014 km a year.
    final reading = (km: 15000, on: DateTime(2026, 10, 1));

    test("the owner's own pace from purchase to the reading", () {
      expect(ridingPace(_bike(), reading), 4014);
    });

    test('no pace without the km at purchase, under it or too soon', () {
      expect(ridingPace(_bike(km: null), reading), isNull);
      expect(ridingPace(_bike(km: 16000), reading), isNull);
      expect(
        ridingPace(_bike(), (km: 12500, on: DateTime(2026, 2, 1))),
        isNull,
      );
      expect(
        ridingPace(_bike(), (km: 12600, on: DateTime(2026, 3, 2))),
        isNotNull,
        reason: '60 days are enough',
      );
    });

    test('at most $paceMaxKm km a year', () {
      expect(
        ridingPace(_bike(km: 0), (km: 400000, on: DateTime(2026, 3, 2))),
        paceMaxKm,
      );
    });

    test('the reading itself on its day, and before it', () {
      expect(
        mileageNow(
          _bike(),
          kmPerYear: 5000,
          today: DateTime(2026, 10, 1, 18),
          reading: reading,
        ),
        15000,
      );
      expect(
        mileageNow(
          _bike(),
          kmPerYear: 5000,
          today: DateTime(2026, 9, 1),
          reading: reading,
        ),
        15000,
      );
      expect(mileageIsRead(reading, DateTime(2026, 10, 1, 23)), isTrue);
      expect(mileageIsRead(reading, DateTime(2026, 10, 2)), isFalse);
      expect(mileageIsRead(null, DateTime(2026, 10, 1)), isFalse);
    });

    test("then the owner's pace for the days since, to 100", () {
      // 92 days at 4 014 km a year: 1 010 more.
      expect(
        mileageNow(
          _bike(),
          kmPerYear: 5000,
          today: DateTime(2027, 1, 1),
          reading: reading,
        ),
        16000,
      );
    });

    test('or the km a year when the pace is not known', () {
      // 92 days at 5 000 km a year: 1 259 more.
      expect(
        mileageNow(
          _bike(km: null),
          kmPerYear: 5000,
          today: DateTime(2027, 1, 1),
          reading: reading,
        ),
        16300,
      );
    });

    test('the km line', () {
      expect(mileageNowText(15000, read: true), '${_km(15000)} hoje');
      expect(mileageNowText(16000, read: false), 'Cerca de ${_km(16000)} hoje');
      expect(
        mileageNowText(15000, read: true, language: .english),
        '${Formatters.mileage(15000, language: .english)} today',
      );
    });

    test('what the km come from', () {
      String source(OwnedBikeDraft bike, {OdometerReading? reading}) =>
          mileageSourceText(
            bike,
            kmPerYear: 5000,
            today: DateTime(2027, 1, 1),
            reading: reading,
          );
      expect(
        source(_bike(), reading: reading),
        'Desde os ${_km(15000)} lidos a 01/10/2026, ao seu ritmo de '
        '${_km(4014)} por ano',
      );
      expect(
        source(_bike(km: null), reading: reading),
        'Desde os ${_km(15000)} lidos a 01/10/2026, a ${_km(5000)} por ano '
        '(o custo de ter uma mota)',
      );
      expect(
        source(_bike(), reading: (km: 15000, on: DateTime(2027, 1, 1))),
        'Lidos hoje no conta-quilómetros',
      );
      expect(
        source(_bike()),
        'Pelos km na compra e ${_km(5000)} por ano (o custo de ter uma mota)',
      );
      expect(
        source(_bike(km: null)),
        'Indique os km para ver as próximas manutenções',
      );
    });

    test('the km typed, within the limits', () {
      expect(parseOdometer('15 000', atPurchase: 12000), (
        km: 15000,
        problem: null,
      ));
      expect(parseOdometer('15.000'), (km: 15000, problem: null));
      expect(parseOdometer('0'), (km: 0, problem: null));
      expect(parseOdometer(''), (km: null, problem: OdometerProblem.invalid));
      expect(parseOdometer('15k'), (
        km: null,
        problem: OdometerProblem.invalid,
      ));
      expect(parseOdometer('500001'), (
        km: null,
        problem: OdometerProblem.invalid,
      ));
      expect(parseOdometer('11999', atPurchase: 12000), (
        km: null,
        problem: OdometerProblem.belowPurchase,
      ));
    });

    test('a row with a reading, and the reading as a row', () {
      Map<String, dynamic> row({Object? km, Object? on}) => {
        'id': 'b1',
        'motorcycle_id': 'mt07',
        'year': 2021,
        'bought_on': '2026-01-01',
        'odometer_km': km,
        'odometer_read_on': on,
        'motorcycles': {'brand': 'Yamaha', 'model': 'MT-07'},
      };
      expect(ownedBikeFrom(row(km: 15000, on: '2026-10-01')).odometer, (
        km: 15000,
        on: DateTime(2026, 10, 1),
      ));
      expect(ownedBikeFrom(row()).odometer, isNull);
      expect(odometerRow(15000, DateTime(2026, 10, 1, 18)), {
        'odometer_km': 15000,
        'odometer_read_on': '2026-10-01',
      });
      expect(
        SupabaseOwnedBikesRepository.columns,
        contains('odometer_km, odometer_read_on'),
      );
    });
  });

  group('purchaseText', () {
    test('says what is known', () {
      expect(
        purchaseText(_bike(km: null, paid: null)),
        'Comprada em 01/01/2026',
      );
      expect(
        purchaseText(_bike(km: null)),
        'Comprada em 01/01/2026 por ${_price(5600)}',
      );
      expect(
        purchaseText(_bike()),
        'Comprada em 01/01/2026 por ${_price(5600)}, com ${_km(12000)}',
      );
      expect(
        purchaseText(_bike(paid: null), language: .english),
        'Bought on 01/01/2026, with ${Formatters.mileage(12000, language: .english)}',
      );
    });
  });

  group('value against what was paid', () {
    const worth = BikeValue(comparableCount: 8, estimate: 5400);

    test('no change without an estimate or a price', () {
      expect(valueChange(const BikeValue(comparableCount: 1), 5600), isNull);
      expect(valueChange(worth, null), isNull);
      expect(valueChange(worth, 0), isNull);
    });

    test('below, above and about the same', () {
      final below = valueChange(worth, 6000)!;
      expect(below.change, -600);
      expect(below.share, closeTo(-0.1, 1e-9));
      expect(
        valueChangeText(below),
        '${_price(600)} (${Formatters.percent(10, decimals: 1)}) abaixo do que pagou',
      );
      final above = valueChange(worth, 5000)!;
      expect(valueChangeText(above), contains('acima do que pagou'));
      expect(
        valueChangeText(valueChange(worth, 5420)!),
        'Mais ou menos o que pagou',
      );
    });

    test('value today, or why it is not known', () {
      expect(valueTodayText(worth), 'Vale hoje cerca de ${_price(5400)}');
      expect(
        valueTodayText(const BikeValue(comparableCount: 1)),
        startsWith('Ainda sem anúncios'),
      );
    });
  });

  group('nextMaintenance', () {
    test('the next multiple of each interval, soonest first', () {
      final due = nextMaintenance(14500, smallBikeCosts);
      expect(due.map((d) => d.kind), [
        MaintenanceKind.service,
        MaintenanceKind.valveCheck,
      ]);
      expect(due.first.atKm, 18000);
      expect(due.first.inKm, 3500);
      expect(due.last.atKm, 24000);
      expect(due.last.cost, smallBikeCosts.valveCheck);
    });

    test('right on an interval is due now, its bar full', () {
      final due = nextMaintenance(24000, smallBikeCosts);
      expect(due.every((d) => d.inKm == 0), isTrue);
      expect(maintenanceLeftText(due.first), 'já');
      expect(maintenanceProgress(due.first), 1);
      expect(maintenanceSoon(due.first), isTrue);
    });

    test('names the job, the km left and when (N.177)', () {
      final due = nextMaintenance(14500, smallBikeCosts).first;
      expect(maintenanceName(due), 'Revisão');
      expect(maintenanceLeftText(due), 'faltam ${_km(3500)}');
      expect(
        maintenanceDetailText(due),
        'aos ${_km(18000)} · cerca de ${roughPrice(smallBikeCosts.service)}',
      );
      expect(
        maintenanceLeftText(due, language: .english),
        '${Formatters.mileage(3500, language: .english)} to go',
      );
    });

    test('the bar: the interval ridden, amber in its last tenth', () {
      final every = smallBikeCosts.serviceIntervalKm;
      final fresh = nextMaintenance(
        1,
        smallBikeCosts,
      ).firstWhere((d) => d.kind == MaintenanceKind.service);
      expect(fresh.everyKm, every);
      expect(maintenanceProgress(fresh), closeTo(1 / every, 1e-9));
      expect(maintenanceSoon(fresh), isFalse);

      final close = nextMaintenance(
        every - every ~/ 10,
        smallBikeCosts,
      ).firstWhere((d) => d.kind == MaintenanceKind.service);
      expect(maintenanceProgress(close), closeTo(0.9, 0.001));
      expect(maintenanceSoon(close), isTrue);

      final notYet = nextMaintenance(
        every - every ~/ 10 - 1,
        smallBikeCosts,
      ).firstWhere((d) => d.kind == MaintenanceKind.service);
      expect(maintenanceSoon(notYet), isFalse);
    });
  });

  group('parseOwnedBike', () {
    final on = DateTime(2026, 11, 12, 15, 30);
    OwnedBikeDraft? parse({
      String year = '2021',
      String price = '',
      String mileage = '',
    }) => parseOwnedBike(
      motorcycleId: 'mt07',
      year: year,
      price: price,
      mileage: mileage,
      boughtOn: on,
      listingId: 'ad',
    );

    test('reads separators and keeps the day only', () {
      final bike = parse(price: '5 600', mileage: '12.000')!;
      expect(bike.pricePaid, 5600);
      expect(bike.mileageAtPurchase, 12000);
      expect(bike.boughtOn, DateTime(2026, 11, 12));
      expect(bike.listingId, 'ad');
    });

    test('price and km may stay blank, the year may not', () {
      expect(parse()!.pricePaid, isNull);
      expect(parse(year: ''), isNull);
    });

    test('keeps the E-Clutch switch (N.168)', () {
      final bike = parseOwnedBike(
        motorcycleId: 'cb650r',
        year: '2025',
        price: '',
        mileage: '',
        boughtOn: on,
        eClutch: true,
      );
      expect(bike?.eClutch, isTrue);
      expect(parse()!.eClutch, isFalse);
    });

    test('refuses what the database would', () {
      expect(parse(year: '1949'), isNull);
      expect(parse(year: '2028'), isNull);
      expect(parse(year: '2027'), isNotNull);
      expect(parse(price: '200001'), isNull);
      expect(parse(price: '5600€'), isNull);
      expect(parse(mileage: '500001'), isNull);
      expect(parse(mileage: '-5'), isNull);
    });
  });

  group('owned_bikes rows', () {
    test('a row with its model', () {
      final bike = ownedBikeFrom({
        'id': 'b1',
        'motorcycle_id': 'mt07',
        'listing_id': null,
        'year': 2021,
        'price_paid': 5600,
        'mileage_at_purchase': null,
        'bought_on': '2026-03-04',
        'motorcycles': {
          'brand': 'Yamaha',
          'model': 'MT-07',
          'engine_cc_min': 680,
          'engine_cc_max': 700,
          'service_interval_km': 10000,
        },
      });
      expect(bike.name, 'Yamaha MT-07');
      expect(bike.engineCc, 690);
      expect(bike.maintenance?.serviceIntervalKm, 10000);
      expect(bike.purchase, _bike(km: null, on: DateTime(2026, 3, 4)));
    });

    test('the monthly values, the latest first', () {
      final bike = ownedBikeFrom({
        'id': 'b1',
        'motorcycle_id': 'mt07',
        'year': 2021,
        'bought_on': '2026-03-04',
        'motorcycles': {'brand': 'Yamaha', 'model': 'MT-07'},
        'owned_bike_values': [
          {'month': '2026-10-01', 'value': 5550},
          {'month': '2026-11-01', 'value': 5432.5},
        ],
      });
      expect(bike.values.map((v) => v.month), [
        DateTime(2026, 11, 1),
        DateTime(2026, 10, 1),
      ]);
      expect(bike.values.first.value, 5432.5);
      expect(monthlyValuesFrom(null), isEmpty);
    });

    test("its model's guide videos (N.164)", () {
      final bike = ownedBikeFrom({
        'id': 'b1',
        'motorcycle_id': 'mt07',
        'year': 2021,
        'bought_on': '2026-03-04',
        'motorcycles': {
          'brand': 'Yamaha',
          'model': 'MT-07',
          'model_videos': [
            {
              'guide': 'oil',
              'language': 'pt',
              'video_id': 'aaaaaaaaaaa',
              'title': 'Mudar o óleo',
              'channel': 'Garagem',
              'duration_seconds': 725,
            },
            // A search that found none.
            {
              'guide': 'chain',
              'language': 'en',
              'video_id': null,
              'title': null,
            },
          ],
        },
      });
      expect(bike.videos, const [
        GuideVideo(
          guide: 'oil',
          language: 'pt',
          videoId: 'aaaaaaaaaaa',
          title: 'Mudar o óleo',
          channel: 'Garagem',
          durationSeconds: 725,
        ),
      ]);
      expect(guideVideosFrom(null), isEmpty);
    });

    test('the recalls of its model (N.87)', () {
      final bike = ownedBikeFrom({
        'id': 'b1',
        'motorcycle_id': 'mt07',
        'year': 2021,
        'bought_on': '2026-03-04',
        'motorcycles': {'brand': 'Yamaha', 'model': 'MT-07'},
        'recalls': [
          {
            'case_number': 'A12/001',
            'published_on': '2026-11-10',
            'name': 'MT-07',
            'alert_url': 'https://ec.europa.eu/x',
            'applies': true,
            'recall_code': '3P0',
          },
          {
            'case_number': 'A12/002',
            'published_on': '2026-11-10',
            'name': 'MT-07',
            'alert_url': 'https://ec.europa.eu/y',
            'applies': false,
          },
        ],
      });
      expect(bike.recalls.map((r) => (r.caseNumber, r.applies)), [
        ('A12/001', true),
        ('A12/002', false),
      ]);
      expect(bike.recalls.first.recallCode, '3P0');
      expect(
        ownedBikeFrom({
          'id': 'b1',
          'motorcycle_id': 'mt07',
          'year': 2021,
          'bought_on': '2026-03-04',
          'motorcycles': {'brand': 'Yamaha', 'model': 'MT-07'},
        }).recalls,
        isEmpty,
      );
      expect(SupabaseOwnedBikesRepository.columns, endsWith(', recalls'));
    });

    test('a draft as a row', () {
      expect(ownedBikeRow(_bike(on: DateTime(2026, 3, 4))), {
        'motorcycle_id': 'mt07',
        'listing_id': null,
        'year': 2021,
        'price_paid': 5600,
        'mileage_at_purchase': 12000,
        'bought_on': '2026-03-04',
        'e_clutch': false,
      });
    });

    test('a bike with the E-Clutch, its manual and figures (N.168)', () {
      Map<String, dynamic> row({required bool eClutch}) => {
        'id': 'b1',
        'motorcycle_id': 'cb650r',
        'year': 2026,
        'bought_on': '2026-03-04',
        'e_clutch': eClutch,
        'motorcycles': {
          'brand': 'Honda',
          'model': 'CB650R',
          'e_clutch_from': 2024,
          'clutch_play_min_mm': 10,
          'clutch_play_max_mm': 20,
          'manual_url': 'https://www.hondamotopub.com/om/HMEPt/CB650R/2024',
          'e_clutch_manual_url':
              'https://www.hondamotopub.com/om/HMEPt/CB650RAC/2024',
        },
      };
      final bike = ownedBikeFrom(row(eClutch: true));
      expect(bike.purchase.eClutch, isTrue);
      expect(bike.eClutchFrom, 2024);
      expect(bike.careSheet?.eClutch, isTrue);
      expect(bike.careSheet?.clutchPlayMaxMm, 20);
      expect(bike.careSheet?.manualUrl, endsWith('/CB650RAC/2024'));
      expect(ownedBikeTitle(bike), 'Honda CB650R E-Clutch 2026');
      final plain = ownedBikeFrom(row(eClutch: false));
      expect(plain.careSheet?.eClutch, isFalse);
      expect(plain.careSheet?.manualUrl, endsWith('/CB650R/2024'));
      expect(ownedBikeTitle(plain), 'Honda CB650R 2026');
      expect(
        SupabaseOwnedBikesRepository.columns,
        allOf(contains('e_clutch, motorcycles('), contains('e_clutch_from')),
      );
    });

    test('the models with the E-Clutch', () {
      expect(
        eClutchModelsFrom([
          {'id': 'cb650r', 'e_clutch_from': 2024},
          {'id': 'mt07', 'e_clutch_from': null},
        ]),
        {'cb650r': 2024},
      );
    });
  });

  group('eClutchOffered', () {
    test('from the first model year on, every year after (N.168)', () {
      expect(eClutchOffered(2024, '2024'), isTrue);
      expect(eClutchOffered(2024, '2026'), isTrue);
      expect(eClutchOffered(2024, '2031'), isTrue);
      expect(eClutchOffered(2024, '2023'), isFalse);
      expect(eClutchOffered(null, '2026'), isFalse);
      expect(eClutchOffered(2024, ''), isFalse);
      expect(eClutchOffered(2024, 'abc'), isFalse);
    });
  });

  group('monthlyValueLines', () {
    MonthlyValue month(int m, double value) =>
        (month: DateTime(2026, m, 1), value: value);

    test('each month with its change from the month before', () {
      expect(monthlyValueLines([month(11, 5432), month(10, 5550)]), [
        '11/2026: cerca de ${_price(5430)} (−${_price(120)})',
        '10/2026: cerca de ${_price(5550)}',
      ]);
      expect(
        monthlyValueLines([month(11, 5600), month(10, 5550)]).first,
        '11/2026: cerca de ${_price(5600)} (+${_price(50)})',
      );
    });

    test('no change under 10 €, and English', () {
      expect(
        monthlyValueLines([
          month(11, 5552),
          month(10, 5550),
        ], language: .english).first,
        '11/2026: about ${Formatters.price(5550, language: .english)}',
      );
    });

    test('only the latest six months', () {
      expect(
        monthlyValueLines([for (var m = 12; m >= 1; m--) month(m, 5000.0 + m)]),
        hasLength(monthsShown),
      );
      expect(monthlyValueLines(const []), isEmpty);
    });
  });
}
