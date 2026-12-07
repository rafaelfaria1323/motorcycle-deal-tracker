import 'package:flutter_test/flutter_test.dart';
import 'package:motorcycle_deal_tracker/app/router/app_routes.dart';
import 'package:motorcycle_deal_tracker/core/formatting/formatters.dart';
import 'package:motorcycle_deal_tracker/core/localization/localizations.dart';
import 'package:motorcycle_deal_tracker/features/listings/data/models/dealer_reliability_model.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/entities/dealer_reliability.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/entities/listing.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/dealer_text.dart';

DealerReliability _dealer({
  int bikes = 12,
  int live = 5,
  int relisted = 0,
  int sharpChanges = 0,
  int missingMileage = 0,
  int repeated = 0,
  int dropped = 0,
  DateTime? firstSeenAt,
}) => DealerReliability(
  name: 'Motos Lda',
  bikes: bikes,
  live: live,
  relisted: relisted,
  sharpChanges: sharpChanges,
  missingMileage: missingMileage,
  repeated: repeated,
  dropped: dropped,
  firstSeenAt: firstSeenAt,
);

Listing _listing(SellerType sellerType, String? sellerName) => Listing(
  id: '1',
  source: 'standvirtual',
  url: 'https://example.com/1',
  brand: 'Yamaha',
  model: 'MT-07',
  status: ListingStatus.active,
  sellerType: sellerType,
  sellerName: sellerName,
  images: const [],
);

