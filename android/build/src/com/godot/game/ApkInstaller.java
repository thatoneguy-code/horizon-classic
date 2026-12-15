package com.godot.game;

import android.app.Activity;
import android.app.PendingIntent;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.content.pm.PackageInfo;
import android.content.pm.PackageInstaller;
import android.content.pm.PackageManager;
import android.content.pm.Signature;
import android.os.Build;
import android.os.Environment;
import android.os.StatFs;
import android.provider.Settings;
import android.util.Log;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.File;
import java.io.FileInputStream;
import java.io.OutputStream;
import java.util.Enumeration;
import java.util.HashSet;
import java.util.Set;
import java.util.zip.ZipEntry;
import java.util.zip.ZipFile;

/**
 * Stage YX: finds out WHY an APK would not install, and installs through Android's PackageInstaller session so the
 * real failure text comes back (the plain "App not installed" screen of the old ACTION_VIEW route says nothing).
 * Nothing is installed silently: the system still shows its own confirmation screen and the person must accept it.
 * Both jobs run on a worker thread; the plugin only starts them and polls the result.
 */
public class ApkInstaller {
    private static final String TAG = "ApkInstaller";
    public static final String ACTION = "aaa.oculusgodotlauncher.app.APK_INSTALL_RESULT";

    private static volatile String preflightJson = "";      // "" while the check is running or never started
    private static volatile boolean preflightRunning = false;

    private static volatile String state = "idle";         // idle, copying, confirm, success, failed
    private static volatile String message = "";
    private static volatile String detail = "";
    private static volatile int statusCode = 0;
    private static volatile long copied = 0;
    private static volatile long total = 0;
    private static BroadcastReceiver receiver = null;

    private static void add(JSONArray list, String code, boolean blocking, String text) {
        try {
            JSONObject p = new JSONObject();
            p.put("code", code);
            p.put("blocking", blocking);
            p.put("text", text);
            list.put(p);
        } catch (Exception e) {
            Log.e(TAG, "add problem failed", e);
        }
    }

    // ------------------------------------------------------------------ pre-flight check

    public static String startPreflight(final Activity act, final String path) {
        if (preflightRunning) {
            return "running";
        }
        preflightRunning = true;
        preflightJson = "";
        new Thread(new Runnable() {
            @Override
            public void run() {
                String r;
                try {
                    r = preflight(act, path);
                } catch (Throwable t) {
                    Log.e(TAG, "preflight crashed", t);
                    r = "{\"problems\":[{\"code\":\"error\",\"blocking\":false,\"text\":\"The pre-check could not run (" + String.valueOf(t.getClass().getSimpleName()) + "). Android will still try.\"}]}";
                }
                preflightJson = r;
                preflightRunning = false;
            }
        }, "ApkPreflight").start();
        return "started";
    }

    public static String preflightResult() {
        return preflightJson;
    }

