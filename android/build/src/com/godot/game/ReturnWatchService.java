package com.godot.game;

import android.app.Service;
import android.app.usage.UsageEvents;
import android.app.usage.UsageStatsManager;
import android.content.Context;
import android.content.Intent;
import android.os.Handler;
import android.os.HandlerThread;
import android.os.IBinder;
import android.util.Log;

import java.io.File;
import java.util.HashSet;
import java.util.List;
import java.util.Set;

/**
 * Stage YX.3: a short-lived service with two jobs, both bounded.
 *  ACTION_WATCH: after OldUI-Go launched an app, follow which app is in front (UsageStatsManager events, once a second) and
 *                put OldUI-Go back when ReturnPolicy says the app has really ended. Stops itself when the session is over.
 *  ACTION_BOOT:  after the headset started, make sure OldUI-Go gets in front (the stock home can start later and cover it),
 *                at most 3 tries, never once OldUI-Go is already in front.
 *  ACTION_TEST:  Settings > "Test the return": waits a few seconds, then brings OldUI-Go to the front once.
 * It is never restarted by Android (START_NOT_STICKY) and it runs only while there is something to watch.
 */
public class ReturnWatchService extends Service {
    private static final String TAG = "ReturnWatchService";
    static final String ACTION_WATCH = "com.godot.game.WATCH";
    static final String ACTION_BOOT = "com.godot.game.BOOT";
    static final String ACTION_TEST = "com.godot.game.TEST";
    private static final long POLL_MS = 1000L;
    private static final long MAX_SESSION_MS = 8L * 3600L * 1000L;
    private static final long[] BOOT_DELAYS_MS = {4000L, 12000L, 26000L};

    private HandlerThread thread;
    private Handler handler;
    private ReturnPolicy policy;
    private long sessionStart;
    private long lastEventTs;
    private final Set<String> seenAtLastTs = new HashSet<String>();
    private int generation = 0;

    @Override
    public void onCreate() {
        super.onCreate();
        thread = new HandlerThread("ReturnWatch");
        thread.start();
        handler = new Handler(thread.getLooper());
    }

    @Override
    public IBinder onBind(Intent intent) {
        return null;
    }

    @Override
    public int onStartCommand(Intent intent, int flags, int startId) {
        String action = intent != null ? intent.getAction() : null;
        generation++;
        final int gen = generation;
        handler.removeCallbacksAndMessages(null);
        if (ACTION_WATCH.equals(action)) {
            startWatch(intent.getStringExtra("pkg"), gen);
        } else if (ACTION_BOOT.equals(action)) {
            startBoot(gen);
        } else if (ACTION_TEST.equals(action)) {
            final long wait = Math.max(3, intent.getIntExtra("sec", 8)) * 1000L;
            AutoReturn.log(this, "test: will bring OldUI-Go to the front in " + (wait / 1000) + " s");
            handler.postDelayed(new Runnable() {
                public void run() {
                    boolean in = GodotApp.isResumed();
                    AutoReturn.log(ReturnWatchService.this, in ? "test: OldUI-Go is already in front, nothing to do" : "test: bringing OldUI-Go to the front now");
                    if (!in) {
                        bringFront();
                    }
                    stopSelf();
                }
            }, wait);
        } else {
            stopSelf();
        }
        return START_NOT_STICKY;
    }

    @Override
    public void onDestroy() {
        handler.removeCallbacksAndMessages(null);
        thread.quitSafely();
        super.onDestroy();
    }

    private void bringFront() {
        try {
            startActivity(AutoReturn.frontIntent(this));
        } catch (Throwable t) {
            AutoReturn.log(this, "could not bring OldUI-Go to the front: " + t);
        }
    }

    // ---------------- boot ----------------
    private void startBoot(final int gen) {
        handler.postDelayed(new Runnable() {
            int attempt = 0;

            public void run() {
                if (gen != generation) {
                    return;
                }
                if (GodotApp.isResumed()) {
                    AutoReturn.log(ReturnWatchService.this, "startup: OldUI-Go is in front, done");
                    stopSelf();
                    return;
                }
                if (attempt >= BOOT_DELAYS_MS.length) {
                    AutoReturn.log(ReturnWatchService.this, "startup: gave up after " + attempt + " tries (something else keeps the front)");
                    stopSelf();
                    return;
                }
                attempt++;
                AutoReturn.log(ReturnWatchService.this, "startup: launching OldUI-Go (try " + attempt + " of " + BOOT_DELAYS_MS.length + ")");
                bringFront();
                long next = attempt < BOOT_DELAYS_MS.length ? BOOT_DELAYS_MS[attempt] - BOOT_DELAYS_MS[attempt - 1] : 12000L;
                handler.postDelayed(this, next);
            }
        }, BOOT_DELAYS_MS[0]);
    }

