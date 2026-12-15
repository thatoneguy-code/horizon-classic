package com.godot.game;

import android.app.Activity;
import android.app.ActivityManager;
import android.app.AlarmManager;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.content.pm.ApplicationInfo;
import android.content.pm.PackageInfo;
import android.content.pm.PackageManager;
import android.content.pm.ResolveInfo;
import android.graphics.Bitmap;
import android.graphics.Canvas;
import android.graphics.drawable.Drawable;
import android.net.ConnectivityManager;
import android.net.NetworkInfo;
import android.net.Uri;
import android.net.wifi.WifiInfo;
import android.net.wifi.WifiManager;
import android.os.BatteryManager;
import android.provider.Settings;
import android.util.Base64;
import android.util.Log;

import androidx.core.content.FileProvider;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;

import java.io.BufferedInputStream;
import java.io.ByteArrayOutputStream;
import java.io.DataInputStream;
import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.InetSocketAddress;
import java.net.Socket;
import java.net.URL;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.charset.Charset;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.HashSet;
import java.util.List;
import java.util.Set;
import java.util.TimeZone;
import java.util.regex.Pattern;
import org.json.JSONArray;
import org.json.JSONObject;

public class AppManagerPlugin extends GodotPlugin {
    private static final String TAG = "AppManagerPlugin";
    /** Matches export_presets.cfg package/unique_name — never list or uninstall ourselves. */
    private static final String LAUNCHER_PACKAGE = "aaa.oculusgodotlauncher.app";
    /** Older Godot exports that still used the template applicationId (same launcher leftover). */
    private static final String LEGACY_GODOT_PACKAGE = "com.godot.game";
    private static final Pattern SAFE_PACKAGE = Pattern.compile("^[A-Za-z0-9._]+$");
    /**
     * Never show in the app grid and never offer for uninstall.
     * Mix of Oculus system VR stubs + third-party helpers that are not real games/apps.
     */
    private static final Set<String> HIDDEN_PACKAGES = new HashSet<String>(Arrays.asList(
            "com.oculus.socialplatform",       // SocialPlatform
            "com.oculus.assistant",            // Oculus Assistant Service
            "com.oculus.mediaplayer",          // Oculus Media Plugin
            "com.oculus.systemutilities",      // Oculus System Utilities / Oculus VR entry
            "com.oculus.systemactivities",     // Oculus System Activities / Gear VR
            "com.oculus.home",                 // Oculus Home (MiniHome)
            "com.oculus.horizon",
            "com.oculus.systemdriver",
            "com.oculus.vrdesktop",
            "com.oculus.vrshell.desktop",
            "com.gyrojoe.oculustvlauncher.appstarter" // AppStarter (TV)
    ));
    private static final int ADB_TCP_PORT = 5555;
    private static final int A_CNXN = 0x4e584e43;
    private static final int A_OPEN = 0x4e45504f;
    private static final int A_OKAY = 0x59414b4f;
    private static final int A_CLSE = 0x45534c43;
    private static final int A_WRTE = 0x45545257;
    private Activity activity;
    private String cachedOwnLabel = null;

    public AppManagerPlugin(Godot godot) {
        super(godot);
        this.activity = getActivity();
    }

    @Override
    public String getPluginName() {
        return "AppManagerPlugin";
    }

    @Override
    public List<String> getPluginMethods() {
        return Arrays.asList(
            "getInstalledAppsJson", "getUninstallableAppsJson", "uninstallApp",
            "installApkFromPath", "deleteStoragePath",
            "launchApp", "launchSystemSettings",
            "launchBrowser", "launchControllerPairing",
            "isFirefoxRealityInstalled", "downloadAndInstallApk",
            "launchWifiSettings", "launchDateTimeSettings", "launchBluetoothSettings",
            "launchDisplaySettings", "launchStorageSettings", "launchDeviceInfoSettings",
            "launchSoundSettings", "launchAccessibilitySettings",
            "getWifiStatus", "getBatteryStatus", "bringLauncherToFront",
            "getTimeInfo", "setTimezone", "syncNetworkTime",
            "launchAppInfo", "uninstallViaSystem", "openFileWithSystem",
            "installViaSystem", "getApkInfo", "getDeviceSdk",
            "preflightApk", "preflightResult", "installApkSession", "installStatus",
            "dlStart", "dlStatus", "dlCancel", "dlPartial", "probeStart", "probeResult",
            "getAppDetailsJson", "getAppPermissionsJson", "setAppPermission",
            "setAutoOptions", "getAutoStatus", "openUsageAccessSettings", "grantUsageAccess",
            "getReturnLog", "clearReturnLog", "testReturn",
            "canInstallUnknownApps", "openInstallPermissionSettings", "allowUnknownSources", "installPermissionInfo",
            "menuLabStart", "menuLabStop", "menuLabStatus", "menuLabLog", "menuLabClear", "menuLabNote", "menuLabSet", "menuLabGet",
            "menuLabTest", "menuLabPending", "menuLabClearPending", "menuLabBridgeProbe", "menuLabBridgeStop",
            "menuQuit", "menuResume", "menuRestart", "pluginMethods", "recentUsageJson",
            "recStart", "recFrame", "recStop", "recActive", "scanMedia", "wifiIp",
            "micPermission", "micAsk", "micStart", "micStatus", "micStop",
            "voiceStatus", "voiceDownload", "voiceStart", "voiceStop", "voicePartial", "voiceTake", "voiceDeleteModel", "voiceSetLang"
        );
    }

    @Override
    public Set<SignalInfo> getPluginSignals() {
        Set<SignalInfo> signals = new HashSet<>();
        signals.add(new SignalInfo("apk_download_progress", Integer.class));
        signals.add(new SignalInfo("apk_download_complete", String.class));
        signals.add(new SignalInfo("apk_download_error", String.class));
        return signals;
    }

    public String getInstalledAppsJson() {
        JSONArray appsArray = new JSONArray();
        try {
            PackageManager pm = activity.getPackageManager();
            List<ApplicationInfo> installedApps = pm.getInstalledApplications(PackageManager.GET_META_DATA);
            Log.d(TAG, "Scanning " + installedApps.size() + " installed applications");

            for (ApplicationInfo app : installedApps) {
                try {
                    String packageName = app.packageName;
                    if (packageName == null || shouldSkipPackage(packageName)) {
                        continue;
                    }

                    // Ensure metaData is populated (sometimes null on list entries)
                    if (app.metaData == null) {
                        try {
                            app = pm.getApplicationInfo(packageName, PackageManager.GET_META_DATA);
                        } catch (PackageManager.NameNotFoundException e) {
                            continue;
                        }
                    }

                    boolean isSystem = (app.flags & (ApplicationInfo.FLAG_UPDATED_SYSTEM_APP | ApplicationInfo.FLAG_SYSTEM)) > 0;
                    boolean hasVrIntent = hasVrCategory(pm, packageName);
                    boolean isVrMeta = isVrByMetadata(app);

                    if (isSystem) {
                        // System apps: only keep clear VR apps (avoids OOM from hundreds of icons)
                        if (!hasVrIntent && !isVrMeta) {
                            continue;
                        }
                    } else {
                        boolean hasLauncher = pm.getLaunchIntentForPackage(packageName) != null;
                        boolean hasInfo = hasInfoCategory(pm, packageName);
                        if (!hasVrIntent && !isVrMeta && !hasLauncher && !hasInfo) {
                            continue;
                        }
                    }

                    CharSequence labelCs = pm.getApplicationLabel(app);
                    String appName = labelCs != null ? labelCs.toString() : packageName;
                    // Hide this launcher (current + legacy com.godot.game + same label)
                    if (shouldHideFromLauncher(packageName, appName)) {
                        continue;
                    }
                    String type = classifyAppType(pm, app, packageName, appName, hasVrIntent);

                    String base64Icon = "";
                    try {
                        Drawable iconDrawable = pm.getApplicationIcon(app);
                        if (iconDrawable != null) {
                            base64Icon = drawableToBase64(iconDrawable);
                        }
                    } catch (OutOfMemoryError oom) {
                        Log.e(TAG, "OOM encoding icon for " + packageName);
                        System.gc();
                        base64Icon = "";
                    } catch (Exception e) {
                        Log.e(TAG, "Error loading icon for " + packageName, e);
                    }

                    JSONObject appObj = new JSONObject();
                    appObj.put("name", appName);
                    appObj.put("package", packageName);
                    appObj.put("type", type);
                    appObj.put("icon", base64Icon);
                    // Real Android metadata for the launcher's system-app registry (stage R)
                    appObj.put("system", isSystem);
                    appObj.put("game", (app.flags & ApplicationInfo.FLAG_IS_GAME) != 0);
                    try {
                        PackageInfo pinfo = pm.getPackageInfo(packageName, 0);
                        appObj.put("version", pinfo.versionName == null ? "" : pinfo.versionName);
                    } catch (Exception ignored) {
                        appObj.put("version", "");
                    }
                    appsArray.put(appObj);
                } catch (OutOfMemoryError oom) {
                    Log.e(TAG, "OOM while listing apps — returning partial list (" + appsArray.length() + ")");
                    System.gc();
                    break;
                } catch (Exception e) {
                    Log.e(TAG, "Skipping package due to error", e);
                }
            }
            Log.d(TAG, "Returning " + appsArray.length() + " apps");
        } catch (Exception e) {
            Log.e(TAG, "Error listing apps", e);
        } catch (OutOfMemoryError oom) {
            Log.e(TAG, "Fatal OOM listing apps", oom);
        }
        return appsArray.toString();
    }

    private Activity act() {
        if (activity == null) {
            activity = getActivity();
        }
        return activity;
    }

    /** Currently running launcher — never launch or uninstall this package. */
    private boolean isSelfPackage(String packageName) {
        if (packageName == null || packageName.length() == 0) {
            return true;
        }
        if (packageName.equals(LAUNCHER_PACKAGE)) {
            return true;
        }
        Activity a = act();
        return a != null && packageName.equals(a.getPackageName());
    }

