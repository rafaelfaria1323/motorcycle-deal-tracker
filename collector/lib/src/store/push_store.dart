import 'package:supabase/supabase.dart';

import '../../collector.dart';
import 'store_support.dart';

/// The accounts and what is pushed to them: alerts waiting, devices,
/// languages, admins, the answers to their requests, and the keys the
/// pushes and the database's account calls use.
class PushStore(final SupabaseClient _client) {
  /// Alerts of real accounts not pushed yet, oldest first. With [at],
  /// those of accounts in their quiet hours then are left out (they wait).
  Future<List<PendingAlert>> pendingNotifications({
    int limit = 20,
    DateTime? at,
  }) async {
    final rows = await _client.rpc<Object?>(
      'pending_notifications',
      params: {
        'p_limit': limit,
        if (at != null) 'p_at': at.toUtc().toIso8601String(),
      },
    ) as List<dynamic>;
    return [
      for (final row in rows) PendingAlert.fromRow(row as Map<String, dynamic>),
    ];
  }

  /// Complete preferences for these recipients. Only an absent row means
  /// Portuguese; a failed lookup must leave notifications pending.
  Future<Map<String, NotificationLanguage>> accountLanguages(
    List<String> userIds,
  ) async {
    final users = userIds.toSet().toList();
    final languages = {
      for (final user in users) user: NotificationLanguage.portuguese,
    };
    // Keep the filter below URL limits, even for a large summary batch.
    const batchSize = 100;
    for (var start = 0; start < users.length; start += batchSize) {
      final rows = await _client
          .from('account_languages')
          .select('user_id, language')
          .inFilter('user_id', users.skip(start).take(batchSize).toList());
      for (final row in rows) {
        languages[row['user_id'] as String] = NotificationLanguage.fromCode(
          row['language'] as String,
        );
      }
    }
    return languages;
  }

  /// The kinds of notification each of [userIds] turned off
  /// (`notification_preferences`, N.207); an account without a row has
  /// none. A failed lookup throws, so nothing is sent rather than a muted
  /// kind.
  Future<Map<String, Set<String>>> mutedNotifications(
    List<String> userIds,
  ) async {
    final users = userIds.toSet().toList();
    final muted = <String, Set<String>>{};
    const batchSize = 100;
    for (var start = 0; start < users.length; start += batchSize) {
      final rows = await _client
          .from('notification_preferences')
          .select('user_id, muted')
          .inFilter('user_id', users.skip(start).take(batchSize).toList());
      for (final row in rows) {
        muted[row['user_id'] as String] = {
          for (final kind in row['muted'] as List<dynamic>) kind as String,
        };
      }
    }
    return muted;
  }

  /// Who asked for every photo of [ids] examined, for those now done
  /// (`photo_exam_answers`).
  Future<List<PhotoExamAnswer>> photoExamAnswers(List<String> ids) async {
    if (ids.isEmpty) return const [];
    final rows = await _client.rpc<List<dynamic>>(
      'photo_exam_answers',
      params: {'p_listings': ids},
    );
    return [
      for (final row in rows)
        PhotoExamAnswer.fromRow(row as Map<String, dynamic>),
    ];
  }

  /// Lets the database call Supabase Auth's admin API (accounts made from
  /// invites in the app) with this run's address and key; stored in the
  /// Vault, only when they changed.
  Future<void> storeServiceAccess(String url, String key) async {
    await _client.rpc<Object?>(
      'store_service_access',
      params: {'p_url': url, 'p_key': key},
    );
  }

  /// Our Web Push key pair; made and stored on the first run.
  Future<VapidKeys> pushKeys() async {
    Future<VapidKeys?> read() async {
      final rows = await _client.rpc<Object?>('push_keys') as List<dynamic>;
      if (rows.isEmpty) return null;
      final row = rows.first as Map<String, dynamic>;
      return VapidKeys.fromBase64(
        row['private_key'] as String,
        row['public_key'] as String,
      );
    }

    final stored = await read();
    if (stored != null) return stored;
    final keys = VapidKeys.generate();
    await _client.rpc<Object?>(
      'store_push_keys',
      params: {
        'p_public_key': keys.publicBase64,
        'p_private_key': keys.privateBase64,
      },
    );
    // Another run may have stored its pair first: use the stored one.
    return await read() ?? keys;
  }

