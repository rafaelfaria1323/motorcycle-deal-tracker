import '../../../core/formatting/formatters.dart';
import '../domain/entities/dealer_reliability.dart';
import '../domain/entities/listing.dart';
import 'offer_text.dart';
import '../../../core/localization/localizations.dart';

/// Below this many bikes the figures say little about a dealer.
const minDealerBikes = 5;

/// The name to look the listing's dealer up by, trimmed; null for private
/// or unknown sellers (their names are never stored) and empty names.
String? dealerLookupName(Listing listing) {
  if (listing.sellerType != .dealer) return null;
  final name = listing.sellerName?.trim();
  return name == null || name.isEmpty ? null : name;
}

/// The dealer page's two lists (N.72): the ads still for sale and the
/// ones gone, each in the order the database gives.
({List<Listing> live, List<Listing> gone}) dealerAdsByStatus(
  List<Listing> ads,
) => (
  live: [
    for (final ad in ads)
      if (ad.isLive) ad,
  ],
  gone: [
    for (final ad in ads)
      if (!ad.isLive) ad,
  ],
);

/// A gone ad's row on the dealer's page: its last price and how long we
/// saw it on sale, "6 400 € · 34 dias à venda" (N.190): counted as
/// [daysOnSale] counts (from the site's publication date, else the first
/// time we saw it) up to the last time we saw it. Either part is left out
/// when unknown; a placeholder price is no price.
String goneAdLine(Listing ad, {AppLanguage language = .portuguese}) {
  final last = ad.lastSeenAt;
  final days = last == null ? null : daysOnSale(ad, now: last);
  return [
    if (ad.askingPrice case final price?)
      Formatters.price(price, language: language),
    if (days != null) language.messages.daysOnSale(count: days),
  ].join(' · ');
}

/// "Motos Lda: 12 motas vistas desde 21/08/2026 (5 à venda)".
String dealerHeadline(
  DealerReliability d, {
  AppLanguage language = .portuguese,
}) {
  final since = d.firstSeenAt;
  return language.messages.dealerBikesLine(
    name: d.name,
    bikes: d.bikes,
    since: since == null
        ? ''
        : language.messages.since(date: Formatters.date(since)),
    live: d.live.toString(),
  );
}

/// How many kinds of warning sign the dealer's ads show: repeats put up
/// again, sharp price changes, no mileage, posted twice.
int dealerWarningCount(DealerReliability d) => [
  d.relisted,
  d.sharpChanges,
  d.missingMileage,
  d.repeated,
].where((n) => n > 0).length;

/// The dealer as one line (N.217): "Motos Lda: 2 sinais de alerta".
String dealerRowLine(
  DealerReliability d, {
  AppLanguage language = .portuguese,
}) =>
    language.messages.dealerRowLine(name: d.name, count: dealerWarningCount(d));

/// One line per warning sign found in the dealer's ads, then how often it
/// lowered its prices; a reassuring line when there are no warning signs.
List<String> dealerLines(
  DealerReliability d, {
  AppLanguage language = .portuguese,
}) {
  String share(int n) => language.messages.countOfTotal(
    n: (n).toString(),
    bikes: d.bikes.toString(),
  );
  final warnings = [
    if (d.relisted > 0)
      language.messages.dealerRelisted(share: share(d.relisted)),
    if (d.sharpChanges > 0)
      language.messages.dealerSharpChanges(share: share(d.sharpChanges)),
    if (d.missingMileage > 0)
      language.messages.dealerNoMileage(share: share(d.missingMileage)),
    if (d.repeated > 0) language.messages.dealerRepeated(repeated: d.repeated),
  ];
  return [
    if (warnings.isEmpty) language.messages.noWarningSignsInThisDealerSListings,
    ...warnings,
    d.dropped == 0
        ? language.messages.hasNotReducedAnyBikeSPriceYet
        : language.messages.dealerDropped(share: share(d.dropped)),
    if (d.bikes < minDealerBikes)
      language.messages.notEnoughDataAboutThisDealerYetFewer(
        minDealerBikes: (minDealerBikes).toString(),
      ),
  ];
}
