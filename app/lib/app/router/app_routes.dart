abstract final class AppRoutes {
  static const deals = '/deals';
  static const searches = '/searches';
  static const alerts = '/alerts';
  static const more = '/more';
  static const models = '/models';
  static const modelMarket = '/market';
  static const bikeValue = '/worth';
  static const importBike = '/import';
  static const checkAd = '/check-ad';
  static const adShortcut = '/ad-shortcut';
  static const comparePath = '/compare';
  static const favourites = '/favourites';
  static const accounts = '/accounts';
  static const join = '/join';
  static const collectionStatus = '/collection-status';
  static const usage = '/usage';
  static const accuracy = '/accuracy';
  static const summary = '/summary';
  static const myBike = '/my-bike';
  static const sellBikePath = '/sell';
  static const bikeServicesPath = '/my-bike/maintenance';
  static const dealerPath = '/dealer';
  static const maintenanceGuidesPath = '/maintenance';
  static const maintenanceGuidePath = '/maintenance-guide';
  static const share = '/share';
  static const sharedFavouritesPath = '/shared-favourites';

  static String listingDetail(String id) => '$deals/$id';

  /// The `extra` of an ad opened from a list of ads (a plain string, so
  /// the browser's history keeps it): it opens on the part last read, to
  /// go through ads one after another. Opened any other way (a
  /// notification, an alert, a shared link) it starts on Avaliação.
  static const fromList = 'list';

  /// The `extra` of an ad opened by "Avaliar um anúncio" (N.195): its
  /// report comes first, ready to send.
  static const fromCheckAd = 'check-ad';

  /// A dealer's page (N.72), by the name its ads give.
  static String dealer(String name) =>
      '$dealerPath?name=${Uri.encodeQueryComponent(name)}';

  /// The maintenance guides (N.162), for one of the account's bikes
  /// (its brand and model, for the videos; [owned], its `owned_bikes` id,
  /// for its manual's figures, N.163) or for any.
  static String maintenanceGuides({String? bike, String? owned}) => Uri(
    path: maintenanceGuidesPath,
    queryParameters: _guideQuery(bike: bike, owned: owned),
  ).toString();

  /// One maintenance guide, by its name (`oil`), for [bike] or for any.
  static String maintenanceGuide(String guide, {String? bike, String? owned}) =>
      Uri(
        path: maintenanceGuidePath,
        queryParameters: {
          'guide': guide,
          ...?_guideQuery(bike: bike, owned: owned),
        },
      ).toString();

  static Map<String, String>? _guideQuery({String? bike, String? owned}) {
    final query = {'bike': ?bike, 'owned': ?owned};
    return query.isEmpty ? null : query;
  }

  /// "Vender a minha mota" (N.198) for the account's bike [owned] (its
  /// `owned_bikes` id).
  static String sellBike(String owned) =>
      '$sellBikePath?owned=${Uri.encodeQueryComponent(owned)}';

  /// A bike's maintenance and service log (N.208) for the account's bike
  /// [owned].
  static String bikeServices(String owned) =>
      '$bikeServicesPath?owned=${Uri.encodeQueryComponent(owned)}';

  /// Another account's favourites shown to this one (16.11).
  static String sharedFavourites(String owner) =>
      '$sharedFavouritesPath?owner=${Uri.encodeQueryComponent(owner)}';

  static String listingPhotos(String id) => '$deals/$id/photos';

  static String compare(List<String> ids) =>
      '$comparePath?ids=${ids.join(',')}';
}