  /// Every account's devices, by account. Read page by page: one read
  /// stops at the API's row limit without saying so, and a device past it
  /// would be taken for none (N.153).
  Future<Map<String, List<PushTarget>>> pushTargets() async {
    final rows = await readAllPages(
      (start, end) => _client
          .from('push_subscriptions')
          .select('endpoint, user_id, p256dh, auth')
          .order('endpoint', ascending: true)
          .range(start, end),
    );
    final byUser = <String, List<PushTarget>>{};
    for (final r in rows) {
      byUser
          .putIfAbsent(r['user_id'] as String, () => [])
          .add(
            PushTarget(
              endpoint: r['endpoint'] as String,
              p256dh: r['p256dh'] as String,
              auth: r['auth'] as String,
            ),
          );
    }
    return byUser;
  }

  /// A live listing for an example alert (the app's test notifications):
  /// the best Deal Score among [userId]'s models, or among all when the
  /// account follows none (or isn't given).
  Future<Map<String, dynamic>?> sampleListing(String? userId) async {
    final models = userId == null
        ? const <String>[]
        : [
            for (final r
                in await _client
                    .from('user_models')
                    .select('motorcycle_id')
                    .eq('user_id', userId)
                    .eq('tracked', true))
              r['motorcycle_id'] as String,
          ];
    var query = _client
        .from('listings')
        .select(
          'id, brand, model, url, year, mileage, price, deal_score, location',
        )
        .inFilter('status', ['active', 'price_changed'])
        .isFilter('duplicate_of', null)
        .not('motorcycle_id', 'is', null)
        .not('price', 'is', null);
    if (models.isNotEmpty) query = query.inFilter('motorcycle_id', models);
    final rows = await query
        .order('deal_score', ascending: false, nullsFirst: false)
        .limit(1);
    return rows.isEmpty ? null : rows.single;
  }

  /// Marks answered the valuations waiting for a model the run that started
  /// at [startedAt] read, with their values (`answer_bike_value_requests`).
  Future<List<BikeValueAnswer>> answerBikeValues(DateTime startedAt) async {
    final rows = await _client.rpc<List<dynamic>>(
      'answer_bike_value_requests',
      params: {'p_started_at': startedAt.toUtc().toIso8601String()},
    );
    return [
      for (final row in rows)
        BikeValueAnswer.fromRow(row as Map<String, dynamic>),
    ];
  }

  /// The favourites' visits to remind at [at] (`pending_visit_reminders`:
  /// within 24 hours, outside the owner's quiet hours, not reminded yet).
  Future<List<VisitReminder>> pendingVisitReminders(DateTime at) async {
    final rows = await _client.rpc<List<dynamic>>(
      'pending_visit_reminders',
      params: {'p_at': at.toUtc().toIso8601String()},
    );
    return [
      for (final row in rows)
        VisitReminder.fromRow(row as Map<String, dynamic>),
    ];
  }

  /// The visited favourites whose ads came down, to ask about at [at]
  /// (`pending_bought_questions`, N.233: visited in the last 14 days, of a
  /// catalog model, no bike kept from the ad, outside quiet hours, not
  /// asked yet).
  Future<List<BoughtQuestion>> pendingBoughtQuestions(DateTime at) async {
    final rows = await _client.rpc<List<dynamic>>(
      'pending_bought_questions',
      params: {'p_at': at.toUtc().toIso8601String()},
    );
    return [
      for (final row in rows)
        BoughtQuestion.fromRow(row as Map<String, dynamic>),
    ];
  }

  /// The EU recalls to tell accounts of at [at] (`pending_recall_notices`,
  /// N.87: of their own bikes or live favourites, outside quiet hours, not
  /// told yet).
  Future<List<RecallNotice>> pendingRecallNotices(DateTime at) async {
    final rows = await _client.rpc<List<dynamic>>(
      'pending_recall_notices',
      params: {'p_at': at.toUtc().toIso8601String()},
    );
    return [
      for (final row in rows) RecallNotice.fromRow(row as Map<String, dynamic>),
    ];
  }

  /// Marks [notice] told to its account (`mark_recall_noticed`).
  Future<void> markRecallNoticed(RecallNotice notice) async {
    await _client.rpc<Object?>(
      'mark_recall_noticed',
      params: {'p_user': notice.userId, 'p_case': notice.caseNumber},
    );
  }

  /// The reminders of the accounts' own bikes to push at [at]
  /// (`pending_bike_reminders`, N.230: maintenance due or near, the
  /// registration's deadline; outside quiet hours, not pushed yet).
  Future<List<BikeReminder>> pendingBikeReminders(DateTime at) async {
    final rows = await _client.rpc<List<dynamic>>(
      'pending_bike_reminders',
      params: {'p_at': at.toUtc().toIso8601String()},
    );
    return [
      for (final row in rows) BikeReminder.fromRow(row as Map<String, dynamic>),
    ];
  }

