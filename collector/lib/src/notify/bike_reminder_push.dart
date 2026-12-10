import '../store/push_store.dart';
import 'notification_text.dart';
import 'push_test.dart';
import 'web_push.dart';

/// A reminder of an account's own bike (N.230): a maintenance job due or
/// in its last tenth, or the registration in the buyer's name near its
/// deadline (`pending_bike_reminders`).
class const BikeReminder({
  required final String userId,
  required final String bikeId,
  required final String brand,
  required final String model,

  /// What is marked once pushed ("service:10000:2027-02-01",
  /// "registration:week").
  required final String reminder,

  /// The job (`owned_bike_services.job`) or "registration".
  required final String job,

  /// The km left (0: due); null for a job that goes by time alone.
  final int? inKm,

  /// The days left (0: due or past); null for a job that goes by km alone.
  final int? inDays,

  /// The registration's last day.
  final DateTime? deadline,
}) {
  /// A row of `pending_bike_reminders`.
  factory BikeReminder.fromRow(Map<String, dynamic> row) => BikeReminder(
    userId: row['user_id'] as String,
    bikeId: row['bike_id'] as String,
    brand: row['brand'] as String,
    model: row['model'] as String,
    reminder: row['reminder'] as String,
    job: row['job'] as String,
    inKm: (row['in_km'] as num?)?.toInt(),
    inDays: (row['in_days'] as num?)?.toInt(),
    deadline: switch (row['deadline']) {
      final String day => DateTime.parse(day),
      _ => null,
    },
  );

  bool get registration => job == 'registration';

  String get bike => '$brand $model';
}

/// A job due or near of an account's own bike, for the Monday summary
/// (`owned_bike_jobs_due`).
class const BikeJobDue({
  required final String userId,
  required final String bikeId,
  required final String bike,
  required final String job,
}) {
  factory BikeJobDue.fromRow(Map<String, dynamic> row) => BikeJobDue(
    userId: row['user_id'] as String,
    bikeId: row['bike_id'] as String,
    bike: '${row['brand']} ${row['model']}',
    job: row['job'] as String,
  );
}

/// Days left are told as days under this many, as the bike's card does.
const _daysShown = 60;

/// "faltam 400 km ou 17 dias", "já": the km left, and the days when they
/// are few.
String _left(BikeReminder r, NotificationLanguage language) {
  if (r.inKm == 0 || r.inDays == 0) return language.maintenanceDueNow;
  final km = r.inKm;
  final days = r.inDays;
  return language.maintenanceLeft(
    km: km == null ? null : '${language.number(km)} km',
    days: days != null && (km == null || days < _daysShown) ? days : null,
  );
}

String _day(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/'
    '${d.month.toString().padLeft(2, '0')}/${d.year}';

/// One bike's maintenance reminders in one notification: each job and
/// what is left of it; a tap opens the bike's maintenance.
Map<String, Object?> maintenancePush(
  List<BikeReminder> jobs, {
  NotificationLanguage language = .portuguese,
}) {
  final first = jobs.first;
  return {
    'title': language.maintenanceTitle(first.bike),
    'body': [
      for (final job in jobs)
        '${language.jobName(job.job)}: ${_left(job, language)}',
    ].join('\n'),
    'url':
        '/#/my-bike/maintenance?owned=${Uri.encodeQueryComponent(first.bikeId)}',
    'tag': 'bike-maintenance-${first.bikeId}',
    'language': language.code,
  };
}

/// The registration's reminder: the week before its deadline, then on it
/// (or in the days after, when it is still not ticked).
Map<String, Object?> registrationPush(
  BikeReminder reminder, {
  NotificationLanguage language = .portuguese,
}) {
  final deadline = _day(reminder.deadline!);
  return {
    'title': language.registrationTitle(reminder.bike),
    'body': switch (reminder.inDays) {
      final days? when days > 0 => language.registrationSoon(days, deadline),
      _ => language.registrationDue(deadline),
    },
    'url': '/#/my-bike',
    'tag': 'bike-registration-${reminder.bikeId}',
    'language': language.code,
  };
}

/// Pushes the reminders due at [at] (the run's time): one notification
/// per bike for its jobs, one for its registration. Marked once a device
/// took it, or when the account has no device (they are on the bike's
/// card anyway); when every device failed the next run tries again.
/// Without Web Push ([push] null) nothing is read: they wait.
Future<({int reminded, int sent})> remindBikes(
  PushStore store,
  WebPushSender? push,
  DateTime at,
) async {
  if (push == null) return (reminded: 0, sent: 0);
  final reminders = await store.pendingBikeReminders(at);
  final groups = <(String, bool), List<BikeReminder>>{};
  for (final r in reminders) {
    groups.putIfAbsent((r.bikeId, r.registration), () => []).add(r);
  }
  var reminded = 0;
  var sent = 0;
  for (final MapEntry(key: (bike, registration), value: group)
      in groups.entries) {
    final result = await pushToUsers(
      store,
      push,
      [group.first.userId],
      (_, language) => registration
          ? registrationPush(group.first, language: language)
          : maintenancePush(group, language: language),
      kind: 'bike_reminder',
    );
    sent += result.sent;
    if (result.devices == 0 || result.sent > 0) {
      await store.markBikeReminded(bike, [for (final r in group) r.reminder]);
      reminded++;
    }
  }
  return (reminded: reminded, sent: sent);
}

/// The Monday summary's line (N.230): each bike with jobs due or near,
/// "🔧 A marcar: Yamaha MT-07 (revisão, pneus)"; null without any.
String? bikeJobsLine(
  List<BikeJobDue> jobs, {
  NotificationLanguage language = .portuguese,
}) {
  if (jobs.isEmpty) return null;
  final byBike = <String, (String, List<String>)>{};
  for (final j in jobs) {
    byBike
        .putIfAbsent(j.bikeId, () => (j.bike, []))
        .$2
        .add(language.jobName(j.job).toLowerCase());
  }
  return language.maintenanceToBook(
    [for (final (bike, names) in byBike.values) '$bike (${names.join(', ')})']
        .join('; '),
  );
}
