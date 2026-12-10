import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/unmatched_title.dart';

abstract interface class UnmatchedTitlesRepository {
  /// The most common words of the ads no model recognised (admins only,
  /// N.231), most ads first.
  Future<List<UnmatchedTitle>> get();
}

class SupabaseUnmatchedTitlesRepository(final SupabaseClient _client)
    implements UnmatchedTitlesRepository {
  @override
  Future<List<UnmatchedTitle>> get() async {
    final rows = await _client.rpc<List<dynamic>>('unmatched_titles');
    return [
      for (final row in rows)
        UnmatchedTitle.fromJson(row as Map<String, dynamic>),
    ];
  }
}
