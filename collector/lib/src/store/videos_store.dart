import 'package:supabase/supabase.dart';

import '../videos/video_picker.dart';
import '../videos/youtube_client.dart';

/// The database side of the video step (N.164).
class VideosStore(final SupabaseClient _client) {
  /// The searches due (`model_videos_to_check`): the owned models' guides
  /// never searched, or not for [days] days; at most [max].
  Future<List<VideoSearch>> searchesDue({
    required int days,
    required int max,
  }) async {
    final rows = await _client.rpc<List<dynamic>>(
      'model_videos_to_check',
      params: {'p_days': days, 'p_limit': max},
    );
    return [
      for (final r in rows) VideoSearch.fromRow(r as Map<String, dynamic>),
    ];
  }

  /// [search]'s outcome, [video] or none (`store_model_video`).
  Future<void> store(VideoSearch search, YouTubeVideo? video) =>
      _client.rpc<void>(
        'store_model_video',
        params: {
          'p_motorcycle_id': search.motorcycleId,
          'p_guide': search.guide,
          'p_language': search.language,
          'p_video': video == null
              ? null
              : {
                  'video_id': video.id,
                  'title': video.title,
                  'channel': video.channel,
                  'duration_seconds': video.durationSeconds,
                },
        },
      );
}
