import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/localization/localizations.dart';
import '../../../../core/platform/open_ad.dart';
import '../../../../core/platform/video_embed.dart';
import '../../../../core/widgets/photo_pill.dart';
import '../../../../core/widgets/show_message.dart';
import '../../domain/entities/guide_video.dart';
import '../maintenance_guide_text.dart';

/// A guide's chosen video (N.164): its still, all of it a play button,
/// with its length on it as YouTube shows it; tapped, it plays in the app
/// where it can ([canEmbedVideo]) and opens on YouTube elsewhere. Its
/// title (two lines at most) and channel below, then one quiet row: open
/// it on YouTube, and [onMoreVideos] (the guide's YouTube search). The
/// title and channel are the author's own, never translated.
class const GuideVideoCard({
  required final GuideVideo video,
  required final VoidCallback onMoreVideos,
  super.key,
}) extends StatefulWidget {
  @override
  State<GuideVideoCard> createState() => _GuideVideoCardState();
}

class _GuideVideoCardState extends State<GuideVideoCard> {
  bool _playing = false;

  @override
  void didUpdateWidget(GuideVideoCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.video.videoId != widget.video.videoId) _playing = false;
  }

  Future<void> _openOnYouTube() async {
    final messenger = ScaffoldMessenger.of(context);
    final failed = context.strings.guideCouldNotOpen;
    if (!await openAd(videoWatchUrl(widget.video.videoId))) {
      showMessage(messenger, failed);
    }
  }

  void _play() {
    if (canEmbedVideo) {
      setState(() => _playing = true);
    } else {
      unawaited(_openOnYouTube());
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final theme = Theme.of(context);
    final video = widget.video;
    final length = videoLength(video);
    final channel = videoChannel(video);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: ColoredBox(
              color: AppColors.photoBackdrop,
              child: _playing
                  ? videoEmbed(videoEmbedUrl(video.videoId))
                  : _Still(video: video, length: length, onPlay: _play),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          video.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleSmall,
        ),
        if (channel != null)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              channel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.figureLabel(context),
            ),
          ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 4,
          children: [
            TextButton.icon(
              onPressed: () => unawaited(_openOnYouTube()),
              icon: const Icon(Icons.open_in_new),
              label: Text(strings.guideOpenOnYouTube),
            ),
            TextButton.icon(
              onPressed: widget.onMoreVideos,
              icon: const Icon(Icons.search),
              label: Text(strings.guideMoreVideos),
            ),
          ],
        ),
      ],
    );
  }
}

/// The video's still before it plays: one tap target over all of it, the
/// play button in the middle and the length in the corner.
class const _Still({
  required final GuideVideo video,
  required final String? length,
  required final VoidCallback onPlay,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final length = this.length;
    return Semantics(
      button: true,
      label: videoPlayLabel(video, language: context.language),
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onPlay,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.network(
                videoThumbnailUrl(video.videoId).toString(),
                fit: BoxFit.cover,
                webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
              Center(
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    color: AppColors.photoPillScrim,
                    shape: BoxShape.circle,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Icon(
                      Icons.play_arrow_rounded,
                      size: 40,
                      color: AppColors.onPhoto,
                    ),
                  ),
                ),
              ),
              if (length != null)
                PositionedDirectional(
                  end: 8,
                  bottom: 8,
                  child: PhotoPill(length),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
