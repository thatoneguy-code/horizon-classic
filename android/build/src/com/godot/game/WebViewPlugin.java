package com.godot.game;

import android.app.Activity;
import android.app.DownloadManager;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.content.pm.PackageInfo;
import android.net.Uri;
import android.os.Build;
import android.util.Log;
import android.os.Environment;
import android.os.Handler;
import android.os.Looper;
import android.os.Message;
import android.view.KeyEvent;
import android.view.View;
import android.view.ViewGroup;
import android.webkit.CookieManager;
import android.webkit.WebChromeClient;
import android.webkit.WebSettings;
import android.webkit.WebStorage;
import android.webkit.WebView;
import android.widget.FrameLayout;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.json.JSONArray;
import org.json.JSONObject;

import java.util.ArrayDeque;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collections;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * The in-launcher browser (Stage YZ.4). A real Android WebView per tab, drawn hardware-accelerated into a private virtual
 * display and handed to Godot as frames (see WebSurfaceHost); tabs, fullscreen video, downloads, pop-ups, mouse / touch /
 * wheel / keyboard input and an event queue for the launcher. Registered through the manifest meta-data, only
 * created when the Browser window asks. Everything touching a WebView runs on the UI thread.
 * COMPILES against API 25 + godot-lib. Never run on a Go. Which WebView the Go has decides how modern pages look.
 */
public class WebViewPlugin extends GodotPlugin implements WebTab.Host {
    private final Activity activity;
    private final Handler ui = new Handler(Looper.getMainLooper());
    private final WebSurfaceHost host;
    private final WebInput input = new WebInput();
    private final Map<Integer, WebTab> tabs = new LinkedHashMap<Integer, WebTab>();
    private final ArrayDeque<String> events = new ArrayDeque<String>();
    private int nextId = 1;
    private int maxTabs = 4;
    private int maxLive = 2;
    private WebTab active;
    private boolean created = false;
    private boolean paused = false;
    private boolean softForced = false;
    private int cssWidth = 1000;
    private View customView;
    private WebChromeClient.CustomViewCallback customCb;
    private BroadcastReceiver downloadDone;
    private volatile String stateJson = "{}";
    private volatile String engineJson = "{}";
    private volatile String jsResult = "";
    private volatile int jsSeq = 0;

    public WebViewPlugin(Godot godot) {
        super(godot);
        this.activity = getActivity();
        this.host = new WebSurfaceHost(activity);
    }

    @Override
    public String getPluginName() {
        return "WebViewPlugin";
    }

    @Override
    public List<String> getPluginMethods() {
        return Arrays.asList("isAvailable", "probeEngine", "getEngineInfo", "create", "resize", "destroy", "setPaused",
                "loadUrl", "goBack", "goForward", "reload", "stopLoading", "newTab", "closeTab", "switchTab",
                "touch", "mouse", "wheel", "scrollBy", "key", "typeText", "pressEnter", "setFocusedValue",
                "getFrame", "getFrameSeq", "getState", "pollEvents", "setDesktopMode", "setTextZoom",
                "exitFullscreen", "clearBrowsingData", "evalJs", "getJsResult", "setLimits", "setFrameFile", "getFramePath", "soundTest");
    }

    /** true when this Android has a WebView class and is new enough for the pieces the browser uses (API 24+) */
    public boolean isAvailable() {
        try {
            Class.forName("android.webkit.WebView");
            return Build.VERSION.SDK_INT >= 24;
        } catch (Throwable t) {
            return false;
        }
    }

    /** Starts looking up which WebView the device has (it loads the WebView, so only when asked). Read the answer with getEngineInfo(). */
    public void probeEngine() {
        ui.post(new Runnable() {
            @Override
            public void run() {
                try {
                    JSONObject o = new JSONObject();
                    String ua = WebSettings.getDefaultUserAgent(activity);
                    o.put("sdk", Build.VERSION.SDK_INT);
                    o.put("ua", ua);
                    o.put("chrome", BrowserTabPolicy.chromeMajor(ua));
                    try {
                        Object pi = Class.forName("android.webkit.WebViewFactory").getMethod("getLoadedPackageInfo").invoke(null);
                        if (pi instanceof PackageInfo) {
                            o.put("package", ((PackageInfo) pi).packageName);
                            o.put("version", ((PackageInfo) pi).versionName);
                        }
                    } catch (Throwable ignored) {
                        o.put("package", "unknown");
                    }
                    engineJson = o.toString();
                } catch (Throwable t) {
                    engineJson = "{\"error\":" + JSONObject.quote(String.valueOf(t)) + "}";
                }
            }
        });
    }

