import '../../../core/formatting/formatters.dart';
import '../../../core/localization/localizations.dart';
import '../domain/entities/owned_bike.dart';

/// "Depois da compra" (N.213): what to do on the day a bike is collected
/// and in the weeks after, ticked in "A minha mota" and kept with the bike
/// (`owned_bikes.handover_done`).

/// The registration in the buyer's name is due within this many days of
/// the purchase (Decreto-Lei 54/75, art. 5.º).
const registrationDays = 60;

/// The checklist shows for this many days after the purchase, until every
/// point is done.
const handoverShownDays = 90;

/// The deadline reads as near from this many days before it.
const handoverDeadlineNearDays = 7;

/// One point. [key] is what the database stores (never change it; a new
/// point gets a new key).
class const HandoverItem(
  final String key,
  final String title,
  final String hint,
);

class const HandoverSection(final String title, final List<HandoverItem> items);

/// The day the registration is due by.
DateTime registrationDeadline(OwnedBike bike) {
  final bought = bike.purchase.boughtOn;
  return DateTime(bought.year, bought.month, bought.day + registrationDays);
}

/// The points, in two groups: on the day, then the days after.
List<HandoverSection> handoverChecklist(
  OwnedBike bike, {
  AppLanguage language = .portuguese,
}) {
  final m = language.messages;
  return [
    HandoverSection(m.handoverOnTheDay, [
      HandoverItem('insurance', m.handoverInsurance, m.handoverInsuranceHint),
      HandoverItem(
        'registration_request',
        m.handoverRequest,
        m.handoverRequestHint,
      ),
      HandoverItem('sale_note', m.handoverSaleNote, m.handoverSaleNoteHint),
      HandoverItem('papers_keys', m.handoverPapers, m.handoverPapersHint),
    ]),
    HandoverSection(m.handoverAfter, [
      HandoverItem(
        'registered',
        m.handoverRegistered,
        m.handoverRegisteredHint(
          date: Formatters.date(registrationDeadline(bike)),
        ),
      ),
      HandoverItem('iuc', m.handoverIuc, m.handoverIucHint),
      HandoverItem('first_service', m.handoverService, m.handoverServiceHint),
    ]),
  ];
}

/// Every point's key.
List<String> handoverKeys(OwnedBike bike) => [
  for (final section in handoverChecklist(bike)) ...[
    for (final item in section.items) item.key,
  ],
];

/// How many points of [bike] are done (keys of points no longer listed
/// are not counted).
int handoverDoneCount(OwnedBike bike) =>
    handoverKeys(bike).where(bike.handoverDone.contains).length;

/// Shown from the purchase for [handoverShownDays], until every point is
/// done; not for a bike bought on a later day than [today].
bool handoverShown(OwnedBike bike, {required DateTime today}) {
  final bought = bike.purchase.boughtOn;
  final days = DateTime(
    today.year,
    today.month,
    today.day,
  ).difference(DateTime(bought.year, bought.month, bought.day)).inDays;
  return days >= 0 &&
      days <= handoverShownDays &&
      handoverDoneCount(bike) < handoverKeys(bike).length;
}

/// The registration is near its deadline or past it, and not done.
bool handoverDeadlineNear(OwnedBike bike, {required DateTime today}) {
  if (bike.handoverDone.contains('registered')) return false;
  final day = DateTime(today.year, today.month, today.day);
  return registrationDeadline(bike).difference(day).inDays <=
      handoverDeadlineNearDays;
}

/// "2 de 7 feitos. Registo até 5/02/2027." (or how late it is), the row's
/// subtitle.
String handoverSummary(
  OwnedBike bike, {
  required DateTime today,
  AppLanguage language = .portuguese,
}) {
  final m = language.messages;
  final done = m.handoverDone(
    done: handoverDoneCount(bike),
    total: handoverKeys(bike).length,
  );
  if (bike.handoverDone.contains('registered')) return done;
  final deadline = registrationDeadline(bike);
  final day = DateTime(today.year, today.month, today.day);
  final date = Formatters.date(deadline);
  return day.isAfter(deadline)
      ? m.handoverSummaryLate(done: done, date: date)
      : m.handoverSummary(done: done, date: date);
}
