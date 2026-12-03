import 'package:flutter_test/flutter_test.dart';
import 'package:motorcycle_deal_tracker/core/formatting/formatters.dart';
import 'package:motorcycle_deal_tracker/core/localization/app_language.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/entities/listing.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/listing_detail_text.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/listing_labels.dart';

Listing listing({
  int? year,
  int? mileage,
  String? location,
  double? price,
  String url = 'https://www.olx.pt/d/anuncio/x.html',
  SellerType sellerType = SellerType.private,
  String? sellerName,
  int? engineCc,
  double? marketPosition,
  Map<String, dynamic>? scoreBreakdown,
}) => Listing(
  id: 'l1',
  source: 'olx',
  url: url,
  brand: 'Yamaha',
  model: 'MT-07',
  status: ListingStatus.active,
  sellerType: sellerType,
  sellerName: sellerName,
  images: const [],
  year: year,
  mileage: mileage,
  location: location,
  price: price,
  engineCc: engineCc,
  marketPosition: marketPosition,
  scoreBreakdown: scoreBreakdown,
);

void main() {
  test('the summary chips: year, mileage and engine size when known', () {
    expect(heroSpecs(listing(year: 2022, mileage: 12300, engineCc: 690)), [
      '2022',
      Formatters.mileage(12300),
      '690 cc',
    ]);
    expect(heroSpecs(listing(mileage: 800)), [Formatters.mileage(800)]);
    expect(heroSpecs(listing()), isEmpty);
  });

  test('the seller: the type, a dealer by name when the ad gives it', () {
    expect(sellerText(listing()), 'Particular');
    expect(
      sellerText(
        listing(sellerType: SellerType.dealer, sellerName: ' Motos Lopes '),
      ),
      'Stand: Motos Lopes',
    );
    expect(
      sellerText(listing(sellerType: SellerType.dealer, sellerName: ' ')),
      SellerType.dealer.label(),
    );
    expect(sellerText(listing(sellerType: SellerType.unknown)), isNull);
    expect(
      sellerText(listing(), language: AppLanguage.english),
      SellerType.private.label(language: AppLanguage.english),
    );
  });

  test('the gap to the median in euros, to the nearest 10 €', () {
    // 7 490 € at 11,4 % below: the median is 8 453,7 €, 963,7 € more.
    expect(
      marketGapText(listing(price: 7490, marketPosition: 11.4)),
      Formatters.price(960),
    );
    // Above the median: still the distance.
    expect(
      marketGapText(listing(price: 8000, marketPosition: -5)),
      Formatters.price(380),
    );
    expect(marketGapText(listing(price: 8000, marketPosition: 0.01)), isNull);
    expect(marketGapText(listing(price: 8000)), isNull);
    expect(marketGapText(listing(price: 1, marketPosition: 5)), isNull);
    expect(marketGapText(listing(price: 8000, marketPosition: 100)), isNull);
  });

  test('how many ads the estimate came from', () {
    expect(
      comparablesText(listing(scoreBreakdown: {'market_listing_count': 14})),
      'Comparado com 14 anúncios',
    );
    expect(
      comparablesText(listing(scoreBreakdown: {'market_listing_count': 1})),
      'Comparado com 1 anúncio',
    );
    expect(
      comparablesText(
        listing(scoreBreakdown: {'market_listing_count': 14}),
        language: AppLanguage.english,
      ),
      'Compared with 14 listings',
    );
    expect(
      comparablesText(listing(scoreBreakdown: {'market_listing_count': 0})),
      isNull,
    );
    expect(comparablesText(listing(scoreBreakdown: {})), isNull);
    expect(comparablesText(listing()), isNull);
  });

  test('the photo counter starts at one', () {
    expect(photoCounterText(0, 12), '1 / 12');
    expect(photoCounterText(11, 12), '12 / 12');
  });

  test('the ad button names the site', () {
    expect(originalLinkLabel('olx'), 'Ver no OLX');
    expect(originalLinkLabel('standvirtual'), 'Ver no Standvirtual');
    expect(originalLinkLabel('manual'), 'Ver anúncio original');
  });

  test('the bike: only what the ad says, no dashes (N.175)', () {
    expect(bikeFacts(listing()), isEmpty);
    expect(bikeFacts(listing(year: 2021)), [('Ano', '2021')]);

    const full = Listing(
      id: 'l2',
      source: 'standvirtual',
      url: 'https://www.standvirtual.com/motos/anuncio/x.html',
      brand: 'Honda',
      model: 'CB650R',
      status: ListingStatus.active,
      sellerType: SellerType.dealer,
      images: [],
      year: 2023,
      registrations: 1,
      serviceBook: false,
      origin: 'imported',
      dealerWarrantyMonths: 18,
    );
    expect(bikeFacts(full).map((f) => f.$1), [
      'Ano',
      'Registos (donos)',
      'Livro de revisões',
      'Origem',
      'Garantia do vendedor',
    ]);
    expect(bikeFacts(full), contains(('Livro de revisões', 'Não')));
    expect(bikeFacts(full), contains(('Origem', 'Importada')));
    expect(bikeFacts(full), contains(('Garantia do vendedor', '18 meses')));
  });

  test('one month of warranty is singular', () {
    const oneMonth = Listing(
      id: 'l4',
      source: 'standvirtual',
      url: 'https://www.standvirtual.com/motos/anuncio/y.html',
      brand: 'Honda',
      model: 'CB650R',
      status: ListingStatus.active,
      sellerType: SellerType.dealer,
      images: [],
      dealerWarrantyMonths: 1,
    );
    expect(bikeFacts(oneMonth), contains(('Garantia do vendedor', '1 mês')));
    expect(
      bikeFacts(oneMonth, language: AppLanguage.english),
      contains(('Seller warranty', '1 month')),
    );
  });

  test('a mileage read from the description says so', () {
    const fromText = Listing(
      id: 'l3',
      source: 'olx',
      url: 'https://www.olx.pt/x',
      brand: 'Yamaha',
      model: 'MT-07',
      status: ListingStatus.active,
      sellerType: SellerType.private,
      images: [],
      mileage: 12000,
      mileageFromText: true,
    );
    expect(
      bikeFacts(fromText),
      contains((
        'Quilometragem',
        '${Formatters.mileage(12000)} (lido na descrição)',
      )),
    );
  });

  test('the ad: no row without a value, dates only when known', () {
    final facts = adFacts(listing());

    expect(facts.map((f) => f.$1), ['Tipo de vendedor', 'Fonte', 'Estado']);
    expect(
      adFacts(listing(location: 'Lisboa', sellerName: 'Motos Lda')).take(2),
      [('Localização', 'Lisboa'), ('Vendedor', 'Motos Lda')],
    );
    expect(
      adFacts(listing(sellerName: ' ')).map((f) => f.$1),
      isNot(contains('Vendedor')),
    );
    expect(facts, contains(('Fonte', 'OLX')));

    final published = Listing(
      id: 'l3',
      source: 'olx',
      url: 'https://www.olx.pt/d/anuncio/y.html',
      brand: 'Yamaha',
      model: 'MT-07',
      status: ListingStatus.active,
      sellerType: SellerType.private,
      images: const [],
      publishedAt: DateTime(2026, 10, 9),
    );
    expect(
      adFacts(published, now: DateTime(2026, 10, 19)),
      contains(('Publicado', '09/10/2026 (há 10 dias)')),
    );
  });

  group('the bike named on its own (F.4)', () {
    test('name, and the year after it when known', () {
      expect(listing().name, 'Yamaha MT-07');
      expect(listing().nameAndYear, 'Yamaha MT-07');
      expect(listing(year: 2021).nameAndYear, 'Yamaha MT-07 · 2021');
    });

    test('the title bar\'s second line: year and price', () {
      expect(
        compactTitleLine(listing(year: 2021, price: 6400)),
        '2021 · ${Formatters.price(6400)}',
      );
      expect(compactTitleLine(listing(price: 6400)), Formatters.price(6400));
      expect(compactTitleLine(listing(year: 2021)), '2021');
      expect(
        compactTitleLine(listing(year: 2021, price: 1)),
        '2021 · Preço por consultar',
      );
      expect(
        compactTitleLine(listing(price: 1), language: .english),
        'Price on request',
      );
    });

    test('only a web address is the original ad', () {
      expect(adAddress(listing())?.host, 'www.olx.pt');
      expect(adAddress(listing(url: 'http://example.pt/a'))?.scheme, 'http');
      expect(adAddress(listing(url: 'javascript:alert(1)')), isNull);
      expect(adAddress(listing(url: 'manual')), isNull);
      expect(adAddress(listing(url: '')), isNull);
    });

    test('the shared link opens the ad in the app', () {
      expect(listingLink('https://x.dev', 'abc'), 'https://x.dev/#/deals/abc');
    });

    test('sharing: the bike, its km and price, the original ad', () {
      final bike = listing(year: 2021, mileage: 12000, price: 6400);
      expect(
        listingShareText(bike),
        'Yamaha MT-07 · 2021 · ${Formatters.mileage(12000)} · '
        '${Formatters.price(6400)}\n'
        'Anúncio original: https://www.olx.pt/d/anuncio/x.html\n'
        'No Motorcycle Deal Tracker:',
      );
      expect(
        listingShareText(bike, language: .english),
        'Yamaha MT-07 · 2021 · '
        '${Formatters.mileage(12000, language: .english)} · '
        '${Formatters.price(6400, language: .english)}\n'
        'Original ad: https://www.olx.pt/d/anuncio/x.html\n'
        'On Motorcycle Deal Tracker:',
      );
    });

    test('sharing leaves out what is unknown or not a web address', () {
      expect(
        listingShareText(listing(price: 1, url: 'manual')),
        'Yamaha MT-07 · Preço por consultar\nNo Motorcycle Deal Tracker:',
      );
      expect(
        listingShareText(listing(year: 2021)),
        'Yamaha MT-07 · 2021\n'
        'Anúncio original: https://www.olx.pt/d/anuncio/x.html\n'
        'No Motorcycle Deal Tracker:',
      );
    });
  });
}
