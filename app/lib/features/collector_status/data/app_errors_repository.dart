import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/app_error_report.dart';
import '../domain/app_error.dart';

abstract interface class AppErrorsRepository {
  /// Keeps an uncaught error of the app (any session, N.234).
  Future<void> record(AppErrorReport report);

  /// The kinds of error of the last 30 days, latest first (admins only).
  Future<List<AppError>> get();
}

class SupabaseAppErrorsRepository(final SupabaseClient _client)
    implements AppErrorsRepository {
  @override
  Future<void> record(AppErrorReport report) => _client.rpc<void>(
    'record_app_error',
    params: {
      'p_message': report.message,
      'p_stack': report.stack,
      'p_route': report.route,
      'p_platform': report.platform,
      'p_build': report.build,
    },
  );

  @override
  Future<List<AppError>> get() async {
    final rows = await _client.rpc<List<dynamic>>('app_errors_report');
    return [
      for (final row in rows) AppError.fromJson(row as Map<String, dynamic>),
    ];
  }
}
