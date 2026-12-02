# video_view

The Android app's player for a maintenance guide's video (N.164).
Android only, no Dart code: `lib/core/platform/video_embed_stub.dart`
shows the platform view `deal_tracker/video_view` with the creation
parameters `html` (a page holding YouTube's embedded player) and `baseUrl`
(the web app's address).

The plugin draws an Android `WebView` with JavaScript on and loads the page
with the web app's address as its base, so YouTube's player gets the
referrer it needs (without one it refuses to play, "Error 153"). Any other
page the player opens (the YouTube logo, "Watch on YouTube") goes to the
YouTube app or the browser instead, outside the app. No permission; the
app already has the internet one.

The web app shows the same player in an `<iframe>` (`video_embed_web.dart`).
