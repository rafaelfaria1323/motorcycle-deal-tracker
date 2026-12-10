import 'dart:io';

import '../adapters/olx/olx_search_adapter.dart';
import '../catalog/catalog.dart';
import '../normalized/normalized_listing.dart';
import '../notify/bike_reminder_push.dart';
import '../notify/bought_question_push.dart';
import '../notify/bike_value_push.dart';
import '../notify/notify_pending.dart';
import '../notify/fcm.dart';
import '../notify/recall_push.dart';
import '../notify/visit_reminder_push.dart';
import '../notify/web_push.dart';
import '../recalls/safety_gate.dart';
import '../store/listing_store.dart';
import '../store/push_store.dart';
import 'run_report.dart';
import 'source_batch.dart';

/// How an ad no followed model matched shows in the log: its brand and
/// model as the site gave them (an unmatched OLX ad's model is its title),
/// so a missed rule can be seen. Runs of 6+ digits are masked: a title may
/// hold a phone number, which the logs never show.
String unmatchedLabel(NormalizedListing listing) {
  final name = '${listing.brand} ${listing.model}'
      .replaceAll(RegExp(r'\d(?:[\s.-]?\d){5,}'), '…')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  final short = name.length > 60 ? '${name.substring(0, 60)}…' : name;
  return 'unmatched "$short"';
}

/// "Search (olx): yamaha-mt-07 · read 2 of 3 page(s) · 80 ad(s), 9
/// followed · not in full", one line per planned search; [label] (else the
/// search's address) names it. "?" pages when its first page wasn't saved.
String searchReportLine(String source, SearchReport r, String? label) =>
    'Search ($source): ${label ?? r.search} · '
    'read ${r.pages} of ${r.spans ?? '?'} page(s) · '
    '${r.ads} ad(s), ${r.matched} followed · '
    '${r.inFull ? 'in full' : 'not in full'}';

