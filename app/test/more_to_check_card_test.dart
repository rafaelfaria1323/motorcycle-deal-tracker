import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:motorcycle_deal_tracker/app/di/injection.dart';
import 'package:motorcycle_deal_tracker/app/theme/app_theme.dart';
import 'package:motorcycle_deal_tracker/core/auth/session_cubit.dart';
import 'package:motorcycle_deal_tracker/core/localization/localizations.dart';
import 'package:motorcycle_deal_tracker/core/widgets/app_sheet.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/entities/dealer_reliability.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/entities/listing.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/entities/photo_hint.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/entities/vehicle_recall.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/repositories/dealer_repository.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/widgets/more_to_check_card.dart';

import '../integration_test/support/interface_fixture.dart';

class _Dealers implements DealerRepository {
  @override
  Future<DealerReliability?> getByName(String sellerName) async =>
      DealerReliability(
        name: sellerName,
        bikes: 12,
        live: 5,
        relisted: 2,
        sharpChanges: 0,
        missingMileage: 1,
        repeated: 0,
        dropped: 3,
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Listing _listing({
  bool dealer = true,
  bool hints = true,
  bool recalls = true,
}) => Listing(
  id: '00000000-0000-4000-8000-000000000001',
  source: 'standvirtual',
  url: 'https://www.standvirtual.com/motos/anuncio/x.html',
  brand: 'Honda',
  model: 'CBR650R',
  status: ListingStatus.active,
  sellerType: dealer ? SellerType.dealer : SellerType.private,
  sellerName: dealer ? 'Motos Lda' : null,
  images: const ['https://img/0', 'https://img/1'],
  photoHints: [
    if (hints) ...const [
      PhotoHint(code: 'scratches', photo: 0, share: 0.6),
      PhotoHint(code: 'rust', photo: 1, share: 0.5),
    ],
  ],
  recalls: [
    if (recalls)
      VehicleRecall(
        caseNumber: 'SR/1',
        publishedOn: DateTime(2026, 3, 12),
        name: 'Honda CBR650R',
        alertUrl: 'https://ec.europa.eu/safety-gate-alerts/x',
        applies: true,
        productionDates: '2019-2021',
        recallCode: 'MC-1',
      ),
  ],
);

// Avaliação's recalls, photo hints and dealer are one card of lines, each
// opening its sheet or page (N.217), not three cards.
void main() {
  setUpAll(loadInterfaceFonts);
  setUp(() {
    getIt
      ..registerSingleton<SessionCubit>(
        SessionCubit(const SessionState(), const Stream.empty()),
      )
      ..registerSingleton<DealerRepository>(_Dealers());
  });
  tearDown(getIt.reset);

  Future<void> pump(
    WidgetTester tester,
    Listing listing, {
    Size size = const Size(390, 844),
    double textScale = 1,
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
          body: ListView(children: [MoreToCheckCard(listing: listing)]),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final (size, scale) in [
    (const Size(390, 844), 1.0),
    (const Size(320, 640), 2.0),
  ]) {
    testWidgets('one line each, the hints in a sheet ($size, ×$scale)', (
      tester,
    ) async {
      await pump(tester, _listing(), size: size, textScale: scale);
      expect(find.text('Mais a verificar'), findsOneWidget);
      expect(
        find.text('1 recolha na UE pode abranger esta mota'),
        findsOneWidget,
      );
      expect(find.text('2 pistas nas fotos'), findsOneWidget);
      expect(find.text('Motos Lda: 2 sinais de alerta'), findsOneWidget);
      expect(find.text('Possível ferrugem'), findsNothing);
      expect(tester.takeException(), isNull);

      // At 2× text the line can sit below the fold.
      await tester.ensureVisible(find.text('2 pistas nas fotos'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('2 pistas nas fotos'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(AppSheet),
          matching: find.text('Possível ferrugem'),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a private seller with nothing to say: no card', (tester) async {
    await pump(tester, _listing(dealer: false, hints: false, recalls: false));
    expect(find.text('Mais a verificar'), findsNothing);
    expect(find.byType(Card), findsNothing);
  });

  testWidgets('a lone hint says itself', (tester) async {
    final listing = _listing(dealer: false, recalls: false);
    await pump(
      tester,
      Listing(
        id: listing.id,
        source: listing.source,
        url: listing.url,
        brand: listing.brand,
        model: listing.model,
        status: listing.status,
        sellerType: listing.sellerType,
        images: listing.images,
        photoHints: const [PhotoHint(code: 'rust', photo: 1, share: 0.5)],
      ),
    );
    expect(find.text('Possível ferrugem'), findsOneWidget);
    expect(find.text('Foto 2'), findsNothing);
  });
}
