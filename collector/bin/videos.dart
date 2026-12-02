import 'dart:io';

import 'package:args/args.dart';
import 'package:collector/collector.dart';
import 'package:http/http.dart' as http;

/// The weekly video step (N.164): for the models an account owns, each
/// maintenance guide's best YouTube video in Portuguese and in English,
/// picked by rules (the model and the job in the title, length, views and
/// likes; no AI) from the YouTube Data API (env `YOUTUBE_API_KEY`), and
/// searched again after 30 days. Reported to stdout and the run's summary
/// (`GITHUB_STEP_SUMMARY`). Without a key it says so and stops (exit 0). A
/// refused key or the day's units used up fails the run. The requests sent
/// are stored as the day's usage (N.101).
Future<void> main(List<String> args) async {
  final options = readCommandLine(
    ArgParser()
      ..addOption(
        'days',
        defaultsTo: '30',
        help: 'Search a guide again after this many days.',
      )
      ..addOption(
        'max',
        defaultsTo: '60',
        help:
            'Searches per run (100 of the 10,000 daily units each, plus '
            '1 for the videos\' details).',
      ),
    args,
    atLeast: {'days': 1, 'max': 1},
    usage: 'Usage: dart run bin/videos.dart [options]',
  );
  if (options == null) return;
  final apiKey = Platform.environment['YOUTUBE_API_KEY']?.trim() ?? '';
  if (apiKey.isEmpty) {
    stdout.writeln('YOUTUBE_API_KEY is not set; the video step is skipped.');
    return;
  }

  await withServiceClient((client) async {
    final store = VideosStore(client);
    final httpClient = http.Client();
    final api = YouTubeClient(apiKey: apiKey, httpClient: httpClient);
    try {
      final outcomes = await findVideos(
        await store.searchesDue(
          days: int.parse(options.option('days')!),
          max: int.parse(options.option('max')!),
        ),
        search: (query, language) => api.search(query, language: language),
        details: api.videos,
        store: store.store,
      );
      writeReport(videosReport(outcomes));
      if (outcomes.any((o) => o.error != null)) exitCode = 1;
    } finally {
      httpClient.close();
      stdout.writeln('YouTube requests: ${api.requests}');
      await recordApiUsage(client, .youtube, api.requests);
    }
  });
}
