import 'package:flutter_test/flutter_test.dart';
import 'package:motorcycle_deal_tracker/features/valuation/domain/entities/maintenance_kind.dart';
import 'package:motorcycle_deal_tracker/features/valuation/domain/entities/owned_bike.dart';
import 'package:motorcycle_deal_tracker/features/valuation/domain/repositories/owned_bikes_repository.dart';
import 'package:motorcycle_deal_tracker/features/valuation/presentation/cubit/owned_bikes_cubit.dart';

import 'helpers/session_fixture.dart';

final _draft = OwnedBikeDraft(
  motorcycleId: 'mt07',
  listingId: 'ad1',
  year: 2021,
  boughtOn: DateTime(2026, 11, 12),
  pricePaid: 5600,
);

class _Bikes implements OwnedBikesRepository {
  final stored = <OwnedBike>[];
  var lists = 0;
  Error? writeError;

  @override
  Future<List<OwnedBike>> list() async {
    lists++;
    return List.of(stored);
  }

  @override
  Future<void> add(OwnedBikeDraft bike) async {
    if (writeError case final error?) throw error;
    stored.add(
      OwnedBike(
        id: 'b${stored.length}',
        purchase: bike,
        brand: 'Yamaha',
        model: 'MT-07',
      ),
    );
  }

  @override
  Future<void> update(String id, OwnedBikeDraft bike) async {
    if (writeError case final error?) throw error;
  }

  @override
  Future<void> setOdometer(String id, int km, DateTime on) async {
    if (writeError case final error?) throw error;
    final i = stored.indexWhere((b) => b.id == id);
    final b = stored[i];
    stored[i] = OwnedBike(
      id: b.id,
      purchase: b.purchase,
      brand: b.brand,
      model: b.model,
      odometer: (km: km, on: on),
      services: b.services,
    );
  }

  final handover = <String, Set<String>>{};

  @override
  Future<void> setHandoverDone(String id, Set<String> done) async {
    if (writeError case final error?) throw error;
    handover[id] = done;
  }

  @override
  Future<void> delete(String id) async {
    if (writeError case final error?) throw error;
    stored.removeWhere((b) => b.id == id);
  }

  @override
  Future<void> addService(String bikeId, ServiceDraft job) async {
    if (writeError case final error?) throw error;
    final i = stored.indexWhere((b) => b.id == bikeId);
    final b = stored[i];
    stored[i] = OwnedBike(
      id: b.id,
      purchase: b.purchase,
      brand: b.brand,
      model: b.model,
      odometer: b.odometer,
      services: [(id: 's${b.services.length}', done: job), ...b.services],
    );
  }

  @override
  Future<void> deleteService(String id) async {
    if (writeError case final error?) throw error;
    for (final (i, b) in stored.indexed) {
      stored[i] = OwnedBike(
        id: b.id,
        purchase: b.purchase,
        brand: b.brand,
        model: b.model,
        odometer: b.odometer,
        services: [
          for (final s in b.services)
            if (s.id != id) s,
        ],
      );
    }
  }

  @override
  Future<Map<String, int>> eClutchModels() async => const {};
}

