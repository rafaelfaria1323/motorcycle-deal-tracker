import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:motorcycle_deal_tracker/app/di/injection.dart';
import 'package:motorcycle_deal_tracker/app/theme/app_theme.dart';
import 'package:motorcycle_deal_tracker/core/auth/session_cubit.dart';
import 'package:motorcycle_deal_tracker/core/localization/localizations.dart';
import 'package:motorcycle_deal_tracker/core/widgets/app_sheet.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/entities/listing.dart';
import 'package:motorcycle_deal_tracker/features/valuation/domain/entities/owned_bike.dart';
import 'package:motorcycle_deal_tracker/features/valuation/domain/repositories/owned_bikes_repository.dart';
import 'package:motorcycle_deal_tracker/features/valuation/presentation/cubit/owned_bikes_cubit.dart';
import 'package:motorcycle_deal_tracker/features/valuation/presentation/widgets/bought_this_row.dart';

import '../integration_test/support/interface_fixture.dart';
import 'helpers/session_fixture.dart';

// The push after a visit (N.233) opens the ad with "Comprou esta mota?"'s
// form: filled in from the ad, unless a bike was kept from it already, or
// there is no account or no catalog model.
class _Bikes implements OwnedBikesRepository {
  _Bikes({this.fromListing});

  final String? fromListing;

  @override
  Future<List<OwnedBike>> list() async => [
    if (fromListing case final listing?)
      OwnedBike(
        id: 'b1',
        purchase: OwnedBikeDraft(
          motorcycleId: 'mt07',
          listingId: listing,
          year: 2023,
          boughtOn: DateTime(2026, 11, 20),
        ),
        brand: 'Yamaha',
        model: 'MT-07',
      ),
  ];

  @override
  Future<Map<String, int>> eClutchModels() async => const {};

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpAll(loadInterfaceFonts);
  tearDown(getIt.reset);

  final ad = interfaceListing(0, motorcycleId: 'mt07');

  Future<void> ask(
    WidgetTester tester, {
    required Listing listing,
    String? keptFrom,
    String? account = 'owner',
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final session = SessionFixture(accountId: account);
    final repository = _Bikes(fromListing: keptFrom);
    getIt
      ..registerSingleton<SessionCubit>(session.cubit)
      ..registerSingleton<OwnedBikesRepository>(repository)
      ..registerSingleton<OwnedBikesCubit>(
        session.track(OwnedBikesCubit(repository, session.cubit)),
      );
    await tester.pumpWidget(
      MaterialApp(
        locale: AppLanguage.portuguese.locale,
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: appLocales,
        theme: AppTheme.light,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => askBoughtThis(context, listing),
              child: const Text('Abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
  }

  testWidgets('the form, named after the ad\'s bike', (tester) async {
    await ask(tester, listing: ad);
    expect(find.byType(AppSheet), findsOneWidget);
    expect(find.text('Yamaha MT-07'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('not when a bike was kept from this ad', (tester) async {
    await ask(tester, listing: ad, keptFrom: ad.id);
    expect(find.byType(AppSheet), findsNothing);
  });

  testWidgets('a bike from another ad: asked all the same', (tester) async {
    await ask(tester, listing: ad, keptFrom: interfaceListing(4).id);
    expect(find.byType(AppSheet), findsOneWidget);
  });

  testWidgets('not without an account or a catalog model', (tester) async {
    await ask(tester, listing: ad, account: null);
    expect(find.byType(AppSheet), findsNothing);
    await getIt.reset();
    await ask(tester, listing: interfaceListing(0));
    expect(find.byType(AppSheet), findsNothing);
  });
}
