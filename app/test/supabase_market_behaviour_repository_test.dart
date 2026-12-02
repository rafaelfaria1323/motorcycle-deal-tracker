import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart';
import 'package:http/testing.dart';
import 'package:motorcycle_deal_tracker/features/market/data/repositories/supabase_market_behaviour_repository.dart';
import 'package:motorcycle_deal_tracker/features/valuation/domain/entities/bike_condition.dart';
import 'package:motorcycle_deal_tracker/features/valuation/domain/entities/bike_value_request.dart';
import 'package:motorcycle_deal_tracker/features/market/domain/entities/exit_price.dart';
import 'package:motorcycle_deal_tracker/features/market/domain/entities/gone_deal.dart';
import 'package:motorcycle_deal_tracker/features/market/domain/entities/market_behaviour.dart';
import 'package:motorcycle_deal_tracker/features/market/domain/entities/price_drop_outlook.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  late SupabaseClient client;
  late SupabaseMarketBehaviourRepository repository;
  late List<Request> requests;
  late int status;
  late DateTime now;

  /// The response when set, instead of the one picked by the address.
  String? reply;

  setUp(() {
    requests = [];
    status = 200;
    reply = null;
    now = DateTime(2026, 10, 27, 12);
    client = SupabaseClient(
      'https://db.example',
      'sb_publishable_test',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((request) async {
        requests.add(request);
        final body = reply != null
            ? reply!
            : status != 200
            ? '{"code":"42501","message":"Permission denied"}'
            : request.url.path.endsWith('bike_value') ||
                  request.url.path.endsWith('bike_value_in_years')
            ? '[{"comparable_count":3,"fair_price":6000,'
                  '"low_price":5800,"high_price":6200}]'
            : request.url.path.endsWith('model_market_behaviour')
            ? '{"live_count":12,"gone_count":30,"priced_count":40,'
                  '"dropped_count":9,"median_days_to_gone":21}'
            : '{"sample_count":42,"is_fitted":true,"per_year":0.06,'
                  '"per_1000km":0.004}';
        return Response(
          body,
          status,
          request: request,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    repository = SupabaseMarketBehaviourRepository(client, clock: () => now);
  });

  tearDown(() => client.dispose());

  test('the cards of one listing page share one read of the model', () async {
    final figures = await Future.wait([
      for (var i = 0; i < 4; i++) repository.getForModel('m1'),
    ]);
    expect(requests, hasLength(2));
    expect(figures.toSet(), hasLength(1));
    expect(figures.first!.liveCount, 12);
    expect(figures.first!.depreciation!.sampleCount, 42);

    await repository.getForModel('m2');
    expect(requests, hasLength(4));
  });

  test('the figures are read again once they are old', () async {
    await repository.getForModel('m1');
    now = now.add(
      SupabaseMarketBehaviourRepository.reuseFor - const Duration(seconds: 1),
    );
    await repository.getForModel('m1');
    expect(requests, hasLength(2));

    now = now.add(const Duration(seconds: 1));
    await repository.getForModel('m1');
    expect(requests, hasLength(4));
  });

  test('a failed read is not kept', () async {
    status = 403;
    await expectLater(repository.getForModel('m1'), throwsA(anything));
    expect(requests, hasLength(2));

    status = 200;
    expect((await repository.getForModel('m1'))!.liveCount, 12);
    expect(requests, hasLength(4));
  });

  test('priceTrendWeekFrom reads a row of model_price_trend', () {
    final week = priceTrendWeekFrom({
      'motorcycle_id': 'm1',
      'week_start': '2026-10-19',
      'listing_count': 12,
      'median_price': 7250,
      'median_adjusted_price': 7100.5,
    });
    expect(week.weekStart, DateTime(2026, 10, 19));
    expect(week.count, 12);
    expect(week.median, 7250);
    expect(week.adjustedMedian, 7100.5);
  });

  test('timeToSaleFrom reads the row of listing_time_to_sale', () {
    expect(
      timeToSaleFrom({
        'band': 'below',
        'gone_count': 7,
        'live_count': 12,
        'days_listed': 9,
        'typical_days': 20,
        'remaining_days': 11,
      }),
      const TimeToSale(
        band: PriceBand.below,
        goneCount: 7,
        liveCount: 12,
        daysListed: 9,
        typicalDays: 20,
        remainingDays: 11,
      ),
    );
    expect(
      timeToSaleFrom({
        'band': null,
        'gone_count': 2,
        'live_count': 3,
        'days_listed': 0,
        'typical_days': null,
        'remaining_days': null,
      }),
      const TimeToSale(goneCount: 2, liveCount: 3, daysListed: 0),
    );
    expect(
      timeToSaleFrom({
        'band': 'near',
        'gone_count': 5,
        'live_count': 0,
        'days_listed': 1,
      }).band,
      PriceBand.near,
    );
    expect(
      timeToSaleFrom({
        'band': 'above',
        'gone_count': 5,
        'live_count': 0,
        'days_listed': 1,
      }).band,
      PriceBand.above,
    );
  });

  test('getTimeToSale asks for the listing; no row reads as null', () async {
    reply =
        '[{"band":null,"gone_count":6,"live_count":4,"days_listed":3,'
        '"typical_days":15,"remaining_days":12}]';
    final t = await repository.getTimeToSale('l1');
    expect(requests.single.url.path, endsWith('listing_time_to_sale'));
    expect(jsonDecode(requests.single.body), {'p_listing_id': 'l1'});
    expect(t!.remainingDays, 12);

    reply = '[]';
    expect(await repository.getTimeToSale('l2'), isNull);
  });

  test('getPriceDropOutlook asks for the listing; an empty sample is null', () async {
    reply =
        '[{"sample":10,"dropped":4,"gone":2,"unchanged":4,"median_drop":7.5}]';
    final o = await repository.getPriceDropOutlook('l1');
    expect(requests.single.url.path, endsWith('/rpc/price_drop_outlook'));
    expect(jsonDecode(requests.single.body), {'p_listing_id': 'l1'});
    expect(
      o,
      const PriceDropOutlook(
        sample: 10,
        dropped: 4,
        gone: 2,
        unchanged: 4,
        medianDrop: 7.5,
      ),
    );

    reply =
        '[{"sample":0,"dropped":0,"gone":0,"unchanged":0,"median_drop":null}]';
    expect(await repository.getPriceDropOutlook('l2'), isNull);
    reply = '[]';
    expect(await repository.getPriceDropOutlook('l3'), isNull);
  });

  test('bikeValueFrom reads the row of bike_value', () {
    final value = bikeValueFrom({
      'comparable_count': 7,
      'fair_price': 6300.5,
      'low_price': 6100,
      'high_price': 6450,
    });
    expect(value.comparableCount, 7);
    expect(value.estimate, 6300.5);
    expect(value.low, 6100);
    expect(value.high, 6450);

    final none = bikeValueFrom({
      'comparable_count': 0,
      'fair_price': null,
      'low_price': null,
      'high_price': null,
    });
    expect(none.estimate, isNull);
  });

  test(
    'getBikeValue asks bike_value for the model, year and mileage',
    () async {
      final value = await repository.getBikeValue('m1', year: 2020);
      expect(requests.single.url.path, endsWith('/rpc/bike_value'));
      expect(jsonDecode(requests.single.body), {
        'p_motorcycle_id': 'm1',
        'p_year': 2020,
        'p_mileage': null,
      });
      expect(value.comparableCount, 3);
      expect(value.estimate, 6000);
    },
  );

  test('getBikeValue asks for the E-Clutch version (N.168)', () async {
    await repository.getBikeValue(
      'm1',
      year: 2024,
      mileage: 3000,
      eClutch: true,
    );
    expect(requests.single.url.path, endsWith('/rpc/bike_value'));
    expect(jsonDecode(requests.single.body), {
      'p_motorcycle_id': 'm1',
      'p_year': 2024,
      'p_mileage': 3000,
      'p_e_clutch': true,
    });
  });

  test('getBikeValue asks bike_value_in_years for a range of years', () async {
    final value = await repository.getBikeValue(
      'm1',
      year: 2020,
      mileage: 9000,
      fromYear: 2018,
    );
    expect(requests.single.url.path, endsWith('/rpc/bike_value_in_years'));
    expect(jsonDecode(requests.single.body), {
      'p_motorcycle_id': 'm1',
      'p_year': 2020,
      'p_mileage': 9000,
      'p_from_year': 2018,
      'p_to_year': null,
    });
    expect(value.comparableCount, 3);
  });

  test('getExitPrice asks exit_price for the model, year, km and ad', () async {
    reply = '[{"gone_count":7,"median_price":6100.5}]';
    final exit = await repository.getExitPrice(
      'm1',
      year: 2020,
      mileage: 15000,
      except: 'l1',
    );
    expect(requests.single.url.path, endsWith('/rpc/exit_price'));
    expect(jsonDecode(requests.single.body), {
      'p_motorcycle_id': 'm1',
      'p_year': 2020,
      'p_mileage': 15000,
      'p_except': 'l1',
    });
    expect(exit, const ExitPrice(goneCount: 7, median: 6100.5));

    expect(
      exitPriceFrom({'gone_count': 0, 'median_price': null}),
      const ExitPrice(goneCount: 0),
    );
  });

  test('getGoneDeals asks gone_deals for the model', () async {
    reply =
        '[{"listing_id":"l1","year":2020,"mileage":15000,"price":6100.5,'
        '"deal_score":84,"days_listed":4,"gone_at":"2026-11-10T08:00:00+00:00"},'
        '{"listing_id":"l2","year":null,"mileage":null,"price":5000,'
        '"deal_score":null,"days_listed":30,"gone_at":"2026-11-01T08:00:00+00:00"}]';
    final gone = await repository.getGoneDeals('m1');
    expect(requests.single.url.path, endsWith('/rpc/gone_deals'));
    expect(jsonDecode(requests.single.body), {'p_motorcycle_id': 'm1'});
    expect(gone, [
      GoneDeal(
        listingId: 'l1',
        year: 2020,
        mileage: 15000,
        price: 6100.5,
        dealScore: 84,
        daysListed: 4,
        goneAt: DateTime.utc(2026, 11, 10, 8),
      ),
      GoneDeal(
        listingId: 'l2',
        price: 5000,
        daysListed: 30,
        goneAt: DateTime.utc(2026, 11, 1, 8),
      ),
    ]);
  });

  test('requestBikeValue asks for the bike and says if it is ready', () async {
    reply = '[{"request_id":"r1","ready":false}]';
    final asked = await repository.requestBikeValue(
      'm1',
      year: 2019,
      mileage: 30000,
    );
    expect(requests.single.url.path, endsWith('/rpc/request_bike_value'));
    expect(jsonDecode(requests.single.body), {
      'p_motorcycle_id': 'm1',
      'p_year': 2019,
      'p_mileage': 30000,
    });
    expect(asked, (requestId: 'r1', ready: false));
  });

  test('the cap on waiting requests reads as BikeValueRequestLimit', () async {
    status = 400;
    reply = '{"code":"54000","message":"3 requests waiting today"}';
    await expectLater(
      repository.requestBikeValue('m1', year: 2019),
      throwsA(isA<BikeValueRequestLimit>()),
    );

    reply = null;
    await expectLater(
      repository.requestBikeValue('m1', year: 2019),
      throwsA(isA<PostgrestException>()),
    );
  });

  test('requestAdCheck sends the link and says if the ad is ready', () async {
    reply = '[{"request_id":"r1","listing_id":"l1"}]';
    final asked = await repository.requestAdCheck(
      'https://www.olx.pt/d/anuncio/z650-IDHk3aB.html',
      motorcycleId: 'm1',
      year: 2019,
    );
    expect(requests.single.url.path, endsWith('/rpc/request_ad_check'));
    expect(jsonDecode(requests.single.body), {
      'p_url': 'https://www.olx.pt/d/anuncio/z650-IDHk3aB.html',
      'p_motorcycle_id': 'm1',
      'p_year': 2019,
      'p_mileage': null,
    });
    expect(asked, (requestId: 'r1', listingId: 'l1'));

    status = 400;
    reply = '{"code":"54000","message":"3 requests waiting today"}';
    await expectLater(
      repository.requestAdCheck('x', motorcycleId: 'm1', year: 2019),
      throwsA(isA<BikeValueRequestLimit>()),
    );
  });

  test('listingForAd asks for the stored listing of a link', () async {
    reply = '"l1"';
    expect(await repository.listingForAd('https://x'), 'l1');
    expect(requests.single.url.path, endsWith('/rpc/listing_for_ad'));
    expect(jsonDecode(requests.single.body), {'p_url': 'https://x'});

    reply = 'null';
    expect(await repository.listingForAd('https://x'), isNull);
  });

  test('scoreTypedAd sends what the ad says and reads the scores', () async {
    reply =
        '[{"deal_score":74,"risk_score":15,'
        '"breakdown":{"market_price":8000,"risk_reasons":["first_owner"]}}]';
    final score = await repository.scoreTypedAd(
      'mt07',
      year: 2021,
      mileage: 20000,
      price: 7000,
      privateSeller: true,
      condition: const BikeCondition(
        damage: BikeDamage.dropped,
        owners: BikeOwners.threeOrMore,
        serviceBook: BikeServiceBook.no,
        warranty: true,
      ),
      title: 'MT-07 35 kW A2',
      description: '  Vendo a minha MT-07  ',
    );
    expect(requests.single.url.path, endsWith('/rpc/typed_ad_score'));
    expect(jsonDecode(requests.single.body), {
      'p_motorcycle_id': 'mt07',
      'p_year': 2021,
      'p_mileage': 20000,
      'p_price': 7000.0,
      'p_private_seller': true,
      'p_registrations': 3,
      'p_service_book': false,
      'p_warranty': true,
      'p_damage': 'dropped',
      'p_description': 'Vendo a minha MT-07',
      'p_variant': 'MT-07 35 kW A2',
    });
    expect(score!.dealScore, 74);
    expect(score.riskScore, 15);
    expect(score.breakdown['market_price'], 8000);

    reply = '[]';
    expect(
      await repository.scoreTypedAd(
        'mt07',
        year: 2021,
        mileage: null,
        price: 7000,
        privateSeller: false,
      ),
      isNull,
    );
  });

  test('typedAdScoreParams leaves out what the ad does not say', () {
    expect(
      typedAdScoreParams(
        'mt07',
        year: 2021,
        mileage: null,
        price: 7000,
        privateSeller: false,
        condition: const BikeCondition(
          damage: BikeDamage.accident,
          owners: BikeOwners.one,
          serviceBook: BikeServiceBook.yes,
        ),
        description: '   ',
      ),
      {
        'p_motorcycle_id': 'mt07',
        'p_year': 2021,
        'p_mileage': null,
        'p_price': 7000,
        'p_private_seller': false,
        'p_registrations': 1,
        'p_service_book': true,
        'p_warranty': false,
        'p_damage': 'accident',
        'p_description': null,
      },
    );
    final empty = typedAdScoreParams(
      'mt07',
      year: 2021,
      mileage: 1,
      price: 7000,
      privateSeller: true,
    );
    expect(empty['p_registrations'], isNull);
    expect(empty['p_service_book'], isNull);
    expect(empty['p_damage'], isNull);
    expect(empty.containsKey('p_from_year'), isFalse);
    expect(empty.containsKey('p_to_year'), isFalse);
    final ranged = typedAdScoreParams(
      'mt07',
      year: 2021,
      mileage: 1,
      price: 7000,
      privateSeller: true,
      fromYear: 2019,
      toYear: 2022,
    );
    expect(ranged['p_from_year'], 2019);
    expect(ranged['p_to_year'], 2022);

    // B.1: the title goes as the variant, trimmed; a blank one not at all.
    final titled = typedAdScoreParams(
      'mt07',
      year: 2021,
      mileage: 1,
      price: 7000,
      privateSeller: true,
      title: '  MT-07 35 kW A2 ',
    );
    expect(titled['p_variant'], 'MT-07 35 kW A2');
    final blank = typedAdScoreParams(
      'mt07',
      year: 2021,
      mileage: 1,
      price: 7000,
      privateSeller: true,
      title: '  ',
    );
    expect(blank.containsKey('p_variant'), isFalse);
    expect(blank.containsKey('p_origin'), isFalse);
    // B.6: an imported bike goes as the origin.
    final imported = typedAdScoreParams(
      'mt07',
      year: 2021,
      mileage: 1,
      price: 7000,
      privateSeller: true,
      condition: const BikeCondition(imported: true),
    );
    expect(imported['p_origin'], 'imported');
  });

  test('typedAdScoreFrom reads a row without scores', () {
    final score = typedAdScoreFrom({'deal_score': null, 'risk_score': 3});
    expect(score.dealScore, isNull);
    expect(score.riskScore, 3);
    expect(score.breakdown, isEmpty);
  });

  test('bikeValueModel sends the make, model and searches', () async {
    reply = '"m9"';
    final id = await repository.bikeValueModel(
      brand: 'Kawasaki',
      model: 'Z650',
      standvirtualSearch: 'https://www.standvirtual.com/motos/kawasaki/z650',
    );
    expect(id, 'm9');
    expect(requests.single.url.path, endsWith('/rpc/bike_value_model'));
    expect(jsonDecode(requests.single.body), {
      'p_brand': 'Kawasaki',
      'p_model': 'Z650',
      'p_olx_search': null,
      'p_standvirtual_search':
          'https://www.standvirtual.com/motos/kawasaki/z650',
      'p_engine_cc_min': null,
      'p_engine_cc_max': null,
    });
  });

  test('bikeValueRequestFrom reads a request with its model', () {
    final request = bikeValueRequestFrom({
      'id': 'r1',
      'motorcycle_id': 'm1',
      'year': 2019,
      'mileage': null,
      'requested_at': '2026-10-28T09:00:00Z',
      'answered_at': null,
      'motorcycles': {'brand': 'Kawasaki', 'model': 'Z650'},
    });
    expect(request.name, 'Kawasaki Z650');
    expect(request.waiting, isTrue);
    expect(request.mileage, isNull);
    expect(request.requestedAt, DateTime.utc(2026, 10, 28, 9));

    final answered = bikeValueRequestFrom({
      'id': 'r2',
      'motorcycle_id': 'm1',
      'year': 2019,
      'mileage': 30000,
      'requested_at': '2026-10-28T09:00:00Z',
      'answered_at': '2026-10-28T10:30:00Z',
      'motorcycles': {'brand': 'Kawasaki', 'model': 'Z650'},
    });
    expect(answered.waiting, isFalse);
    expect(answered.mileage, 30000);
    expect(answered.isAd, isFalse);

    final ad = bikeValueRequestFrom({
      'id': 'r3',
      'motorcycle_id': 'm1',
      'year': 2019,
      'mileage': null,
      'requested_at': '2026-10-28T09:00:00Z',
      'answered_at': null,
      'ad_url': 'https://www.olx.pt/d/anuncio/z650-IDHk3aB.html',
      'ad_listing': 'l1',
      'motorcycles': {'brand': 'Kawasaki', 'model': 'Z650'},
    });
    expect(ad.isAd, isTrue);
    expect(ad.adUrl, 'https://www.olx.pt/d/anuncio/z650-IDHk3aB.html');
    expect(ad.adListingId, 'l1');
  });

  test('getBikeValueRequests reads the newest 20 with their models', () async {
    reply = '[]';
    expect(await repository.getBikeValueRequests(), isEmpty);
    final url = requests.single.url;
    expect(url.path, endsWith('/bike_value_requests'));
    expect(url.queryParameters['order'], 'requested_at.desc.nullslast');
    expect(url.queryParameters['limit'], '20');
    expect(url.queryParameters['select'], contains('motorcycles(brand,model)'));
    expect(url.queryParameters['select'], contains('ad_url,ad_listing'));
  });

  test('marketBehaviourFrom: too few gone ads borrow the similar models\' '
      '(N.106b)', () {
    final own = {
      'live_count': 9,
      'gone_count': 7,
      'median_days_to_gone': 30,
      'priced_count': 9,
      'dropped_count': 3,
      'median_drop_pct': 4.5,
      'similar_gone_count': 20,
      'similar_median_days_to_gone': 25,
      'similar_models': ['R7'],
    };
    final enough = marketBehaviourFrom(own, null);
    expect(enough.goneCount, 7);
    expect(enough.medianDaysToGone, 30);
    expect(enough.similarModels, isEmpty);

    final few = marketBehaviourFrom({
      ...own,
      'gone_count': 2,
      'median_days_to_gone': null,
    }, null);
    expect(few.goneCount, 20);
    expect(few.medianDaysToGone, 25);
    expect(few.similarModels, ['R7']);
    expect(few.liveCount, 9, reason: 'the live and price figures stay its own');
    expect(few.droppedCount, 3);

    final groupFew = marketBehaviourFrom({
      ...own,
      'gone_count': 2,
      'median_days_to_gone': null,
      'similar_gone_count': 4,
    }, null);
    expect(groupFew.goneCount, 2);
    expect(groupFew.medianDaysToGone, isNull);
    expect(groupFew.similarModels, isEmpty);

    // A view without the columns (an older database) reads as its own.
    final older = marketBehaviourFrom({'gone_count': 1}, null);
    expect(older.goneCount, 1);
    expect(older.similarModels, isEmpty);
  });

  test('the similar models of the time to sale and the outlook', () {
    expect(
      timeToSaleFrom({
        'gone_count': 6,
        'live_count': 1,
        'days_listed': 3,
        'similar_models': ['R7', 'Tracer 7'],
      }).similarModels,
      ['R7', 'Tracer 7'],
    );
    expect(
      priceDropOutlookFrom({
        'sample': 6,
        'dropped': 1,
        'gone': 2,
        'unchanged': 3,
        'similar_models': ['R7'],
      })!.similarModels,
      ['R7'],
    );
  });
}
