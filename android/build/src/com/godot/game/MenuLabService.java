package com.godot.game;

import android.app.ActivityManager;
import android.app.PendingIntent;
import android.app.Service;
import android.app.usage.UsageEvents;
import android.app.usage.UsageStatsManager;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.content.pm.PackageManager;
import android.graphics.Color;
import android.graphics.PixelFormat;
import android.hardware.input.InputManager;
import android.media.AudioManager;
import android.os.Bundle;
import android.os.Handler;
import android.os.HandlerThread;
import android.os.IBinder;
import android.os.Looper;
import android.provider.Settings;
import android.util.Log;
import android.view.Gravity;
import android.view.InputDevice;
import android.view.WindowManager;
import android.widget.TextView;

import java.io.BufferedReader;
import java.io.File;
import java.io.InputStreamReader;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Set;

/**
 * Stage YZ.5 Menu Lab: one bounded service that runs in its own process (":menulab") so it stays small while a big VR app is in
 * front. It RECORDS what Android lets an ordinary app see (volume broadcasts, system-dialog broadcasts, foreground changes,
 * optionally the system log), can open the OldUI-Go session menu from a trigger, and runs the foreground / resume / quit /
 * restart tests. It never consumes input and never blocks any button. It stops itself after the time chosen on the Lab page.
 * Everything it learns goes to MenuLab.log(), a readable file.
 */
public class MenuLabService extends Service {
    private static final String TAG = "MenuLabService";
    static final String A_START = "com.godot.game.LAB_START";
    static final String A_STOP = "com.godot.game.LAB_STOP";
    static final String A_CONFIG = "com.godot.game.LAB_CONFIG";
    static final String A_TEST = "com.godot.game.LAB_TEST";
    static final String A_TRIGGER = "com.godot.game.LAB_TRIGGER";
    static final String VOLUME_ACTION = "android.media.VOLUME_CHANGED_ACTION";
    private static final long HEARTBEAT_MS = 30000L;

    private HandlerThread thread;
    private Handler handler;
    private Handler main;
    private int generation = 0;
    private long until = 0;
    private long startedAt = 0;
    private boolean registered = false;
    private BroadcastReceiver receiver;
    private VolumePattern pattern;
    private int patStream = -1;
    private int patStartVol = -1;
    private long lastTrigger = 0;
    private volatile Thread logcatThread;
    private volatile Process logcatProc;
    private InputManager.InputDeviceListener devListener;

    // foreground tracking
    private long lastEventTs = 0;
    private final Set<String> seenAtLastTs = new HashSet<String>();
    private String current = "";
    private String lastApp = "";
    private boolean noUsageLogged = false;
    private long pollMs = 400L;   // YZ.7: was 1000 ms; the card had to wait for this poll to see Meta's menu come up
    private long fastUntil = 0;
    private String watchPkg = null;
    private String watchLabel = "";
    private long watchStart = 0;
    private long watchDeadline = 0;

    @Override
    public void onCreate() {
        super.onCreate();
        thread = new HandlerThread("MenuLab");
        thread.start();
        handler = new Handler(thread.getLooper());
        main = new Handler(Looper.getMainLooper());
    }

    @Override
    public IBinder onBind(Intent intent) {
        return null;
    }

    @Override
    public int onStartCommand(Intent intent, int flags, int startId) {
        String action = intent != null ? intent.getAction() : null;
        if (intent == null) {
            // Android restarted the service after killing it (START_STICKY)
            long u = MenuLab.num(this, "until", 0);
            if (u > System.currentTimeMillis()) {
                MenuLab.log(this, "service", "RESTARTED by Android after it was killed (still " + ((u - System.currentTimeMillis()) / 1000) + " s to run)");
                beginSession(u);
            } else {
                stopSelf();
            }
            return START_STICKY;
        }
        if (A_START.equals(action)) {
            long u = System.currentTimeMillis() + Math.max(1, intent.getIntExtra("min", 15)) * 60000L;
            MenuLab.set(this, "until", String.valueOf(u));
            beginSession(u);
        } else if (A_STOP.equals(action)) {
            endSession("stopped from the Lab page");
            stopSelf();
        } else if (A_CONFIG.equals(action)) {
            MenuLab.log(this, "service", "options changed");
            loadPattern();
            restartLogcat();
        } else if (A_TEST.equals(action)) {
            if (!registered) {
                beginSession(System.currentTimeMillis() + 10 * 60000L);
            }
            runTest(intent.getStringExtra("test"), intent.getStringExtra("pkg"), intent.getIntExtra("sec", 8), intent.getIntExtra("variant", 0));
        } else if (A_TRIGGER.equals(action)) {
            fireMenu(intent.getStringExtra("source") == null ? "intent" : intent.getStringExtra("source"));
        }
        return START_STICKY;
    }

