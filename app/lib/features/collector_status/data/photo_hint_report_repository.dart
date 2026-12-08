import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/photo_hint_report.dart';

abstract interface class PhotoHintReportRepository {
  /// The photo hints against the admins' marks (admins only, N.222).
  Future<PhotoHintReport> get();
}

class SupabasePhotoHintReportRepository(final SupabaseClient _client)
    implements PhotoHintReportRepository {
  @override
  Future<PhotoHintReport> get() async => PhotoHintReport.fromJson(
    await _client.rpc<Map<String, dynamic>>('photo_hint_report'),
  );
}
