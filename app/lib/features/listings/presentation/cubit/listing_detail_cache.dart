import 'dart:async';
import 'dart:collection';

import '../../../../core/auth/session_cubit.dart';
import '../../domain/entities/listing.dart';

/// The ads opened lately, in memory (N.201): one opened again shows at
/// once while a fresh copy loads. Emptied when the account changes, since
/// an ad carries the account's own figures (distance, colour, ...).
class ListingDetailCache {
  ListingDetailCache(SessionCubit session, {this.capacity = 20})
    : _account = _accountOf(session.state) {
    _subscription = session.stream.listen((state) {
      final account = _accountOf(state);
      if (account == _account) return;
      _account = account;
      _listings.clear();
    });
  }

  /// How many ads are kept; the least recently opened goes first.
  final int capacity;
  final _listings = LinkedHashMap<String, Listing>();
  String? _account;
  late final StreamSubscription<SessionState> _subscription;

  static String? _accountOf(SessionState session) =>
      session.signedIn ? session.userId : null;

  /// The ad last loaded with [id], now the most recent; null if none.
  Listing? operator [](String id) {
    final listing = _listings.remove(id);
    if (listing != null) _listings[id] = listing;
    return listing;
  }

  /// Keeps [listing] as the most recent, dropping the oldest past
  /// [capacity].
  void put(Listing listing) {
    _listings
      ..remove(listing.id)
      ..[listing.id] = listing;
    while (_listings.length > capacity) {
      _listings.remove(_listings.keys.first);
    }
  }

  /// Forgets [id] (the ad is gone).
  void remove(String id) => _listings.remove(id);

  Future<void> close() => _subscription.cancel();
}
