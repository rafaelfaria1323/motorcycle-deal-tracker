import '../entities/catalog_model.dart';
import '../entities/site_model.dart';

/// The catalog changes below need a signed-in account; they throw otherwise.
abstract interface class CatalogRepository {
  /// Every catalog model, tracked or not.
  Future<List<CatalogModel>> getModels();

  Future<void> setTracked(String motorcycleId, {required bool tracked});

  /// The account's first year for the model and its last one (null:
  /// none, N.108): only those years are in its Ofertas, alerts and summary.
  Future<void> setYears(
    String motorcycleId, {
    required int minYear,
    int? maxYear,
  });

  /// The account's favourite colours for the model (codes).
  Future<void> setColours(String motorcycleId, List<String> colours);

  /// Sets the new-bike list price, checked today; null clears it.
  Future<void> setNewPrice(String motorcycleId, double? price);

  /// Corrects the model's engine size range (both null: any) and its
  /// other names, which decide the ads that match it (N.154). Only while
  /// no other account follows it, or by an admin.
  Future<void> setDetails(
    String motorcycleId, {
    required int? engineCcMin,
    required int? engineCcMax,
    required List<String> aliases,
  });

  /// Takes the model out of the catalog (N.154); its ads stay, unmatched.
  /// Refused while another account follows it, or a saved search or an
  /// owned bike uses it.
  Future<void> removeModel(String motorcycleId);

  /// The brands the sites offer, for the model picker (filled by the
  /// collector; empty before its first run).
  Future<List<SiteMake>> getSiteMakes();

  /// The models both sites offer for a brand.
  Future<List<SiteModel>> getSiteModels(String makeId);

  /// Adds a model, tracked on both sources from the next collection;
  /// missing searches are generated automatically. The engine size range
  /// tells it apart from other sizes of the same family (Forza 125 / 350).
  Future<void> addModel({
    required String brand,
    required String model,
    required int minYear,
    String? olxSearch,
    String? standvirtualSearch,
    List<String> aliases = const [],
    int? engineCcMin,
    int? engineCcMax,
  });
}
