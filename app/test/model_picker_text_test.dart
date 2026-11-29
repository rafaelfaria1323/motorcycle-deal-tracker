import 'package:flutter_test/flutter_test.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/entities/catalog_model.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/entities/site_model.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/model_picker_text.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/tracked_models_text.dart';

SiteModel sv(String id, String name, int ads) => SiteModel(
  source: 'standvirtual',
  makeId: 'honda',
  id: id,
  name: name,
  ads: ads,
);

SiteModel olx(String id, String name) =>
    SiteModel(source: 'olx', makeId: 'honda', id: id, name: name);

void main() {
  test('brands and models are in name order', () {
    final makes = sortedMakes(const [
      SiteMake(id: 'ktm', name: 'KTM', ads: 87),
      SiteMake(id: 'bmw', name: 'BMW', ads: 549),
      SiteMake(id: 'aprilia', name: 'aprilia', ads: 87),
    ]);
    expect([for (final m in makes) m.id], ['aprilia', 'bmw', 'ktm']);

    final models = pickerModels([
      sv('cb', 'CB', 52),
      olx('forza', 'Forza'),
      sv('forza', 'Forza', 32),
      sv('adv', 'ADV', 32),
    ]);
    expect([for (final m in models) m.id], ['adv', 'cb', 'forza']);
  });

  test('the engine size is optional', () {
    expect(parseEngineCc(''), (cc: null, error: null));
    expect(parseEngineCc(' 350 cc'), (cc: 350, error: null));
    expect(parseEngineCc('35').error, 'Cilindrada entre 50 e 2500 cc');
    expect(parseEngineCc('abc').error, isNotNull);
    expect(engineRange(350), (min: 315, max: 385));
    expect(engineRange(125), (min: 113, max: 138));
  });

  test('the engine size goes into the name unless it is there', () {
    expect(pickedModelName('Forza ', 350), 'Forza 350');
    expect(pickedModelName('Forza', null), 'Forza');
    expect(pickedModelName('PCX125', 125), 'PCX125');
    expect(pickedModelName('MT-125', 125), 'MT-125');
    expect(pickedModelName('CB', 650), 'CB 650');
    expect(pickedModelName('1250 GS', 125), '1250 GS 125');
    // Part of a longer number is not the engine size, on either side.
    expect(pickedModelName('GS 1250', 250), 'GS 1250 250');
    expect(pickedModelName('V 1255', 125), 'V 1255 125');
  });

  test('the searches are built from the sites\' ids', () {
    expect(
      standvirtualSearchFor('honda', 'forza', 350),
      '${standvirtualSearchPrefix}honda/forza/q-350',
    );
    expect(
      standvirtualSearchFor('honda', 'africa-twin', null),
      '${standvirtualSearchPrefix}honda/africa-twin',
    );
    expect(
      olxSearchFor('honda', 'forza'),
      '${olxSearchPrefix}honda/?search%5Bfilter_enum_modelo%5D%5B0%5D=forza',
    );
  });

  test('OLX\'s model is found by id or by name', () {
    final models = [
      sv('forza', 'Forza', 32),
      olx('forza', 'Forza'),
      olx('tenere700', 'Ténéré 700'),
    ];

    expect(olxModelFor(models, sv('forza', 'Forza', 32))?.id, 'forza');
    expect(
      olxModelFor(models, sv('tenere-700', 'Ténéré 700', 3))?.id,
      'tenere700',
    );
    expect(olxModelFor(models, sv('tracer', 'Tracer', 49)), isNull);

    // By name every letter and digit counts, only the rest is ignored.
    final names = [
      olx('xsr07', 'XSR 07'),
      olx('cb750', 'CB 750'),
      olx('mt07', 'MT 07'),
      olx('cb650', 'CB 650'),
    ];
    expect(olxModelFor(names, sv('mt-07', 'MT-07', 5))?.id, 'mt07');
    expect(olxModelFor(names, sv('cb-650', 'CB650', 5))?.id, 'cb650');
    expect(
      olxModelFor([sv('forza', 'Forza', 32)], sv('forza', 'Forza', 32)),
      isNull,
    );
  });

  group('correcting a model (N.154)', () {
    const forza = CatalogModel(
      id: 'f',
      brand: 'Honda',
      model: 'Forza 300',
      minYear: 2021,
      isTracked: true,
      engineCcMin: 270,
      engineCcMax: 330,
      aliases: ['Forza'],
    );

    test('the field starts at the middle of the range, empty for any', () {
      expect(engineCcFieldText(forza), '300');
      expect(
        engineCcFieldText(
          const CatalogModel(
            id: 'x',
            brand: 'Yamaha',
            model: 'MT-07',
            minYear: 2018,
            isTracked: true,
          ),
        ),
        '',
      );
    });

    test('an untouched field keeps the stored range', () {
      final edit = modelDetailsEdit(forza, engineCc: '300', aliases: 'Forza');
      expect(edit.changed, isFalse);
      expect((edit.min, edit.max), (270, 330));
    });

    test('a new engine size becomes its range, blank any size', () {
      final edit = modelDetailsEdit(forza, engineCc: '350 cc', aliases: 'Forza');
      expect(edit.changed, isTrue);
      expect((edit.min, edit.max), (315, 385));
      final any = modelDetailsEdit(forza, engineCc: ' ', aliases: 'Forza');
      expect((any.min, any.max, any.changed), (null, null, true));
    });

    test('other names are read like the add form, a wrong size refused', () {
      final edit = modelDetailsEdit(
        forza,
        engineCc: '300',
        aliases: 'Forza, NSS 300 ,',
      );
      expect(edit.aliases, ['Forza', 'NSS 300']);
      expect(edit.changed, isTrue);
      final wrong = modelDetailsEdit(forza, engineCc: '20', aliases: 'Forza');
      expect(wrong.error, isNotNull);
      expect(wrong.changed, isFalse);
      final many = modelDetailsEdit(
        forza,
        engineCc: '300',
        aliases: List.generate(21, (i) => 'Forza $i').join(','),
      );
      expect(many.aliasesError, contains('20'));
    });

    test('a refusal says why', () {
      expect(catalogSaveErrorText('55006'), contains('Outras contas'));
      expect(catalogSaveErrorText('2BP01'), contains('não pode ser removido'));
    });
  });
}
