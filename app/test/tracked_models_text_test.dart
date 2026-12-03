import 'package:flutter_test/flutter_test.dart';
import 'package:motorcycle_deal_tracker/core/formatting/formatters.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/entities/catalog_model.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/tracked_models_text.dart';

const yamahaR =
    '${olxSearchPrefix}yamaha/?search%5Bfilter_enum_modelo%5D%5B0%5D=r';

CatalogModel model(
  String name, {
  bool tracked = true,
  bool collected = false,
  String? olx,
  String? standvirtual,
}) => CatalogModel(
  id: name,
  brand: 'Yamaha',
  model: name,
  minYear: 2023,
  isTracked: tracked,
  isCollected: collected,
  olxSearch: olx,
  standvirtualSearch: standvirtual,
);

void main() {
  test('the row says the years and the new-bike price (N.183)', () {
    final searched = model(
      'R7',
      olx: yamahaR,
      standvirtual: '${standvirtualSearchPrefix}yamaha/r/q-7',
    );
    expect(modelSubtitle(searched), 'Desde 2023');
    expect(
      modelSubtitle(searched.withNewPrice(8250, DateTime(2026, 10, 13))),
      'Desde 2023 · Nova: ${Formatters.price(8250)}',
    );
    expect(
      modelSubtitle(
        searched.withNewPrice(8250, DateTime(2026, 10, 13)),
        language: .english,
      ),
      'From 2023 · New: ${Formatters.price(8250, language: .english)}',
    );
    // A model without a search still says so on its row.
    expect(modelSubtitle(model('R7')), 'Desde 2023 · sem pesquisa');
    // A last year (N.108); copyWith((null,)) clears it again.
    final capped = model('R7').copyWith(maxYear: (2025,));
    expect(modelSubtitle(capped), 'De 2023 a 2025 · sem pesquisa');
    expect(capped.copyWith(minYear: 2024).maxYear, 2025);
    expect(capped.copyWith(maxYear: (null,)).maxYear, isNull);
  });

  test('the sheet names the sites searched (N.183)', () {
    expect(
      modelSites(
        model(
          'R7',
          olx: yamahaR,
          standvirtual: '${standvirtualSearchPrefix}yamaha/r/q-7',
        ),
      ),
      'OLX e Standvirtual',
    );
    expect(modelSites(model('R7', olx: yamahaR)), 'OLX');
    expect(modelSites(model('R7')), 'sem pesquisa');
  });

  test('tracked models that share a search count once', () {
    final counts = searchCounts([
      model('R7', olx: yamahaR),
      model('R1', olx: '$yamahaR&search%5Bfilter_float_year:from%5D=2021'),
      model('R9', olx: '${olxSearchPrefix}yamaha/', tracked: false),
      model('MT-07', standvirtual: '${standvirtualSearchPrefix}yamaha/mt-07'),
    ]);

    expect(counts.olx, 1);
    expect(counts.standvirtual, 1);
  });

  test('models only other accounts follow count too', () {
    final counts = searchCounts([
      model('R7', olx: yamahaR, tracked: false, collected: true),
      model('R9', olx: '${olxSearchPrefix}yamaha/', tracked: false),
    ]);

    expect(counts.olx, 1);
  });

  test('the searches line counts each site\'s searches', () {
    expect(
      searchesLine([
        for (var i = 0; i < 6; i++) model('M$i', olx: '$yamahaR$i'),
      ]),
      startsWith(
        'Pesquisas em cada recolha (modelos de todas as contas): 6 no OLX e '
        '0 no Standvirtual',
      ),
    );
  });

  group('the add-model form', () {
    Map<String, String> check({
      String brand = 'Kawasaki',
      String model = 'Z650',
      String year = '2023',
    }) => newModelProblems(
      brand: brand,
      model: model,
      year: year,
      currentYear: 2026,
    );

    test('names and year are enough; both searches are automatic', () {
      expect(check(), isEmpty);
    });

    test('names each problem by field', () {
      expect(check(brand: ' ', model: '').keys, ['brand', 'model']);
      expect(check(brand: '---', model: '///').keys, ['brand', 'model']);
      expect(check(brand: 'Yamaha', model: 'Ténéré 700'), isEmpty);
      expect(check(year: '2030').keys, ['year']);
      expect(check(year: '1989').keys, ['year']);
      expect(check(year: 'abc').keys, ['year']);
      expect(check(year: '2027'), isEmpty);
    });
  });

  test('other names are split on commas', () {
    expect(parseAliases(' Z 650, Z-650 ,, '), ['Z 650', 'Z-650']);
  });

  test('the new-bike price line says when it was checked', () {
    final priced = model('R7').withNewPrice(10640, DateTime(2026, 10, 13));

    expect(
      newPriceSubtitle(priced),
      'Preço de uma nova: ${Formatters.price(10640)} '
      '(verificado em 13/10/2026)',
    );
    expect(newPriceSubtitle(model('R9')), 'Sem preço de uma nova');
  });

  test('the dealers\' new bikes come before the typed price (N.58)', () {
    final fromAds = CatalogModel(
      id: 'R7',
      brand: 'Yamaha',
      model: 'R7',
      minYear: 2023,
      isTracked: true,
      newPrice: 10640,
      newPriceCheckedAt: DateTime(2026, 10, 13),
      newPriceFromAds: 10400,
      newPriceAdCount: 4,
    );

    expect(
      newPriceSubtitle(fromAds),
      'Preço de uma nova: ${Formatters.price(10400)} '
      '(mediana de 4 motas novas nos stands)',
    );
    expect(
      newPriceSubtitle(fromAds, language: .english),
      endsWith(' (median of 4 new bikes at dealers)'),
    );
    // The typed price stays for when the ads are gone.
    expect(fromAds.withNewPrice(9000, DateTime(2026)).newPriceFromAds, 10400);
    expect(fromAds.copyWith(minYear: 2024).newPriceAdCount, 4);
  });

  test('prices are read the way they are written in Portugal', () {
    expect(parseNewPrice('8250').price, 8250);
    expect(parseNewPrice('8 250 €').price, 8250);
    expect(parseNewPrice('8.250').price, 8250);
    expect(parseNewPrice('8250,50').price, 8250.5);
    expect(parseNewPrice('  '), (price: null, error: null));
    expect(parseNewPrice('abc').error, 'Preço inválido');
    expect(parseNewPrice('0').error, 'Preço inválido');
    expect(parseNewPrice('-5').error, 'Preço inválido');
  });
}
