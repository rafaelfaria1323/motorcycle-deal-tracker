import 'package:flutter_test/flutter_test.dart';
import 'package:motorcycle_deal_tracker/core/errors/app_error_report.dart';
import 'package:motorcycle_deal_tracker/core/errors/error_reporter.dart';

void main() {
  test('errors before the start wait, then go with the page (N.234)', () async {
    final reporter = ErrorReporter(platform: 'web Chrome');
    final sent = <AppErrorReport>[];
    reporter.report(StateError('early'), StackTrace.fromString('#0 a\n#1 b'));
    expect(sent, isEmpty);
    reporter.attach((r) async => sent.add(r), route: () => '/deals/1');
    await Future<void>.delayed(Duration.zero);
    expect(sent, [
      const AppErrorReport(
        message: 'Bad state: early',
        stack: '#0 a\n#1 b',
        platform: 'web Chrome',
      ),
    ]);
    reporter.report(StateError('later'), null);
    await Future<void>.delayed(Duration.zero);
    expect(sent.last.route, '/deals/1');
    expect(sent.last.stack, isNull);
  });

  test('each kind once a session, at most ten in all', () async {
    final reporter = ErrorReporter(platform: 'android');
    final sent = <AppErrorReport>[];
    reporter.attach((r) async => sent.add(r));
    for (var i = 0; i < 3; i++) {
      reporter.report(StateError('same'), null);
    }
    for (var i = 0; i < 20; i++) {
      reporter.report(StateError('other $i'), null);
    }
    await Future<void>.delayed(Duration.zero);
    expect(sent, hasLength(ErrorReporter.maxPerSession));
    expect(sent.where((r) => r.message == 'Bad state: same'), hasLength(1));
  });

  test('a failed send or a failing page is no new error', () async {
    final reporter = ErrorReporter(platform: 'android')
      ..attach(
        (r) async => throw Exception('offline'),
        route: () => throw StateError('no router'),
      );
    reporter.report(StateError('x'), null);
    await Future<void>.delayed(Duration.zero);
  });

  test('long messages and stacks are cut', () async {
    final reporter = ErrorReporter(platform: 'android');
    final sent = <AppErrorReport>[];
    reporter.attach((r) async => sent.add(r));
    reporter.report(
      'x' * 900,
      StackTrace.fromString(List.generate(50, (i) => '#$i f').join('\n')),
    );
    await Future<void>.delayed(Duration.zero);
    expect(sent.single.message, hasLength(500));
    expect(sent.single.stack!.split('\n'), hasLength(30));
  });

  test('the platform: the app, or the browser by its user agent', () {
    expect(platformName(web: false, os: 'android'), 'android');
    String web(String agent) => platformName(web: true, os: 'x', agent: agent);
    expect(
      web(
        'Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) '
        'AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 '
        'Safari/604.1',
      ),
      'web Safari',
    );
    expect(
      web('Mozilla/5.0 (X11; Linux x86_64) Chrome/140.0 Safari/537.36'),
      'web Chrome',
    );
    expect(web('Mozilla/5.0 Chrome/140.0 Safari/537.36 Edg/140.0'), 'web Edge');
    expect(web('Mozilla/5.0 Gecko/20100101 Firefox/147.0'), 'web Firefox');
    expect(web(''), 'web');
  });
}
