package com.godot.game;

/** PC JVM test of the Stage YZ.5 volume gesture (no Android). */
public class VolumePatternTest {
    static int pass = 0, fail = 0;

    static void check(String name, boolean ok) {
        if (ok) { pass++; System.out.println("PASS " + name); } else { fail++; System.out.println("FAIL " + name); }
    }

    static boolean run(VolumePattern p, long[] t, int[] d) {
        boolean fired = false;
        for (int i = 0; i < t.length; i++) {
            if (p.feed(t[i], d[i])) { fired = true; }
        }
        return fired;
    }

    public static void main(String[] a) {
        check("down up down up inside the window fires", run(new VolumePattern(4, 2500), new long[]{0, 400, 800, 1200}, new int[]{-1, 1, -1, 1}));
        check("up down up down fires too (works at either end)", run(new VolumePattern(4, 2500), new long[]{0, 300, 600, 900}, new int[]{1, -1, 1, -1}));
        check("four ups in a row never fires", !run(new VolumePattern(4, 2500), new long[]{0, 200, 400, 600}, new int[]{1, 1, 1, 1}));
        check("ten ups never fires", !run(new VolumePattern(4, 2500), new long[]{0, 1, 2, 3, 4, 5, 6, 7, 8, 9}, new int[]{1, 1, 1, 1, 1, 1, 1, 1, 1, 1}));
        check("too slow does not fire", !run(new VolumePattern(4, 2500), new long[]{0, 1000, 2000, 3000}, new int[]{-1, 1, -1, 1}));
        check("three alternating then a repeat does not fire", !run(new VolumePattern(4, 2500), new long[]{0, 300, 600, 900}, new int[]{-1, 1, -1, -1}));
        check("a stray press before the gesture does not stop it", run(new VolumePattern(4, 2500), new long[]{0, 100, 500, 900, 1300}, new int[]{1, 1, -1, 1, -1}));
        check("old changes fall out of the window but a fresh run still counts", run(new VolumePattern(4, 2500), new long[]{0, 400, 9000, 9300, 9600, 9900}, new int[]{-1, 1, -1, 1, -1, 1}));
        check("zero (no change) is ignored", !new VolumePattern(4, 2500).feed(0, 0));
        VolumePattern p = new VolumePattern(4, 2500);
        run(p, new long[]{0, 300, 600, 900}, new int[]{-1, 1, -1, 1});
        check("after firing it starts over", p.progress() == 0 && !run(p, new long[]{1000, 1300}, new int[]{-1, 1}));
        check("it fires again on a second gesture", run(p, new long[]{1600, 1900}, new int[]{-1, 1}));
        VolumePattern q = new VolumePattern(4, 2500);
        q.feed(0, 1); q.feed(100, -1);
        check("progress counts alternating changes", q.progress() == 2);
        q.feed(200, -1);
        check("a repeat restarts the run at one", q.progress() == 1);
        System.out.println("passed " + pass + ", failed " + fail);
        if (fail > 0) { System.exit(1); }
    }
}
