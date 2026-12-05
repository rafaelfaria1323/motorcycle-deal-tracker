import 'package:equatable/equatable.dart';

/// The jobs A minha mota follows (N.177, N.208), with the codes the
/// service log keeps (`owned_bike_services.job`).
enum MaintenanceKind {
  service('service'),
  valveCheck('valve_check'),
  brakeFluid('brake_fluid'),
  tyres('tyres'),
  chain('chain');

  const MaintenanceKind(this.code);

  final String code;

  /// The job of [code]; null for one this version doesn't know.
  static MaintenanceKind? fromCode(String? code) {
    for (final kind in values) {
      if (kind.code == code) return kind;
    }
    return null;
  }
}

/// A job done on a bike, as the owner logs it (N.208).
class const ServiceDraft({
  required final MaintenanceKind job,
  required final DateTime doneOn,
  final int? km,
  final double? cost,
  final String? workshop,
  final String? note,
}) extends Equatable {
  @override
  List<Object?> get props => [job, doneOn, km, cost, workshop, note];
}

/// A logged job (`owned_bike_services`), by its id.
typedef ServiceRecord = ({String id, ServiceDraft done});
