import 'package:collector/collector.dart';
import 'package:test/test.dart';

class _Store implements PushStore {
  _Store(this.questions, {this.devices = const {}});

  final List<BoughtQuestion> questions;
  final Map<String, List<PushTarget>> devices;
  final marked = <String>[];
  DateTime? askedAt;

  @override
  Future<List<BoughtQuestion>> pendingBoughtQuestions(DateTime at) async {
    askedAt = at;
    return questions;
  }

  @override
  Future<void> markBoughtAsked(BoughtQuestion question) async =>
      marked.add(question.listingId);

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

BoughtQuestion _question({
  String user = 'u1',
  String listing = 'l1',
  double? price = 6500,
}) => BoughtQuestion(
  userId: user,
  listingId: listing,
  brand: 'Yamaha',
  model: 'MT-07',
  year: 2021,
  price: price,
);

PushTarget _device(String endpoint) =>
    PushTarget(endpoint: endpoint, p256dh: 'k', auth: 'a');

void main() {
  group('the question (N.233)', () {
    test('the bike, why, and a tap opens the filled-in form', () {
      expect(boughtQuestionPush(_question()), {
        'title': '🔑 Comprou a Yamaha MT-07?',
        'body':
            'Yamaha MT-07 2021 · 6 500 €\n'
            'O anúncio saiu depois da sua visita. Se a comprou, guarde-a em '
            '«A minha mota»: fica com o valor e a manutenção.',
        'url': '/#/deals/l1?bought=1',
        'tag': 'bought-l1',
        'language': 'pt',
      });
    });

    test('in English, without a price', () {
      final message = boughtQuestionPush(
        _question(price: null),
        language: .english,
      );
      expect(message['title'], '🔑 Did you buy the Yamaha MT-07?');
      expect(
        message['body'],
        'Yamaha MT-07 2021\n'
        'The listing came down after your viewing. If you bought it, keep it '
        'in My bike for its value and servicing.',
      );
    });

    test('read from the database row', () {
      final question = BoughtQuestion.fromRow({
        'user_id': 'u1',
        'listing_id': 'l1',
        'brand': 'Honda',
        'model': 'CB650R',
        'year': null,
        'price': 7200.5,
      });
      expect(
        (question.brand, question.model, question.year, question.price),
        ('Honda', 'CB650R', null, 7200.5),
      );
    });
  });

  group('askBought', () {
    test('each owner in its language; sent ones are marked', () async {
      final store = _Store(
        [_question(), _question(user: 'en', listing: 'l2')],
        devices: {
          'u1': [_device('https://p/u1')],
          'en': [_device('https://p/en')],
        },
      );
      final push = _Push();
      final at = DateTime.utc(2026, 11, 14, 12);

      expect(await askBought(store, push, at), (asked: 2, sent: 2));
      expect(store.askedAt, at);
      expect(store.marked, ['l1', 'l2']);
      expect(push.sent.map((m) => m['language']), ['pt', 'en']);
    });

    test('with the visit reminders off: marked, not pushed', () async {
      final store = _Store(
        [_question()],
        devices: {
          'u1': [_device('https://p/u1')],
        },
      )..muted['u1'] = {'visit_reminder'};
      final push = _Push();

      expect(await askBought(store, push, DateTime.utc(2026)), (
        asked: 1,
        sent: 0,
      ));
      expect(store.marked, ['l1']);
      expect(push.sent, isEmpty);
    });

    test('every device failed: asked again by the next run', () async {
      final store = _Store(
        [_question()],
        devices: {
          'u1': [_device('https://p/u1')],
        },
      );
      final push = _Push(failing: {'https://p/u1'});

      expect(await askBought(store, push, DateTime.utc(2026)), (
        asked: 0,
        sent: 0,
      ));
      expect(store.marked, isEmpty);
    });

    test('no device: marked, nothing to wait for', () async {
      final store = _Store([_question()]);

      expect(await askBought(store, _Push(), DateTime.utc(2026)), (
        asked: 1,
        sent: 0,
      ));
      expect(store.marked, ['l1']);
    });

    test('without Web Push nothing is read', () async {
      final store = _Store([_question()]);

      expect(await askBought(store, null, DateTime.utc(2026)), (
        asked: 0,
        sent: 0,
      ));
      expect(store.askedAt, isNull);
    });
  });
}