    private String getOwnLabel() {
        if (cachedOwnLabel != null) {
            return cachedOwnLabel;
        }
        cachedOwnLabel = "";
        try {
            Activity a = act();
            if (a != null) {
                CharSequence cs = a.getPackageManager().getApplicationLabel(a.getApplicationInfo());
                if (cs != null) {
                    cachedOwnLabel = cs.toString();
                }
            }
        } catch (Exception e) {
            Log.w(TAG, "getOwnLabel failed", e);
        }
        return cachedOwnLabel;
    }

    /** Hide from the launch grid (self, legacy Godot package id, blocklist, or same display name). */
    private boolean shouldHideFromLauncher(String packageName, String appName) {
        if (isSelfPackage(packageName)) {
            return true;
        }
        if (packageName != null && HIDDEN_PACKAGES.contains(packageName)) {
            return true;
        }
        if (isHiddenByLabel(appName)) {
            return true;
        }
        String own = getOwnLabel();
        if (own.length() > 0 && appName != null && own.equals(appName)) {
            return true;
        }
        return false;
    }

    /** Label-based fallback when package ids differ across firmware builds. */
    private boolean isHiddenByLabel(String appName) {
        if (appName == null || appName.length() == 0) {
            return false;
        }
        String n = appName.trim().toLowerCase();
        if (n.equals("socialplatform") || n.equals("social platform") || n.equals("oculus social platform")) {
            return true;
        }
        if (n.contains("oculus assistant")) {
            return true;
        }
        if (n.contains("oculus media plugin") || n.equals("media plugin")) {
            return true;
        }
        if (n.equals("oculus vr") || n.equals("gear vr") || n.equals("oculus system utilities")
                || n.equals("oculus system activities")) {
            return true;
        }
        if (n.contains("appstarter")) {
            return true;
        }
        if (n.contains("quest app launcher")) {
            return true;
        }
        return false;
    }

    private boolean shouldSkipPackage(String packageName) {
        if (packageName == null) {
            return true;
        }
        if (HIDDEN_PACKAGES.contains(packageName)) {
            return true;
        }
        if (packageName.startsWith("com.android.")) {
            return true;
        }
        if (packageName.startsWith("com.oculus.system")) {
            return true;
        }
        if (packageName.startsWith("com.oculus.os.")) {
            return true;
        }
        // Core Oculus services / shells without a useful user-facing app entry
        if (packageName.equals("com.oculus.vrshell")
                || packageName.equals("com.oculus.vrshell.home")
                || packageName.equals("com.oculus.companion.server")
                || packageName.equals("com.oculus.os.vrlockscreen")
                || packageName.equals("com.oculus.xrstreamingclient")
                || packageName.equals("com.oculus.socialplatform")
                || packageName.equals("com.oculus.assistant")
                || packageName.equals("com.oculus.mediaplayer")
                || packageName.equals("com.oculus.horizon")
                || packageName.equals("com.oculus.home")) {
            return true;
        }
        return false;
    }

    private boolean hasVrCategory(PackageManager pm, String packageName) {
        try {
            Intent vrIntent = new Intent(Intent.ACTION_MAIN);
            vrIntent.addCategory("com.oculus.intent.category.VR");
            vrIntent.setPackage(packageName);
            List<ResolveInfo> activities = pm.queryIntentActivities(vrIntent, 0);
            return activities != null && !activities.isEmpty();
        } catch (Exception e) {
            Log.e(TAG, "Error querying VR intent for " + packageName, e);
            return false;
        }
    }

    private boolean hasInfoCategory(PackageManager pm, String packageName) {
        try {
            Intent infoIntent = new Intent(Intent.ACTION_MAIN);
            infoIntent.addCategory(Intent.CATEGORY_INFO);
            infoIntent.setPackage(packageName);
            List<ResolveInfo> activities = pm.queryIntentActivities(infoIntent, 0);
            return activities != null && !activities.isEmpty();
        } catch (Exception e) {
            Log.e(TAG, "Error querying INFO intent for " + packageName, e);
            return false;
        }
    }

    private boolean isVrByMetadata(ApplicationInfo app) {
        if (app.metaData == null) {
            return false;
        }
        String vrAppMode = app.metaData.getString("com.samsung.android.vr.application.mode");
        return vrAppMode != null && (vrAppMode.equals("vr_only") || vrAppMode.equals("vr_dual"));
    }

    private String classifyAppType(PackageManager pm, ApplicationInfo app, String packageName,
                                   String appName, boolean hasVrIntent) {
        boolean isVr = hasVrIntent || isVrByMetadata(app);
        if (!isVr) {
            return "APP";
        }

        // This launcher targets Oculus Go only. Many Go/compatible APKs declare
        // android.hardware.vr.headtracking (often optional) and were mislabeled QUEST.
        String lowerName = appName != null ? appName.toLowerCase() : "";
        if (packageName.contains("samsung") || packageName.contains("gearvr") || lowerName.contains("gear vr")) {
            return "GEAR";
        }
        return "GO";
    }

    /**
     * User-uninstallable packages for the Settings modal (small icons + APK size).
     * Includes legacy com.godot.game so it can be cleaned up; never includes ourselves.
     */
    public String getUninstallableAppsJson() {
        JSONArray appsArray = new JSONArray();
        try {
            Activity a = act();
            if (a == null) {
                return appsArray.toString();
            }
            PackageManager pm = a.getPackageManager();
            List<ApplicationInfo> installedApps = pm.getInstalledApplications(0);
            for (ApplicationInfo app : installedApps) {
                try {
                    String packageName = app.packageName;
                    if (isSelfPackage(packageName) || shouldSkipPackage(packageName)) {
                        continue;
                    }
                    boolean isSystem = (app.flags & (ApplicationInfo.FLAG_UPDATED_SYSTEM_APP | ApplicationInfo.FLAG_SYSTEM)) > 0;
                    if (isSystem) {
                        continue;
                    }
                    boolean hasLauncher = pm.getLaunchIntentForPackage(packageName) != null;
                    boolean hasInfo = hasInfoCategory(pm, packageName);
                    boolean hasVrIntent = hasVrCategory(pm, packageName);
                    if (!hasLauncher && !hasInfo && !hasVrIntent) {
                        continue;
                    }
                    CharSequence labelCs = pm.getApplicationLabel(app);
                    String appName = labelCs != null ? labelCs.toString() : packageName;
                    // Same blocklist as the grid — never offer these for uninstall
                    if (shouldHideFromLauncher(packageName, appName)) {
                        continue;
                    }

                    String base64Icon = "";
                    try {
                        Drawable iconDrawable = pm.getApplicationIcon(app);
                        if (iconDrawable != null) {
                            base64Icon = drawableToBase64(iconDrawable, 48);
                        }
                    } catch (OutOfMemoryError oom) {
                        System.gc();
                        base64Icon = "";
                    } catch (Exception e) {
                        Log.w(TAG, "Icon skip for " + packageName, e);
                    }

                    JSONObject appObj = new JSONObject();
                    appObj.put("name", appName);
                    appObj.put("package", packageName);
                    appObj.put("icon", base64Icon);
                    appObj.put("size_bytes", getApkSizeBytes(app));
                    appsArray.put(appObj);
                } catch (Exception e) {
                    Log.e(TAG, "Skipping uninstallable package", e);
                }
            }
            Log.d(TAG, "Uninstallable apps: " + appsArray.length());
        } catch (Exception e) {
            Log.e(TAG, "getUninstallableAppsJson failed", e);
        }
        return appsArray.toString();
    }

    private long getApkSizeBytes(ApplicationInfo app) {
        long total = 0;
        try {
            if (app.sourceDir != null) {
                File f = new File(app.sourceDir);
                if (f.exists()) {
                    total += f.length();
                }
            }
            if (app.publicSourceDir != null
                    && (app.sourceDir == null || !app.publicSourceDir.equals(app.sourceDir))) {
                File f = new File(app.publicSourceDir);
                if (f.exists()) {
                    total += f.length();
                }
            }
            if (app.splitSourceDirs != null) {
                for (String split : app.splitSourceDirs) {
                    if (split == null) {
                        continue;
                    }
                    File f = new File(split);
                    if (f.exists()) {
                        total += f.length();
                    }
                }
            }
        } catch (Exception e) {
            Log.w(TAG, "getApkSizeBytes failed", e);
        }
        return total;
    }

    /**
     * Silent uninstall via local rooted adbd (unlocked Go) — no 2D system dialog.
     * NOTE: this app process is NOT root; we talk to adbd which is root after `adb root`.
     * Returns: "ok", "self", "protected", "failed".
     */
    public String uninstallApp(final String packageName) {
        if (isSelfPackage(packageName)) {
            Log.w(TAG, "Refusing to uninstall self: " + packageName);
            return "self";
        }
        if (packageName == null || !SAFE_PACKAGE.matcher(packageName).matches()) {
            return "failed";
        }
        if (isProtectedPackage(packageName)) {
            Log.w(TAG, "Refusing to uninstall protected package: " + packageName);
            return "protected";
        }

        // Network must leave the main/GL thread (NetworkOnMainThreadException on API 25).
        final String[] result = new String[] {"failed"};
        Thread worker = new Thread(new Runnable() {
            @Override
            public void run() {
                try {
                    result[0] = uninstallAppWorker(packageName);
                } catch (Exception e) {
                    Log.e(TAG, "uninstall worker failed: " + packageName, e);
                    result[0] = "failed";
                }
            }
        }, "UninstallWorker");
        worker.start();
        try {
            worker.join(20000);
        } catch (InterruptedException e) {
            Log.w(TAG, "uninstall interrupted", e);
        }
        return result[0];
    }

    private String uninstallAppWorker(String packageName) {
        Activity a = act();
        if (a == null) {
            return "failed";
        }
        try {
            a.getPackageManager().getApplicationInfo(packageName, 0);
        } catch (PackageManager.NameNotFoundException e) {
            Log.e(TAG, "Package not found: " + packageName);
            return "failed";
        }

        // Prefer local adbd (engineering / unlocked Go with adb tcp + adb root).
        if (tryAdbTcpUninstall(packageName)) {
            Log.i(TAG, "Uninstalled via local adbd: " + packageName);
            return "ok";
        }
        if (tryShellUninstall(packageName)) {
            Log.i(TAG, "Uninstalled via shell: " + packageName);
            return "ok";
        }
        Log.e(TAG, "Silent uninstall failed for " + packageName
                + " — app is NOT root; need adbd on 127.0.0.1:5555 (adb tcpip 5555 / adb root)");
        return "failed";
    }