    public String getEngineInfo() {
        return engineJson;
    }

    /** Opens the browser surface (tabs come from newTab). w x h = frame pixels; css = page width in CSS pixels; soft = skip the hardware path. */
    public void create(final int w, final int h, final int css, final boolean soft) {
        ui.post(new Runnable() {
            @Override
            public void run() {
                if (created) {
                    return;
                }
                try {
                    cssWidth = css;
                    softForced = soft;
                    int[] size = BrowserTabPolicy.frameSize(w, h, 1.0f);
                    if (!host.start(size[0], size[1], BrowserTabPolicy.densityFor(size[0], cssWidth), soft)) {
                        push("{\"type\":\"error\",\"message\":" + JSONObject.quote("browser surface failed: " + host.error) + "}");
                        return;
                    }
                    created = true;
                    registerDownloadReceiver();
                    ui.postDelayed(watchdog, 6000);
                    ui.postDelayed(ticker, 300);
                } catch (Throwable t) {
                    push("{\"type\":\"error\",\"message\":" + JSONObject.quote(String.valueOf(t)) + "}");
                }
            }
        });
    }

    // if the hardware path never produced a picture, or only blank ones, start over in software mode (slower, no video)
    private final Runnable watchdog = new Runnable() {
        @Override
        public void run() {
            if (!created || !"hw".equals(host.mode)) {
                return;
            }
            if (host.frameSeq() == 0) {
                fallbackToSoft("the hardware path produced no picture");
                return;
            }
            watchBlank(0);
        }
    };

    // pictures arrive but all one colour although a page has loaded: the page is not being drawn on the virtual display
    private void watchBlank(final int round) {
        ui.postDelayed(new Runnable() {
            @Override
            public void run() {
                if (!created || !"hw".equals(host.mode)) {
                    return;
                }
                if (host.pictureNonBlank() > 0) {
                    return;
                }
                boolean loaded = active != null && active.progress >= 100 && active.title != null && active.title.length() > 0;
                if (loaded) {
                    fallbackToSoft("the hardware path drew only blank pictures");
                } else if (round < 8) {
                    watchBlank(round + 1);
                }
            }
        }, 3000);
    }

    private void fallbackToSoft(String reason) {
        Log.w("OldUIGoWeb", "falling back to software drawing: " + reason);
        List<String> urls = new ArrayList<String>();
        for (WebTab t : tabs.values()) {
            urls.add(t.url);
        }
        closeAll();
        if (host.start(host.width(), host.height(), BrowserTabPolicy.densityFor(host.width(), cssWidth), true)) {
            created = true;
            softForced = true;
            for (String u : urls) {
                openTab(u);
            }
            push("{\"type\":\"mode_fallback\",\"mode\":\"soft\",\"reason\":" + JSONObject.quote(reason) + "}");
        } else {
            created = false;
            push("{\"type\":\"error\",\"message\":" + JSONObject.quote("no browser surface: " + host.error) + "}");
        }
    }

    private final Runnable ticker = new Runnable() {
        @Override
        public void run() {
            if (!created) {
                return;
            }
            publishState();
            ui.postDelayed(this, 300);
        }
    };

    public void resize(final int w, final int h) {
        ui.post(new Runnable() {
            @Override
            public void run() {
                if (created) {
                    int[] size = BrowserTabPolicy.frameSize(w, h, 1.0f);
                    host.resize(size[0], size[1]);
                    publishState();
                }
            }
        });
    }

    public void setLimits(final int tabsMax, final int live) {
        maxTabs = Math.max(1, tabsMax);
        maxLive = Math.max(1, live);
    }

    private void closeAll() {
        exitFullscreenNow();
        for (WebTab t : tabs.values()) {
            t.destroyView();
        }
        tabs.clear();
        active = null;
        host.stop();
    }

