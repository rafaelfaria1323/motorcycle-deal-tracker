/// A kind of notification an account can turn off for all its devices
/// (N.207; `notification_preferences.muted`, the collector's
/// `notificationKinds`). Only the push is left out: alerts still show in
/// Alertas, the weekly summary in Mais. Answers to what the person asked
/// for and the test notification always go.
enum NotificationKind {
  newListing('new_listing'),
  backOnMarket('back_on_market'),
  priceReduction('price_reduction'),
  priceIncrease('price_increase'),
  targetPriceReached('target_price_reached'),
  excellentOpportunity('excellent_opportunity'),
  listingRemoved('listing_removed'),
  weeklySummary('weekly_summary'),
  bikeValueMonth('bike_value_month'),
  recall('recall'),
  visitReminder('visit_reminder'),
  bikeReminder('bike_reminder'),
  runHealth('run_health'),
  adminNotice('admin_notice');

  const NotificationKind(this.code);

  /// The database's and the collector's name.
  final String code;

  /// The alerts (an `alert_type` each), shown in Alertas too.
  static const alerts = [
    newListing,
    backOnMarket,
    priceReduction,
    priceIncrease,
    targetPriceReached,
    excellentOpportunity,
    listingRemoved,
  ];

  /// The other pushes of every account.
  static const others = [
    weeklySummary,
    bikeValueMonth,
    recall,
    visitReminder,
    bikeReminder,
  ];

  /// Only admins get these.
  static const admin = [runHealth, adminNotice];

  /// The kinds [account] can receive: admins' ones only for admins.
  static List<NotificationKind> forAccount({required bool admin}) => [
    ...alerts,
    ...others,
    if (admin) ...NotificationKind.admin,
  ];

  /// The kind named [code]; null for one this app doesn't know.
  static NotificationKind? fromCode(String code) {
    for (final kind in values) {
      if (kind.code == code) return kind;
    }
    return null;
  }
}
