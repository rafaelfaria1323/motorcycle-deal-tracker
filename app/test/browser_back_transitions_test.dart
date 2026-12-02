import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:motorcycle_deal_tracker/app/theme/browser_back_transitions.dart';

// N.172, N.173: in the browser the iPhone gets the system's slide without
// Flutter's edge-swipe gesture; other platforms keep the zoom.
void main() {
  Future<NavigatorState> open(
    WidgetTester tester,
    TargetPlatform platform,
  ) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        theme: ThemeData(
          platform: platform,
          pageTransitionsTheme: PageTransitionsTheme(
            builders: {
              for (final p in TargetPlatform.values)
                p: const BrowserBackTransitionsBuilder(),
            },
          ),
        ),
        home: const Scaffold(body: Text('Lista')),
      ),
    );
    return navigator.currentState!;
  }

  Offset slide(WidgetTester tester, String text) => tester
      .widget<FractionalTranslation>(
        find
            .ancestor(
              of: find.text(text),
              matching: find.byType(FractionalTranslation),
            )
            .first,
      )
      .translation;

  testWidgets('on the iPhone a page slides in from the right', (tester) async {
    final navigator = await open(tester, TargetPlatform.iOS);
    navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Anúncio')),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final halfway = slide(tester, 'Anúncio').dx;
    expect(halfway, inExclusiveRange(0, 1));
    expect(slide(tester, 'Lista').dx, inExclusiveRange(-1 / 3, 0));

    await tester.pumpAndSettle();
    expect(slide(tester, 'Anúncio'), Offset.zero);

    navigator.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(slide(tester, 'Anúncio').dx, inExclusiveRange(0, 1));
    await tester.pumpAndSettle();
    expect(find.text('Anúncio'), findsNothing);
    expect(slide(tester, 'Lista'), Offset.zero);
  });

  testWidgets('no gesture of its own: an edge swipe pops nothing', (
    tester,
  ) async {
    final navigator = await open(tester, TargetPlatform.iOS);
    navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Anúncio')),
      ),
    );
    await tester.pumpAndSettle();
    await tester.dragFrom(const Offset(5, 300), const Offset(400, 0));
    await tester.pumpAndSettle();
    expect(find.text('Anúncio'), findsOneWidget);
  });

  testWidgets('elsewhere the zoom, no slide', (tester) async {
    final navigator = await open(tester, TargetPlatform.android);
    navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Anúncio')),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      find.ancestor(
        of: find.text('Anúncio'),
        matching: find.byType(FractionalTranslation),
      ),
      findsNothing,
    );
    await tester.pumpAndSettle();
  });
}
