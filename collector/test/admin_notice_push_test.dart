import 'dart:io';

import 'package:collector/collector.dart';
import 'package:test/test.dart';

class _Store implements PushStore {
  _Store(this.notices, {this.devices = const {}, this.admins = const ['a1']});

  final List<AdminNotice> notices;
  final Map<String, List<PushTarget>> devices;
  final List<String> admins;
  final marked = <int>[];

  @override
  Future<List<AdminNotice>> takeAdminNotices() async => notices;

  @override
  Future<void> markAdminNoticeSent(int id) async => marked.add(id);

  @override
  Future<List<String>> adminIds() async => admins;

  /// The kinds each account turned off (N.207).
  final muted = <String, Set<String>>{};

  @override
  Future<Map<String, Set<String>>> mutedNotifications(
    List<String> userIds,
  ) async => {for (final user in userIds) user: ?muted[user]};

  @override
  Future<Map<String, NotificationLanguage>> accountLanguages(
    List<String> userIds,
  ) async => {
    for (final user in userIds)
      user: user == 'en'
          ? NotificationLanguage.english
          : NotificationLanguage.portuguese,
  };

  @override
  Future<Map<String, List<PushTarget>>> pushTargets() async => devices;

  @override
  Future<void> forgetPushTargets(List<String> endpoints) async {}

