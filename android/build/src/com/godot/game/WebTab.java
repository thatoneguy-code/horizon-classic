package com.godot.game;

import android.content.Context;
import android.graphics.Bitmap;
import android.os.Bundle;
import android.os.Message;
import android.view.View;
import android.webkit.CookieManager;
import android.webkit.JavascriptInterface;
import android.webkit.JsPromptResult;
import android.webkit.JsResult;
import android.webkit.PermissionRequest;
import android.webkit.WebChromeClient;
import android.webkit.WebResourceError;
import android.webkit.WebResourceRequest;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;

/**
 * One browser tab: its WebView, address, title, progress and saved state. A tab whose WebView was thrown away to save
 * memory keeps its saved state and address and comes back when it is used again. UI thread only.
 * COMPILES against API 25. Never run on a Go.
 */
class WebTab {
    interface Host {
        Context webContext();
        void tabChanged(WebTab t);
        void event(String json);
        void customView(WebTab t, View v, WebChromeClient.CustomViewCallback cb);
        void customViewHidden(WebTab t);
        WebTab popup(WebTab opener, Message resultMsg);
        void closeRequested(WebTab t);
        void download(WebTab t, String url, String ua, String disposition, String mime);
    }

    final int id;
    volatile String mediaInfo = "";
    private final Host host;
    WebView web;
    String url = "";
    String title = "";
    String error = "";
    int progress = 100;
    boolean canBack = false;
    boolean canFwd = false;
    boolean desktop = false;
    int textZoom = 100;
    long lastUsed = 0;
    private Bundle saved;
    private String pendingUrl = "";

    WebTab(int id, Host host) {
        this.id = id;
        this.host = host;
    }

    boolean alive() {
        return web != null;
    }

    /** UI thread: makes the WebView (and restores the saved page when there is one). */
    void ensure() {
        if (web != null) {
            return;
        }
        web = new WebView(host.webContext());
        configure();
        if (saved != null) {
            web.restoreState(saved);
            saved = null;
        } else if (pendingUrl.length() > 0) {
            web.loadUrl(pendingUrl);
        } else if (url.length() > 0) {
            web.loadUrl(url);
        }
        pendingUrl = "";
    }

    void load(String u) {
        url = u;
        error = "";
        if (web == null) {
            pendingUrl = u;
            return;
        }
        web.loadUrl(u);
    }

    /** UI thread: saves what the tab needs and frees the WebView. */
    void discard() {
        if (web == null) {
            return;
        }
        saved = new Bundle();
        web.saveState(saved);
        destroyView();
    }

    void destroyView() {
        if (web == null) {
            return;
        }
        web.stopLoading();
        web.setWebChromeClient(null);
        web.setWebViewClient(null);
        web.removeJavascriptInterface("OldUIGo");
        if (web.getParent() instanceof android.view.ViewGroup) {
            ((android.view.ViewGroup) web.getParent()).removeView(web);
        }
        web.destroy();
        web = null;
    }

    void refreshNav() {
        if (web != null) {
            canBack = web.canGoBack();
            canFwd = web.canGoForward();
            String u = web.getUrl();
            if (u != null && u.length() > 0) {
                url = u;
            }
        }
    }

    /** Applies the desktop-site and text-zoom choices; reloads so the page sees the new user agent. */
    void applyView(boolean reload) {
        if (web == null) {
            return;
        }
        WebSettings s = web.getSettings();
        s.setUserAgentString(null);
        if (desktop) {
            s.setUserAgentString(BrowserTabPolicy.desktopUserAgent(s.getUserAgentString()));
        }
        s.setUseWideViewPort(true);
        s.setLoadWithOverviewMode(desktop);
        s.setTextZoom(textZoom);
        if (reload) {
            web.reload();
        }
    }

    void configure() {
        WebSettings s = web.getSettings();
        s.setJavaScriptEnabled(true);
        s.setDomStorageEnabled(true);
        s.setDatabaseEnabled(true);
        s.setCacheMode(WebSettings.LOAD_DEFAULT);   // YZ.7: use the HTTP cache (revisits and back/forward are faster)
        s.setLoadsImagesAutomatically(true);
        s.setMediaPlaybackRequiresUserGesture(false);
        s.setMixedContentMode(WebSettings.MIXED_CONTENT_COMPATIBILITY_MODE);
        s.setSupportMultipleWindows(true);
        s.setJavaScriptCanOpenWindowsAutomatically(false);
        s.setBuiltInZoomControls(false);
        s.setSupportZoom(false);
        s.setAllowFileAccess(true);
        s.setAllowFileAccessFromFileURLs(false);
        s.setAllowUniversalAccessFromFileURLs(false);
        s.setGeolocationEnabled(false);
        CookieManager.getInstance().setAcceptCookie(true);
        CookieManager.getInstance().setAcceptThirdPartyCookies(web, true);
        web.addJavascriptInterface(new Js(), "OldUIGo");
        web.setWebViewClient(new Client());
        web.setWebChromeClient(new Chrome());
        web.setDownloadListener(new android.webkit.DownloadListener() {
            @Override
            public void onDownloadStart(String u, String ua, String cd, String mime, long len) {
                host.download(WebTab.this, u, ua, cd, mime);
            }
        });
        applyView(false);
    }

