import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:motorcycle_deal_tracker/app/di/injection.dart';
import 'package:motorcycle_deal_tracker/app/theme/app_theme.dart';
import 'package:motorcycle_deal_tracker/core/localization/localizations.dart';
import 'package:motorcycle_deal_tracker/core/widgets/app_sheet.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/entities/listing.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/widgets/trip_row.dart';
import 'package:motorcycle_deal_tracker/features/valuation/domain/entities/fuel_price.dart';
import 'package:motorcycle_deal_tracker/features/valuation/domain/repositories/fuel_price_repository.dart';

class _Fuel implements FuelPriceRepository {
  @override
  Future<FuelPrice?> latest() async =>
      FuelPrice(perLitre: 1.8, day: DateTime(2026, 12, 1));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Listing _bike({int? distanceKm = 210, int riskScore = 60}) => Listing(
  id: 'l1',
  source: 'olx',
  url: 'https://www.olx.pt/d/anuncio/x.html',
  brand: 'Yamaha',
  model: 'MT-07',
  status: ListingStatus.active,
  sellerType: SellerType.private,
  images: const [],
  price: 6000,
  engineCc: 700,
  distanceKm: distanceKm,
  marketPosition: 20,
  riskScore: riskScore,
);

Future<void> _pump(WidgetTester tester, Listing listing, double scale) =>
    tester.pumpWidget(
      MaterialApp(
        locale: AppLanguage.portuguese.locale,
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: appLocales,
        theme: AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Scaffold(
          body: SingleChildScrollView(child: TripRow(listing: listing)),
        ),
      ),
    );

void main() {
  setUp(() => getIt.registerSingleton<FuelPriceRepository>(_Fuel()));
  tearDown(getIt.reset);

  for (final (size, scale) in [
    (const Size(390, 844), 1.0),
    (const Size(320, 640), 2.0),
  ]) {
    testWidgets('a far, risky bike at ${size.width} wide, text x$scale', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await _pump(tester, _bike(), scale);
      await tester.pumpAndSettle();

      // One line with the verdict (N.216); the figures wait for the sheet.
      expect(find.text('Vale a viagem?'), findsOneWidget);
      // 1 500 € below the market pays the trip more than three times, but
      // a risky ad is never more than "if as described".
      expect(
        find.text('Compensa se a mota estiver como no anúncio'),
        findsOneWidget,
      );
      expect(find.textContaining('Ida e volta de carro'), findsNothing);

      await tester.tap(find.text('Vale a viagem?'));
      await tester.pumpAndSettle();
      expect(find.byType(AppSheet), findsOneWidget);
      expect(find.textContaining('Ida e volta de carro'), findsOneWidget);
      expect(find.textContaining('volte nela'), findsOneWidget);
      expect(find.textContaining('O risco deste anúncio'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('nothing for a bike near home', (tester) async {
    await _pump(tester, _bike(distanceKm: 12), 1);
    await tester.pumpAndSettle();
    expect(find.text('Vale a viagem?'), findsNothing);
  });
}
