import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:motorcycle_deal_tracker/app/di/injection.dart';
import 'package:motorcycle_deal_tracker/app/theme/app_theme.dart';
import 'package:motorcycle_deal_tracker/core/formatting/formatters.dart';
import 'package:motorcycle_deal_tracker/core/localization/localizations.dart';
import 'package:motorcycle_deal_tracker/core/widgets/app_sheet.dart';
import 'package:motorcycle_deal_tracker/features/market/domain/entities/exit_price.dart';
import 'package:motorcycle_deal_tracker/features/market/domain/entities/market_behaviour.dart';
import 'package:motorcycle_deal_tracker/features/market/domain/repositories/market_behaviour_repository.dart';
import 'package:motorcycle_deal_tracker/features/valuation/domain/entities/bike_value.dart';
import 'package:motorcycle_deal_tracker/features/valuation/domain/entities/maintenance_kind.dart';
import 'package:motorcycle_deal_tracker/features/valuation/domain/entities/owned_bike.dart';
import 'package:motorcycle_deal_tracker/features/valuation/domain/entities/ownership_settings.dart';
import 'package:motorcycle_deal_tracker/features/valuation/domain/entities/sale_month.dart';
import 'package:motorcycle_deal_tracker/features/valuation/domain/repositories/owned_bikes_repository.dart';
import 'package:motorcycle_deal_tracker/features/valuation/domain/repositories/ownership_settings_repository.dart';
import 'package:motorcycle_deal_tracker/features/valuation/domain/repositories/sale_months_repository.dart';
import 'package:motorcycle_deal_tracker/features/valuation/presentation/cubit/owned_bikes_cubit.dart';
import 'package:motorcycle_deal_tracker/features/valuation/presentation/pages/sell_bike_page.dart';

import 'helpers/session_fixture.dart';

class _Bikes implements OwnedBikesRepository {
  @override
  Future<List<OwnedBike>> list() async => [
    OwnedBike(
      id: 'b1',
      purchase: OwnedBikeDraft(
        motorcycleId: 'cb650r',
        year: 2021,
        boughtOn: DateTime(2023, 4, 1),
      ),
      brand: 'Honda',
      model: 'CB650R',
      // 900 km before the next service (N.210): the last one, two months
      // ago at 400 km, keeps its date limit far off; tyres logged too.
      odometer: (km: 9500, on: DateTime.now()),
      services: [
        (
          id: 's0',
          done: ServiceDraft(
            job: .service,
            doneOn: DateTime.now().subtract(const Duration(days: 60)),
            km: 400,
          ),
        ),
        (
          id: 's1',
          done: ServiceDraft(
            job: .tyres,
            doneOn: DateTime(2023, 5, 2),
            km: 1200,
            workshop: 'Moto Sul',
          ),
        ),
      ],
    ),
  ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Settings implements OwnershipSettingsRepository {
  @override
  Future<OwnershipSettings> get() async => const OwnershipSettings();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Market implements MarketBehaviourRepository {
  @override
  Future<BikeValue> getBikeValue(
    String motorcycleId, {
    required int year,
    int? mileage,
    int? fromYear,
    int? toYear,
    bool eClutch = false,
  }) async => const BikeValue(
    comparableCount: 12,
    estimate: 7000,
    low: 6420,
    high: 7600,
  );

  @override
  Future<MarketBehaviour?> getForModel(String motorcycleId) async => null;

  @override
  Future<ExitPrice> getExitPrice(
    String motorcycleId, {
    int? year,
    int? mileage,
    String? except,
  }) async => const ExitPrice(goneCount: 0);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Months implements SaleMonthsRepository {
  @override
  Future<List<SaleMonth>> months() async => const [
    SaleMonth(month: 5, ads: 100, soldWithin30: 50, soldPct: 50),
  ];
}

void main() {
  tearDown(getIt.reset);

  for (final (size, textScale) in [
    (const Size(390, 844), 1.0),
    (const Size(320, 640), 2.0),
  ]) {
    testWidgets('the sale page at ${size.width} wide, text x$textScale', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final session = SessionFixture();
      getIt
        ..registerSingleton<OwnedBikesCubit>(
          session.track(OwnedBikesCubit(_Bikes(), session.cubit)),
        )
        ..registerSingleton<OwnershipSettingsRepository>(_Settings())
        ..registerSingleton<MarketBehaviourRepository>(_Market())
        ..registerSingleton<SaleMonthsRepository>(_Months());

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
          home: const SellBikePage(owned: 'b1'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Vender a minha mota'), findsOneWidget);
      // The page's own list, not the ad text's (SelectableText scrolls too).
      final page = find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first;
      final floor = find.text(
        'Não aceite menos de ${Formatters.price(6400)}: um quarto das motas '
        'comparáveis já pede menos do que isso.',
      );
      await tester.scrollUntilVisible(floor, 200, scrollable: page);
      expect(floor, findsOneWidget);

      final before = find.text('Antes de anunciar');
      await tester.scrollUntilVisible(before, 200, scrollable: page);
      expect(find.textContaining('Revisão: faltam'), findsOneWidget);

      final month = find.textContaining('O melhor mês para anunciar é maio');
      await tester.scrollUntilVisible(month, 200, scrollable: page);
      expect(month, findsOneWidget);

      // The rest is one card of lines, each opening a sheet (N.219).
      Future<void> open(String row) async {
        final title = find.text(row);
        await tester.scrollUntilVisible(title, 200, scrollable: page);
        await tester.ensureVisible(title);
        await tester.pumpAndSettle();
        await tester.tap(title);
        await tester.pumpAndSettle();
        expect(find.byType(AppSheet), findsOneWidget);
        expect(tester.takeException(), isNull);
      }

      Future<void> close() async {
        Navigator.of(tester.element(find.byType(AppSheet))).pop();
        await tester.pumpAndSettle();
      }

      await open('Fotografias');
      // At 2× text the sheet scrolls: bring each box into view first.
      for (final i in [0, 1]) {
        final box = find.byType(CheckboxListTile).at(i);
        await tester.ensureVisible(box);
        await tester.pumpAndSettle();
        await tester.tap(box);
        await tester.pumpAndSettle();
      }
      await close();
      expect(find.text('2 de 5 feitas'), findsOneWidget);
      expect(find.text('6 coisas a tratar'), findsOneWidget);

      await open('Texto do anúncio');
      expect(
        find.textContaining('Vendo a minha Honda CB650R de 2021'),
        findsOneWidget,
      );
      await close();

      await open('Histórico para quem compra');
      expect(
        find.textContaining('Histórico de manutenção: Honda'),
        findsOneWidget,
      );
      expect(find.text('Copiar o histórico'), findsOneWidget);
      await close();

      await open('Trocar por outra');
      expect(
        find.text(
          'Ver motas de 2021 ou mais novas até ${Formatters.price(9000)}',
        ),
        findsOneWidget,
      );
      await close();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a bike not in the account says so', (tester) async {
    final session = SessionFixture();
    getIt.registerSingleton<OwnedBikesCubit>(
      session.track(OwnedBikesCubit(_Bikes(), session.cubit)),
    );
    await tester.pumpWidget(
      MaterialApp(
        locale: AppLanguage.portuguese.locale,
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: appLocales,
        theme: AppTheme.light,
        home: const SellBikePage(owned: 'gone'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Mota não encontrada'), findsOneWidget);
  });
}
