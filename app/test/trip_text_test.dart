import 'package:flutter_test/flutter_test.dart';
import 'package:motorcycle_deal_tracker/core/formatting/formatters.dart';
import 'package:motorcycle_deal_tracker/core/localization/app_language.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/entities/listing.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/trip_text.dart';
import 'package:motorcycle_deal_tracker/features/valuation/domain/entities/fuel_price.dart';

final _fuel = FuelPrice(perLitre: 1.8, day: DateTime(2026, 12, 1));

/// 100 km away in a straight line: 130 km by road, 260 there and back.
/// The car: 260 × (6.5 l/100 km × 1,80 € + 0,07 €) = 48,62 €.
Listing _bike({
  int? distanceKm = 100,
  double? price = 6000,
  double? marketPosition = 25,
  int? riskScore = 10,
  List<String> riskReasons = const [],
  ListingStatus status = ListingStatus.active,
}) => Listing(
  id: 'l1',
  source: 'olx',
  url: 'https://www.olx.pt/d/anuncio/x.html',
  brand: 'Yamaha',
  model: 'MT-07',
  status: status,
  sellerType: SellerType.private,
  images: const [],
  price: price,
  engineCc: 700,
  distanceKm: distanceKm,
  marketPosition: marketPosition,
  riskScore: riskScore,
  riskReasons: riskReasons,
);

/// The asking price of 6 000 € with this saving against the market.
double _positionFor(double saving) => (1 - 6000 / (6000 + saving)) * 100;

void main() {
  test('only for a bike far from home, with a fuel price, still on sale', () {
    expect(tripEstimate(_bike(distanceKm: 39), fuelPrice: _fuel), isNull);
    expect(tripEstimate(_bike(distanceKm: null), fuelPrice: _fuel), isNull);
    expect(tripEstimate(_bike(), fuelPrice: null), isNull);
    expect(
      tripEstimate(_bike(status: ListingStatus.removed), fuelPrice: _fuel),
      isNull,
    );
    expect(tripEstimate(_bike(distanceKm: 40), fuelPrice: _fuel), isNotNull);
  });

  test('the round trip by road, its time and cost, the ride home', () {
    final trip = tripEstimate(_bike(), fuelPrice: _fuel)!;
    expect(trip.roadKm, 130);
    expect(trip.minutes, 195);
    expect(trip.cost, closeTo(48.62, 0.01));
    // 130 km at 4,6 l/100 km (a 700 cc bike) and 1,80 €/l.
    expect(trip.rideHome, closeTo(10.76, 0.01));
    expect(trip.saving, closeTo(2000, 0.01));
    expect(tripLines(trip), [
      'Ida e volta de carro: ${Formatters.mileage(260)}, 3 h 30 min ao '
          'volante, cerca de ${Formatters.price(49)} de gasolina e portagens',
      'Se a comprar na visita, volte nela: cerca de '
          '${Formatters.price(11)} de gasolina',
    ]);
  });

  group('the verdict', () {
    TripEstimate trip({
      double? saving,
      int riskScore = 10,
      List<String> r = const [],
    }) => tripEstimate(
      _bike(
        marketPosition: saving == null ? null : _positionFor(saving),
        riskScore: riskScore,
        riskReasons: r,
      ),
      fuelPrice: _fuel,
    )!;

    test('worth it when the saving pays the trip three times', () {
      final t = trip(saving: 2000);
      expect(t.verdict, TripVerdict.worth);
      expect(tripHeadline(t), 'Compensa a viagem');
      expect(
        tripSavingLine(t),
        'Fica cerca de ${Formatters.price(2000)} abaixo do mercado e a '
        'viagem custa cerca de ${Formatters.price(49)}.',
      );
      expect(tripHeadline(t, language: AppLanguage.english), 'Worth the trip');
    });

    test('only if as described when it pays the trip, not by much', () {
      expect(trip(saving: 100).verdict, TripVerdict.ifAsDescribed);
      expect(
        tripHeadline(trip(saving: 100)),
        'Compensa se a mota estiver como no anúncio',
      );
    });

    test('not worth it when the trip costs more, or the bike is dearer', () {
      expect(trip(saving: 20).verdict, TripVerdict.notWorth);
      final dearer = trip(saving: -500);
      expect(dearer.verdict, TripVerdict.notWorth);
      expect(tripHeadline(dearer), 'A viagem não compensa');
      expect(tripSavingLine(dearer), startsWith('Pede cerca de '));
    });

    test('a risky ad is never more than "if as described"', () {
      final risky = trip(saving: 2000, riskScore: 60);
      expect(risky.verdict, TripVerdict.ifAsDescribed);
      expect(tripLines(risky), hasLength(3));
      expect(tripLines(risky).last, startsWith('O risco deste anúncio é alto'));
      final scam = trip(saving: 2000, r: ['asks_payment_first']);
      expect(scam.risky, isTrue);
      expect(scam.verdict, TripVerdict.ifAsDescribed);
    });

    test('without a place in the market, only the cost', () {
      final t = trip();
      expect(t.verdict, isNull);
      expect(tripHeadline(t), 'Cerca de ${Formatters.price(49)} para ir ver');
      expect(tripSavingLine(t), isNull);
    });
  });

  test('the footnote states the assumptions', () {
    final trip = tripEstimate(_bike(), fuelPrice: _fuel)!;
    expect(
      tripFootnote(trip),
      'Estrada estimada em 1,3 vezes a distância em linha reta, a 80 km/h; '
      'carro a 6,5 l/100 km com gasolina 95 a 1,800 €/l (média nacional de '
      '${Formatters.date(DateTime(2026, 12, 1))}) e portagens a 0,07 €/km.',
    );
  });

  test('durations to the nearest half hour', () {
    expect(tripDuration(10), '30 min');
    expect(tripDuration(60), '1 h');
    expect(tripDuration(75), '1 h 30 min');
    expect(tripDuration(195), '3 h 30 min');
  });
}
