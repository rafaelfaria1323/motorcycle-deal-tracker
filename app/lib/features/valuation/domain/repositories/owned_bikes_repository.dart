import '../entities/maintenance_kind.dart';
import '../entities/owned_bike.dart';

abstract interface class OwnedBikesRepository {
  /// The current account's bikes, the latest bought first.
  Future<List<OwnedBike>> list();

  /// The catalog's models with Honda's E-Clutch, each with the first model
  /// year that offers it (N.168): the purchase form's switch.
  Future<Map<String, int>> eClutchModels();

  /// Adds a bike; one bought from an ad already kept is updated instead.
  Future<void> add(OwnedBikeDraft bike);

  /// Replaces what the owner told about bike [id].
  Future<void> update(String id, OwnedBikeDraft bike);

  /// Keeps [km] as bike [id]'s odometer reading of [on] (N.206).
  Future<void> setOdometer(String id, int km, DateTime on);

  /// Keeps [done] as bike [id]'s "Depois da compra" points done (N.213).
  Future<void> setHandoverDone(String id, Set<String> done);

  Future<void> delete(String id);

  /// Logs [job] as done on bike [bikeId] (N.208).
  Future<void> addService(String bikeId, ServiceDraft job);

  /// Removes the logged job [id].
  Future<void> deleteService(String id);
}
