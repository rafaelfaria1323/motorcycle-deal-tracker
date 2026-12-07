import 'package:flutter_test/flutter_test.dart';
import 'package:motorcycle_deal_tracker/core/localization/localizations.dart';
import 'package:motorcycle_deal_tracker/features/favourites/domain/entities/favourite.dart';
import 'package:motorcycle_deal_tracker/features/favourites/presentation/model_weak_points.dart';
import 'package:motorcycle_deal_tracker/features/favourites/presentation/viewing_checklist.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/entities/listing.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/negotiation_text.dart';

List<String> _codes(String brand, String model, [int? year]) => [
  for (final p in modelWeakPoints(brand: brand, model: model, year: year))
    p.code,
];

Listing _bike(String brand, String model, {int? year}) => Listing(
  id: 'a',
  source: 'olx',
  url: 'https://www.olx.pt/x',
  brand: brand,
  model: model,
  year: year,
  status: ListingStatus.active,
  sellerType: SellerType.private,
  images: const [],
);

void main() {
  test('the MT-07 and its spellings, the starter switch until 2017', () {
    for (final model in ['MT-07', 'mt07', 'MT 07 ABS', 'MT-07 Pure']) {
      expect(_codes('Yamaha', model, 2015), [
        'frame_corrosion',
        'steering_bearings',
        'starter_switch',
      ], reason: model);
    }
    expect(_codes('yamaha ', 'MT-07', 2018), [
      'frame_corrosion',
      'steering_bearings',
    ]);
    // An unknown year keeps every point.
    expect(_codes('Yamaha', 'MT-07'), hasLength(3));
  });

  test('the Tracer is not an MT-07, and its faults end in 2019', () {
    expect(_codes('Yamaha', 'MT-07 Tracer', 2017), [
      'frame_corrosion',
      'starter_switch',
      'coolant_pipes',
    ]);
    expect(_codes('Yamaha', 'Tracer 700', 2020), ['frame_corrosion']);
    expect(_codes('Yamaha', 'Tracer 7 GT', 2023), ['frame_corrosion']);
  });

  test('the R models by year', () {
    expect(_codes('Yamaha', 'YZF-R7', 2022), ['frame_corrosion']);
    expect(_codes('Yamaha', 'R7', 1999), isEmpty);
    expect(_codes('Yamaha', 'YZF-R1', 2015), ['r1_gearbox', 'rear_linkage']);
    expect(_codes('Yamaha', 'R1M', 2016), ['rear_linkage']);
    expect(_codes('Yamaha', 'R3', 2016), ['coolant_reservoir']);
    expect(_codes('Yamaha', 'YZF-R3 ABS', 2016), ['coolant_reservoir']);
    expect(_codes('Yamaha', 'YZF-R1 ABS', 2020), ['rear_linkage']);
    expect(_codes('Yamaha', 'YZF-R3', 2019), isEmpty);
    // Not R1's: the R125 and the R1-Z share letters only.
    expect(_codes('Yamaha', 'YZF-R125', 2015), isEmpty);
  });

  test('Honda, and models or brands without a sourced point', () {
    expect(_codes('Honda', 'CB650R', 2020), [
      'indicator_relay',
      'exhaust_corrosion',
    ]);
    expect(_codes('Honda', 'CBR650R', 2021), ['side_stand']);
    expect(_codes('Honda', 'CB125R', 2019), ['exhaust_corrosion']);
    expect(_codes('Honda', 'CBR600RR', 2008), ['charging', 'rear_hub']);
    expect(_codes('Honda', 'CB300R', 2019), isEmpty);
    expect(_codes('Honda', 'CBR500R', 2019), isEmpty);
    expect(_codes('Honda', 'CB750 Hornet', 2023), isEmpty);
    expect(_codes('Yamaha', 'R9', 2025), isEmpty);
    expect(_codes('Kawasaki', 'MT-07', 2015), isEmpty);
  });

  test('every point has a title and a hint that names its source', () {
    for (final language in AppLanguage.values) {
      for (final point in ModelWeakPoint.values) {
        expect(point.key, matches(RegExp(r'^weak:[a-z0-9_]+$')));
        expect(weakPointTitle(point, language: language), isNotEmpty);
        final hint = weakPointHint(point, language: language);
        expect(hint, endsWith('.'));
        expect(
          hint,
          matches(RegExp(r'MCN|owners. club|clube de donos|Yamaha')),
          reason: point.code,
        );
      }
    }
  });

  test('a problem marked on one is noted, never a blocker', () {
    final bike = _bike('Yamaha', 'MT-07', year: 2016);
    final items = weakPointItems(bike);
    expect(items.map((i) => i.key), [
      'weak:frame_corrosion',
      'weak:steering_bearings',
      'weak:starter_switch',
    ]);
    expect(
      weakPointItems(bike, language: AppLanguage.english).first.title,
      'Frame and swingarm corrosion',
    );
    for (final item in items) {
      expect(isVisitBlocker(item.key), isFalse);
    }
    const issue = ChecklistEntry(mark: ChecklistMark.issue);
    expect(
      checklistIssuesText({'weak:steering_bearings': issue}, listing: bike),
      'Problema: Rolamentos da direção',
    );
    expect(
      visitFindings({'weak:steering_bearings': issue}, listing: bike).isEmpty,
      isTrue,
    );
    expect(
      checklistSummaryText({}, listing: bike),
      '18 pontos para ver na visita',
    );
  });
}
