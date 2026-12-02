/// Tells a back the browser made itself (the iPhone's edge swipe, the
/// phone's back, the browser's button) from one an in-app back arrow asked
/// for (N.172). Both reach the app as the browser's `popstate`; only the
/// first is already animated by the browser (Safari slides the page beneath
/// in as the finger moves), so the app's own pop animation after it plays
/// the same step twice.
class BrowserPops {
  /// How long after the browser's back the app's pop counts as that back:
  /// longer than any page transition.
  static const window = Duration(milliseconds: 1500);

  bool _appBack = false;
  DateTime? _browserPopAt;

  /// An in-app back arrow is about to step back in the browser's history.
  void appBack() => _appBack = true;

  /// The browser stepped back in its history, at [now].
  void popped(DateTime now) {
    if (_appBack) {
      _appBack = false;
      _browserPopAt = null;
    } else {
      _browserPopAt = now;
    }
  }

  /// The pop under way, at [now], is the browser's own back.
  bool popping(DateTime now) {
    final at = _browserPopAt;
    return at != null && now.difference(at) < window;
  }
}
