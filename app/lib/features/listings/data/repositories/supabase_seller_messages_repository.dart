import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/entities/seller_message.dart';
import '../../domain/repositories/seller_messages_repository.dart';

class SupabaseSellerMessagesRepository(final SupabaseClient _client)
    implements SellerMessagesRepository {
  @override
  Future<String> write(
    SellerMessageRequest request, {
    bool again = false,
  }) async {
    final Map<String, dynamic> result;
    try {
      result = await _client.rpc<Map<String, dynamic>>(
        'write_seller_message',
        params: {
          'p_listing': request.listingId,
          'p_kind': request.kind.wire,
          'p_language': request.language.code,
          'p_amount': request.amount,
          'p_counter': request.counter,
          'p_cheaper_count': request.cheaperCount,
          'p_cheaper_from': request.cheaperFrom,
          'p_again': again,
        },
      );
    } on PostgrestException catch (e) {
      throw SellerMessageError(switch (e.code) {
        '54000' => SellerMessageFailure.dailyLimit,
        '55000' => SellerMessageFailure.notSetUp,
        _ => SellerMessageFailure.noReply,
      });
    } catch (_) {
      throw const SellerMessageError(SellerMessageFailure.noReply);
    }
    return switch (result['message']) {
      final String text when text.trim().isNotEmpty => text,
      _ => throw const SellerMessageError(SellerMessageFailure.noReply),
    };
  }
}