    private static String preflight(Activity act, String path) throws Exception {
        JSONObject o = new JSONObject();
        JSONArray problems = new JSONArray();
        o.put("problems", problems);
        File f = new File(path);
        if (!f.isFile()) {
            add(problems, "missing", true, "The file is gone. Download it again.");
            return o.toString();
        }
        long len = f.length();
        o.put("size", len);
        PackageManager pm = act.getPackageManager();
        PackageInfo ap = pm.getPackageArchiveInfo(path, PackageManager.GET_SIGNATURES);
        if (ap == null) {
            PackageInfo bare = pm.getPackageArchiveInfo(path, 0);
            if (bare == null) {
                add(problems, "not_apk", true, "Android can't read this file as an app package. It may be damaged, cut short, or built for a newer Android.");
                return o.toString();
            }
            ap = bare;
            add(problems, "bad_signature", true, "Android read the app but could not verify its signature, so it will refuse to install it.");
        }
        o.put("package", ap.packageName);
        o.put("versionCode", ap.versionCode);
        o.put("versionName", ap.versionName == null ? "" : ap.versionName);
        int minSdk = ap.applicationInfo != null ? ap.applicationInfo.minSdkVersion : 0;
        o.put("minSdk", minSdk);
        o.put("deviceSdk", Build.VERSION.SDK_INT);
        if (minSdk > Build.VERSION.SDK_INT) {
            add(problems, "too_new", true, "It needs Android API " + minSdk + " or newer and this headset has API " + Build.VERSION.SDK_INT + ".");
        }

        // is another copy already installed, and was it signed by the same key?
        PackageInfo old = null;
        try {
            old = pm.getPackageInfo(ap.packageName, PackageManager.GET_SIGNATURES);
        } catch (PackageManager.NameNotFoundException nf) {
            old = null;
        }
        o.put("installed", old != null);
        if (old != null) {
            o.put("installedVersionCode", old.versionCode);
            if (old.versionCode > ap.versionCode) {
                add(problems, "downgrade", true, "A newer version (" + old.versionCode + ") is already installed; this file is version " + ap.versionCode + ". Android doesn't allow going back.");
            }
            Set<Signature> a = new HashSet<Signature>();
            Set<Signature> b = new HashSet<Signature>();
            if (ap.signatures != null) {
                for (Signature s : ap.signatures) {
                    a.add(s);
                }
            }
            if (old.signatures != null) {
                for (Signature s : old.signatures) {
                    b.add(s);
                }
            }
            if (!a.isEmpty() && !b.isEmpty() && !a.equals(b)) {
                add(problems, "signature", true, "A copy of this app is already installed, signed with a different key (for example the store version). Android only updates an app with the same key, so the installed copy has to be uninstalled first. Its saved data would be lost.");
            }
        }

        // native libraries must match a CPU this headset runs
        Set<String> abis = new HashSet<String>();
        long libBytes = 0;
        String[] device = Build.SUPPORTED_ABIS;
        ZipFile zf = new ZipFile(f);
        try {
            Enumeration<? extends ZipEntry> en = zf.entries();
            while (en.hasMoreElements()) {
                ZipEntry e = en.nextElement();
                String n = e.getName();
                if (n.startsWith("lib/") && n.endsWith(".so")) {
                    int s2 = n.indexOf('/', 4);
                    if (s2 > 4) {
                        String abi = n.substring(4, s2);
                        abis.add(abi);
                        libBytes += Math.max(e.getSize(), 0);
                    }
                }
            }
        } finally {
            zf.close();
        }
        JSONArray ja = new JSONArray();
        for (String s : abis) {
            ja.put(s);
        }
        o.put("abis", ja);
        JSONArray jd = new JSONArray();
        StringBuilder dev = new StringBuilder();
        for (String s : device) {
            jd.put(s);
            dev.append(dev.length() > 0 ? ", " : "").append(s);
        }
        o.put("deviceAbis", jd);
        if (!abis.isEmpty()) {
            boolean ok = false;
            for (String s : device) {
                if (abis.contains(s)) {
                    ok = true;
                }
            }
            if (!ok) {
                add(problems, "abi", true, "The app only has code for " + abis.toString() + " but this headset runs " + dev + ".");
            }
        }

        // room for the package plus its unpacked libraries
        long need = len + libBytes + 64L * 1024L * 1024L;
        long free = new StatFs(Environment.getDataDirectory().getPath()).getAvailableBytes();
        o.put("freeBytes", free);
        o.put("needBytes", need);
        if (free < need) {
            add(problems, "storage", true, "Installing needs about " + (need / 1048576L) + " MB of free space and this headset has " + (free / 1048576L) + " MB. Free some space (Settings > Storage), then try again.");
        }

        int unknown = unknownSourcesState(act);
        o.put("unknownSources", unknown);
        if (unknown == 0) {
            add(problems, "unknown_sources", true, "Android is set to block installs from this app (\"Install unknown apps\" / \"Unknown sources\" is off).");
        }
        return o.toString();
    }

    /**
     * Whether Android lets this app install packages: 1 yes, 0 no, -1 can't tell (never treated as a block).
     * First choice: PackageManager.canRequestPackageInstalls(), asked on ANY Android version (the Go reports API 25 but its
     * installer shows the Android 8 style "Allow from this source" pop-up, so it may have the per-app switch). If that method
     * isn't there: the global "Unknown sources" switch (Settings.Global / Settings.Secure install_non_market_apps).
     */
    public static int unknownSourcesState(Activity act) {
        try {
            Object r = PackageManager.class.getMethod("canRequestPackageInstalls").invoke(act.getPackageManager());
            return Boolean.TRUE.equals(r) ? 1 : 0;
        } catch (NoSuchMethodException nm) {
            // older Android: use the global switch below
        } catch (Throwable t) {
            Log.w(TAG, "canRequestPackageInstalls failed: " + t);
        }
        try {
            int g = Settings.Global.getInt(act.getContentResolver(), "install_non_market_apps", -1);
            int s = Settings.Secure.getInt(act.getContentResolver(), "install_non_market_apps", -1);
            if (g == 1 || s == 1) {
                return 1;
            }
            if (g == 0 || s == 0) {
                return 0;
            }
        } catch (Throwable t) {
            Log.w(TAG, "unknown sources check failed: " + t);
        }
        return -1;
    }