    // ---------------- watching an app OldUI-Go launched ----------------
    private void startWatch(String pkg, final int gen) {
        long delay = AutoReturn.delaySec(this) * 1000L;
        policy = new ReturnPolicy(getPackageName(), AutoReturn.HOME, AutoReturn.NEUTRAL, delay);
        sessionStart = System.currentTimeMillis();
        lastEventTs = sessionStart - 1500L;
        seenAtLastTs.clear();
        if (!policy.begin(pkg, sessionStart)) {
            flushTrace();
            stopSelf();
            return;
        }
        AutoReturn.log(this, "watching " + pkg + " (return delay " + (delay / 1000) + " s)");
        handler.post(new Runnable() {
            public void run() {
                if (gen != generation) {
                    return;
                }
                poll();
                long now = System.currentTimeMillis();
                int proc = policy.last().length() > 0 ? AutoReturn.procState(new File("/proc"), policy.last(), getPackageName()) : ReturnPolicy.PROC_UNKNOWN;
                int act = policy.tick(now, proc);
                flushTrace();
                if (act == ReturnPolicy.RETURN) {
                    if (GodotApp.isResumed()) {
                        AutoReturn.log(ReturnWatchService.this, "OldUI-Go is already in front: no return needed");
                    } else {
                        // Stage YZ.6d: the Meta button was pressed in an app that is still running: ask for the session card too
                        // (unless the Menu Lab service already did in the last 30 s, or the app is gone)
                        try {
                            String managed = policy.last();
                            long fired = Long.parseLong(MenuLab.get(ReturnWatchService.this, "last_menu_fire", "0"));
                            if (MenuLab.flag(ReturnWatchService.this, "menu_on_trigger", false) && MenuLab.flag(ReturnWatchService.this, "trig_return", true)
                                    && managed.length() > 0 && !managed.equals(getPackageName()) && proc != ReturnPolicy.PROC_DEAD && now - fired > 30000L) {
                                MenuLab.writePending(ReturnWatchService.this, managed, "return watcher (Meta menu)");
                                MenuLab.log(ReturnWatchService.this, "trigger", "return watcher: asking for the card for " + managed);
                            }
                        } catch (Throwable t) {
                            AutoReturn.log(ReturnWatchService.this, "card request failed: " + t);
                        }
                        bringFront();
                        AutoReturn.prefs(ReturnWatchService.this).edit().putLong("last_return", now).putInt("returns", AutoReturn.prefs(ReturnWatchService.this).getInt("returns", 0) + 1).apply();
                    }
                }
                if (act == ReturnPolicy.STOP || now - sessionStart > MAX_SESSION_MS || !policy.active() && act != ReturnPolicy.RETURN) {
                    AutoReturn.log(ReturnWatchService.this, "stopped watching " + policy.last());
                    stopSelf();
                    return;
                }
                handler.postDelayed(this, POLL_MS);
            }
        });
    }

    private void poll() {
        try {
            UsageStatsManager usm = (UsageStatsManager) getSystemService(Context.USAGE_STATS_SERVICE);
            if (usm == null) {
                return;
            }
            long now = System.currentTimeMillis();
            UsageEvents ev = usm.queryEvents(lastEventTs, now + 1000L);
            UsageEvents.Event e = new UsageEvents.Event();
            while (ev != null && ev.hasNextEvent()) {
                ev.getNextEvent(e);
                long ts = e.getTimeStamp();
                int type = e.getEventType();
                String key = type + "|" + e.getPackageName() + "|" + ts;
                if (ts < lastEventTs || (ts == lastEventTs && seenAtLastTs.contains(key))) {
                    continue;
                }
                if (ts > lastEventTs) {
                    lastEventTs = ts;
                    seenAtLastTs.clear();
                }
                seenAtLastTs.add(key);
                if (type == UsageEvents.Event.MOVE_TO_FOREGROUND) {
                    policy.onForeground(e.getPackageName(), ts);
                } else if (type == UsageEvents.Event.MOVE_TO_BACKGROUND) {
                    policy.onBackground(e.getPackageName(), ts);
                }
            }
        } catch (Throwable t) {
            Log.w(TAG, "poll failed", t);
        }
    }

    private int traceDone = 0;

    private void flushTrace() {
        List<String> t = policy.trace();
        while (traceDone < t.size()) {
            String line = t.get(traceDone++);
            int sp = line.indexOf(' ');
            AutoReturn.log(this, sp > 0 ? line.substring(sp + 1) : line);
        }
    }
}
