import '../../../core/formatting/formatters.dart';
import '../../../core/localization/localizations.dart';
import '../../listings/domain/entities/catalog_model.dart';
import '../../listings/presentation/score_explanation.dart' show eClutchLabel;
import '../domain/entities/bike_value.dart';
import '../domain/entities/owned_bike.dart';
import 'ownership_cost.dart';

/// Odometer readings are estimates: rounded to this.
const mileageStep = 100;

/// The bike's mileage today (N.67): the km at purchase plus the owner's
/// km a year (Mais' cost of ownership figures) for the time since; null
/// when the km at purchase is unknown.
int? mileageNow(
  OwnedBikeDraft purchase, {
  required int kmPerYear,
  required DateTime today,
}) {
  final start = purchase.mileageAtPurchase;
  if (start == null) return null;
  final bought = DateTime.utc(
    purchase.boughtOn.year,
    purchase.boughtOn.month,
    purchase.boughtOn.day,
  );
  final now = DateTime.utc(today.year, today.month, today.day);
  final days = now.difference(bought).inDays;
  if (days <= 0) return start;
  final km = start + kmPerYear * days / 365.25;
  return (km / mileageStep).round() * mileageStep;
}

/// The bike's card title: its model, "E-Clutch" when it has it (as Honda
/// names the version, N.168), and its year ("Honda CB650R E-Clutch 2024").
String ownedBikeTitle(OwnedBike bike) => [
  bike.name,
  if (bike.purchase.eClutch) eClutchLabel,
  bike.purchase.year,
].join(' ');

/// Whether a bike of a model offering Honda's E-Clutch from [from] (null:
/// never) and of the [year] typed may have it (N.168): every model year
/// from the first on.
bool eClutchOffered(int? from, String year) {
  final y = _wholeNumber(year);
  return from != null && y != null && y >= from;
}

/// "Comprada em 12/11/2026 por 5 600 €, com 12 000 km": what is known.
String purchaseText(
  OwnedBikeDraft purchase, {
  AppLanguage language = .portuguese,
}) {
  final strings = language.messages;
  final date = Formatters.date(purchase.boughtOn);
  final paid = purchase.pricePaid;
  final km = purchase.mileageAtPurchase;
  final bought = paid == null
      ? strings.boughtOn(date: date)
      : strings.boughtOnFor(
          date: date,
          price: Formatters.price(paid.toDouble(), language: language),
        );
  return km == null
      ? bought
      : strings.boughtWithMileage(
          bought: bought,
          mileage: Formatters.mileage(km, language: language),
        );
}

/// The bike's value against what was paid; null when either is unknown.
typedef ValueChange = ({double value, double change, double share});

ValueChange? valueChange(BikeValue value, int? pricePaid) {
  final estimate = value.estimate;
  if (estimate == null || pricePaid == null || pricePaid <= 0) return null;
  final change = estimate - pricePaid;
  return (value: estimate, change: change, share: change / pricePaid);
}

/// "Vale hoje cerca de 5 400 €" (from the live ads, as "Quanto vale a
/// minha mota"), or why it can't be told yet.
String valueTodayText(BikeValue value, {AppLanguage language = .portuguese}) {
  final estimate = value.estimate;
  return estimate == null
      ? language.messages.myBikeNoValueYet
      : language.messages.myBikeValueToday(
          price: roughPrice(estimate, language: language),
        );
}

/// "200 € (3,6 %) abaixo do que pagou"; "Mais ou menos o que pagou"
/// within 1 %.
String valueChangeText(ValueChange c, {AppLanguage language = .portuguese}) {
  final strings = language.messages;
  if (c.share.abs() < 0.01) return strings.myBikeAboutWhatYouPaid;
  final amount = roughPrice(c.change.abs(), language: language);
  final percent = Formatters.percent(
    c.share.abs() * 100,
    decimals: 1,
    language: language,
  );
  return c.change < 0
      ? strings.myBikeBelowWhatYouPaid(amount: amount, percent: percent)
      : strings.myBikeAboveWhatYouPaid(amount: amount, percent: percent);
}

/// How many months "Valor mês a mês" shows.
const monthsShown = 6;

/// "11/2026: cerca de 5 430 € (−120 €)": the latest [monthsShown] months'
/// values (N.80), each with its change from the month before it when
/// that is known and not under 10 €.
List<String> monthlyValueLines(
  List<MonthlyValue> values, {
  AppLanguage language = .portuguese,
}) {
  final strings = language.messages;
  final lines = <String>[];
  for (var i = 0; i < values.length && i < monthsShown; i++) {
    final v = values[i];
    final month = '${v.month.month.toString().padLeft(2, '0')}/${v.month.year}';
    final price = roughPrice(v.value, language: language);
    final change = i + 1 < values.length
        ? ((v.value - values[i + 1].value) / 10).round() * 10
        : 0;
    lines.add(
      change == 0
          ? strings.myBikeMonthValue(month: month, price: price)
          : strings.myBikeMonthValueChange(
              month: month,
              price: price,
              change:
                  '${change < 0 ? '−' : '+'}'
                  '${Formatters.price(change.abs().toDouble(), language: language)}',
            ),
    );
  }
  return lines;
}

