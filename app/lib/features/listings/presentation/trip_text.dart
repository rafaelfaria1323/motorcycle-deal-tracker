import '../../../core/formatting/formatters.dart';
import '../../../core/localization/localizations.dart';
import '../../valuation/domain/entities/fuel_price.dart';
import '../../valuation/presentation/ownership_cost.dart';
import '../domain/entities/listing.dart';
import 'listing_card_text.dart' show scamReasons;

/// "Vale a viagem?" (N.212): what going to see a far bike costs against
/// what it saves on the market. Rules only, from the straight-line
/// distance, DGEG's petrol price and the ad's place in the market.

/// Below this straight-line distance the trip is too short to weigh.
const tripMinDistanceKm = 40;

/// Roads are about this much longer than the straight line in Portugal.
const tripRoadFactor = 1.3;

/// An average car's petrol, litres per 100 km.
const tripCarLitresPer100Km = 6.5;

/// Motorway tolls per km for a car (class 1: Lisboa to Porto on the A1 is
/// about 23 € for 300 km).
const tripTollPerKm = 0.07;

/// Average speed door to door, km/h.
const tripAverageSpeedKmh = 80;

/// The Risk Score from which an ad is a gamble to travel for (the offer's
/// own "risco alto", `offer_text.dart`).
const tripRiskyFrom = 50;

enum TripVerdict {
  /// The saving pays the trip at least three times over.
  worth,

  /// The saving pays the trip, not by much: only if the bike is as the ad
  /// says. Also a worthwhile saving on a risky ad.
  ifAsDescribed,

  /// The trip costs more than the saving, or the bike is dearer than the
  /// market.
  notWorth,
}

class const TripEstimate({
  /// One way, by road.
  required final int roadKm,

  /// There and back at [tripAverageSpeedKmh], in minutes.
  required final int minutes,

  /// There and back by car: petrol and tolls, in euros.
  required final double cost,

  /// The estimated value less the asking price (negative: dearer than the
  /// market); null without a price or a place in the market.
  required final double? saving,

  /// The bike's own petrol for the ride home, in euros.
  required final double rideHome,

  /// Null without [saving].
  required final TripVerdict? verdict,
  required final bool risky,
  required final FuelPrice fuelPrice,
});

/// The trip to see [listing]; null for a bike near home (under
/// [tripMinDistanceKm]), without a distance or a fuel price, or no longer
/// for sale.
TripEstimate? tripEstimate(Listing listing, {required FuelPrice? fuelPrice}) {
  final distance = listing.distanceKm;
  if (fuelPrice == null ||
      distance == null ||
      distance < tripMinDistanceKm ||
      listing.isRemoved) {
    return null;
  }
  final roadKm = (distance * tripRoadFactor / 5).round() * 5;
  final perKm =
      tripCarLitresPer100Km / 100 * fuelPrice.perLitre + tripTollPerKm;
  final cost = 2 * roadKm * perKm;
  final bikeLitres =
      listing.maintenance?.fuelPer100Km ??
      fuelConsumptionEstimate(listing.engineCc);

  final price = listing.askingPrice;
  final pct = listing.marketPosition;
  final saving = price == null || pct == null || pct >= 100
      ? null
      : price / (1 - pct / 100) - price;
  final risky =
      (listing.riskScore ?? 0) >= tripRiskyFrom ||
      listing.riskReasons.any(scamReasons.contains);
  final verdict = switch (saving) {
    null => null,
    final s when s >= 3 * cost =>
      risky ? TripVerdict.ifAsDescribed : TripVerdict.worth,
    final s when s >= cost => TripVerdict.ifAsDescribed,
    _ => TripVerdict.notWorth,
  };
  return TripEstimate(
    roadKm: roadKm,
    minutes: (2 * roadKm / tripAverageSpeedKmh * 60).round(),
    cost: cost,
    saving: saving,
    rideHome: roadKm * bikeLitres / 100 * fuelPrice.perLitre,
    verdict: verdict,
    risky: risky,
    fuelPrice: fuelPrice,
  );
}

/// "Compensa a viagem"; without a verdict, what the trip costs.
String tripHeadline(TripEstimate trip, {AppLanguage language = .portuguese}) {
  final m = language.messages;
  return switch (trip.verdict) {
    .worth => m.tripWorth,
    .ifAsDescribed => m.tripIfAsDescribed,
    .notWorth => m.tripNotWorth,
    null => m.tripCostOnly(cost: _euros(trip.cost, language)),
  };
}

/// The saving against the trip, in one sentence; null without a saving.
String? tripSavingLine(
  TripEstimate trip, {
  AppLanguage language = .portuguese,
}) {
  final saving = trip.saving;
  if (saving == null) return null;
  final m = language.messages;
  final cost = _euros(trip.cost, language);
  return saving > 0
      ? m.tripSaving(saving: _euros(saving, language), cost: cost)
      : m.tripDearer(amount: _euros(-saving, language), cost: cost);
}

/// The round trip, the ride home and, on a risky ad, what to ask first.
List<String> tripLines(
  TripEstimate trip, {
  AppLanguage language = .portuguese,
}) {
  final m = language.messages;
  return [
    m.tripRoundTrip(
      km: Formatters.mileage(2 * trip.roadKm, language: language),
      time: tripDuration(trip.minutes),
      cost: _euros(trip.cost, language),
    ),
    m.tripRideHome(cost: _euros(trip.rideHome, language)),
    if (trip.risky) m.tripRisky,
  ];
}

/// The assumptions behind the figures.
String tripFootnote(TripEstimate trip, {AppLanguage language = .portuguese}) =>
    language.messages.tripFootnote(
      factor: Formatters.decimal(tripRoadFactor, language: language),
      speed: '$tripAverageSpeedKmh',
      litres: Formatters.decimal(tripCarLitresPer100Km, language: language),
      perLitre: Formatters.decimal(
        trip.fuelPrice.perLitre,
        decimals: 3,
        language: language,
      ),
      day: Formatters.date(trip.fuelPrice.day),
      toll: Formatters.decimal(tripTollPerKm, decimals: 2, language: language),
    );

/// "3 h 30 min", to the nearest half hour; at least "30 min".
String tripDuration(int minutes) {
  final halves = (minutes / 30).round().clamp(1, 1 << 30);
  final hours = halves ~/ 2;
  final half = halves.isOdd;
  if (hours == 0) return '30 min';
  return half ? '$hours h 30 min' : '$hours h';
}

/// Whole euros, at least 1 €.
String _euros(double value, AppLanguage language) =>
    Formatters.price(value < 1 ? 1 : value.roundToDouble(), language: language);