    @Override
    public void onDestroy() {
        endSession("service destroyed");
        thread.quitSafely();
        super.onDestroy();
    }

    @Override
    public void onLowMemory() {
        MenuLab.log(this, "memory", "onLowMemory (the system is short of memory)");
    }

    @Override
    public void onTrimMemory(int level) {
        MenuLab.log(this, "memory", "onTrimMemory level " + level);
    }

    // ---------------- session ----------------
    private void beginSession(long untilMs) {
        generation++;
        final int gen = generation;
        until = untilMs;
        startedAt = System.currentTimeMillis();
        if (!registered) {
            registerAll();
        }
        MenuLab.set(this, "running", "1");
        loadPattern();
        MenuLab.log(this, "service", "started, pid " + android.os.Process.myPid() + ", runs " + ((untilMs - startedAt) / 1000) + " s, usage access " + hasUsage()
                + ", system log " + hasReadLogs() + ", menu on trigger " + MenuLab.flag(this, "menu_on_trigger", false));
        snapshotInputDevices();
        lastEventTs = System.currentTimeMillis() - 2000L;
        seenAtLastTs.clear();
        restartLogcat();
        handler.removeCallbacksAndMessages(null);
        handler.post(pollRunnable(gen));
        handler.postDelayed(heartbeat(gen), HEARTBEAT_MS);
    }

    private void endSession(String why) {
        generation++;
        handler.removeCallbacksAndMessages(null);
        unregisterAll();
        stopLogcat();
        MenuLab.set(this, "running", "0");
        MenuLab.log(this, "service", "ended: " + why);
    }

    private boolean hasUsage() {
        return AutoReturn.usageAccess(this);
    }

    private boolean hasReadLogs() {
        return checkCallingOrSelfPermission("android.permission.READ_LOGS") == PackageManager.PERMISSION_GRANTED;
    }

    private void loadPattern() {
        pattern = new VolumePattern((int) MenuLab.num(this, "pat_n", 4), MenuLab.num(this, "pat_ms", 2500));
    }

    private Runnable heartbeat(final int gen) {
        return new Runnable() {
            public void run() {
                if (gen != generation) {
                    return;
                }
                if (System.currentTimeMillis() > until) {
                    endSession("time is up");
                    stopSelf();
                    return;
                }
                ActivityManager am = (ActivityManager) getSystemService(Context.ACTIVITY_SERVICE);
                ActivityManager.MemoryInfo mi = new ActivityManager.MemoryInfo();
                if (am != null) {
                    am.getMemoryInfo(mi);
                }
                MenuLab.log(MenuLabService.this, "alive", ((System.currentTimeMillis() - startedAt) / 1000) + " s up, free memory " + (mi.availMem / 1048576L) + " MB"
                        + (mi.lowMemory ? " LOW" : "") + ", in front: " + (current.length() == 0 ? "?" : current));
                handler.postDelayed(this, HEARTBEAT_MS);
            }
        };
    }

