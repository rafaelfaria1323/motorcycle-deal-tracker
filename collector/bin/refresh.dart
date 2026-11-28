import 'dart:io';

import 'package:args/args.dart';
import 'package:collector/collector.dart';
import 'package:http/http.dart' as http;
import 'package:supabase/supabase.dart';

/// One whole collection in one process: for each site, the searches of the
/// tracked models are fetched and imported (Standvirtual then reads the
/// details of new listings with the same fetcher, so robots.txt is read
/// at most once, and only when the one kept is 24 h old); then duplicates,
/// scores, alerts and notifications run once. A site that fails does not
/// stop the other; the exit code still reports it.
Future<void> main(List<String> args) async {
  final options = readCommandLine(
    ArgParser()
      ..addFlag(
        'full',
        negatable: false,
        help: 'Remove listings missing from searches read in full.',
      )
      ..addFlag(
        'light',
        negatable: false,
        help:
            'Read searches read in full in the last ${lightRunWindow.inHours} '
            'h newest first, only up to the ads published or renewed before.',
      )
      ..addFlag(
        'force',
        negatable: false,
        help: 'Skip the safety limit on removals.',
      )
      ..addMultiOption(
        'site',
        allowed: FetchSite.byName.keys,
        help: 'Only this site (repeatable; default: all).',
      )
      ..addOption(
        'report',
        help:
            'Write what the run did to this file (JSON), for '
            'report_run.dart.',
      )
      ..addOption(
        'enrich-max',
        help:
            'Standvirtual listing pages to read (default: all waiting, '
            'within the run time).',
      ),
    args,
    atLeast: {'enrich-max': 0},
    usage: 'Usage: dart run bin/refresh.dart [options]',
  );
  if (options == null) return;
  final full = options.flag('full');
  final light = options.flag('light');
  final force = options.flag('force');
  final enrichMax = intOption(options, 'enrich-max'); // null: all waiting
  final sites = sitesToRead(options.multiOption('site'));
  final reportPath = options.option('report');
  final report = RunReport();
  final watch = Stopwatch()..start();
  // Before the catalog is read: a valuation's model collected from before
  // now is in this run's searches.
  final startedAt = DateTime.now().toUtc();
  var failed = 0;
  try {
    await withServiceClient((client) async {
      final store = ListingStore(client);
      final pushes = PushStore(client);
      final catalog = await timeStep(
        report,
        RunReport.allSites,
        'catalog',
        () => loadCatalog(client),
      );
      final config = SupabaseConfig.fromEnvironment();
      try {
        await pushes.storeServiceAccess(config.url, config.serviceKey);
      } on PostgrestException catch (e) {
        // Only invites need it; the collection goes on.
        stdout.writeln('Accounts access not stored: ${e.message}');
      }

      for (final site in sites) {
        final name = FetchSite.byName.entries
            .firstWhere((e) => e.value == site)
            .key;
        stdout.writeln('== $name ==');
        final code = await _refreshSite(
          site,
          name,
          catalog,
          store,
          report,
          full: full,
          light: light,
          force: force,
          enrichMax: enrichMax,
        );
        if (code != 0) {
          failed++;
          exitCode = code;
        }
        stdout.writeln('($name done at ${watch.elapsed.inSeconds} s)');
        if (reportPath != null) await report.writeTo(reportPath);
      }

      stdout.writeln('== all sites ==');
      // EU recalls from Safety Gate's public API (not a listing site: its
      // own client, pauses and time budget, N.143).
      final recallHttp = http.Client();
      try {
        await finishRun(
          store,
          pushes,
          startedAt: startedAt,
          report: report,
          readRecalls: () => readSafetyGate(RecallStore(client), recallHttp),
        );
      } finally {
        recallHttp.close();
      }
    });
  } finally {
    if (reportPath != null) await report.writeTo(reportPath);
    if (report.stepsLine() case final line?) stdout.writeln(line);
    stdout.writeln(
      'Refresh finished in ${watch.elapsed.inSeconds} s'
      '${failed > 0 ? ', $failed site(s) failed' : ''}.',
    );
  }
}

