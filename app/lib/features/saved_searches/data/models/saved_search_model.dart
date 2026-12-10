import '../../../listings/domain/entities/listing.dart';
import '../../../listings/domain/entities/listing_filters.dart';
import '../../domain/entities/saved_search.dart';
import '../../../listings/data/models/listing_model.dart';

class SavedSearchModel {
  const SavedSearchModel._();

  static SavedSearch fromJson(Map<String, dynamic> json) {
    return SavedSearch(
      id: json['id'] as String,
      name: json['name'] as String?,
      filters: ListingFilters(
        motorcycleIds: List<String>.from(
          json['motorcycle_ids'] as List? ?? const [],
        ),
        minYear: json['min_year'] as int?,
        maxYear: json['max_year'] as int?,
        minPrice: (json['min_price'] as num?)?.toDouble(),
        maxPrice: (json['max_price'] as num?)?.toDouble(),
        maxMileage: json['max_mileage'] as int?,
        district: json['district'] as String?,
        sellerType: _sellerType(json['seller_type'] as String?),
        minDealScore: json['min_deal_score'] as int?,
        maxRiskScore: json['max_risk_score'] as int?,
        maxDistanceKm: json['max_distance_km'] as int?,
        extras: List<String>.from(json['extras'] as List? ?? const []),
        onlyMyColours: json['only_my_colours'] as bool? ?? false,
        a2: _a2(json['a2'] as String?),
      ),
      createdAt: DateTime.parse(json['created_at'] as String),
      notifyNewListing: json['notify_new_listing'] as bool? ?? true,
      notifyPriceReduction: json['notify_price_reduction'] as bool? ?? true,
      notifyExcellentDeal: json['notify_excellent_deal'] as bool? ?? false,
      notifyListingRemoved: json['notify_listing_removed'] as bool? ?? false,
      expiresAt: switch (json['expires_at']) {
        final String at => DateTime.parse(at),
        _ => null,
      },
    );
  }

  static Map<String, Object?> _criteria(ListingFilters filters) => {
    'motorcycle_ids': filters.motorcycleIds,
    'min_year': filters.minYear,
    'max_year': filters.maxYear,
    'min_price': filters.minPrice,
    'max_price': filters.maxPrice,
    'max_mileage': filters.maxMileage,
    'district': filters.district,
    'seller_type': filters.sellerType?.name,
    'min_deal_score': filters.minDealScore,
    'max_risk_score': filters.maxRiskScore,
    'max_distance_km': filters.maxDistanceKm,
    'extras': filters.extras,
    'only_my_colours': filters.onlyMyColours,
    'a2': filters.a2?.name,
  };

  /// The row to insert. `user_id` is filled in by the database
  /// (`default auth.uid()`), so the app never sends it.
  static Map<String, Object?> toInsert(String name, ListingFilters filters) {
    return {'name': name, ..._criteria(filters)};
  }

  /// The columns an edit may change. Cleared criteria are sent as explicit
  /// nulls, which is how "any" is stored. `user_id` is never touched. An
  /// edit makes a search the app made by itself the owner's: it no longer
  /// ends (`expires_at`, N.228).
  static Map<String, Object?> toUpdate(SavedSearch search) {
    return {
      'name': search.name,
      ..._criteria(search.filters),
      'notify_new_listing': search.notifyNewListing,
      'notify_price_reduction': search.notifyPriceReduction,
      'notify_excellent_deal': search.notifyExcellentDeal,
      'notify_listing_removed': search.notifyListingRemoved,
      'expires_at': null,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
  }

  // An unknown value (a later build's) reads as no criterion.
  static A2Fit? _a2(String? value) =>
      A2Fit.values.where((fit) => fit.name == value).firstOrNull;

  // In a saved search, null means "any", so "unknown" is the same as null.
  static SellerType? _sellerType(String? value) {
    final type = ListingModel.sellerTypeOf(value);
    return type == .unknown ? null : type;
  }
}
