import 'package:collector/collector.dart';
import 'package:test/test.dart';

PendingAlert alert(String type, {double? oldPrice, double? newPrice}) =>
    PendingAlert(
      alertId: 'a1',
      type: type,
      brand: 'Yamaha',
      model: 'MT-07',
      url: 'https://www.standvirtual.com/motos/anuncio/x.html',
      oldPrice: oldPrice,
      newPrice: newPrice,
      year: 2024,
      mileage: 5000,
      price: 6800,
      dealScore: 87,
      location: 'Viseu',
    );

class _Store implements PushStore, SummaryStore {
  _Store(this.pending);

  final List<PendingAlert> pending;
  List<String>? notified;
  Map<String, List<PushTarget>> devices = const {};
  List<String> forgotten = const [];
  List<String> used = const [];
  final summaries = <String, Map<String, Object?>>{};
  Map<String, NotificationLanguage> languages = const {};
  final languageLookups = <List<String>>[];
  bool failLanguages = false;

  /// The kinds each account turned off (N.207).
  final muted = <String, Set<String>>{};

  @override
  Future<Map<String, Set<String>>> mutedNotifications(
    List<String> userIds,
  ) async => {for (final user in userIds) user: ?muted[user]};

  @override
  Future<Map<String, NotificationLanguage>> accountLanguages(
    List<String> userIds,
  ) async {
    languageLookups.add(userIds);
    if (failLanguages) throw StateError('Language lookup failed');
    return {
      for (final user in userIds)
        user: languages[user] ?? NotificationLanguage.portuguese,
    };
  }

  @override
  Future<void> saveWeeklySummary(
    String userId,
    WeeklySummary summary,
    Map<String, Object?> json,
  ) async => summaries[userId] = json;

  @override
  Future<List<PendingAlert>> pendingNotifications({
    int limit = 20,
    DateTime? at,
  }) async {
    limits.add(limit);
    times.add(at);
    return pending;
  }

  final limits = <int>[];
  final times = <DateTime?>[];

  @override
  Future<Map<String, List<PushTarget>>> pushTargets() async => devices;

  @override
  Future<void> forgetPushTargets(List<String> endpoints) async =>
      forgotten = endpoints;

  @override
  Future<void> markPushTargetsUsed(List<String> endpoints) async =>
      used = endpoints;

