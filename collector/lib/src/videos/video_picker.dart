import 'dart:math' as math;

import 'youtube_client.dart';

/// One search the video step makes (`model_videos_to_check`): a catalog
/// model's guide in a language.
class const VideoSearch({
  required final String motorcycleId,
  required final String brand,
  required final String model,
  required final String guide,
  required final String language,
  final List<String> aliases = const [],
}) {
  factory VideoSearch.fromRow(Map<String, dynamic> row) => VideoSearch(
    motorcycleId: row['motorcycle_id'] as String,
    brand: row['brand'] as String,
    model: row['model'] as String,
    aliases: [for (final a in row['aliases'] as List? ?? const []) '$a'],
    guide: row['guide'] as String,
    language: row['language'] as String,
  );

  /// The model and its other names, as a title may write them.
  List<String> get names => [model, ...aliases];
}

/// Per guide (the app's `MaintenanceGuide` names) and language: the words
/// searched after the model, and the words one of which a video's title
/// must hold (compared without accents; the language's own words, so a
/// Portuguese video is one titled in Portuguese).
const guideVideoWords =
    <String, Map<String, ({String query, List<String> title})>>{
      'chain': {
        'pt': (query: 'corrente limpar lubrificar', title: ['corrente']),
        'en': (query: 'chain clean lube adjust', title: ['chain']),
      },
      'oil': {
        'pt': (query: 'mudar óleo', title: ['oleo']),
        'en': (query: 'oil change', title: ['oil']),
      },
      'tyres': {
        'pt': (query: 'pneus pressão', title: ['pneu', 'pneus']),
        'en': (
          query: 'tyre pressure',
          title: ['tyre', 'tyres', 'tire', 'tires'],
        ),
      },
      'brakes': {
        'pt': (
          query: 'pastilhas travão',
          title: ['pastilhas', 'travao', 'travoes', 'freio', 'freios'],
        ),
        'en': (query: 'brake pads', title: ['brake', 'brakes']),
      },
      'coolant': {
        'pt': (
          query: 'líquido refrigerante',
          title: ['refrigerante', 'refrigeracao', 'arrefecimento'],
        ),
        'en': (query: 'coolant', title: ['coolant', 'radiator']),
      },
      'battery': {
        'pt': (query: 'bateria', title: ['bateria']),
        'en': (query: 'battery', title: ['battery']),
      },
      'airFilter': {
        'pt': (query: 'filtro de ar', title: ['filtro de ar']),
        'en': (query: 'air filter', title: ['air filter']),
      },
      'service': {
        'pt': (query: 'revisão manutenção', title: ['revisao', 'manutencao']),
        'en': (query: 'service maintenance', title: ['service', 'maintenance']),
      },
      'valves': {
        'pt': (query: 'folga válvulas', title: ['valvula', 'valvulas']),
        'en': (query: 'valve clearance', title: ['valve', 'valves']),
      },
    };

/// What YouTube is asked for [search]; null for a guide or language the
/// step doesn't know.
String? videoQuery(VideoSearch search) =>
    switch (guideVideoWords[search.guide]?[search.language]) {
      final words? => '${search.brand} ${search.model} ${words.query}',
      null => null,
    };

const _accents = {
  'á': 'a',
  'à': 'a',
  'â': 'a',
  'ã': 'a',
  'ä': 'a',
  'é': 'e',
  'è': 'e',
  'ê': 'e',
  'ë': 'e',
  'í': 'i',
  'ì': 'i',
  'î': 'i',
  'ï': 'i',
  'ó': 'o',
  'ò': 'o',
  'ô': 'o',
  'õ': 'o',
  'ö': 'o',
  'ú': 'u',
  'ù': 'u',
  'û': 'u',
  'ü': 'u',
  'ç': 'c',
  'ñ': 'n',
};

final _notWord = RegExp('[^a-z0-9]+');

/// [text]'s words: lower case, without accents, letters and digits only.
List<String> titleWords(String text) {
  final lower = text.toLowerCase().split('').map((c) => _accents[c] ?? c);
  return lower.join().split(_notWord).where((w) => w.isNotEmpty).toList();
}

/// Whether [words] hold [name] ("MT-07"), however it is spaced: as one
/// word ("mt07") or up to four in a row ("mt 07"); never inside a longer
/// one ("R1" is not "R125").
bool namesModel(List<String> words, String name) {
  final wanted = titleWords(name).join();
  if (wanted.isEmpty) return false;
  for (var i = 0; i < words.length; i++) {
    var joined = '';
    for (var j = i; j < words.length && j < i + 4; j++) {
      joined += words[j];
      if (joined == wanted) return true;
      if (!wanted.startsWith(joined)) break;
    }
  }
  return false;
}

