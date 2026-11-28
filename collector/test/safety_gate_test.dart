import 'package:collector/collector.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

const _report44 = (
  reference: '2026-44',
  url: '${safetyGateReportPrefix}44?language=en&search=x',
);
const _report45 = (
  reference: '2026-45',
  url: '${safetyGateReportPrefix}45?language=en&search=x',
);

/// The database's side: what to read, and what was handed over.
class _Store implements RecallStore {
  _Store({required this.listDue, required this.waiting, this.found = 0});

  bool listDue;
  List<SafetyGateReport> waiting;
  final int found;
  List<SafetyGateReport> listed = [];
  Exception? refuse;
  final calls = <String>[];

  @override
  Future<SafetyGateWork> reading() async =>
      (listDue: listDue, reports: List.of(waiting));

  @override
  Future<int> storeList(String xml) async {
    calls.add('list $xml');
    if (refuse case final e?) throw e;
    listDue = false;
    waiting = [...listed, ...waiting];
    return listed.length;
  }

  @override
  Future<int> storeReport(String reference, String xml) async {
    calls.add('report $reference $xml');
    if (refuse case final e?) throw e;
    waiting.removeWhere((r) => r.reference == reference);
    return found;
  }

  @override
  Future<int> storeTranslation(String reference, String xml) async {
    calls.add('pt $reference $xml');
    return found;
  }
}

/// Safety Gate: each address answers with its last path part and language,
/// or [status].
MockClient _site(List<Uri> asked, {Map<String, int> status = const {}}) =>
    MockClient((request) async {
      asked.add(request.url);
      final key = request.url.pathSegments.last;
      final language = request.url.queryParameters['language'] ?? '';
      return http.Response('$key-$language', status[key] ?? 200);
    });

void main() {
  test('reads the list when due, then the new reports newest first', () async {
    final store = _Store(listDue: true, waiting: [_report44])
      ..listed = [_report45];
    final asked = <Uri>[];
    final pauses = <Duration>[];
    final read = await readSafetyGate(
      store,
      _site(asked),
      wait: (d) async => pauses.add(d),
    );

    expect(asked.map((u) => u.pathSegments.last), ['en', '45', '44']);
    expect(store.calls, [
      'list en-',
      'report 2026-45 45-en',
      'report 2026-44 44-en',
    ]);
    // A pause before every request but the first.
    expect(pauses, [const Duration(seconds: 3), const Duration(seconds: 3)]);
    expect(read.requests, 3);
    expect(read.reports, 2);
    expect(read.recalls, 0);
    expect(read.problem, isNull);
  });

  test('the list is not asked for when it is not due', () async {
    final store = _Store(listDue: false, waiting: []);
    final asked = <Uri>[];
    final read = await readSafetyGate(store, _site(asked), wait: (_) async {});

    expect(asked, isEmpty);
    expect(read.requests, 0);
  });

  test('a report with recalls is read in Portuguese too', () async {
    final store = _Store(listDue: false, waiting: [_report45], found: 2);
    final asked = <Uri>[];
    final read = await readSafetyGate(store, _site(asked), wait: (_) async {});

    expect(asked.map((u) => u.queryParameters['language']), ['en', 'pt']);
    expect(store.calls, ['report 2026-45 45-en', 'pt 2026-45 45-pt']);
    expect(read.recalls, 2);
  });

  test('a report Safety Gate refuses stops the reading', () async {
    final store = _Store(listDue: false, waiting: [_report45, _report44]);
    final asked = <Uri>[];
    final read = await readSafetyGate(
      store,
      _site(asked, status: {'45': 503}),
      wait: (_) async {},
    );

    expect(asked, hasLength(1));
    expect(store.calls, isEmpty);
    expect(read.reports, 0);
    expect(read.problem, contains('HTTP 503'));
  });

  test('a list that fails leaves the reports already listed to read', () async {
    final store = _Store(listDue: true, waiting: [_report44]);
    final asked = <Uri>[];
    final read = await readSafetyGate(
      store,
      _site(asked, status: {'en': 500}),
      wait: (_) async {},
    );

    expect(store.calls, ['report 2026-44 44-en']);
    expect(read.reports, 1);
    expect(read.problem, contains('HTTP 500'));
  });

  test('a connection that fails is a problem, not an error', () async {
    final store = _Store(listDue: true, waiting: []);
    final read = await readSafetyGate(
      store,
      MockClient((_) async => throw http.ClientException('reset')),
      wait: (_) async {},
    );

    expect(read.requests, 1);
    expect(read.problem, contains('reset'));
  });

  test('stops when the time is up and skips other addresses', () async {
    final store = _Store(
      listDue: false,
      waiting: [
        (reference: 'x', url: 'https://example.com/report'),
        _report45,
        _report44,
      ],
    );
    final asked = <Uri>[];
    final watch = _Watch([
      Duration.zero,
      Duration.zero,
      const Duration(minutes: 3),
    ]);
    final read = await readSafetyGate(
      store,
      _site(asked),
      wait: (_) async {},
      watch: watch,
    );

    expect(asked.map((u) => u.host).toSet(), {'ec.europa.eu'});
    expect(store.calls, ['report 2026-45 45-en']);
    expect(read.reports, 1);
  });

  test('what the database refuses stops with a problem', () async {
    final store = _Store(listDue: false, waiting: [_report45, _report44])
      ..refuse = Exception('not XML');
    final read = await readSafetyGate(store, _site([]), wait: (_) async {});

    expect(read.requests, 1);
    expect(read.reports, 0);
    expect(read.problem, contains('2026-45 not stored'));
  });
}

/// A stopwatch whose time is read from [times], one per question.
class _Watch implements Stopwatch {
  _Watch(this.times);

  final List<Duration> times;
  var _asked = 0;

  @override
  Duration get elapsed => times[(_asked++).clamp(0, times.length - 1)];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
