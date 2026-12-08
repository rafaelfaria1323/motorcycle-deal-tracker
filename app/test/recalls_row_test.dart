import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:motorcycle_deal_tracker/app/theme/app_theme.dart';
import 'package:motorcycle_deal_tracker/core/localization/localizations.dart';
import 'package:motorcycle_deal_tracker/core/widgets/app_sheet.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/entities/vehicle_recall.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/recall_text.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/widgets/recalls_row.dart';

import '../integration_test/support/interface_fixture.dart';

VehicleRecall _recall(String code, {bool applies = true}) => VehicleRecall(
  caseNumber: 'SR/$code',
  publishedOn: DateTime(2026, 3, 12),
  name: 'Honda CBR650R',
  alertUrl:
      'https://ec.europa.eu/safety-gate-alerts/screen/webReport/alertDetail/$code',
  applies: applies,
  productionDates: '2019-2021',
  recallCode: 'MC-$code',
  dangerPt:
      'A fixação da pinça do travão dianteiro pode soltar-se, o que reduz '
      'a travagem e aumenta o risco de queda e de ferimentos.',
);

// The EU recalls are one line that opens them in a sheet (N.215), not a
// card of tiles: the count on the page, the list and the note in the sheet.
void main() {
  setUpAll(loadInterfaceFonts);

  Future<void> pump(
    WidgetTester tester,
    List<VehicleRecall> recalls, {
    required bool applying,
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
          body: ListView(
            children: [
              Builder(
                builder: (context) => RecallsRow(
                  lines: recallLines(
                    recalls,
                    applying: applying,
                    language: context.language,
                  ),
                  kind: applying
                      ? RecallsKind.applying
                      : RecallsKind.otherYears,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  testWidgets('those that may cover the bike: a count and what to do', (
    tester,
  ) async {
    await pump(tester, [
      _recall('1'),
      _recall('2'),
      _recall('3', applies: false),
    ], applying: true);
    expect(
      find.text('2 recolhas na UE podem abranger esta mota'),
      findsOneWidget,
    );
    expect(
      find.text(
        'Pergunte num concessionário da marca se foi feita: é gratuita',
      ),
      findsOneWidget,
    );
    // The recalls themselves wait for the sheet.
    expect(find.textContaining('MC-1'), findsNothing);

    await tester.tap(find.text('2 recolhas na UE podem abranger esta mota'));
    await tester.pumpAndSettle();
    expect(find.byType(AppSheet), findsOneWidget);
    expect(
      find.text('Recolhas na UE que podem abranger esta mota'),
      findsOneWidget,
    );
    expect(find.textContaining('MC-1'), findsOneWidget);
    expect(find.textContaining('MC-2'), findsOneWidget);
    expect(find.textContaining('MC-3'), findsNothing);
    expect(find.byIcon(Icons.open_in_new), findsNWidgets(2));
  });

  testWidgets('the other years: a count, no advice', (tester) async {
    await pump(tester, [
      _recall('1'),
      _recall('3', applies: false),
    ], applying: false);
    expect(
      find.text('1 recolha na UE deste modelo noutros anos'),
      findsOneWidget,
    );
    expect(find.textContaining('Pergunte'), findsNothing);
  });

  testWidgets('none: nothing', (tester) async {
    await pump(tester, [_recall('3', applies: false)], applying: true);
    expect(find.byType(RecallsRow), findsNothing);
    expect(find.byType(ListTile), findsNothing);
  });

  testWidgets('no overflow at 320 wide with text twice as large', (
    tester,
  ) async {
    await pump(
      tester,
      [_recall('1'), _recall('2'), _recall('4')],
      applying: true,
      size: const Size(320, 640),
      textScale: 2,
    );
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('3 recolhas na UE podem abranger esta mota'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(AppSheet), findsOneWidget);
  });
}
