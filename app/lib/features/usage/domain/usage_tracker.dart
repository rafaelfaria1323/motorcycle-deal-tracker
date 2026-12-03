import 'dart:async';

import 'usage_feature.dart';
import 'usage_repository.dart';

/// Counts the screens and tools used in this session and sends the counts
/// in small batches (16.6, N.193): at most once a [interval], and when the
/// app leaves the screen. Nothing else is sent: no ad, no address, no
/// device, no third-party script or cookie. Each event of
/// [accountChanges] (the session's account changed) drops the counts not
/// sent yet: they would otherwise be filed under the next account.
class UsageTracker(
  final UsageRepository _repository, {
  final Duration interval = const Duration(minutes: 1),
  Stream<void>? accountChanges,
}) {
  this {
    _accounts = accountChanges?.listen((_) => _pending.clear());
  }

  StreamSubscription<void>? _accounts;
  final _pending = <String, int>{};
  Timer? _timer;
  Future<void>? _sending;
  String? _lastPath;

  void count(UsageFeature feature) {
    _pending.update(feature.wire, (n) => n + 1, ifAbsent: () => 1);
    _timer ??= Timer(interval, () {
      _timer = null;
      unawaited(flush());
    });
  }

  /// The screen [path] shows, once per change of address (a rebuild or a
  /// return to the same page doesn't count again).
  void countPath(String path) {
    if (path == _lastPath) return;
    _lastPath = path;
    final feature = usageFeatureForPath(path);
    if (feature != null) count(feature);
  }

  /// Sends what is pending. A failure keeps the counts for the next try;
  /// they are only numbers, so a lost batch costs nothing but accuracy.
  Future<void> flush() async {
    // While a batch is on its way, the counts since wait for the timer.
    final inFlight = _sending;
    if (inFlight != null) {
      await inFlight;
      return;
    }
    _timer?.cancel();
    _timer = null;
    if (_pending.isEmpty) return;
    final batch = Map.of(_pending);
    _pending.clear();
    final sending = _send(batch);
    _sending = sending;
    try {
      await sending;
    } finally {
      _sending = null;
    }
  }

  Future<void> _send(Map<String, int> batch) async {
    try {
      await _repository.record(batch);
    } catch (_) {
      batch.forEach(
        (feature, uses) =>
            _pending.update(feature, (n) => n + uses, ifAbsent: () => uses),
      );
    }
  }

  void dispose() {
    _timer?.cancel();
    unawaited(_accounts?.cancel());
  }
}
