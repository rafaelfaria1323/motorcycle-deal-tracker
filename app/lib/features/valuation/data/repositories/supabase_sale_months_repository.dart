import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/entities/sale_month.dart';
import '../../domain/repositories/sale_months_repository.dart';

class SupabaseSaleMonthsRepository(final SupabaseClient _client)
    implements SaleMonthsRepository {
  @override
  Future<List<SaleMonth>> months() async {
    final rows = await _client
        .from('sale_months')
        .select('month, ads, sold_within_30, sold_pct')
        .order('month', ascending: true);
    return [for (final row in rows) ?SaleMonth.fromRow(row)];
  }
}
