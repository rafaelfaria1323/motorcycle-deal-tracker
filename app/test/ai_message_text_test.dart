import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:motorcycle_deal_tracker/core/formatting/formatters.dart';
import 'package:motorcycle_deal_tracker/core/localization/localizations.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/entities/listing.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/entities/seller_message.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/ai_message_text.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/negotiation_text.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/offer_text.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/seller_message_text.dart';

Listing _listing({
  String id = 'l1',
  double? price = 7000,
  SellerType sellerType = SellerType.private,
}) => Listing(
  id: id,
  source: 'olx',
  url: 'https://example.com/$id',
  brand: 'Yamaha',
  model: 'MT-07',
  status: ListingStatus.active,
  sellerType: sellerType,
  images: const [],
  firstSeenAt: null,
  lastSeenAt: null,
  price: price,
  initialPrice: price,
);

const _offer = OfferSuggestion(opening: 6500, ceiling: 7000, reasons: []);

void main() {
  group('the messages to choose from (N.225)', () {
    test('each offer in turn, then walking away', () {
      final choices = sellerMessageChoices(_listing(), _offer);
      final steps = _offer.steps();
      expect(choices.map((c) => c.kind), [
        SellerMessageKind.offer,
        if (steps.length == 3) SellerMessageKind.offerAgain,
        SellerMessageKind.lastOffer,
        SellerMessageKind.walkAway,
      ]);
      expect(choices.first.amount, _offer.opening);
      expect(choices.first.fixed, steps.first.message);
      expect(choices.first.label, contains(Formatters.price(_offer.opening)));
      expect(choices[steps.length - 1].amount, _offer.ceiling);
      expect(choices.last.amount, isNull);
      expect(choices.last.fixed, walkAwayMessage());
      expect(choices.last.label, 'Desistir');
    });

    test('the reply to the seller\'s counter-offer keeps its kind', () {
      for (final (counter, kind, amount) in [
        (6400.0, SellerMessageKind.accept, 6400.0),
        (6900.0, SellerMessageKind.offerAgain, 6800.0),
        (7500.0, SellerMessageKind.lastOffer, 7000.0),
      ]) {
        final reply = sellerMessageChoices(
          _listing(),
          _offer,
          counter: counter,
        ).firstWhere((c) => c.counter != null);
        expect(reply.kind, kind);
        expect(reply.amount, amount);
        expect(reply.counter, counter);
        expect(reply.fixed, _offer.reply(counter).message);
        expect(reply.label, startsWith('Resposta aos'));
      }
    });

    test('a dealer also gets the dealer\'s message', () {
      final listing = _listing(sellerType: SellerType.dealer);
      final dealer = sellerMessageChoices(listing, _offer).last;
      expect(dealer.kind, SellerMessageKind.dealer);
      expect(dealer.amount, _offer.opening);
      expect(dealer.fixed, dealerMessage(listing, _offer.opening));
    });

    test('in English', () {
      final choices = sellerMessageChoices(
        _listing(),
        _offer,
        counter: 6400,
        language: AppLanguage.english,
      );
      expect(choices.last.label, 'Walk away');
      expect(choices.any((c) => c.label.startsWith('Reply to')), isTrue);
    });
  });

  test('a message starts in the app\'s language', () {
    expect(
      messageLanguageOf(AppLanguage.portuguese),
      MessageLanguage.portuguese,
    );
    expect(messageLanguageOf(AppLanguage.english), MessageLanguage.english);
  });

  test('each language is named in itself', () {
    for (final app in AppLanguage.values) {
      expect(
        MessageLanguage.values.map((l) => messageLanguageName(l, app: app)),
        [
          'Português (Portugal)',
          'English',
          'Español',
          'Français',
          'Deutsch',
          'Italiano',
        ],
      );
    }
  });

  test('each failure says why the usual message is shown', () {
    final texts = {
      for (final failure in SellerMessageFailure.values)
        sellerMessageFailureText(failure),
    };
    expect(texts, hasLength(SellerMessageFailure.values.length));
    expect(
      sellerMessageFailureText(SellerMessageFailure.dailyLimit),
      contains('30'),
    );
  });

  test('the request carries the cheaper ads Negociar found', () {
    final choice = sellerMessageChoices(_listing(), _offer).first;
    final request = sellerMessageRequest(
      _listing(),
      choice,
      MessageLanguage.german,
      cheaper: [
        _listing(id: 'c1', price: 6600),
        _listing(id: 'c2', price: 6300),
        _listing(id: 'c3', price: null),
      ],
    );
    expect(request.listingId, 'l1');
    expect(request.kind, SellerMessageKind.offer);
    expect(request.language, MessageLanguage.german);
    expect(request.amount, _offer.opening);
    expect(request.cheaperCount, 3);
    expect(request.cheaperFrom, 6300);

    final alone = sellerMessageRequest(
      _listing(),
      choice,
      MessageLanguage.portuguese,
    );
    expect(alone.cheaperCount, isNull);
    expect(alone.cheaperFrom, isNull);
  });

  // "Mensagem para o vendedor" (N.226): the first message, and the plan's
  // first offer when the offer is switched on.
  test('the first message asks for no amount, unless with the offer', () {
    final listing = _listing();
    final plain = firstMessageChoice(listing);
    expect(plain.kind, SellerMessageKind.first);
    expect(plain.amount, isNull);
    expect(plain.fixed, sellerMessage(listing));

    final withOffer = firstMessageChoice(listing, offer: 6500);
    expect(withOffer.kind, SellerMessageKind.offer);
    expect(withOffer.amount, 6500);
    expect(withOffer.fixed, sellerMessage(listing, offer: 6500));
    expect(
      sellerMessageRequest(listing, plain, MessageLanguage.english).amount,
      isNull,
    );
  });

  test('the kinds are the ones the database takes', () {
    final schema = File('../supabase/schema.sql').readAsStringSync();
    final check = RegExp(
      r"ai_seller_messages_kind_check CHECK \(\(kind = ANY \(ARRAY\[([^\]]*)\]",
    ).firstMatch(schema);
    expect(check, isNotNull);
    final kinds = RegExp(r"'([a-z_]+)'")
        .allMatches(check![1]!)
        .map((m) => m[1]);
    expect(kinds.toSet(), SellerMessageKind.values.map((k) => k.wire).toSet());
  });
}