void main() {
  test('an anonymous session has no bikes and asks for none', () async {
    final session = SessionFixture(accountId: null);
    final bikes = _Bikes();
    final cubit = session.track(OwnedBikesCubit(bikes, session.cubit));

    await cubit.load();

    expect(cubit.state.status, OwnedBikesStatus.success);
    expect(cubit.state.bikes, isEmpty);
    expect(bikes.lists, 0);
  });

  test('a purchase is kept, then read again with its model', () async {
    final session = SessionFixture();
    final bikes = _Bikes();
    final cubit = session.track(OwnedBikesCubit(bikes, session.cubit));

    expect(await cubit.add(_draft), isTrue);

    expect(cubit.state.status, OwnedBikesStatus.success);
    expect(cubit.state.boughtFrom('ad1')?.name, 'Yamaha MT-07');
    expect(cubit.state.boughtFrom('ad2'), isNull);

    // A reading is kept and read again (N.206).
    expect(await cubit.setOdometer('b0', 15000, DateTime(2026, 12, 5)), isTrue);
    expect(cubit.state.byId('b0')?.odometer, (
      km: 15000,
      on: DateTime(2026, 12, 5),
    ));

    expect(await cubit.remove('b0'), isTrue);
    expect(cubit.state.bikes, isEmpty);
  });

  test('a failed write says so and keeps the list', () async {
    final session = SessionFixture();
    final bikes = _Bikes()..writeError = StateError('offline');
    final cubit = session.track(OwnedBikesCubit(bikes, session.cubit));

    expect(await cubit.add(_draft), isFalse);
    expect(await cubit.edit('b0', _draft), isFalse);
    expect(await cubit.setOdometer('b0', 1, DateTime(2026, 12, 5)), isFalse);
    expect(await cubit.remove('b0'), isFalse);
    expect(await cubit.removeService('s0'), isFalse);
    expect(bikes.lists, 0);
  });

  // N.208: a job logged with the latest km also moves the odometer; one
  // logged late, from before the latest reading, leaves it alone.
  test('a logged job is kept and, the latest, updates the km', () async {
    final session = SessionFixture();
    final bikes = _Bikes();
    final cubit = session.track(OwnedBikesCubit(bikes, session.cubit));
    await cubit.add(_draft);
    await cubit.setOdometer('b0', 15000, DateTime(2026, 11, 1));

    final service = ServiceDraft(
      job: .service,
      doneOn: DateTime(2026, 12, 1),
      km: 15500,
      cost: 130,
    );
    expect(await cubit.logService(cubit.state.byId('b0')!, service), isTrue);
    expect(cubit.state.byId('b0')?.services.single.done, service);
    expect(cubit.state.byId('b0')?.odometer, (
      km: 15500,
      on: DateTime(2026, 12, 1),
    ));

    final late = ServiceDraft(
      job: .chain,
      doneOn: DateTime(2026, 6, 1),
      km: 12000,
    );
    expect(await cubit.logService(cubit.state.byId('b0')!, late), isTrue);
    expect(cubit.state.byId('b0')?.services, hasLength(2));
    expect(cubit.state.byId('b0')?.odometer?.km, 15500);

    expect(await cubit.removeService('s0'), isTrue);
    expect(cubit.state.byId('b0')?.services.single.done, late);
  });

  // N.213: a tick shows at once and is saved; one that can't be saved
  // goes back, and only it.
  test('"Depois da compra" ticks', () async {
    final session = SessionFixture();
    final bikes = _Bikes();
    final cubit = session.track(OwnedBikesCubit(bikes, session.cubit));
    await cubit.add(_draft);

    expect(await cubit.setHandoverItem('b0', 'insurance', done: true), isTrue);
    expect(cubit.state.byId('b0')?.handoverDone, {'insurance'});
    expect(bikes.handover['b0'], {'insurance'});

    bikes.writeError = StateError('offline');
    expect(await cubit.setHandoverItem('b0', 'iuc', done: true), isFalse);
    expect(cubit.state.byId('b0')?.handoverDone, {'insurance'});
    expect(
      await cubit.setHandoverItem('b0', 'insurance', done: false),
      isFalse,
    );
    expect(cubit.state.byId('b0')?.handoverDone, {'insurance'});

    bikes.writeError = null;
    expect(await cubit.setHandoverItem('b0', 'insurance', done: false), isTrue);
    expect(cubit.state.byId('b0')?.handoverDone, isEmpty);
    expect(await cubit.setHandoverItem('nope', 'iuc', done: true), isFalse);
  });

  test('a read that fails shows the failure', () async {
    final session = SessionFixture();
    final cubit = session.track(OwnedBikesCubit(_Failing(), session.cubit));

    await cubit.load();

    expect(cubit.state.status, OwnedBikesStatus.failure);
  });

  test('another account starts empty', () async {
    final session = SessionFixture();
    final bikes = _Bikes();
    final cubit = session.track(OwnedBikesCubit(bikes, session.cubit));
    await cubit.add(_draft);
    expect(cubit.state.bikes, hasLength(1));

    bikes.stored.clear();
    await session.changeAccount('other');
    await Future<void>.delayed(Duration.zero);

    expect(cubit.state.bikes, isEmpty);
  });
}

class _Failing extends _Bikes {
  @override
  Future<List<OwnedBike>> list() async => throw StateError('offline');
}
