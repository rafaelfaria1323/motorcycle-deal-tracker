/// The messages Negociar can have Gemini write (N.225), by their names in
/// `write_seller_message()`.
enum SellerMessageKind {
  offer('offer'),
  offerAgain('offer_again'),
  lastOffer('last_offer'),
  accept('accept'),
  walkAway('walk_away'),
  dealer('dealer');

  const SellerMessageKind(this.wire);

  final String wire;
}

/// The languages a message can be written in, each named in itself: the
/// seller may not read the app's language.
enum MessageLanguage {
  portuguese('pt', 'Português'),
  english('en', 'English'),
  spanish('es', 'Español'),
  french('fr', 'Français'),
  german('de', 'Deutsch'),
  italian('it', 'Italiano');

  const MessageLanguage(this.code, this.label);

  final String code;
  final String label;
}

/// What to write: the kind, the offer (none to walk away), the seller's
/// counter-offer it answers, and the cheaper similar ads Negociar found.
class const SellerMessageRequest({
  required final String listingId,
  required final SellerMessageKind kind,
  required final MessageLanguage language,
  final double? amount,
  final double? counter,
  final int? cheaperCount,
  final double? cheaperFrom,
});

/// Why Gemini's message isn't there.
enum SellerMessageFailure {
  /// No text came back (an error, a timeout, a refused answer).
  noReply,

  /// The account asked for 30 messages in the last day.
  dailyLimit,

  /// The Gemini key isn't in the Vault yet.
  notSetUp,
}

/// Thrown when there is no message, with the reason.
class const SellerMessageError(final SellerMessageFailure reason)
    implements Exception;