    /** What the page's JavaScript may tell the launcher: only "a text field got / lost focus". */
    private class Js {
        @JavascriptInterface
        public void focus(String type, String value) {
            host.event("{\"type\":\"input_focus\",\"tab\":" + id + ",\"kind\":" + org.json.JSONObject.quote(type)
                    + ",\"value\":" + org.json.JSONObject.quote(value) + "}");
        }

        @JavascriptInterface
        public void media(String json) {
            mediaInfo = json;
        }

        @JavascriptInterface
        public void blur() {
            host.event("{\"type\":\"input_blur\",\"tab\":" + id + "}");
        }
    }

    private class Client extends WebViewClient {
        @Override
        public boolean shouldOverrideUrlLoading(WebView v, WebResourceRequest r) {
            String u = r.getUrl().toString();
            if (BrowserTabPolicy.isLoadable(u)) {
                return false;
            }
            host.event("{\"type\":\"blocked\",\"tab\":" + id + ",\"url\":" + org.json.JSONObject.quote(u) + "}");
            return true;
        }

        @Override
        public void onPageStarted(WebView v, String u, Bitmap icon) {
            url = u;
            error = "";
            progress = 0;
            refreshNav();
            host.tabChanged(WebTab.this);
        }

        @Override
        public void onPageFinished(WebView v, String u) {
            progress = 100;
            refreshNav();
            v.evaluateJavascript(WebInjected.FOCUS_HOOK, null);
            host.tabChanged(WebTab.this);
        }

        @Override
        public void onReceivedError(WebView v, WebResourceRequest r, WebResourceError e) {
            if (r.isForMainFrame()) {
                error = String.valueOf(e.getDescription());
                host.tabChanged(WebTab.this);
            }
        }

        @Override
        public void doUpdateVisitedHistory(WebView v, String u, boolean isReload) {
            refreshNav();
            host.tabChanged(WebTab.this);
        }
    }

    private class Chrome extends WebChromeClient {
        @Override
        public void onProgressChanged(WebView v, int p) {
            progress = p;
            host.tabChanged(WebTab.this);
        }

        @Override
        public void onReceivedTitle(WebView v, String t) {
            title = t == null ? "" : t;
            host.tabChanged(WebTab.this);
        }

        @Override
        public void onShowCustomView(View v, CustomViewCallback cb) {
            host.customView(WebTab.this, v, cb);
        }

        @Override
        public void onHideCustomView() {
            host.customViewHidden(WebTab.this);
        }

        @Override
        public Bitmap getDefaultVideoPoster() {
            return Bitmap.createBitmap(1, 1, Bitmap.Config.ARGB_8888);
        }

        @Override
        public boolean onCreateWindow(WebView v, boolean isDialog, boolean userGesture, Message resultMsg) {
            if (!userGesture) {
                return false;
            }
            return host.popup(WebTab.this, resultMsg) != null;
        }

        @Override
        public void onCloseWindow(WebView v) {
            host.closeRequested(WebTab.this);
        }

        // No microphone, camera or location for pages: refusing is the safe default on a shared headset.
        @Override
        public void onPermissionRequest(PermissionRequest r) {
            r.deny();
        }

        @Override
        public boolean onJsAlert(WebView v, String u, String m, JsResult r) {
            host.event("{\"type\":\"js_alert\",\"tab\":" + id + ",\"message\":" + org.json.JSONObject.quote(String.valueOf(m)) + "}");
            r.confirm();
            return true;
        }

        @Override
        public boolean onJsConfirm(WebView v, String u, String m, JsResult r) {
            host.event("{\"type\":\"js_alert\",\"tab\":" + id + ",\"message\":" + org.json.JSONObject.quote(String.valueOf(m)) + "}");
            r.cancel();
            return true;
        }

        @Override
        public boolean onJsPrompt(WebView v, String u, String m, String d, JsPromptResult r) {
            r.cancel();
            return true;
        }
    }
}
