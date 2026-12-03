import 'dart:async';

import '../../../app/di/injection.dart';
import '../domain/usage_feature.dart';
import '../domain/usage_tracker.dart';

/// Counts one use of [feature] (16.6, N.193). Without a tracker (a test
/// that doesn't register one) it counts nothing.
void countUse(UsageFeature feature) {
  if (getIt.isRegistered<UsageTracker>()) getIt<UsageTracker>().count(feature);
}

/// Sends the pending counts (the app leaving the screen).
void flushUses() {
  if (getIt.isRegistered<UsageTracker>()) {
    unawaited(getIt<UsageTracker>().flush());
  }
}

/// Counts the screen an address shows, once per change of address.
void countPath(String path) {
  if (getIt.isRegistered<UsageTracker>()) {
    getIt<UsageTracker>().countPath(path);
  }
}
