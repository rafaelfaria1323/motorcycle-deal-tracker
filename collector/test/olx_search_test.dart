import 'dart:convert';
import 'dart:io';

import 'package:collector/collector.dart';
import 'package:test/test.dart';

import 'helpers.dart';

Map<String, dynamic> param(String key, String value, [String? normalized]) => {
  'key': key,
  'value': value,
  'normalizedValue': normalized ?? value,
};

Map<String, dynamic> ad({
  int id = 1,
  String status = 'active',
  String title = 'Yamaha MT-07 35Kw',
  String model = 'MT-07',
  int? price = 7400,
  String year = '2024',
  bool business = false,
  String userName = 'Paula Teixeira',
  String company = '',
  String partner = '',
  String? externalUrl,
}) => {
  'id': id,
  'title': title,
  'url': 'https://www.olx.pt/d/anuncio/x-ID$id.html',
  'status': status,
  'description': 'Para venda Mt-07<br />\nDeslimitada<br />\n',
  'isBusiness': business,
  'params': [
    param('modelo', model, model.toLowerCase()),
    param('year', year),
    param('quilometros', '10.000 km', '10000'),
    param('cilindrada', '501 - 1000 cc', '501-1000-cc'),
  ],
  'price': {
    'regularPrice': price == null
        ? null
        : {'value': price, 'currencyCode': 'EUR'},
  },
  'location': {'cityName': 'Fafe', 'regionName': 'Braga'},
  'user': {'name': userName, 'company_name': company},
  'partner': {'code': partner},
  'externalUrl': externalUrl,
  'photos': ['https://img.example.com/$id.jpg'],
  'createdTime': '2026-05-18T20:08:50+01:00',
  'lastRefreshTime': '2026-10-19T14:00:16+01:00',
};

String searchPage(
  List<Map<String, dynamic>> ads, {
  int page = 0,
  int totalPages = 1,
  List<Map<String, Object?>>? models,
  String brand = 'yamaha',
}) {
  final state = {
    'listing': {
      'listing': {
        'pageNumber': page,
        'totalPages': totalPages,
        'totalElements': ads.length * totalPages,
        'ads': ads,
        if (models != null)
          'metaData': {
            'filters': [
              {'name': 'filter_enum_cilindrada', 'values': <Object>[]},
              {'name': 'filter_enum_modelo', 'values': models},
            ],
          },
        'requestParams': {
          'page': page,
          'categoryPath': 'carros-motos-e-barcos/motociclos-scooters/$brand',
          'params': {
            'search[filter_enum_modelo][0]': 'mt-07',
            if (page > 0) 'page': '$page',
          },
        },
      },
    },
  };
  return '<script>window.__PRERENDERED_STATE__= '
      '${jsonEncode(jsonEncode(state))};</script>';
}

final adapter = OlxSearchAdapter('unused');
final mapper = OlxMapper(
  Catalog(const [mt07Entry, r7Entry]),
  currentYear: 2026,
);

OlxRawListing one(Map<String, dynamic> a) =>
    adapter.parseSearchPage(searchPage([a])).records.single;

