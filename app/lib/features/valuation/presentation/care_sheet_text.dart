import '../../../core/formatting/formatters.dart';
import '../../../core/localization/localizations.dart';
import '../../listings/domain/entities/bike_care_sheet.dart';
import '../../listings/presentation/listing_detail_text.dart';
import 'maintenance_guide_text.dart';

/// One line of a bike's care sheet (N.163).
enum CareItem {
  oilGrade,
  oilAmount,
  sparkPlug,
  tyres,
  chain,
  clutch,
  coolant,
  brakeFluid,
  battery,
}

/// The care sheet's lines a guide shows as "Valores da sua mota".
List<CareItem> guideCareItems(MaintenanceGuide guide) => switch (guide) {
  .chain => const [CareItem.chain],
  .oil => const [CareItem.oilGrade, CareItem.oilAmount],
  .tyres => const [CareItem.tyres],
  .brakes => const [CareItem.brakeFluid],
  .coolant => const [CareItem.coolant],
  .battery => const [CareItem.battery],
  .service => const [
    CareItem.oilGrade,
    CareItem.oilAmount,
    CareItem.sparkPlug,
    CareItem.clutch,
  ],
  .airFilter || .valves => const [],
};

/// [value] with as few decimals as it needs, at least [minDecimals] and
/// at most two ("2,6", "0,79", "2,25"; "2,0" with one).
String _figure(double value, AppLanguage language, {int minDecimals = 0}) {
  final hundredths = (value * 100).round();
  final needed = hundredths % 100 == 0
      ? 0
      : hundredths % 10 == 0
      ? 1
      : 2;
  return Formatters.decimal(
    value,
    decimals: needed < minDecimals ? minDecimals : needed,
    language: language,
  );
}

/// A pressure in kPa as bar, the unit Portugal's tyre pumps show ("2,25").
String _bar(int kpa, AppLanguage language) =>
    _figure(kpa / 100, language, minDecimals: 1);

/// [what] with its change interval when known ("1,6 l, mudar a cada 3
/// anos").
String _withInterval(String what, int? years, AppLanguage language) =>
    years == null
    ? what
    : language.messages.careChangeEvery(what: what, years: years);

/// One line's label and value; null when the sheet lacks its figures.
Fact? careFact(
  CareItem item,
  BikeCareSheet sheet, {
  AppLanguage language = .portuguese,
}) {
  final m = language.messages;
  String litres(double l) => '${_figure(l, language)} l';
  return switch (item) {
    .oilGrade => switch (sheet.oilGrade) {
      final grade? => (m.careOil, grade),
      null => null,
    },
    .oilAmount => switch ((sheet.oilLitres, sheet.oilFilterLitres)) {
      (final l?, final withFilter?) => (
        m.careOilAmount,
        m.careOilAmountWithFilter(
          litres: _figure(l, language),
          withFilter: _figure(withFilter, language),
        ),
      ),
      (final l?, null) => (
        m.careOilAmount,
        m.careOilAmountValue(litres: _figure(l, language)),
      ),
      _ => null,
    },
    .sparkPlug => switch (sheet.sparkPlug) {
      final plug? => (m.careSparkPlug, plug),
      null => null,
    },
    .tyres => switch ((sheet.tyreFrontKpa, sheet.tyreRearKpa)) {
      (final front?, final rear?) => (
        m.careTyres,
        m.careTyresValue(
          front: _bar(front, language),
          rear: _bar(rear, language),
        ),
      ),
      _ => null,
    },
    .chain => switch ((sheet.chainSlackMinMm, sheet.chainSlackMaxMm)) {
      (final min?, final max?) => (
        m.careChain,
        m.careChainValue(min: min, max: max),
      ),
      _ => null,
    },
    .clutch => switch ((sheet.clutchPlayMinMm, sheet.clutchPlayMaxMm)) {
      (final min?, final max?) => (
        m.careClutch,
        sheet.eClutch
            ? m.careClutchValueEClutch(min: min, max: max)
            : m.careClutchValue(min: min, max: max),
      ),
      _ => null,
    },
    .coolant => switch (sheet.coolantLitres) {
      final l? => (
        m.careCoolant,
        _withInterval(litres(l), sheet.coolantYears, language),
      ),
      null => null,
    },
    .brakeFluid => switch (sheet.brakeFluid) {
      final fluid? => (
        m.careBrakeFluid,
        _withInterval(fluid, sheet.brakeFluidYears, language),
      ),
      null => null,
    },
    .battery => switch (sheet.battery) {
      final battery? => (m.careBattery, battery),
      null => null,
    },
  };
}

/// The lines of [items] the sheet has, in that order.
List<Fact> careFacts(
  BikeCareSheet? sheet, {
  List<CareItem> items = CareItem.values,
  AppLanguage language = .portuguese,
}) => [
  if (sheet != null)
    for (final item in items) ?careFact(item, sheet, language: language),
];

/// What a guide adds for a bike with Honda's E-Clutch (N.168), from its
/// owner's manual; none for a bike without it or a guide it doesn't touch.
List<String> eClutchNotes(
  MaintenanceGuide guide,
  BikeCareSheet? sheet, {
  AppLanguage language = .portuguese,
}) {
  if (sheet == null || !sheet.eClutch) return const [];
  final m = language.messages;
  return switch (guide) {
    .chain => [m.guideEClutchChain],
    .tyres => [m.guideEClutchTyres],
    .service => [m.guideEClutchService, m.guideEClutchPullAway],
    .oil ||
    .brakes ||
    .coolant ||
    .battery ||
    .airFilter ||
    .valves => const [],
  };
}

/// The makers' sites a manual may link to: `motorcycles_manual_url`'s and
/// `motorcycles_e_clutch_manual_url`'s (`database_mirror_test.dart`).
const manualHosts = {'www.hondamotopub.com', 'library.ymcapps.net'};

/// The maker's manual, when it is a link the app may open: https on the
/// makers' own sites, as the database requires.
Uri? manualLink(BikeCareSheet? sheet) {
  final uri = Uri.tryParse(sheet?.manualUrl ?? '');
  if (uri == null || uri.scheme != 'https') return null;
  return manualHosts.contains(uri.host) ? uri : null;
}