/// Steps 1-4 of an import: store what the batch holds, mark it seen, apply
/// price changes and search keys, and (with [full]) remove what is gone.
/// A null [store] is a dry run: the batch is only described. [labels]
/// names searches in the log (search address -> its models). Returns
/// whether the input was clean; readable records are still imported when
/// other records could not be read.
Future<bool> importBatch(
  SourceBatch batch,
  Catalog catalog, {
  required ListingStore? store,
  bool full = false,
  bool force = false,
  Map<String, String> labels = const {},
  RunReport? report,
  StringSink? out,
}) async {
  final log = out ?? stdout;
  // Each database step's time, in the report (N.118).
  Future<T> step<T>(String name, Future<T> Function() work) =>
      timeStep(report, batch.source, name, work);
  // OLX copies of Standvirtual ads whose original was never found there
  // are taken as OLX ads, or the bike would be missed (N.70).
  final copies = standvirtualCopies(batch);
  if (store != null && copies.isNotEmpty) {
    final skip = await step('copies', () => store.olxCopiesToSkip(copies));
    batch = keepCopies(batch, skip);
    log.writeln(
      'Copies of Standvirtual ads: ${copies.length}, '
      '${copies.length - skip.length} kept (original not stored).',
    );
  }
  report?.addImport(
    batch.source,
    issues: batch.issues,
    searches: searchReports(batch),
    labels: labels,
  );
  log.writeln('Source: ${batch.source}');
  log.writeln('Catalog: ${catalog.entries.length} model(s)');
  log.writeln(
    'Read ${batch.records.length + batch.issues.length} record(s), '
    '${batch.issues.length} read issue(s).',
  );
  for (final issue in batch.issues) {
    log.writeln('Read issue: $issue');
  }

  final listings = <NormalizedListing>[];
  var rejected = 0;
  for (final record in batch.records) {
    switch (record.outcome) {
      case Mapped(:final listing, :final warnings):
        listings.add(listing);
        log.writeln(
          '  - ${listing.motorcycleSlug ?? unmatchedLabel(listing)} · '
          '${listing.year ?? '-'} · ${listing.price} EUR · '
          '${listing.sourceListingId}',
        );
        for (final warning in warnings) {
          log.writeln('      ~ $warning');
        }
      case Rejected(:final reason):
        rejected++;
        log.writeln('  ! ${record.ref}: $reason');
    }
  }
  log.writeln('Mapped ${listings.length}, rejected $rejected.');
  for (final r in searchReports(batch)) {
    // Read back by report_run.dart (searchesRead): keep the wording.
    log.writeln(searchReportLine(batch.source, r, labels[r.search]));
  }
  if (batch.siteModels.isNotEmpty) {
    log.writeln('Brands and models on offer: ${batch.siteModels.length}');
  }

  if (store == null) {
    log.writeln('Dry run: nothing was written.');
    return batch.issues.isEmpty;
  }

  // 1. Insert new listings (the database adds their first price-history row).
  final stored = await step('save', () => store.save(listings, catalog));
  log.writeln(
    'Stored ${stored.inserted} new, ${stored.alreadyStored} already stored, '
    '${stored.duplicatesInInput} duplicate(s) in the input.',
  );
  report?.count('new', stored.inserted);

  // 2. Everything in this input was seen just now, new or not. A listing
  //    that had been marked removed comes back to life here.
  final unique = uniqueBySourceId(listings);
  final seenIds = [for (final l in unique) l.sourceListingId];
  final seen = await step('seen', () => store.markSeen(batch.source, seenIds));
  log.writeln('Seen $seen listing(s).');

  // 2a. Known listings get the model the current rules give them.
  final rematched = await step(
    'rematch',
    () => store.rematch(batch.source, unique, catalog),
  );
  if (rematched > 0) log.writeln('Model corrected: $rematched listing(s)');

  // 2b. What the seller edited since the ad was stored: year, mileage,
  //     title, description, place, and on OLX (whose results hold every
  //     photo; Standvirtual's only a thumbnail) the photos.
  final edited = await step(
    'facts',
    () => store.applyListingFacts(
      batch.source,
      unique,
      photos: batch.source == OlxSearchAdapter.sourceId,
    ),
  );
  if (edited > 0) log.writeln('Details corrected: $edited listing(s)');

  // 3. Known listings whose price moved get the new price and a history row.
  final changed = await step(
    'prices',
    () => store.applyPriceChanges(batch.source, unique),
  );
  log.writeln('Price changes: $changed');
  report?.count('price_changes', changed);

  // 3a. The search each listing was found by, so later runs remove only
  //     listings of the searches they read in full.
  final keys = <String, String>{
    for (final r in batch.records)
      if (r.outcome case Mapped(:final listing))
        listing.sourceListingId: ?r.search,
  };
  final keyed = await step(
    'search_keys',
    () => store.setSearchKeys(batch.source, keys),
  );
  if (keys.isNotEmpty) log.writeln('Search keys updated: $keyed');

  // 3b. Cuts the site reports, which may predate our tracking. Kept apart
  //     from our own price history, so they never create alerts.
  final drops = await step(
    'price_cuts',
    () => store.applyPricesBeforeDrop(batch.source, unique),
  );
  log.writeln('Site-reported price cuts updated: $drops');

  // 3c. Publication and renewal dates the source shows.
  final dated = await step(
    'dates',
    () => store.applyListingDates(batch.source, unique),
  );
  if (dated > 0) log.writeln('Listing dates updated: $dated');

  // 3d. The site's brand and model lists, for the app's model picker.
  if (batch.siteModels.isNotEmpty) {
    await step(
      'site_models',
      () => store.saveSiteModels(batch.source, batch.siteModels),
    );
  }

  // 4. Only for a complete import: what is missing has been removed.
  //    Rejected records still count as on the site (an old bike is still
  //    listed). An input with unreadable records, or a rejected one that
  //    can't be placed, may be incomplete, so it is never trusted to remove
  //    anything unless forced.
  if (full) {
    final plan = removalPlan(batch);
    final reason = plan.skipReason;
    if (reason != null && !force) {
      log.writeln('Removal skipped: $reason (use --force to override).');
    } else {
      final searches = plan.searches;
      if (searches != null) {
        log.writeln(
          'Removal covers ${searches.length} search(es) read in full'
          '${plan.includeUnkeyed ? '' : ' (listings not yet tied to a search are left alone)'}.',
        );
      }
      final removed = await step(
        'removal',
        () => store.markRemoved(
          batch.source,
          reason == null ? plan.seenIds : (liveIds(batch) ?? seenIds),
          force: force,
          searches: reason == null ? searches : null,
          includeUnkeyed: plan.includeUnkeyed,
        ),
      );
      log.writeln('Removed: $removed');
      report?.count('removed', removed);
    }
  }
  return batch.issues.isEmpty;
}

