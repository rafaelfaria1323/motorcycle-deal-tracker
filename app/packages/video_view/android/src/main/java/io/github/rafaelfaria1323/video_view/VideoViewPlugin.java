package io.github.rafaelfaria1323.video_view;

import android.annotation.SuppressLint;
import android.content.ActivityNotFoundException;
import android.content.Context;
import android.content.Intent;
import android.graphics.Color;
import android.view.View;
import android.webkit.WebChromeClient;
import android.webkit.WebResourceRequest;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;

import androidx.annotation.NonNull;
import androidx.annotation.Nullable;

import java.util.Map;

import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.plugin.common.StandardMessageCodec;
import io.flutter.plugin.platform.PlatformView;
import io.flutter.plugin.platform.PlatformViewFactory;

/**
 * A maintenance guide's YouTube video inside the app (N.164): a WebView
 * holding YouTube's embedded player, loaded with the web app's address as
 * its base so the player gets a referrer. Any page the player opens goes to
 * the YouTube app or the browser instead.
 */
public class VideoViewPlugin implements FlutterPlugin {
    @Override
    public void onAttachedToEngine(@NonNull FlutterPluginBinding binding) {
        binding.getPlatformViewRegistry()
                .registerViewFactory("deal_tracker/video_view", new Factory());
    }

    @Override
    public void onDetachedFromEngine(@NonNull FlutterPluginBinding binding) {}

    private static final class Factory extends PlatformViewFactory {
        Factory() {
            super(StandardMessageCodec.INSTANCE);
        }

        @NonNull
        @Override
        public PlatformView create(Context context, int viewId, @Nullable Object args) {
            String html = "";
            String baseUrl = null;
            if (args instanceof Map) {
                Object h = ((Map<?, ?>) args).get("html");
                Object b = ((Map<?, ?>) args).get("baseUrl");
                if (h instanceof String) html = (String) h;
                if (b instanceof String) baseUrl = (String) b;
            }
            return new Player(context, html, baseUrl);
        }
    }

    private static final class Player implements PlatformView {
        private final WebView web;

        @SuppressLint("SetJavaScriptEnabled")
        Player(Context context, String html, @Nullable String baseUrl) {
            web = new WebView(context);
            WebSettings settings = web.getSettings();
            // YouTube's player is a script.
            settings.setJavaScriptEnabled(true);
            settings.setDomStorageEnabled(true);
            // The tap on the guide's video already chose to play it.
            settings.setMediaPlaybackRequiresUserGesture(false);
            web.setBackgroundColor(Color.BLACK);
            web.setWebChromeClient(new WebChromeClient());
            web.setWebViewClient(new WebViewClient() {
                @Override
                public boolean shouldOverrideUrlLoading(WebView view, WebResourceRequest request) {
                    // Only the page itself loads here; anything the player
                    // opens leaves the app.
                    if (!request.isForMainFrame()) return false;
                    Intent intent = new Intent(Intent.ACTION_VIEW, request.getUrl())
                            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
                    try {
                        view.getContext().startActivity(intent);
                    } catch (ActivityNotFoundException e) {
                        // Nothing to open it with: stay on the player.
                    }
                    return true;
                }
            });
            web.loadDataWithBaseURL(baseUrl, html, "text/html", "utf-8", null);
        }

        @Override
        public View getView() {
            return web;
        }

        @Override
        public void dispose() {
            web.stopLoading();
            web.destroy();
        }
    }
}
