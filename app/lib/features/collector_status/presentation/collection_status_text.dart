import '../../../core/formatting/formatters.dart';
import '../domain/collector_run.dart';
import 'collection_text.dart';
import '../domain/api_usage.dart';
import '../domain/database_usage.dart';
import '../domain/github_token.dart';
import '../domain/photo_hint_report.dart';
import '../../listings/presentation/photo_hints_text.dart';
import '../../../core/localization/localizations.dart';

/// Warn this many days before the GitHub token expires (the database's
/// daily check tells the admins' devices from the same day, N.114).
const tokenWarningDays = 14;

/// What "Estado da recolha" says about the GitHub token, and whether it
/// needs Rafael.
({String text, bool warning}) tokenText(
  GithubToken token,
  DateTime now, {
  AppLanguage language = .portuguese,
}) {
  switch (token.state) {
    case .missing:
      return (text: language.messages.githubTokenMissing, warning: true);
    case .refused:
      return (
        text: language.messages.githubTokenRejected(
          status: (token.httpStatus ?? '?').toString(),
        ),
        warning: true,
      );
    case .ok:
      final expires = token.expiresAt;
      if (expires == null) {
        return (
          text: language.messages.githubTokenValidWithNoExpiryDate,
          warning: false,
        );
      }
      final days = expires.difference(now).inDays;
      final left = days <= 0
          ? language.messages.expiresToday
          : language.messages.daysLeft(days: days);
      return (
        text: language.messages.githubTokenValidUntil(
          date: Formatters.date(expires),
          left: left,
          renewHint: days < tokenWarningDays
              ? language.messages.createNewOneAndReplaceItInSupabase
              : '',
        ),
        warning: days < tokenWarningDays,
      );
  }
}

/// Supabase's free plan: the project turns read-only above this size.
const databaseLimitBytes = 500 * _megabyte;

/// Warn from this share of [databaseLimitBytes].
const databaseWarningShare = 0.8;

const _megabyte = 1024 * 1024;

/// "42,3 MB".
String megabytes(int bytes, {AppLanguage language = .portuguese}) =>
    '${Formatters.decimal(bytes / _megabyte, language: language)} MB';

/// "A base de dados ocupa 42,3 MB de 500 MB (8 %)", red from 80 %.
({String text, bool warning}) databaseUsageText(
  DatabaseUsage usage, {
  AppLanguage language = .portuguese,
}) {
  final share = usage.bytes / databaseLimitBytes;
  final warning = share >= databaseWarningShare;
  return (
    text: language.messages.databaseUsage(
      used: megabytes(usage.bytes, language: language),
      limit: (databaseLimitBytes ~/ _megabyte).toString(),
      percent: Formatters.percent(share * 100, language: language),
      warning: warning
          ? language.messages.nearFreePlanLimitAboveItSupabaseOnly
          : '',
    ),
    warning: warning,
  );
}

/// "Maiores tabelas: listings 30,1 MB, listing_price_history 4,2 MB", or
/// null when there are none.
String? biggestTablesText(
  DatabaseUsage usage, {
  AppLanguage language = .portuguese,
}) {
  if (usage.tables.isEmpty) return null;
  final tables = [
    for (final t in usage.tables)
      '${t.name} ${megabytes(t.bytes, language: language)}',
  ];
  return language.messages.largestTables(tables: tables.join(', '));
}

/// The outside APIs' names (`api_usage.service`); never translated.
const apiServiceNames = {
  'api_ninjas': 'API Ninjas',
  'gemini': 'Gemini',
  'youtube': 'YouTube',
};

/// "API Ninjas: 12 pedidos este mês, 30 no mês passado; o último a
/// 09/11/2026", or "Gemini: ainda sem pedidos" (N.101).
String apiUsageText(ApiUsage usage, {AppLanguage language = .portuguese}) {
  final messages = language.messages;
  final name = apiServiceNames[usage.service] ?? usage.service;
  final lastUsedOn = usage.lastUsedOn;
  if (lastUsedOn == null) return messages.apiNeverUsed(name: name);
  return messages.apiUsageLine(
    name: name,
    requests: messages.apiRequests(count: usage.monthRequests),
    lastMonth: usage.lastMonthRequests,
    date: Formatters.date(lastUsedOn),
  );
}

