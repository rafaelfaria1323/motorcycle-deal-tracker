/// What the app counts (16.6, N.193): a screen opened or a tool used, by
/// its wire name in `feature_usage`. Numbers only: never which ad, search
/// or page address.
enum UsageFeature {
  appOpen('app_open'),
  deals('deals'),
  adPage('ad_page'),
  adPhotos('ad_photos'),
  adOriginal('ad_original'),
  adReport('ad_report'),
  favourites('favourites'),
  searches('searches'),
  alerts('alerts'),
  more('more'),
  models('models'),
  market('market'),
  bikeValue('bike_value'),
  importCalc('import_calc'),
  checkAd('check_ad'),
  adShortcut('ad_shortcut'),
  compare('compare'),
  weeklySummary('weekly_summary'),
  myBikes('my_bikes'),
  dealer('dealer'),
  guides('guides'),
  sharedList('shared_list'),
  firstMinute('first_minute'),
  accuracy('accuracy'),
  sellBike('sell_bike');

  const UsageFeature(this.wire);

  /// The name stored (lowercase, `^[a-z][a-z0-9_]{1,39}$` in SQL).
  final String wire;

  static UsageFeature? fromWire(String wire) {
    for (final feature in values) {
      if (feature.wire == wire) return feature;
    }
    return null;
  }
}

/// The screen an address shows, or null for the pages not counted (the
/// admins' own, an invite, an unknown address).
UsageFeature? usageFeatureForPath(String path) {
  final parts = path.split('/').where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return null;
  return switch (parts) {
    ['deals'] => .deals,
    ['deals', _] => .adPage,
    ['deals', _, 'photos'] => .adPhotos,
    ['favourites'] => .favourites,
    ['searches'] => .searches,
    ['alerts'] => .alerts,
    ['more'] => .more,
    ['models'] => .models,
    ['market'] => .market,
    ['worth'] => .bikeValue,
    ['import'] => .importCalc,
    ['check-ad'] => .checkAd,
    ['ad-shortcut'] => .adShortcut,
    ['compare'] => .compare,
    ['summary'] => .weeklySummary,
    ['my-bike'] || ['my-bike', 'maintenance'] => .myBikes,
    ['dealer'] => .dealer,
    ['maintenance'] || ['maintenance-guide'] => .guides,
    ['share'] || ['shared-favourites'] => .sharedList,
    ['accuracy'] => .accuracy,
    ['sell'] => .sellBike,
    _ => null,
  };
}
