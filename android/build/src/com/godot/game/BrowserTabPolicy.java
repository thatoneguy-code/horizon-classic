package com.godot.game;

import java.util.ArrayList;
import java.util.List;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Pure decisions for the in-launcher browser (no Android classes, so a PC JVM can test it: tools/BrowserTabPolicyTest.java).
 * Which background tabs to throw away, how big the page picture is, how to turn a phone user agent into a desktop one,
 * and which URL schemes the browser may open itself.
 */
public final class BrowserTabPolicy {
    public static final int MAX_FRAME_W = 1280;
    public static final int MAX_FRAME_H = 800;
    public static final int MIN_FRAME = 256;

    private BrowserTabPolicy() {
    }

    /**
     * Tabs whose WebView should be destroyed (their state is saved first) so that at most maxLive stay alive.
     * order = tab ids, least recently used first, most recently used last. The active tab is never returned.
     */
    public static List<Integer> tabsToDiscard(List<Integer> order, List<Integer> alive, int active, int maxLive) {
        List<Integer> out = new ArrayList<Integer>();
        int live = 0;
        for (Integer id : alive) {
            if (id != null) {
                live++;
            }
        }
        int limit = Math.max(1, maxLive);
        for (Integer id : order) {
            if (live <= limit) {
                break;
            }
            if (id == null || id == active || !alive.contains(id)) {
                continue;
            }
            out.add(id);
            live--;
        }
        return out;
    }

    /** Page picture size: the content area scaled by quality (0.5 .. 1.0), clamped and made even. */
    public static int[] frameSize(int contentW, int contentH, float quality) {
        float q = Math.max(0.5f, Math.min(1.0f, quality));
        int w = clamp(Math.round(contentW * q), MIN_FRAME, MAX_FRAME_W);
        int h = clamp(Math.round(contentH * q), MIN_FRAME, MAX_FRAME_H);
        return new int[] {w & ~1, h & ~1};
    }

    /** Screen density (dpi) that lays a page out about cssWidth CSS pixels wide in a frame frameW pixels wide. */
    public static int densityFor(int frameW, int cssWidth) {
        int css = Math.max(320, cssWidth);
        float dpr = Math.max(0.75f, Math.min(2.5f, frameW / (float) css));
        return Math.round(160f * dpr);
    }

    private static final Pattern ANDROID_PART = Pattern.compile("\\(Linux; Android[^)]*\\)");

    /** "Request desktop site": the real user agent with the Android part replaced and "Mobile" removed. */
    public static String desktopUserAgent(String ua) {
        if (ua == null || ua.length() == 0) {
            return ua;
        }
        String d = ANDROID_PART.matcher(ua).replaceFirst("(X11; Linux x86_64)");
        return d.replace(" Mobile Safari", " Safari").replace(" Mobile ", " ").trim();
    }

    private static final Pattern CHROME = Pattern.compile("Chrome/(\\d+)");

    /** Major Chromium version found in a user agent, or -1. */
    public static int chromeMajor(String ua) {
        if (ua == null) {
            return -1;
        }
        Matcher m = CHROME.matcher(ua);
        return m.find() ? Integer.parseInt(m.group(1)) : -1;
    }

    /** true for schemes the browser loads itself. Everything else (intent:, market:, tel:, ...) is refused so no other app opens. */
    public static boolean isLoadable(String url) {
        if (url == null) {
            return false;
        }
        String u = url.trim().toLowerCase();
        return u.startsWith("http://") || u.startsWith("https://") || u.startsWith("file://")
                || u.startsWith("about:") || u.startsWith("data:") || u.startsWith("javascript:") || u.startsWith("blob:");
    }

    /** A file name safe to save under Download/: no path parts, no odd characters, never empty. */
    public static String safeFileName(String name) {
        String n = name == null ? "" : name;
        int slash = Math.max(n.lastIndexOf('/'), n.lastIndexOf('\\'));
        if (slash >= 0) {
            n = n.substring(slash + 1);
        }
        n = n.replaceAll("[^A-Za-z0-9._ -]", "_").trim();
        while (n.startsWith(".")) {
            n = n.substring(1);
        }
        if (n.length() > 120) {
            n = n.substring(n.length() - 120);
        }
        return n.length() == 0 ? "download" : n;
    }

    private static int clamp(int v, int lo, int hi) {
        return Math.max(lo, Math.min(hi, v));
    }
}
