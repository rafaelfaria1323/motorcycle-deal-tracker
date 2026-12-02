import 'package:material_ui/material_ui.dart';

import '../../core/platform/browser_back.dart';

/// The page transitions in the browser (N.172). A back the browser made
/// itself (the iPhone's edge swipe) is already animated by it, so the
/// app's pop then jumps to its end: the page closed is gone and the one
/// beneath is in place at once. Every other push and pop animates as
/// usual: on the iPhone and the Mac a slide from the right like the
/// system's ([_SlideTransition]; Flutter's own slide would also bring its
/// edge-swipe gesture, a second back on the same swipe as Safari's),
/// elsewhere the zoom.
class const BrowserBackTransitionsBuilder() extends PageTransitionsBuilder {
  static const _zoom = ZoomPageTransitionsBuilder();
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
  ) {
    final primary = _skipOnBrowserPop(animation);
    final secondary = _skipOnBrowserPop(secondaryAnimation);
    return switch (Theme.of(context).platform) {
      TargetPlatform.iOS || TargetPlatform.macOS => _SlideTransition(
        primary: primary,
        secondary: secondary,
        child: child,
      ),
      _ => _zoom.buildTransitions(route, context, primary, secondary, child),
    };
  }
}

/// The iPhone's page slide, without a gesture: the page comes in from the
/// right, and the page beneath moves a third of the way left as it does.
class const _SlideTransition({
  required final Animation<double> primary,
  required final Animation<double> secondary,
  required final Widget child,
}) extends StatelessWidget {
  static const _curve = Curves.fastEaseInToSlowEaseOut;

  /// [animation]'s value on the curve: eased out when it runs forward,
  /// eased in when it runs back, as the system does.
  static double _eased(Animation<double> animation) =>
      animation.status == AnimationStatus.reverse
      ? _curve.flipped.transform(animation.value)
      : _curve.transform(animation.value);

  @override
  Widget build(BuildContext context) {
    final direction = Directionality.of(context) == TextDirection.rtl
        ? -1.0
        : 1.0;
    return AnimatedBuilder(
      animation: Listenable.merge([primary, secondary]),
      child: child,
      builder: (context, child) => FractionalTranslation(
        translation: Offset(
          direction * ((1 - _eased(primary)) - _eased(secondary) / 3),
          0,
        ),
        child: child,
      ),
    );
  }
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
