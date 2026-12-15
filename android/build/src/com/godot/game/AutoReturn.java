package com.godot.game;

import android.app.AppOpsManager;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.os.Process;
import android.util.Log;

import java.io.File;
import java.io.FileInputStream;
import java.text.SimpleDateFormat;
import java.util.Arrays;
import java.util.Date;
import java.util.HashSet;
import java.util.Locale;
import java.util.Set;

/**
 * Stage YX.3: shared pieces for "start OldUI-Go when the headset starts" and "come back to OldUI-Go when an app I launched ends".
 * Options live in this app's own SharedPreferences (the boot receiver must read them before Godot has started, so it cannot
 * use Godot's settings.cfg). The GDScript side writes them through AppManagerPlugin.setAutoOptions().
 * Nothing here needs root; the one special permission is Usage access (see usageAccess()).
 */
final class AutoReturn {
    private static final String TAG = "AutoReturn";
    static final String PREFS = "oldui_auto";

    /** the stock Oculus home / shell: where the Go puts you when an app ends */
    static final Set<String> HOME = new HashSet<String>(Arrays.asList(
            "com.oculus.vrshell", "com.oculus.vrshell.home", "com.oculus.home"));
    /** dialogs and system surfaces that appear on top of an app without meaning the app ended */
    static final Set<String> NEUTRAL = new HashSet<String>(Arrays.asList(
            "android", "com.android.systemui", "com.android.packageinstaller", "com.google.android.packageinstaller",
            "com.android.settings", "com.oculus.systemutilities"));

    private AutoReturn() {
    }

    static SharedPreferences prefs(Context c) {
        return c.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
    }

    static boolean startupOn(Context c) {
        return prefs(c).getBoolean("startup", true);
    }

    static boolean returnOn(Context c) {
        return prefs(c).getBoolean("return", true);
    }

    static int delaySec(Context c) {
        return Math.max(2, Math.min(60, prefs(c).getInt("delay", 5)));
    }

    static void setOptions(Context c, boolean startup, boolean ret, int delay) {
        prefs(c).edit().putBoolean("startup", startup).putBoolean("return", ret).putInt("delay", delay).apply();
    }

    /** Usage access is a special permission: Settings > Usage access, or `appops set <package> GET_USAGE_STATS allow` over adb. */
    static boolean usageAccess(Context c) {
        try {
            AppOpsManager ops = (AppOpsManager) c.getSystemService(Context.APP_OPS_SERVICE);
            if (ops == null) {
                return false;
            }
            return ops.checkOpNoThrow("android:get_usage_stats", Process.myUid(), c.getPackageName()) == AppOpsManager.MODE_ALLOWED;
        } catch (Throwable t) {
            Log.w(TAG, "usageAccess check failed", t);
            return false;
        }
    }

    // ---------- a short log the Settings page can show (what the headset really did) ----------
    private static final int LOG_MAX = 80;

    static synchronized void log(Context c, String msg) {
        Log.i(TAG, msg);
        try {
            SharedPreferences p = prefs(c);
            String stamp = new SimpleDateFormat("MM-dd HH:mm:ss", Locale.US).format(new Date());
            String all = p.getString("log", "") + stamp + "  " + msg.replace('\n', ' ') + "\n";
            String[] lines = all.split("\n");
            if (lines.length > LOG_MAX) {
                StringBuilder sb = new StringBuilder();
                for (int i = lines.length - LOG_MAX; i < lines.length; i++) {
                    sb.append(lines[i]).append('\n');
                }
                all = sb.toString();
            }
            p.edit().putString("log", all).apply();
        } catch (Throwable t) {
            Log.w(TAG, "log failed", t);
        }
    }

    static String readLog(Context c) {
        return prefs(c).getString("log", "");
    }

    static void clearLog(Context c) {
        prefs(c).edit().remove("log").apply();
    }

    // ---------- is the app's process still there? (best effort: Android 7 lets apps read /proc, newer Android does not) ----------
    /**
     * Looks at /proc/<pid>/cmdline for a process named pkg or pkg:something. Returns PROC_ALIVE / PROC_DEAD, or PROC_UNKNOWN when the
     * folder can't be read well enough to tell (fewer than 3 other processes are readable).
     */
    static int procState(File procDir, String pkg, String selfPkg) {
        File[] kids = procDir.listFiles();
        if (kids == null) {
            return ReturnPolicy.PROC_UNKNOWN;
        }
        int readable = 0;
        for (File k : kids) {
            String n = k.getName();
            if (n.length() == 0 || n.length() > 9 || !Character.isDigit(n.charAt(0))) {
                continue;
            }
            String cmd = readCmdline(new File(k, "cmdline"));
            if (cmd == null || cmd.length() == 0) {
                continue;
            }
            if (cmd.equals(pkg) || cmd.startsWith(pkg + ":")) {
                return ReturnPolicy.PROC_ALIVE;
            }
            if (!cmd.equals(selfPkg) && !cmd.startsWith(selfPkg + ":")) {
                readable++;
            }
        }
        return readable >= 3 ? ReturnPolicy.PROC_DEAD : ReturnPolicy.PROC_UNKNOWN;
    }

    private static String readCmdline(File f) {
        FileInputStream in = null;
        try {
            in = new FileInputStream(f);
            byte[] b = new byte[256];
            int n = in.read(b);
            if (n <= 0) {
                return "";
            }
            int end = 0;
            while (end < n && b[end] != 0) {
                end++;
            }
            return new String(b, 0, end, "UTF-8");
        } catch (Throwable t) {
            return null;
        } finally {
            try {
                if (in != null) {
                    in.close();
                }
            } catch (Throwable ignored) {
            }
        }
    }

    /** the intent that puts OldUI-Go in front (GodotApp is singleTask, so the running copy is reused) */
    static Intent frontIntent(Context c) {
        Intent i = c.getPackageManager().getLaunchIntentForPackage(c.getPackageName());
        if (i == null) {
            i = new Intent(c, GodotApp.class);
            i.setAction(Intent.ACTION_MAIN);
            i.addCategory(Intent.CATEGORY_LAUNCHER);
        }
        i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_REORDER_TO_FRONT);
        return i;
    }

    /** called by AppManagerPlugin.launchApp after the app's intent was sent */
    static void onLaunched(Context c, String pkg) {
        try {
            if (!returnOn(c)) {
                return;
            }
            if (!usageAccess(c)) {
                log(c, "auto-return is on but Usage access is not granted: not watching " + pkg);
                return;
            }
            Intent s = new Intent(c, ReturnWatchService.class);
            s.setAction(ReturnWatchService.ACTION_WATCH);
            s.putExtra("pkg", pkg);
            c.startService(s);
        } catch (Throwable t) {
            Log.w(TAG, "could not start the return watcher", t);
        }
    }
}
