import 'package:flutter_test/flutter_test.dart';
import 'package:motorcycle_deal_tracker/core/localization/localizations.dart';
import 'package:motorcycle_deal_tracker/features/valuation/presentation/guide_shops_text.dart';
import 'package:motorcycle_deal_tracker/features/valuation/presentation/maintenance_guide_text.dart';

void main() {
  group('shopsFor (N.202)', () {
    test('every guide starts with the dealer and ends price-first', () {
      for (final guide in MaintenanceGuide.values) {
        final shops = shopsFor(guide);
        expect(shops.first, GuideShop.dealer, reason: '$guide');
        expect(shops.toSet(), hasLength(shops.length), reason: '$guide');
        if (shops.length > 1) {
          expect(shops.last, GuideShop.motardinn, reason: '$guide');
        }
      }
    });

    test("valves are the dealer's work alone", () {
      expect(shopsFor(.valves), [GuideShop.dealer]);
    });

    test('nothing heavy or a battery comes from the UK', () {
      expect(shopsFor(.tyres), isNot(contains(GuideShop.sportsBikeShop)));
      expect(shopsFor(.battery), isNot(contains(GuideShop.sportsBikeShop)));
      expect(shopsFor(.chain), contains(GuideShop.sportsBikeShop));
    });

    test('Motocard sits after the European online shops, before the UK', () {
      final chain = shopsFor(.chain);
      expect(
        chain.indexOf(GuideShop.motocard),
        chain.indexOf(GuideShop.motea) + 1,
      );
      expect(
        chain.indexOf(GuideShop.motocard),
        lessThan(chain.indexOf(GuideShop.sportsBikeShop)),
      );
      expect(shopsFor(.battery), contains(GuideShop.motocard));
      expect(shopsFor(.tyres), isNot(contains(GuideShop.motocard)));
    });

    test('every shop is offered by some guide', () {
      final offered = {
        for (final guide in MaintenanceGuide.values) ...shopsFor(guide),
      };
      expect(offered, GuideShop.values.toSet());
    });
  });

  group('shopText', () {
    test('every shop has a name and a note in both languages', () {
      for (final language in AppLanguage.values) {
        for (final shop in GuideShop.values) {
          final text = shopText(shop, language: language);
          expect(text.name, isNotEmpty, reason: '$shop');
          expect(text.note, isNotEmpty, reason: '$shop');
        }
      }
    });

    test('shops keep their names; the dealer is translated', () {
      expect(shopText(.louis).name, 'Louis');
      expect(shopText(.louis, language: .english).name, 'Louis');
      expect(shopText(.dealer).name, 'Concessionário oficial da marca');
      expect(
        shopText(.dealer, language: .english).name,
        "The brand's official dealer",
      );
    });

    test('the UK shop says the VAT is paid at checkout, duty over 150 €', () {
      expect(shopText(.sportsBikeShop).note, contains('IVA'));
      expect(shopText(.sportsBikeShop).note, contains('150 €'));
      expect(
        shopText(.sportsBikeShop, language: .english).note,
        contains('VAT paid at checkout'),
      );
    });
  });

  group('shopUrl', () {
    test("every link is https on the shop's own site", () {
      const hosts = {
        GuideShop.dealer: 'www.google.com',
        GuideShop.louis: 'www.louis.pt',
        GuideShop.motea: 'www.motea.com',
        GuideShop.motocard: 'www.motocard.com',
        GuideShop.sportsBikeShop: 'www.sportsbikeshop.co.uk',
        GuideShop.motardinn: 'www.tradeinn.com',
      };
      for (final shop in GuideShop.values) {
        final url = shopUrl(shop);
        expect(url.scheme, 'https', reason: '$shop');
        expect(url.host, hosts[shop], reason: '$shop');
      }
    });

    test("a shop opens its own search for the guide's part (N.205)", () {
      final brakes = {
        for (final shop in GuideShop.values)
          shop: shopUrl(shop, guide: .brakes),
      };
      expect(
        brakes[GuideShop.louis].toString(),
        'https://www.louis.pt/pt/pesquisar/produto?q=pastilhas',
      );
      expect(
        brakes[GuideShop.motocard].toString(),
        'https://www.motocard.com/pt/',
        reason: "its app shows the search's address as a missing page",
      );
      expect(
        brakes[GuideShop.motardinn].toString(),
        'https://www.tradeinn.com/motardinn/pt?query=pastilhas',
      );
      expect(
        brakes[GuideShop.motea].toString(),
        'https://www.motea.com/pt/catalogsearch/result/?q=pastilhas',
      );
      expect(
        brakes[GuideShop.sportsBikeShop]!.queryParameters['s'],
        'brake pads',
      );
      expect(brakes[GuideShop.dealer]!.path, '/maps/search/');
      expect(shopUrl(.motea, guide: .oil).queryParameters['q'], 'óleo motor');
    });

    test('every guide a shop is listed in has a search, but the service, the dealer and Motocard', () {
      for (final guide in MaintenanceGuide.values) {
        for (final shop in shopsFor(guide)) {
          final query = shopQuery(shop, guide);
          if (shop == GuideShop.dealer ||
              shop == GuideShop.motocard ||
              guide == MaintenanceGuide.service) {
            expect(query, isNull, reason: '$shop $guide');
          } else {
            expect(query, isNotEmpty, reason: '$shop $guide');
          }
        }
      }
    });

    test('without a part, a shop opens its home page', () {
      expect(
        shopUrl(.louis, guide: .service).toString(),
        'https://www.louis.pt/',
      );
      expect(shopUrl(.motocard).toString(), 'https://www.motocard.com/pt/');
    });

    test('the dealer is a map search for the bike, or for any dealer', () {
      final mine = shopUrl(.dealer, bike: ' Yamaha MT-07 ');
      expect(mine.path, '/maps/search/');
      expect(mine.queryParameters['api'], '1');
      expect(
        mine.queryParameters['query'],
        'concessionário oficial Yamaha MT-07',
      );
      expect(
        shopUrl(
          .dealer,
          bike: 'Yamaha MT-07',
          language: .english,
        ).queryParameters['query'],
        'official dealer Yamaha MT-07',
      );
      expect(
        shopUrl(.dealer, bike: ' ').queryParameters['query'],
        'concessionário oficial de motos',
      );
      expect(
        shopUrl(.dealer).queryParameters['query'],
        'concessionário oficial de motos',
      );
    });
  });
}