    /** Packages we never remove even with rooted adbd (brick / compositor risk). */
    private boolean isProtectedPackage(String packageName) {
        if (shouldSkipPackage(packageName)) {
            return true;
        }
        if (packageName.equals("com.android.packageinstaller")
                || packageName.equals("com.android.settings")
                || packageName.equals("com.oculus.updater")
                || packageName.equals("com.oculus.ocms")
                || packageName.equals("com.oculus.vrshell")
                || packageName.equals("com.oculus.systemdriver")
                || packageName.equals("com.oculus.systemactivities")) {
            return true;
        }
        return false;
    }

    /**
     * Silent APK install via rooted local adbd. Path must be under /sdcard or /storage.
     * Returns: "ok", "bad_path", "failed".
     */
    public String installApkFromPath(final String apkPath) {
        if (!isSafeStoragePath(apkPath) || !apkPath.toLowerCase().endsWith(".apk")) {
            Log.w(TAG, "installApkFromPath rejected path: " + apkPath);
            return "bad_path";
        }
        final String[] result = new String[] {"failed"};
        Thread worker = new Thread(new Runnable() {
            @Override
            public void run() {
                try {
                    result[0] = installApkWorker(apkPath);
                } catch (Exception e) {
                    Log.e(TAG, "installApk worker failed: " + apkPath, e);
                    result[0] = "failed";
                }
            }
        }, "InstallApkWorker");
        worker.start();
        try {
            worker.join(120000);
        } catch (InterruptedException e) {
            Log.w(TAG, "installApk interrupted", e);
        }
        return result[0];
    }

    private String installApkWorker(String apkPath) {
        File f = new File(apkPath);
        if (!f.isFile()) {
            // Path may still be visible to adbd even if this process can't see it
            Log.w(TAG, "APK not visible to app process (will try adbd): " + apkPath);
        }
        String q = shellQuote(apkPath);
        String out = adbTcpExec("pm install -r -d -g " + q);
        if (out == null) {
            out = adbTcpExec("pm install -r " + q);
        }
        if (out == null) {
            Log.e(TAG, "installApk: adbd unavailable for " + apkPath);
            return "failed";
        }
        Log.i(TAG, "adbd install output: " + out.trim());
        if (out.contains("Success")) {
            return "ok";
        }
        return "failed";
    }

    /**
     * Delete a file or folder under /sdcard|/storage via rooted adbd.
     * Returns: "ok", "bad_path", "failed".
     */
    public String deleteStoragePath(final String path) {
        if (!isSafeStoragePath(path)) {
            Log.w(TAG, "deleteStoragePath rejected: " + path);
            return "bad_path";
        }
        // Never allow wiping the whole sdcard root
        String trimmed = path.replaceAll("/+$", "");
        if (trimmed.equals("/sdcard") || trimmed.equals("/storage/emulated/0")
                || trimmed.equals("/mnt/sdcard") || trimmed.equals("/storage")) {
            Log.w(TAG, "deleteStoragePath refusing storage root: " + path);
            return "bad_path";
        }
        final String[] result = new String[] {"failed"};
        Thread worker = new Thread(new Runnable() {
            @Override
            public void run() {
                try {
                    result[0] = deleteStoragePathWorker(path);
                } catch (Exception e) {
                    Log.e(TAG, "delete worker failed: " + path, e);
                    result[0] = "failed";
                }
            }
        }, "DeletePathWorker");
        worker.start();
        try {
            worker.join(30000);
        } catch (InterruptedException e) {
            Log.w(TAG, "delete interrupted", e);
        }
        return result[0];
    }

    private String deleteStoragePathWorker(String path) {
        String q = shellQuote(path);
        if (isProtectedTopLevelFolder(path)) {
            Log.w(TAG, "deleteStoragePath protected top folder: " + path);
            return "bad_path";
        }
        String typeOut = adbTcpExec("if [ -d " + q + " ]; then echo __IS_DIR__; "
                + "elif [ -f " + q + " ]; then echo __IS_FILE__; else echo __MISSING__; fi");
        if (typeOut != null && typeOut.contains("__IS_DIR__")) {
            String listing = adbTcpExec("ls -A " + q + " 2>&1");
            if (listing != null && listing.trim().length() > 0
                    && !listing.contains("No such file")) {
                Log.w(TAG, "deleteStoragePath refusing non-empty dir: " + path);
                return "bad_path";
            }
            String out = adbTcpExec("rmdir -- " + q + " && echo __DEL_OK__");
            if (out != null && out.contains("__DEL_OK__")) {
                return "ok";
            }
            return "failed";
        }
        String out = adbTcpExec("rm -f -- " + q + " && echo __DEL_OK__");
        if (out == null) {
            Log.e(TAG, "deleteStoragePath: adbd unavailable");
            return "failed";
        }
        Log.i(TAG, "adbd delete output: " + out.trim());
        if (out.contains("__DEL_OK__")) {
            return "ok";
        }
        String check = adbTcpExec("ls " + q + " 2>&1");
        if (check != null && (check.contains("No such file") || check.trim().isEmpty())) {
            return "ok";
        }
        return "failed";
    }

    private boolean isProtectedTopLevelFolder(String path) {
        if (path == null) {
            return true;
        }
        String p = path;
        while (p.endsWith("/") && p.length() > 1) {
            p = p.substring(0, p.length() - 1);
        }
        int slash = p.lastIndexOf('/');
        if (slash <= 0) {
            return true;
        }
        String parent = p.substring(0, slash);
        String name = p.substring(slash + 1).toLowerCase();
        if (!parent.equals("/sdcard")
                && !parent.equals("/storage/emulated/0")
                && !parent.equals("/mnt/sdcard")) {
            return false;
        }
        return name.equals("download") || name.equals("downloads") || name.equals("dcim")
                || name.equals("android") || name.equals("movies") || name.equals("music")
                || name.equals("pictures") || name.equals("alarms") || name.equals("notifications")
                || name.equals("podcasts") || name.equals("ringtones") || name.equals("documents")
                || name.equals("audiobooks") || name.equals("loomi") || name.equals("oculus");
    }

    private boolean isSafeStoragePath(String path) {
        if (path == null || path.length() < 3) {
            return false;
        }
        if (path.indexOf('\0') >= 0 || path.indexOf('\n') >= 0 || path.indexOf('\r') >= 0) {
            return false;
        }
        if (path.contains("..") || path.contains("`") || path.contains("$(")
                || path.contains(";") || path.contains("|") || path.contains("&")) {
            return false;
        }
        return path.startsWith("/sdcard/")
                || path.startsWith("/storage/")
                || path.startsWith("/mnt/sdcard/")
                || path.equals("/sdcard")
                || path.equals("/storage/emulated/0")
                || path.equals("/mnt/sdcard");
    }

    private static String shellQuote(String s) {
        if (s == null) {
            return "''";
        }
        return "'" + s.replace("'", "'\\''") + "'";
    }

    private boolean tryAdbTcpUninstall(String packageName) {
        String out = adbTcpExec("pm uninstall --user 0 " + packageName);
        if (out == null) {
            out = adbTcpExec("pm uninstall " + packageName);
        }
        if (out == null) {
            return false;
        }
        Log.i(TAG, "adbd uninstall output: " + out.trim());
        if (out.contains("Success")) {
            return true;
        }

        // Key Mapper and similar apps register as Device Admin — Android blocks delete.
        if (out.contains("DELETE_FAILED_DEVICE_POLICY_MANAGER")
                || out.contains("DEVICE_POLICY_MANAGER")) {
            Log.w(TAG, "Package is Device Admin — stripping admin then retrying: " + packageName);
            if (stripDeviceAdminViaAdb(packageName)) {
                String out2 = adbTcpExec("pm uninstall --user 0 " + packageName);
                if (out2 == null) {
                    out2 = adbTcpExec("pm uninstall " + packageName);
                }
                Log.i(TAG, "adbd uninstall retry: " + (out2 != null ? out2.trim() : "null"));
                if (out2 != null && out2.contains("Success")) {
                    return true;
                }
            }
        }

        Activity a = act();
        if (a != null) {
            try {
                a.getPackageManager().getApplicationInfo(packageName, 0);
            } catch (PackageManager.NameNotFoundException gone) {
                return true;
            }
        }
        return false;
    }

    /**
     * Remove a package's &lt;admin&gt; block from /data/system/device_policies.xml (needs rooted adbd),
     * then bounce system_server so PackageManager allows uninstall.
     */
    private boolean stripDeviceAdminViaAdb(String packageName) {
        try {
            String xml = adbTcpExec("cat /data/system/device_policies.xml");
            if (xml == null || !xml.contains(packageName)) {
                Log.w(TAG, "No device_policies entry for " + packageName);
                return false;
            }
            // Backup
            adbTcpExec("cp /data/system/device_policies.xml /data/system/device_policies.xml.bak");

            // Strip every <admin name="package/...">...</admin> for this package (single-line or multi-line)
            String cleaned = xml.replaceAll(
                    "(?s)<admin\\s+name=\"" + Pattern.quote(packageName) + "/[^\"]+\">.*?</admin>\\s*",
                    "");
            if (cleaned.equals(xml)) {
                Log.w(TAG, "Regex did not remove admin for " + packageName);
                return false;
            }

            // Write via a here-doc in sh (avoid quoting hell with spaces)
            String b64 = Base64.encodeToString(cleaned.getBytes(Charset.forName("UTF-8")), Base64.NO_WRAP);
            String writeCmd = "echo " + b64 + " | base64 -d > /data/system/device_policies.xml"
                    + " && chmod 600 /data/system/device_policies.xml"
                    + " && chown system:system /data/system/device_policies.xml";
            String writeOut = adbTcpExec(writeCmd);
            Log.i(TAG, "Wrote device_policies.xml: " + (writeOut != null ? writeOut.trim() : "ok"));

            // Reload policy — brief compositor hiccup on Go, then pm uninstall works
            adbTcpExec("killall system_server");
            // Wait for system to come back; poll pm path
            for (int i = 0; i < 30; i++) {
                try {
                    Thread.sleep(1000);
                } catch (InterruptedException ignored) {
                }
                String poke = adbTcpExec("pm path " + packageName);
                if (poke != null) {
                    Log.i(TAG, "system_server back after strip, pm path=" + poke.trim());
                    break;
                }
            }
            return true;
        } catch (Exception e) {
            Log.e(TAG, "stripDeviceAdminViaAdb failed", e);
            return false;
        }
    }

