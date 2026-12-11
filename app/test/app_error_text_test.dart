import 'package:flutter_test/flutter_test.dart';
import 'package:motorcycle_deal_tracker/features/collector_status/domain/app_error.dart';
import 'package:motorcycle_deal_tracker/features/collector_status/presentation/app_error_text.dart';

final _now = DateTime(2026, 12, 11, 18);

AppError _error({
  int times = 5,
  String? build = '812',
  String? route = '/deals/:id',
  String? stack = '#0 main (main.dart:1:1)',
  Duration ago = const Duration(hours: 2),
}) => AppError(
  message: 'Null check operator used on a null value',
  stack: stack,
  route: route,
  build: build,
  platform: 'web Chrome',
  times: times,
  firstSeenAt: DateTime(2026, 12, 9, 8, 5),
  lastSeenAt: _now.subtract(ago),
);

void main() {
  test('how often and when last, then where (N.234)', () {
    expect(appErrorLines(_error(), now: _now), [
      '5 vezes · há 2 h',
      'web Chrome, versão 812 · /deals/:id',
    ]);
    expect(
      appErrorLines(
        _error(
          times: 1,
          build: null,
          route: null,
          ago: const Duration(days: 3),
        ),
        now: _now,
        language: .english,
      ),
      ['1 time · 3 days ago', 'web Chrome'],
    );
  });

  test('the whole error to copy: message, where, first seen, stack', () {
    expect(
      appErrorDetails(_error(), now: _now),
      [
        'Null check operator used on a null value',
        '',
        '5 vezes · há 2 h',
        'web Chrome, versão 812 · /deals/:id',
        'Primeira vez: 09/12/2026 08:05',
        '',
        '#0 main (main.dart:1:1)',
      ].join('\n'),
    );
    expect(
      appErrorDetails(_error(stack: null), now: _now, language: .english),
      endsWith('First seen: 09/12/2026 08:05'),
    );
  });

  test('recent: seen in the last 24 hours', () {
    expect(isRecentAppError(_error(), now: _now), isTrue);
    expect(
      isRecentAppError(_error(ago: const Duration(hours: 25)), now: _now),
      isFalse,
    );
  });
}
