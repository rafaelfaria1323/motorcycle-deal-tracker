import 'dart:math' as math;

import '../../../core/formatting/formatters.dart';
import '../../../core/localization/localizations.dart';
import '../domain/entities/maintenance_kind.dart';
import '../domain/entities/owned_bike.dart';
import 'owned_bike_text.dart' show wholeNumber;
import 'ownership_cost.dart';

export '../domain/entities/maintenance_kind.dart';

/// The jobs that also fall due by time (N.208), in months: the yearly
/// service, brake fluid every two years, tyres at five years old whatever
/// their tread. The others go by the km alone.
int? maintenanceMonths(MaintenanceKind kind) => switch (kind) {
  .service => 12,
  .brakeFluid => 24,
  .tyres => 60,
  .valveCheck || .chain => null,
};

/// About what a brake fluid change costs at a workshop (N.208): the
/// running-cost table has no line for it.
const brakeFluidCost = 60.0;

/// The next time a job is due (N.177, N.208): by the km ([atKm], [inKm]
/// left, every [everyKm]) and/or by the date ([by], [inDays] left, over
/// [everyDays]), whichever comes first. [last] is the latest time the
/// owner logged it.
typedef MaintenanceDue = ({
  MaintenanceKind kind,
  int? atKm,
  int? inKm,
  int? everyKm,
  DateTime? by,
  int? inDays,
  int? everyDays,
  double cost,
  ServiceDraft? last,
});

DateTime _date(DateTime d) => DateTime.utc(d.year, d.month, d.day);

int _daysBetween(DateTime from, DateTime to) =>
    _date(to).difference(_date(from)).inDays;

/// The latest logged [kind] of [services]: the latest day, then the most
/// km.
ServiceDraft? lastDone(List<ServiceRecord> services, MaintenanceKind kind) {
  ServiceDraft? last;
  for (final (id: _, :done) in services) {
    if (done.job != kind) continue;
    final later = switch (last) {
      null => true,
      final l when done.doneOn.isAfter(l.doneOn) => true,
      final l when done.doneOn.isAtSameMomentAs(l.doneOn) =>
        (done.km ?? -1) > (l.km ?? -1),
      _ => false,
    };
    if (later) last = done;
  }
  return last;
}

/// Each job's next time (N.208), the due ones first, then the most
/// ridden of its interval. A job counts from its latest log: the km
/// logged plus its interval (without them, the next multiple of the
/// interval, the maker's schedule), and the day logged plus its months
/// (without a log, from the purchase). Without [mileage] only the jobs
/// that go by time are shown. A reading right on an interval is due now.
List<MaintenanceDue> nextMaintenance({
  required int? mileage,
  required RunningCostTable table,
  required OwnedBikeDraft purchase,
  required DateTime today,
  List<ServiceRecord> services = const [],
}) {
  MaintenanceDue? next(MaintenanceKind kind, int? everyKm, double cost) {
    final last = lastDone(services, kind);
    int? atKm;
    if (mileage != null && everyKm != null && everyKm > 0) {
      atKm = switch (last?.km) {
        final km? => km + everyKm,
        null when mileage % everyKm == 0 => mileage,
        null => (mileage ~/ everyKm + 1) * everyKm,
      };
    }
    final months = maintenanceMonths(kind);
    DateTime? by;
    int? everyDays;
    if (months != null) {
      final from = last?.doneOn ?? purchase.boughtOn;
      by = DateTime(from.year, from.month + months, from.day);
      everyDays = _daysBetween(from, by);
    }
    if (atKm == null && by == null) return null;
    return (
      kind: kind,
      atKm: atKm,
      inKm: atKm == null ? null : math.max(0, atKm - mileage!),
      everyKm: atKm == null ? null : everyKm,
      by: by,
      inDays: by == null ? null : math.max(0, _daysBetween(today, by)),
      everyDays: everyDays,
      cost: cost,
      last: last,
    );
  }

  final due = [
    next(.service, table.serviceIntervalKm, table.service),
    next(.valveCheck, table.valveCheckKm, table.valveCheck),
    next(.brakeFluid, null, brakeFluidCost),
    next(.tyres, table.tyreLifeKm, table.tyreSet),
    next(.chain, table.chainLifeKm, table.chainKit),
  ].nonNulls.toList();
  int rank(MaintenanceDue d) => maintenanceIsDue(d) ? 0 : 1;
  return due..sort((a, b) {
    final byDue = rank(a).compareTo(rank(b));
    if (byDue != 0) return byDue;
    return maintenanceProgress(b).compareTo(maintenanceProgress(a));
  });
}

