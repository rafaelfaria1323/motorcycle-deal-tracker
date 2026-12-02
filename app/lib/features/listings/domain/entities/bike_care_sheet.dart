import 'package:equatable/equatable.dart';

/// A catalog model's figures from its official owner's manual (N.163,
/// `motorcycles`' `oil_grade` ... `manual_url`): what an owner needs for
/// the oil, the spark plug, the tyres, the chain, the fluids and the
/// battery. Any of them may be unknown (a model an account added).
class const BikeCareSheet({
  /// "SAE 10W-40, API SG, JASO MA".
  final String? oilGrade,

  /// Litres to refill after draining.
  final double? oilLitres,

  /// Litres with the oil filter changed; null for an engine without one.
  final double? oilFilterLitres,
  final String? sparkPlug,

  /// Cold pressures, rider alone, kPa.
  final int? tyreFrontKpa,
  final int? tyreRearKpa,
  final int? chainSlackMinMm,
  final int? chainSlackMaxMm,
  final double? coolantLitres,
  final int? coolantYears,

  /// "DOT 4".
  final String? brakeFluid,
  final int? brakeFluidYears,

  /// The battery model ("YTZ10S").
  final String? battery,

  /// The clutch lever's free play, mm (N.168).
  final int? clutchPlayMinMm,
  final int? clutchPlayMaxMm,

  /// The maker's own page or PDF of the manual, in Portuguese: the
  /// E-Clutch version's own when [eClutch].
  final String? manualUrl,

  /// The sheet of a bike with Honda's E-Clutch (N.168): its clutch play is
  /// measured with the ignition off.
  final bool eClutch = false,
}) extends Equatable {
  @override
  List<Object?> get props => [
    oilGrade,
    oilLitres,
    oilFilterLitres,
    sparkPlug,
    tyreFrontKpa,
    tyreRearKpa,
    chainSlackMinMm,
    chainSlackMaxMm,
    coolantLitres,
    coolantYears,
    brakeFluid,
    brakeFluidYears,
    battery,
    clutchPlayMinMm,
    clutchPlayMaxMm,
    manualUrl,
    eClutch,
  ];
}
