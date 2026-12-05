import '../../../core/localization/localizations.dart';
import 'maintenance_guide_text.dart';

/// Where to buy what a guide needs (N.202): a short list chosen by hand,
/// in the order of trust, not of price, with the price-first shop last
/// and said to be so. Fixed links, opened outside the app: nothing is
/// fetched and the app gets nothing from them.
enum GuideShop {
  /// The bike's brand's official dealer: genuine parts and its workshop,
  /// found on a map (no maker's site to keep up to date).
  dealer,

  /// Europe's largest chain of motorcycle gear and parts, in Portuguese.
  louis,

  /// A large European online parts shop with a Portuguese site.
  motea,

  /// A Spanish parts and gear shop with physical stores in Portugal, in
  /// Portuguese; Rafael has bought from it without trouble (N.204).
  motocard,

  /// A large UK shop: Portugal's VAT is charged at checkout (the EU's
  /// import scheme, up to 150 €); over that, duty may be due on delivery.
  sportsBikeShop,

  /// Tradeinn's motorcycle shop: the price first.
  motardinn,
}

/// The shops for [guide], the most trusted first. Valves are the
/// dealer's work; tyres need fitting and ship heavy, so no shop abroad
/// beyond the price-first one; a battery isn't sent from outside the EU.
List<GuideShop> shopsFor(MaintenanceGuide guide) => switch (guide) {
  .valves => const [.dealer],
  .tyres => const [.dealer, .motardinn],
  .battery ||
  .service => const [.dealer, .louis, .motea, .motocard, .motardinn],
  .chain || .oil || .brakes || .coolant || .airFilter => const [
    .dealer,
    .louis,
    .motea,
    .motocard,
    .sportsBikeShop,
    .motardinn,
  ],
};

/// One shop's name and what it is, in [language]. Shops' names are
/// never translated.
({String name, String note}) shopText(
  GuideShop shop, {
  AppLanguage language = .portuguese,
}) {
  final s = language.messages;
  return switch (shop) {
    .dealer => (name: s.guideShopDealer, note: s.guideShopDealerNote),
    .louis => (name: 'Louis', note: s.guideShopLouisNote),
    .motea => (name: 'Motea', note: s.guideShopMoteaNote),
    .motocard => (name: 'Motocard', note: s.guideShopMotocardNote),
    .sportsBikeShop => (
      name: 'SportsBikeShop',
      note: s.guideShopSportsBikeShopNote,
    ),
    .motardinn => (name: 'Motardinn', note: s.guideShopMotardinnNote),
  };
}

/// The page [shop] opens: for the dealer, a map search near the person
/// for [bike]'s official dealer, in [language]'s words.
Uri shopUrl(
  GuideShop shop, {
  String? bike,
  AppLanguage language = .portuguese,
}) => switch (shop) {
  .dealer => Uri.https('www.google.com', '/maps/search/', {
    'api': '1',
    'query': switch (bike?.trim()) {
      final name? when name.isNotEmpty =>
        language.messages.guideShopDealerSearch(bike: name),
      _ => language.messages.guideShopAnyDealerSearch,
    },
  }),
  .louis => Uri.https('www.louis.pt', '/'),
  .motea => Uri.https('www.motea.com', '/pt/'),
  .motocard => Uri.https('www.motocard.com', '/pt/'),
  .sportsBikeShop => Uri.https('www.sportsbikeshop.co.uk', '/'),
  .motardinn => Uri.https('www.tradeinn.com', '/motardinn/pt'),
};
