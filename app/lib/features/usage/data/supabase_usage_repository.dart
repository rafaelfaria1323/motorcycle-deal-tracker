import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/usage_report.dart';
import '../domain/usage_repository.dart';

class SupabaseUsageRepository(final SupabaseClient _client)
    implements UsageRepository {
  @override
  Future<void> record(Map<String, int> uses) =>
      _client.rpc<void>('record_feature_usage', params: {'p_uses': uses});

  @override
  Future<UsageReport> report() async {
    final json = await _client.rpc<Object?>('usage_report');
    return UsageReport.fromJson(json! as Map<String, dynamic>);
  }
}
