import 'catalog.dart';
import 'edit_distance.dart';

/// Decides which catalog model a listing is from the words sellers and sites
/// use. Shared by every source, so a bike is matched the same way wherever
/// it is listed.
class ModelResolver(final Catalog catalog) {
  this {
    for (final entry in catalog.entries) {
      (_byBrand[normalizeKey(entry.brand)] ??= []).add(_ModelRule(entry));
    }
  }

  final _byBrand = <String, List<_ModelRule>>{};
  static final _wordSeparator = RegExp(r'[^a-z0-9]+');
  static final _engineToken = RegExp(r'^[0-9]+cc$');

  /// The catalog model, or null when it is not clearly one.
  ///
  /// [text] holds everything that names the model (model, version, title);
  /// [family] is the site's own model field ("CB", "R"), used with
  /// [engineCc] when the text names only the family.
  CatalogEntry? resolve({
    required String brand,
    required String family,
    required String text,
    int? engineCc,
  }) {
    // A model's excluded words (searched in the letters and digits of the
    // text) rule out that model only: "MT-07 Tracer" can still be a Tracer 7.
    final brandKey = normalizeKey(brand);
    final corrected = correctLineWords(text, brandKey);
    final textKey = normalizeKey(corrected);
    final entries = [
      for (final e in _byBrand[brandKey] ?? const <_ModelRule>[])
        if (!e.excludedWords.any(textKey.contains)) e,
    ];

    // 1. The text names the model ("CB" + "650 RA", "R" + "YZF-R7").
    final tokens = _tokens(corrected);
    final named = [
      for (final e in entries)
        if (e.hasModel(tokens)) e,
    ];
    if (named.length > 1) return null; // ambiguous
    var found = named.isEmpty ? null : named.first;

    // 2. The text names only the family ("CB", "R"): the engine size decides,
    //    but only when exactly one catalog model of that family fits it. A
    //    model without engine limits (added in the app) fits every size, so
    //    it can't be chosen this way: a Forza 125 is not the Forza 350.
    final cc = engineCc;
    if (found == null && cc != null) {
      final familyKey = normalizeKey(family);
      final byEngine = [
        for (final e in entries)
          if ((e.entry.engineCcMin != null || e.entry.engineCcMax != null) &&
              e.family == familyKey &&
              e.fits(cc))
            e,
      ];
      if (byEngine.length == 1) found = byEngine.first;
    }

    // 3. A stated engine size that does not fit rules the match out.
    if (found != null && cc != null && !found.fits(cc)) return null;
    return found?.entry;
  }

  /// The words of [text]; an engine size loses its unit ("350cc" -> "350",
  /// so "ADV 350cc" names the ADV 350).
  static List<String> _tokens(String text) => text
      .toLowerCase()
      .split(_wordSeparator)
      .map((t) => _engineToken.hasMatch(t) ? t.substring(0, t.length - 2) : t)
      .where((t) => t.isNotEmpty)
      .toList();
}

/// Other lines of a brand that share an engine, a name or a site's model
/// filter with a catalog model, by brand key: OLX sellers file a Tracer 9
/// GT or an XSR 900 under "MT-09", and the title then names both. A model
/// is never ruled out by its own line's word ("Tracer 7" keeps "tracer").
/// Every catalog model gets these, also those added in the app; the
/// database's one-off fix of stored ads uses the same words
/// (`20261110120000_listing_facts.sql`).
const relatedModelWords = <String, List<String>>{
  // Tracer (and the common "Trecer"), XSR (and "XRS", N.161), Niken and
  // Ténéré share the MT engines or their filters.
  'yamaha': ['tracer', 'trecer', 'xsr', 'xrs', 'niken', 'tenere'],
  // The Transalp shares the Hornet 750's engine, the X-ADV the NC750's.
  'honda': ['transalp', 'xadv'],
};

