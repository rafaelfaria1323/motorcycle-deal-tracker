import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:motorcycle_deal_tracker/app/theme/app_theme.dart';
import 'package:motorcycle_deal_tracker/core/formatting/formatters.dart';
import 'package:motorcycle_deal_tracker/core/localization/localizations.dart';
import 'package:motorcycle_deal_tracker/features/valuation/presentation/widgets/odometer_sheet.dart';

import '../integration_test/support/interface_fixture.dart';

// "Atualizar km" (N.206): the km the odometer shows today, never under the
// km at purchase, on a phone with enlarged text.
void main() {
  setUpAll(loadInterfaceFonts);

  Future<void> open(
    WidgetTester tester, {
    required ValueChanged<int?> onResult,
    int? atPurchase,
    double textScale = 1,
  }) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        locale: AppLanguage.portuguese.locale,
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: appLocales,
        theme: AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async => onResult(
                await showOdometerSheet(context, atPurchase: atPurchase),
              ),
              child: const Text('Abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
  }

  testWidgets('the km typed are saved', (tester) async {
    int? saved;
    await open(tester, atPurchase: 12000, onResult: (km) => saved = km);

    expect(find.text('Atualizar km'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '15 230');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(saved, 15230);
  });

  testWidgets('under the km at purchase, or not a number, is refused', (
    tester,
  ) async {
    var closed = false;
    await open(tester, atPurchase: 12000, onResult: (_) => closed = true);

    await tester.enterText(find.byType(TextField), '11000');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Menos do que os ${Formatters.mileage(12000)} que tinha na compra',
      ),
      findsOneWidget,
    );

    await tester.enterText(find.byType(TextField), 'muitos');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(find.text('Indique os km, de 0 a 500 000'), findsOneWidget);
    expect(closed, isFalse);

    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(closed, isTrue);
  });

  testWidgets('fits a narrow phone with enlarged text', (tester) async {
    await open(tester, textScale: 2, onResult: (_) {});
    await tester.enterText(find.byType(TextField), 'x');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