/// What the maker's schedule asks for by the odometer.
enum MaintenanceKind { service, valveCheck }

typedef MaintenanceDue = ({
  MaintenanceKind kind,
  int atKm,
  int inKm,
  double cost,

  /// The interval it repeats at, for the bar (N.177).
  int everyKm,
});

/// The next service and valve check after [mileage] (the model's own
/// intervals, else its engine size's: [runningCostsFor]), soonest first.
/// A reading right on an interval counts as due now (0 km left).
List<MaintenanceDue> nextMaintenance(int mileage, RunningCostTable table) {
  MaintenanceDue next(MaintenanceKind kind, int every, double cost) {
    final atKm = mileage % every == 0
        ? mileage
        : (mileage ~/ every + 1) * every;
    return (
      kind: kind,
      atKm: atKm,
      inKm: atKm - mileage,
      cost: cost,
      everyKm: every,
    );
  }

  return [
    next(.service, table.serviceIntervalKm, table.service),
    next(.valveCheck, table.valveCheckKm, table.valveCheck),
  ]..sort((a, b) => a.inKm.compareTo(b.inKm));
}

/// How much of the interval has been ridden, 0 to 1: the bar (N.177).
double maintenanceProgress(MaintenanceDue due) => due.everyKm <= 0
    ? 1
    : ((due.everyKm - due.inKm) / due.everyKm).clamp(0, 1).toDouble();

/// Close enough to book it: the last tenth of the interval, or due now.
bool maintenanceSoon(MaintenanceDue due) => due.inKm * 10 <= due.everyKm;

/// "Revisão", "Afinação de válvulas".
String maintenanceName(
  MaintenanceDue due, {
  AppLanguage language = .portuguese,
}) {
  final strings = language.messages;
  return switch (due.kind) {
    MaintenanceKind.service => strings.myBikeService,
    MaintenanceKind.valveCheck => strings.myBikeValveCheck,
  };
}

/// "faltam 6 700 km", or "já" when it is due now: beside the job's name.
String maintenanceLeftText(
  MaintenanceDue due, {
  AppLanguage language = .portuguese,
}) {
  final strings = language.messages;
  return due.inKm == 0
      ? strings.myBikeMaintenanceDueNow
      : strings.myBikeMaintenanceLeft(
          left: Formatters.mileage(due.inKm, language: language),
        );
}

/// "aos 20 000 km · cerca de 180 €": under the bar.
String maintenanceDetailText(
  MaintenanceDue due, {
  AppLanguage language = .portuguese,
}) => language.messages.myBikeMaintenanceAt(
  at: Formatters.mileage(due.atKm, language: language),
  cost: roughPrice(due.cost, language: language),
);

/// A whole number as typed, thousands separators (spaces, dots) allowed;
/// null when blank; -1 when it is not a number.
int? _wholeNumber(String text) {
  final digits = text.replaceAll(RegExp(r'[\s.]'), '');
  if (digits.isEmpty) return null;
  return RegExp(r'^\d+$').hasMatch(digits) ? int.parse(digits) : -1;
}

/// The bike as typed in the purchase form, within the database's limits
/// (`owned_bikes`); null when something is out of them. The year is
/// required; the price and the km may stay blank.
OwnedBikeDraft? parseOwnedBike({
  required String motorcycleId,
  required String year,
  required String price,
  required String mileage,
  required DateTime boughtOn,
  String? listingId,
  bool eClutch = false,
}) {
  final y = _wholeNumber(year);
  final p = _wholeNumber(price);
  final km = _wholeNumber(mileage);
  if (y == null || y < 1950 || y > boughtOn.year + 1) return null;
  if (p != null && (p < 0 || p > 200000)) return null;
  if (km != null && (km < 0 || km > 500000)) return null;
  return OwnedBikeDraft(
    motorcycleId: motorcycleId,
    listingId: listingId,
    year: y,
    pricePaid: p,
    mileageAtPurchase: km,
    boughtOn: DateTime(boughtOn.year, boughtOn.month, boughtOn.day),
    eClutch: eClutch,
  );
}

/// The models a bike can be (N.170): the whole catalog, by name, not only
/// the followed ones, so a CB650R is picked as the CB650R (its manual's
/// figures, E-Clutch and videos) rather than added again as "CB 650".
/// [current], the bike's own model, stays in the list when the catalog
/// can't be read or no longer has it.
List<({String id, String name})> ownedBikeModels(
  List<CatalogModel> catalog, {
  ({String id, String name})? current,
}) {
  final models = [
    for (final m in catalog) (id: m.id, name: '${m.brand} ${m.model}'),
  ];
  if (current != null && !models.any((m) => m.id == current.id)) {
    models.add(current);
  }
  return models
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
}
