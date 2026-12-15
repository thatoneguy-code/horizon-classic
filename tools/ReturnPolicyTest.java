package com.godot.game;

import java.io.File;
import java.io.FileOutputStream;
import java.util.*;

/** PC JVM test of the Stage YX.3 decision logic (no Android). Run: see OLDUI-GO-v0.10-stageYX3-NOTES.md */
public class ReturnPolicyTest {
    static int pass = 0, fail = 0;
    static final String SELF = "com.godot.game.self";
    static final String APP = "com.google.android.youtube";
    static final String HOME = "com.oculus.vrshell";

    static void check(String name, boolean ok) {
        if (ok) { pass++; System.out.println("PASS " + name); } else { fail++; System.out.println("FAIL " + name); }
    }

    static ReturnPolicy mk(long grace) {
        Set<String> home = new HashSet<String>(Arrays.asList(HOME, "com.oculus.vrshell.home", "com.oculus.home"));
        Set<String> neutral = new HashSet<String>(Arrays.asList("android", "com.android.systemui"));
        return new ReturnPolicy(SELF, home, neutral, grace);
    }

    /** runs ticks every second from t0 to t1 and returns the time of the first RETURN (or -1), STOP stops */
    static long runTicks(ReturnPolicy p, long t0, long t1, int proc, int[] returnsOut) {
        long first = -1;
        for (long t = t0; t <= t1; t += 1000) {
            int a = p.tick(t, proc);
            if (a == ReturnPolicy.RETURN) { if (first < 0) first = t; if (returnsOut != null) returnsOut[0]++; }
            if (a == ReturnPolicy.STOP) break;
        }
        return first;
    }

