import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:motorcycle_deal_tracker/app/di/injection.dart';
import 'package:motorcycle_deal_tracker/app/theme/app_theme.dart';
import 'package:motorcycle_deal_tracker/core/localization/localizations.dart';
import 'package:motorcycle_deal_tracker/core/widgets/app_sheet.dart';
import 'package:motorcycle_deal_tracker/core/widgets/section_card.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/entities/listing.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/entities/price_point.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/entities/vehicle_recall.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/repositories/listings_repository.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/widgets/more_to_explore_card.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/widgets/price_position_strip.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/widgets/this_price_card.dart';
import 'package:motorcycle_deal_tracker/features/market/domain/repositories/market_behaviour_repository.dart';

import '../integration_test/support/interface_fixture.dart';

class _Listings implements ListingsRepository {
  @override
  Future<List<PricePoint>> getPriceHistory(String listingId) async => [
    PricePoint(price: 8500, observedAt: DateTime(2026, 11, 1)),
    PricePoint(price: 7900, observedAt: DateTime(2026, 11, 20)),
  ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Market implements MarketBehaviourRepository {
  @override
  Future<Map<String, double>> getLivePrices(String motorcycleId) async => {
    'a': 7000,
    'b': 7500,
    'c': 8200,
    'd': 8800,
    'e': 9400,
  };

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Listing _listing({double? price = 7900, bool recalls = true}) => Listing(
  id: '00000000-0000-4000-8000-000000000001',
  source: 'standvirtual',
  url: 'https://www.standvirtual.com/motos/anuncio/x.html',
  brand: 'Honda',
  model: 'CBR650R',
  motorcycleId: 'cbr650r',
  status: ListingStatus.active,
  sellerType: SellerType.dealer,
  images: const [],
  price: price,
  newPrice: 9990,
  year: 2021,
  mileage: 12000,
  engineCc: 649,
  recalls: [
    if (recalls)
      VehicleRecall(
        caseNumber: 'SR/1',
        publishedOn: DateTime(2026, 3, 12),
        name: 'Honda CBR650R',
        alertUrl: 'https://ec.europa.eu/safety-gate-alerts/x',
        applies: false,
        productionDates: '2019-2020',
        recallCode: 'MC-1',
      ),
  ],
);

// Mercado (N.218): how this price compares is one card (the live ads, a
// new bike, its history), and the questions beyond the ad are one card of
// lines that open sheets, not a card each.
void main() {
  setUpAll(loadInterfaceFonts);
  setUp(() {
    getIt
      ..registerSingleton<ListingsRepository>(_Listings())
      ..registerSingleton<MarketBehaviourRepository>(_Market());
  });
  tearDown(getIt.reset);

  Future<void> pump(
    WidgetTester tester,
    Listing listing, {
    Size size = const Size(390, 844),
    double textScale = 1,
    bool explore = false,
  }) async {
    tester.view.physicalSize = size * textScale;
    tester.view.devicePixelRatio = textScale;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        locale: AppLanguage.portuguese.locale,
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: appLocales,
        theme: AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(
          body: ListView(
            // One card at a time: the list builds only what is on screen.
            children: [
              if (explore)
                MoreToExploreCard(listing: listing)
              else
                ThisPriceCard(listing: listing),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final (size, scale) in [
    (const Size(390, 844), 1.0),
    (const Size(320, 640), 2.0),
  ]) {
    testWidgets(
      'this price in one card at ${size.width} wide, ${scale}x text',
      (tester) async {
        await pump(tester, _listing(), size: size, textScale: scale);
        expect(tester.takeException(), isNull);
        final card = find.ancestor(
          of: find.text('Este preço'),
          matching: find.byType(SectionCard),
        );
        expect(card, findsOneWidget);
        for (final part in [
          find.byType(PricePositionStrip),
          find.textContaining('Preço de uma nova'),
          find.text('Histórico de preço'),
        ]) {
          expect(find.descendant(of: card, matching: part), findsOneWidget);
        }
        expect(find.text('Comparação com uma nova'), findsNothing);
      },
    );

    testWidgets('more to explore opens its sheets at ${size.width} wide', (
      tester,
    ) async {
      await pump(
        tester,
        _listing(),
        size: size,
        textScale: scale,
        explore: true,
      );
      expect(find.text('Mais a explorar'), findsOneWidget);
      expect(
        find.text('1 recolha na UE deste modelo noutros anos'),
        findsOneWidget,
      );
      final importRow = find.text('E se a comprar no estrangeiro?');
      expect(importRow, findsOneWidget);
      // The calculator waits for the sheet.
      expect(find.text('Preço lá'), findsNothing);
      await tester.ensureVisible(importRow);
      await tester.pumpAndSettle();
      await tester.tap(importRow);
      await tester.pumpAndSettle();
      expect(find.byType(AppSheet), findsOneWidget);
      expect(find.text('Preço lá'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('no recalls and no price: no "Mais a explorar"', (tester) async {
    await pump(tester, _listing(price: null, recalls: false), explore: true);
    expect(find.text('Mais a explorar'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
