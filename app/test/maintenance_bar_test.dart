import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:motorcycle_deal_tracker/app/theme/app_colors.dart';
import 'package:motorcycle_deal_tracker/app/theme/app_theme.dart';
import 'package:motorcycle_deal_tracker/core/formatting/formatters.dart';
import 'package:motorcycle_deal_tracker/core/localization/localizations.dart';
import 'package:motorcycle_deal_tracker/features/valuation/domain/entities/owned_bike.dart';
import 'package:motorcycle_deal_tracker/features/valuation/presentation/maintenance_text.dart';
import 'package:motorcycle_deal_tracker/features/valuation/presentation/ownership_cost.dart';
import 'package:motorcycle_deal_tracker/features/valuation/presentation/widgets/maintenance_bar.dart';

import '../integration_test/support/interface_fixture.dart';

// A minha mota's service intervals as bars (N.177): the name and the km
// left on one line, the bar, when and how much, then "Como fazer" under
// the job.
void main() {
  setUpAll(loadInterfaceFonts);

  Future<void> pump(
    WidgetTester tester,
    MaintenanceDue due, {
    VoidCallback? onHowTo,
    VoidCallback? onLog,
    double width = 400,
    double textScale = 1,
  }) async {
    tester.view.physicalSize = Size(width, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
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
            child: Scaffold(
              body: SingleChildScrollView(
                child: MaintenanceBar(
                  due: due,
                  onHowTo: onHowTo ?? () {},
                  onLog: onLog,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Bought today: only the km count.
  final today = DateTime(2026, 12, 5);
  final purchase = OwnedBikeDraft(
    motorcycleId: 'cb125r',
    year: 2021,
    boughtOn: today,
  );
  MaintenanceDue service(int km, {List<ServiceRecord> services = const []}) =>
      nextMaintenance(
        mileage: km,
        table: smallBikeCosts,
        purchase: purchase,
        today: today,
        services: services,
      ).firstWhere((d) => d.kind == MaintenanceKind.service);

  testWidgets('name, km left, bar, when, then "Como fazer" under it', (
    tester,
  ) async {
    var tapped = false;
    await pump(tester, service(1000), onHowTo: () => tapped = true);

    expect(find.text('Revisão'), findsOneWidget);
    expect(find.text('faltam ${Formatters.mileage(5000)}'), findsOneWidget);
    final bar = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(bar.value, closeTo(1000 / 6000, 1e-9));
    final context = tester.element(find.byType(MaintenanceBar));
    expect(bar.color, AppColors.of(context).positive);

    final howTo = find.text('Como fazer');
    expect(
      tester.getTopLeft(howTo).dy,
      greaterThan(
        tester.getBottomLeft(find.byType(LinearProgressIndicator)).dy,
      ),
    );
    await tester.tap(howTo);
    expect(tapped, isTrue);
  });

  testWidgets('amber in the last tenth, red when due', (tester) async {
    await pump(tester, service(5500));
    final context = tester.element(find.byType(MaintenanceBar));
    var bar = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(bar.color, AppColors.of(context).scoreInteresting);

    await pump(tester, service(6000));
    bar = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(bar.value, 1);
    expect(
      bar.color,
      AppColors.of(tester.element(find.byType(MaintenanceBar))).negative,
    );
    expect(find.text('já'), findsOneWidget);
  });

  testWidgets('on the maintenance page: the last time and "Registar" (N.208)', (
    tester,
  ) async {
    var logged = false;
    await pump(tester, service(1000), onLog: () => logged = true);
    expect(find.text('Ainda sem registo'), findsOneWidget);
    await tester.tap(find.text('Registar'));
    expect(logged, isTrue);

    final done = ServiceDraft(
      job: .service,
      doneOn: DateTime(2026, 11, 2),
      km: 900,
    );
    await pump(
      tester,
      service(1000, services: [(id: 's1', done: done)]),
      onLog: () {},
    );
    expect(
      find.text('Última vez: 02/11/2026, aos ${Formatters.mileage(900)}'),
      findsOneWidget,
    );
    // 100 of 6 000 km gone, but 33 of 365 days: the time comes first
    // (332 days left).
    expect(find.text('faltam 11 meses'), findsOneWidget);
  });

  testWidgets('the card shows neither', (tester) async {
    await pump(tester, service(1000));
    expect(find.text('Registar'), findsNothing);
    expect(find.text('Ainda sem registo'), findsNothing);
  });

  testWidgets('fits a narrow phone with enlarged text', (tester) async {
    await pump(tester, service(1000), width: 320, textScale: 2);
    expect(tester.takeException(), isNull);
    await pump(tester, service(1000), onLog: () {}, width: 320, textScale: 2);
    expect(tester.takeException(), isNull);
  });
}