    public void destroy() {
        ui.post(new Runnable() {
            @Override
            public void run() {
                created = false;
                closeAll();
                if (downloadDone != null) {
                    try {
                        activity.unregisterReceiver(downloadDone);
                    } catch (Throwable ignored) {
                    }
                    downloadDone = null;
                }
                stateJson = "{}";
            }
        });
    }

    /** the window is minimised / shown again: stop page timers and drawing while nobody looks */
    public void setPaused(final boolean p) {
        ui.post(new Runnable() {
            @Override
            public void run() {
                paused = p;
                if (active != null && active.web != null) {
                    if (p) {
                        active.web.onPause();
                        active.web.pauseTimers();
                    } else {
                        active.web.onResume();
                        active.web.resumeTimers();
                    }
                }
            }
        });
    }

    @Override
    public void onMainPause() {
        setPaused(true);
    }

    @Override
    public void onMainResume() {
        setPaused(false);
    }

    // ---------- tabs ----------
    /** A new tab becomes the active one. Returns its id at once (the page is created on the UI thread). */
    public int newTab(final String url) {
        final int id;
        synchronized (this) {
            id = nextId++;
        }
        ui.post(new Runnable() {
            @Override
            public void run() {
                if (!created || tabs.size() >= maxTabs) {
                    push("{\"type\":\"too_many_tabs\"}");
                    return;
                }
                openTabWithId(id, url);
            }
        });
        return id;
    }

    private WebTab openTab(String url) {
        int id;
        synchronized (this) {
            id = nextId++;
        }
        return openTabWithId(id, url);
    }

    private WebTab openTabWithId(int id, String url) {
        WebTab t = new WebTab(id, this);
        tabs.put(id, t);
        activate(t);
        if (url != null && url.length() > 0) {
            t.load(url);
        }
        return t;
    }

