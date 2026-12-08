import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:motorcycle_deal_tracker/app/router/app_routes.dart';
import 'package:motorcycle_deal_tracker/app/theme/app_theme.dart';
import 'package:motorcycle_deal_tracker/core/localization/localizations.dart';
import 'package:motorcycle_deal_tracker/core/widgets/app_sheet.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/entities/bike_care_sheet.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/recall_text.dart';
import 'package:motorcycle_deal_tracker/features/valuation/domain/entities/owned_bike.dart';
import 'package:motorcycle_deal_tracker/features/valuation/presentation/widgets/owned_bike_tools.dart';

import '../integration_test/support/interface_fixture.dart';

OwnedBike _bike({BikeCareSheet? sheet, List<MonthlyValue> values = const []}) =>
    OwnedBike(
      id: 'b1',
      purchase: OwnedBikeDraft(
        motorcycleId: 'cb650r',
        year: 2021,
        boughtOn: DateTime(2023, 4, 1),
      ),
      brand: 'Honda',
      model: 'CB650R',
      careSheet: sheet,
      values: values,
    );

const _sheet = BikeCareSheet(
  oilGrade: 'SAE 10W-30, API SG, JASO MA',
  oilLitres: 2.3,
  tyreFrontKpa: 250,
  tyreRearKpa: 290,
  manualUrl: 'https://www.honda.pt/manual.pdf',
);

// The end of a bike's card in "A minha mota" is a line each (N.221): the
// pages open, the manual's figures and the months open in sheets, and a
// line with nothing to say is not there.
void main() {
  setUpAll(loadInterfaceFonts);

  Future<void> pump(
    WidgetTester tester,
    OwnedBike bike, {
    List<RecallLine> recalls = const [],
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size * textScale;
    tester.view.devicePixelRatio = textScale;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => Scaffold(
            body: ListView(
              children: [OwnedBikeTools(bike: bike, recalls: recalls)],
            ),
          ),
        ),
        for (final path in [
          AppRoutes.bikeServicesPath,
          AppRoutes.maintenanceGuidesPath,
          AppRoutes.sellBikePath,
        ])
          GoRoute(
            path: path,
            builder: (_, state) => Scaffold(body: Text('page ${state.uri}')),
          ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(
        locale: AppLanguage.portuguese.locale,
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: appLocales,
        theme: AppTheme.light,
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapLine(WidgetTester tester, String title) async {
    final line = find.text(title);
    await tester.ensureVisible(line);
    await tester.pumpAndSettle();
    await tester.tap(line);
    await tester.pumpAndSettle();
  }

  Future<void> closeSheet(WidgetTester tester) async {
    Navigator.of(tester.element(find.byType(AppSheet))).pop();
    await tester.pumpAndSettle();
  }

  for (final (size, textScale) in [
    (const Size(390, 844), 1.0),
    (const Size(320, 640), 2.0),
  ]) {
    testWidgets('every line at ${size.width} wide, text x$textScale', (
      tester,
    ) async {
      await pump(
        tester,
        _bike(
          sheet: _sheet,
          values: [
            (month: DateTime(2026, 11), value: 5432),
            (month: DateTime(2026, 10), value: 5550),
          ],
        ),
        recalls: [
          RecallLine(
            title: 'Honda CB650R',
            danger: null,
            facts: 'MC-1',
            link: Uri.parse('https://ec.europa.eu/'),
          ),
        ],
        size: size,
        textScale: textScale,
      );
      for (final title in [
        'Manutenção e histórico',
        'Guias de manutenção',
        'Valores do manual',
        'Valor mês a mês',
        'Vender esta mota',
      ]) {
        expect(find.text(title), findsOneWidget, reason: title);
      }
      expect(
        find.text('1 recolha na UE pode abranger esta mota'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      // The manual's figures and the way to the manual, in a sheet.
      await tapLine(tester, 'Valores do manual');
      expect(find.byType(AppSheet), findsOneWidget);
      expect(find.text('SAE 10W-30, API SG, JASO MA'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await closeSheet(tester);

      // Every month in the sheet; the latest also on the line.
      await tapLine(tester, 'Valor mês a mês');
      expect(find.byType(AppSheet), findsOneWidget);
      expect(find.textContaining('11/2026'), findsNWidgets(2));
      expect(find.textContaining('10/2026'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await closeSheet(tester);

      // The pages open with the bike.
      await tapLine(tester, 'Vender esta mota');
      expect(find.text('page ${AppRoutes.sellBike('b1')}'), findsOneWidget);
    });
  }

  testWidgets('no figures, months or recalls: no lines for them', (
    tester,
  ) async {
    await pump(tester, _bike());
    expect(find.text('Valores do manual'), findsNothing);
    expect(find.text('Valor mês a mês'), findsNothing);
    expect(find.text('1 recolha na UE pode abranger esta mota'), findsNothing);
    expect(find.text('Manutenção e histórico'), findsOneWidget);
    await tapLine(tester, 'Manutenção e histórico');
    expect(find.text('page ${AppRoutes.bikeServices('b1')}'), findsOneWidget);
  });
}
