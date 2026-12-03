import '../../../core/formatting/formatters.dart';
import '../../../core/localization/localizations.dart';
import '../domain/usage_feature.dart';
import '../domain/usage_report.dart';

/// A feature's name in "Utilização", from its wire name; an unknown one
/// (from a newer app) shows as stored.
String usageFeatureLabel(String wire, {required AppLanguage language}) {
  final strings = language.messages;
  return switch (UsageFeature.fromWire(wire)) {
    null => wire,
    .appOpen => strings.usageAppOpen,
    .deals => strings.deals,
    .adPage => strings.usageAdPage,
    .adPhotos => strings.usageAdPhotos,
    .adOriginal => strings.usageAdOriginal,
    .adReport => strings.listingReport,
    .favourites => strings.favourites,
    .searches => strings.searches,
    .alerts => strings.alerts,
    .more => strings.more,
    .models => strings.models,
    .market => strings.marketByModel,
    .bikeValue => strings.bikeValueTitle,
    .importCalc => strings.importedBike,
    .checkAd => strings.checkAdTitle,
    .adShortcut => strings.adShortcutTitle,
    .compare => strings.compare,
    .weeklySummary => strings.weeklySummary,
    .myBikes => strings.myBike,
    .dealer => strings.dealerListingLabels,
    .guides => strings.maintenanceGuides,
    .sharedList => strings.sharedListTitle,
    .firstMinute => strings.usageFirstMinute,
    .accuracy => strings.accuracyTitle,
    .sellBike => strings.sellTitle,
  };
}

/// Under a feature: its uses in 30 and 7 days, the sessions that used it
/// and their average (the 30 days' uses per session, one decimal; N.196).
String usageFeatureLine(FeatureUses uses, {required AppLanguage language}) =>
    language.messages.usageFeatureLine(
      uses30: uses.uses30,
      uses7: uses.uses7,
      accounts: uses.accounts30,
      average: Formatters.decimal(
        uses.accounts30 == 0 ? 0 : uses.uses30 / uses.accounts30,
        language: language,
      ),
    );

/// Under the bars of the last 30 days: today's sessions and the most in
/// one day (also what a screen reader says for the bars).
String usageDailySummary(UsageReport report, {required AppLanguage language}) {
  final daily = report.daily;
  final most = daily.fold(0, (m, d) => d.accounts > m ? d.accounts : m);
  return language.messages.usageDailySummary(
    today: daily.isEmpty ? 0 : daily.last.accounts,
    most: most,
  );
}
