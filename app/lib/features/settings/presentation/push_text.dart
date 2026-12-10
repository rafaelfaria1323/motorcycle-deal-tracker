import '../../../core/platform/push.dart';
import '../domain/notification_kind.dart';
import '../domain/quiet_hours.dart';
import '../../../core/localization/localizations.dart';

/// The subtitle of "Notificações neste aparelho" in Mais.
String pushSubtitle(
  PushState state, {
  required bool signedIn,
  AppLanguage language = .portuguese,
}) {
  if (!signedIn) return language.messages.signInToReceiveAlertsOnThisDevice;
  return switch (state) {
    PushState.on => language.messages.pushEnabled,
    PushState.off => language.messages.receiveAlertsOnThisDeviceTapToOpen,
    PushState.needsHomeScreen =>
      language.messages.onIPhoneOpenAppFromHomeScreenShare,
    PushState.denied => language.messages.pushBlocked,
    PushState.unsupported =>
      language.messages.thisBrowserDoesNotSupportNotifications,
    PushState.nativeApp => language.messages.pushNotConfiguredAndroid,
  };
}

/// Whether the switch can be used.
bool pushSwitchEnabled(PushState state, {required bool signedIn}) =>
    signedIn && (state == .on || state == .off);

/// The subtitle of "Horas de silêncio" in Mais.
String quietHoursSubtitle(
  QuietHours hours, {
  AppLanguage language = .portuguese,
}) => hours.enabled
    ? language.messages.quietHoursOn(
        start: quietHourText(hours.startHour),
        end: quietHourText(hours.endHour),
      )
    : language.messages.quietHoursOff;

/// An hour of the day as a time: 8 -> "08:00".
String quietHourText(int hour) => '${hour.toString().padLeft(2, '0')}:00';

/// A kind of notification's name in "Tipos de notificação" (N.207).
String notificationKindName(
  NotificationKind kind, {
  AppLanguage language = .portuguese,
}) {
  final messages = language.messages;
  return switch (kind) {
    .newListing => messages.notificationKindNewListing,
    .backOnMarket => messages.notificationKindBackOnMarket,
    .priceReduction => messages.notificationKindPriceReduction,
    .priceIncrease => messages.notificationKindPriceIncrease,
    .targetPriceReached => messages.notificationKindTargetPrice,
    .excellentOpportunity => messages.notificationKindExcellent,
    .listingRemoved => messages.notificationKindRemoved,
    .weeklySummary => messages.weeklySummary,
    .bikeValueMonth => messages.notificationKindBikeValue,
    .recall => messages.notificationKindRecall,
    .visitReminder => messages.notificationKindVisit,
    .bikeReminder => messages.notificationKindBikeReminder,
    .runHealth => messages.notificationKindRunHealth,
    .adminNotice => messages.notificationKindAdminNotice,
  };
}

/// What a kind covers, where its name alone doesn't say; null otherwise.
String? notificationKindHint(
  NotificationKind kind, {
  AppLanguage language = .portuguese,
}) {
  final messages = language.messages;
  return switch (kind) {
    .newListing => messages.notificationKindNewListingHint,
    .backOnMarket => messages.notificationKindBackOnMarketHint,
    .targetPriceReached => messages.notificationKindTargetPriceHint,
    .bikeValueMonth => messages.notificationKindBikeValueHint,
    .recall => messages.notificationKindRecallHint,
    .visitReminder => messages.notificationKindVisitHint,
    .bikeReminder => messages.notificationKindBikeReminderHint,
    .runHealth => messages.notificationKindRunHealthHint,
    .adminNotice => messages.notificationKindAdminNoticeHint,
    .priceReduction ||
    .priceIncrease ||
    .excellentOpportunity ||
    .listingRemoved ||
    .weeklySummary => null,
  };
}

/// The subtitle of "Tipos de notificação": all on, the one or two turned
/// off by name, or how many. Only the kinds the account can receive
/// ([admin]) count.
String notificationTypesSubtitle(
  Set<NotificationKind> muted, {
  required bool admin,
  AppLanguage language = .portuguese,
}) {
  final messages = language.messages;
  final off = [
    for (final kind in NotificationKind.forAccount(admin: admin))
      if (muted.contains(kind)) notificationKindName(kind, language: language),
  ];
  return switch (off) {
    [] => messages.notificationTypesAllOn,
    [final one] => messages.notificationTypesOffList(names: one),
    [final first, final second] => messages.notificationTypesOffTwo(
      first: first,
      second: second,
    ),
    _ => messages.notificationTypesOffCount(count: off.length),
  };
}
