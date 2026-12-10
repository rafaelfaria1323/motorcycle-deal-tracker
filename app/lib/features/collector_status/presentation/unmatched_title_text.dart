import '../../listings/domain/entities/catalog_model.dart';
import '../domain/unmatched_title.dart';
import '../../../core/localization/localizations.dart';

/// The catalog model an unmatched title looks like, and the words of the
/// title that spell it (N.231).
typedef ModelSuggestion = ({CatalogModel model, String words, bool exact});

final _nonKey = RegExp('[^a-z0-9]');
final _closingLetters = RegExp('(?<=[0-9])[a-z]+\$');

/// As the collector's `normalizeKey`: "MT-07", "mt 07" and "MT07" match.
String _key(String value) => value.toLowerCase().replaceAll(_nonKey, '');

/// The closest model of the title's brand: the run of up to four words,
/// starting in the first three (as the collector's `hasModel` reads a
/// title), nearest by edit distance to the model's name or one of its
/// other names, within a quarter of the name (at least one letter). [exact]
/// when the title already spells it: then another rule (engine size,
/// excluded words, another line) kept its ads out, and a name won't help.
/// Null when no model is close, or the words are under three letters.
ModelSuggestion? closestModel(
  UnmatchedTitle title,
  List<CatalogModel> catalog,
) {
  final brand = _key(title.brand);
  final words = [
    for (final w in title.title.split(' '))
      if (_key(w).isNotEmpty) w,
  ];
  ModelSuggestion? best;
  var bestDistance = 1 << 30;
  for (final model in catalog) {
    if (_key(model.brand) != brand) continue;
    final names = {
      for (final name in [model.model, ...model.aliases]) ...[
        _key(name),
        _key(name).replaceFirst(_closingLetters, ''),
      ],
    }..removeWhere((n) => n.isEmpty);
    for (var start = 0; start < words.length && start <= 2; start++) {
      for (var end = start; end < words.length && end < start + 4; end++) {
        final run = words.sublist(start, end + 1);
        final key = _key(run.join());
        if (key.length < 3) continue;
        for (final name in names) {
          final distance = editDistance(key, name);
          final allowed = name.length ~/ 4 < 1 ? 1 : name.length ~/ 4;
          if (distance > allowed || distance >= bestDistance) continue;
          bestDistance = distance;
          best = (model: model, words: run.join(' '), exact: distance == 0);
        }
      }
    }
  }
  return best;
}

/// Levenshtein's distance: the letters to add, remove or change.
int editDistance(String a, String b) {
  var previous = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final current = List<int>.filled(b.length + 1, 0)..[0] = i;
    for (var j = 1; j <= b.length; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      final best = previous[j] + 1 < current[j - 1] + 1
          ? previous[j] + 1
          : current[j - 1] + 1;
      current[j] = best < previous[j - 1] + cost
          ? best
          : previous[j - 1] + cost;
    }
    previous = current;
  }
  return previous[b.length];
}

/// The seller's words in the language's quotes: «mt 7 abs», “mt 7 abs”.
String quotedWords(String words, {AppLanguage language = .portuguese}) =>
    switch (language) {
      .portuguese => '«$words»',
      .english => '“$words”',
    };

/// "Yamaha MT-07"
String modelName(CatalogModel model) => '${model.brand} ${model.model}';

/// The row's lines under the words: the count, then what it looks like.
List<String> unmatchedTitleLines(
  UnmatchedTitle title,
  ModelSuggestion? suggestion, {
  AppLanguage language = .portuguese,
}) {
  final messages = language.messages;
  return [
    messages.listingCount(count: title.ads),
    if (suggestion case final s?)
      s.exact
          ? messages.unmatchedAlreadySpelt(model: modelName(s.model))
          : messages.unmatchedLooksLike(model: modelName(s.model)),
  ];
}