    // ---------------- broadcasts ----------------
    private void registerAll() {
        receiver = new BroadcastReceiver() {
            public void onReceive(Context c, Intent i) {
                onBroadcast(i);
            }
        };
        List<String> actions = new ArrayList<String>();
        actions.add(VOLUME_ACTION);
        actions.add("android.media.STREAM_MUTE_CHANGED_ACTION");
        actions.add(Intent.ACTION_CLOSE_SYSTEM_DIALOGS);
        actions.add(Intent.ACTION_SCREEN_ON);
        actions.add(Intent.ACTION_SCREEN_OFF);
        actions.add(Intent.ACTION_USER_PRESENT);
        actions.add(Intent.ACTION_HEADSET_PLUG);
        actions.add(Intent.ACTION_POWER_CONNECTED);
        actions.add(Intent.ACTION_POWER_DISCONNECTED);
        actions.add("android.intent.action.DOCK_EVENT");
        // a guess taken from a Quest 2 system log, not known to be sent on the Go; most likely protected, so we just see whether it arrives
        actions.add("com.oculus.vrshell.intent.action.LAUNCH");
        actions.addAll(MenuLab.extraActions(this));
        int ok = 0;
        for (String a : actions) {
            try {
                registerReceiver(receiver, new IntentFilter(a));
                ok++;
            } catch (Throwable t) {
                MenuLab.log(this, "service", "could not listen for " + a + ": " + t);
            }
        }
        registered = true;
        MenuLab.log(this, "broadcast", "listening for " + ok + " actions: " + actions);
        try {
            InputManager im = (InputManager) getSystemService(Context.INPUT_SERVICE);
            devListener = new InputManager.InputDeviceListener() {
                public void onInputDeviceAdded(int id) {
                    MenuLab.log(MenuLabService.this, "input", "device ADDED " + describeDevice(id));
                }

                public void onInputDeviceRemoved(int id) {
                    MenuLab.log(MenuLabService.this, "input", "device REMOVED id " + id);
                }

                public void onInputDeviceChanged(int id) {
                    MenuLab.log(MenuLabService.this, "input", "device CHANGED " + describeDevice(id));
                }
            };
            if (im != null) {
                im.registerInputDeviceListener(devListener, handler);
            }
        } catch (Throwable t) {
            MenuLab.log(this, "input", "device listener failed: " + t);
        }
    }

    private void unregisterAll() {
        if (registered) {
            try {
                unregisterReceiver(receiver);
            } catch (Throwable ignored) {
            }
            try {
                InputManager im = (InputManager) getSystemService(Context.INPUT_SERVICE);
                if (im != null && devListener != null) {
                    im.unregisterInputDeviceListener(devListener);
                }
            } catch (Throwable ignored) {
            }
            registered = false;
        }
    }

    private void snapshotInputDevices() {
        try {
            int[] ids = InputDevice.getDeviceIds();
            StringBuilder sb = new StringBuilder();
            for (int id : ids) {
                sb.append("\n    ").append(describeDevice(id));
            }
            MenuLab.log(this, "input", ids.length + " input devices:" + sb);
        } catch (Throwable t) {
            MenuLab.log(this, "input", "device list failed: " + t);
        }
    }

    private String describeDevice(int id) {
        InputDevice d = InputDevice.getDevice(id);
        if (d == null) {
            return "id " + id + " (gone)";
        }
        return "id " + id + " \"" + d.getName() + "\" sources 0x" + Integer.toHexString(d.getSources()) + " vendor " + d.getVendorId() + " product " + d.getProductId()
                + (d.isVirtual() ? " virtual" : "");
    }

    private void onBroadcast(Intent i) {
        String a = i.getAction();
        if (a == null) {
            return;
        }
        if (VOLUME_ACTION.equals(a)) {
            int stream = i.getIntExtra("android.media.EXTRA_VOLUME_STREAM_TYPE", -1);
            int val = i.getIntExtra("android.media.EXTRA_VOLUME_STREAM_VALUE", -1);
            int prev = i.getIntExtra("android.media.EXTRA_PREV_VOLUME_STREAM_VALUE", -1);
            int dir = val > prev ? 1 : (val < prev ? -1 : 0);
            MenuLab.log(this, "volume", "stream " + stream + " " + prev + " -> " + val + (dir == 0 ? " (no change)" : dir > 0 ? " UP" : " DOWN")
                    + "  in front: " + (current.length() == 0 ? "?" : current));
            if (dir != 0 && MenuLab.flag(this, "trig_volume", true)) {
                if (pattern.progress() == 0) {
                    patStream = stream;
                    patStartVol = prev;
                }
                if (pattern.feed(System.currentTimeMillis(), dir)) {
                    MenuLab.log(this, "trigger", "volume pattern completed (" + MenuLab.num(this, "pat_n", 4) + " alternating changes)");
                    fireMenu("volume pattern");
                }
            }
            return;
        }
        StringBuilder sb = new StringBuilder(a);
        Bundle b = i.getExtras();
        if (b != null) {
            for (String k : b.keySet()) {
                sb.append("  ").append(k).append('=').append(String.valueOf(b.get(k)));
            }
        }
        MenuLab.log(this, "broadcast", sb.toString());
    }