  @override
  Future<int> markNotified(List<String> alertIds) async {
    notified = alertIds;
    return alertIds.length;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Answers each device with [results] (by endpoint; sent otherwise).
class _Push implements WebPushSender {
  _Push([this.results = const {}]);

  final Map<String, PushResult> results;
  final sent = <(String, Map<String, Object?>)>[];

  @override
  Future<PushResult> send(
    PushTarget target,
    Map<String, Object?> message,
  ) async {
    sent.add((target.endpoint, message));
    return results[target.endpoint] ?? PushResult.sent;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

PushTarget _device(String endpoint) =>
    PushTarget(endpoint: endpoint, p256dh: 'k', auth: 'a');

final _now = DateTime.utc(2026, 10, 21, 12);

PendingAlert _withId(
  String id, {
  String user = 'u1',
  Duration age = Duration.zero,
  String? listing,
  String type = 'new_listing',
  int? score,
  double? oldPrice,
  double? newPrice,
}) => PendingAlert(
  alertId: id,
  createdAt: _now.subtract(age),
  userId: user,
  listingId: listing ?? 'l-$id',
  type: type,
  brand: 'Yamaha',
  model: 'R7',
  url: 'https://www.olx.pt/d/anuncio/$id.html',
  dealScore: score,
  oldPrice: oldPrice,
  newPrice: newPrice,
);

List<String> _titles(_Push push) => [
  for (final (_, message) in push.sent) message['title']! as String,
];

void main() {
  test('every pending alert is marked, with or without devices', () async {
    final store = _Store([_withId('a'), _withId('b', user: 'u2')])
      ..devices = {
        'u1': [_device('https://p/1')],
      };

    expect(await notifyPending(store, push: _Push(), now: _now), (
      alerts: 2,
      pushes: 1,
    ));
    expect(store.notified, ['a', 'b']);
    expect(store.limits, [pendingPerRun]);
    expect(pendingPerRun, 200, reason: 'up to 200 alerts a run');
    expect(store.times, [
      _now,
    ], reason: "quiet hours are judged at the run's time");
  });

  test(
    'a type its account turned off is marked, never pushed (N.207)',
    () async {
      final store =
          _Store([
              _withId('rise', type: 'price_increase'),
              _withId('new'),
              _withId('other', user: 'u2', type: 'price_increase'),
            ])
            ..devices = {
              'u1': [_device('https://p/1')],
              'u2': [_device('https://p/2')],
            }
            ..muted['u1'] = {'price_increase'};
      final push = _Push();

      expect(await notifyPending(store, push: push, now: _now), (
        alerts: 3,
        pushes: 2,
      ));
      expect(store.notified, containsAll(['rise', 'new', 'other']));
      expect(push.sent.map((sent) => sent.$1), [
        'https://p/1',
        'https://p/2',
      ], reason: "u1's rise is left out; u2 still gets its own");
      expect(push.sent.first.$2['title'], isNot(contains('📈')));
    },
  );

  test('without Web Push nothing is marked: the next run sends', () async {
    final store = _Store([_withId('a')]);
    expect(await notifyPending(store, now: _now), (alerts: 0, pushes: 0));
    expect(store.notified, isNull);
  });

  test('an alert no device got is tried again, for a day', () async {
    final store =
        _Store([
            _withId('fresh'),
            _withId('old', age: const Duration(hours: 25)),
          ])
          ..devices = {
            'u1': [_device('https://p/down')],
          };
    final push = _Push({'https://p/down': PushResult.failed});

    final result = await notifyPending(store, push: push, now: _now);

    expect(result, (alerts: 1, pushes: 0));
    expect(store.notified, ['old']);
    // The old one is old news: not pushed at all.
    expect(push.sent, hasLength(1));
  });

  test('a device whose push failed is not tried again this run', () async {
    final store = _Store([_withId('a'), _withId('b'), _withId('c')])
      ..devices = {
        'u1': [_device('https://p/down'), _device('https://p/up')],
        'u2': [_device('https://p/down2')],
      };
    store.pending.addAll([_withId('d', user: 'u2'), _withId('e', user: 'u2')]);
    final push = _Push({
      'https://p/down': PushResult.failed,
      'https://p/down2': PushResult.failed,
    });

    final result = await notifyPending(store, push: push, now: _now);

    expect(
      [for (final (endpoint, _) in push.sent) endpoint],
      [
        'https://p/down',
        'https://p/up',
        'https://p/up',
        'https://p/up',
        'https://p/down2',
      ],
    );
    // The other device got a, b and c; d and e reached no device and wait.
    expect(result, (alerts: 3, pushes: 3));
    expect(store.notified, unorderedEquals(['a', 'b', 'c']));
  });

  test('one device failing does not repeat it on the others', () async {
    final store = _Store([_withId('a')])
      ..devices = {
        'u1': [_device('https://p/down'), _device('https://p/up')],
      };
    final push = _Push({'https://p/down': PushResult.failed});

    expect(await notifyPending(store, push: push, now: _now), (
      alerts: 1,
      pushes: 1,
    ));
    expect(store.notified, ['a']);
  });

  test("each alert goes to its own account's devices", () async {
    final store = _Store([_withId('a'), _withId('b', user: 'u2')])
      ..devices = {
        'u1': [_device('https://p/1'), _device('https://p/2')],
        'u2': [_device('https://p/3')],
      };
    final push = _Push();

    final result = await notifyPending(store, push: push, now: _now);

    expect(result, (alerts: 2, pushes: 3));
    expect(
      [for (final (endpoint, _) in push.sent) endpoint],
      ['https://p/1', 'https://p/2', 'https://p/3'],
    );
    expect(push.sent.last.$2['url'], '/#/deals/l-b');
    expect(
      store.used,
      unorderedEquals(['https://p/1', 'https://p/2', 'https://p/3']),
    );
    expect(store.notified, ['a', 'b']);
  });

  test('each recipient receives the alert in their account language', () async {
    final store =
        _Store([
            _withId('a'),
            _withId('b', user: 'u2'),
            _withId('c', user: 'u2'),
          ])
          ..devices = {
            'u1': [_device('https://p/1')],
            'u2': [_device('fcm:english')],
          }
          ..languages = {'u2': NotificationLanguage.english};
    final push = _Push();

    expect(await notifyPending(store, push: push, now: _now), (
      alerts: 3,
      pushes: 3,
    ));
    expect(push.sent.first.$2['title'], '🆕 Novo anúncio: Yamaha R7');
    expect(push.sent.first.$2['language'], 'pt');
    expect(push.sent[1].$2['title'], '🆕 New listing: Yamaha R7');
    expect(push.sent[1].$2['language'], 'en');
    expect(push.sent.last.$2['url'], '/#/deals/l-b');
    expect(push.sent.last.$2['tag'], 'b');
    expect(store.languageLookups, [
      ['u1', 'u2'],
    ]);
  });

  test('a language lookup failure leaves every alert pending', () async {
    final store = _Store([_withId('a')])
      ..devices = {
        'u1': [_device('https://p/1')],
      }
      ..failLanguages = true;
    final push = _Push();
    await expectLater(
      notifyPending(store, push: push, now: _now),
      throwsStateError,
    );
    expect(push.sent, isEmpty);
    expect(store.notified, isNull);
    expect(store.used, isEmpty);
    expect(store.forgotten, isEmpty);
  });

  test('a device that no longer exists is forgotten and skipped', () async {
    final store = _Store([_withId('a'), _withId('b')])
      ..devices = {
        'u1': [_device('https://p/old'), _device('https://p/new')],
      };
    final push = _Push({'https://p/old': PushResult.gone});

    final result = await notifyPending(store, push: push, now: _now);

    expect(result.pushes, 2);
    expect(push.sent.where((s) => s.$1 == 'https://p/old'), hasLength(1));
    expect(store.forgotten, ['https://p/old']);
    expect(store.used, ['https://p/new']);
  });

  test('nothing pending: no device is read', () async {
    final store = _Store([]);
    expect(await notifyPending(store, push: _Push(), now: _now), (
      alerts: 0,
      pushes: 0,
    ));
    expect(store.notified, isNull);
  });

  test('one bike gets one notification a run, the strongest', () async {
    final store =
        _Store([
            _withId('new', listing: 'l1', score: 84),
            _withId('second search', listing: 'l1', score: 84),
            _withId('excellent', listing: 'l1', type: 'excellent_opportunity'),
          ])
          ..devices = {
            'u1': [_device('https://p/1')],
          };
    final push = _Push();

    expect(await notifyPending(store, push: push, now: _now), (
      alerts: 3,
      pushes: 1,
    ));
    expect(_titles(push), ['🔥 Excelente oportunidade: Yamaha R7']);
    expect(push.sent.single.$2['url'], '/#/deals/l1');
    expect(push.sent.single.$2['tag'], 'excellent');
    expect(
      store.notified,
      unorderedEquals(['new', 'second search', 'excellent']),
    );
  });

  test('an excellent opportunity brought by a drop shows the drop', () {
    final pushes = planAlertPushes([
      _withId(
        'drop',
        listing: 'l1',
        type: 'price_reduction',
        oldPrice: 7200,
        newPrice: 6800,
      ),
      _withId(
        'excellent',
        listing: 'l1',
        type: 'excellent_opportunity',
        newPrice: 6800,
      ),
    ], (_) => .portuguese);

    expect(pushes, hasLength(1));
    expect(pushes.single.alertIds, ['drop', 'excellent']);
    expect(
      pushes.single.message['title'],
      '🔥 Excelente oportunidade: Yamaha R7',
    );
    expect(pushes.single.message['body'], '7 200 € → 6 800 €');
  });

  test('only a drop shows as one on an excellent opportunity', () {
    final pushes = planAlertPushes([
      _withId(
        'back',
        listing: 'l1',
        type: 'back_on_market',
        oldPrice: 7200,
        newPrice: 6800,
      ),
      _withId(
        'excellent',
        listing: 'l1',
        type: 'excellent_opportunity',
        newPrice: 6800,
      ),
    ], (_) => .portuguese);

    expect(
      pushes.single.message['title'],
      '🔥 Excelente oportunidade: Yamaha R7',
    );
    expect(pushes.single.message['body'], '6 800 €');
  });

  test('a target price reached outranks a drop of the same bike', () {
    final pushes = planAlertPushes([
      _withId(
        'drop',
        listing: 'l1',
        type: 'price_reduction',
        oldPrice: 7200,
        newPrice: 6500,
      ),
      _withId(
        'target',
        listing: 'l1',
        type: 'target_price_reached',
        oldPrice: 6600,
        newPrice: 6500,
      ),
    ], (_) => .portuguese);

    expect(pushes.single.message['title'], '🎯 Chegou ao seu preço: Yamaha R7');
    expect(pushes.single.message['body'], '6 500 € (o seu preço: 6 600 €)');
  });

  test('up to four bikes each get their own, the best sent last', () async {
    final store =
        _Store([
            _withId('a', score: 60),
            _withId(
              'b',
              type: 'price_reduction',
              oldPrice: 7000,
              newPrice: 6500,
            ),
            _withId('c', score: 75),
            _withId('d', type: 'listing_removed'),
          ])
          ..devices = {
            'u1': [_device('https://p/1')],
          };
    final push = _Push();

    expect(await notifyPending(store, push: push, now: _now), (
      alerts: 4,
      pushes: 4,
    ));
    expect([for (final (_, m) in push.sent) m['tag']], ['d', 'a', 'c', 'b']);
  });

  test('past four bikes, the best three and one summary', () async {
    final store =
        _Store([
            _withId('new 1', score: 50),
            _withId('new 2', score: 90),
            _withId(
              'drop 1',
              type: 'price_reduction',
              oldPrice: 7000,
              newPrice: 6500,
            ),
            _withId('new 3', score: 70),
            _withId('gone', type: 'listing_removed'),
            _withId(
              'drop 2',
              type: 'price_reduction',
              oldPrice: 8000,
              newPrice: 7500,
            ),
            _withId('new 3 again', listing: 'l-new 3', score: 70),
            _withId('other account', user: 'u2'),
          ])
          ..devices = {
            'u1': [_device('https://p/1')],
            'u2': [_device('https://p/2')],
          };
    final push = _Push();

    expect(await notifyPending(store, push: push, now: _now), (
      alerts: 8,
      pushes: 5,
    ));
    final summary = push.sent.first.$2;
    expect(summary, {
      'title': '🔔 Mais 3 alertas',
      'body': '2 anúncios novos · 1 anúncio removido',
      'url': '/#/alerts',
      'tag': 'alerts-summary',
      'language': 'pt',
    });
    // Drops outrank new listings; among new listings, the higher score.
    expect(
      [for (final (_, m) in push.sent.skip(1)) m['tag']],
      ['new 2', 'drop 2', 'drop 1', 'other account'],
    );
    expect(store.notified, hasLength(8));
  });

  test('a summary no device took leaves its alerts pending', () async {
    final store =
        _Store([
            for (final id in ['a', 'b', 'c', 'd', 'e']) _withId(id),
          ])
          ..devices = {
            'u1': [_device('https://p/down')],
          };
    final push = _Push({'https://p/down': PushResult.failed});

    expect(await notifyPending(store, push: push, now: _now), (
      alerts: 0,
      pushes: 0,
    ));
    expect(push.sent.single.$2['tag'], 'alerts-summary');
    expect(store.notified, isEmpty);
  });

  test('the summary speaks the account language and names every kind', () {
    final message = alertsSummaryMessage([
      'new_listing',
      'listing_removed',
      'back_on_market',
      'excellent_opportunity',
      'target_price_reached',
      'price_reduction',
      'price_increase',
      'new_listing',
      'other',
    ], language: .english);
    expect(message['title'], '🔔 9 more alerts');
    expect(
      message['body'],
      '1 at your target price · 1 excellent opportunity · '
      '1 back on the market · 1 price drop · 1 price rise · '
      '2 new listings · 1 listing removed · 1 alert',
    );
    expect(message['language'], 'en');
    expect(
      alertsSummaryMessage([
        'back_on_market',
        'back_on_market',
        'target_price_reached',
      ])['body'],
      '1 chegou ao seu preço · 2 voltaram ao mercado',
    );
    expect(
      alertsSummaryMessage([
        'excellent_opportunity',
        'excellent_opportunity',
        'other',
        'other',
      ])['body'],
      '2 excelentes oportunidades · 2 alertas',
    );
  });

  test('euros groups thousands', () {
    expect(euros(6800), '6 800 €');
    expect(euros(12500.4), '12 500 €');
    expect(euros(950), '950 €');
    expect(euros(-123), '-123 €');
    expect(euros(-1234), '-1 234 €');
  });

  test('a new listing shows price, facts and score', () {
    expect(pushMessage(alert('new_listing', newPrice: 6800)), {
      'title': '🆕 Novo anúncio: Yamaha MT-07 2024',
      'body': '6 800 €\n5 000 km · Viseu · Pontuação 87',
      'url': 'https://www.standvirtual.com/motos/anuncio/x.html',
      'tag': 'a1',
      'language': 'pt',
    });
  });

  test('an alert says when the bike is in the person\'s colour', () {
    PendingAlert inColour(String type) => PendingAlert.fromRow({
      'alert_id': 'a2',
      'type': type,
      'brand': 'Yamaha',
      'model': 'MT-07',
      'url': 'https://x',
      'price': 6800,
      'my_colour': true,
    });
    expect(
      pushMessage(inColour('new_listing'))['title'],
      '🆕 Novo anúncio na sua cor: Yamaha MT-07',
    );
    final drop = pushMessage(inColour('price_reduction'));
    expect(drop['title'], '📉 Baixa de preço: Yamaha MT-07');
    expect(drop['body'], '6 800 €\nNa sua cor');
    expect(
      pushMessage(alert('new_listing', newPrice: 6800))['body'],
      isNot(contains('cor')),
    );
  });

  test('back on the market shows the new price and the earlier one', () {
    final message = pushMessage(
      alert('back_on_market', oldPrice: 7200, newPrice: 6800),
    );
    expect(message['title'], '🔁 Voltou ao mercado: Yamaha MT-07 2024');
    expect(message['body'], startsWith('6 800 € (antes 7 200 €)\n'));
  });

  test('a target price reached shows the price and the target', () {
    final message = pushMessage(
      alert('target_price_reached', oldPrice: 6600, newPrice: 6500),
    );
    expect(message['title'], '🎯 Chegou ao seu preço: Yamaha MT-07 2024');
    expect(message['body'], startsWith('6 500 € (o seu preço: 6 600 €)\n'));
  });

  test('the push message opens the listing in the app', () {
    final message = pushMessage(
      PendingAlert(
        alertId: 'a9',
        type: 'price_reduction',
        brand: 'Yamaha',
        model: 'MT-07',
        url: 'https://www.olx.pt/d/anuncio/x.html',
        listingId: 'l9',
        oldPrice: 7200,
        newPrice: 6800,
        year: 2024,
        mileage: 5000,
        location: 'Viseu',
        dealScore: 87,
      ),
    );
    expect(message, {
      'title': '📉 Baixa de preço: Yamaha MT-07 2024',
      'body': '7 200 € → 6 800 €\n5 000 km · Viseu · Pontuação 87',
      'url': '/#/deals/l9',
      'tag': 'a9',
      'language': 'pt',
    });
  });

  test('a removed listing shows no score', () {
    final message = pushMessage(alert('listing_removed', newPrice: 6800));
    expect(message['body'], isNot(contains('Pontuação')));
  });

  test('each weekly summary is kept and sent to its own devices', () async {
    final store = _Store([])
      ..devices = {
        'u1': [_device('https://p/1')],
        'u2': [_device('https://p/2')],
      };
    final push = _Push();
    final until = DateTime.utc(2026, 10, 19, 8);
    final week = buildWeeklySummary(
      listings: const [],
      history: const [],
      until: until,
    );

    final result = await sendWeeklySummaries(store, store, push, {
      'u1': week,
      'u3': week,
    });

    expect(result, (accounts: 2, devices: 1, sent: 1));
    expect(store.summaries.keys, ['u1', 'u3']);
    expect(store.summaries['u1']!['new'], 0);
    expect(push.sent.single.$1, 'https://p/1');
    expect(push.sent.single.$2['url'], '/#/summary');
    expect(store.languageLookups, [
      ['u1', 'u3'],
    ]);
  });

  test(
    'weekly summaries keep language-neutral data and localize each push',
    () async {
      final store = _Store([])
        ..devices = {
          'u1': [_device('https://p/1')],
          'u2': [_device('https://p/2')],
        }
        ..languages = {'u2': NotificationLanguage.english};
      final push = _Push();
      final week = buildWeeklySummary(
        listings: const [],
        history: const [],
        until: DateTime.utc(2026, 10, 19, 8),
      );
      expect(
        await sendWeeklySummaries(store, store, push, {'u1': week, 'u2': week}),
        (accounts: 2, devices: 2, sent: 2),
      );
      expect(store.summaries['u1'], store.summaries['u2']);
      expect(push.sent.first.$2['title'], startsWith('📊 Resumo da semana'));
      expect(push.sent.last.$2['title'], startsWith('📊 Weekly summary'));
      expect(
        push.sent.last.$2['body'],
        '0 new listings · 0 price drops · 0 left the market',
      );
      expect(store.languageLookups, [
        ['u1', 'u2'],
      ]);
    },
  );

  test(
    'a summary turned off is kept, pushed only when asked (N.207)',
    () async {
      final store = _Store([])
        ..devices = {
          'u1': [_device('https://p/1')],
        }
        ..muted['u1'] = {'weekly_summary'};
      final push = _Push();
      final week = buildWeeklySummary(
        listings: const [],
        history: const [],
        until: DateTime.utc(2026, 10, 19, 8),
      );
      expect(await sendWeeklySummaries(store, store, push, {'u1': week}), (
        accounts: 1,
        devices: 0,
        sent: 0,
      ));
      expect(store.summaries.keys, ['u1']);
      expect(push.sent, isEmpty);
      expect(
        await sendWeeklySummaries(store, store, push, {
          'u1': week,
        }, asked: true),
        (accounts: 1, devices: 1, sent: 1),
      );
    },
  );

  test(
    'a language outage prevents pushes without losing weekly data',
    () async {
      final store = _Store([])..failLanguages = true;
      final push = _Push();
      final week = buildWeeklySummary(
        listings: const [],
        history: const [],
        until: DateTime.utc(2026, 10, 19, 8),
      );
      await expectLater(
        sendWeeklySummaries(store, store, push, {'u1': week, 'u2': week}),
        throwsStateError,
      );
      expect(store.summaries.keys, ['u1', 'u2']);
      expect(push.sent, isEmpty);
    },
  );
}
