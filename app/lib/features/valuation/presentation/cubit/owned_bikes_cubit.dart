import 'package:equatable/equatable.dart';

import '../../../../core/auth/account_scoped_cubit.dart';
import '../../../../core/auth/session_cubit.dart';
import '../../domain/entities/maintenance_kind.dart';
import '../../domain/entities/owned_bike.dart';
import '../../domain/repositories/owned_bikes_repository.dart';
import '../maintenance_text.dart' show readingFromService;

enum OwnedBikesStatus { initial, loading, success, failure }

class const OwnedBikesState({
  final OwnedBikesStatus status = OwnedBikesStatus.initial,
  final List<OwnedBike> bikes = const [],
}) extends Equatable {
  /// The bike bought from ad [listingId]; null when none was.
  OwnedBike? boughtFrom(String listingId) {
    for (final bike in bikes) {
      if (bike.purchase.listingId == listingId) return bike;
    }
    return null;
  }

  /// The bike [id]; null when the account has none by it (or the list is
  /// not loaded).
  OwnedBike? byId(String id) {
    for (final bike in bikes) {
      if (bike.id == id) return bike;
    }
    return null;
  }

  @override
  List<Object?> get props => [status, bikes];
}

/// The account's own bikes ("A minha mota", N.67): shared by that page
/// and each ad's "Comprou esta mota?", so a purchase shows in both. Anonymous
/// sessions have none.
class OwnedBikesCubit extends AccountScopedCubit<OwnedBikesState> {
  OwnedBikesCubit(this._repository, this._session)
    : super(_session, const OwnedBikesState());

  final OwnedBikesRepository _repository;
  final SessionCubit _session;

  /// Bumped by each load: an answer to an older one is dropped.
  var _request = 0;

  @override
  Future<void> load() async {
    final account = accountGeneration;
    if (!isCurrentAccount(account)) return;
    final request = ++_request;
    if (!_session.state.signedIn) {
      emit(const OwnedBikesState(status: .success));
      return;
    }
    emit(OwnedBikesState(status: .loading, bikes: state.bikes));
    try {
      final bikes = await _repository.list();
      if (!isCurrentAccount(account) || request != _request) return;
      emit(OwnedBikesState(status: .success, bikes: bikes));
    } catch (_) {
      if (!isCurrentAccount(account) || request != _request) return;
      emit(OwnedBikesState(status: .failure, bikes: state.bikes));
    }
  }

  /// Adds a bike (or updates the one bought from the same ad); false when
  /// it was not saved.
  Future<bool> add(OwnedBikeDraft bike) => _write(() => _repository.add(bike));

  Future<bool> edit(String id, OwnedBikeDraft bike) =>
      _write(() => _repository.update(id, bike));

  /// Keeps [km] as bike [id]'s odometer reading of [on] (N.206).
  Future<bool> setOdometer(String id, int km, DateTime on) =>
      _write(() => _repository.setOdometer(id, km, on));

  Future<bool> remove(String id) => _write(() => _repository.delete(id));

  /// Marks "Depois da compra" point [key] of bike [id] done or not
  /// (N.213): shown at once, put back when it can't be saved (false).
  Future<bool> setHandoverItem(
    String id,
    String key, {
    required bool done,
  }) async {
    final account = accountGeneration;
    if (state.byId(id) == null || !isCurrentAccount(account)) return false;
    final after = _mark(id, key, done: done);
    try {
      await _repository.setHandoverDone(id, after);
      return true;
    } catch (_) {
      // Only this point goes back: another tapped meanwhile stays.
      if (isCurrentAccount(account)) _mark(id, key, done: !done);
      return false;
    }
  }

  /// Shows [key] of bike [id] as [done]; returns the bike's points done.
  Set<String> _mark(String id, String key, {required bool done}) {
    var marked = <String>{};
    emit(
      OwnedBikesState(
        status: state.status,
        bikes: [
          for (final bike in state.bikes)
            if (bike.id == id)
              bike.withHandoverDone(
                marked = done
                    ? {...bike.handoverDone, key}
                    : ({...bike.handoverDone}..remove(key)),
              )
            else
              bike,
        ],
      ),
    );
    return marked;
  }

  /// Logs [job] as done on [bike] (N.208); its km also become the
  /// odometer reading when they are the latest ([readingFromService]).
  Future<bool> logService(OwnedBike bike, ServiceDraft job) => _write(() async {
    await _repository.addService(bike.id, job);
    if (readingFromService(bike, job) case final reading?) {
      await _repository.setOdometer(bike.id, reading.km, reading.on);
    }
  });

  /// Removes the logged job [id] (N.208).
  Future<bool> removeService(String id) =>
      _write(() => _repository.deleteService(id));

  /// Runs [write], then reads the list again (its model's names and
  /// figures come from the database).
  Future<bool> _write(Future<void> Function() write) async {
    final account = accountGeneration;
    if (!isCurrentAccount(account)) return false;
    try {
      await write();
    } catch (_) {
      return false;
    }
    if (isCurrentAccount(account)) await load();
    return true;
  }
}
