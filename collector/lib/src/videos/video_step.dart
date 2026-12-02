import 'video_picker.dart';
import 'youtube_client.dart';

/// What the step did for one search.
class const VideoOutcome({
  required final VideoSearch search,
  final YouTubeVideo? video,
  final int candidates = 0,
  final String? error,
});

/// Searches YouTube for each of [searches], picks the best video by the
/// rules ([pickVideo]) and stores it through [store] (also none: the
/// search counts as made). A failed request leaves that search for the
/// next run; a refused key or the day's units used up stops the step,
/// the rest left too.
Future<List<VideoOutcome>> findVideos(
  List<VideoSearch> searches, {
  required Future<List<String>> Function(String query, String language) search,
  required Future<List<YouTubeVideo>> Function(List<String> ids) details,
  required Future<void> Function(VideoSearch search, YouTubeVideo? video) store,
}) async {
  final out = <VideoOutcome>[];
  for (final s in searches) {
    final query = videoQuery(s);
    if (query == null) continue;
    final List<YouTubeVideo> found;
    try {
      found = await details(await search(query, s.language));
    } on YouTubeFailure catch (e) {
      out.add(VideoOutcome(search: s, error: e.message));
      if (e.stopsRun) break;
      continue;
    }
    final video = pickVideo(s, found);
    await store(s, video);
    out.add(VideoOutcome(search: s, video: video, candidates: found.length));
  }
  return out;
}

/// The step's report (Markdown, for the run's summary).
String videosReport(List<VideoOutcome> outcomes) {
  final b = StringBuffer('## Guide videos (YouTube, N.164)\n\n');
  if (outcomes.isEmpty) {
    b.writeln(
      'No search due: every owned model\'s guides were searched within '
      '30 days.',
    );
    return b.toString();
  }
  b
    ..writeln('| Model | Guide | Language | Video |')
    ..writeln('| --- | --- | --- | --- |');
  for (final o in outcomes) {
    final v = o.video;
    final found = o.error != null
        ? 'failed: ${o.error}'
        : v == null
        ? 'none kept of ${o.candidates}'
        : '[${_cell(v.title)}](https://www.youtube.com/watch?v=${v.id}) '
              '(${_cell(v.channel)})';
    b.writeln(
      '| ${o.search.brand} ${o.search.model} | ${o.search.guide} '
      '| ${o.search.language} | $found |',
    );
  }
  return b.toString();
}

/// [text] safe in a Markdown table cell.
String _cell(String text) =>
    text.replaceAll('|', '/').replaceAll('[', '(').replaceAll(']', ')');