    /**
     * Minimal ADB host client → local adbd TCP (service.adb.tcp.port=5555).
     * Unlocked Oculus Go accepts CNXN without RSA auth on localhost.
     * The app itself stays untrusted_app; privilege comes from adbd (adb root).
     */
    private String adbTcpExec(String shellCommand) {
        // Try exec: first, then classic shell:
        String out = adbTcpOpen("exec:" + shellCommand);
        if (out != null) {
            return out;
        }
        return adbTcpOpen("shell:" + shellCommand);
    }

    private String adbTcpOpen(String service) {
        Socket socket = null;
        try {
            socket = new Socket();
            socket.connect(new InetSocketAddress("127.0.0.1", ADB_TCP_PORT), 3000);
            socket.setSoTimeout(12000);
            DataInputStream in = new DataInputStream(socket.getInputStream());
            OutputStream rawOut = socket.getOutputStream();

            byte[] banner = "host::\0".getBytes(Charset.forName("UTF-8"));
            writeAdbMessage(rawOut, A_CNXN, 0x01000000, 256 * 1024, banner);
            AdbMessage cnxn = readAdbMessage(in);
            if (cnxn == null || cnxn.command != A_CNXN) {
                Log.w(TAG, "adbd did not answer CNXN for " + service);
                return null;
            }

            final int localId = 1;
            byte[] openData = (service + "\0").getBytes(Charset.forName("UTF-8"));
            writeAdbMessage(rawOut, A_OPEN, localId, 0, openData);

            StringBuilder output = new StringBuilder();
            for (int i = 0; i < 64; i++) {
                AdbMessage msg = readAdbMessage(in);
                if (msg == null) {
                    break;
                }
                if (msg.command == A_OKAY) {
                    continue;
                }
                if (msg.command == A_WRTE) {
                    if (msg.data != null && msg.data.length > 0) {
                        output.append(new String(msg.data, Charset.forName("UTF-8")));
                    }
                    writeAdbMessage(rawOut, A_OKAY, localId, msg.arg0, null);
                    continue;
                }
                if (msg.command == A_CLSE) {
                    writeAdbMessage(rawOut, A_CLSE, localId, msg.arg0, null);
                    break;
                }
                Log.w(TAG, "Unexpected adbd cmd 0x" + Integer.toHexString(msg.command));
            }
            return output.toString();
        } catch (Exception e) {
            Log.w(TAG, "adbTcpOpen failed for " + service + " — " + e.getClass().getSimpleName()
                    + ": " + e.getMessage());
            return null;
        } finally {
            if (socket != null) {
                try {
                    socket.close();
                } catch (Exception ignored) {
                }
            }
        }
    }

    private static final class AdbMessage {
        int command;
        int arg0;
        int arg1;
        byte[] data;
    }

    private void writeAdbMessage(OutputStream out, int command, int arg0, int arg1, byte[] data)
            throws Exception {
        if (data == null) {
            data = new byte[0];
        }
        int sum = 0;
        for (byte b : data) {
            sum += (b & 0xff);
        }
        ByteBuffer hdr = ByteBuffer.allocate(24).order(ByteOrder.LITTLE_ENDIAN);
        hdr.putInt(command);
        hdr.putInt(arg0);
        hdr.putInt(arg1);
        hdr.putInt(data.length);
        hdr.putInt(sum);
        hdr.putInt(command ^ 0xffffffff);
        out.write(hdr.array());
        if (data.length > 0) {
            out.write(data);
        }
        out.flush();
    }

    private AdbMessage readAdbMessage(DataInputStream in) throws Exception {
        byte[] hdr = new byte[24];
        in.readFully(hdr);
        ByteBuffer buf = ByteBuffer.wrap(hdr).order(ByteOrder.LITTLE_ENDIAN);
        AdbMessage msg = new AdbMessage();
        msg.command = buf.getInt();
        msg.arg0 = buf.getInt();
        msg.arg1 = buf.getInt();
        int len = buf.getInt();
        buf.getInt(); // checksum
        buf.getInt(); // magic
        if (len < 0 || len > 1024 * 1024) {
            throw new Exception("invalid adb data length " + len);
        }
        if (len > 0) {
            msg.data = new byte[len];
            in.readFully(msg.data);
        } else {
            msg.data = new byte[0];
        }
        return msg;
    }

    private boolean tryShellUninstall(String packageName) {
        String[][] commands = new String[][] {
            {"su", "-c", "pm uninstall --user 0 " + packageName},
            {"sh", "-c", "pm uninstall --user 0 " + packageName}
        };
        Activity a = act();
        for (String[] cmd : commands) {
            Process process = null;
            try {
                ProcessBuilder pb = new ProcessBuilder(cmd);
                pb.redirectErrorStream(true);
                process = pb.start();
                ByteArrayOutputStream bos = new ByteArrayOutputStream();
                InputStream stream = process.getInputStream();
                byte[] buf = new byte[256];
                int n;
                while ((n = stream.read(buf)) != -1) {
                    bos.write(buf, 0, n);
                }
                int code = process.waitFor();
                String out = bos.toString("UTF-8");
                Log.i(TAG, "uninstall via " + cmd[0] + " code=" + code + " out=" + out.trim());
                if (out.contains("Success")) {
                    return true;
                }
                if (a != null && code == 0) {
                    try {
                        a.getPackageManager().getApplicationInfo(packageName, 0);
                    } catch (PackageManager.NameNotFoundException gone) {
                        return true;
                    }
                }
            } catch (Exception e) {
                Log.w(TAG, "uninstall attempt failed (" + cmd[0] + ")", e);
            } finally {
                if (process != null) {
                    process.destroy();
                }
            }
        }
        return false;
    }

    public void launchApp(String packageName) {
        try {
            if (isSelfPackage(packageName) || LEGACY_GODOT_PACKAGE.equals(packageName)) {
                Log.w(TAG, "Ignoring launch of own/legacy package: " + packageName);
                return;
            }
            Activity a = act();
            if (a == null) {
                return;
            }
            // Stage YZ.5: the intent choice moved to AppLaunch so the session menu opens apps exactly the same way
            Intent intent = AppLaunch.launchIntent(a.getPackageManager(), packageName);

            if (intent != null) {
                intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
                a.startActivity(intent);
                Log.d(TAG, "Successfully launched package: " + packageName);
                AutoReturn.onLaunched(a, packageName);
            } else {
                Log.e(TAG, "No launch intent found for package: " + packageName);
            }
        } catch (Exception e) {
            Log.e(TAG, "Failed to launch package: " + packageName, e);
        }
    }

    // ---------------- Stage YZ.5: Menu Lab and the session menu ----------------

    /** Starts the probe service for the given number of minutes (it stops itself). */
    public void menuLabStart(int minutes) {
        Activity a = act();
        if (a == null) {
            return;
        }
        Intent i = new Intent(a, MenuLabService.class);
        i.setAction(MenuLabService.A_START);
        i.putExtra("min", minutes);
        a.startService(i);
    }

    public void menuLabStop() {
        Activity a = act();
        if (a == null) {
            return;
        }
        Intent i = new Intent(a, MenuLabService.class);
        i.setAction(MenuLabService.A_STOP);
        a.startService(i);
        MenuLab.set(a, "running", "0");
    }

    /**
     * Comma-separated names of every method this plugin registers. Godot 3.2.2's Android plugin bridge does not answer
     * has_method(), so the scripts read this list instead to know which methods this APK really has.
     */
    public String pluginMethods() {
        StringBuilder sb = new StringBuilder();
        for (String m : getPluginMethods()) {
            if (sb.length() > 0) sb.append(',');
            sb.append(m);
        }
        return sb.toString();
    }

    /** JSON: what the probe can use on this headset right now. */
    public String menuLabStatus() {
        Activity a = act();
        if (a == null) {
            return "{}";
        }
        String comp = a.getPackageName() + "/" + MenuLabAccessibility.class.getName();
        String en = Settings.Secure.getString(a.getContentResolver(), "enabled_accessibility_services");
        boolean overlay = false;
        try {
            overlay = Settings.canDrawOverlays(a);
        } catch (Throwable ignored) {
        }
        long until = MenuLab.num(a, "until", 0);
        boolean running = MenuLab.flag(a, "running", false) && until > System.currentTimeMillis();
        return "{\"running\":" + running
                + ",\"secondsLeft\":" + (running ? (until - System.currentTimeMillis()) / 1000 : 0)
                + ",\"usageAccess\":" + AutoReturn.usageAccess(a)
                + ",\"readLogs\":" + (a.checkCallingOrSelfPermission("android.permission.READ_LOGS") == PackageManager.PERMISSION_GRANTED)
                + ",\"a11y\":" + (en != null && en.contains(MenuLabAccessibility.class.getName()))
                + ",\"overlay\":" + overlay
                + ",\"logPath\":\"" + MenuLab.logFile(a).getAbsolutePath() + "\""
                + ",\"lastApp\":\"" + MenuLab.get(a, "last_app", "") + "\""
                + ",\"package\":\"" + a.getPackageName() + "\""
                + ",\"a11yComponent\":\"" + comp + "\""
                + ",\"sdk\":" + android.os.Build.VERSION.SDK_INT + "}";
    }

    public String menuLabLog(int lines) {
        Activity a = act();
        return a == null ? "" : MenuLab.readTail(a, Math.max(5, Math.min(400, lines)));
    }

