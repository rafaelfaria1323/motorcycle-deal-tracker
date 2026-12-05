import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:motorcycle_deal_tracker/app/theme/app_theme.dart';
import 'package:motorcycle_deal_tracker/core/localization/localizations.dart';
import 'package:motorcycle_deal_tracker/features/settings/domain/notification_kind.dart';
import 'package:motorcycle_deal_tracker/features/settings/presentation/notification_types_sheet.dart';

import '../integration_test/support/interface_fixture.dart';

// "Tipos de notificação" (N.207): a switch per kind, admins' kinds only for
// admins, on a narrow phone with enlarged text.
void main() {
  setUpAll(loadInterfaceFonts);

  Future<void> open(
    WidgetTester tester, {
    required ValueChanged<Set<NotificationKind>?> onResult,
    Set<NotificationKind> muted = const {},
    bool admin = false,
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
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async => onResult(
                await showNotificationTypesSheet(
                  context,
                  muted: muted,
                  admin: admin,
                ),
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

  testWidgets('a kind switched off and one back on are saved', (tester) async {
    Set<NotificationKind>? saved;
    await open(
      tester,
      muted: {NotificationKind.weeklySummary},
      onResult: (muted) => saved = muted,
    );

    await tester.ensureVisible(find.text('Subidas de preço'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Subidas de preço'));
    await tester.pump();
    await tester.ensureVisible(find.text('Resumo da semana'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Resumo da semana'));
    await tester.pump();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(saved, {NotificationKind.priceIncrease});
  });

  testWidgets('cancelling keeps everything as it was', (tester) async {
    var result = <NotificationKind>{NotificationKind.recall};
    await open(tester, onResult: (muted) => result = muted ?? const {});
    await tester.tap(find.text('Novos anúncios'));
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(result, isEmpty);
  });

  testWidgets("admins' kinds only for admins", (tester) async {
    await open(tester, onResult: (_) {});
    expect(find.text('Administração'), findsNothing);
    expect(find.text('Avisos da base de dados'), findsNothing);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    await open(tester, admin: true, onResult: (_) {});
    await tester.ensureVisible(find.text('Avisos da base de dados'));
    await tester.pumpAndSettle();
    expect(find.text('Avisos da base de dados'), findsOneWidget);
  });

  testWidgets('fits a narrow phone with enlarged text', (tester) async {
    await open(tester, admin: true, textScale: 2, onResult: (_) {});
    await tester.ensureVisible(find.text('Avisos da base de dados'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