/// [bike]'s jobs by its model's running costs ([runningCostsFor]) and
/// its log, at [mileage] on [today].
List<MaintenanceDue> bikeMaintenance(
  OwnedBike bike, {
  required int? mileage,
  required DateTime today,
}) => nextMaintenance(
  mileage: mileage,
  table: runningCostsFor(
    bike.engineCc,
    sport: isSportBike(brand: bike.brand, model: bike.model),
    maintenance: bike.maintenance,
  ),
  purchase: bike.purchase,
  today: today,
  services: bike.services,
);

/// The bars a bike's card shows; the rest are on its maintenance page.
const cardMaintenanceShown = 2;

double? _kmShare(MaintenanceDue due) => switch ((due.inKm, due.everyKm)) {
  (final left?, final every?) when every > 0 => (every - left) / every,
  _ => null,
};

double? _timeShare(MaintenanceDue due) => switch ((due.inDays, due.everyDays)) {
  (final left?, final every?) when every > 0 => (every - left) / every,
  _ => null,
};

/// Whether the job is due now: its km or its day reached.
bool maintenanceIsDue(MaintenanceDue due) => due.inKm == 0 || due.inDays == 0;

/// How much of the interval has gone, 0 to 1: the km or the time,
/// whichever is further along (the bar, N.177).
double maintenanceProgress(MaintenanceDue due) {
  if (maintenanceIsDue(due)) return 1;
  final share = math.max(_kmShare(due) ?? 0, _timeShare(due) ?? 0);
  return share.clamp(0, 1).toDouble();
}

/// Close enough to book it: the last tenth of either interval, or due.
bool maintenanceSoon(MaintenanceDue due) =>
    maintenanceIsDue(due) ||
    (due.inKm != null && due.inKm! * 10 <= due.everyKm!) ||
    (due.inDays != null && due.inDays! * 10 <= due.everyDays!);

/// "Revisão", "Líquido dos travões"...
String maintenanceKindName(
  MaintenanceKind kind, {
  AppLanguage language = .portuguese,
}) {
  final strings = language.messages;
  return switch (kind) {
    .service => strings.myBikeService,
    .valveCheck => strings.myBikeValveCheck,
    .brakeFluid => strings.myBikeBrakeFluid,
    .tyres => strings.myBikeTyres,
    .chain => strings.myBikeChain,
  };
}

String maintenanceName(
  MaintenanceDue due, {
  AppLanguage language = .portuguese,
}) => maintenanceKindName(due.kind, language: language);

/// Days left are told as days under this many, then as months.
const _daysShown = 60;

/// Beside the job's name: what is left of the limit that comes first
/// ("faltam 6 700 km", "faltam 23 dias", "faltam 5 meses"), or "já" when
/// it is due.
String maintenanceLeftText(
  MaintenanceDue due, {
  AppLanguage language = .portuguese,
}) {
  final strings = language.messages;
  if (maintenanceIsDue(due)) return strings.myBikeMaintenanceDueNow;
  final km = _kmShare(due);
  final time = _timeShare(due);
  if (due.inKm case final inKm? when time == null || (km ?? 0) >= time) {
    return strings.myBikeMaintenanceLeft(
      left: Formatters.mileage(inKm, language: language),
    );
  }
  final days = due.inDays!;
  return days < _daysShown
      ? strings.myBikeMaintenanceDaysLeft(count: days)
      : strings.myBikeMaintenanceMonthsLeft(count: (days / 30.44).round());
}

String _month(DateTime d) => '${d.month.toString().padLeft(2, '0')}/${d.year}';

