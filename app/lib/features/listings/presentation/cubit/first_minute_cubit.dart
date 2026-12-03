import 'dart:async';

import 'package:equatable/equatable.dart';

import '../../../../core/auth/account_scoped_cubit.dart';
import '../../../../core/auth/session_cubit.dart';
import '../../domain/entities/listing_sort.dart';
import '../../domain/entities/rider_profile.dart';
import '../../domain/repositories/catalog_repository.dart';
import '../../domain/repositories/first_minute_store.dart';
import 'listings_cubit.dart';

/// Whether Ofertas asks the first minute's questions (N.194), and whether
/// an A1 licence has any model to show.
class const FirstMinuteState({
  final bool asking = false,
  final bool hasA1Models = false,
}) extends Equatable {
  @override
  List<Object?> get props => [asking, hasA1Models];
}

/// The first minute (N.194): a newcomer (an account that follows no
/// model, or an anonymous visitor) is asked licence, budget and district
/// once on this device; the answers become Ofertas' filters, best Deal
/// Score first, from what is already collected.
class FirstMinuteCubit extends AccountScopedCubit<FirstMinuteState> {
  FirstMinuteCubit(this._store, this._catalog, this._listings, this._session)
    : super(_session, const FirstMinuteState());

  final FirstMinuteStore _store;
  final CatalogRepository _catalog;
  final ListingsCubit _listings;
  final SessionCubit _session;

  /// The collected models an A1 licence can ride, from the last [load].
  var _a1Models = const <String>[];

  /// Whether [load] ran for this account.
  var _loaded = false;

  bool get loaded => _loaded;

  /// Whose answer it is: the account, or this device's anonymous visitor
  /// (whatever anonymous session it has).
  String? get _owner => _session.state.signedIn ? _session.state.userId : null;

  @override
  void resetForAccount() {
    _loaded = false;
    _a1Models = const [];
    super.resetForAccount();
  }

  /// Asks only when this device never settled it for the account and the
  /// account follows no model (an anonymous visitor follows none). Quiet
  /// on failure: Ofertas works without it.
  @override
  Future<void> load() async {
    final account = accountGeneration;
    _loaded = true;
    if (_store.isSettled(_owner)) {
      emit(const FirstMinuteState());
      return;
    }
    try {
      final models = await _catalog.getModels();
      if (!isCurrentAccount(account)) return;
      _a1Models = a1ModelIds(models);
      emit(
        FirstMinuteState(
          // An anonymous session's `tracked_by_me` is every collected
          // model, so only a signed-in account's own list counts here.
          asking:
              !_session.state.signedIn ||
              !models.any((model) => model.isTracked),
          hasA1Models: _a1Models.isNotEmpty,
        ),
      );
    } catch (_) {
      if (isCurrentAccount(account)) emit(const FirstMinuteState());
    }
  }

  /// Applies the answers to Ofertas (best Deal Score first) and doesn't
  /// ask again. An A1 licence without models to show changes nothing (the
  /// card offers "Escolher modelos" instead).
  Future<void> answer(RiderProfile profile) async {
    if (profile.licence == .a1 && _a1Models.isEmpty) return;
    await _settle();
    await _listings.applyFilters(
      profile.filters(a1Models: _a1Models),
      sort: ListingSort.dealScoreDesc,
    );
  }

  /// "Agora não": Ofertas as it is, and the questions not asked again.
  Future<void> skip() => _settle();

  Future<void> _settle() async {
    emit(const FirstMinuteState());
    try {
      await _store.settle(_owner);
    } catch (_) {
      // Not remembered: asked again on the next start, nothing worse.
    }
  }
}