    // ---------------- foreground tracking ----------------
    private Runnable pollRunnable(final int gen) {
        return new Runnable() {
            public void run() {
                if (gen != generation) {
                    return;
                }
                pollUsage();
                long now = System.currentTimeMillis();
                if (watchPkg != null && now > watchDeadline) {
                    MenuLab.log(MenuLabService.this, "test", "NO foreground event for " + watchPkg + " within " + ((watchDeadline - watchStart) / 1000) + " s (" + watchLabel + ")");
                    watchPkg = null;
                }
                long next = now < fastUntil ? 250L : pollMs;
                handler.postDelayed(this, next);
            }
        };
    }

    private void pollUsage() {
        try {
            if (!hasUsage()) {
                if (!noUsageLogged) {
                    noUsageLogged = true;
                    MenuLab.log(this, "fg", "no Usage access, so the front app can't be followed (Settings > Startup and Return > Allow usage access)");
                }
                return;
            }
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
                String pkg = e.getPackageName();
                String key = type + "|" + pkg + "|" + ts;
                if (ts < lastEventTs || (ts == lastEventTs && seenAtLastTs.contains(key))) {
                    continue;
                }
                if (ts > lastEventTs) {
                    lastEventTs = ts;
                    seenAtLastTs.clear();
                }
                seenAtLastTs.add(key);
                if (type == UsageEvents.Event.MOVE_TO_FOREGROUND) {
                    current = pkg;
                    if (!pkg.equals(getPackageName()) && !AutoReturn.HOME.contains(pkg) && !AutoReturn.NEUTRAL.contains(pkg)) {
                        lastApp = pkg;
                        MenuLab.set(this, "last_app", pkg);
                    }
                    MenuLab.log(this, "fg", pkg + " came to the FRONT" + (e.getClassName() != null ? " (" + e.getClassName() + ")" : "") + ", " + AppLaunch.pidText(AppLaunch.pidOf(pkg)));
                    if (AutoReturn.HOME.contains(pkg) && lastApp.length() > 0 && MenuLab.flag(this, "menu_on_trigger", false) && MenuLab.flag(this, "trig_home", true)) {
                        // Meta's own menu came up over the app: after a short moment, if the app is still running, OldUI-Go's card opens
                        final String managed = lastApp;
                        final String homePkg = pkg;
                        handler.postDelayed(new Runnable() {
                            public void run() {
                                if (AutoReturn.HOME.contains(current) && AppLaunch.pidOf(managed) > 0) {
                                    fireMenu("Meta menu in front (" + homePkg + ")");
                                } else {
                                    MenuLab.log(MenuLabService.this, "trigger", "Meta menu in front: not opening the card (" + (AutoReturn.HOME.contains(current) ? managed + " is not running" : "something else came to the front") + ")");
                                }
                            }
                        }, 450L);   // YZ.7: was 1200 ms
                    }
                    if (watchPkg != null && watchPkg.equals(pkg)) {
                        MenuLab.log(this, "test", watchLabel + ": " + pkg + " in front after " + (ts - watchStart) + " ms");
                        watchPkg = null;
                    }
                } else if (type == UsageEvents.Event.MOVE_TO_BACKGROUND) {
                    MenuLab.log(this, "fg", pkg + " went to the BACK");
                }
            }
        } catch (Throwable t) {
            Log.w(TAG, "pollUsage failed", t);
        }
    }

    private void watchFor(String pkg, String label, long timeoutMs) {
        watchPkg = pkg;
        watchLabel = label;
        watchStart = System.currentTimeMillis();
        watchDeadline = watchStart + timeoutMs;
        fastUntil = watchDeadline + 500L;
    }

    // ---------------- the system log (needs READ_LOGS, granted from a PC) ----------------
    private void restartLogcat() {
        stopLogcat();
        if (!MenuLab.flag(this, "trig_logcat", true)) {
            return;
        }
        if (!hasReadLogs()) {
            MenuLab.log(this, "logcat", "not allowed to read the system log (only this app's own lines would show). To allow it, run on a PC: adb shell pm grant " + getPackageName() + " android.permission.READ_LOGS   then start the probe again");
            return;
        }
        final int gen = generation;
        logcatThread = new Thread(new Runnable() {
            public void run() {
                watchLogcat(gen);
            }
        }, "MenuLabLogcat");
        logcatThread.start();
    }

    private void stopLogcat() {
        Process p = logcatProc;
        if (p != null) {
            p.destroy();
        }
        logcatProc = null;
        logcatThread = null;
    }

    private static final String[] LOG_WORDS = {"systemux://", "dialog/exit", "Ignoring Injected", "homekey", "KEYCODE_HOME", "KEYCODE_BACK", "KEYCODE_VOLUME",
        "ShellControl", "InputHooks", "recenter", "universal menu", "OVRMonitor"};

    private void watchLogcat(int gen) {
        BufferedReader r = null;
        try {
            Process p = Runtime.getRuntime().exec(new String[] {"logcat", "-v", "time", "-T", "1"});
            logcatProc = p;
            MenuLab.log(this, "logcat", "reading the system log");
            r = new BufferedReader(new InputStreamReader(p.getInputStream()));
            String line;
            long windowStart = 0;
            int inWindow = 0;
            while ((line = r.readLine()) != null && gen == generation) {
                boolean hit = false;
                for (String w : LOG_WORDS) {
                    if (line.contains(w)) {
                        hit = true;
                        break;
                    }
                }
                if (!hit) {
                    continue;
                }
                long now = System.currentTimeMillis();
                if (now - windowStart > 1000L) {
                    windowStart = now;
                    inWindow = 0;
                }
                if (++inWindow > 4) {
                    continue;
                }
                String shown = line.length() > 220 ? line.substring(0, 220) + "..." : line;
                MenuLab.log(this, "logcat", shown);
                if (line.contains("systemux://dialog/exit") && line.contains("sendBroadcastIntent")) {
                    MenuLab.log(this, "trigger", "the Oculus button's exit dialog was requested (seen in the system log)");
                    if (MenuLab.flag(this, "trig_logcat_menu", false)) {
                        fireMenu("oculus button (system log)");
                    }
                }
            }
        } catch (Throwable t) {
            MenuLab.log(this, "logcat", "stopped: " + t);
        } finally {
            try {
                if (r != null) {
                    r.close();
                }
            } catch (Throwable ignored) {
            }
        }
    }

    // ---------------- opening the session menu ----------------
    private void fireMenu(String source) {
        long now = System.currentTimeMillis();
        if (now - lastTrigger < 4000L) {
            MenuLab.log(this, "trigger", source + ": ignored (a trigger fired " + (now - lastTrigger) + " ms ago)");
            return;
        }
        lastTrigger = now;
        if (!MenuLab.flag(this, "menu_on_trigger", false)) {
            MenuLab.log(this, "trigger", source + ": would open the menu, but 'Open the menu on a trigger' is off");
            return;
        }
        String prev = lastApp.length() > 0 ? lastApp : MenuLab.get(this, "last_app", "");
        MenuLab.log(this, "trigger", source + ": opening the menu; app in front: " + (current.length() == 0 ? "?" : current) + ", app to manage: " + (prev.length() == 0 ? "none known" : prev));
        restoreVolume();
        MenuLab.set(this, "last_menu_fire", String.valueOf(now));
        MenuLab.writePending(this, prev, source);
        bringFront((int) MenuLab.num(this, "front_variant", 0), "menu trigger");
    }

    private void restoreVolume() {
        try {
            if (patStartVol >= 0 && patStream >= 0) {
                AudioManager am = (AudioManager) getSystemService(Context.AUDIO_SERVICE);
                if (am != null) {
                    am.setStreamVolume(patStream, patStartVol, 0);
                    MenuLab.log(this, "volume", "put stream " + patStream + " back to " + patStartVol + " after the pattern");
                }
            }
        } catch (Throwable t) {
            MenuLab.log(this, "volume", "could not restore the volume: " + t);
        }
        patStartVol = -1;
    }

    /** variants: 0 launch intent (same as the return watcher), 1 moveTaskToFront, 2 the HOME intent, 3 PendingIntent */
    private void bringFront(int variant, String label) {
        String self = getPackageName();
        watchFor(self, "OldUI-Go to the front, variant " + variant + " (" + label + ")", 8000L);
        MenuLab.log(this, "front", "asking for OldUI-Go to come to the front, variant " + variant + "; in front now: " + (current.length() == 0 ? "?" : current)
                + "; app to manage " + lastApp + " " + AppLaunch.pidText(AppLaunch.pidOf(lastApp.length() == 0 ? "-" : lastApp)));
        try {
            if (variant == 1) {
                long id = MenuLab.num(this, "task_id", -1);
                ActivityManager am = (ActivityManager) getSystemService(Context.ACTIVITY_SERVICE);
                if (id < 0 || am == null) {
                    MenuLab.log(this, "front", "variant 1 needs OldUI-Go's task id, which isn't known yet (open OldUI-Go once)");
                } else {
                    am.moveTaskToFront((int) id, 0);
                }
            } else if (variant == 2) {
                Intent h = new Intent(Intent.ACTION_MAIN);
                h.addCategory(Intent.CATEGORY_HOME);
                h.setPackage(self);
                h.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
                startActivity(h);
            } else if (variant == 3) {
                PendingIntent.getActivity(this, 0, AutoReturn.frontIntent(this), PendingIntent.FLAG_UPDATE_CURRENT).send();
            } else {
                startActivity(AutoReturn.frontIntent(this));
            }
        } catch (Throwable t) {
            MenuLab.log(this, "front", "variant " + variant + " failed: " + t);
        }
    }

    // ---------------- tests ----------------
    private void runTest(final String test, String pkgIn, final int sec, final int variant) {
        final String pkg = (pkgIn != null && pkgIn.length() > 0) ? pkgIn : (lastApp.length() > 0 ? lastApp : MenuLab.get(this, "last_app", ""));
        String name = test == null ? "" : test;
        MenuLab.log(this, "test", "TEST '" + name + "' on " + (pkg.length() == 0 ? "(no app known)" : pkg) + ", starts in " + sec + " s, variant " + variant);
        long wait = Math.max(0, sec) * 1000L;
        if ("front".equals(name)) {
            handler.postDelayed(new Runnable() {
                public void run() {
                    bringFront(variant, "front test");
                }
            }, wait);
        } else if ("resume".equals(name)) {
            handler.postDelayed(new Runnable() {
                public void run() {
                    doResume(pkg);
                }
            }, wait);
        } else if ("quit".equals(name)) {
            handler.postDelayed(new Runnable() {
                public void run() {
                    doQuit(pkg);
                }
            }, wait);
        } else if ("restart".equals(name)) {
            handler.postDelayed(new Runnable() {
                public void run() {
                    doQuit(pkg);
                    handler.postDelayed(new Runnable() {
                        public void run() {
                            doResume(pkg);
                        }
                    }, 3000L);
                }
            }, wait);
        } else if ("overlay".equals(name)) {
            handler.postDelayed(new Runnable() {
                public void run() {
                    main.post(new Runnable() {
                        public void run() {
                            overlayTest();
                        }
                    });
                }
            }, wait);
        } else if ("cycle".equals(name)) {
            // front -> resume -> front -> quit -> restart -> front: the whole menu lifecycle, hands-free
            long t = wait;
            step(t, "front", pkg, variant);
            t += 6000L;
            step(t, "resume", pkg, variant);
            t += 10000L;
            step(t, "front", pkg, variant);
            t += 6000L;
            step(t, "quit", pkg, variant);
            t += 5000L;
            step(t, "resume", pkg, variant);
            t += 12000L;
            step(t, "front", pkg, variant);
            handler.postDelayed(new Runnable() {
                public void run() {
                    MenuLab.log(MenuLabService.this, "test", "CYCLE finished");
                }
            }, t + 9000L);
        } else {
            MenuLab.log(this, "test", "unknown test '" + name + "'");
        }
    }

    private void step(long delay, final String what, final String pkg, final int variant) {
        handler.postDelayed(new Runnable() {
            public void run() {
                MenuLab.log(MenuLabService.this, "test", "cycle step: " + what);
                if ("front".equals(what)) {
                    bringFront(variant, "cycle");
                } else if ("resume".equals(what)) {
                    doResume(pkg);
                } else if ("quit".equals(what)) {
                    doQuit(pkg);
                }
            }
        }, delay);
    }

    private void doResume(String pkg) {
        if (pkg.length() == 0) {
            MenuLab.log(this, "test", "resume: no app known to resume");
            return;
        }
        int before = AppLaunch.pidOf(pkg);
        watchFor(pkg, "resume " + pkg, 10000L);
        boolean sent = AppLaunch.launch(this, pkg);
        MenuLab.log(this, "test", "resume: launch intent for " + pkg + (sent ? " sent" : " NOT sent (no launch intent)") + "; before: " + AppLaunch.pidText(before));
        final String p = pkg;
        final int b = before;
        handler.postDelayed(new Runnable() {
            public void run() {
                int now = AppLaunch.pidOf(p);
                MenuLab.log(MenuLabService.this, "test", "resume: 5 s later " + AppLaunch.pidText(now) + (b > 0 && now > 0 ? (b == now ? " = same process kept (state may be kept)" : " = a NEW process (the app restarted)") : ""));
            }
        }, 5000L);
    }

    private void doQuit(final String pkg) {
        if (pkg.length() == 0) {
            MenuLab.log(this, "test", "quit: no app known to quit");
            return;
        }
        final int before = AppLaunch.pidOf(pkg);
        boolean wasFront = pkg.equals(current);
        MenuLab.log(this, "test", "quit: " + pkg + " " + AppLaunch.pidText(before) + (wasFront ? " (it IS in front: killBackgroundProcesses will not touch it)" : " (in back)"));
        String r = AppLaunch.quit(this, pkg);
        MenuLab.log(this, "test", "quit: killBackgroundProcesses -> " + r);
        for (int k = 1; k <= 2; k++) {
            final long at = k == 1 ? 1500L : 5000L;
            handler.postDelayed(new Runnable() {
                public void run() {
                    int now = AppLaunch.pidOf(pkg);
                    MenuLab.log(MenuLabService.this, "test", "quit: " + (at / 1000.0) + " s later " + AppLaunch.pidText(now)
                            + (before > 0 ? (now == -1 ? " = the app is GONE" : (now == before ? " = still running" : "")) : ""));
                }
            }, at);
        }
    }

    private WindowManager overlayWm;
    private TextView overlayView;

    private void overlayTest() {
        try {
            if (Settings.canDrawOverlays(this)) {
                overlayWm = (WindowManager) getSystemService(Context.WINDOW_SERVICE);
                TextView t = new TextView(this);
                t.setText("Horizon Classic overlay test");
                t.setTextSize(40f);
                t.setTextColor(Color.WHITE);
                t.setBackgroundColor(0xCC1060C0);
                t.setPadding(40, 30, 40, 30);
                WindowManager.LayoutParams lp = new WindowManager.LayoutParams(WindowManager.LayoutParams.WRAP_CONTENT, WindowManager.LayoutParams.WRAP_CONTENT,
                        WindowManager.LayoutParams.TYPE_PHONE,
                        WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE | WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE, PixelFormat.TRANSLUCENT);
                lp.gravity = Gravity.CENTER;
                overlayWm.addView(t, lp);
                overlayView = t;
                MenuLab.log(this, "overlay", "overlay window added (type PHONE). If you see a blue box now, tell the Lab page 'I saw it'. In front: " + current);
                main.postDelayed(new Runnable() {
                    public void run() {
                        try {
                            if (overlayWm != null && overlayView != null) {
                                overlayWm.removeView(overlayView);
                            }
                        } catch (Throwable ignored) {
                        }
                        overlayView = null;
                        MenuLab.log(MenuLabService.this, "overlay", "overlay window removed");
                    }
                }, 8000L);
            } else {
                MenuLab.log(this, "overlay", "no permission to draw over other apps. To allow it, run on a PC: adb shell appops set " + getPackageName() + " SYSTEM_ALERT_WINDOW allow");
            }
        } catch (Throwable t) {
            MenuLab.log(this, "overlay", "overlay failed: " + t);
        }
    }
}
