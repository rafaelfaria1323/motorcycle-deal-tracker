import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app_build.dart';
import 'video_embed.dart';

/// The Android app: the in-repo plugin packages/video_view plays it.
bool get canEmbedVideo => defaultTargetPlatform == .android;

Widget videoEmbed(Uri embedUrl) => AndroidView(
  viewType: 'deal_tracker/video_view',
  creationParams: {'html': videoEmbedPage(embedUrl), 'baseUrl': webOrigin},
  creationParamsCodec: const StandardMessageCodec(),
);