  /// Marks [reminders] of [bikeId] pushed (`mark_bike_reminded`).
  Future<void> markBikeReminded(String bikeId, List<String> reminders) async {
    await _client.rpc<Object?>(
      'mark_bike_reminded',
      params: {'p_bike': bikeId, 'p_reminders': reminders},
    );
  }

  /// Every account's jobs due or near at [at], for the Monday summary
  /// (`owned_bike_jobs_due`, N.230).
  Future<List<BikeJobDue>> bikeJobsDue(DateTime at) async {
    final rows = await _client.rpc<List<dynamic>>(
      'owned_bike_jobs_due',
      params: {'p_at': at.toUtc().toIso8601String()},
    );
    return [
      for (final row in rows) BikeJobDue.fromRow(row as Map<String, dynamic>),
    ];
  }

  /// Keeps this month's value of the accounts' own bikes at [at] and
  /// returns the ones kept (`record_owned_bike_values`, N.80).
  Future<List<OwnedBikeValue>> recordOwnedBikeValues(DateTime at) async {
    final rows = await _client.rpc<List<dynamic>>(
      'record_owned_bike_values',
      params: {'p_at': at.toUtc().toIso8601String()},
    );
    return [
      for (final row in rows)
        OwnedBikeValue.fromRow(row as Map<String, dynamic>),
    ];
  }

  /// Marks [visit] reminded, unless it was moved meanwhile
  /// (`mark_visit_reminded`).
  Future<void> markVisitReminded(VisitReminder visit) async {
    await _client.rpc<Object?>(
      'mark_visit_reminded',
      params: {
        'p_user': visit.userId,
        'p_listing': visit.listingId,
        'p_visit_at': visit.visitAt.toUtc().toIso8601String(),
      },
    );
  }

  /// Keeps [question] from being asked again (`mark_bought_asked`).
  Future<void> markBoughtAsked(BoughtQuestion question) async {
    await _client.rpc<Object?>(
      'mark_bought_asked',
      params: {'p_user': question.userId, 'p_listing': question.listingId},
    );
  }

  /// The account that last started [workflow] from the app since [since].
  Future<String?> lastWorkflowStarter(String workflow, DateTime since) async {
    final rows = await _client
        .from('workflow_starts')
        .select('started_by')
        .eq('workflow', workflow)
        .gte('started_at', since.toUtc().toIso8601String())
        .not('started_by', 'is', null)
        .order('started_at', ascending: false)
        .limit(1);
    return rows.isEmpty ? null : rows.single['started_by'] as String;
  }

  /// The admins' accounts.
  /// The admins' notices waiting (`take_admin_notices`, N.114), taken for
  /// 10 minutes so another sender leaves them.
  Future<List<AdminNotice>> takeAdminNotices() async {
    final rows = await _client.rpc<List<dynamic>>('take_admin_notices');
    return [
      for (final row in rows) AdminNotice.fromRow(row as Map<String, dynamic>),
    ];
  }

  Future<void> markAdminNoticeSent(int id) async {
    await _client.rpc<Object?>('mark_admin_notice_sent', params: {'p_id': id});
  }

  /// Keeps a notice for the admins (and starts notices.yml); with
  /// [quietFor], not when the same one was kept within it.
  Future<int?> addAdminNotice(
    String kind,
    Map<String, Object?> details, {
    Duration? quietFor,
  }) async {
    final id = await _client.rpc<Object?>(
      'add_admin_notice',
      params: {
        'p_kind': kind,
        'p_details': details,
        if (quietFor != null) 'p_quiet_for': '${quietFor.inSeconds} seconds',
      },
    );
    return (id as num?)?.toInt();
  }

  Future<List<String>> adminIds() async {
    final rows = await _client.from('app_admins').select('user_id');
    return [for (final r in rows) r['user_id'] as String];
  }

  /// Devices whose push service says they no longer exist.
  Future<void> forgetPushTargets(List<String> endpoints) async {
    if (endpoints.isEmpty) return;
    await _client
        .from('push_subscriptions')
        .delete()
        .inFilter('endpoint', endpoints);
  }

  /// Devices that received a push now.
  Future<void> markPushTargetsUsed(List<String> endpoints) async {
    if (endpoints.isEmpty) return;
    await _client
        .from('push_subscriptions')
        .update({'last_sent_at': DateTime.now().toUtc().toIso8601String()})
        .inFilter('endpoint', endpoints);
  }

  Future<int> markNotified(List<String> alertIds) async {
    if (alertIds.isEmpty) return 0;
    final result = await _client.rpc<Object?>(
      'mark_alerts_notified',
      params: {'p_ids': alertIds},
    );
    return rpcCount(result);
  }
}