const siteNames = {'standvirtual': 'Standvirtual', 'olx': 'OLX'};

/// "Standvirtual: 47 pedidos hoje" or "OLX: em pausa até 14:32 de 22/10 (o
/// site recusou pedidos)", from the run [reportedAt]: a run from an earlier
/// UTC day (the fetcher's day) means nothing is used today yet. There is no
/// daily cap, so only a pause is a warning.
({String text, bool warning}) siteBudgetText(
  String site,
  SiteBudget budget, {
  required DateTime reportedAt,
  required DateTime now,
  AppLanguage language = .portuguese,
}) {
  final name = siteNames[site] ?? site;
  final paused = budget.pausedUntil;
  if (paused != null && paused.isAfter(now)) {
    return (
      text: language.messages.pausedUntilOnSiteRefusedRequestsItWill(
        name: name,
        time: Formatters.time(paused),
        date: Formatters.date(paused).substring(0, 5),
      ),
      warning: true,
    );
  }
  final sameDay =
      reportedAt.toUtc().toIso8601String().substring(0, 10) ==
      now.toUtc().toIso8601String().substring(0, 10);
  final used = sameDay ? budget.requestsToday : 0;
  return (
    text: language.messages.requestsToday(name: name, used: used),
    warning: false,
  );
}

/// "OLX · yamaha-mt-07: 2 de 3 páginas, 80 anúncios (9 dos modelos
/// acompanhados) · não lida toda": a search not read in full keeps its gone
/// ads until a run reads it all.
String searchReadText(SearchRead s, {AppLanguage language = .portuguese}) {
  final name = '${siteNames[s.site] ?? s.site} · ${s.search}';
  final spans = s.spans;
  if (spans == null) {
    return language.messages.notReadInThisCollection(name: name);
  }
  final pages = language.messages.pagesReadOf(
    pages: s.pages.toString(),
    spans: spans,
  );
  final ads = language.messages.listingCount(count: s.ads);
  return language.messages.searchReadLine(
    name: name,
    pages: pages,
    ads: ads,
    followed: s.followed.toString(),
    notFullyRead: s.inFull ? '' : language.messages.notFullyRead,
  );
}

/// "Correu bem", "Incompleta", "Bloqueada" or "Falhou".
String runStatusLabel(String status, {AppLanguage language = .portuguese}) =>
    switch (status) {
      'ok' => language.messages.successful,
      'partial' => language.messages.partialRun,
      'blocked' => language.messages.blocked,
      _ => language.messages.failed,
    };

/// The database stops the collector's statements after this long
/// (service_role's statement_timeout); the scoring is the longest one.
const scoringLimit = Duration(seconds: 60);

/// "Pontuações em 4,2 s"; a warning past half of [scoringLimit], before
/// a growing catalogue makes the scoring fail.
({String text, bool warning}) scoringText(
  Duration time, {
  AppLanguage language = .portuguese,
}) {
  final seconds = Formatters.decimal(
    time.inMilliseconds / 1000,
    language: language,
  );
  final warning = time * 2 > scoringLimit;
  return (
    text: warning
        ? language.messages.scoringTookTooLong(
            seconds: seconds,
            limit: scoringLimit.inSeconds.toString(),
          )
        : language.messages.scoringTime(seconds: seconds),
    warning: warning,
  );
}

/// What made a run fail, from one of its problem lines (refresh.dart's
/// wording, after the site).
String failureCause(String problem, {AppLanguage language = .portuguese}) {
  final line = _withoutSite(problem).line;
  final messages = language.messages;
  return switch (line) {
    _ when line.startsWith('Stopped, the site pushed back') =>
      messages.failureSiteRefused,
    _ when line.startsWith('Not fetched: ') =>
      messages.failurePausedOrNotAllowed,
    _ when line.startsWith('Failed: ') => messages.failureNoResponse,
    _ when line.startsWith('Database error: ') => messages.failureDatabase,
    _
        when line.startsWith('Read issue: ') ||
            line.startsWith('Cannot read the saved pages: ') ||
            line.startsWith('Not a search results page: ') =>
      messages.failureUnreadablePages,
    _ => messages.failureOther,
  };
}

