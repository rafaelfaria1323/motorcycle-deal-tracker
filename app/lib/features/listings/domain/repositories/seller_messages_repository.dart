import '../entities/seller_message.dart';

/// Messages to the seller written by Gemini (N.225).
abstract interface class SellerMessagesRepository {
  /// The message for [request]: the one kept for it, or a new one when
  /// [again] or none is kept. Throws a [SellerMessageError] when there is no
  /// text.
  Future<String> write(SellerMessageRequest request, {bool again = false});
}
