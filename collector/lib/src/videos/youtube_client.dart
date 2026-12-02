import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// Why the YouTube Data API gave no answer.
class const YouTubeFailure(final String message, {final int? status})
    implements Exception {
  /// A refusal no other request will get past this run: a bad key (400,
  /// 401), a refused key or the day's units used up (403), too many
  /// requests (429).
  bool get stopsRun =>
      status == 400 || status == 401 || status == 403 || status == 429;

  @override
  String toString() => 'YouTube: $message';
}

/// A video's public facts, as `videos.list` gives them.
class const YouTubeVideo({
  required final String id,
  required final String title,
  required final String channel,
  required final int durationSeconds,
  final int views = 0,
  final int likes = 0,
  final bool embeddable = true,
  final bool public = true,
  final bool live = false,
}) {
  /// One `items` entry of `videos.list` (part snippet, contentDetails,
  /// statistics, status); null without an id or a title.
  static YouTubeVideo? fromItem(Map<String, Object?> item) {
    final id = item['id'];
    final snippet = item['snippet'];
    if (id is! String || snippet is! Map<String, Object?>) return null;
    final title = snippet['title'];
    if (title is! String || title.trim().isEmpty) return null;
    final details = item['contentDetails'];
    final stats = item['statistics'];
    final status = item['status'];
    int count(String key) =>
        stats is Map<String, Object?> ? int.tryParse('${stats[key]}') ?? 0 : 0;
    return YouTubeVideo(
      id: id,
      title: title.trim(),
      channel: '${snippet['channelTitle'] ?? ''}'.trim(),
      durationSeconds: details is Map<String, Object?>
          ? isoDurationSeconds('${details['duration']}') ?? 0
          : 0,
      views: count('viewCount'),
      likes: count('likeCount'),
      embeddable:
          status is Map<String, Object?> && status['embeddable'] == true,
      public:
          status is Map<String, Object?> && status['privacyStatus'] == 'public',
      live: snippet['liveBroadcastContent'] != 'none',
    );
  }
}

final _isoDuration = RegExp(
  r'^P(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?)?$',
);

/// An ISO 8601 duration's seconds ("PT10M5S" -> 605); null otherwise.
int? isoDurationSeconds(String text) {
  final m = _isoDuration.firstMatch(text);
  if (m == null || text == 'P' || text == 'PT') return null;
  int part(int i) => int.parse(m.group(i) ?? '0');
  return ((part(1) * 24 + part(2)) * 60 + part(3)) * 60 + part(4);
}

/// The YouTube Data API v3 (N.164; env `YOUTUBE_API_KEY`, free quota of
/// 10,000 units a day: a search costs 100, a videos lookup 1). Only the
/// weekly video step asks it, one request at a time and [spacing] apart;
/// the key goes in the `X-Goog-Api-Key` header, never in the address.
class YouTubeClient({
  required final String apiKey,
  required final http.Client httpClient,
  final Duration spacing = const Duration(seconds: 1),
  final Duration timeout = const Duration(seconds: 30),
  final Future<void> Function(Duration) wait = Future<void>.delayed,
}) {
  bool _first = true;

  /// The requests sent so far (stored as the run's usage, N.101).
  int requests = 0;

  /// The ids of up to [max] public, embeddable videos for [query], most
  /// relevant first, from YouTube's searches in [language] ('pt', 'en').
  Future<List<String>> search(
    String query, {
    required String language,
    int max = 15,
  }) async {
    final body = await _get('/youtube/v3/search', {
      'part': 'id',
      'type': 'video',
      'q': query,
      'maxResults': '$max',
      'videoEmbeddable': 'true',
      'safeSearch': 'strict',
      'relevanceLanguage': language,
      if (language == 'pt') 'regionCode': 'PT',
    });
    return [
      for (final item in _items(body))
        if (item['id'] case {'videoId': final String id}) id,
    ];
  }

  /// The facts of the videos [ids] (at most 50); those it doesn't know are
  /// left out.
  Future<List<YouTubeVideo>> videos(List<String> ids) async {
    if (ids.isEmpty) return const [];
    final body = await _get('/youtube/v3/videos', {
      'part': 'snippet,contentDetails,statistics,status',
      'id': ids.take(50).join(','),
      'maxResults': '50',
    });
    return [
      for (final item in _items(body))
        ?YouTubeVideo.fromItem(item),
    ];
  }

  List<Map<String, Object?>> _items(Object? body) => [
    if (body case {'items': final List<Object?> items})
      for (final item in items)
        if (item is Map<String, Object?>) item,
  ];

  Future<Object?> _get(String path, Map<String, String> query) async {
    if (!_first) await wait(spacing);
    _first = false;
    final uri = Uri.https('www.googleapis.com', path, query);
    final http.Response response;
    requests++;
    try {
      response = await httpClient
          .get(uri, headers: {'X-Goog-Api-Key': apiKey})
          .timeout(timeout);
    } on TimeoutException {
      throw const YouTubeFailure('no answer in time');
    } on http.ClientException catch (e) {
      throw YouTubeFailure('connection failed: ${e.message}');
    }
    if (response.statusCode != 200) {
      throw YouTubeFailure(
        'HTTP ${response.statusCode} for $path',
        status: response.statusCode,
      );
    }
    try {
      return jsonDecode(response.body);
    } on FormatException {
      throw YouTubeFailure('not JSON for $path');
    }
  }
}
