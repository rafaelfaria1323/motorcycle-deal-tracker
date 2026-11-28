import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../store/recall_store.dart';

/// Safety Gate's list of weekly reports (the European Commission's public
/// XML, no key; `docs/sources.md`).
const safetyGateListUrl =
    'https://ec.europa.eu/safety-gate-alerts/api/download/weeklyReport/list/xml/en';

/// Where every weekly report lives; nothing else is ever asked for.
const safetyGateReportPrefix =
    'https://ec.europa.eu/safety-gate-alerts/api/download/weeklyReport/detail/xml/';

/// What one reading did.
class const SafetyGateRead({
  required final int requests,
  required final int reports,
  required final int recalls,
  final String? problem,
});

/// Reads Safety Gate's new weekly reports into the database (N.143, in
/// place of the database's own hourly job, N.86): the list at most every
/// 20 hours, then the reports not read yet, newest first, one request at
/// a time [pause] apart, for at most [budget]; only for a report with
/// recalls its Portuguese text too. A report that can't be read or stored
/// stops the reading and waits for the next run; a list that can't be
/// read leaves the reports already listed to read. Never throws for
/// Safety Gate's answers or for what the database refuses to store; only
/// a failed [RecallStore.reading] is the caller's.
Future<SafetyGateRead> readSafetyGate(
  RecallStore store,
  http.Client client, {
  Duration budget = const Duration(minutes: 2),
  Duration pause = const Duration(seconds: 3),
  Duration timeout = const Duration(seconds: 30),
  Future<void> Function(Duration) wait = Future<void>.delayed,
  Stopwatch? watch,
  String userAgent = 'MotorcycleDealTracker/0.1 (personal project, low volume)',
}) async {
  final elapsed = watch ?? (Stopwatch()..start());
  var requests = 0;
  String? problem;

  // The page's text, or null (and why, in [problem]).
  Future<String?> get(String url) async {
    if (requests > 0) await wait(pause);
    requests++;
    try {
      final response = await client
          .get(
            Uri.parse(url),
            headers: {'Accept': 'application/xml', 'User-Agent': userAgent},
          )
          .timeout(timeout);
      if (response.statusCode != 200) {
        problem = 'HTTP ${response.statusCode} for $url';
        return null;
      }
      return utf8.decode(response.bodyBytes);
    } on TimeoutException {
      problem = 'no answer in time for $url';
    } on http.ClientException catch (e) {
      problem = 'connection failed for $url: ${e.message}';
    } on FormatException {
      problem = 'not UTF-8: $url';
    }
    return null;
  }

  var work = await store.reading();
  if (work.listDue) {
    final list = await get(safetyGateListUrl);
    if (list != null) {
      try {
        await store.storeList(list);
      } on Exception catch (e) {
        problem = 'list not stored: $e';
      }
      work = await store.reading();
    }
  }

  var reports = 0;
  var recalls = 0;
  for (final report in work.reports) {
    if (elapsed.elapsed > budget) break;
    if (!report.url.startsWith(safetyGateReportPrefix)) continue;
    final xml = await get(report.url);
    if (xml == null) break;
    final int found;
    try {
      found = await store.storeReport(report.reference, xml);
    } on Exception catch (e) {
      problem = 'report ${report.reference} not stored: $e';
      break;
    }
    reports++;
    recalls += found;
    if (found == 0) continue;
    // The same report in Portuguese; without it the English stays.
    final pt = await get(report.url.replaceFirst('language=en', 'language=pt'));
    if (pt == null) continue;
    try {
      await store.storeTranslation(report.reference, pt);
    } on Exception catch (e) {
      problem = 'report ${report.reference} (pt) not stored: $e';
    }
  }
  return SafetyGateRead(
    requests: requests,
    reports: reports,
    recalls: recalls,
    problem: problem,
  );
}
