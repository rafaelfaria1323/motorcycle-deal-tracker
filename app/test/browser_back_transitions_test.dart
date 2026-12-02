import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:motorcycle_deal_tracker/app/theme/browser_back_transitions.dart';

// N.172, N.173: in the browser the iPhone gets the system's slide without
// Flutter's edge-swipe gesture; other platforms keep the zoom. N.174:
// during the browser's own back every transition jumps to its end.
void main() {
  Future<NavigatorState> open(
    WidgetTester tester,
    TargetPlatform platform, {
    bool Function() popping = _never,
  }) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        theme: ThemeData(
          platform: platform,
          pageTransitionsTheme: PageTransitionsTheme(
            builders: {
              for (final p in TargetPlatform.values)
                p: BrowserBackTransitionsBuilder(popping: popping),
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

  testWidgets("the browser's own back: every transition at its end", (
    tester,
  ) async {
    var popping = false;
    final navigator = await open(
      tester,
      TargetPlatform.iOS,
      popping: () => popping,
    );
    navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Anúncio')),
      ),
    );
    await tester.pumpAndSettle();

    // Safari has slid the list in already: the pop shows it at rest.
    popping = true;
    navigator.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(slide(tester, 'Anúncio').dx, 1);
    expect(slide(tester, 'Lista'), Offset.zero);
    await tester.pumpAndSettle();

    // go_router pushing the page beneath again for that back: in place.
    navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Outra')),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(slide(tester, 'Outra'), Offset.zero);
    await tester.pumpAndSettle();
  });

  testWidgets('a transition already under way keeps animating', (tester) async {
    var popping = false;
    final navigator = await open(
      tester,
      TargetPlatform.iOS,
      popping: () => popping,
    );
    navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Anúncio')),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    popping = true;
    await tester.pump(const Duration(milliseconds: 50));
    expect(slide(tester, 'Anúncio').dx, inExclusiveRange(0, 1));
    await tester.pumpAndSettle();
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

bool _never() => false;
