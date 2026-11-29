import '../domain/entities/catalog_model.dart';
import '../domain/entities/site_model.dart';
import 'tracked_models_text.dart';
import '../../../core/formatting/name_search.dart';
import '../../../core/localization/localizations.dart';

/// Brands by name (case and accents aside, then the id).
List<SiteMake> sortedMakes(List<SiteMake> makes) =>
    [...makes]..sort((a, b) => compareNames(a.name, a.id, b.name, b.id));

/// Standvirtual's models of a brand (it lists them all), by name.
List<SiteModel> pickerModels(List<SiteModel> models) => [
  for (final m in models)
    if (m.source == 'standvirtual') m,
]..sort((a, b) => compareNames(a.name, a.id, b.name, b.id));

/// Reads the optional engine size ("350", "350 cc"); empty means every
/// size.
({int? cc, String? error}) parseEngineCc(
  String text, {
  AppLanguage language = .portuguese,
}) {
  final cleaned = text.toLowerCase().replaceAll(RegExp(r'\s|cc'), '');
  if (cleaned.isEmpty) return (cc: null, error: null);
  final cc = int.tryParse(cleaned);
  if (cc == null || cc < 50 || cc > 2500) {
    return (cc: null, error: language.messages.engineSizeBetween50And2500Cc);
  }
  return (cc: cc, error: null);
}

/// The engine sizes that count as [cc]: sites and sellers round (the
/// Forza 350 has 330 cc), so 10 % either way.
({int min, int max}) engineRange(int cc) =>
    (min: (cc * 0.9).round(), max: (cc * 1.1).round());

/// The engine size a model's edit field starts with: the middle of its
/// range ("350" for 315-385), empty when every size matches (N.154).
String engineCcFieldText(CatalogModel m) =>
    switch ((m.engineCcMin, m.engineCcMax)) {
      (final min?, final max?) => ((min + max) / 2).round().toString(),
      _ => '',
    };

/// A model's corrected details from its edit fields (N.154). The stored
/// range stays as it is while the engine size field is untouched (a range
/// typed by hand, as the catalog's own, isn't always +-10 % of a size).
({
  int? min,
  int? max,
  List<String> aliases,
  String? error,
  String? aliasesError,
  bool changed,
})
modelDetailsEdit(
  CatalogModel m, {
  required String engineCc,
  required String aliases,
  AppLanguage language = .portuguese,
}) {
  final names = parseAliases(aliases);
  var min = m.engineCcMin;
  var max = m.engineCcMax;
  // The database's own limit.
  if (names.length > 20 || names.any((n) => n.length > 60)) {
    return (
      min: min,
      max: max,
      aliases: names,
      error: null,
      aliasesError: language.messages.aliasesTooMany,
      changed: false,
    );
  }
  if (engineCc.trim() != engineCcFieldText(m)) {
    final parsed = parseEngineCc(engineCc, language: language);
    if (parsed.error case final error?) {
      return (
        min: min,
        max: max,
        aliases: names,
        error: error,
        aliasesError: null,
        changed: false,
      );
    }
    final range = switch (parsed.cc) {
      final cc? => engineRange(cc),
      null => null,
    };
    min = range?.min;
    max = range?.max;
  }
  final changed =
      min != m.engineCcMin ||
      max != m.engineCcMax ||
      names.join('\u0000') != m.aliases.join('\u0000');
  return (
    min: min,
    max: max,
    aliases: names,
    error: null,
    aliasesError: null,
    changed: changed,
  );
}

/// The catalog name: the site's model, plus the engine size when one is
/// given and the name doesn't already say it ("Forza" + 350 -> "Forza 350").
String pickedModelName(String name, int? cc) {
  final trimmed = name.trim();
  if (cc == null || RegExp('(^|[^0-9])$cc(\$|[^0-9])').hasMatch(trimmed)) {
    return trimmed;
  }
  return '$trimmed $cc';
}

/// The Standvirtual search of a model; with an engine size, only ads that
/// mention it ("…/honda/forza/q-350").
String standvirtualSearchFor(String makeId, String modelId, int? cc) =>
    '$standvirtualSearchPrefix${Uri.encodeComponent(makeId)}/'
    '${Uri.encodeComponent(modelId)}${cc == null ? '' : '/q-$cc'}';

/// The same model in OLX's own list (OLX's ids differ for some models, so
/// the name counts too); null when OLX's list for the brand is unknown or
/// lacks it.
SiteModel? olxModelFor(List<SiteModel> models, SiteModel picked) {
  String key(String s) => s.toLowerCase().replaceAll(RegExp('[^a-z0-9]'), '');
  final olx = [
    for (final m in models)
      if (m.source == 'olx' && m.makeId == picked.makeId) m,
  ];
  return olx.where((m) => m.id == picked.id).firstOrNull ??
      olx.where((m) => key(m.name) == key(picked.name)).firstOrNull;
}

/// The OLX search of a model (the collector adds the year).
String olxSearchFor(String makeId, String modelId) =>
    '$olxSearchPrefix${Uri.encodeComponent(makeId)}/'
    '?search%5Bfilter_enum_modelo%5D%5B0%5D=${Uri.encodeQueryComponent(modelId)}';
