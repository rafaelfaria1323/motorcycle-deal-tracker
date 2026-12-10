import 'package:collector/collector.dart';
import 'package:test/test.dart';

class _Store implements PushStore {
  _Store(this.reminders, {this.devices = const {}});

  final List<BikeReminder> reminders;
  final Map<String, List<PushTarget>> devices;
  final marked = <String, List<String>>{};
  DateTime? askedAt;

  @override
  Future<List<BikeReminder>> pendingBikeReminders(DateTime at) async {
    askedAt = at;
    return reminders;
  }

  @override
  Future<void> markBikeReminded(String bikeId, List<String> reminders) async =>
      (marked[bikeId] ??= []).addAll(reminders);

  @override
  Future<Map<String, Set<String>>> mutedNotifications(
    List<String> userIds,
  ) async => {};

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

BikeReminder _job(
  String job, {
  String user = 'u1',
  String bike = 'b1',
  int? inKm,
  int? inDays,
}) => BikeReminder(
  userId: user,
  bikeId: bike,
  brand: 'Yamaha',
  model: 'MT-07',
  reminder: '$job:$inKm:$inDays',
  job: job,
  inKm: inKm,
  inDays: inDays,
);

BikeReminder _registration({
  String user = 'u1',
  String bike = 'b1',
  int inDays = 4,
}) => BikeReminder(
  userId: user,
  bikeId: bike,
  brand: 'Yamaha',
  model: 'MT-07',
  reminder: inDays > 0 ? 'registration:week' : 'registration:day',
  job: 'registration',
  inDays: inDays,
  deadline: DateTime(2027, 1, 19),
);

PushTarget _device(String endpoint) =>
    PushTarget(endpoint: endpoint, p256dh: 'k', auth: 'a');

void main() {
  test('a row of pending_bike_reminders', () {
    final r = BikeReminder.fromRow({
      'user_id': 'u1',
      'bike_id': 'b1',
      'brand': 'Yamaha',
      'model': 'MT-07',
      'year': 2020,
      'reminder': 'registration:week',
      'job': 'registration',
      'in_km': null,
      'in_days': 4,
      'deadline': '2027-01-19',
    });
    expect(r.registration, isTrue);
    expect(r.bike, 'Yamaha MT-07');
    expect(r.inDays, 4);
    expect(r.deadline, DateTime(2027, 1, 19));
    final job = BikeJobDue.fromRow({
      'user_id': 'u1',
      'bike_id': 'b1',
      'brand': 'Honda',
      'model': 'CB650R',
      'job': 'tyres',
    });
    expect(job.bike, 'Honda CB650R');
  });

  group('the maintenance push', () {
    test("each job and what is left; opens the bike's maintenance", () {
      expect(
        maintenancePush([
          _job('service', inKm: 400, inDays: 17),
          _job('tyres', inKm: 1200, inDays: 1478),
          _job('brake_fluid', inDays: 1),
          _job('chain', inKm: 0),
        ]),
        {
          'title': '🔧 A sua Yamaha MT-07: manutenção a marcar',
          'body':
              'Revisão: faltam 400 km ou 17 dias\n'
              'Pneus: faltam 1 200 km\n'
              'Líquido dos travões: falta 1 dia\n'
              'Kit de transmissão: já',
          'url': '/#/my-bike/maintenance?owned=b1',
          'tag': 'bike-maintenance-b1',
          'language': 'pt',
        },
      );
      expect(
        maintenancePush([
          _job('valve_check', inKm: 2500),
          _job('brake_fluid', inDays: 300),
          _job('service', inDays: 0),
        ], language: .english)['body'],
        'Valve check: 2,500 km to go\n'
        'Brake fluid: 300 days to go\n'
        'Service: due now',
      );
    });
  });

  group('the registration push', () {
    test('the week before, then on the day', () {
      expect(registrationPush(_registration()), {
        'title': '📋 Registo da sua Yamaha MT-07 em seu nome',
        'body':
            'Faltam 4 dias para o prazo (19/01/2027): peça o registo online '
            'ou num balcão do Registo Automóvel e marque-o em "Depois da '
            'compra".',
        'url': '/#/my-bike',
        'tag': 'bike-registration-b1',
        'language': 'pt',
      });
      expect(
        registrationPush(_registration(inDays: 1))['body'],
        startsWith('Falta 1 dia para o prazo'),
      );
      expect(
        registrationPush(_registration(inDays: 0), language: .english),
        containsPair(
          'body',
          "The deadline is 19/01/2027: if you haven't asked for it yet, do "
              "it now (after it there's a fine) and tick it in \"After "
              'buying".',
        ),
      );
    });
  });

  group('remindBikes', () {
    test('without Web Push nothing is read', () async {
      final store = _Store([_job('service', inKm: 0)]);
      expect(await remindBikes(store, null, DateTime.utc(2027)), (
        reminded: 0,
        sent: 0,
      ));
      expect(store.askedAt, isNull);
    });

    test(
      "one push per bike's jobs, one for its registration; marked",
      () async {
        final at = DateTime.utc(2027, 1, 15, 12);
        final store = _Store(
          [
            _job('service', inKm: 400),
            _job('tyres', inKm: 400),
            _registration(),
            _job('chain', user: 'en', bike: 'b2', inKm: 0),
          ],
          devices: {
            'u1': [_device('d1')],
            'en': [_device('d2')],
          },
        );
        final push = _Push();
        expect(await remindBikes(store, push, at), (reminded: 3, sent: 3));
        expect(store.askedAt, at);
        expect(store.marked, {
          'b1': ['service:400:null', 'tyres:400:null', 'registration:week'],
          'b2': ['chain:0:null'],
        });
        expect(push.sent.map((m) => m['tag']), [
          'bike-maintenance-b1',
          'bike-registration-b1',
          'bike-maintenance-b2',
        ]);
        expect(push.sent.last['language'], 'en');
      },
    );

    test('no device: marked; every device failed: waits', () async {
      final store = _Store(
        [
          _job('service', inKm: 0),
          _job('service', user: 'u2', bike: 'b2', inKm: 0),
        ],
        devices: {
          'u2': [_device('bad')],
        },
      );
      expect(
        await remindBikes(store, _Push(failing: {'bad'}), DateTime.utc(2027)),
        (reminded: 1, sent: 0),
      );
      expect(store.marked.keys, ['b1']);
    });
  });

  test('bike_reminder is a kind an account can turn off', () {
    expect(notificationKinds, contains('bike_reminder'));
  });
}
