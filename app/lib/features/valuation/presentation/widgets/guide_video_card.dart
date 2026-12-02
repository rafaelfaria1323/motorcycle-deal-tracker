import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/localization/localizations.dart';
import '../../../../core/platform/open_ad.dart';
import '../../../../core/platform/video_embed.dart';
import '../../../../core/widgets/show_message.dart';
import '../../domain/entities/guide_video.dart';
import '../maintenance_guide_text.dart';

/// A guide's chosen video (N.164): its still with a play button, which
/// plays it in the app where it can ([canEmbedVideo]) and opens it on
/// YouTube elsewhere; its title and channel below. The title and channel
/// are the author's own, never translated.
class const GuideVideoCard({required final GuideVideo video, super.key})
    extends StatefulWidget {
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
    final facts = videoFacts(video);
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
                  : Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.network(
                          videoThumbnailUrl(video.videoId).toString(),
                          fit: BoxFit.cover,
                          webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
                          errorBuilder: (_, _, _) => const SizedBox.shrink(),
                        ),
                        Center(
                          child: IconButton(
                            iconSize: 40,
                            tooltip: strings.guidePlayVideo,
                            onPressed: _play,
                            icon: const Icon(Icons.play_arrow_rounded),
                            style: IconButton.styleFrom(
                              backgroundColor: AppColors.photoPillScrim,
                              foregroundColor: AppColors.onPhoto,
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(video.title, style: theme.textTheme.titleSmall),
        if (facts.isNotEmpty)
          Text(
            facts,
            style: AppTheme.figureLabel(context),
          ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: () => unawaited(_openOnYouTube()),
            icon: const Icon(Icons.open_in_new),
            label: Text(strings.guideOpenOnYouTube),
          ),
        ),
      ],
    );
  }
}
