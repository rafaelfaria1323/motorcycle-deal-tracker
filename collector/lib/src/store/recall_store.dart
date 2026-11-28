import 'package:supabase/supabase.dart';

/// A weekly report of Safety Gate not read yet.
typedef SafetyGateReport = ({String reference, String url});

/// What Safety Gate's reading needs next (`safety_gate_reading`): whether
/// the list is due and the reports waiting, newest first.
typedef SafetyGateWork = ({bool listDue, List<SafetyGateReport> reports});

/// The EU recalls the collector downloads (N.143): the database parses
/// and stores the XML; every call gives the same result twice.
class RecallStore(final SupabaseClient _client) {
  /// Whether the list is due and the reports not read yet.
  Future<SafetyGateWork> reading() async {
    final row = await _client.rpc<Map<String, dynamic>>('safety_gate_reading');
    return (
      listDue: row['list_due'] as bool,
      reports: [
        for (final r in row['reports'] as List<dynamic>)
          (
            reference: (r as Map<String, dynamic>)['reference'] as String,
            url: r['url'] as String,
          ),
      ],
    );
  }

  /// Stores the list of weekly reports; returns how many are new.
  Future<int> storeList(String xml) =>
      _client.rpc<int>('store_safety_gate_list', params: {'p_xml': xml});

  /// Stores one report's recalls and marks it read; returns how many
  /// recalls it holds.
  Future<int> storeReport(String reference, String xml) => _client.rpc<int>(
    'store_safety_gate_report',
    params: {'p_reference': reference, 'p_xml': xml},
  );

  /// Stores the Portuguese text of a report's recalls.
  Future<int> storeTranslation(String reference, String xml) =>
      _client.rpc<int>(
        'store_safety_gate_translation',
        params: {'p_reference': reference, 'p_xml': xml},
      );
}