/// Whether [words] hold [phrase]'s words in a row.
bool _holds(List<String> words, String phrase) {
  final wanted = titleWords(phrase);
  for (var i = 0; i + wanted.length <= words.length; i++) {
    var all = true;
    for (var j = 0; j < wanted.length && all; j++) {
      all = words[i + j] == wanted[j];
    }
    if (all) return true;
  }
  return false;
}

/// Shortest and longest video kept: no Shorts (up to 3 minutes since
/// 2024), no hours-long streams.
const minVideoSeconds = 3 * 60;
const maxVideoSeconds = 45 * 60;

/// Words (compared without accents) of a title that is not a guide to the
/// job: a fault, a price or a vlog, a review, a change to the bike (its A2
/// restriction).
const offTopicVideoWords = [
  'problema',
  'problemas',
  'cronico',
  'defeito',
  'avaria',
  'surpresa',
  'valor',
  'preco',
  'custo',
  'quanto custa',
  'limitacao',
  'restricao',
  'problem',
  'problems',
  'issue',
  'issues',
  'fail',
  'failure',
  'cost',
  'price',
  'restriction',
  'derestrict',
  'lams',
  'a2',
  'review',
  'vlog',
  'unboxing',
];

/// Words of a title that shows how to do the job; such a video ranks
/// before any other ([pickVideo]).
const howToVideoWords = [
  'como',
  'trocar',
  'troca',
  'mudar',
  'mudanca',
  'limpar',
  'limpeza',
  'lubrificar',
  'lubrificacao',
  'ajustar',
  'ajuste',
  'substituir',
  'substituicao',
  'verificar',
  'passo a passo',
  'tutorial',
  'how to',
  'change',
  'changing',
  'replace',
  'replacing',
  'clean',
  'cleaning',
  'lube',
  'adjust',
  'adjustment',
  'check',
  'checking',
  'guide',
  'diy',
  'step by step',
];

final _shortsTag = RegExp(r'#shorts?\b', caseSensitive: false);

/// Why [video] can't be [search]'s; null when it can.
String? videoRefusal(VideoSearch search, YouTubeVideo video) {
  if (!video.public || !video.embeddable) return 'not public or embeddable';
  if (video.live) return 'live';
  if (video.durationSeconds < minVideoSeconds) return 'too short';
  if (video.durationSeconds > maxVideoSeconds) return 'too long';
  // A Short's title is mostly tags; a guide's names its job.
  if (_shortsTag.hasMatch(video.title) ||
      '#'.allMatches(video.title).length >= 3) {
    return 'a Short';
  }
  final words = titleWords(video.title);
  if (!search.names.any((n) => namesModel(words, n))) return 'other model';
  final jobWords = guideVideoWords[search.guide]?[search.language]?.title;
  if (jobWords == null || !jobWords.any((w) => _holds(words, w))) {
    return 'other job or language';
  }
  if (offTopicVideoWords.any((w) => _holds(words, w))) return 'not a guide';
  return null;
}

/// Whether [video]'s title says how to do the job ("como trocar",
/// "how to", "DIY").
bool isHowToVideo(YouTubeVideo video) {
  final words = titleWords(video.title);
  return howToVideoWords.any((w) => _holds(words, w));
}

/// How good a kept video is: its views (by orders of magnitude) and the
/// share of viewers who liked it, up to 2 points (5 %), so a popular,
/// well-liked video wins over the search's own order.
double videoScore(YouTubeVideo video) =>
    math.log(video.views + 1) / math.ln10 +
    (video.views == 0 ? 0 : math.min(video.likes / video.views * 40, 2));

/// The best of [videos] for [search] by the rules above; null when none
/// is kept. A how-to ([isHowToVideo]) comes before any other, then the
/// higher [videoScore]; ties go to the earlier (more relevant to YouTube).
YouTubeVideo? pickVideo(VideoSearch search, List<YouTubeVideo> videos) {
  YouTubeVideo? best;
  for (final video in videos) {
    if (videoRefusal(search, video) != null) continue;
    if (best == null || _better(video, best)) best = video;
  }
  return best;
}

bool _better(YouTubeVideo a, YouTubeVideo b) {
  final (howToA, howToB) = (isHowToVideo(a), isHowToVideo(b));
  if (howToA != howToB) return howToA;
  return videoScore(a) > videoScore(b);
}