/// `olx: Failed: …` -> (site: olx, line: Failed: …); no site when the
/// line names none (an error after the sites, or before them).
({String? site, String line}) _withoutSite(String problem) {
  final match = RegExp(r'^(\w+): (.*)$').firstMatch(problem);
  if (match == null || !siteNames.containsKey(match.group(1))) {
    return (site: null, line: problem);
  }
  return (site: match.group(1), line: match.group(2)!);
}

/// The runs in [runs] that were not ok, by site and cause, most frequent
/// first: "OLX · Sem resposta ou erro do site (tempo esgotado, HTTP 5xx):
/// 3 recolhas, a última a 26/10 às 14:02". A run counts once per site and
/// cause; one without problem lines is "Outro erro".
List<String> failureHistoryText(
  List<CollectorRun> runs, {
  AppLanguage language = .portuguese,
}) {
  final groups = <String, ({int runs, DateTime last})>{};
  for (final run in runs.where((r) => r.status != 'ok')) {
    final keys = {
      for (final problem in run.problems)
        [
          if (_withoutSite(problem).site case final site?) siteNames[site],
          failureCause(problem, language: language),
        ].join(' · '),
    };
    if (keys.isEmpty) keys.add(language.messages.failureOther);
    for (final key in keys) {
      final seen = groups[key];
      groups[key] = (
        runs: (seen?.runs ?? 0) + 1,
        last: seen == null || run.startedAt.isAfter(seen.last)
            ? run.startedAt
            : seen.last,
      );
    }
  }
  final sorted = groups.entries.toList()
    ..sort(
      (a, b) => b.value.runs != a.value.runs
          ? b.value.runs.compareTo(a.value.runs)
          : b.value.last.compareTo(a.value.last),
    );
  return [
    for (final MapEntry(:key, :value) in sorted)
      language.messages.failureHistoryLine(
        cause: key,
        count: value.runs,
        date: Formatters.date(value.last).substring(0, 5),
        time: Formatters.time(value.last),
      ),
  ];
}

/// "4 de 180 recolhas não correram bem", over [runs] (at least one).
String failureShareText(
  List<CollectorRun> runs, {
  AppLanguage language = .portuguese,
}) {
  final failed = runs.where((r) => r.status != 'ok').length;
  return failed == 0
      ? language.messages.failureShareNone(count: runs.length)
      : language.messages.failureShare(failed: failed, total: runs.length);
}

/// "Onde vai o tempo" (N.118): one line per step of a run, "OLX · páginas
/// de pesquisa: 1 min 14 s (na última: 1 min 20 s)", the median over the
/// [runs] that timed it, slowest first, at most [max]; the latest time is
/// that of the newest run that timed it. Empty when no run timed a step.
List<String> stepTimesText(
  List<CollectorRun> runs, {
  AppLanguage language = .portuguese,
  int max = 12,
}) {
  // (part, step) -> times, newest run first (runs come newest first).
  final times = <(String, String), List<int>>{};
  for (final run in runs) {
    for (final MapEntry(key: part, value: steps) in run.steps.entries) {
      for (final MapEntry(key: step, value: ms) in steps.entries) {
        times.putIfAbsent((part, step), () => []).add(ms);
      }
    }
  }
  int median(List<int> values) {
    final sorted = [...values]..sort();
    final mid = sorted.length ~/ 2;
    return sorted.length.isOdd
        ? sorted[mid]
        : ((sorted[mid - 1] + sorted[mid]) / 2).round();
  }

  final lines = [
    for (final MapEntry(key: (part, step), value: ms) in times.entries)
      (part: part, step: step, median: median(ms), last: ms.first),
  ]..sort((a, b) => b.median.compareTo(a.median));
  final messages = language.messages;
  return [
    for (final l in lines.take(max))
      messages.stepTimeLine(
        part: l.part == 'all'
            ? messages.allSitesPart
            : siteNames[l.part] ?? l.part,
        step: messages.runStepName(step: l.step),
        median: stepTime(l.median, language: language),
        last: stepTime(l.last, language: language),
      ),
  ];
}

