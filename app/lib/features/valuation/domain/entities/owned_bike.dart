import 'package:equatable/equatable.dart';

import '../../../listings/domain/entities/bike_care_sheet.dart';
import '../../../listings/domain/entities/bike_maintenance.dart';
import '../../../listings/domain/entities/vehicle_recall.dart';
import 'guide_video.dart';
import 'maintenance_kind.dart';

/// What the owner tells about a bike they bought ("Comprou esta mota?", N.67).
class const OwnedBikeDraft({
  required final String motorcycleId,
  required final int year,
  required final DateTime boughtOn,

  /// The ad it was bought from.
  final String? listingId,
  final int? pricePaid,
  final int? mileageAtPurchase,

  /// It has Honda's E-Clutch (N.168): only a model and year that offer it.
  final bool eClutch = false,
}) extends Equatable {
  @override
  List<Object?> get props => [
    motorcycleId,
    year,
    boughtOn,
    listingId,
    pricePaid,
    mileageAtPurchase,
    eClutch,
  ];
}

/// The km the owner read on the bike's odometer [on] a day (N.206).
typedef OdometerReading = ({int km, DateTime on});

/// A month's value of a bike (`owned_bike_values`, N.80): [month] is the
/// month's first day.
typedef MonthlyValue = ({DateTime month, double value});

/// A bike of the account's own (`owned_bikes`), with its model's names
/// and the facts "A minha mota" values and services it by.
class const OwnedBike({
  required final String id,
  required final OwnedBikeDraft purchase,
  required final String brand,
  required final String model,
  final int? engineCc,
  final BikeMaintenance? maintenance,

  /// The first model year its model offers Honda's E-Clutch in (N.168);
  /// null for a model without it.
  final int? eClutchFrom,

  /// Its model's figures from the owner's manual (N.163).
  final BikeCareSheet? careSheet,

  /// Its model's guide videos (N.164), those found only.
  final List<GuideVideo> videos = const [],

  /// The latest odometer reading the owner typed (N.206); null before
  /// the first.
  final OdometerReading? odometer,

  /// The values kept once a month, the latest first.
  final List<MonthlyValue> values = const [],

  /// The jobs the owner logged (N.208), the latest first.
  final List<ServiceRecord> services = const [],

  /// The EU recalls of its model (`owned_bikes.recalls`, N.87), `applies`
  /// for its year.
  final List<VehicleRecall> recalls = const [],

  /// The keys of the "Depois da compra" points done (N.213).
  final Set<String> handoverDone = const {},
}) extends Equatable {
  String get name => '$brand $model';

  /// The same bike with [done] as its "Depois da compra" points done.
  OwnedBike withHandoverDone(Set<String> done) => OwnedBike(
    id: id,
    purchase: purchase,
    brand: brand,
    model: model,
    engineCc: engineCc,
    maintenance: maintenance,
    eClutchFrom: eClutchFrom,
    careSheet: careSheet,
    videos: videos,
    odometer: odometer,
    values: values,
    services: services,
    recalls: recalls,
    handoverDone: done,
  );

  @override
  List<Object?> get props => [
    id,
    purchase,
    brand,
    model,
    engineCc,
    maintenance,
    eClutchFrom,
    careSheet,
    videos,
    odometer,
    values,
    services,
    recalls,
    handoverDone,
  ];
}