void main() {
  group('dealerLookupName', () {
    test("a dealer's name, trimmed", () {
      expect(
        dealerLookupName(_listing(SellerType.dealer, '  Motos Lda ')),
        'Motos Lda',
      );
    });

    test('none for private or unknown sellers, or without a name', () {
      expect(dealerLookupName(_listing(SellerType.private, 'Motos Lda')), null);
      expect(dealerLookupName(_listing(SellerType.unknown, 'Motos Lda')), null);
      expect(dealerLookupName(_listing(SellerType.dealer, '   ')), null);
      expect(dealerLookupName(_listing(SellerType.dealer, null)), null);
    });
  });

  group('dealerHeadline', () {
    test('bikes seen, since when, and how many are for sale', () {
      final since = DateTime.utc(2026, 8, 21, 12);
      expect(
        dealerHeadline(_dealer(firstSeenAt: since)),
        'Motos Lda: 12 motas vistas desde ${Formatters.date(since)} '
        '(5 à venda)',
      );
    });

    test('one bike, no date', () {
      expect(
        dealerHeadline(_dealer(bikes: 1, live: 1)),
        'Motos Lda: 1 mota vista (1 à venda)',
      );
    });
  });

  group('dealerLines', () {
    test('no warning signs', () {
      expect(dealerLines(_dealer()), [
        'Sem sinais de alerta nos anúncios deste stand',
        'Ainda não baixou o preço de nenhuma mota',
      ]);
    });

    test('every warning sign, out of the bikes seen', () {
      expect(
        dealerLines(
          _dealer(
            relisted: 2,
            sharpChanges: 1,
            missingMileage: 3,
            repeated: 1,
            dropped: 4,
          ),
        ),
        [
          '2 de 12 publicadas de novo depois de o anúncio sair',
          '1 de 12 com mudanças de preço bruscas (50 % ou mais de uma vez)',
          '3 de 12 sem quilómetros',
          '1 anúncio repetido da mesma mota usada no mesmo site',
          'Baixou o preço de 4 de 12',
        ],
      );
      expect(
        dealerLines(_dealer(repeated: 2))[0],
        '2 anúncios repetidos da mesma mota usada no mesmo site',
      );
    });

    test('says when there is little data', () {
      expect(
        dealerLines(_dealer(bikes: 4)).last,
        'Ainda poucos dados sobre este stand (menos de 5 motas)',
      );
      expect(dealerLines(_dealer(bikes: 5)).last, isNot(contains('poucos')));
    });
  });

  group('model', () {
    test('reads the view row', () {
      expect(
        dealerFromJson({
          'dealer_key': 'motos lda',
          'seller_name': 'Motos Lda',
          'bikes': 4,
          'live': 3,
          'relisted': 1,
          'sharp_changes': 1,
          'missing_mileage': 1,
          'repeated': 1,
          'dropped': 2,
          'first_seen_at': '2026-08-21T12:00:00+00:00',
        }),
        DealerReliability(
          name: 'Motos Lda',
          bikes: 4,
          live: 3,
          relisted: 1,
          sharpChanges: 1,
          missingMileage: 1,
          repeated: 1,
          dropped: 2,
          firstSeenAt: DateTime.utc(2026, 8, 21, 12),
        ),
      );
    });

    test('the key matches the view (trimmed, lower case)', () {
      expect(dealerKey('  MOTOS Lda '), 'motos lda');
    });
  });

  group('dealer page (N.72)', () {
    Listing ad(String id, ListingStatus status) => Listing(
      id: id,
      source: 'olx',
      url: 'https://example.com/$id',
      brand: 'Yamaha',
      model: 'MT-07',
      status: status,
      sellerType: SellerType.dealer,
      sellerName: 'Motos Lda',
      images: const [],
    );

    test('splits the ads into live and gone, keeping their order', () {
      final split = dealerAdsByStatus([
        ad('a', ListingStatus.priceChanged),
        ad('b', ListingStatus.active),
        ad('c', ListingStatus.removed),
        ad('d', ListingStatus.sold),
      ]);
      expect(split.live.map((l) => l.id), ['a', 'b']);
      expect(split.gone.map((l) => l.id), ['c', 'd']);
    });

    test('an empty list has neither', () {
      final split = dealerAdsByStatus(const []);
      expect(split.live, isEmpty);
      expect(split.gone, isEmpty);
    });

    test('the address keeps any name', () {
      expect(
        AppRoutes.dealer('Motos & Filhos, Lda'),
        '/dealer?name=Motos+%26+Filhos%2C+Lda',
      );
      expect(
        Uri.parse(AppRoutes.dealer('Motos & Filhos, Lda'))
            .queryParameters['name'],
        'Motos & Filhos, Lda',
      );
    });
  });

  group('goneAdLine (N.190)', () {
    Listing gone({
      double? price,
      DateTime? published,
      DateTime? first,
      DateTime? last,
    }) => Listing(
      id: '2',
      source: 'standvirtual',
      url: 'https://example.com/2',
      brand: 'Yamaha',
      model: 'MT-07',
      status: ListingStatus.removed,
      sellerType: SellerType.dealer,
      images: const [],
      price: price,
      publishedAt: published,
      firstSeenAt: first,
      lastSeenAt: last,
    );

    test('the last price and the days on sale', () {
      final ad = gone(
        price: 6400,
        first: DateTime.utc(2026, 9, 1),
        last: DateTime.utc(2026, 10, 5),
      );
      expect(goneAdLine(ad), '${Formatters.price(6400)} · 34 dias à venda');
      expect(
        goneAdLine(ad, language: AppLanguage.english),
        '${Formatters.price(6400, language: AppLanguage.english)} · 34 days on sale',
      );
    });

    test('a part left out when unknown, a placeholder is no price', () {
      expect(
        goneAdLine(
          gone(first: DateTime.utc(2026, 9, 1), last: DateTime.utc(2026, 9, 2)),
        ),
        '1 dia à venda',
      );
      expect(goneAdLine(gone(price: 1)), '');
      // From the site's publication, as everywhere else days on sale are.
      expect(
        goneAdLine(
          gone(
            published: DateTime.utc(2026, 8, 22),
            first: DateTime.utc(2026, 9, 1),
            last: DateTime.utc(2026, 9, 11),
          ),
        ),
        '20 dias à venda',
      );
      expect(goneAdLine(gone(price: 6400)), Formatters.price(6400));
    });
  });

  test('the dealer as one line counts the kinds of warning sign (N.217)', () {
    expect(dealerWarningCount(_dealer()), 0);
    expect(dealerRowLine(_dealer()), 'Motos Lda: sem sinais de alerta');
    final warned = _dealer(relisted: 3, missingMileage: 1, repeated: 2);
    expect(dealerWarningCount(warned), 3);
    expect(dealerRowLine(warned), 'Motos Lda: 3 sinais de alerta');
    expect(
      dealerRowLine(_dealer(sharpChanges: 1), language: AppLanguage.english),
      'Motos Lda: 1 warning sign',
    );
  });
}
