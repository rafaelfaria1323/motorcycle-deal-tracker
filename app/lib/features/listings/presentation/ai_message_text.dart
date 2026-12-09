import '../../../core/formatting/formatters.dart';
import '../../../core/localization/localizations.dart';
import '../domain/entities/listing.dart';
import '../domain/entities/seller_message.dart';
import 'negotiation_text.dart';
import 'offer_text.dart';
import 'seller_message_text.dart';

/// One message the sheet offers to write (N.225): its label, what Gemini is
/// asked for, and the fixed message to show when Gemini can't write it.
class const SellerMessageChoice({
  required final SellerMessageKind kind,
  required final String label,
  required final String fixed,
  final double? amount,
  final double? counter,
});

/// The messages for [offer]'s plan: each offer in turn, the reply to the
/// seller's [counter] when one was typed, walking away, and the dealer's
/// message for a dealer.
List<SellerMessageChoice> sellerMessageChoices(
  Listing listing,
  OfferSuggestion offer, {
  double? counter,
  AppLanguage language = .portuguese,
}) {
  final messages = language.messages;
  final steps = offer.steps(language: language);
  final reply = counter == null
      ? null
      : offer.reply(counter, language: language);
  return [
    for (final (i, step) in steps.indexed)
      SellerMessageChoice(
        kind: i == 0
            ? SellerMessageKind.offer
            : i == steps.length - 1
            ? SellerMessageKind.lastOffer
            : SellerMessageKind.offerAgain,
        label: messages.sellerMessageStep(
          step: step.label,
          price: Formatters.price(step.price, language: language),
        ),
        fixed: step.message,
        amount: step.price,
      ),
    if (reply != null && counter != null)
      SellerMessageChoice(
        kind: reply.kind,
        label: messages.sellerMessageReplyTo(
          asked: Formatters.price(counter, language: language),
        ),
        fixed: reply.message,
        amount: reply.amount,
        counter: counter,
      ),
    SellerMessageChoice(
      kind: SellerMessageKind.walkAway,
      label: messages.sellerMessageWalkAway,
      fixed: walkAwayMessage(language: language),
    ),
    if (listing.sellerType == .dealer)
      SellerMessageChoice(
        kind: SellerMessageKind.dealer,
        label: messages.sellerMessageDealer,
        fixed: dealerMessage(listing, offer.opening, language: language),
        amount: offer.opening,
      ),
  ];
}

/// "Mensagem para o vendedor"'s message for Gemini (N.226): the first
/// message with the questions, and with [offer] when it is switched on (the
/// plan's own first offer then).
SellerMessageChoice firstMessageChoice(
  Listing listing, {
  double? offer,
  AppLanguage language = .portuguese,
}) => SellerMessageChoice(
  kind: offer == null ? SellerMessageKind.first : SellerMessageKind.offer,
  label: language.messages.messageToSeller,
  fixed: sellerMessage(listing, offer: offer, language: language),
  amount: offer,
);

/// The language a message starts in: the app's own.
MessageLanguage messageLanguageOf(AppLanguage language) => switch (language) {
  AppLanguage.portuguese => MessageLanguage.portuguese,
  AppLanguage.english => MessageLanguage.english,
};

/// [language]'s name in itself, whatever the app's language.
String messageLanguageName(
  MessageLanguage language, {
  AppLanguage app = .portuguese,
}) => switch (language) {
  MessageLanguage.portuguese => app.messages.languageNamePortuguese,
  MessageLanguage.english => app.messages.languageNameEnglish,
  MessageLanguage.spanish => app.messages.languageNameSpanish,
  MessageLanguage.french => app.messages.languageNameFrench,
  MessageLanguage.german => app.messages.languageNameGerman,
  MessageLanguage.italian => app.messages.languageNameItalian,
};

/// Why the usual message is shown instead of Gemini's.
String sellerMessageFailureText(
  SellerMessageFailure failure, {
  AppLanguage language = .portuguese,
}) => switch (failure) {
  SellerMessageFailure.noReply => language.messages.sellerMessageNoReply,
  SellerMessageFailure.dailyLimit => language.messages.sellerMessageDailyLimit,
  SellerMessageFailure.notSetUp => language.messages.sellerMessageNotSetUp,
};

/// What Gemini is asked to write for [choice] in [language], with the
/// cheaper similar ads Negociar found.
SellerMessageRequest sellerMessageRequest(
  Listing listing,
  SellerMessageChoice choice,
  MessageLanguage language, {
  List<Listing> cheaper = const [],
}) {
  final prices = cheaper.map((l) => l.askingPrice).whereType<double>();
  return SellerMessageRequest(
    listingId: listing.id,
    kind: choice.kind,
    language: language,
    amount: choice.amount,
    counter: choice.counter,
    cheaperCount: cheaper.isEmpty ? null : cheaper.length,
    cheaperFrom: prices.isEmpty ? null : prices.reduce((a, b) => a < b ? a : b),
  );
}
