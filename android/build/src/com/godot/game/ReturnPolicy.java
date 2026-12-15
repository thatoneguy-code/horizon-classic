package com.godot.game;

import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Set;

/**
 * Stage YX.3: decides WHEN OldUI-Go should come back to the front after an app it launched. No Android classes here, so the
 * decision logic can be unit-tested on a normal JVM with scripted event sequences (see tools/ReturnPolicyTest.java).
 *
 * Input: foreground / background package events (from UsageStatsManager in the service) and a clock tick.
 * Output: tick() says NONE, RETURN (bring OldUI-Go forward now) or STOP (session over, stop watching).
 *
 * Rules (each one answers a line of the Stage YX.3 request):
 *  - Only an app that OldUI-Go itself launched is watched (begin()). Anything the person starts some other way is never touched.
 *  - Moving from the app to another app / activity (YouTube opening a browser, a permission dialog) is navigation: nothing happens.
 *  - OldUI-Go comes back only after the watched app has been seen in front AND the stock home (VrShell etc.) has then stayed in
 *    front, for 1.2 s if the app's process is gone (a real exit or a crash), or for the "return delay" if it can't be told apart
 *    from the universal menu being open.
 *  - At most MAX_RETURNS returns per launch, at least COOLDOWN_MS apart, and a launch that never shows up is dropped: no loops.
 *  - The person arriving in OldUI-Go by themselves ends the session.
 */
final class ReturnPolicy {
    static final int PROC_UNKNOWN = 0, PROC_ALIVE = 1, PROC_DEAD = 2;
    static final int NONE = 0, RETURN = 1, STOP = 2;

    static final long LAUNCH_TIMEOUT_MS = 45000L;    // the app never reached the front: give up quietly
    static final long LAUNCH_IGNORE_SELF_MS = 20000L; // OldUI-Go is still in front while the app starts: ignore that
    static final long DEAD_DEBOUNCE_MS = 1200L;
    static final long COOLDOWN_MS = 10000L;
    static final int MAX_RETURNS = 2;
    static final long RETRY_AFTER_MS = 8000L;         // we returned but home is still in front: one more try after this long

    private static final int IDLE = 0, LAUNCHING = 1, WATCHING = 2, PENDING = 3, DONE = 4;

    private final String self;
    private final Set<String> home = new HashSet<String>();
    private final Set<String> neutral = new HashSet<String>();
    private final long graceMs;
    private final List<String> trace = new ArrayList<String>();

    private int state = IDLE;
    private String target = "";
    private String last = "";
    private boolean seenTarget = false;
    private long beganAt = 0, homeSince = -1, lastReturnAt = -1000000L;
    private int returns = 0;

    ReturnPolicy(String self, Set<String> homePkgs, Set<String> neutralPkgs, long graceMs) {
        this.self = self;
        this.home.addAll(homePkgs);
        this.neutral.addAll(neutralPkgs);
        this.graceMs = Math.max(2000L, Math.min(60000L, graceMs));
    }

    /** the person launched pkg from OldUI-Go */
    boolean begin(String pkg, long now) {
        if (pkg == null || pkg.length() == 0 || pkg.equals(self)) {
            note(now, "not watching: own package");
            return false;
        }
        if (home.contains(pkg)) {
            note(now, "not watching " + pkg + ": it is the stock home / shell itself");
            return false;
        }
        state = LAUNCHING;
        target = pkg;
        last = pkg;
        seenTarget = false;
        beganAt = now;
        homeSince = -1;
        returns = 0;
        note(now, "watching " + pkg);
        return true;
    }

    boolean active() {
        return state != IDLE && state != DONE;
    }

    String last() {
        return last;
    }

    List<String> trace() {
        return trace;
    }

    void onForeground(String pkg, long now) {
        if (!active() || pkg == null) {
            return;
        }
        if (pkg.equals(self)) {
            if (state == LAUNCHING && !seenTarget && now - beganAt < LAUNCH_IGNORE_SELF_MS) {
                note(now, "OldUI-Go still in front while " + target + " starts: ignored");
                return;
            }
            if (returns > 0 && state == PENDING) {
                note(now, "back in OldUI-Go after the automatic return: done");
            } else {
                note(now, "you are back in OldUI-Go yourself: done");
            }
            state = DONE;
            return;
        }
        if (neutral.contains(pkg)) {
            note(now, pkg + " is a system dialog: ignored");
            return;
        }
        if (home.contains(pkg)) {
            if (state == LAUNCHING) {
                note(now, pkg + " in front while " + target + " starts: ignored");
                return;
            }
            if (state == WATCHING || (state == PENDING && homeSince < 0)) {
                state = PENDING;
                homeSince = now;
                note(now, pkg + " (stock home) in front after " + last);
            }
            return;
        }
        // an ordinary app: the one we launched, or something it opened (navigation)
        if (pkg.equals(target)) {
            seenTarget = true;
        } else if (state != LAUNCHING) {
            note(now, pkg + " opened from " + last + ": navigation, not an exit");
        }
        last = pkg;
        state = WATCHING;
        homeSince = -1;
    }

    void onBackground(String pkg, long now) {
        if (state == PENDING && pkg != null && home.contains(pkg)) {
            // home went away again without anything else in front yet: the app or another one is coming back
            homeSince = -1;
            state = WATCHING;
        }
    }

    /** proc = PROC_* state of the last watched app's process. Returns NONE, RETURN or STOP. */
    int tick(long now, int proc) {
        if (state == DONE) {
            return STOP;
        }
        if (state == IDLE) {
            return NONE;
        }
        if (state == LAUNCHING) {
            if (now - beganAt > LAUNCH_TIMEOUT_MS) {
                note(now, target + " never reached the front within 45 s: not watching any more");
                state = DONE;
                return STOP;
            }
            return NONE;
        }
        if (state != PENDING || homeSince < 0) {
            return NONE;
        }
        long held = now - homeSince;
        boolean ready = proc == PROC_DEAD ? held >= DEAD_DEBOUNCE_MS : held >= graceMs;
        if (!ready) {
            return NONE;
        }
        if (returns >= MAX_RETURNS) {
            note(now, "already returned " + returns + " times for this launch: giving up (no loop)");
            state = DONE;
            return STOP;
        }
        if (now - lastReturnAt < COOLDOWN_MS) {
            return NONE;
        }
        returns++;
        lastReturnAt = now;
        note(now, "RETURN to OldUI-Go (" + last + " " + (proc == PROC_DEAD ? "has exited" : proc == PROC_ALIVE ? "still has a process, waited " + (held / 1000) + " s" : "state unknown, waited " + (held / 1000) + " s") + ", return " + returns + " of " + MAX_RETURNS + ")");
        homeSince = now + RETRY_AFTER_MS - (proc == PROC_DEAD ? DEAD_DEBOUNCE_MS : graceMs);   // if home is still in front after RETRY_AFTER_MS, try once more
        return RETURN;
    }

    private void note(long t, String s) {
        if (trace.size() < 200) {
            trace.add(t + " " + s);
        }
    }
}
