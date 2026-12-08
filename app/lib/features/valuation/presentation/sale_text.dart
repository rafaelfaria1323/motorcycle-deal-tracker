import 'dart:math';

import '../../../core/formatting/formatters.dart';
import '../../../core/localization/localizations.dart';
import '../../listings/domain/entities/listing_filters.dart';
import '../../listings/presentation/offer_text.dart';
import '../../market/domain/entities/market_behaviour.dart';
import '../domain/entities/bike_value.dart';
import '../domain/entities/owned_bike.dart';
import '../domain/entities/sale_month.dart';
import 'bike_value_text.dart';
import 'maintenance_text.dart';
import 'ownership_cost.dart' show roughPrice;

/// A calendar month counts for the best month to sell only with this many
/// ads put up in it (`sale_months`, N.198).
const saleMonthMinAds = 30;

/// `monthName`'s keys, January first (letters only: the resource check
/// tells a select's cases from placeholders by them).
const monthKeys = [
  'jan',
  'feb',
  'mar',
  'apr',
  'may',
  'jun',
  'jul',
  'aug',
  'sep',
  'oct',
  'nov',
  'dec',
];

/// What "Trocar por outra" offers on top of the bike's value, in euros.
const upgradeExtras = [1000, 2000, 3000];

/// The price to ask (Quanto vale's) and the least to accept: the cheaper
/// quarter of the comparable bikes' adjusted prices, or a dealer's
/// trade-in when that is more ([floorIsTradeIn]); never above the asking
/// price. Null below [minComparables] listings.
typedef SalePrices = ({
  double value,
  double asking,
  double floor,
  bool floorIsTradeIn,
});

SalePrices? salePrices(BikeValue value, MarketBehaviour? market) {
  final figures = bikeValueFigures(value, market);
  if (figures == null) return null;
  final low = (figures.low / offerStep).floor() * offerStep;
  final floor = min(max(low, figures.tradeIn), figures.asking);
  return (
    value: figures.estimate,
    asking: figures.asking,
    floor: floor,
    floorIsTradeIn: figures.tradeIn > low,
  );
}

/// "Não aceite menos de 6 300 €: ...".
String saleFloorLine(SalePrices prices, {AppLanguage language = .portuguese}) {
  final messages = language.messages;
  final price = Formatters.price(prices.floor, language: language);
  return prices.floorIsTradeIn
      ? messages.sellFloorTradeIn(price: price)
      : messages.sellFloor(price: price);
}

/// The month whose ads most often sold within 30 days, among those with
/// [saleMonthMinAds] ads; the earlier month on a tie; null when none has
/// enough.
SaleMonth? bestSaleMonth(List<SaleMonth> months) {
  SaleMonth? best;
  for (final month in _counted(months)) {
    if (best == null || month.soldPct! > best.soldPct!) best = month;
  }
  return best;
}

Iterable<SaleMonth> _counted(List<SaleMonth> months) =>
    months.where((m) => m.ads >= saleMonthMinAds && m.soldPct != null);

/// "Quando anunciar": the best month and how it compares with the year,
/// whether it is this month, and how many months the answer rests on.
List<String> saleMonthLines(
  List<SaleMonth> months,
  DateTime today, {
  AppLanguage language = .portuguese,
}) {
  final messages = language.messages;
  final best = bestSaleMonth(months);
  if (best == null) return [messages.sellMonthFewData];
  final counted = _counted(months).toList();
  final ads = counted.fold<int>(0, (sum, m) => sum + m.ads);
  final sold = counted.fold<int>(0, (sum, m) => sum + m.soldWithin30);
  String percent(double value) =>
      Formatters.percent(value.round(), language: language);
  return [
    messages.sellBestMonth(
      month: messages.monthName(month: monthKeys[best.month - 1]),
      percent: percent(best.soldPct!),
      average: percent(100 * sold / ads),
    ),
    if (best.month == today.month) messages.sellBestMonthIsNow,
    if (counted.length < 12) messages.sellMonthsSoFar(count: counted.length),
  ];
}

/// The ad to paste (N.198), always in Portuguese, the sites' buyers'
/// language: a title, then the bike, its E-Clutch, the jobs logged (the
/// latest of each, N.210) and the price. Only what the app knows; the
/// seller adds the rest. Never a name, a phone number, a cost or a note.
String saleAdText(OwnedBike bike, {int? mileage, double? asking}) {
  const language = AppLanguage.portuguese;
  final messages = language.messages;
  final name = [bike.name, if (bike.purchase.eClutch) 'E-Clutch'].join(' ');
  final year = '${bike.purchase.year}';
  final km = mileage == null
      ? null
      : Formatters.mileage(mileage, language: language);
  final services = latestServices(bike.services);
  return [
    [messages.sellAdHeadline(bike: name, year: year), ?km].join(' · '),
    '',
    if (km == null)
      messages.sellAdBody(bike: name, year: year)
    else
      messages.sellAdBodyMileage(bike: name, year: year, mileage: km),
    if (services.isNotEmpty) ...[
      '',
      messages.sellAdMaintenance,
      for (final done in services) '- ${_adServiceLine(done)}',
      if (asking != null) '',
    ],
    if (asking != null)
      messages.sellAdPrice(price: Formatters.price(asking, language: language)),
  ].join('\n');
}

