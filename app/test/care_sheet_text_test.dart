import 'package:flutter_test/flutter_test.dart';
import 'package:motorcycle_deal_tracker/features/listings/data/models/listing_model.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/entities/bike_care_sheet.dart';
import 'package:motorcycle_deal_tracker/features/valuation/presentation/care_sheet_text.dart';
import 'package:motorcycle_deal_tracker/features/valuation/presentation/maintenance_guide_text.dart';

// The MT-07's row, as the database sends it (N.163).
const _mt07 = {
  'oil_grade': 'SAE 10W-40, API SG, JASO MA',
  'oil_litres': 2.3,
  'oil_filter_litres': 2.6,
  'spark_plug': 'NGK LMAR8A-9',
  'tyre_front_kpa': 225,
  'tyre_rear_kpa': 250,
  'chain_slack_min_mm': 51,
  'chain_slack_max_mm': 56,
  'coolant_litres': 1.6,
  'coolant_years': 3,
  'brake_fluid': 'DOT 4',
  'brake_fluid_years': 2,
  'battery': 'YTZ10S',
  'clutch_play_min_mm': null,
  'clutch_play_max_mm': null,
  'e_clutch_manual_url': null,
  'manual_url': 'https://library.ymcapps.net/library/om/contents/pdf/10/D49-F819D-P0_06.pdf',
};

