import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:motorcycle_deal_tracker/app/di/injection.dart';
import 'package:motorcycle_deal_tracker/app/theme/app_theme.dart';
import 'package:motorcycle_deal_tracker/core/formatting/formatters.dart';
import 'package:motorcycle_deal_tracker/core/localization/localizations.dart';
import 'package:motorcycle_deal_tracker/features/valuation/domain/entities/maintenance_kind.dart';
import 'package:motorcycle_deal_tracker/features/valuation/domain/entities/owned_bike.dart';
import 'package:motorcycle_deal_tracker/features/valuation/domain/entities/ownership_settings.dart';
import 'package:motorcycle_deal_tracker/features/valuation/domain/repositories/owned_bikes_repository.dart';
import 'package:motorcycle_deal_tracker/features/valuation/domain/repositories/ownership_settings_repository.dart';
import 'package:motorcycle_deal_tracker/features/valuation/presentation/cubit/owned_bikes_cubit.dart';
import 'package:motorcycle_deal_tracker/features/valuation/presentation/pages/bike_services_page.dart';

import 'helpers/session_fixture.dart';

// "Manutenção" (N.208): every job's bar with "Registar", the log, the
// form and deleting a row.
class _Bikes implements OwnedBikesRepository {
  final logged = <ServiceDraft>[];
  final deleted = <String>[];
  var services = <ServiceRecord>[
    (
      id: 's1',
      done: ServiceDraft(
        job: .tyres,
        doneOn: DateTime(2026, 4, 3),
        km: 12000,
        cost: 245.0,
        workshop: 'Oficina Silva',
      ),
    ),
  ];

  @override
  Future<List<OwnedBike>> list() async => [
    OwnedBike(
      id: 'b1',
      purchase: OwnedBikeDraft(
        motorcycleId: 'cb125r',
        year: 2021,
        boughtOn: DateTime(2025, 6, 1),
        mileageAtPurchase: 9000,
      ),
      brand: 'Honda',
      model: 'CB125R',
      engineCc: 125,
      services: services,
    ),
  ];

  @override
  Future<void> addService(String bikeId, ServiceDraft job) async {
    logged.add(job);
    services = [(id: 's${services.length + 1}', done: job), ...services];
  }

  // A job logged with the latest km is the new reading (N.206).
  @override
  Future<void> setOdometer(String id, int km, DateTime on) async {}

  @override
  Future<void> deleteService(String id) async {
    deleted.add(id);
    services = [
      for (final s in services)
        if (s.id != id) s,
    ];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Settings implements OwnershipSettingsRepository {
  @override
  Future<OwnershipSettings> get() async => const OwnershipSettings();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  tearDown(getIt.reset);

  Future<_Bikes> open(
    WidgetTester tester, {
    double width = 390,
    double textScale = 1,
  }) async {
    tester.view.physicalSize = Size(width, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final session = SessionFixture();
    final bikes = _Bikes();
    getIt
      ..registerSingleton<OwnedBikesCubit>(
        session.track(OwnedBikesCubit(bikes, session.cubit)),
      )
      ..registerSingleton<OwnershipSettingsRepository>(_Settings());
    await tester.pumpWidget(
      MaterialApp(
        locale: AppLanguage.portuguese.locale,
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: appLocales,
        theme: AppTheme.light,
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: const BikeServicesPage(owned: 'b1'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return bikes;
  }

  testWidgets('shows every job, then the log, the latest first', (
    tester,
  ) async {
    await open(tester);

    expect(find.text('Manutenção'), findsOneWidget);
    expect(find.text('Honda CB125R 2021'), findsOneWidget);
    expect(find.text('Próximas'), findsOneWidget);
    for (final job in [
      'Revisão',
      'Afinação de válvulas',
      'Líquido dos travões',
      'Kit de transmissão',
    ]) {
      expect(find.text(job), findsOneWidget, reason: job);
    }
    // The tyres: their bar, and their row in the log.
    expect(find.text('Pneus'), findsWidgets);
    expect(find.text('Registar'), findsNWidgets(5));

    await tester.scrollUntilVisible(find.text('Histórico'), 200);
    expect(
      find.text('03/04/2026 · ${Formatters.mileage(12000)}'),
      findsOneWidget,
    );
    expect(
      find.text('${Formatters.price(245.0)} · Oficina Silva'),
      findsOneWidget,
    );
  });

  testWidgets('logs a job from its bar, chosen already', (tester) async {
    final bikes = await open(tester);

    await tester.tap(find.text('Registar').first);
    await tester.pumpAndSettle();
    expect(find.text('Registar manutenção'), findsWidgets);
    expect(find.text('O que foi feito'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'Custo (opcional)'),
      '45,50',
    );
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(bikes.logged.single.cost, 45.5);
    expect(find.text('Manutenção registada.'), findsOneWidget);
  });

  testWidgets('a cost out of the limits is refused in the form', (
    tester,
  ) async {
    final bikes = await open(tester);

    await tester.scrollUntilVisible(find.text('Registar manutenção'), 200);
    await tester.ensureVisible(find.text('Registar manutenção'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Registar manutenção'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Custo (opcional)'),
      '200000',
    );
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Verifique os quilómetros (até 500 000) e o custo (até 100 000 €).',
      ),
      findsOneWidget,
    );
    expect(bikes.logged, isEmpty);
  });

  testWidgets('deletes a row after asking', (tester) async {
    final bikes = await open(tester);

    await tester.scrollUntilVisible(find.byIcon(Icons.delete_outline), 200);
    await tester.ensureVisible(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();
    expect(find.text('Eliminar este registo?'), findsOneWidget);

    await tester.tap(find.text('Eliminar'));
    await tester.pumpAndSettle();

    expect(bikes.deleted, ['s1']);
    expect(find.byIcon(Icons.delete_outline), findsNothing);
  });

  for (final width in [390.0, 320.0]) {
    testWidgets('fits $width px wide with enlarged text', (tester) async {
      await open(tester, width: width, textScale: 2);
      expect(tester.takeException(), isNull);

      await tester.scrollUntilVisible(find.text('Registar manutenção'), 200);
      await tester.ensureVisible(find.text('Registar manutenção'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Registar manutenção'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