/// "3,6 s" under a minute, else "2 min 31 s".
String stepTime(int milliseconds, {AppLanguage language = .portuguese}) =>
    milliseconds < 60000
    ? '${Formatters.decimal(milliseconds / 1000, language: language)} s'
    : durationText(Duration(milliseconds: milliseconds));

/// Fewer marked photos than this say too little to warn about (N.222).
const minPhotoMarksToJudge = 5;

/// "Pistas nas fotos" (N.222): the marked photos the hints caught and
/// flagged (red when under half caught, or over a third of the fine ones
/// flagged), each hint by how often it fires (red when the admins marked
/// its photos fine more often than a problem), what the classifier
/// learned, and the photos by the descriptions that scored them.
List<({String text, bool warning})> photoHintReportLines(
  PhotoHintReport report, {
  AppLanguage language = .portuguese,
}) {
  final m = language.messages;
  String percent(int part, int whole) =>
      Formatters.percent(part * 100 / whole, language: language);
  final newest = _newestLabels(report.labels.keys);
  final older = report.labels.entries
      .where((e) => e.key != newest)
      .fold(0, (sum, e) => sum + e.value);
  final photos = m.photoHintReportPhotos(count: report.photos);
  return [
    if (report.markedProblem + report.markedFine == 0)
      (text: m.photoHintReportNoMarks, warning: false),
    if (report.markedProblem > 0)
      (
        text: m.photoHintReportCaught(
          caught: report.problemCaught,
          marked: report.markedProblem,
          percent: percent(report.problemCaught, report.markedProblem),
        ),
        warning:
            report.markedProblem >= minPhotoMarksToJudge &&
            report.problemCaught * 2 < report.markedProblem,
      ),
    if (report.markedFine > 0)
      (
        text: m.photoHintReportFlagged(
          flagged: report.fineFlagged,
          marked: report.markedFine,
          percent: percent(report.fineFlagged, report.markedFine),
        ),
        warning:
            report.markedFine >= minPhotoMarksToJudge &&
            report.fineFlagged * 3 > report.markedFine,
      ),
    for (final c in report.codes)
      if (photoHintLabel(c.code, language: language) case final hint?)
        (
          text: c.markedProblem + c.markedFine == 0
              ? m.photoHintReportCode(
                  hint: hint,
                  photos: m.photoHintReportPhotos(count: c.photos),
                )
              : m.photoHintReportCodeMarked(
                  hint: hint,
                  photos: m.photoHintReportPhotos(count: c.photos),
                  problem: c.markedProblem,
                  fine: c.markedFine,
                ),
          warning: c.markedFine >= 3 && c.markedFine > c.markedProblem,
        ),
    (
      text: switch (report.classifier) {
        null => m.photoHintReportNotLearned,
        PhotoClassifierSummary(
          :final samples,
          :final problems,
          :final trainedAt,
          accuracy: final double accuracy,
        ) =>
          m.photoHintReportLearnedAccuracy(
            samples: samples,
            problems: problems,
            date: Formatters.date(trainedAt),
            percent: Formatters.percent(accuracy * 100, language: language),
          ),
        PhotoClassifierSummary(
          :final samples,
          :final problems,
          :final trainedAt,
        ) =>
          m.photoHintReportLearned(
            samples: samples,
            problems: problems,
            date: Formatters.date(trainedAt),
          ),
      },
      warning: false,
    ),
    if (newest != null)
      (
        text: older == 0
            ? m.photoHintReportExamined(photos: photos, labels: newest)
            : m.photoHintReportExaminedOlder(
                photos: photos,
                newest: report.labels[newest]!,
                labels: newest,
                older: older,
              ),
        warning: false,
      ),
  ];
}

/// The newest descriptions among [labels] ("v2" after "v1", "v10" after
/// "v9"); null when there are none.
String? _newestLabels(Iterable<String> labels) {
  int version(String l) => int.tryParse(l.replaceFirst('v', '')) ?? 0;
  String? newest;
  for (final l in labels) {
    if (newest == null || version(l) > version(newest)) newest = l;
  }
  return newest;
}