void main() {
  group('careSheetOf', () {
    test('reads every figure', () {
      final sheet = ListingModel.careSheetOf(_mt07)!;
      expect(sheet.oilLitres, 2.3);
      expect(sheet.tyreRearKpa, 250);
      expect(sheet.chainSlackMaxMm, 56);
      expect(sheet.battery, 'YTZ10S');
    });

    test('a model without figures has no sheet', () {
      expect(ListingModel.careSheetOf({'brand': 'Yamaha'}), isNull);
      expect(ListingModel.careSheetOf(null), isNull);
    });

    test('its columns are what it reads', () {
      expect(
        ListingModel.careSheetColumns.split(', ').toSet(),
        _mt07.keys.toSet(),
      );
    });
  });

  group('careFacts', () {
    final sheet = ListingModel.careSheetOf(_mt07)!;

    test('the whole sheet, in Portuguese', () {
      expect(careFacts(sheet), [
        ('Óleo do motor', 'SAE 10W-40, API SG, JASO MA'),
        ('Quantidade de óleo', '2,3 l ao mudar o óleo, 2,6 l com o filtro'),
        ('Vela', 'NGK LMAR8A-9'),
        (
          'Pressão dos pneus (a frio, só condutor)',
          '2,25 bar à frente, 2,5 bar atrás',
        ),
        ('Folga da corrente', '51 a 56 mm'),
        ('Líquido de refrigeração', '1,6 l, mudar a cada 3 anos'),
        ('Líquido de travões', 'DOT 4, mudar a cada 2 anos'),
        ('Bateria', 'YTZ10S'),
      ]);
    });

    test('in English', () {
      final facts = careFacts(sheet, language: .english);
      expect(facts[1].$2, '2.3 l at an oil change, 2.6 l with the filter');
      expect(facts[3].$2, '2.25 bar front, 2.5 bar rear');
      expect(facts[6].$2, 'DOT 4, change every 2 years');
    });

    test('whole pressures keep a decimal; two decimals only when needed', () {
      const sheet = BikeCareSheet(
        tyreFrontKpa: 200,
        tyreRearKpa: 290,
        coolantLitres: 0.79,
        coolantYears: 1,
      );
      expect(careFacts(sheet), [
        (
          'Pressão dos pneus (a frio, só condutor)',
          '2,0 bar à frente, 2,9 bar atrás',
        ),
        ('Líquido de refrigeração', '0,79 l, mudar todos os anos'),
      ]);
    });

    test('no filter to change, no interval, no half a range', () {
      const sheet = BikeCareSheet(
        oilLitres: 1.4,
        brakeFluid: 'DOT 4',
        chainSlackMinMm: 55,
      );
      expect(careFacts(sheet), [
        ('Quantidade de óleo', '1,4 l ao mudar o óleo'),
        ('Líquido de travões', 'DOT 4'),
      ]);
    });

    test('a guide shows only its own figures', () {
      expect(careFacts(sheet, items: guideCareItems(.chain)), [
        ('Folga da corrente', '51 a 56 mm'),
      ]);
      expect(careFacts(sheet, items: guideCareItems(.valves)), isEmpty);
      expect(
        careFacts(sheet, items: guideCareItems(.service)).map((f) => f.$1),
        ['Óleo do motor', 'Quantidade de óleo', 'Vela'],
      );
      expect(careFacts(null), isEmpty);
    });

    test('the clutch play, with the ignition off on the E-Clutch (N.168)', () {
      const plain = BikeCareSheet(clutchPlayMinMm: 10, clutchPlayMaxMm: 20);
      const eClutch = BikeCareSheet(
        clutchPlayMinMm: 10,
        clutchPlayMaxMm: 20,
        eClutch: true,
      );
      expect(careFacts(plain), [
        ('Folga da manete da embraiagem', '10 a 20 mm'),
      ]);
      expect(careFacts(eClutch), [
        (
          'Folga da manete da embraiagem',
          '10 a 20 mm, com a ignição desligada',
        ),
      ]);
      expect(careFacts(eClutch, language: .english), [
        ('Clutch lever free play', '10 to 20 mm, with the ignition off'),
      ]);
      expect(careFacts(plain, items: guideCareItems(.service)), hasLength(1));
      expect(careFacts(plain, items: guideCareItems(.chain)), isEmpty);
    });

    test('every guide names a known list', () {
      for (final guide in MaintenanceGuide.values) {
        expect(
          guideCareItems(guide).toSet().length,
          guideCareItems(guide).length,
        );
      }
    });
  });

  group('careSheetOf with the E-Clutch (N.168)', () {
    const cb650r = {
      'clutch_play_min_mm': 10,
      'clutch_play_max_mm': 20,
      'manual_url': 'https://www.hondamotopub.com/om/HMEPt/CB650R/2024',
      'e_clutch_manual_url':
          'https://www.hondamotopub.com/om/HMEPt/CB650RAC/2024',
    };

    test("the E-Clutch's own manual, else the model's", () {
      expect(
        manualLink(ListingModel.careSheetOf(cb650r, eClutch: true))?.path,
        '/om/HMEPt/CB650RAC/2024',
      );
      expect(
        manualLink(ListingModel.careSheetOf(cb650r))?.path,
        '/om/HMEPt/CB650R/2024',
      );
      expect(
        ListingModel.careSheetOf(_mt07, eClutch: true)?.manualUrl,
        _mt07['manual_url'],
      );
    });

    test('a model without figures still has no sheet', () {
      expect(
        ListingModel.careSheetOf({'brand': 'Honda'}, eClutch: true),
        isNull,
      );
    });
  });

  group('eClutchNotes', () {
    const eClutch = BikeCareSheet(eClutch: true);

    test("only for a bike with it, in the guides it touches", () {
      expect(eClutchNotes(.chain, eClutch), hasLength(1));
      expect(eClutchNotes(.tyres, eClutch).single, contains('pneus'));
      expect(eClutchNotes(.service, eClutch), hasLength(2));
      expect(eClutchNotes(.oil, eClutch), isEmpty);
      expect(eClutchNotes(.chain, const BikeCareSheet()), isEmpty);
      expect(eClutchNotes(.chain, null), isEmpty);
      expect(
        eClutchNotes(.service, eClutch, language: .english).last,
        contains('first'),
      );
    });
  });

  group('manualLink', () {
    test('only https on the makers\' own sites', () {
      expect(
        manualLink(ListingModel.careSheetOf(_mt07))?.host,
        'library.ymcapps.net',
      );
      expect(
        manualLink(
          const BikeCareSheet(
            manualUrl: 'https://www.hondamotopub.com/om/HMEPt/CB650R/2024',
          ),
        )?.path,
        '/om/HMEPt/CB650R/2024',
      );
      expect(
        manualLink(
          const BikeCareSheet(manualUrl: 'http://library.ymcapps.net/a.pdf'),
        ),
        isNull,
      );
      expect(
        manualLink(const BikeCareSheet(manualUrl: 'https://example.com/a.pdf')),
        isNull,
      );
      expect(manualLink(null), isNull);
    });
  });
}