  @override
  Future<void> markPushTargetsUsed(List<String> endpoints) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Push implements WebPushSender {
  _Push({this.failing = const {}});

  final Set<String> failing;
  final sent = <Map<String, Object?>>[];

  @override
  Future<PushResult> send(
    PushTarget target,
    Map<String, Object?> message,
  ) async {
    if (failing.contains(target.endpoint)) return PushResult.failed;
    sent.add(message);
    return PushResult.sent;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final _now = DateTime.utc(2026, 11, 16, 12);

AdminNotice _notice(
  String kind, {
  int id = 1,
  Map<String, dynamic> details = const {},
  Duration age = Duration.zero,
}) => AdminNotice(
  id: id,
  kind: kind,
  details: details,
  createdAt: _now.subtract(age),
);

PushTarget _device(String endpoint) =>
    PushTarget(endpoint: endpoint, p256dh: '', auth: '');

void main() {
  test('reads a row of take_admin_notices', () {
    final notice = AdminNotice.fromRow({
      'id': 7,
      'kind': 'listings_pruned',
      'details': {'deleted': 2},
      'created_at': '2026-11-16T03:37:00+00:00',
    });
    expect(notice.id, 7);
    expect(notice.kind, 'listings_pruned');
    expect(notice.details, {'deleted': 2});
    expect(notice.createdAt, DateTime.utc(2026, 11, 16, 3, 37));
    expect(
      AdminNotice.fromRow({
        'id': 1,
        'kind': 'collection_resumed',
        'details': null,
        'created_at': '2026-11-16T03:37:00Z',
      }).details,
      isEmpty,
    );
  });

  group('adminNoticePush', () {
    test('says each kind with its details, in both languages', () {
      final stopped = adminNoticePush(
        _notice(
          'collection_stopped',
          details: {'hours': 10, 'last_run': '16/11 02:00'},
        ),
      );
      expect(stopped['title'], contains('nas últimas 10 h'));
      expect(stopped['body'], startsWith('A última foi a 16/11 02:00.'));
      expect(stopped['url'], '/#/collection-status');
      expect(stopped['tag'], 'admin-collection_stopped');
      expect(stopped['language'], 'pt');

      final english = adminNoticePush(
        _notice('github_token_refused', details: {'http_status': 401}),
        language: .english,
      );
      expect(english['title'], contains('refused'));
      expect(english['title'], endsWith('(HTTP 401)'));
      expect(english['language'], 'en');

      expect(
        adminNoticePush(
          _notice(
            'github_token_expiring',
            details: {'expires_on': '30/11/2026'},
          ),
        )['title'],
        contains('expira a 30/11/2026'),
      );
      final pruned = adminNoticePush(
        _notice('listings_pruned', details: {'deleted': 3, 'database_mb': 401}),
      );
      expect(pruned['title'], contains('3 anúncios'));
      expect(pruned['body'], contains('401 MB'));
      expect(
        adminNoticePush(_notice('collection_resumed'))['title'],
        startsWith('✅'),
      );
    });

    test('lists the tax tables\' differences, then what to update', () {
      final message = adminNoticePush(
        _notice(
          'tax_tables',
          details: {
            'year': 2027,
            'differences': ['ISV 251-350 cc: 91.63 -> 93.00'],
          },
        ),
        language: .english,
      );
      expect(message['title'], contains('2027'));
      expect(
        message['body'],
        'ISV 251-350 cc: 91.63 -> 93.00\n'
        'Update isvBands, iucBands and motorcycle_isv (tool/tax_tables.py).',
      );
    });

    test('says when the database reaches its next mark', () {
      final message = adminNoticePush(
        _notice(
          'database_growing',
          details: {
            'database_mb': 370,
            'mb_per_week': 35,
            'limit_mb': 400,
            'days': 6,
          },
        ),
      );
      expect(message['title'], contains('400 MB em cerca de 6 dias'));
      expect(message['body'], startsWith('Tem 370 MB e cresce 35 MB'));
      expect(message['tag'], 'admin-database_growing');
      expect(
        adminNoticePush(
          _notice('database_growing', details: {'limit_mb': 500, 'days': 40}),
          language: .english,
        )['title'],
        contains('500 MB in about 40 days'),
      );
    });

    test("the kinds are the database's (admin_notices_kind_check)", () {
      final schema = File('../supabase/schema.sql').readAsStringSync();
      final line = RegExp(r'CONSTRAINT admin_notices_kind_check CHECK .*')
          .firstMatch(schema)!
          .group(0)!;
      final kinds = [
        for (final m in RegExp(r"'([a-z_]+)'::text").allMatches(line))
          m.group(1)!,
      ];
      expect(kinds, adminNoticeKinds);
    });

    test('the weekly checks say what they found (N.232)', () {
      final score = adminNoticePush(
        _notice(
          'score_check',
          details: {
            'estimates': [
              {'model': 'Honda CB650R', 'position': -9},
              {'model': 'Yamaha MT-07', 'position': 8},
            ],
            'bands': 1,
            'fast': 1,
            'seen_once': 0,
          },
        ),
      );
      expect(
        score['title'],
        '📊 A verificação das pontuações tem 4 pontos a ver',
      );
      expect(
        score['body'],
        [
          'Honda CB650R: as vendas prováveis pediam 9 % acima da estimativa',
          'Yamaha MT-07: as vendas prováveis pediam 8 % abaixo da estimativa',
          'Deal Score: 1 faixa vende menos do que a de baixo',
          'Os bons negócios saem no próprio dia: a recolha encontra-os tarde',
          'O relatório está no resumo do Score check, no GitHub.',
        ].join('\n'),
      );
      final spelling = adminNoticePush(
        _notice(
          'spelling_check',
          details: {
            'count': 3,
            'words': [
              {'word': 'e cluch', 'correction': 'e clutch', 'ads': 4},
            ],
          },
        ),
        language: .english,
      );
      expect(spelling['title'], '✏️ 3 misspelt rule words');
      expect(
        spelling['body'],
        [
          '“e cluch” for “e clutch”: 4 listings',
          'And 2 more.',
          "Add the spelling to the rule; the report is in the Spelling check "
              "run's summary on GitHub.",
        ].join('\n'),
      );
      expect(spelling['url'], '/#/collection-status');
    });

    test(
      "the app's new errors: how many and how often, never the text (N.234)",
      () {
        final errors = adminNoticePush(
          _notice(
            'app_errors',
            details: {
              'errors': 2,
              'times': 7,
              'message': 'Text a visitor could write',
            },
          ),
        );
        expect(errors['title'], '🐞 2 erros novos na app');
        expect(
          errors['body'],
          [
            'Aconteceram 7 vezes.',
            'Veja-os em Estado da recolha, em Erros da app.',
          ].join('\n'),
        );
        expect(errors['url'], '/#/collection-status');
        final one = adminNoticePush(
          _notice('app_errors', details: {'errors': 1, 'times': 1}),
          language: .english,
        );
        expect(one['title'], '🐞 1 new error in the app');
        expect(
          one['body'],
          'They happened 1 time.\nSee them in Collection status, under App errors.',
        );
      },
    );

    test('missing details read as "?"; an unknown kind is its name', () {
      expect(
        adminNoticePush(_notice('collection_stopped'))['title'],
        contains('últimas ? h'),
      );
      expect(adminNoticePush(_notice('other'))['title'], 'other');
    });
  });

  group('sendAdminNotices', () {
    test('pushes every notice to every admin, then marks it sent', () async {
      final store = _Store(
        [_notice('collection_resumed'), _notice('listings_pruned', id: 2)],
        admins: ['a1', 'en'],
        devices: {
          'a1': [_device('d1')],
          'en': [_device('d2')],
        },
      );
      final push = _Push();
      final result = await sendAdminNotices(store, push, now: _now);
      expect(result, (notices: 2, sent: 4));
      expect(store.marked, [1, 2]);
      expect(push.sent.map((m) => m['language']), ['pt', 'en', 'pt', 'en']);
    });

    test('waits when every device failed, up to a day', () async {
      final store = _Store(
        [
          _notice('collection_resumed'),
          _notice('collection_resumed', id: 2, age: const Duration(hours: 24)),
        ],
        devices: {
          'a1': [_device('d1')],
        },
      );
      final result = await sendAdminNotices(
        store,
        _Push(failing: {'d1'}),
        now: _now,
      );
      expect(result, (notices: 1, sent: 0));
      expect(store.marked, [2], reason: 'a day old: given up');
    });

    test('with no admin device, nothing to wait for', () async {
      final store = _Store([_notice('tax_tables')]);
      expect(await sendAdminNotices(store, _Push(), now: _now), (
        notices: 1,
        sent: 0,
      ));
      expect(store.marked, [1]);
    });

    test('nothing waiting: the admins are not even read', () async {
      final store = _Store(const [], admins: const []);
      expect(await sendAdminNotices(store, _Push()), (notices: 0, sent: 0));
    });
  });
}
