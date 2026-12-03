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
/// language: a title, then the bike, its E-Clutch, and the price. Only
/// what the app knows; the seller adds the rest. Never a name or a phone
/// number.
String saleAdText(OwnedBike bike, {int? mileage, double? asking}) {
  const language = AppLanguage.portuguese;
  final messages = language.messages;
  final name = [bike.name, if (bike.purchase.eClutch) 'E-Clutch'].join(' ');
  final year = '${bike.purchase.year}';
  final km = mileage == null
      ? null
      : Formatters.mileage(mileage, language: language);
  return [
    [messages.sellAdHeadline(bike: name, year: year), ?km].join(' · '),
    '',
    if (km == null)
      messages.sellAdBody(bike: name, year: year)
    else
      messages.sellAdBodyMileage(bike: name, year: year, mileage: km),
    if (asking != null)
      messages.sellAdPrice(price: Formatters.price(asking, language: language)),
  ].join('\n');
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