void main() {
  test('reads the models OLX offers for the brand of the page', () {
    final page = adapter.parseSearchPage(
      searchPage(
        [ad()],
        models: [
          {'label': 'MT-07', 'value': 'mt-07'},
          {'label': 'Ténéré 700', 'value': 'tenere-700'},
          {'label': '', 'value': 'blank'},
        ],
      ),
    );

    expect(
      [for (final m in page.models) '${m.makeId}/${m.modelId}/${m.modelName}'],
      ['yamaha/mt-07/MT-07', 'yamaha/tenere-700/Ténéré 700'],
    );
    expect(page.models.first.ads, isNull);
    expect(adapter.parseSearchPage(searchPage([ad()])).models, isEmpty);
  });

  test('uniqueSiteModels keeps one entry per brand and model', () {
    const mt07 = SiteModel(
      makeId: 'yamaha',
      makeName: 'Yamaha',
      modelId: 'mt-07',
      modelName: 'MT-07',
    );
    const r = SiteModel(
      makeId: 'yamaha',
      makeName: 'Yamaha',
      modelId: 'r',
      modelName: 'R',
    );

    expect(uniqueSiteModels([mt07, r, mt07]), [mt07, r]);
    // Each brand has its own "other" model.
    const otherHonda = SiteModel(
      makeId: 'honda',
      makeName: 'Honda',
      modelId: 'outro',
      modelName: 'Outro',
    );
    const otherYamaha = SiteModel(
      makeId: 'yamaha',
      makeName: 'Yamaha',
      modelId: 'outro',
      modelName: 'Outro',
    );
    expect(uniqueSiteModels([otherHonda, otherYamaha]), [
      otherHonda,
      otherYamaha,
    ]);
    expect(mt07.toRow('olx'), {
      'source': 'olx',
      'make_id': 'yamaha',
      'make_name': 'Yamaha',
      'model_id': 'mt-07',
      'model_name': 'MT-07',
      'ads': null,
    });
  });

  test('reads a result and maps it to the catalog model', () {
    final raw = one(ad());

    expect(raw.id, '1');
    expect(raw.categoryBrand, 'yamaha');
    expect(raw.model, 'MT-07');
    expect(raw.year, 2024);
    expect(raw.mileageKm, 10000);
    expect(raw.location, 'Fafe');
    expect(raw.description, 'Para venda Mt-07\nDeslimitada');

    final listing = (mapper.map(raw) as Mapped).listing;
    expect(listing.source, 'olx');
    expect(listing.sourceListingId, 'olx.pt/1');
    expect(listing.motorcycleSlug, 'yamaha-mt-07');
    expect(listing.brand, 'Yamaha');
    expect(listing.price, 7400);
    expect(listing.sellerType, SellerType.private);
  });

  test('the title is kept as the variant, without phone numbers', () {
    Mapped map(String title) => mapper.map(one(ad(title: title))) as Mapped;

    expect(map('Yamaha MT-07 35Kw A2').listing.variant, 'MT-07 35Kw A2');
    expect(map('Yamaha MT-07 912 345 678 A2').listing.variant, 'MT-07 A2');
    expect(map('Yamaha MT-07 +351912345678').listing.variant, 'MT-07');
    // Unmatched ads keep their title as the model instead.
    expect(map('Yamaha Tracer 7 2023').listing.variant, isNull);
  });

  test('the brand of the search beats another brand in the title', () {
    const raw = OlxRawListing(
      id: '1',
      url: 'https://www.olx.pt/d/anuncio/x.html',
      status: 'active',
      title: 'Honda CB650R 2025 (troca por Yamaha)',
      price: 7000,
      currency: 'EUR',
      categoryBrand: 'honda',
      model: 'CB650R',
      year: 2025,
    );
    final listing = (mapper.map(raw) as Mapped).listing;
    expect(listing.brand, 'Honda');
    // Not taken for a Yamaha of the catalog.
    expect(listing.motorcycleSlug, isNull);
  });

  group('a title naming only the family', () {
    final mapper = OlxMapper(
      Catalog(const [
        CatalogEntry(
          slug: 'honda-cb650r',
          brand: 'Honda',
          model: 'CB650R',
          minYear: 2023,
          engineCcMin: 640,
          engineCcMax: 660,
        ),
        CatalogEntry(
          slug: 'honda-cbr650r',
          brand: 'Honda',
          model: 'CBR650R',
          minYear: 2023,
          engineCcMin: 640,
          engineCcMax: 660,
        ),
      ]),
      currentYear: 2026,
    );
    String? slug(String description, {String model = 'CBR'}) => (mapper.map(
      OlxRawListing(
        id: '1',
        url: 'https://www.olx.pt/d/anuncio/x.html',
        status: 'active',
        title: 'Honda CBR',
        price: 8000,
        currency: 'EUR',
        categoryBrand: 'honda',
        model: model,
        year: 2026,
        description: description,
      ),
    ) as Mapped).listing.motorcycleSlug;

    test('takes the model the description names after the brand', () {
      // Standvirtual's ID8Q1m16, as its copy on OLX shows it (2026-11-12).
      expect(
        slug(
          'VENDE-SE – HONDA CBR650R E-Clutch 2026 FULL POWER Ano: 2026, '
          'Quilometragem: apenas 200 km',
        ),
        'honda-cbr650r',
      );
    });

    test('never a model of another family, or one named later on', () {
      expect(slug('Honda CB650R impecável'), isNull);
      expect(slug('Vendo Honda CBR, aceito troca por Honda CBR650R'), isNull);
      expect(
        slug(
          'Mota em muito bom estado, revisões feitas, pneus novos, sempre '
          'em garagem, troco por Honda CBR650R',
        ),
        isNull,
      );
      expect(slug('Honda CBR650R', model: ''), isNull);
    });
  });

  group('the brand and the title after it', () {
    final mapper = OlxMapper(
      Catalog(const [
        mt07Entry,
        CatalogEntry(
          slug: 'honda-cb650r',
          brand: 'Honda',
          model: 'CB650R',
          minYear: 2023,
        ),
      ]),
      currentYear: 2026,
    );
    NormalizedListing map(
      String title, {
      String? category = 'yamaha',
      String model = 'MT-07',
    }) => (mapper.map(
      OlxRawListing(
        id: '1',
        url: 'https://www.olx.pt/d/anuncio/x.html',
        status: 'active',
        title: title,
        price: 7000,
        currency: 'EUR',
        categoryBrand: category,
        model: model,
        year: 2025,
      ),
    ) as Mapped).listing;

    test('without a category, the catalog brand the title names', () {
      expect(map('Moto Honda CB650R', category: null).brand, 'Honda');
      expect(
        map('Kawasaki Z650', category: null, model: 'Z650').brand,
        'Kawasaki',
      );
    });

    test('a category outside the catalog still names the brand', () {
      expect(
        map('Z650 de 2022', category: 'kawasaki', model: 'Z650').brand,
        'Kawasaki',
      );
    });

    test('the brand is skipped as the second word, whatever comes first', () {
      expect(map('Nova Yamaha MT-07 A2').variant, 'MT-07 A2');
    });

    test('later in the title only after words of a sale', () {
      expect(map('Vendo mota Yamaha MT-07 A2').variant, 'MT-07 A2');
      expect(
        map('MT-07 2024 Yamaha impecável').variant,
        'MT-07 2024 Yamaha impecável',
      );
    });

    test('a title that is only the brand stays whole', () {
      expect(map('Yamaha', model: 'XJ6').model, 'Yamaha');
    });

    test('a form-like title drops its label and the brand again', () {
      // From the run of 2026-11-12 22:00: a PCX filed under OLX's
      // "Outros modelos" pushed the model past the first three words.
      final listing = map(
        'Honda • Modelo: Honda CB650R E-Clutch • Data da Matrícula: 2025',
        category: 'honda',
        model: 'Outros modelos',
      );
      expect(listing.model, 'CB650R');
      expect(listing.variant, 'CB650R E-Clutch • Data da Matrícula: 2025');
    });
  });

  test("a private seller's name is never read", () {
    expect(one(ad()).businessName, isNull);
    expect(
      one(ad(business: true, userName: 'dmmotos72')).businessName,
      'dmmotos72',
    );
    expect(
      one(ad(business: true, company: 'Machados - Yamaha Motos')).businessName,
      'Machados - Yamaha Motos',
    );
  });

  test('a business account named "Particular" is a private seller', () {
    final raw = one(ad(business: true, userName: 'Particular'));

    expect(raw.isBusiness, isFalse);
    expect(raw.businessName, isNull);
  });

  test('a Tracer 7 filed under MT-07 stays unmatched, under its title', () {
    final raw = one(ad(title: 'Yamaha Tracer 7 2023'));
    final listing = (mapper.map(raw) as Mapped).listing;

    expect(listing.motorcycleSlug, isNull);
    expect(listing.model, 'Tracer 7 2023');
  });

  test('an XSR 125 filed under MT-07 stays unmatched (N.161)', () {
    NormalizedListing map(String title) =>
        (mapper.map(one(ad(title: title))) as Mapped).listing;

    // The ad Rafael found: "XRS", the letters swapped.
    expect(map('XRS 125').motorcycleSlug, isNull);
    expect(map('XRS 125').model, 'XRS 125');
    // An engine size the title states rules the model out.
    expect(map('MT 125 como nova').motorcycleSlug, isNull);
    expect(map('MT-07 125cc').motorcycleSlug, isNull);
    // One that fits, or a number that is not one, does not.
    expect(map('MT-07 689 cc').motorcycleSlug, 'yamaha-mt-07');
    expect(map('MT-07 2022 125 cv').motorcycleSlug, 'yamaha-mt-07');
    // A size alone never picks a model: OLX's field "MT" and "MT 689cc".
    final familyOnly =
        (mapper.map(one(ad(title: 'MT 689cc', model: 'MT'))) as Mapped).listing;
    expect(familyOnly.motorcycleSlug, isNull);
  });

  test('the engine size a title states', () {
    expect(OlxMapper.titleEngineCc('XRS 125'), 125);
    expect(OlxMapper.titleEngineCc('Forza 350cc'), 350);
    expect(OlxMapper.titleEngineCc('CB650R 649 cc 2022'), 649);
    expect(OlxMapper.titleEngineCc('MT-07 2022 8000 km'), isNull);
    expect(OlxMapper.titleEngineCc('R7 edição 50 anos'), isNull);
    expect(OlxMapper.titleEngineCc('MT-07 125 km'), isNull);
    expect(OlxMapper.titleEngineCc('CB125R'), isNull);
  });

  test('an unmatched title is the model without its phone numbers', () {
    NormalizedListing map(String title, {String model = 'MT-07'}) =>
        (mapper.map(one(ad(title: title, model: model))) as Mapped).listing;

    expect(map('Yamaha Tracer 7 2023 912 345 678').model, 'Tracer 7 2023');
    expect(map('Yamaha Tracer 7 +351912345678 troco').model, 'Tracer 7 troco');
    final onlyNumber = map('Yamaha 912345678', model: 'Outros modelos');
    expect(onlyNumber.motorcycleSlug, isNull);
    expect(onlyNumber.model, '');
  });

  test('an exact title cannot undo an ambiguous model resolution', () {
    final raw = one(ad(title: 'Yamaha R7'));
    final listing = (mapper.map(raw) as Mapped).listing;

    expect(listing.motorcycleSlug, isNull);
    expect(listing.model, 'R7');
  });

  test('a copy of a Standvirtual ad is skipped but still counts as live', () {
    const url = 'https://www.standvirtual.com/motos/anuncio/x-ID8Q0wf4.html';
    final raw = one(ad(partner: 'standvirtual', externalUrl: url));

    expect(mapper.map(raw), isA<Rejected>());
    final batch = SourceBatch('olx', const [], [
      MappedRecord(raw.url, mapper.map(raw), liveId: OlxMapper.listingId('1')),
    ]);
    expect(liveIds(batch), ['olx.pt/1']);
  });

  test('a copy names its Standvirtual original; kept, it maps as an OLX ad '
      '(N.70)', () {
    const url =
        'https://www.standvirtual.com/motos/anuncio/honda-cbr-ID8Q1m16.html';
    final raw = one(ad(partner: 'standvirtual', externalUrl: url));

    expect(OlxMapper.standvirtualOriginal(raw), 'ID8Q1m16');
    expect(OlxMapper.standvirtualOriginal(one(ad())), isNull);
    expect(
      OlxMapper.standvirtualOriginal(one(ad(partner: 'standvirtual'))),
      isNull,
    );
    expect(
      OlxMapper.standvirtualOriginal(
        one(ad(partner: 'standvirtual', externalUrl: 'https://x.pt/a')),
      ),
      isNull,
    );

    final kept = mapper.map(raw, keepCopy: true);
    expect(kept, isA<Mapped>());
    expect((kept as Mapped).listing.sourceListingId, 'olx.pt/1');
    expect(kept.listing.source, 'olx');
  });

  test('copies are only kept when the import says so (N.70)', () {
    const url = 'https://www.standvirtual.com/motos/anuncio/x-ID8Q0wf4.html';
    final copyAd = one(ad(id: 2, partner: 'standvirtual', externalUrl: url));
    final own = one(ad());
    final batch = SourceBatch('olx', const [], [
      MappedRecord(own.url, mapper.map(own), liveId: 'olx.pt/1'),
      MappedRecord(
        copyAd.url,
        mapper.map(copyAd),
        liveId: 'olx.pt/2',
        copyOf: 'ID8Q0wf4',
        ownAd: mapper.map(copyAd, keepCopy: true),
      ),
    ]);

    expect(standvirtualCopies(batch), {'olx.pt/2': 'ID8Q0wf4'});
    expect(keepCopies(batch, {'olx.pt/2'}).records[1].outcome, isA<Rejected>());
    final kept = keepCopies(batch, const {});
    expect(kept.records[1].outcome, isA<Mapped>());
    expect(kept.records[1].liveId, 'olx.pt/2');
    expect(kept.records[0], same(batch.records[0]));
    expect(liveIds(kept), ['olx.pt/1', 'olx.pt/2']);
  });

  test('a page that is not a search page is a format error', () {
    expect(
      () => adapter.parseSearchPage('<html></html>'),
      throwsFormatException,
    );
  });

  group('a search over several pages', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('olx'));
    tearDown(() => dir.deleteSync(recursive: true));

    test('is incomplete until every page is saved', () async {
      File('${dir.path}/p1.html')
          .writeAsStringSync(searchPage([ad()], totalPages: 2));
      final partial = await OlxSearchAdapter(dir.path).read();
      expect(partial.issues.single.message, contains('1 of 2 page(s)'));
      expect(partial.issues.single.kind, IssueKind.pagesUnread);

      // A page without its results is its own kind; damaged JSON is not.
      File('${dir.path}/p0.html').writeAsStringSync(
        '<script>window.__PRERENDERED_STATE__= "{}";</script>',
      );
      File('${dir.path}/p3.html').writeAsStringSync('<html></html>');
      final odd = await OlxSearchAdapter(dir.path).read();
      expect({
        for (final i in odd.issues) i.message.split(':').first: i.kind,
      }, containsPair('p0.html', IssueKind.notResultsPage));
      expect(
        odd.issues.firstWhere((i) => i.message.startsWith('p3.html')).kind,
        IssueKind.other,
      );
      File('${dir.path}/p0.html').deleteSync();
      File('${dir.path}/p3.html').deleteSync();

      File('${dir.path}/p2.html')
          .writeAsStringSync(searchPage([ad(id: 2)], page: 2, totalPages: 2));
      final full = await OlxSearchAdapter(dir.path).read();
      expect(full.issues, isEmpty);
      expect(full.records.map((r) => r.id), ['1', '2']);
    });

    test('a manifest ties records and problems to their search', () async {
      const url = 'https://www.olx.pt/carros-motos-e-barcos/x/';
      File('${dir.path}/p1.html')
          .writeAsStringSync(searchPage([ad()], totalPages: 2));
      await const SearchManifest(
        planned: [url],
        files: {'p1.html': url},
      ).writeTo(dir.path);

      final result = await OlxSearchAdapter(dir.path).read();

      expect(result.recordSearches, [url]);
      expect(result.issues.single.search, url);
      expect(result.manifest!.fetched, {url});
    });

    test('pages saved without their results are not unread pages', () async {
      // OLX served pages 3 and 4 of a search without its results (run of
      // 2026-11-17): the search is incomplete for the same passing reason.
      const url = 'https://www.olx.pt/carros-motos-e-barcos/x/';
      for (final n in [1, 2]) {
        File('${dir.path}/p$n.html')
            .writeAsStringSync(searchPage([ad(id: n)], page: n, totalPages: 4));
      }
      for (final n in [3, 4]) {
        File('${dir.path}/p$n.html').writeAsStringSync(
          '<script>window.__PRERENDERED_STATE__= '
          '"{\\"listing\\":{\\"isError\\":true}}";</script>',
        );
      }
      await const SearchManifest(
        planned: [url],
        files: {'p1.html': url, 'p2.html': url, 'p3.html': url},
      ).writeTo(dir.path);

      // p4.html is not in the manifest: one page is still unread.
      final missing = await OlxSearchAdapter(dir.path).read();
      expect(
        missing.issues.where((i) => i.kind == IssueKind.pagesUnread),
        hasLength(1),
      );

      await const SearchManifest(
        planned: [url],
        files: {'p1.html': url, 'p2.html': url, 'p3.html': url, 'p4.html': url},
      ).writeTo(dir.path);
      final served = await OlxSearchAdapter(dir.path).read();
      expect(
        served.issues.map((i) => i.kind),
        everyElement(IssueKind.notResultsPage),
      );
      expect(served.issues, hasLength(3));
      expect(
        served.issues.first.message,
        'p3.html: not a search results page (it holds: isError)',
      );
      expect(
        served.issues.last.message,
        contains(
          '2 of 4 page(s) with results, the others not a search '
          'results page',
        ),
      );
    });

    test('pages are grouped by the search asked for', () async {
      // OLX describes page 2 with another address than page 1.
      const url = 'https://www.olx.pt/carros-motos-e-barcos/x/';
      File('${dir.path}/p1.html')
          .writeAsStringSync(searchPage([ad()], totalPages: 2));
      File('${dir.path}/p2.html').writeAsStringSync(
        searchPage([ad(id: 2)], page: 2, totalPages: 2, brand: 'motos'),
      );
      await const SearchManifest(
        planned: [url],
        files: {'p1.html': url, 'p2.html': url},
      ).writeTo(dir.path);

      final result = await OlxSearchAdapter(dir.path).read();

      expect(result.issues, isEmpty);
    });

    group('only active ads count as seen', () {
      const url = 'https://www.olx.pt/carros-motos-e-barcos/x/';
      Future<RemovalPlan> planFor(Map<String, dynamic> other) async {
        File('${dir.path}/p1.html')
            .writeAsStringSync(searchPage([ad(), other]));
        await const SearchManifest(
          planned: [url],
          files: {'p1.html': url},
        ).writeTo(dir.path);
        final batch = await loadBatch(
          'olx-search',
          dir.path,
          Catalog(const [mt07Entry]),
        );
        expect(batch.records[1].outcome, isA<Rejected>());
        return removalPlan(batch);
      }

      test('an active ad without a price is still on the site', () async {
        final plan = await planFor(ad(id: 2, price: null));

        expect(plan.searches, [url]);
        expect(
          plan.seenIds,
          unorderedEquals([OlxMapper.listingId('1'), OlxMapper.listingId('2')]),
        );
      });

      test('an inactive ad leaves its search unread', () async {
        final plan = await planFor(ad(id: 2, status: 'removed_by_user'));

        expect(plan.searches, isNull);
      });

      test('a copy of a Standvirtual ad is loaded with its own mapping '
          '(N.70)', () async {
        const original =
            'https://www.standvirtual.com/motos/anuncio/honda-cbr-ID8Q1m16.html';
        final plan = await planFor(
          ad(id: 2, partner: 'standvirtual', externalUrl: original),
        );

        expect(plan.searches, [url]);
        final batch = await loadBatch(
          'olx-search',
          dir.path,
          Catalog(const [mt07Entry]),
        );
        expect(batch.records[0].copyOf, isNull);
        expect(batch.records[0].ownAd, isNull);
        expect(batch.records[1].copyOf, 'ID8Q1m16');
        expect(batch.records[1].ownAd, isA<Mapped>());
        expect(standvirtualCopies(batch), {'olx.pt/2': 'ID8Q1m16'});
      });
    });

    test('without a manifest nothing is tied to a search', () async {
      File('${dir.path}/p1.html').writeAsStringSync(searchPage([ad()]));

      final result = await OlxSearchAdapter(dir.path).read();

      expect(result.recordSearches, isNull);
      expect(result.manifest, isNull);
    });
  });

  test('later pages keep the search filters', () {
    final search = Uri.parse(
      'https://www.olx.pt/carros-motos-e-barcos/motociclos-scooters/yamaha/'
      '?search%5Bfilter_enum_modelo%5D%5B0%5D=mt-07'
      '&search%5Bfilter_float_year:from%5D=2023',
    );
    final page = OlxSearchAdapter.pageUrl(search, 3);

    expect(page.path, search.path);
    expect(page.queryParameters, {
      'search[filter_enum_modelo][0]': 'mt-07',
      'search[filter_float_year:from]': '2023',
      'page': '3',
    });
    expect(urlProblem(page, site: FetchSite.olx), isNull);
  });

  test('the model is found after OLX\'s family and the brand', () {
    for (final title in [
      'Yamaha YZF-R7 [2024] [3500]km',
      'Moto Yamaha YZF R7 2024',
      'Vendo mota Yamaha YZF R7 de 2023',
      'Vende-se moto Yamaha R7 com 8.000 km',
      'YZF-R7 impecável',
    ]) {
      final raw = one(ad(title: title, model: 'YZF'));
      final listing = (mapper.map(raw) as Mapped).listing;
      expect(listing.motorcycleSlug, 'yamaha-r7', reason: title);
    }
  });

  test('keeps when the ad was published and when it was renewed', () {
    final listing = (mapper.map(one(ad())) as Mapped).listing;

    expect(listing.publishedAt, DateTime.utc(2026, 5, 18, 19, 8, 50));
    expect(listing.siteRefreshedAt, DateTime.utc(2026, 10, 19, 13, 0, 16));
  });

  test('an ad without a price is skipped, not a read problem', () {
    final page = adapter.parseSearchPage(searchPage([ad(price: null)]));

    expect(page.problems, isEmpty);
    expect(mapper.map(page.records.single), isA<Rejected>());
  });

  test('long addresses of different pages get different file names', () {
    final search = Uri.parse(
      'https://www.olx.pt/carros-motos-e-barcos/motociclos-scooters/honda/'
      '?search%5Bfilter_enum_modelo%5D%5B0%5D=cb'
      '&search%5Bfilter_enum_modelo%5D%5B1%5D=cbr'
      '&search%5Bfilter_float_year:from%5D=2023',
    );
    final names = {
      for (var p = 2; p <= 4; p++)
        fileNameFor(OlxSearchAdapter.pageUrl(search, p)),
      fileNameFor(search),
    };

    expect(names.length, 4);
    expect(names.every((n) => n.length <= 155 && n.endsWith('.html')), isTrue);
  });

  group('newest first (light runs)', () {
    test('the sort is the menu\'s "Mais recente", filters kept', () {
      final search = Uri.parse(
        'https://www.olx.pt/carros-motos-e-barcos/motociclos-scooters/yamaha/'
        '?search%5Bfilter_enum_modelo%5D%5B0%5D=mt-07',
      );
      final sorted = OlxSearchAdapter.newestFirst(search);
      expect(sorted.queryParameters, {
        'search[filter_enum_modelo][0]': 'mt-07',
        'search[order]': 'created_at:desc',
      });
      // Later pages keep the order.
      expect(
        OlxSearchAdapter.pageUrl(sorted, 2).queryParameters['search[order]'],
        'created_at:desc',
      );
    });

    test('a page tells the oldest renewal of its ads, top ads aside', () {
      final renewedLately = ad()
        ..['createdTime'] = '2026-01-01T10:00:00Z'
        ..['lastRefreshTime'] = '2026-10-20T10:00:00Z';
      final older = ad(id: 2)
        ..['createdTime'] = '2026-10-18T10:00:00Z'
        ..['lastRefreshTime'] = null;
      final topAd = ad(id: 3)
        ..['isPromoted'] = true
        ..['createdTime'] = '2025-01-01T10:00:00Z'
        ..['lastRefreshTime'] = '2025-01-01T10:00:00Z';
      final page = adapter.parseSearchPage(
        searchPage([topAd, renewedLately, older]),
      );
      expect(page.oldestOrganic, DateTime.utc(2026, 10, 18, 10));

      expect(
        adapter.parseSearchPage(searchPage([topAd])).oldestOrganic,
        isNull,
      );
    });

    test(
      'a search read newest first is no read issue, nor read in full',
      () async {
        final dir = Directory.systemTemp.createTempSync('olx');
        addTearDown(() => dir.deleteSync(recursive: true));
        const url = 'https://www.olx.pt/carros-motos-e-barcos/x/';
        File('${dir.path}/p1.html')
            .writeAsStringSync(searchPage([ad()], totalPages: 3));
        await const SearchManifest(
          planned: [url],
          files: {'p1.html': url},
          pages: {url: 3},
          newestOnly: {url},
        ).writeTo(dir.path);

        final batch = await loadBatch(
          'olx-search',
          dir.path,
          Catalog(const [mt07Entry]),
        );

        expect(batch.issues, isEmpty);
        expect(removalPlan(batch).searches, isNull);
        expect(searchReports(batch).single.inFull, isFalse);
      },
    );
  });

  test('a result without an id or url is a read problem, the rest read', () {
    final page = adapter.parseSearchPage(
      searchPage([
        ad(),
        {...ad(id: 2), 'url': null},
        {...ad(id: 3), 'id': ''},
      ]),
    );

    expect(page.records.map((r) => r.id), ['1']);
    expect(page.problems, [
      'a result has no id or url',
      'a result has no id or url',
    ]);
  });

  test('the place is the town, else the district, else none', () {
    OlxRawListing at(Object? city, Object? region) => one({
      ...ad(),
      'location': {'cityName': city, 'regionName': region},
    });

    expect(at('Fafe', 'Braga').location, 'Fafe');
    expect(at('', 'Braga').location, 'Braga');
    expect(at(null, 'Braga').location, 'Braga');
    expect(at('', '').location, isNull);
    expect(at(null, null).location, isNull);
  });

  test('the photos are kept, links only', () {
    expect(
      one({
        ...ad(),
        'photos': [
          'https://img.example.com/a.jpg',
          7,
          'https://img.example.com/b.jpg',
        ],
      }).images,
      ['https://img.example.com/a.jpg', 'https://img.example.com/b.jpg'],
    );
  });
}
