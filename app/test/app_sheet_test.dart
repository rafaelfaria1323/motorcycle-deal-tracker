import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:motorcycle_deal_tracker/app/theme/app_theme.dart';
import 'package:motorcycle_deal_tracker/core/localization/localizations.dart';
import 'package:motorcycle_deal_tracker/core/widgets/app_sheet.dart';

import '../integration_test/support/interface_fixture.dart';

// The app asks and confirms in bottom sheets, not dialogs (N.199): the
// title with a close button, the content scrolling, the actions pinned at
// the bottom.
void main() {
  setUpAll(loadInterfaceFonts);

  Future<void> open(
    WidgetTester tester, {
    required ValueChanged<String?> onResult,
    List<String> actions = const ['Cancelar', 'Guardar'],
    int lines = 3,
    bool fill = false,
    double keyboard = 0,
    double homeBar = 0,
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size * textScale;
    tester.view.devicePixelRatio = textScale;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.viewInsets = FakeViewPadding(bottom: keyboard * textScale);
    addTearDown(tester.view.resetViewInsets);
    tester.view.padding = FakeViewPadding(bottom: homeBar * textScale);
    tester.view.viewPadding = FakeViewPadding(bottom: homeBar * textScale);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);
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
                await showAppSheet<String>(
                  context: context,
                  builder: (context) => AppSheet(
                    title: const Text('Horas de silêncio'),
                    fill: fill,
                    content: fill
                        ? ListView(
                            children: [
                              for (var i = 0; i < lines; i++)
                                Text('Linha $i com algum texto para ler'),
                            ],
                          )
                        : Column(
                            children: [
                              for (var i = 0; i < lines; i++)
                                Text('Linha $i com algum texto para ler'),
                            ],
                          ),
                    actions: [
                      for (final label in actions)
                        label == actions.last
                            ? FilledButton(
                                onPressed: () =>
                                    Navigator.of(context).pop(label),
                                child: Text(label),
                              )
                            : TextButton(
                                onPressed: () =>
                                    Navigator.of(context).pop(label),
                                child: Text(label),
                              ),
                    ],
                  ),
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

  testWidgets('an action returns its value', (tester) async {
    String? result;
    await open(tester, onResult: (value) => result = value);
    expect(find.text('Horas de silêncio'), findsOneWidget);
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(result, 'Guardar');
    expect(find.byType(AppSheet), findsNothing);
  });

  testWidgets('the close button returns nothing', (tester) async {
    String? result = 'not closed';
    await open(tester, onResult: (value) => result = value);
    await tester.tap(find.byTooltip('Fechar'));
    await tester.pumpAndSettle();
    expect(result, isNull);
    expect(find.byType(AppSheet), findsNothing);
  });

  testWidgets('two actions share a row, the main one on the right', (
    tester,
  ) async {
    await open(tester, onResult: (_) {});
    final cancel = tester.getRect(find.text('Cancelar'));
    final save = tester.getRect(find.text('Guardar'));
    expect(cancel.center.dy, save.center.dy);
    expect(cancel.left, lessThan(save.left));
    expect(
      tester.getSize(find.widgetWithText(FilledButton, 'Guardar')).height,
      greaterThanOrEqualTo(48),
    );
  });

  testWidgets('more actions stack, the main one first', (tester) async {
    await open(
      tester,
      onResult: (_) {},
      actions: ['Cancelar', 'Remover', 'Guardar'],
    );
    final top = [
      for (final label in ['Guardar', 'Remover', 'Cancelar'])
        tester.getRect(find.text(label)).top,
    ];
    expect(top[0], lessThan(top[1]));
    expect(top[1], lessThan(top[2]));
  });

  for (final (size, scale) in [
    (const Size(390, 844), 1.0),
    (const Size(320, 640), 2.0),
  ]) {
    testWidgets('long content scrolls and the actions stay in view at '
        '${size.width} wide, text x$scale', (tester) async {
      await open(
        tester,
        onResult: (_) {},
        lines: 60,
        size: size,
        textScale: scale,
      );
      expect(tester.takeException(), isNull);
      final save = tester.getRect(find.text('Guardar'));
      expect(save.bottom, lessThanOrEqualTo(size.height));
      expect(save.top, greaterThan(0));
    });
  }

  // The last line and the actions stay above the iPhone's home bar
  // (N.226), long or short, with actions or without.
  for (final (lines, actions) in [
    (3, const ['Cancelar', 'Guardar']),
    (60, const ['Cancelar', 'Guardar']),
    (3, const <String>[]),
    (60, const <String>[]),
  ]) {
    testWidgets('$lines lines, ${actions.length} actions: clear of the '
        'home bar', (tester) async {
      const homeBar = 34.0;
      await open(
        tester,
        onResult: (_) {},
        lines: lines,
        actions: actions,
        homeBar: homeBar,
      );
      if (lines > 3) {
        await tester.scrollUntilVisible(
          find.text('Linha ${lines - 1} com algum texto para ler'),
          100,
        );
      }
      final last = actions.isEmpty
          ? find.text('Linha ${lines - 1} com algum texto para ler')
          : find.widgetWithText(FilledButton, 'Guardar');
      expect(tester.getRect(last).bottom, lessThanOrEqualTo(844 - homeBar));
      // The sheet itself still reaches the bottom edge.
      expect(tester.getRect(find.byType(BottomSheet)).bottom, 844);
    });
  }

  // One common height (N.200): a long sheet and a list to search both end
  // at the same line, 85 % of the screen; a short one stays short.
  testWidgets('sheets share one greatest height', (tester) async {
    const size = Size(390, 844);
    Future<double> height({int lines = 3, bool fill = false}) async {
      await open(tester, onResult: (_) {}, lines: lines, fill: fill);
      final height = tester.getSize(find.byType(BottomSheet)).height;
      await tester.tap(find.byTooltip('Fechar'));
      await tester.pumpAndSettle();
      return height;
    }

    final long = await height(lines: 60);
    final list = await height(lines: 2, fill: true);
    final short = await height();
    expect(long, moreOrLessEquals(size.height * appSheetMaxHeight));
    expect(list, moreOrLessEquals(long));
    expect(short, lessThan(long / 2));
  });

  // With the keyboard open on a small screen and large text, a list to
  // search scrolls rather than overflowing (N.200).
  testWidgets('a list to search fits above the keyboard', (tester) async {
    await open(
      tester,
      onResult: (_) {},
      lines: 30,
      fill: true,
      keyboard: 260,
      size: const Size(320, 640),
      textScale: 2,
    );
    expect(tester.takeException(), isNull);
    final sheet = tester.getRect(find.byType(BottomSheet));
    // The part above the keyboard keeps the common proportion.
    expect(
      640 - 260 - sheet.top,
      moreOrLessEquals((640 - 260) * appSheetMaxHeight, epsilon: 1),
    );
  });

  testWidgets('a sheet is no wider than the common width', (tester) async {
    await open(tester, onResult: (_) {}, size: const Size(1200, 800));
    // The BottomSheet's own box spans the screen and centres the sheet.
    final sheet = tester.getRect(find.byType(AppSheet));
    expect(sheet.width, appSheetMaxWidth);
    expect(sheet.center.dx, 600);
  });

  test('the app opens no dialogs: questions are bottom sheets', () {
    final dialogs = RegExp(
      r'\bshowDialog\s*[<(]|\bshowAdaptiveDialog\s*[<(]|'
      r'\b(AlertDialog|SimpleDialog)\s*(\.adaptive)?\(',
    );
    final found = [
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File && file.path.endsWith('.dart'))
          for (final match in dialogs.allMatches(file.readAsStringSync()))
            '${file.path}: ${match[0]}',
    ];
    expect(found, isEmpty);
  });

  // Every sheet goes through showAppSheet (N.226): one height, one width,
  // the actions pinned, the content scrolling and clear of the home bar.
  test('only showAppSheet opens a bottom sheet', () {
    final raw = RegExp(
      r'\b(showModalBottomSheet|showBottomSheet|DraggableScrollableSheet)\b',
    );
    final found = [
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File &&
            file.path.endsWith('.dart') &&
            !file.path.endsWith('core/widgets/app_sheet.dart'))
          for (final match in raw.allMatches(file.readAsStringSync()))
            '${file.path}: ${match[0]}',
    ];
    expect(found, isEmpty);
  });
}
