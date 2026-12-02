import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:ui_web' as ui_web;

import 'package:material_ui/material_ui.dart';

const _viewType = 'guide-video';

@JS('crossOriginIsolated')
external bool? get _crossOriginIsolated;

@JS('HTMLIFrameElement.prototype')
external JSObject get _framePrototype;

@JS('document.createElement')
external _Frame _createElement(String tag);

extension type _Frame._(JSObject _) implements JSObject {
  external set src(String value);
  external set allow(String value);
  external set referrerPolicy(String value);
  external set allowFullscreen(bool value);
  external void setAttribute(String name, String value);
}

/// A cross-origin isolated page (COEP `credentialless`, web/_headers) may
/// only frame YouTube, which sends no COEP header, as a credentialless
/// frame; browsers without one (Firefox) open the video on YouTube.
bool get canEmbedVideo =>
    _crossOriginIsolated != true || _framePrototype.has('credentialless');

bool _registered = false;

/// The browser: YouTube's player in an `<iframe>`.
Widget videoEmbed(Uri embedUrl) {
  if (!_registered) {
    _registered = true;
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (
      int viewId, {
      Object? params,
    }) {
      final frame = _createElement('iframe')
        ..setAttribute('credentialless', '')
        ..setAttribute('style', 'border:0;width:100%;height:100%')
        ..allow = 'autoplay; encrypted-media; picture-in-picture; fullscreen'
        ..referrerPolicy = 'strict-origin-when-cross-origin'
        ..allowFullscreen = true
        ..src = params is String ? params : 'about:blank';
      return frame;
    });
  }
  return HtmlElementView(
    viewType: _viewType,
    creationParams: embedUrl.toString(),
  );
}
