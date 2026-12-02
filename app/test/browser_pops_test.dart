import 'package:flutter_test/flutter_test.dart';
import 'package:motorcycle_deal_tracker/core/platform/browser_pops.dart';

// N.172: a back the browser made itself (the iPhone's edge swipe) is
// already animated by it; an in-app back arrow's is not.
void main() {
  final start = DateTime(2026, 12, 2, 10);

  test("the browser's own back is popping for a moment", () {
    final pops = BrowserPops()..popped(start);
    expect(pops.popping(start.add(const Duration(milliseconds: 300))), isTrue);
    expect(pops.popping(start.add(BrowserPops.window)), isFalse);
  });

  test("an in-app back arrow's step back is not", () {
    final pops = BrowserPops()
      ..appBack()
      ..popped(start);
    expect(pops.popping(start), isFalse);
  });

  test("only the next step back is the arrow's", () {
    final pops = BrowserPops()
      ..appBack()
      ..popped(start)
      ..popped(start.add(const Duration(seconds: 5)));
    expect(pops.popping(start.add(const Duration(seconds: 5))), isTrue);
  });

  test("an arrow's back ends a browser back still counted", () {
    final pops = BrowserPops()
      ..popped(start)
      ..appBack()
      ..popped(start.add(const Duration(milliseconds: 200)));
    expect(pops.popping(start.add(const Duration(milliseconds: 300))), isFalse);
  });

  test('nothing popped, nothing popping', () {
    expect(BrowserPops().popping(start), isFalse);
  });
}
