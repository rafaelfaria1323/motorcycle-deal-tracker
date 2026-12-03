import '../../../../core/formatting/place_name.dart';
import '../../domain/entities/bike_care_sheet.dart';
import '../../domain/entities/bike_maintenance.dart';
import '../../domain/entities/bike_specs.dart';
import '../../domain/entities/listing.dart';
import '../../domain/entities/photo_hint.dart';
import '../../domain/entities/vehicle_recall.dart';

class const ListingModel({
  required super.id,
  required super.source,
  required super.url,
  required super.brand,
  required super.model,
  required super.status,
  required super.sellerType,
  required super.images,
  required super.firstSeenAt,
  required super.lastSeenAt,
  super.motorcycleId,
  super.duplicateOf,
  super.riskScore,
  super.year,
  super.mileage,
  super.mileageFromText,
  super.mileageMaxSeen,
  super.yearFirstSeen,
  super.dealScore,
  super.initialPrice,
  super.priceBeforeDrop,
  super.price,
  super.scoreBreakdown,
  super.sellerName,
  super.location,
  super.description,
  super.variant,
  super.registrations,
  super.hasFirstOwnerSignal,
  super.riskReasons,
  super.eClutch,
  super.serviceBook,
  super.origin,
  super.warrantyUntil,
  super.dealerWarrantyMonths,
  super.publishedAt,
  super.siteRefreshedAt,
  super.relistedFrom,
  super.relistedSince,
  super.relistedPrice,
  super.newPrice,
  super.newPriceCheckedAt,
  super.newPriceAdCount,
  super.engineCc,
  super.maintenance,
  super.specs,
  super.distanceKm,
  super.colour,
  super.myColour,
  super.marketPosition,
  super.photoHints,
  super.photoExamRequestedAt,
  super.photosExaminedAllAt,
  super.recalls,
}) extends Listing {
  /// The columns lists need (cards, alerts, other sources of a bike); the
  /// detail page loads the whole row. `distance_km`, `my_colour` and
  /// `market_position` are computed fields (from the caller's home and
  /// colours; the score breakdown), never part of `*`. Includes the optional card facts and risk-reason codes, not the
  /// description or full score breakdown, the bulk of a row.
  static const summaryColumns =
      'id, source, url, brand, model, motorcycle_id, duplicate_of, year, '
      'mileage, price, initial_price, price_before_drop, deal_score, '
      'risk_score, seller_type, location, images, status, first_seen_at, '
      'last_seen_at, distance_km, colour, my_colour, registrations, '
      'service_book, origin, warranty_until, dealer_warranty_months, '
      'seller_name, published_at, site_refreshed_at, market_position, '
      'card_risk_reasons:score_breakdown->risk_reasons, '
      'card_extras:score_breakdown->extras';

  factory ListingModel.fromJson(Map<String, dynamic> json) {
    // Present when the query embeds the matched model (detail page).
    final bike = json['motorcycles'] as Map<String, dynamic>?;
    // The dealers' new bikes for sale, else the typed list price (N.58).
    final fromAds = bike?['new_price_from_ads'] as num?;
    final breakdown = json['score_breakdown'] as Map<String, dynamic>?;
    final riskReasons = List<String>.from(
      json['card_risk_reasons'] as List? ??
          breakdown?['risk_reasons'] as List? ??
          const [],
    );
    final extras =
        json['card_extras'] as List? ?? breakdown?['extras'] as List?;
    return ListingModel(
      id: json['id'] as String,
      source: json['source'] as String,
      url: json['url'] as String,
      brand: json['brand'] as String,
      model: json['model'] as String,
      motorcycleId: json['motorcycle_id'] as String?,
      duplicateOf: json['duplicate_of'] as String?,
      riskScore: json['risk_score'] as int?,
      year: json['year'] as int?,
      mileage: json['mileage'] as int?,
      mileageFromText: json['mileage_from_text'] as bool? ?? false,
      mileageMaxSeen: json['mileage_max_seen'] as int?,
      yearFirstSeen: json['year_first_seen'] as int?,
      dealScore: json['deal_score'] as int?,
      initialPrice: (json['initial_price'] as num?)?.toDouble(),
      priceBeforeDrop: (json['price_before_drop'] as num?)?.toDouble(),
      price: (json['price'] as num?)?.toDouble(),
      scoreBreakdown: breakdown,
      sellerType: sellerTypeOf(json['seller_type'] as String?),
      sellerName: json['seller_name'] as String?,
      location: placeName(json['location'] as String?),
      description: json['description'] as String?,
      variant: json['variant'] as String?,
      images: List<String>.from(json['images'] as List? ?? const []),
      status: statusOf(json['status'] as String?),
      firstSeenAt: dateOf(json['first_seen_at']),
      lastSeenAt: dateOf(json['last_seen_at']),
      registrations: json['registrations'] as int?,
      hasFirstOwnerSignal: riskReasons.contains('first_owner'),
      riskReasons: riskReasons,
      eClutch: extras?.contains('e_clutch') ?? false,
      serviceBook: json['service_book'] as bool?,
      origin: json['origin'] as String?,
      warrantyUntil: dateOf(json['warranty_until']),
      dealerWarrantyMonths: json['dealer_warranty_months'] as int?,
      publishedAt: dateOf(json['published_at']),
      siteRefreshedAt: dateOf(json['site_refreshed_at']),
      relistedFrom: json['relisted_from'] as String?,
      relistedSince: dateOf(json['relisted_since']),
      relistedPrice: (json['relisted_price'] as num?)?.toDouble(),
      newPrice: (fromAds ?? bike?['new_price_reference'] as num?)?.toDouble(),
      newPriceCheckedAt: fromAds == null
          ? dateOf(bike?['new_price_checked_at'])
          : null,
      newPriceAdCount: fromAds == null
          ? null
          : bike?['new_price_ad_count'] as int?,
      engineCc: engineCcOf(bike),
      maintenance: maintenanceOf(bike),
      specs: specsOf(bike),
      distanceKm: (json['distance_km'] as num?)?.toInt(),
      colour: json['colour'] as String?,
      myColour: json['my_colour'] as bool? ?? false,
      marketPosition: (json['market_position'] as num?)?.toDouble(),
      photoHints: photoHintsOf(json['photo_hints']),
      photoExamRequestedAt: dateOf(json['photo_exam_requested_at']),
      photosExaminedAllAt: dateOf(json['photos_examined_all_at']),
      recalls: recallsOf(json['recalls']),
    );
  }

  /// `recalls` ([{case_number, published_on, name, alert_url, applies,
  /// ...}], N.86); entries without those are left out.
  static List<VehicleRecall> recallsOf(Object? value) => [
    if (value is List)
      for (final Object? recall in value)
        if (recall is Map<String, dynamic>)
          if (recall case {
            'case_number': final String caseNumber,
            'published_on': final String publishedOn,
            'name': final String name,
            'alert_url': final String alertUrl,
            'applies': final bool applies,
          })
            if (DateTime.tryParse(publishedOn) case final published?)
              VehicleRecall(
                caseNumber: caseNumber,
                publishedOn: published,
                name: name,
                alertUrl: alertUrl,
                applies: applies,
                productionDates: recall['production_dates'] as String?,
                recallCode: recall['recall_code'] as String?,
                dangerEn: recall['danger_en'] as String?,
                dangerPt: recall['danger_pt'] as String?,
                countryEn: recall['country_en'] as String?,
                countryPt: recall['country_pt'] as String?,
              ),
  ];

  /// `photo_hints` ([{code, photo, p}]); entries without a code or photo
  /// are left out.
  static List<PhotoHint> photoHintsOf(Object? value) => [
    if (value is List)
      for (final Object? hint in value)
        if (hint case {
          'code': final String code,
          'photo': final num photo,
          'p': final num share,
        })
          PhotoHint(code: code, photo: photo.toInt(), share: share.toDouble()),
  ];

  /// The middle of the model's engine range ("680-710" -> 695), or the one
  /// limit it has; null without either.
  static int? engineCcOf(Map<String, dynamic>? bike) {
    final min = (bike?['engine_cc_min'] as num?)?.toInt();
    final max = (bike?['engine_cc_max'] as num?)?.toInt();
    if (min == null || max == null) return min ?? max;
    return ((min + max) / 2).round();
  }

  /// The columns of `motorcycles` that [maintenanceOf] reads.
  static const maintenanceColumns =
      'front_tyre, rear_tyre, cylinders, service_interval_km, valve_check_km, '
      'fuel_l_per_100km';

  /// The model's maintenance figures; null when it has none.
  static BikeMaintenance? maintenanceOf(Map<String, dynamic>? bike) {
    if (bike == null) return null;
    final value = BikeMaintenance(
      frontTyre: bike['front_tyre'] as String?,
      rearTyre: bike['rear_tyre'] as String?,
      cylinders: (bike['cylinders'] as num?)?.toInt(),
      serviceIntervalKm: (bike['service_interval_km'] as num?)?.toInt(),
      valveCheckKm: (bike['valve_check_km'] as num?)?.toInt(),
      fuelPer100Km: (bike['fuel_l_per_100km'] as num?)?.toDouble(),
    );
    return value == const BikeMaintenance() ? null : value;
  }

  /// The columns of `motorcycles` that [careSheetOf] reads (N.163): only
  /// "A minha mota" selects them, never the lists.
  static const careSheetColumns =
      'oil_grade, oil_litres, oil_filter_litres, spark_plug, '
      'tyre_front_kpa, tyre_rear_kpa, chain_slack_min_mm, '
      'chain_slack_max_mm, coolant_litres, coolant_years, brake_fluid, '
      'brake_fluid_years, battery, clutch_play_min_mm, clutch_play_max_mm, '
      'manual_url, e_clutch_manual_url';

  /// The model's figures from its owner's manual; null when it has none.
  /// With [eClutch] (N.168), those of a bike with Honda's E-Clutch: its own
  /// manual when the model has one.
  static BikeCareSheet? careSheetOf(
    Map<String, dynamic>? bike, {
    bool eClutch = false,
  }) {
    if (bike == null) return null;
    double? decimal(String column) => (bike[column] as num?)?.toDouble();
    int? whole(String column) => (bike[column] as num?)?.toInt();
    final value = BikeCareSheet(
      oilGrade: bike['oil_grade'] as String?,
      oilLitres: decimal('oil_litres'),
      oilFilterLitres: decimal('oil_filter_litres'),
      sparkPlug: bike['spark_plug'] as String?,
      tyreFrontKpa: whole('tyre_front_kpa'),
      tyreRearKpa: whole('tyre_rear_kpa'),
      chainSlackMinMm: whole('chain_slack_min_mm'),
      chainSlackMaxMm: whole('chain_slack_max_mm'),
      coolantLitres: decimal('coolant_litres'),
      coolantYears: whole('coolant_years'),
      brakeFluid: bike['brake_fluid'] as String?,
      brakeFluidYears: whole('brake_fluid_years'),
      battery: bike['battery'] as String?,
      clutchPlayMinMm: whole('clutch_play_min_mm'),
      clutchPlayMaxMm: whole('clutch_play_max_mm'),
      manualUrl:
          (eClutch ? bike['e_clutch_manual_url'] as String? : null) ??
          bike['manual_url'] as String?,
      eClutch: eClutch,
    );
    return value == BikeCareSheet(eClutch: eClutch) ? null : value;
  }

  /// The columns of `motorcycles` that [specsOf] reads.
  static const specColumns =
      'power_kw, torque_nm, weight_kg, seat_height_mm, tank_l';

  /// The model's specifications; null when it has none.
  static BikeSpecs? specsOf(Map<String, dynamic>? bike) {
    if (bike == null) return null;
    final value = BikeSpecs(
      powerKw: (bike['power_kw'] as num?)?.toDouble(),
      torqueNm: (bike['torque_nm'] as num?)?.toDouble(),
      weightKg: (bike['weight_kg'] as num?)?.toInt(),
      seatHeightMm: (bike['seat_height_mm'] as num?)?.toInt(),
      tankLitres: (bike['tank_l'] as num?)?.toDouble(),
    );
    return value == const BikeSpecs() ? null : value;
  }

  /// Shared with `SavedSearchModel`; anything unrecognised is `unknown`.
  static SellerType sellerTypeOf(String? value) => switch (value) {
    'private' => SellerType.private,
    'dealer' => SellerType.dealer,
    _ => SellerType.unknown,
  };

  /// The database's `listing_status`; anything else reads as unknown.
  static ListingStatus statusOf(String? value) => switch (value) {
    'active' => ListingStatus.active,
    'price_changed' => ListingStatus.priceChanged,
    'removed' => ListingStatus.removed,
    'sold' => ListingStatus.sold,
    _ => ListingStatus.unknown,
  };

  /// Shared with the alert model; null when absent or unparseable.
  static DateTime? dateOf(Object? value) =>
      value is String ? DateTime.tryParse(value) : null;
}
