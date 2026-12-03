import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/estimate_accuracy.dart';
import '../domain/estimate_accuracy_repository.dart';

class SupabaseEstimateAccuracyRepository(final SupabaseClient _client)
    implements EstimateAccuracyRepository {
  @override
  Future<List<EstimateAccuracy>> months() async {
    final rows = await _client
        .from('estimate_accuracy')
        .select(
          'month, ads, models, median_gap_pct, within_10_pct, '
          'within_20_pct, above_pct',
        )
        .order('month', ascending: false)
        .limit(12);
    return [for (final row in rows) ?EstimateAccuracy.fromRow(row)];
  }
}