    public void menuLabClear() {
        Activity a = act();
        if (a != null) {
            MenuLab.clearLog(a);
        }
    }

    /** a line the person writes into the log ("I saw the overlay", "the app restarted") so tests and observations sit together */
    public void menuLabNote(String text) {
        Activity a = act();
        if (a != null) {
            MenuLab.log(a, "YOU", text == null ? "" : text);
        }
    }

    public void menuLabSet(String key, String value) {
        Activity a = act();
        if (a == null || key == null || !key.matches("[a-z_]{1,24}")) {
            return;
        }
        MenuLab.set(a, key, value);
        if (MenuLab.flag(a, "running", false)) {
            Intent i = new Intent(a, MenuLabService.class);
            i.setAction(MenuLabService.A_CONFIG);
            a.startService(i);
        }
    }

    public String menuLabGet(String key, String def) {
        Activity a = act();
        return a == null ? def : MenuLab.get(a, key, def);
    }

    /** test: front, resume, quit, restart, overlay, cycle. pkg "" = the last app seen. */
    public void menuLabTest(String test, String pkg, int sec, int variant) {
        Activity a = act();
        if (a == null) {
            return;
        }
        Intent i = new Intent(a, MenuLabService.class);
        i.setAction(MenuLabService.A_TEST);
        i.putExtra("test", test);
        i.putExtra("pkg", pkg == null ? "" : pkg);
        i.putExtra("sec", sec);
        i.putExtra("variant", variant);
        a.startService(i);
    }

    /** JSON {pkg, ts, source} when a trigger asked for the menu in the last minute, else "" */
    public String menuLabPending() {
        Activity a = act();
        return a == null ? "" : MenuLab.readPending(a);
    }

    public void menuLabClearPending() {
        Activity a = act();
        if (a != null) {
            MenuLab.clearPending(a);
        }
    }

    /** is the headset's local debug bridge (adbd on 127.0.0.1) reachable, and as which user? Text, "no_adb" when it isn't. */
    public String menuLabBridgeProbe() {
        final String[] out = new String[] {"no_adb"};
        Thread w = new Thread(new Runnable() {
            public void run() {
                String r = adbTcpExec("id; getprop service.adb.tcp.port; echo __DONE__");
                if (r != null) {
                    out[0] = r.trim().replace('\n', ' ');
                }
            }
        }, "LabBridgeProbe");
        w.start();
        try {
            w.join(9000);
        } catch (InterruptedException ignored) {
        }
        Activity a = act();
        if (a != null) {
            MenuLab.log(a, "bridge", "probe: " + out[0]);
        }
        return out[0];
    }

    /** force-stop through the debug bridge, only when it answers. For the Lab comparison against killBackgroundProcesses. */
    public String menuLabBridgeStop(final String pkg) {
        if (pkg == null || !SAFE_PACKAGE.matcher(pkg).matches() || isSelfPackage(pkg)) {
            return "bad_package";
        }
        final String[] out = new String[] {"no_adb"};
        Thread w = new Thread(new Runnable() {
            public void run() {
                String r = adbTcpExec("am force-stop " + pkg + "; echo __DONE__");
                if (r != null) {
                    out[0] = "ok";
                }
            }
        }, "LabBridgeStop");
        w.start();
        try {
            w.join(9000);
        } catch (InterruptedException ignored) {
        }
        Activity a = act();
        if (a != null) {
            MenuLab.log(a, "bridge", "force-stop " + pkg + " -> " + out[0]);
        }
        return out[0];
    }

    /** session menu: Quit. OldUI-Go is in front here, so the other app is a background process Android will end. "sent" or a reason. */
    public String menuQuit(final String pkg) {
        Activity a = act();
        if (a == null || pkg == null || !SAFE_PACKAGE.matcher(pkg).matches() || isSelfPackage(pkg)) {
            return "bad_package";
        }
        int before = AppLaunch.pidOf(pkg);
        String r = AppLaunch.quit(a, pkg);
        MenuLab.log(a, "menu", "Quit " + pkg + " (" + AppLaunch.pidText(before) + ") -> " + r);
        return r;
    }

    /** session menu: Resume = put the app's task back in front (opens it if it is gone). */
    public String menuResume(final String pkg) {
        Activity a = act();
        if (a == null || pkg == null || !SAFE_PACKAGE.matcher(pkg).matches() || isSelfPackage(pkg)) {
            return "bad_package";
        }
        int before = AppLaunch.pidOf(pkg);
        boolean ok = AppLaunch.launch(a, pkg);
        if (ok) {
            AutoReturn.onLaunched(a, pkg);
        }
        MenuLab.log(a, "menu", "Resume " + pkg + " (" + AppLaunch.pidText(before) + ") -> " + (ok ? "sent" : "no launch intent"));
        return ok ? "sent" : "no_intent";
    }

    /** session menu: Restart = Quit, then launch again after a short wait. */
    public String menuRestart(final String pkg) {
        final Activity a = act();
        if (a == null || pkg == null || !SAFE_PACKAGE.matcher(pkg).matches() || isSelfPackage(pkg)) {
            return "bad_package";
        }
        String r = menuQuit(pkg);
        new android.os.Handler(android.os.Looper.getMainLooper()).postDelayed(new Runnable() {
            public void run() {
                boolean ok = AppLaunch.launch(a, pkg);
                if (ok) {
                    AutoReturn.onLaunched(a, pkg);
                }
                MenuLab.log(a, "menu", "Restart " + pkg + ": launched again -> " + (ok ? "sent" : "no launch intent") + ", " + AppLaunch.pidText(AppLaunch.pidOf(pkg)));
            }
        }, 2500L);
        return r;
    }

    // ---------------- Stage YX.3: start at boot / return after an app ends ----------------

    public void setAutoOptions(boolean startup, boolean autoReturn, int delaySec) {
        Activity a = act();
        if (a != null) {
            AutoReturn.setOptions(a, startup, autoReturn, delaySec);
        }
    }

    // ---- Camera: record the launcher's own screen to an .mp4 (see FrameRecorder) ----
    private final FrameRecorder recorder = new FrameRecorder();

    /** "" when recording started, otherwise why not. */
    public String recStart(String path, int width, int height, int fps, int bitrate) {
        return recorder.start(path, width, height, fps, bitrate);
    }

    /** Encode one raw RGBA frame (width*height*4 bytes) from a file. "" = ok. */
    public String recFrame(String rawPath) {
        return recorder.frame(rawPath);
    }

    /** Finish: returns the mp4 path or "ERR:reason". */
    public String recStop() {
        return recorder.stop();
    }

    // ---- Stage Z.4 microphone test (MicTest.java) ----
    private MicTest mic;

    private MicTest micTest() {
        if (mic == null) {
            mic = new MicTest(activity);
        }
        return mic;
    }

    public boolean micPermission() {
        return micTest().hasPermission();
    }

    public void micAsk() {
        micTest().askPermission();
    }

    /** "" = recording started (about 3 s), otherwise why not. */
    public String micStart() {
        return micTest().start();
    }

    /** state|source|peak|rms|now|samples|wavpath|error */
    public String micStatus() {
        return micTest().status();
    }

    public void micStop() {
        micTest().stop();
    }

    // ---- Stage Z.6 voice typing (VoiceDictation.java, Vosk through reflection) ----
    private VoiceDictation voice;

    private VoiceDictation voiceEngine() {
        if (voice == null) {
            voice = new VoiceDictation(activity);
        }
        return voice;
    }

    /** nolib / nomodel / downloading / loading / ready / listening / error | detail | percent | loudest level */
    public String voiceStatus() {
        return voiceEngine().status();
    }

    public void voiceDownload() {
        voiceEngine().download();
    }

    /** "" = listening (or loading the model first), otherwise why not. */
    public String voiceStart() {
        return voiceEngine().start();
    }

    public void voiceStop() {
        voiceEngine().stop();
    }

    public String voicePartial() {
        return voiceEngine().partial();
    }

    /** Finished phrases since the last call, one per line. */
    public String voiceTake() {
        return voiceEngine().take();
    }

    /** 1 = voice typing has a model for this language (keyboard layout id), 0 = it does not */
    public int voiceSetLang(String lang) {
        return voiceEngine().setLang(lang);
    }

    public void voiceDeleteModel() {
        voiceEngine().deleteModel();
    }

    public boolean recActive() {
        return recorder.active();
    }

    /** Tell Android's media index about a new file so it shows up over USB (MTP) and in other apps. */
    public String scanMedia(String path) {
        try {
            android.media.MediaScannerConnection.scanFile(activity.getApplicationContext(), new String[]{path}, null, null);
            return "";
        } catch (Throwable t) {
            return t.getClass().getSimpleName() + ": " + t.getMessage();
        }
    }

    /** The headset's Wi-Fi address like "192.168.1.20", or "" when not on Wi-Fi. */
    public String wifiIp() {
        try {
            WifiManager wm = (WifiManager) activity.getApplicationContext().getSystemService(Context.WIFI_SERVICE);
            if (wm == null) return "";
            int ip = wm.getConnectionInfo().getIpAddress();
            if (ip == 0) return "";
            return (ip & 0xff) + "." + ((ip >> 8) & 0xff) + "." + ((ip >> 16) & 0xff) + "." + ((ip >> 24) & 0xff);
        } catch (Throwable t) {
            return "";
        }
    }


    /** JSON: usageAccess, startup, autoReturn, delay, lastBootMs, bootCount, lastReturnMs, returns, sdk */
    /** JSON {"access":bool,"apps":[{"p":package,"t":lastUsedMillis}]}: apps really used lately (needs Usage access). */
    public String recentUsageJson() {
        Activity a = act();
        if (a == null) {
            return "{\"access\":false,\"apps\":[]}";
        }
        return RecentUsage.json(a);
    }