/// Fetches, imports and (Standvirtual) enriches one site; returns the exit
/// code for it (0 when fine).
Future<int> _refreshSite(
  FetchSite site,
  String name,
  Catalog catalog,
  ListingStore store,
  RunReport report, {
  required bool full,
  required bool light,
  required bool force,
  required int? enrichMax,
}) async {
  // In the report from the start: a site with no search still was read.
  final siteReport = report.sites.putIfAbsent(name, SiteReport.new);
  // The error line in the log, and the site's outcome in the report.
  int stop(SiteOutcome outcome, String line, int code) {
    stderr.writeln(line);
    siteReport
      ..outcome = outcome
      ..problem = line;
    return code;
  }

  final plan = planSearches(catalog, site);
  for (final problem in plan.problems) {
    stderr.writeln('Skipped: $problem');
  }
  if (plan.searches.isEmpty) {
    stdout.writeln('No tracked model has a $name search, skipped.');
    return 0;
  }
  for (final s in plan.searches) {
    stdout.writeln('  search: ${s.models.join(', ')}');
  }

  final directory = 'samples/$name/search';
  await _clear(directory);

  // Each step's time, in the report (N.118).
  Future<T> step<T>(String part, Future<T> Function() work) =>
      timeStep(report, name, part, work);
  final fetcher = PoliteFetcher(site: site);
  try {
    final outcome = await step('fetch', () async {
      await fetcher.prepare();
      stdout.writeln(
        'robots.txt as read at ${fetcher.robotsReadAt?.toIso8601String()} '
        '(read again after 24 h)',
      );
      return await fetchSearches(
        fetcher,
        [for (final s in plan.searches) s.url],
        directory,
        light: light,
      );
    });

    final batch = await step(
      'read',
      () => loadBatch('$name-search', directory, catalog),
    );
    final cleanInput = await importBatch(
      batch,
      catalog,
      store: store,
      full: full,
      force: force,
      labels: {for (final s in plan.searches) '${s.url}': s.models.join(', ')},
      report: report,
    );
    // Stopped by a failure after some pages: imported, still a failed run.
    if (outcome.failure case final failure?) throw failure;

    if (site == .standvirtual && enrichMax != 0) {
      // New listings may be duplicates; those are never read.
      await step('duplicates', store.markDuplicates);
      final pending = await step(
        'details_queue',
        () => store.listingsMissingDetails(name, enrichMax),
      );
      stdout.writeln('${pending.length} listing(s) need details.');
      if (pending.isNotEmpty) {
        await step('details', () => enrichDetails(store, fetcher, pending));
      }
    }
    return cleanInput ? 0 : 65;
  } on FetchLimitReached catch (e) {
    // The run's time is up (before any search was read): nothing is wrong,
    // the next run carries on.
    stdout.writeln('Nothing fetched: $e; the next run carries on.');
    return 0;
  } on FetchPaused catch (e) {
    return stop(.blocked, 'Not fetched: $e', 75);
  } on FetchRefused catch (e) {
    return stop(.error, 'Not fetched: $e', 75);
  } on FetchBlocked catch (e) {
    final code = stop(.blocked, 'Stopped, the site pushed back: $e', 75);
    stderr.writeln('No new requests to $name for 24 hours.');
    return code;
  } on FetchFailed catch (e) {
    return stop(.failed, 'Failed: $e', 75);
  } on FileSystemException catch (e) {
    return stop(
      .error,
      'Cannot read the saved pages: ${e.message} (${e.path})',
      66,
    );
  } on FormatException catch (e) {
    return stop(.error, 'Not a search results page: ${e.message}', 65);
  } on PostgrestException catch (e) {
    return stop(.error, 'Database error: ${e.message}', 70);
  } on Exception catch (e) {
    // Anything else (the database out of reach after its retry): this
    // site failed, the other one and the scores still run.
    return stop(.error, 'Database error: $e', 70);
  } finally {
    // In the report; the log line is what report_run.dart reads
    // (requestsUsed) when a run leaves no report.
    siteReport.requests = fetcher.requestsThisRun;
    stdout.writeln('Requests used: $name=${fetcher.requestsThisRun}');
    fetcher.close();
  }
}

/// Removes the previous run's pages and manifest.
Future<void> _clear(String directory) async {
  final dir = Directory(directory);
  if (!await dir.exists()) return;
  await for (final entry in dir.list()) {
    final name = entry.uri.pathSegments.last;
    if (entry is File &&
        (name.endsWith('.html') || name == SearchManifest.fileName)) {
      await entry.delete();
    }
  }
}
