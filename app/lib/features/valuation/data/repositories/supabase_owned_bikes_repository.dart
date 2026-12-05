import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../listings/data/models/listing_model.dart';
import '../../domain/entities/guide_video.dart';
import '../../domain/entities/owned_bike.dart';
import '../../domain/repositories/owned_bikes_repository.dart';

class SupabaseOwnedBikesRepository implements OwnedBikesRepository {
  SupabaseOwnedBikesRepository(this._client);

  final SupabaseClient _client;

  static const _table = 'owned_bikes';

  /// The columns of `model_videos` [guideVideosFrom] reads (N.164).
  static const videoColumns =
      'guide, language, video_id, title, channel, duration_seconds';

  static const columns =
      'id, motorcycle_id, listing_id, year, price_paid, '
      'mileage_at_purchase, bought_on, e_clutch, odometer_km, '
      'odometer_read_on, motorcycles(brand, model, '
      'engine_cc_min, engine_cc_max, e_clutch_from, '
      '${ListingModel.maintenanceColumns}, '
      '${ListingModel.careSheetColumns}, model_videos($videoColumns)), '
      'owned_bike_values(month, value), recalls';

  @override
  Future<List<OwnedBike>> list() async {
    // Row-level security returns only the account's own bikes.
    final rows = await _client
        .from(_table)
        .select(columns)
        .order('bought_on', ascending: false)
        .order('created_at', ascending: false);
    return [for (final row in rows) ownedBikeFrom(row)];
  }

  @override
  Future<Map<String, int>> eClutchModels() async {
    final rows = await _client
        .from('motorcycles')
        .select('id, e_clutch_from')
        .not('e_clutch_from', 'is', null);
    return eClutchModelsFrom(rows);
  }

  @override
  Future<void> add(OwnedBikeDraft bike) async {
    final row = ownedBikeRow(bike);
    // The user id defaults to the signed-in account.
    if (bike.listingId == null) {
      await _client.from(_table).insert(row);
    } else {
      await _client.from(_table).upsert(row, onConflict: 'user_id,listing_id');
    }
  }

  @override
  Future<void> update(String id, OwnedBikeDraft bike) async {
    await _client.from(_table).update(ownedBikeRow(bike)).eq('id', id);
  }

  @override
  Future<void> setOdometer(String id, int km, DateTime on) async {
    await _client.from(_table).update(odometerRow(km, on)).eq('id', id);
  }

  @override
  Future<void> delete(String id) async {
    await _client.from(_table).delete().eq('id', id);
  }
}

/// The columns an [OwnedBikeDraft] writes.
Map<String, Object?> ownedBikeRow(OwnedBikeDraft bike) => {
  'motorcycle_id': bike.motorcycleId,
  'listing_id': bike.listingId,
  'year': bike.year,
  'price_paid': bike.pricePaid,
  'mileage_at_purchase': bike.mileageAtPurchase,
  'bought_on': _day(bike.boughtOn),
  'e_clutch': bike.eClutch,
};

/// The columns an odometer reading writes (N.206): the purchase form's
/// [ownedBikeRow] leaves them alone.
Map<String, Object?> odometerRow(int km, DateTime on) => {
  'odometer_km': km,
  'odometer_read_on': _day(on),
};

/// The catalog's models with Honda's E-Clutch, each with its first model
/// year (N.168).
Map<String, int> eClutchModelsFrom(List<dynamic> rows) => {
  for (final row in rows.cast<Map<String, dynamic>>())
    if (row case {'id': final String id, 'e_clutch_from': final num from})
      id: from.toInt(),
};

String _day(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

/// A row of `owned_bikes` with its model ([SupabaseOwnedBikesRepository.columns]).
OwnedBike ownedBikeFrom(Map<String, dynamic> row) {
  final model = row['motorcycles'] as Map<String, dynamic>;
  final eClutch = row['e_clutch'] as bool? ?? false;
  return OwnedBike(
    id: row['id'] as String,
    purchase: OwnedBikeDraft(
      motorcycleId: row['motorcycle_id'] as String,
      listingId: row['listing_id'] as String?,
      year: (row['year'] as num).toInt(),
      pricePaid: (row['price_paid'] as num?)?.toInt(),
      mileageAtPurchase: (row['mileage_at_purchase'] as num?)?.toInt(),
      boughtOn: DateTime.parse(row['bought_on'] as String),
      eClutch: eClutch,
    ),
    brand: model['brand'] as String,
    model: model['model'] as String,
    engineCc: ListingModel.engineCcOf(model),
    maintenance: ListingModel.maintenanceOf(model),
    eClutchFrom: (model['e_clutch_from'] as num?)?.toInt(),
    careSheet: ListingModel.careSheetOf(model, eClutch: eClutch),
    videos: guideVideosFrom(model['model_videos'] as List<dynamic>?),
    odometer: switch ((row['odometer_km'], row['odometer_read_on'])) {
      (final num km, final String on) => (
        km: km.toInt(),
        on: DateTime.parse(on),
      ),
      _ => null,
    },
    values: monthlyValuesFrom(row['owned_bike_values'] as List<dynamic>?),
    recalls: ListingModel.recallsOf(row['recalls']),
  );
}

/// The embedded `model_videos` rows that hold a video (N.164); the
/// searches that found none are left out.
List<GuideVideo> guideVideosFrom(List<dynamic>? rows) => [
  for (final row in (rows ?? const []).cast<Map<String, dynamic>>())
    if (row case {
      'guide': final String guide,
      'language': final String language,
      'video_id': final String videoId,
      'title': final String title,
    })
      GuideVideo(
        guide: guide,
        language: language,
        videoId: videoId,
        title: title,
        channel: row['channel'] as String?,
        durationSeconds: (row['duration_seconds'] as num?)?.toInt(),
      ),
];

/// The embedded `owned_bike_values` rows, the latest month first.
List<MonthlyValue> monthlyValuesFrom(List<dynamic>? rows) => [
  for (final row in (rows ?? const []).cast<Map<String, dynamic>>())
    (
      month: DateTime.parse(row['month'] as String),
      value: (row['value'] as num).toDouble(),
    ),
]..sort((a, b) => b.month.compareTo(a.month));