/// Under the bar: "aos 20 000 km ou até 03/2027 · cerca de 180 €" (or
/// the one limit the job has).
String maintenanceDetailText(
  MaintenanceDue due, {
  AppLanguage language = .portuguese,
}) {
  final strings = language.messages;
  final cost = roughPrice(due.cost, language: language);
  final at = due.atKm == null
      ? null
      : Formatters.mileage(due.atKm, language: language);
  final by = due.by == null ? null : _month(due.by!);
  return switch ((at, by)) {
    (final at?, final by?) => strings.myBikeMaintenanceAtOrBy(
      at: at,
      by: by,
      cost: cost,
    ),
    (final at?, null) => strings.myBikeMaintenanceAt(at: at, cost: cost),
    (null, final by?) => strings.myBikeMaintenanceBy(by: by, cost: cost),
    (null, null) => cost,
  };
}

/// "Última vez: 12/03/2026, aos 14 500 km", or "Ainda sem registo".
String maintenanceLastText(
  MaintenanceDue due, {
  AppLanguage language = .portuguese,
}) => serviceWhenText(due.last, language: language, last: true);

/// When a job was done: "12/03/2026 · 14 500 km" for the history,
/// "Última vez: 12/03/2026, aos 14 500 km" with [last] (the bars).
String serviceWhenText(
  ServiceDraft? done, {
  AppLanguage language = .portuguese,
  bool last = false,
}) {
  final strings = language.messages;
  if (done == null) return strings.myBikeServiceNotLogged;
  final day = Formatters.date(done.doneOn);
  final km = done.km == null
      ? null
      : Formatters.mileage(done.km, language: language);
  if (!last) return km == null ? day : '$day · $km';
  return km == null
      ? strings.myBikeServiceLast(day: day)
      : strings.myBikeServiceLastAt(day: day, km: km);
}

/// A history row's second line: the cost and the workshop, those given.
String? serviceExtraText(
  ServiceDraft done, {
  AppLanguage language = .portuguese,
}) {
  final parts = [
    if (done.cost case final cost?) Formatters.price(cost, language: language),
    if (done.workshop case final workshop?) workshop,
  ];
  return parts.isEmpty ? null : parts.join(' · ');
}

/// An amount in euros as typed ("45", "45,50", "1 200", "1.200"); null
/// when blank; -1 when it is not one.
double? _euros(String text) {
  final t = text.replaceAll(RegExp(r'\s'), '');
  if (t.isEmpty) return null;
  if (RegExp(r'^\d+([.,]\d{1,2})?$').hasMatch(t)) {
    return double.parse(t.replaceAll(',', '.'));
  }
  if (RegExp(r'^\d{1,3}(\.\d{3})+(,\d{1,2})?$').hasMatch(t)) {
    return double.parse(t.replaceAll('.', '').replaceAll(',', '.'));
  }
  return -1;
}

String? _text(String text, int max) {
  final t = text.trim();
  return t.isEmpty ? null : t.substring(0, math.min(t.length, max));
}

/// The job as typed in the log form (N.208), within the database's limits
/// (`owned_bike_services`); null when the km or the cost is out of them.
/// The km, the cost, the workshop and the note may stay blank.
ServiceDraft? parseService({
  required MaintenanceKind job,
  required DateTime doneOn,
  required String km,
  required String cost,
  required String workshop,
  required String note,
}) {
  final k = wholeNumber(km);
  final c = _euros(cost);
  if (k != null && (k < 0 || k > 500000)) return null;
  if (c != null && (c < 0 || c > 100000)) return null;
  return ServiceDraft(
    job: job,
    doneOn: DateTime(doneOn.year, doneOn.month, doneOn.day),
    km: k,
    cost: c,
    workshop: _text(workshop, 80),
    note: _text(note, 500),
  );
}

/// The odometer reading a logged [job] gives bike [bike] (N.206, N.208):
/// its km on its day, when it is no older than the bike's latest reading
/// with no fewer km, and no fewer than at purchase; null otherwise (an old
/// job logged late leaves the reading alone).
OdometerReading? readingFromService(OwnedBike bike, ServiceDraft job) {
  final km = job.km;
  if (km == null) return null;
  if (km < (bike.purchase.mileageAtPurchase ?? 0)) return null;
  if (bike.odometer case final reading?
      when _daysBetween(reading.on, job.doneOn) < 0 || km < reading.km) {
    return null;
  }
  return (km: km, on: job.doneOn);
}