    public static void main(String[] args) throws Exception {
        // 1 normal exit: app in front, then home in front, process gone -> return after ~1.2 s
        ReturnPolicy p = mk(6000);
        p.begin(APP, 0);
        p.onForeground(SELF, 500);               // OldUI-Go still showing while the app starts
        p.onForeground(APP, 3000);
        p.onForeground(HOME, 20000);
        long r = runTicks(p, 20000, 30000, ReturnPolicy.PROC_DEAD, null);
        check("normal exit (process dead) returns after debounce", r >= 21200 && r <= 22200);

        // 2 universal menu / paused: process alive -> never returns on its own while home is in front
        p = mk(6000); p.begin(APP, 0); p.onForeground(APP, 3000); p.onForeground(HOME, 20000);
        int[] n = {0};
        r = runTicks(p, 20000, 60000, ReturnPolicy.PROC_ALIVE, n);
        check("process alive: returns only after the full delay (6 s), not at 1.2 s", r >= 26000 && r <= 27000);

        // 3 unknown process state: waits the grace delay
        p = mk(15000); p.begin(APP, 0); p.onForeground(APP, 3000); p.onForeground(HOME, 20000);
        r = runTicks(p, 20000, 60000, ReturnPolicy.PROC_UNKNOWN, null);
        check("unknown state waits the configured 15 s", r >= 35000 && r <= 36000);

        // 4 menu opened then closed quickly: home shows 3 s, app comes back -> no return
        p = mk(6000); p.begin(APP, 0); p.onForeground(APP, 3000); p.onForeground(HOME, 20000);
        runTicks(p, 20000, 22000, ReturnPolicy.PROC_ALIVE, null);
        p.onBackground(HOME, 23000); p.onForeground(APP, 23000);
        r = runTicks(p, 23000, 60000, ReturnPolicy.PROC_ALIVE, null);
        check("menu closed again: no return", r == -1);

        // 5 navigation: app opens another app (browser) -> no return, session continues; later exit still returns
        p = mk(6000); p.begin(APP, 0); p.onForeground(APP, 3000);
        p.onForeground("com.android.chrome", 10000);
        r = runTicks(p, 10000, 40000, ReturnPolicy.PROC_ALIVE, null);
        check("navigation to another app: no return", r == -1);
        p.onForeground(HOME, 41000);
        r = runTicks(p, 41000, 50000, ReturnPolicy.PROC_DEAD, null);
        check("after navigation, ending the second app returns", r > 0);

        // 6 system dialog (permission, installer) in between is ignored
        p = mk(6000); p.begin(APP, 0); p.onForeground(APP, 3000);
        p.onForeground("android", 5000); p.onForeground("com.android.systemui", 5100); p.onForeground(APP, 6000);
        r = runTicks(p, 6000, 40000, ReturnPolicy.PROC_ALIVE, null);
        check("system dialog on top: no return", r == -1);

        // 7 crash: app vanishes, home shows, process dead -> return quickly
        p = mk(6000); p.begin(APP, 0); p.onForeground(APP, 3000); p.onForeground(HOME, 8000);
        r = runTicks(p, 8000, 20000, ReturnPolicy.PROC_DEAD, null);
        check("crash (home + dead) returns fast", r >= 9200 && r <= 10200);

        // 8 launch never shows (app missing/blocked): give up after 45 s, never returns
        p = mk(6000); p.begin(APP, 0); p.onForeground(HOME, 5000);
        r = runTicks(p, 0, 120000, ReturnPolicy.PROC_DEAD, null);
        check("launch that never reaches the front: no return, STOP", r == -1 && !p.active() || p.tick(120000, 0) == ReturnPolicy.STOP);

        // 9 stock home shown while app is starting is ignored (the Go flashes home at launch)
        p = mk(6000); p.begin(APP, 0); p.onForeground(HOME, 500); p.onForeground(APP, 2500);
        r = runTicks(p, 500, 30000, ReturnPolicy.PROC_ALIVE, null);
        check("home flash during launch: no return", r == -1);

        // 10 person goes back to OldUI-Go manually -> session over, never returns afterwards
        p = mk(6000); p.begin(APP, 0); p.onForeground(APP, 3000); p.onForeground(SELF, 9000);
        p.onForeground(HOME, 12000);
        r = runTicks(p, 9000, 40000, ReturnPolicy.PROC_DEAD, null);
        check("user already back in OldUI-Go: session ended, no return", r == -1 && !p.active());

        // 11 loop protection: home stays in front after a return -> at most MAX_RETURNS then stop
        p = mk(3000); p.begin(APP, 0); p.onForeground(APP, 3000); p.onForeground(HOME, 8000);
        int[] c = {0};
        runTicks(p, 8000, 200000, ReturnPolicy.PROC_DEAD, c);
        check("home never leaves: at most " + ReturnPolicy.MAX_RETURNS + " returns (got " + c[0] + ")", c[0] == ReturnPolicy.MAX_RETURNS);

        // 12 cooldown: returns are >= COOLDOWN apart
        p = mk(2000); p.begin(APP, 0); p.onForeground(APP, 3000); p.onForeground(HOME, 8000);
        List<Long> times = new ArrayList<Long>();
        for (long t = 8000; t < 100000; t += 1000) if (p.tick(t, ReturnPolicy.PROC_DEAD) == ReturnPolicy.RETURN) times.add(t);
        check("cooldown respected between returns", times.size() < 2 || times.get(1) - times.get(0) >= ReturnPolicy.COOLDOWN_MS);

        // 13 own package / stock home are never watched
        p = mk(6000);
        check("own package not watched", !p.begin(SELF, 0) && !p.active());
        check("stock home not watched", !p.begin(HOME, 0) && !p.active());
        check("null/empty not watched", !p.begin("", 0) && !p.begin(null, 0));

        // 14 events without a session are ignored; second launch starts a clean session
        p = mk(6000); p.onForeground(HOME, 100);
        check("no session: events ignored", p.tick(100000, 0) == ReturnPolicy.NONE);
        p.begin(APP, 0); p.onForeground(APP, 3000); p.onForeground(HOME, 8000);
        runTicks(p, 8000, 12000, ReturnPolicy.PROC_DEAD, null);
        p.onForeground(SELF, 13000);
        check("back in OldUI-Go ends session", !p.active());
        check("second launch starts again", p.begin("org.mozilla.vrbrowser", 20000) && p.active());

        // 15 rapid event bursts do not double-return
        p = mk(2000); p.begin(APP, 0); p.onForeground(APP, 1000);
        for (int i = 0; i < 20; i++) { p.onForeground(HOME, 5000 + i); p.onBackground(HOME, 5000 + i); }
        p.onForeground(HOME, 6000);
        int[] c2 = {0};
        for (long t = 6000; t < 9000; t += 250) if (p.tick(t, ReturnPolicy.PROC_DEAD) == ReturnPolicy.RETURN) c2[0]++;
        check("burst of events gives exactly one return", c2[0] == 1);

        // 16 grace is clamped to 2..60 s
        p = mk(100); p.begin(APP, 0); p.onForeground(APP, 1000); p.onForeground(HOME, 2000);
        r = runTicks(p, 2000, 10000, ReturnPolicy.PROC_UNKNOWN, null);
        check("grace below 2 s is clamped to 2 s", r >= 4000 && r <= 4100);

        // 17 /proc scan on this Linux JVM
        File dir = new File(System.getProperty("java.io.tmpdir"), "fakeproc" + System.nanoTime());
        for (String[] e : new String[][]{{"101", "system_server"}, {"102", "com.oculus.vrshell"}, {"103", "zygote"}, {"104", APP + ":player"}, {"105", SELF}}) {
            File d = new File(dir, e[0]); d.mkdirs();
            FileOutputStream o = new FileOutputStream(new File(d, "cmdline")); o.write((e[1] + "\0").getBytes()); o.close();
        }
        check("proc scan: sub-process of the app counts as alive", AutoReturn.procState(dir, APP, SELF) == ReturnPolicy.PROC_ALIVE);
        check("proc scan: absent app is dead when others readable", AutoReturn.procState(dir, "org.other.app", SELF) == ReturnPolicy.PROC_DEAD);
        check("proc scan: an app whose name only starts the same is not alive", AutoReturn.procState(dir, "com.google.android", SELF) == ReturnPolicy.PROC_DEAD);
        File few = new File(System.getProperty("java.io.tmpdir"), "fakeproc2" + System.nanoTime());
        File d = new File(few, "7"); d.mkdirs();
        FileOutputStream o = new FileOutputStream(new File(d, "cmdline")); o.write((SELF + "\0").getBytes()); o.close();
        check("proc scan: nothing foreign readable -> UNKNOWN (new Android hides it)", AutoReturn.procState(few, APP, SELF) == ReturnPolicy.PROC_UNKNOWN);
        check("proc scan: missing /proc -> UNKNOWN", AutoReturn.procState(new File("/nonexistent-xyz"), APP, SELF) == ReturnPolicy.PROC_UNKNOWN);
        check("proc scan: the real /proc of this JVM works without crashing", AutoReturn.procState(new File("/proc"), "no.such.pkg", SELF) != ReturnPolicy.PROC_ALIVE);

        System.out.println("RESULT: " + pass + " passed, " + fail + " failed");
        System.exit(fail == 0 ? 0 : 1);
    }
}