/// Steps 5-10, once per run after every import: duplicates, scores, alerts,
/// the phone notifications, (with the run's [startedAt]) the valuations
/// waiting for the models it read, visit reminders, and the EU recalls
/// ([readRecalls] first reads Safety Gate's new reports, N.143; its
/// failures are only logged).
Future<void> finishRun(
  ListingStore store,
  PushStore pushes, {
  DateTime? startedAt,
  RunReport? report,
  StringSink? out,
  Future<SafetyGateRead> Function()? readRecalls,
}) async {
  final log = out ?? stdout;
  // Each step's time, in the report (N.118).
  Future<T> step<T>(String name, Future<T> Function() work) =>
      timeStep(report, RunReport.allSites, name, work);
  // 5. Recompute. Duplicates first, so the market prices and scores that
  //    follow leave them out. Done on every run because a listing can come
  //    back or disappear without anything being inserted.
  final duplicates = await step('duplicates', store.markDuplicates);
  log.writeln('Duplicates flagged: $duplicates');
  // Timed: the scoring is the run's longest statement, under the
  // collector role's 60 s statement timeout (read back by scoringMs).
  final scoring = Stopwatch()..start();
  final scored = await step('scores', store.recalculateScores);
  log.writeln(
    'Scored $scored listing(s) in ${scoring.elapsedMilliseconds} ms.',
  );
  report?.scoringMs = scoring.elapsedMilliseconds;

  // 6. Last, once statuses, duplicates and prices are final: who needs to
  //    be told about what.
  final alerts = await step('alerts', store.generateAlerts);
  log.writeln('Alerts created: $alerts');
  report?.count('alerts', alerts);

  // 7. Tell the phones: each account's devices (Web Push).
  WebPushSender? push;
  try {
    push = WebPushSender(
      await pushes.pushKeys(),
      fcm: FcmSender.fromEnvironment(),
    );
  } on Object catch (e) {
    log.writeln('Web Push not available, alerts kept for the next run: $e');
  }
  final notified = await step(
    'notifications',
    () => notifyPending(pushes, push: push),
  );
  log.writeln(
    'Notifications sent: ${notified.alerts} '
    '(${notified.pushes} to devices)',
  );
  report?.finished = true;

  // 8. "Quanto vale a minha mota" requests that waited for this run.
  if (startedAt != null) {
    final valued = await step(
      'bike_values',
      () => answerBikeValues(pushes, push, startedAt),
    );
    if (valued.answered > 0) {
      log.writeln(
        'Bike values answered: ${valued.answered} (${valued.sent} to devices)',
      );
    }
  }

  // 9. Favourites' visits due within a day (N.65): the reminder.
  final visits = await step(
    'visits',
    () => remindVisits(pushes, push, DateTime.now()),
  );
  if (visits.reminded > 0) {
    log.writeln(
      'Visits reminded: ${visits.reminded} (${visits.sent} to devices)',
    );
  }

  // 9b. Visited favourites whose ads came down (N.233): "Comprou esta
  //     mota?", once.
  final bought = await step(
    'bought',
    () => askBought(pushes, push, DateTime.now()),
  );
  if (bought.asked > 0) {
    log.writeln('Asked if bought: ${bought.asked} (${bought.sent} to devices)');
  }

  // 10. EU recalls: Safety Gate's new weekly reports first (N.143), so a
  //     recall published since the last run is told in this one; then
  //     those of the accounts' own bikes and favourites (N.87).
  final recalls = await step('recalls', () async {
    if (readRecalls != null) {
      try {
        final read = await readRecalls();
        if (read.requests > 0) {
          log.writeln(
            'Safety Gate: ${read.reports} report(s) read, '
            '${read.recalls} recall(s), ${read.requests} request(s)',
          );
        }
        if (read.problem case final problem?) {
          log.writeln('Safety Gate: $problem');
        }
      } on Object catch (e) {
        log.writeln('Safety Gate not read: $e');
      }
    }
    return await noticeRecalls(pushes, push, DateTime.now());
  });
  if (recalls.noticed > 0) {
    log.writeln(
      'Recalls noticed: ${recalls.noticed} (${recalls.sent} to devices)',
    );
  }

  // 11. The accounts' own bikes (N.230): maintenance due or near, and the
  //     registration's deadline.
  final bikes = await step(
    'bike_reminders',
    () => remindBikes(pushes, push, DateTime.now()),
  );
  if (bikes.reminded > 0) {
    log.writeln('Bike reminders: ${bikes.reminded} (${bikes.sent} to devices)');
  }
}
