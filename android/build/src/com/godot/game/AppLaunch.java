package com.godot.game;

import android.app.ActivityManager;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.content.pm.ResolveInfo;
import android.util.Log;

import java.io.File;
import java.io.FileInputStream;
import java.util.List;

/** Stage YZ.5: the parts of "start an app", "end an app" and "is it still there" that the launcher, the return watcher and the menu share. */
final class AppLaunch {
    private static final String TAG = "AppLaunch";

    private AppLaunch() {
    }

    /** The intent OldUI-Go uses to open a package: VR category first, then the normal launcher intent, then the INFO category. */
    static Intent launchIntent(PackageManager pm, String packageName) {
        Intent intent = null;
        Intent vrIntent = new Intent(Intent.ACTION_MAIN);
        vrIntent.addCategory("com.oculus.intent.category.VR");
        vrIntent.setPackage(packageName);
        List<ResolveInfo> vrActivities = pm.queryIntentActivities(vrIntent, 0);
        if (vrActivities != null && !vrActivities.isEmpty()) {
            intent = new Intent(Intent.ACTION_MAIN);
            intent.setClassName(packageName, vrActivities.get(0).activityInfo.name);
            intent.addCategory("com.oculus.intent.category.VR");
        }
        if (intent == null) {
            intent = pm.getLaunchIntentForPackage(packageName);
        }
        if (intent == null) {
            Intent infoIntent = new Intent(Intent.ACTION_MAIN);
            infoIntent.addCategory(Intent.CATEGORY_INFO);
            infoIntent.setPackage(packageName);
            List<ResolveInfo> infoActivities = pm.queryIntentActivities(infoIntent, 0);
            if (infoActivities != null && !infoActivities.isEmpty()) {
                intent = new Intent(Intent.ACTION_MAIN);
                intent.setClassName(packageName, infoActivities.get(0).activityInfo.name);
                intent.addCategory(Intent.CATEGORY_INFO);
            }
        }
        if (intent != null) {
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
        }
        return intent;
    }

    /** Starts the app (or brings its task back to the front when it is already running). true when an intent was sent. */
    static boolean launch(Context c, String pkg) {
        try {
            Intent i = launchIntent(c.getPackageManager(), pkg);
            if (i == null) {
                return false;
            }
            c.startActivity(i);
            return true;
        } catch (Throwable t) {
            Log.w(TAG, "launch failed: " + pkg + " " + t);
            return false;
        }
    }

    /**
     * Asks Android to end the app's background processes (ActivityManager.killBackgroundProcesses, a normal permission). It only
     * touches processes that are NOT in front, so OldUI-Go has to be in front first. Returns "sent" or an error text.
     * Whether the app really went away is read back with pidOf().
     */
    static String quit(Context c, String pkg) {
        try {
            ActivityManager am = (ActivityManager) c.getSystemService(Context.ACTIVITY_SERVICE);
            if (am == null) {
                return "no ActivityManager";
            }
            am.killBackgroundProcesses(pkg);
            return "sent";
        } catch (Throwable t) {
            return "failed: " + t;
        }
    }

    /** pid of a process named pkg or pkg:x from /proc, -1 when none, -2 when /proc can't be read well enough to tell. */
    static int pidOf(String pkg) {
        File[] kids = new File("/proc").listFiles();
        if (kids == null) {
            return -2;
        }
        int readable = 0;
        for (File k : kids) {
            String n = k.getName();
            if (n.length() == 0 || n.length() > 9 || !Character.isDigit(n.charAt(0))) {
                continue;
            }
            String cmd = cmdline(new File(k, "cmdline"));
            if (cmd == null || cmd.length() == 0) {
                continue;
            }
            readable++;
            if (cmd.equals(pkg) || cmd.startsWith(pkg + ":")) {
                try {
                    return Integer.parseInt(n);
                } catch (NumberFormatException e) {
                    return -2;
                }
            }
        }
        return readable >= 3 ? -1 : -2;
    }

    static String pidText(int pid) {
        return pid > 0 ? "pid " + pid : (pid == -1 ? "no process" : "can't tell");
    }

    private static String cmdline(File f) {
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
}
