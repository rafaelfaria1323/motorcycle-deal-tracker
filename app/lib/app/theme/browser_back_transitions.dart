import 'package:material_ui/material_ui.dart';

import '../../core/platform/browser_back.dart';

/// The page transitions in the browser (N.172). A back the browser made
/// itself (the iPhone's edge swipe) is already animated by it, so the
/// app's pop then jumps to its end: the page closed is gone and the one
/// beneath is in place at once. Every other push and pop animates as
/// usual, with the same zoom on every platform: the iPhone's own slide
/// would also add Flutter's edge-swipe gesture, a second back on the same
/// swipe as Safari's.
class const BrowserBackTransitionsBuilder() extends PageTransitionsBuilder {
  static const _inner = ZoomPageTransitionsBuilder();
  static final _skipped = Expando<Animation<double>>();

  /// [animation], at its start while the browser's own back is popping.
  static Animation<double> _skipOnBrowserPop(Animation<double> animation) =>
      _skipped[animation] ??= _BrowserPopAnimation(animation);

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => _inner.buildTransitions(
    route,
    context,
    _skipOnBrowserPop(animation),
    _skipOnBrowserPop(secondaryAnimation),
    child,
  );
}

/// [parent], reading 0 (the closed page gone, the one beneath at rest)
/// while it runs back for the browser's own back.
class _BrowserPopAnimation extends Animation<double>
    with AnimationWithParentMixin<double> {
  _BrowserPopAnimation(this.parent);

  @override
  final Animation<double> parent;

  @override
  double get value =>
      parent.status == AnimationStatus.reverse && browserPopping()
      ? 0
      : parent.value;
}