/// [text] with a misspelt line word of the brand written correctly
/// (N.169): "Tracrer 7" filed under MT-07 is a Tracer 7, not an MT-07. A
/// word of [minLineWordLength] letters or more, starting with the same
/// letter and one letter off ([editDistance]) a [relatedModelWords] word,
/// becomes that word; real words that sit that close stay
/// ([notLineWordMisspellings]).
String correctLineWords(String text, String brandKey) {
  final words = [
    for (final w in relatedModelWords[brandKey] ?? const <String>[])
      if (w.length >= minLineWordLength) w,
  ];
  if (words.isEmpty) return text;
  return text.replaceAllMapped(_letters, (match) {
    final word = match[0]!.toLowerCase();
    if (word.length < minLineWordLength ||
        notLineWordMisspellings.contains(word) ||
        words.contains(word)) {
      return match[0]!;
    }
    for (final line in words) {
      if (line[0] == word[0] && editDistance(word, line, limit: 1) == 1) {
        return line;
      }
    }
    return match[0]!;
  });
}

final _letters = RegExp('[A-Za-z]+');

/// Shorter words are never corrected: "nike" is not a Niken.
const minLineWordLength = 5;

/// Real words one letter off a line word, never corrected to it: English
/// ones, and Portuguese verbs a title may hold ("trazer", "tecer",
/// "tremer", "traçar" without its cedilla).
const notLineWordMisspellings = {
  'trace',
  'traces',
  'tracker',
  'trader',
  'trazer',
  'tecer',
  'tremer',
  'tracar',
};

/// Catalog-only work, prepared once per resolver rather than once per ad.
class _ModelRule(final CatalogEntry entry) {
  final String family = normalizeKey(entry.model)
      .replaceFirst(_familySuffix, '');
  late final List<String> excludedWords = [
    ...entry.excludedWords.map(normalizeKey),
    // The brand's other lines, unless this model is one of them.
    for (final word
        in relatedModelWords[normalizeKey(entry.brand)] ?? const <String>[])
      if (!accepted.any((name) => name.contains(word))) word,
  ];
  final Set<String> accepted = _acceptedNames(entry);
  late final int longest = accepted
      .map((key) => key.length)
      .reduce((a, b) => a > b ? a : b);

  /// Honda's ABS and E-Clutch codes: CB650RA, CB650RAC are still a CB650R.
  static const _codeSuffixes = ['', 'a', 'ac'];
  static final _familySuffix = RegExp(r'[0-9].*$');
  static final _closingLetters = RegExp(r'(?<=[0-9])[a-z]+$');
  static final _endsInDigit = RegExp(r'[0-9]$');

  static Set<String> _acceptedNames(CatalogEntry entry) {
    final names = <String>{};
    for (final name in [entry.model, ...entry.aliases]) {
      final key = normalizeKey(name);
      names.addAll([
        for (final suffix in _codeSuffixes) '$key$suffix',
        key.replaceFirst(_closingLetters, ''),
        // Fuel injection after the engine size: "Forza 300i", "SH 125i".
        if (_endsInDigit.hasMatch(key)) '${key}i',
      ]);
    }
    return names;
  }

  bool fits(int cc) {
    final min = entry.engineCcMin;
    final max = entry.engineCcMax;
    return (min == null || cc >= min) && (max == null || cc <= max);
  }

  /// True when the model name or an alias ("cbr650r", or with a Honda code
  /// suffix) is spelled by up to four consecutive words starting in the first
  /// three.
  ///
  /// A name without its closing letters counts too: sellers write "CBR 650"
  /// for the CBR650R, the only CBR650 made in the tracked years. Older bikes
  /// with the same digits are left out by excluded words and the year range.
  bool hasModel(List<String> tokens) {
    for (var start = 0; start < tokens.length && start <= 2; start++) {
      var joined = '';
      for (var end = start; end < tokens.length && end < start + 4; end++) {
        joined += tokens[end];
        if (accepted.contains(joined)) return true;
        if (joined.length >= longest) break;
      }
    }
    return false;
  }
}