    private static boolean resolves(Activity act, Intent i) {
        try {
            return act.getPackageManager().resolveActivity(i, 0) != null;
        } catch (Throwable t) {
            return false;
        }
    }

    private static Intent perAppIntent(Activity act) {
        return new Intent("android.settings.MANAGE_UNKNOWN_APP_SOURCES", android.net.Uri.parse("package:" + act.getPackageName()));
    }

    /** JSON for the diagnostics: what Android says about installing, and which settings pages this headset can open. */
    public static String installPermissionInfo(Activity act) {
        JSONObject o = new JSONObject();
        try {
            o.put("sdk", Build.VERSION.SDK_INT);
            o.put("state", unknownSourcesState(act));
            boolean hasMethod = true;
            try {
                PackageManager.class.getMethod("canRequestPackageInstalls");
            } catch (NoSuchMethodException nm) {
                hasMethod = false;
            }
            o.put("hasPerAppCheck", hasMethod);
            o.put("global", Settings.Global.getInt(act.getContentResolver(), "install_non_market_apps", -1));
            o.put("secure", Settings.Secure.getInt(act.getContentResolver(), "install_non_market_apps", -1));
            o.put("perAppPage", resolves(act, perAppIntent(act)));
            o.put("securityPage", resolves(act, new Intent(Settings.ACTION_SECURITY_SETTINGS)));
            o.put("appInfoPage", resolves(act, new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, android.net.Uri.fromParts("package", act.getPackageName(), null))));
        } catch (Throwable t) {
            try {
                o.put("error", String.valueOf(t));
            } catch (Exception ignored) {
            }
        }
        return o.toString();
    }

    /**
     * Opens the Android screen where this app is allowed to install apps, as a normal screen (not a pop-up).
     * Tries, in order: the per-app "Install unknown apps" page (the page the blocked pop-up's Settings button goes to),
     * the Security page, this app's App info page, the main Settings. Returns which one opened:
     * per_app, security, app_info, settings or failed.
     */
    public static String openInstallPermissionSettings(Activity act) {
        Intent[] tries = new Intent[] {
            perAppIntent(act),
            new Intent(Settings.ACTION_SECURITY_SETTINGS),
            new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, android.net.Uri.fromParts("package", act.getPackageName(), null)),
            new Intent(Settings.ACTION_SETTINGS)
        };
        String[] names = new String[] {"per_app", "security", "app_info", "settings"};
        for (int k = 0; k < tries.length; k++) {
            try {
                if (!resolves(act, tries[k])) {
                    continue;
                }
                tries[k].addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
                act.startActivity(tries[k]);
                Log.i(TAG, "install permission page opened: " + names[k]);
                return names[k];
            } catch (Throwable t) {
                Log.w(TAG, "install permission page " + names[k] + " failed: " + t);
            }
        }
        return "failed";
    }

    // ------------------------------------------------------------------ install through a PackageInstaller session

    public static String installStatus() {
        try {
            JSONObject o = new JSONObject();
            o.put("state", state);
            o.put("code", statusCode);
            o.put("message", message);
            o.put("detail", detail);
            o.put("copied", copied);
            o.put("total", total);
            return o.toString();
        } catch (Exception e) {
            return "{\"state\":\"idle\"}";
        }
    }

    private static String describe(int status) {
        switch (status) {
            case PackageInstaller.STATUS_FAILURE_BLOCKED:
                return "Android blocked the install (the headset or a policy doesn't allow it).";
            case PackageInstaller.STATUS_FAILURE_ABORTED:
                return "The install was cancelled.";
            case PackageInstaller.STATUS_FAILURE_INVALID:
                return "Android says the package is invalid or damaged.";
            case PackageInstaller.STATUS_FAILURE_CONFLICT:
                return "It conflicts with an app that is already installed (usually a different signing key, or a package that can't be replaced).";
            case PackageInstaller.STATUS_FAILURE_STORAGE:
                return "There isn't enough free storage to install it.";
            case PackageInstaller.STATUS_FAILURE_INCOMPATIBLE:
                return "It isn't compatible with this headset (Android version or CPU).";
            default:
                return "Android couldn't install it.";
        }
    }

    private static synchronized void dropReceiver(Context ctx) {
        if (receiver != null) {
            try {
                ctx.unregisterReceiver(receiver);
            } catch (Exception e) {
                Log.w(TAG, "unregister failed", e);
            }
            receiver = null;
        }
    }

    public static String startInstall(final Activity act, final String path) {
        if (path == null || !(path.startsWith("/sdcard/") || path.startsWith("/storage/")) || path.contains("..")
                || !path.toLowerCase().endsWith(".apk")) {
            return "bad_path";
        }
        final File f = new File(path);
        if (!f.isFile()) {
            return "missing";
        }
        if ("copying".equals(state)) {
            return "busy";
        }
        state = "copying";
        message = "Handing the file to Android...";
        detail = "";
        statusCode = 0;
        copied = 0;
        total = f.length();
        dropReceiver(act);
        receiver = new BroadcastReceiver() {
            @Override
            public void onReceive(Context ctx, Intent intent) {
                int st = intent.getIntExtra(PackageInstaller.EXTRA_STATUS, PackageInstaller.STATUS_FAILURE);
                String msg = intent.getStringExtra(PackageInstaller.EXTRA_STATUS_MESSAGE);
                statusCode = st;
                detail = msg == null ? "" : msg;
                if (st == PackageInstaller.STATUS_PENDING_USER_ACTION) {
                    Intent confirm = (Intent) intent.getParcelableExtra(Intent.EXTRA_INTENT);
                    if (confirm != null) {
                        confirm.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
                        state = "confirm";
                        message = "Android's install screen is open. Confirm there.";
                        try {
                            ctx.startActivity(confirm);
                        } catch (Exception e) {
                            state = "failed";
                            message = "Android's install screen couldn't be opened.";
                            detail = String.valueOf(e);
                            dropReceiver(ctx);
                        }
                    }
                    return;
                }
                if (st == PackageInstaller.STATUS_SUCCESS) {
                    state = "success";
                    message = "Installed.";
                } else {
                    state = "failed";
                    message = describe(st);
                }
                dropReceiver(ctx);
            }
        };
        act.registerReceiver(receiver, new IntentFilter(ACTION));
        new Thread(new Runnable() {
            @Override
            public void run() {
                PackageInstaller.Session session = null;
                try {
                    PackageInstaller pi = act.getPackageManager().getPackageInstaller();
                    PackageInstaller.SessionParams params = new PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL);
                    params.setSize(f.length());
                    int id = pi.createSession(params);
                    session = pi.openSession(id);
                    OutputStream out = session.openWrite("base.apk", 0, f.length());
                    FileInputStream in = new FileInputStream(f);
                    try {
                        byte[] buf = new byte[1 << 20];
                        int n;
                        while ((n = in.read(buf)) > 0) {
                            out.write(buf, 0, n);
                            copied += n;
                        }
                        session.fsync(out);
                    } finally {
                        in.close();
                        out.close();
                    }
                    Intent cb = new Intent(ACTION);
                    cb.setPackage(act.getPackageName());
                    PendingIntent pend = PendingIntent.getBroadcast(act, id, cb, PendingIntent.FLAG_UPDATE_CURRENT);
                    message = "Waiting for Android...";
                    session.commit(pend.getIntentSender());
                    session.close();
                    session = null;
                } catch (Throwable t) {
                    Log.e(TAG, "install session failed", t);
                    state = "failed";
                    message = "Android's installer refused the file before it could start.";
                    detail = String.valueOf(t.getMessage());
                    if (session != null) {
                        try {
                            session.abandon();
                        } catch (Exception e) {
                            Log.w(TAG, "abandon failed", e);
                        }
                    }
                    dropReceiver(act);
                }
            }
        }, "ApkInstallSession").start();
        return "started";
    }
}