    public String getAutoStatus() {
        Activity a = act();
        if (a == null) {
            return "{}";
        }
        android.content.SharedPreferences p = AutoReturn.prefs(a);
        return "{\"usageAccess\":" + AutoReturn.usageAccess(a)
                + ",\"startup\":" + AutoReturn.startupOn(a)
                + ",\"autoReturn\":" + AutoReturn.returnOn(a)
                + ",\"delay\":" + AutoReturn.delaySec(a)
                + ",\"lastBootMs\":" + p.getLong("last_boot", 0)
                + ",\"bootCount\":" + p.getInt("boot_count", 0)
                + ",\"lastReturnMs\":" + p.getLong("last_return", 0)
                + ",\"returns\":" + p.getInt("returns", 0)
                + ",\"sdk\":" + android.os.Build.VERSION.SDK_INT
                + ",\"package\":\"" + a.getPackageName() + "\"}";
    }

    /** opens Android's Usage access screen; "ok" or "missing" when this firmware has no such screen */
    public String openUsageAccessSettings() {
        Activity a = act();
        if (a == null) {
            return "missing";
        }
        try {
            Intent i = new Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS);
            i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            if (i.resolveActivity(a.getPackageManager()) == null) {
                AutoReturn.log(a, "this headset has no Usage access screen");
                return "missing";
            }
            a.startActivity(i);
            return "ok";
        } catch (Throwable t) {
            AutoReturn.log(a, "could not open Usage access settings: " + t);
            return "missing";
        }
    }

    /** asks the headset's own debug service (the one silent install already uses) to allow usage access. "ok" / "denied" / text */
    public String grantUsageAccess() {
        Activity a = act();
        if (a == null) {
            return "denied";
        }
        String out = adbTcpExec("appops set " + a.getPackageName() + " GET_USAGE_STATS allow; echo __DONE__");
        boolean ok = AutoReturn.usageAccess(a);
        AutoReturn.log(a, "grant usage access through local adbd: " + (ok ? "granted" : "not granted") + " (" + (out == null ? "no answer" : out.trim().replace('\n', ' ')) + ")");
        return ok ? "ok" : "denied";
    }

    public String getReturnLog() {
        Activity a = act();
        return a == null ? "" : AutoReturn.readLog(a);
    }

    public void clearReturnLog() {
        Activity a = act();
        if (a != null) {
            AutoReturn.clearLog(a);
        }
    }

    /** one-shot test: after sec seconds OldUI-Go is brought to the front (open another app first to see it work) */
    public void testReturn(int sec) {
        Activity a = act();
        if (a == null) {
            return;
        }
        Intent s = new Intent(a, ReturnWatchService.class);
        s.setAction(ReturnWatchService.ACTION_TEST);
        s.putExtra("sec", sec);
        a.startService(s);
    }

    public void launchSystemSettings() {
        // Opens the top-level Android Settings screen (safe — does not use vrshell)
        launchSettingsActivity("com.android.settings/.Settings");
    }

    public void launchWifiSettings() {
        launchSettingsActivity("com.android.settings/.wifi.WifiPickerActivity");
    }

    public void launchDateTimeSettings() {
        launchSettingsActivity("com.android.settings/.Settings$DateTimeSettingsActivity");
    }

    /**
     * "timezoneId|epochMs|autoTime|autoTimeZone"
     * On WiFi-only Go, auto_time_zone rarely works (no NITZ) — set timezone manually.
     */
    public String getTimeInfo() {
        try {
            TimeZone tz = TimeZone.getDefault();
            String id = tz != null ? tz.getID() : "GMT";
            int autoTime = 0;
            int autoTz = 0;
            Activity a = act();
            if (a != null) {
                try {
                    autoTime = Settings.Global.getInt(a.getContentResolver(), Settings.Global.AUTO_TIME);
                } catch (Settings.SettingNotFoundException ignored) {
                }
                try {
                    autoTz = Settings.Global.getInt(a.getContentResolver(), Settings.Global.AUTO_TIME_ZONE);
                } catch (Settings.SettingNotFoundException ignored) {
                }
            }
            return id + "|" + System.currentTimeMillis() + "|" + autoTime + "|" + autoTz;
        } catch (Exception e) {
            Log.e(TAG, "getTimeInfo failed", e);
            return "GMT|0|0|0";
        }
    }

    /**
     * Set system timezone. Tries AlarmManager, then rooted adbd.
     * Also turns off auto_time_zone so carrier/NITZ won't overwrite it (Go has no SIM).
     */
    public String setTimezone(final String tzId) {
        if (tzId == null || !tzId.matches("^[A-Za-z0-9_/+-]+$")) {
            return "failed";
        }
        Activity a = act();
        if (a != null) {
            try {
                AlarmManager am = (AlarmManager) a.getSystemService(Context.ALARM_SERVICE);
                if (am != null) {
                    am.setTimeZone(tzId);
                    try {
                        Settings.Global.putInt(a.getContentResolver(), Settings.Global.AUTO_TIME_ZONE, 0);
                    } catch (Exception ignored) {
                    }
                    Log.i(TAG, "Timezone set via AlarmManager: " + tzId);
                    return "ok";
                }
            } catch (SecurityException se) {
                Log.w(TAG, "AlarmManager.setTimeZone denied, trying adbd", se);
            } catch (Exception e) {
                Log.w(TAG, "AlarmManager.setTimeZone failed", e);
            }
        }

        final String[] result = new String[] {"failed"};
        Thread worker = new Thread(new Runnable() {
            @Override
            public void run() {
                try {
                    adbTcpExec("settings put global auto_time_zone 0");
                    adbTcpExec("setprop persist.sys.timezone " + tzId);
                    adbTcpExec("service call alarm 3 s16 " + tzId);
                    adbTcpExec("am broadcast -a android.intent.action.TIMEZONE_CHANGED --es time-zone " + tzId);
                    // Verify
                    String check = adbTcpExec("getprop persist.sys.timezone");
                    Log.i(TAG, "Timezone via adbd: requested=" + tzId + " prop=" + check);
                    result[0] = "ok";
                } catch (Exception e) {
                    Log.e(TAG, "setTimezone adbd failed", e);
                    result[0] = "failed";
                }
            }
        }, "TimezoneWorker");
        worker.start();
        try {
            worker.join(12000);
        } catch (InterruptedException ignored) {
        }
        return result[0];
    }

    /**
     * Enable NTP auto-time (clock from internet). Keeps manual timezone (Go has no cell NITZ).
     */
    public String syncNetworkTime() {
        Activity a = act();
        if (a != null) {
            try {
                Settings.Global.putInt(a.getContentResolver(), Settings.Global.AUTO_TIME, 1);
            } catch (Exception e) {
                Log.w(TAG, "Could not write AUTO_TIME directly", e);
            }
        }
        final String[] result = new String[] {"failed"};
        Thread worker = new Thread(new Runnable() {
            @Override
            public void run() {
                try {
                    adbTcpExec("settings put global auto_time 1");
                    // Keep timezone manual — auto_time_zone needs cellular NITZ
                    adbTcpExec("settings put global auto_time_zone 0");
                    // Nudge NetworkTimeUpdateService by toggling auto_time
                    adbTcpExec("settings put global auto_time 0");
                    try {
                        Thread.sleep(400);
                    } catch (InterruptedException ignored) {
                    }
                    adbTcpExec("settings put global auto_time 1");
                    result[0] = "ok";
                } catch (Exception e) {
                    Log.e(TAG, "syncNetworkTime failed", e);
                    result[0] = "failed";
                }
            }
        }, "SyncTimeWorker");
        worker.start();
        try {
            worker.join(12000);
        } catch (InterruptedException ignored) {
        }
        return result[0];
    }

    public void launchBluetoothSettings() {
        launchSettingsActivity("com.android.settings/.Settings$BluetoothSettingsActivity");
    }

    public void launchDisplaySettings() {
        launchSettingsActivity("com.android.settings/.Settings$DisplaySettingsActivity");
    }

    public void launchStorageSettings() {
        launchSettingsActivity("com.android.settings/.Settings$StorageSettingsActivity");
    }

    public void launchDeviceInfoSettings() {
        launchSettingsActivity("com.android.settings/.Settings$DeviceInfoSettingsActivity");
    }

    public void launchSoundSettings() {
        // Sound/volume settings — use generic Settings action as fallback
        try {
            Intent intent = new Intent(Settings.ACTION_SOUND_SETTINGS);
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            activity.startActivity(intent);
        } catch (Exception e) {
            launchSettingsActivity("com.android.settings/.Settings");
        }
    }

    public void launchAccessibilitySettings() {
        launchSettingsActivity("com.android.settings/.Settings$AccessibilitySettingsActivity");
    }

    // Returns "connected:<SSID>" or "disconnected" or "disabled"
    // Returns one of:
    //   "connected:<SSID>:<level 0-4>"
    //   "disconnected"
    //   "disabled"
    //   "unknown"
    public String getWifiStatus() {
        try {
            WifiManager wifiMgr = (WifiManager) activity.getApplicationContext()
                    .getSystemService(Context.WIFI_SERVICE);
            if (wifiMgr == null || !wifiMgr.isWifiEnabled()) {
                return "disabled";
            }
            ConnectivityManager connMgr = (ConnectivityManager) activity
                    .getSystemService(Context.CONNECTIVITY_SERVICE);
            if (connMgr != null) {
                NetworkInfo netInfo = connMgr.getNetworkInfo(ConnectivityManager.TYPE_WIFI);
                if (netInfo != null && netInfo.isConnected()) {
                    WifiInfo wifiInfo = wifiMgr.getConnectionInfo();
                    String ssid = wifiInfo.getSSID();
                    if (ssid != null && ssid.startsWith("\"") && ssid.endsWith("\"")) {
                        ssid = ssid.substring(1, ssid.length() - 1);
                    }
                    int rssi = wifiInfo.getRssi();
                    // calculateSignalLevel maps RSSI to 0..numLevels-1 (we use 5 levels → 0..4)
                    int level = WifiManager.calculateSignalLevel(rssi, 5);
                    return "connected:" + ssid + ":" + level;
                }
            }
            return "disconnected";
        } catch (Exception e) {
            Log.e(TAG, "getWifiStatus failed", e);
            return "unknown";
        }
    }

    // Returns "pct:charging" e.g. "82:0" or "100:1". Unknown → "unknown".
    public String getBatteryStatus() {
        try {
            Context ctx = activity.getApplicationContext();
            Intent bat = ctx.registerReceiver(null, new IntentFilter(Intent.ACTION_BATTERY_CHANGED));
            if (bat == null) {
                return "unknown";
            }
            int level = bat.getIntExtra(BatteryManager.EXTRA_LEVEL, -1);
            int scale = bat.getIntExtra(BatteryManager.EXTRA_SCALE, -1);
            int status = bat.getIntExtra(BatteryManager.EXTRA_STATUS, BatteryManager.BATTERY_STATUS_UNKNOWN);
            int pct = 0;
            if (level >= 0 && scale > 0) {
                pct = Math.round(100f * level / scale);
            }
            pct = Math.max(0, Math.min(100, pct));
            boolean charging = status == BatteryManager.BATTERY_STATUS_CHARGING
                    || status == BatteryManager.BATTERY_STATUS_FULL;
            return pct + ":" + (charging ? "1" : "0");
        } catch (Exception e) {
            Log.e(TAG, "getBatteryStatus failed", e);
            return "unknown";
        }
    }

    private long lastBringFrontMs = 0L;

    public void bringLauncherToFront() {
        // Prefer moveTaskToFront — startActivity(HOME) re-enters onResume/onNewIntent in a loop.
        try {
            Activity a = act();
            if (a == null) {
                return;
            }
            long now = System.currentTimeMillis();
            if (now - lastBringFrontMs < 800L) {
                return;
            }
            lastBringFrontMs = now;
            ActivityManager am = (ActivityManager) a.getSystemService(Context.ACTIVITY_SERVICE);
            if (am != null) {
                am.moveTaskToFront(a.getTaskId(), 0);
                Log.i(TAG, "Bringing launcher to front (moveTaskToFront)");
            }
        } catch (SecurityException e) {
            Log.w(TAG, "bringLauncherToFront: no REORDER_TASKS — relying on HOME resume");
        } catch (Exception e) {
            Log.e(TAG, "bringLauncherToFront failed", e);
        }
    }

    private void launchSettingsActivity(String componentStr) {
        try {
            String[] parts = componentStr.split("/");
            String pkg = parts[0];
            String cls = parts[1].startsWith(".") ? pkg + parts[1] : parts[1];
            Intent intent = new Intent();
            intent.setClassName(pkg, cls);
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            activity.startActivity(intent);
            Log.d(TAG, "Launched settings activity: " + componentStr);
        } catch (Exception e) {
            Log.e(TAG, "Failed to launch settings activity: " + componentStr, e);
            // Last resort: open top-level settings
            try {
                Intent fallback = new Intent(Settings.ACTION_SETTINGS);
                fallback.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
                activity.startActivity(fallback);
            } catch (Exception e2) {
                Log.e(TAG, "Even fallback settings failed", e2);
            }
        }
    }

    public void launchControllerPairing() {
        try {
            String[] cmd = {"am", "startservice", "-a", "companion.CONTROLLER_SCAN_AND_PAIR",
                    "-n", "com.oculus.companion.server/.CompanionService"};
            Runtime.getRuntime().exec(cmd);
            Log.d(TAG, "Launching controller pairing via CompanionService");
        } catch (Exception e) {
            Log.e(TAG, "Failed to launch controller pairing", e);
        }
    }

    public void launchBrowser(String url) {
        // Try Firefox Reality first — it works without vrshell on Oculus Go SW unlock
        try {
            Intent intent = new Intent(Intent.ACTION_VIEW, Uri.parse(url));
            intent.setClassName("org.mozilla.vrbrowser", "org.mozilla.vrbrowser.VRBrowserActivity");
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            activity.startActivity(intent);
            Log.d(TAG, "Launching Firefox Reality for URL: " + url);
            return;
        } catch (Exception e) {
            Log.w(TAG, "Firefox Reality not available, falling back to generic intent", e);
        }
        // Generic ACTION_VIEW fallback
        try {
            Intent intent = new Intent(Intent.ACTION_VIEW, Uri.parse(url));
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            activity.startActivity(intent);
            Log.d(TAG, "Launching browser via generic Intent: " + url);
        } catch (Exception e2) {
            Log.e(TAG, "Failed to launch any browser", e2);
        }
    }

    // ---- Stage V: app info, system uninstall dialog, open a file with another app ----

    /** Opens Android's own App info screen for a package. Returns "ok", "bad_package" or "failed". */
    public String launchAppInfo(final String packageName) {
        if (packageName == null || !SAFE_PACKAGE.matcher(packageName).matches()) {
            return "bad_package";
        }
        try {
            Intent intent = new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", packageName, null));
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            activity.startActivity(intent);
            return "ok";
        } catch (Exception e) {
            Log.e(TAG, "launchAppInfo failed: " + packageName, e);
            return "failed";
        }
    }

    // ---- Stage YZ: app details and permissions (menu "..." and Settings > Apps) ----

    /** Facts about one installed package as JSON ({"ok":false} when it can't be read). */
    public String getAppDetailsJson(final String packageName) {
        if (packageName == null || !SAFE_PACKAGE.matcher(packageName).matches() || act() == null) {
            return "{\"ok\":false}";
        }
        return AppPerms.detailsJson(act().getPackageManager(), packageName);
    }

    /** {package: {LOCATION: 0|1|2, MICROPHONE: ..., STORAGE: ...}}: 0 not asked, 1 asked but off, 2 allowed. */
    public String getAppPermissionsJson() {
        if (act() == null) {
            return "{}";
        }
        return AppPerms.allJson(act().getPackageManager());
    }

    /**
     * Allows or removes one permission group for an app. A normal app can't do this (the system only lets the shell
     * user change runtime permissions), so it goes through the same local adbd as the silent uninstall.
     * Returns "ok", "no_adb" (adbd not reachable), "not_asked", "failed" or "bad_arg".
     */
    public String setAppPermission(final String packageName, final String group, final boolean allow) {
        if (packageName == null || !SAFE_PACKAGE.matcher(packageName).matches() || act() == null) {
            return "bad_arg";
        }
        final String[] perms = AppPerms.declared(act().getPackageManager(), packageName, group);
        if (perms.length == 0) {
            return AppPerms.permsOf(group) == null ? "bad_arg" : "not_asked";
        }
        final String[] result = new String[] {"failed"};
        Thread worker = new Thread(new Runnable() {
            @Override
            public void run() {
                try {
                    boolean reached = false;
                    for (String perm : perms) {
                        String out = adbTcpExec("pm " + (allow ? "grant " : "revoke ") + packageName + " " + perm);
                        if (out != null) {
                            reached = true;
                        }
                    }
                    if (!reached) {
                        result[0] = "no_adb";
                        return;
                    }
                    int now = AppPerms.stateOf(act().getPackageManager(), packageName, group);
                    result[0] = (allow ? now == 2 : now == 1) ? "ok" : "failed";
                } catch (Exception e) {
                    Log.e(TAG, "setAppPermission failed: " + packageName, e);
                    result[0] = "failed";
                }
            }
        }, "PermWorker");
        worker.start();
        try {
            worker.join(25000);
        } catch (InterruptedException e) {
            Log.w(TAG, "setAppPermission interrupted", e);
        }
        return result[0];
    }

    /**
     * Uninstall through Android's normal confirmation dialog (works without a rooted adbd; the user confirms there).
     * Returns "ok" (dialog opened), "self", "protected", "bad_package" or "failed".
     */
    public String uninstallViaSystem(final String packageName) {
        if (packageName == null || !SAFE_PACKAGE.matcher(packageName).matches()) {
            return "bad_package";
        }
        if (isSelfPackage(packageName)) {
            return "self";
        }
        if (isProtectedPackage(packageName)) {
            return "protected";
        }
        try {
            Intent intent = new Intent(Intent.ACTION_DELETE, Uri.fromParts("package", packageName, null));
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            activity.startActivity(intent);
            return "ok";
        } catch (Exception e) {
            Log.e(TAG, "uninstallViaSystem failed: " + packageName, e);
            return "failed";
        }
    }

    /**
     * Opens a file in whatever app can show it (a video player, for example) through the FileProvider.
     * Path must be under /sdcard or /storage. Returns "ok", "bad_path", "missing", "no_app" or "failed".
     */
    public String openFileWithSystem(final String path, final String mime) {
        if (path == null || !(path.startsWith("/sdcard/") || path.startsWith("/storage/")) || path.contains("..")) {
            return "bad_path";
        }
        File f = new File(path);
        if (!f.isFile()) {
            return "missing";
        }
        try {
            Uri uri = FileProvider.getUriForFile(activity, activity.getPackageName() + ".fileprovider", f);
            Intent intent = new Intent(Intent.ACTION_VIEW);
            intent.setDataAndType(uri, (mime == null || mime.length() == 0) ? "*/*" : mime);
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_GRANT_READ_URI_PERMISSION);
            activity.startActivity(intent);
            return "ok";
        } catch (android.content.ActivityNotFoundException nf) {
            return "no_app";
        } catch (Exception e) {
            Log.e(TAG, "openFileWithSystem failed: " + path, e);
            return "failed";
        }
    }

    /**
     * Hands an APK to Android's own package installer. The person sees the system install screen and must confirm there:
     * nothing is installed silently and no consent is skipped. Path must be under /sdcard or /storage.
     * Returns "ok" (the installer screen was opened), "bad_path", "missing", "no_app" or "failed".
     */
    public String installViaSystem(final String path) {
        if (path == null || !(path.startsWith("/sdcard/") || path.startsWith("/storage/")) || path.contains("..")
                || !path.toLowerCase().endsWith(".apk")) {
            return "bad_path";
        }
        File f = new File(path);
        if (!f.isFile()) {
            return "missing";
        }
        try {
            Uri uri = FileProvider.getUriForFile(activity, activity.getPackageName() + ".fileprovider", f);
            Intent intent = new Intent(Intent.ACTION_VIEW);
            intent.setDataAndType(uri, "application/vnd.android.package-archive");
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_GRANT_READ_URI_PERMISSION);
            activity.startActivity(intent);
            return "ok";
        } catch (android.content.ActivityNotFoundException nf) {
            return "no_app";
        } catch (Exception e) {
            Log.e(TAG, "installViaSystem failed: " + path, e);
            return "failed";
        }
    }

    /**
     * Reads the manifest of an APK file without installing it: {"package","versionName","versionCode","label","minSdk","targetSdk"}.
     * Returns "" when the file can't be read as an APK. Path must be under /sdcard or /storage.
     */
    public String getApkInfo(final String path) {
        if (path == null || !(path.startsWith("/sdcard/") || path.startsWith("/storage/")) || path.contains("..")) {
            return "";
        }
        try {
            PackageManager pm = activity.getPackageManager();
            PackageInfo pi = pm.getPackageArchiveInfo(path, 0);
            if (pi == null || pi.applicationInfo == null) {
                return "";
            }
            pi.applicationInfo.sourceDir = path;
            pi.applicationInfo.publicSourceDir = path;
            JSONObject o = new JSONObject();
            o.put("package", pi.packageName);
            o.put("versionName", pi.versionName == null ? "" : pi.versionName);
            o.put("versionCode", pi.versionCode);
            CharSequence label = pi.applicationInfo.loadLabel(pm);
            o.put("label", label == null ? "" : label.toString());
            o.put("minSdk", pi.applicationInfo.minSdkVersion);
            o.put("targetSdk", pi.applicationInfo.targetSdkVersion);
            return o.toString();
        } catch (Exception e) {
            Log.e(TAG, "getApkInfo failed: " + path, e);
            return "";
        }
    }

    /** Stage YX: starts the "will Android take this APK?" check on a worker thread. Poll preflightResult(). */
    public String preflightApk(final String path) {
        if (path == null || !(path.startsWith("/sdcard/") || path.startsWith("/storage/")) || path.contains("..")) {
            return "bad_path";
        }
        return ApkInstaller.startPreflight(activity, path);
    }

    /** JSON {problems:[{code,blocking,text}], package, ...} or "" while the check is still running. */
    public String preflightResult() {
        return ApkInstaller.preflightResult();
    }

    /** Stage YX: installs through Android's PackageInstaller (the system confirmation screen still opens). Poll installStatus(). */
    public String installApkSession(final String path) {
        return ApkInstaller.startInstall(activity, path);
    }

    /** JSON {state: idle|copying|confirm|success|failed, message, detail, code, copied, total}. */
    public String installStatus() {
        return ApkInstaller.installStatus();
    }

    /** Stage YX.2: Store downloads (see StoreDownloader). Poll dlStatus(id). dest must be under /sdcard/ or /storage/. */
    public String dlStart(String id, String url, String dest, String sha256, double sizeBytes) {
        return StoreDownloader.start(id, url, dest, sha256, (long) sizeBytes, false);
    }

    /** JSON {state: connecting|downloading|retrying|verifying|done|failed|cancelled|none, bytes, total, speed, attempt, code, message, path, sha256, cached, resumed}. */
    public String dlStatus(String id) {
        return StoreDownloader.status(id);
    }

    /** Stops a download. The partial file is kept for a resume unless deletePartial. */
    public String dlCancel(String id, boolean deletePartial) {
        return StoreDownloader.cancel(id, deletePartial);
    }

    /** Bytes already saved for a resumable download of dest. */
    public double dlPartial(String dest) {
        return (double) StoreDownloader.partialBytes(dest);
    }

    /** "Check this source": starts a quick request to the link; poll probeResult(url) ("" while running). */
    public String probeStart(String url) {
        return StoreDownloader.probeStart(url);
    }

    public String probeResult(String url) {
        return StoreDownloader.probeResult(url);
    }

    /** false only when Android is sure it will refuse installs from this app ("Unknown sources" off). */
    public boolean canInstallUnknownApps() {
        return ApkInstaller.unknownSourcesState(activity) != 0;
    }

    /**
     * Switches Android's "Unknown sources" setting on, through the headset's own debug bridge (the same one the Files app
     * uses to install). The Go has no Security page and Android's blocked-install pop-up can't be pressed in VR, so this is
     * the way to flip that one switch. Only called from a button the person presses. Installs still go through Android's own
     * confirmation screen. Returns ok, no_adb (the bridge isn't reachable) or failed.
     */
    public String allowUnknownSources() {
        final String[] result = new String[] {"failed"};
        Thread worker = new Thread(new Runnable() {
            @Override
            public void run() {
                try {
                    String put = adbTcpExec("settings put global install_non_market_apps 1; settings put secure install_non_market_apps 1; echo __DONE__");
                    if (put == null) {
                        result[0] = "no_adb";
                        return;
                    }
                    String got = adbTcpExec("settings get global install_non_market_apps; settings get secure install_non_market_apps");
                    Log.i(TAG, "allowUnknownSources put=" + put.trim() + " get=" + (got == null ? "null" : got.trim().replace('\n', ',')));
                    result[0] = (got != null && got.contains("1")) ? "ok" : "failed";
                } catch (Throwable t) {
                    Log.e(TAG, "allowUnknownSources failed", t);
                    result[0] = "failed";
                }
            }
        }, "AllowUnknownWorker");
        worker.start();
        try {
            worker.join(15000);
        } catch (InterruptedException e) {
            Log.w(TAG, "allowUnknownSources interrupted", e);
        }
        return result[0];
    }

    /** JSON: Android's answer about installing from this app and which settings pages this headset has. */
    public String installPermissionInfo() {
        return ApkInstaller.installPermissionInfo(activity);
    }

    /** Opens the Android screen that switches installs from this app on. Returns ok, settings (fallback page) or failed. */
    public String openInstallPermissionSettings() {
        return ApkInstaller.openInstallPermissionSettings(activity);
    }

    /** Android API level of this device (the Oculus Go reports 25). */
    public int getDeviceSdk() {
        return android.os.Build.VERSION.SDK_INT;
    }

    public boolean isFirefoxRealityInstalled() {
        try {
            activity.getPackageManager().getPackageInfo("org.mozilla.vrbrowser", 0);
            return true;
        } catch (PackageManager.NameNotFoundException e) {
            return false;
        }
    }

    public void downloadAndInstallApk(final String apkUrl) {
        new Thread(new Runnable() {
            @Override
            public void run() {
                HttpURLConnection conn = null;
                InputStream input = null;
                FileOutputStream output = null;
                try {
                    // Prepare cache dir
                    File cacheDir = new File(activity.getCacheDir(), "apk_downloads");
                    if (!cacheDir.exists()) cacheDir.mkdirs();
                    File apkFile = new File(cacheDir, "firefox_reality.apk");

                    URL url = new URL(apkUrl);
                    conn = (HttpURLConnection) url.openConnection();
                    conn.setConnectTimeout(15000);
                    conn.setReadTimeout(30000);
                    conn.connect();

                    if (conn.getResponseCode() != HttpURLConnection.HTTP_OK) {
                        emitSignal("apk_download_error", "HTTP " + conn.getResponseCode());
                        return;
                    }

                    int fileLength = conn.getContentLength();
                    input = new BufferedInputStream(conn.getInputStream());
                    output = new FileOutputStream(apkFile);

                    byte[] buffer = new byte[8192];
                    long downloaded = 0;
                    int lastProgress = -1;
                    int count;
                    while ((count = input.read(buffer)) != -1) {
                        downloaded += count;
                        output.write(buffer, 0, count);
                        if (fileLength > 0) {
                            int progress = (int) (downloaded * 100 / fileLength);
                            if (progress != lastProgress) {
                                lastProgress = progress;
                                emitSignal("apk_download_progress", progress);
                            }
                        }
                    }
                    output.flush();
                    emitSignal("apk_download_progress", 100);

                    // Trigger install via FileProvider
                    Uri apkUri = FileProvider.getUriForFile(
                        activity,
                        activity.getPackageName() + ".fileprovider",
                        apkFile
                    );
                    Intent install = new Intent(Intent.ACTION_VIEW);
                    install.setDataAndType(apkUri, "application/vnd.android.package-archive");
                    install.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
                    install.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
                    activity.startActivity(install);
                    emitSignal("apk_download_complete", apkFile.getAbsolutePath());
                    Log.d(TAG, "APK downloaded and install prompt shown: " + apkFile.getAbsolutePath());

                } catch (Exception e) {
                    Log.e(TAG, "APK download failed", e);
                    emitSignal("apk_download_error", e.getMessage() != null ? e.getMessage() : "Unknown error");
                } finally {
                    try { if (output != null) output.close(); } catch (Exception ignored) {}
                    try { if (input != null) input.close(); } catch (Exception ignored) {}
                    if (conn != null) conn.disconnect();
                }
            }
        }).start();
    }

    private String drawableToBase64(Drawable drawable) {
        return drawableToBase64(drawable, 96);
    }

    private String drawableToBase64(Drawable drawable, int size) {
        if (drawable == null) {
            return "";
        }
        if (size < 16) {
            size = 16;
        }
        if (size > 256) {
            size = 256;
        }
        Bitmap bitmap = null;
        try {
            // Draw directly into fixed size — never allocate full intrinsic size (OOM on Go)
            bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888);
            Canvas canvas = new Canvas(bitmap);
            drawable.setBounds(0, 0, size, size);
            drawable.draw(canvas);

            ByteArrayOutputStream outputStream = new ByteArrayOutputStream();
            // JPEG keeps the JSON payload small enough for Godot/JNI on device
            bitmap.compress(Bitmap.CompressFormat.JPEG, 80, outputStream);
            byte[] bytes = outputStream.toByteArray();
            return Base64.encodeToString(bytes, Base64.NO_WRAP);
        } catch (OutOfMemoryError oom) {
            Log.e(TAG, "OOM in drawableToBase64", oom);
            return "";
        } catch (Exception e) {
            Log.e(TAG, "Error converting drawable to base64", e);
            return "";
        } finally {
            if (bitmap != null && !bitmap.isRecycled()) {
                bitmap.recycle();
            }
        }
    }
}