/// The latest log of each job (N.210), in the jobs' order.
List<ServiceDraft> latestServices(List<ServiceRecord> services) => [
  for (final kind in MaintenanceKind.values) ?lastDone(services, kind),
];

String _monthYear(DateTime d) =>
    '${d.month.toString().padLeft(2, '0')}/${d.year}';

/// "Revisão: 03/2026, aos 14 500 km" (the month is enough for an ad).
String _adServiceLine(ServiceDraft done) {
  const language = AppLanguage.portuguese;
  final messages = language.messages;
  final job = maintenanceKindName(done.job, language: language);
  final month = _monthYear(done.doneOn);
  return done.km == null
      ? messages.sellAdService(job: job, month: month)
      : messages.sellAdServiceAt(
          job: job,
          month: month,
          km: Formatters.mileage(done.km, language: language),
        );
}

/// The whole log to send a buyer (N.210), in Portuguese like the ad: a
/// title, then each job, the latest first, with its day, km and workshop
/// (no cost or note: the owner adds what they want). Null without a log.
String? saleHistoryText(OwnedBike bike) {
  if (bike.services.isEmpty) return null;
  const language = AppLanguage.portuguese;
  final done = [for (final (id: _, :done) in bike.services) done]
    ..sort((a, b) {
      final byDay = b.doneOn.compareTo(a.doneOn);
      return byDay != 0 ? byDay : (b.km ?? -1).compareTo(a.km ?? -1);
    });
  return [
    language.messages.sellHistoryHeadline(
      bike: bike.name,
      year: '${bike.purchase.year}',
    ),
    '',
    for (final d in done)
      [
        Formatters.date(d.doneOn),
        if (d.km case final km?) Formatters.mileage(km, language: language),
        maintenanceKindName(d.job, language: language),
        ?d.workshop,
      ].join(' · '),
  ].join('\n');
}

/// A job due soon counts for "Antes de anunciar" from this cost (N.210):
/// a buyer takes it off the price; brake fluid alone doesn't move it.
const saleJobMinCost = 100.0;

/// "Antes de anunciar" (N.210): the costly jobs due, or in the last tenth
/// of their interval, at [mileage] on [today]; the due ones first.
List<MaintenanceDue> saleJobsDue(
  OwnedBike bike, {
  required int? mileage,
  required DateTime today,
}) => [
  for (final due in bikeMaintenance(bike, mileage: mileage, today: today))
    if (maintenanceSoon(due) && due.cost >= saleJobMinCost) due,
];

/// "Revisão: faltam 900 km, cerca de 180 €", or "...: na hora de fazer".
String saleJobLine(MaintenanceDue due, {AppLanguage language = .portuguese}) {
  final messages = language.messages;
  final job = maintenanceName(due, language: language);
  final cost = roughPrice(due.cost, language: language);
  return maintenanceIsDue(due)
      ? messages.sellJobDueNow(job: job, cost: cost)
      : messages.sellJobDueSoon(
          job: job,
          left: maintenanceLeftText(due, language: language),
          cost: cost,
        );
}

/// "Trocar por outra": the bikes of the same year or newer priced from
/// the bike's value up to [extra] € more, the best deals first.
ListingFilters upgradeFilters(OwnedBike bike, double value, int extra) =>
    ListingFilters(
      minYear: bike.purchase.year,
      minPrice: (value / offerStep).floor() * offerStep,
      maxPrice: (value / offerStep).floor() * offerStep + extra,
    );

/// "Ver motas de 2021 ou mais novas até 9 300 €".
String upgradeButtonText(
  OwnedBike bike,
  double value,
  int extra, {
  AppLanguage language = .portuguese,
}) => language.messages.sellUpgradeSee(
  year: '${bike.purchase.year}',
  price: Formatters.price(
    upgradeFilters(bike, value, extra).maxPrice,
    language: language,
  ),
);

/// The photos a buyer looks for, in the order to take them.
List<String> salePhotoChecklist({AppLanguage language = .portuguese}) {
  final m = language.messages;
  return [
    m.sellPhotoLight,
    m.sellPhotoSides,
    m.sellPhotoDash,
    m.sellPhotoWear,
    m.sellPhotoMarks,
  ];
}

/// The papers to have ready, and the steps after the sale.
List<String> saleDocumentChecklist({AppLanguage language = .portuguese}) {
  final m = language.messages;
  return [
    m.sellDocRegistration,
    m.sellDocService,
    m.sellDocKeys,
    m.sellDocIuc,
    m.sellDocTransfer,
    m.sellDocInsurance,
  ];
}

/// A checklist's line in "Preparar a venda" (N.219): how many things it
/// has, then how many of them are ticked.
String saleChecklistLine(
  int done,
  int count, {
  AppLanguage language = .portuguese,
}) => done == 0
    ? language.messages.sellChecklistCount(count: count)
    : language.messages.sellChecklistDone(done: done, count: count);