    private void activate(WebTab t) {
        if (active != null && active != t && active.web != null) {
            active.web.onPause();
            if (active.web.getParent() == host.root()) {
                host.root().removeView(active.web);
            }
        }
        t.ensure();
        t.lastUsed = System.nanoTime();
        if (t.web.getParent() == null) {
            host.root().addView(t.web, new FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
        }
        t.web.onResume();
        t.web.requestFocus();
        active = t;
        trimBackgroundTabs();
        publishState();
    }

    private void trimBackgroundTabs() {
        List<WebTab> all = new ArrayList<WebTab>(tabs.values());
        Collections.sort(all, new Comparator<WebTab>() {
            @Override
            public int compare(WebTab a, WebTab b) {
                return a.lastUsed < b.lastUsed ? -1 : (a.lastUsed > b.lastUsed ? 1 : 0);
            }
        });
        List<Integer> order = new ArrayList<Integer>();
        List<Integer> alive = new ArrayList<Integer>();
        for (WebTab t : all) {
            order.add(t.id);
            if (t.alive()) {
                alive.add(t.id);
            }
        }
        for (Integer id : BrowserTabPolicy.tabsToDiscard(order, alive, active == null ? -1 : active.id, maxLive)) {
            WebTab t = tabs.get(id);
            if (t != null) {
                t.discard();
            }
        }
    }

    public void switchTab(final int id) {
        ui.post(new Runnable() {
            @Override
            public void run() {
                WebTab t = tabs.get(id);
                if (t != null && t != active) {
                    exitFullscreenNow();
                    activate(t);
                }
            }
        });
    }

    public void closeTab(final int id) {
        ui.post(new Runnable() {
            @Override
            public void run() {
                closeTabNow(tabs.get(id));
            }
        });
    }

    private void closeTabNow(WebTab t) {
        if (t == null) {
            return;
        }
        boolean wasActive = t == active;
        if (wasActive) {
            exitFullscreenNow();
        }
        tabs.remove(t.id);
        t.destroyView();
        if (wasActive) {
            active = null;
            WebTab best = null;
            for (WebTab o : tabs.values()) {
                if (best == null || o.lastUsed > best.lastUsed) {
                    best = o;
                }
            }
            if (best != null) {
                activate(best);
            }
        }
        publishState();
    }

    // ---------- navigation (the active tab) ----------
    public void loadUrl(final String u) {
        ui.post(new Runnable() {
            @Override
            public void run() {
                if (active != null && BrowserTabPolicy.isLoadable(u)) {
                    active.load(u);
                    publishState();
                }
            }
        });
    }

    public void goBack() {
        ui.post(new Runnable() { @Override public void run() { if (active != null && active.web != null && active.web.canGoBack()) { active.web.goBack(); } } });
    }

    public void goForward() {
        ui.post(new Runnable() { @Override public void run() { if (active != null && active.web != null && active.web.canGoForward()) { active.web.goForward(); } } });
    }

    public void reload() {
        ui.post(new Runnable() { @Override public void run() { if (active != null && active.web != null) { active.web.reload(); } } });
    }

    public void stopLoading() {
        ui.post(new Runnable() { @Override public void run() { if (active != null && active.web != null) { active.web.stopLoading(); } } });
    }

    public void setDesktopMode(final boolean on) {
        ui.post(new Runnable() {
            @Override
            public void run() {
                if (active != null) {
                    active.desktop = on;
                    active.applyView(true);
                    publishState();
                }
            }
        });
    }

    public void setTextZoom(final int percent) {
        ui.post(new Runnable() {
            @Override
            public void run() {
                if (active != null) {
                    active.textZoom = Math.max(50, Math.min(250, percent));
                    active.applyView(false);
                    publishState();
                }
            }
        });
    }

    // ---------- input (frame pixels) ----------
    private View target() {
        return customView != null ? customView : (active != null ? active.web : null);
    }

    public void touch(final int x, final int y, final int action) {
        ui.post(new Runnable() { @Override public void run() { input.touch(target(), x, y, action); } });
    }

    public void mouse(final int x, final int y, final int action, final int buttons) {
        ui.post(new Runnable() { @Override public void run() { input.mouse(target(), x, y, action, buttons); } });
    }

    /** dx, dy in "clicks" (1.0 = one notch); dy > 0 scrolls down */
    public void wheel(final int x, final int y, final float dx, final float dy) {
        ui.post(new Runnable() { @Override public void run() { input.wheel(target(), x, y, dx, dy); } });
    }

    public void scrollBy(final int dy) {
        ui.post(new Runnable() { @Override public void run() { if (active != null && active.web != null) { active.web.scrollBy(0, dy); } } });
    }

    public void key(final int keyCode, final int action) {
        ui.post(new Runnable() { @Override public void run() { input.key(target(), keyCode, action); } });
    }

    public void pressEnter() {
        ui.post(new Runnable() {
            @Override
            public void run() {
                input.key(target(), KeyEvent.KEYCODE_ENTER, 0);
                input.key(target(), KeyEvent.KEYCODE_ENTER, 1);
            }
        });
    }

    public void typeText(final String text) {
        ui.post(new Runnable() {
            @Override
            public void run() {
                View v = target();
                if (v == null || text == null) {
                    return;
                }
                String rest = input.typeChars(v, text);
                if (rest.length() > 0 && active != null && active.web != null) {
                    active.web.evaluateJavascript(WebInjected.insertText(rest), null);
                }
            }
        });
    }

    /** Replaces the focused field's whole text (the launcher keyboard keeps its own copy). */
    public void setFocusedValue(final String text) {
        ui.post(new Runnable() {
            @Override
            public void run() {
                if (active != null && active.web != null && text != null) {
                    active.web.evaluateJavascript(WebInjected.setFocusedValue(text), null);
                }
            }
        });
    }

    // ---------- frames and state ----------
    public byte[] getFrame() {
        return host.frame();
    }

    public int getFrameSeq() {
        return host.frameSeq();
    }

    /** Godot asks for pictures to be written to a file when it cannot take the byte[] return value */
    public void setFrameFile(final boolean on) {
        host.setFileMode(on);
    }

    /** one beep from Android itself, then one from the page: shows which sound path works */
    public void soundTest() {
        ui.post(new Runnable() {
            @Override
            public void run() {
                try {
                    android.media.ToneGenerator tg = new android.media.ToneGenerator(android.media.AudioManager.STREAM_MUSIC, 80);
                    tg.startTone(android.media.ToneGenerator.TONE_PROP_BEEP, 500);
                } catch (Throwable t) {
                    Log.e("OldUIGoWeb", "native beep failed: " + t);
                }
                ui.postDelayed(new Runnable() {
                    @Override
                    public void run() {
                        if (active != null && active.web != null) {
                            active.web.evaluateJavascript(WebInjected.BEEP, null);
                        }
                    }
                }, 1000);
            }
        });
    }

    public String getFramePath() {
        return host.framePath();
    }

    public String getState() {
        return stateJson;
    }

    public synchronized String pollEvents() {
        if (events.isEmpty()) {
            return "[]";
        }
        StringBuilder sb = new StringBuilder("[");
        boolean first = true;
        while (!events.isEmpty()) {
            if (!first) {
                sb.append(',');
            }
            sb.append(events.poll());
            first = false;
        }
        return sb.append(']').toString();
    }

    private synchronized void push(String json) {
        if (events.size() > 64) {
            events.poll();
        }
        events.add(json);
    }

    private void publishState() {
        try {
            JSONObject o = new JSONObject();
            o.put("mode", host.mode);
            o.put("w", host.width());
            o.put("h", host.height());
            o.put("fullscreen", customView != null);
            o.put("paused", paused);
            o.put("error", host.error);
            o.put("pictures", host.pictures());
            o.put("pictureContent", host.pictureNonBlank());
            o.put("frameLen", host.lastLen());
            o.put("fileMode", host.fileMode());
            o.put("sdk", Build.VERSION.SDK_INT);
            try {
                android.media.AudioManager am = (android.media.AudioManager) activity.getSystemService(Context.AUDIO_SERVICE);
                JSONObject a = new JSONObject();
                a.put("vol", am.getStreamVolume(android.media.AudioManager.STREAM_MUSIC));
                a.put("max", am.getStreamMaxVolume(android.media.AudioManager.STREAM_MUSIC));
                a.put("active", am.isMusicActive());
                a.put("mode", am.getMode());
                a.put("muted", Build.VERSION.SDK_INT >= 23 && am.isStreamMute(android.media.AudioManager.STREAM_MUSIC));
                o.put("audio", a);
            } catch (Throwable t) {
                o.put("audio", "unavailable: " + t);
            }
            if (active != null) {
                o.put("media", active.mediaInfo);
            }
            int live = 0;
            JSONArray arr = new JSONArray();
            for (WebTab t : tabs.values()) {
                JSONObject j = new JSONObject();
                j.put("id", t.id);
                j.put("url", t.url);
                j.put("title", t.title);
                j.put("alive", t.alive());
                arr.put(j);
                if (t.alive()) {
                    live++;
                }
            }
            o.put("tabs", arr);
            o.put("live", live);
            if (active != null) {
                o.put("tab", active.id);
                o.put("url", active.url);
                o.put("title", active.title);
                o.put("progress", active.progress);
                o.put("canBack", active.canBack);
                o.put("canForward", active.canFwd);
                o.put("desktop", active.desktop);
                o.put("zoom", active.textZoom);
                o.put("pageError", active.error);
            }
            stateJson = o.toString();
        } catch (Throwable t) {
            stateJson = "{\"error\":" + JSONObject.quote(String.valueOf(t)) + "}";
        }
    }

    // ---------- WebTab.Host ----------
    @Override
    public Context webContext() {
        return host.context();
    }

    @Override
    public void tabChanged(WebTab t) {
        publishState();
    }

    @Override
    public void event(String json) {
        push(json);
    }

    @Override
    public void customView(WebTab t, View v, WebChromeClient.CustomViewCallback cb) {
        if (customView != null) {
            cb.onCustomViewHidden();
            return;
        }
        customView = v;
        customCb = cb;
        host.root().addView(v, new FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
        push("{\"type\":\"fullscreen\",\"on\":true}");
        publishState();
    }

    @Override
    public void customViewHidden(WebTab t) {
        exitFullscreenNow();
    }

    private void exitFullscreenNow() {
        if (customView == null) {
            return;
        }
        View v = customView;
        WebChromeClient.CustomViewCallback cb = customCb;
        customView = null;
        customCb = null;
        if (v.getParent() instanceof ViewGroup) {
            ((ViewGroup) v.getParent()).removeView(v);
        }
        if (cb != null) {
            cb.onCustomViewHidden();
        }
        push("{\"type\":\"fullscreen\",\"on\":false}");
        publishState();
    }

    public void exitFullscreen() {
        ui.post(new Runnable() { @Override public void run() { exitFullscreenNow(); } });
    }

    @Override
    public WebTab popup(WebTab opener, Message resultMsg) {
        if (tabs.size() >= maxTabs) {
            push("{\"type\":\"too_many_tabs\"}");
            return null;
        }
        WebTab t = openTab("");
        if (t.web == null || !(resultMsg.obj instanceof WebView.WebViewTransport)) {
            return null;
        }
        ((WebView.WebViewTransport) resultMsg.obj).setWebView(t.web);
        resultMsg.sendToTarget();
        push("{\"type\":\"new_tab\",\"tab\":" + t.id + "}");
        return t;
    }

    @Override
    public void closeRequested(WebTab t) {
        closeTabNow(t);
        push("{\"type\":\"tab_closed\",\"tab\":" + t.id + "}");
    }

    // ---------- downloads ----------
    @Override
    public void download(WebTab t, String url, String ua, String disposition, String mime) {
        try {
            if (!url.startsWith("http://") && !url.startsWith("https://")) {
                push("{\"type\":\"download_failed\",\"message\":\"Only http and https downloads are supported (not blob: or data:)\"}");
                return;
            }
            String name = BrowserTabPolicy.safeFileName(android.webkit.URLUtil.guessFileName(url, disposition, mime));
            DownloadManager.Request r = new DownloadManager.Request(Uri.parse(url));
            r.setMimeType(mime);
            String cookie = CookieManager.getInstance().getCookie(url);
            if (cookie != null) {
                r.addRequestHeader("Cookie", cookie);
            }
            r.addRequestHeader("User-Agent", ua);
            r.setNotificationVisibility(DownloadManager.Request.VISIBILITY_VISIBLE_NOTIFY_COMPLETED);
            r.setDestinationInExternalPublicDir(Environment.DIRECTORY_DOWNLOADS, name);
            DownloadManager dm = (DownloadManager) activity.getSystemService(Context.DOWNLOAD_SERVICE);
            long id = dm.enqueue(r);
            push("{\"type\":\"download_started\",\"id\":" + id + ",\"name\":" + JSONObject.quote(name) + "}");
        } catch (Throwable e) {
            push("{\"type\":\"download_failed\",\"message\":" + JSONObject.quote(String.valueOf(e)) + "}");
        }
    }

    private void registerDownloadReceiver() {
        if (downloadDone != null) {
            return;
        }
        downloadDone = new BroadcastReceiver() {
            @Override
            public void onReceive(Context c, Intent i) {
                push("{\"type\":\"download_done\",\"id\":" + i.getLongExtra(DownloadManager.EXTRA_DOWNLOAD_ID, -1) + "}");
            }
        };
        try {
            activity.registerReceiver(downloadDone, new IntentFilter(DownloadManager.ACTION_DOWNLOAD_COMPLETE));
        } catch (Throwable ignored) {
            downloadDone = null;
        }
    }

    // ---------- housekeeping ----------
    public void clearBrowsingData() {
        ui.post(new Runnable() {
            @Override
            public void run() {
                CookieManager.getInstance().removeAllCookies(null);
                WebStorage.getInstance().deleteAllData();
                for (WebTab t : tabs.values()) {
                    if (t.web != null) {
                        t.web.clearCache(true);
                        t.web.clearFormData();
                    }
                }
                push("{\"type\":\"data_cleared\"}");
            }
        });
    }

    /** Runs a script in the active page; read the JSON-encoded result with getJsResult() (used by the built-in test page). */
    public void evalJs(final String script) {
        ui.post(new Runnable() {
            @Override
            public void run() {
                if (active != null && active.web != null) {
                    active.web.evaluateJavascript(script, new android.webkit.ValueCallback<String>() {
                        @Override
                        public void onReceiveValue(String v) {
                            jsResult = v == null ? "" : v;
                            jsSeq++;
                        }
                    });
                }
            }
        });
    }

    public String getJsResult() {
        return jsSeq + ":" + jsResult;
    }
}
