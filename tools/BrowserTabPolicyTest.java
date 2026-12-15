package com.godot.game;

import java.util.*;

/** PC JVM test of the Stage YZ.4 browser decisions (no Android). Run: see OLDUI-GO-v0.10-stageYZ4-NOTES.md */
public class BrowserTabPolicyTest {
    static int pass = 0, fail = 0;

    static void check(String name, boolean ok) {
        if (ok) { pass++; System.out.println("PASS " + name); } else { fail++; System.out.println("FAIL " + name); }
    }

    static List<Integer> L(Integer... v) { return new ArrayList<Integer>(Arrays.asList(v)); }

    public static void main(String[] args) {
        // ---- which background tabs to throw away (least recently used first, never the active one)
        check("under the limit: nothing discarded", BrowserTabPolicy.tabsToDiscard(L(1, 2), L(1, 2), 2, 2).isEmpty());
        check("one over: the oldest background tab goes", BrowserTabPolicy.tabsToDiscard(L(1, 2, 3), L(1, 2, 3), 3, 2).equals(L(1)));
        check("two over: the two oldest go", BrowserTabPolicy.tabsToDiscard(L(1, 2, 3, 4), L(1, 2, 3, 4), 4, 2).equals(L(1, 2)));
        check("the active tab is never discarded even when it is the oldest", BrowserTabPolicy.tabsToDiscard(L(1, 2, 3), L(1, 2, 3), 1, 1).equals(L(2, 3)));
        check("tabs already discarded are skipped", BrowserTabPolicy.tabsToDiscard(L(1, 2, 3), L(2, 3), 3, 1).equals(L(2)));
        check("a limit of 0 still keeps one tab alive", BrowserTabPolicy.tabsToDiscard(L(1, 2), L(1, 2), 2, 0).equals(L(1)));
        check("empty lists are fine", BrowserTabPolicy.tabsToDiscard(L(), L(), -1, 2).isEmpty());
        check("unknown active id is fine", BrowserTabPolicy.tabsToDiscard(L(1, 2, 3), L(1, 2, 3), 99, 2).equals(L(1)));

        // ---- picture size
        int[] a = BrowserTabPolicy.frameSize(1150, 602, 1.0f);
        check("frame size at full quality keeps the content size (even numbers)", a[0] == 1150 && a[1] == 602);
        int[] b = BrowserTabPolicy.frameSize(1150, 602, 0.6f);
        check("frame size at 0.6 quality is smaller", b[0] == 690 && b[1] == 360);
        int[] c = BrowserTabPolicy.frameSize(1151, 603, 1.0f);
        check("odd sizes are rounded down to even", c[0] % 2 == 0 && c[1] % 2 == 0);
        int[] d = BrowserTabPolicy.frameSize(5000, 5000, 1.0f);
        check("huge sizes are clamped to the maximum", d[0] == 1280 && d[1] == 800);
        int[] e = BrowserTabPolicy.frameSize(10, 10, 1.0f);
        check("tiny sizes are clamped to the minimum", e[0] == 256 && e[1] == 256);
        check("quality below 0.5 is treated as 0.5", BrowserTabPolicy.frameSize(1000, 600, 0.1f)[0] == 500);
        check("quality above 1 is treated as 1", BrowserTabPolicy.frameSize(1000, 600, 3f)[0] == 1000);

        // ---- density
        check("1000 px wide frame, 1000 css -> 160 dpi (1:1)", BrowserTabPolicy.densityFor(1000, 1000) == 160);
        check("1200 px frame, 1000 css -> 192 dpi", BrowserTabPolicy.densityFor(1200, 1000) == 192);
        check("never below 0.75 dpr", BrowserTabPolicy.densityFor(300, 1000) == 120);
        check("never above 2.5 dpr", BrowserTabPolicy.densityFor(1280, 320) == 400);
        check("silly css width is raised to 320", BrowserTabPolicy.densityFor(640, 1) == 320);

        // ---- user agents
        String phone = "Mozilla/5.0 (Linux; Android 7.1.1; Pixel Build/NOF26V; wv) AppleWebKit/537.36 (KHTML, like Gecko) Version/4.0 Chrome/119.0.6045.193 Mobile Safari/537.36";
        String desk = BrowserTabPolicy.desktopUserAgent(phone);
        check("desktop UA drops the Android part", !desk.contains("Android"));
        check("desktop UA drops Mobile", !desk.contains("Mobile"));
        check("desktop UA keeps the real Chrome version", desk.contains("Chrome/119.0.6045.193"));
        check("desktop UA says X11 Linux", desk.contains("X11; Linux x86_64"));
        check("desktop UA of null stays null", BrowserTabPolicy.desktopUserAgent(null) == null);
        check("desktop UA of empty stays empty", BrowserTabPolicy.desktopUserAgent("").equals(""));
        check("chrome major from the phone UA", BrowserTabPolicy.chromeMajor(phone) == 119);
        check("chrome major of an old WebView UA", BrowserTabPolicy.chromeMajor("Mozilla/5.0 (Linux; Android 7.1.1) AppleWebKit/537.36 (KHTML, like Gecko) Version/4.0 Chrome/52.0.2743.100 Mobile Safari/537.36") == 52);
        check("chrome major of a non-Chrome UA is -1", BrowserTabPolicy.chromeMajor("curl/8") == -1);
        check("chrome major of null is -1", BrowserTabPolicy.chromeMajor(null) == -1);

        // ---- which addresses the browser loads itself
        check("https loads", BrowserTabPolicy.isLoadable("https://example.com/a?b=c"));
        check("http loads", BrowserTabPolicy.isLoadable("http://192.168.1.5:8080/"));
        check("upper-case scheme loads", BrowserTabPolicy.isLoadable("HTTPS://EXAMPLE.COM"));
        check("file loads (the built-in test page)", BrowserTabPolicy.isLoadable("file:///data/x.html"));
        check("about:blank loads", BrowserTabPolicy.isLoadable("about:blank"));
        check("intent: is refused (would open another app)", !BrowserTabPolicy.isLoadable("intent://scan/#Intent;scheme=zxing;end"));
        check("market: is refused", !BrowserTabPolicy.isLoadable("market://details?id=com.x"));
        check("tel: is refused", !BrowserTabPolicy.isLoadable("tel:12345"));
        check("mailto: is refused", !BrowserTabPolicy.isLoadable("mailto:a@b.c"));
        check("empty is refused", !BrowserTabPolicy.isLoadable(""));
        check("null is refused", !BrowserTabPolicy.isLoadable(null));
        check("leading spaces are tolerated", BrowserTabPolicy.isLoadable("  https://a.b"));

        // ---- download file names
        check("plain name stays", BrowserTabPolicy.safeFileName("movie.mp4").equals("movie.mp4"));
        check("path parts are cut off", BrowserTabPolicy.safeFileName("../../etc/passwd").equals("passwd"));
        check("windows path parts are cut off", BrowserTabPolicy.safeFileName("C:\\x\\y.txt").equals("y.txt"));
        check("odd characters become underscores", BrowserTabPolicy.safeFileName("a<b>:c?.txt").equals("a_b__c_.txt"));
        check("leading dots are removed", BrowserTabPolicy.safeFileName("...hidden").equals("hidden"));
        check("empty name becomes download", BrowserTabPolicy.safeFileName("").equals("download"));
        check("null name becomes download", BrowserTabPolicy.safeFileName(null).equals("download"));
        check("only dots becomes download", BrowserTabPolicy.safeFileName("....").equals("download"));
        StringBuilder longName = new StringBuilder();
        for (int i = 0; i < 300; i++) { longName.append('a'); }
        check("very long names are shortened", BrowserTabPolicy.safeFileName(longName.toString()).length() == 120);

        System.out.println("RESULT: " + pass + " passed, " + fail + " failed");
        System.exit(fail == 0 ? 0 : 1);
    }
}
