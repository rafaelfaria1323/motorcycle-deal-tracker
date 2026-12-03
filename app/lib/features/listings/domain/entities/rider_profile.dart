import 'package:equatable/equatable.dart';

import 'catalog_model.dart';
import 'listing_filters.dart';

/// The licence a newcomer holds, asked in the first minute (N.194).
enum RiderLicence { a1, a2, a }

/// The first minute's answers (N.194): licence, budget and district, which
/// become Ofertas' filters, sorted by Deal Score, from the ads already
/// collected (no new requests to the sites).
class const RiderProfile({
  required final RiderLicence licence,

  /// The most to spend, in euros; null: any price.
  final int? budget,

  /// One of `portugueseDistricts`; null: the whole country.
  final String? district,
}) extends Equatable {
  /// The budgets offered, in euros.
  static const budgets = [3000, 5000, 7500, 10000, 15000];

  /// Ofertas' filters for these answers. An A1 licence rides only
  /// [a1Models] (`a1ModelIds`); an A2 one the bikes that are or can be
  /// limited to 35 kW; an A licence any.
  ListingFilters filters({List<String> a1Models = const []}) => ListingFilters(
    motorcycleIds: licence == .a1 ? a1Models : const [],
    maxPrice: budget?.toDouble(),
    district: district,
    a2: licence == .a2 ? .restrictable : null,
  );

  @override
  List<Object?> get props => [licence, budget, district];
}

/// The engine size an A1 licence allows (125 cm³; its 11 kW limit is what
/// such a bike has).
const a1MaxEngineCc = 125;

/// The collected models an A1 licence can ride: those whose engine sizes
/// are known and all within [a1MaxEngineCc].
List<String> a1ModelIds(Iterable<CatalogModel> models) => [
  for (final model in models)
    if (model.isCollected &&
        model.engineCcMax != null &&
        model.engineCcMax! <= a1MaxEngineCc)
      model.id,
];
