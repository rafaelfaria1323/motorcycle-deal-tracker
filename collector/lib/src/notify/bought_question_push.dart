import '../store/push_store.dart';
import 'notification_text.dart';
import 'push_test.dart';
import 'web_push.dart';

/// A favourite visited in the last days whose ad then came down (N.233):
/// the bike, to ask its owner whether they bought it.
class const BoughtQuestion({
  required final String userId,
  required final String listingId,
  required final String brand,
  required final String model,
  final int? year,
  final double? price,
}) {
  /// A row of `pending_bought_questions`.
  factory BoughtQuestion.fromRow(Map<String, dynamic> row) => BoughtQuestion(
    userId: row['user_id'] as String,
    listingId: row['listing_id'] as String,
    brand: row['brand'] as String,
    model: row['model'] as String,
    year: (row['year'] as num?)?.toInt(),
    price: (row['price'] as num?)?.toDouble(),
  );
}

/// The question: the bike, that its ad came down after the visit, and
/// what keeping it in "A minha mota" gives; a tap opens the ad's
/// "Comprou esta mota?" form, filled in from the ad.
Map<String, Object?> boughtQuestionPush(
  BoughtQuestion question, {
  NotificationLanguage language = .portuguese,
}) {
  final bike = [
    [
      question.brand,
      question.model,
      if (question.year case final year?) '$year',
    ].join(' '),
    if (question.price case final price?) language.currency(price),
  ].join(' · ');
  return {
    'title': language.boughtTitle('${question.brand} ${question.model}'),
    'body': '$bike\n${language.boughtBody}',
    'url': '/#/deals/${question.listingId}?bought=1',
    'tag': 'bought-${question.listingId}',
    'language': language.code,
  };
}

/// Asks, at [at] (the run's time), the owners of the visited favourites
/// whose ads came down whether they bought the bike. A question is marked
/// asked once a device took it, or when the account has no device; when
/// every device failed the next run asks again. Muting the visit
/// reminders mutes it too: it follows the visit. Without Web Push ([push]
/// null) nothing is read: they wait.
Future<({int asked, int sent})> askBought(
  PushStore store,
  WebPushSender? push,
  DateTime at,
) async {
  if (push == null) return (asked: 0, sent: 0);
  final questions = await store.pendingBoughtQuestions(at);
  var asked = 0;
  var sent = 0;
  for (final question in questions) {
    final result = await pushToUsers(
      store,
      push,
      [question.userId],
      (_, language) => boughtQuestionPush(question, language: language),
      kind: 'visit_reminder',
    );
    sent += result.sent;
    if (result.devices == 0 || result.sent > 0) {
      await store.markBoughtAsked(question);
      asked++;
    }
  }
  return (asked: asked, sent: sent);
}
