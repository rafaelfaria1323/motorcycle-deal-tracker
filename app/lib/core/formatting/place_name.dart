/// Connecting words written in lower case inside a Portuguese place name.
const _connectives = {'e', 'de', 'da', 'do', 'das', 'dos', 'a', 'o'};

/// A place as the sites send it ("Queluz E Belas", "Albufeira E Olhos De
/// Água") with its connecting words in lower case, as Portuguese writes
/// them: "Queluz e Belas", "Albufeira e Olhos de Água". The first word
/// keeps its capital ("A dos Cunhados"), and a name written in lower case
/// by the site stays as it is. Null and blank stay null.
String? placeName(String? place) {
  final trimmed = place?.trim();
  if (trimmed == null || trimmed.isEmpty) return null;
  final words = trimmed.split(' ');
  return [
    for (final (i, word) in words.indexed)
      i > 0 &&
              i < words.length - 1 &&
              _connectives.contains(word.toLowerCase()) &&
              word != word.toLowerCase()
          ? word.toLowerCase()
          : word,
  ].join(' ');
}
