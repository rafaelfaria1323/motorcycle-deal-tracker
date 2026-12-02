import 'package:material_ui/material_ui.dart';

import 'video_embed_stub.dart'
    if (dart.library.js_interop) 'video_embed_web.dart'
    as impl;

/// Whether a video can play inside the app here (N.164): always in the
/// Android app; in a browser unless the page is cross-origin isolated
/// (web/_headers) and the browser can't frame YouTube without its cookies
/// (no `<iframe credentialless>`, Firefox), when the video opens on
/// YouTube instead.
bool get canEmbedVideo => impl.canEmbedVideo;

/// YouTube's player of [embedUrl], filling its box.
Widget videoEmbed(Uri embedUrl) => impl.videoEmbed(embedUrl);

/// The page the Android app's player loads: YouTube's embedded player
/// filling it, sent with the web app's address as its referrer.
String videoEmbedPage(Uri embedUrl) =>
    '<!doctype html><html><head><meta charset="utf-8">'
    '<meta name="viewport" content="width=device-width,initial-scale=1">'
    '<style>html,body{margin:0;height:100%;background:#000}'
    'iframe{border:0;width:100%;height:100%}</style></head><body>'
    '<iframe src="${_attribute(embedUrl.toString())}" '
    'allow="autoplay; encrypted-media; picture-in-picture; fullscreen" '
    'referrerpolicy="strict-origin-when-cross-origin" allowfullscreen>'
    '</iframe></body></html>';

String _attribute(String text) => text
    .replaceAll('&', '&amp;')
    .replaceAll('"', '&quot;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;');
