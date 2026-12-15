package com.godot.game;

import android.content.pm.ApplicationInfo;
import android.content.pm.PackageInfo;
import android.content.pm.PackageManager;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.File;

/**
 * Reads what an installed app declares and has been granted (Android 7.1 runtime permissions) and answers
 * "app details". Read-only: changing a permission needs the shell uid, so AppManagerPlugin does that through
 * the same local adbd it already uses for silent uninstall.
 * Group state: 0 = the app does not ask for it, 1 = asks but is not allowed, 2 = allowed.
 */
final class AppPerms {
    private AppPerms() {}

    static final String[][] GROUPS = {
        {"LOCATION", "android.permission.ACCESS_FINE_LOCATION", "android.permission.ACCESS_COARSE_LOCATION"},
        {"MICROPHONE", "android.permission.RECORD_AUDIO"},
        {"STORAGE", "android.permission.READ_EXTERNAL_STORAGE", "android.permission.WRITE_EXTERNAL_STORAGE"},
        {"CAMERA", "android.permission.CAMERA"},
        {"CONTACTS", "android.permission.READ_CONTACTS", "android.permission.WRITE_CONTACTS", "android.permission.GET_ACCOUNTS"},
        {"CALENDAR", "android.permission.READ_CALENDAR", "android.permission.WRITE_CALENDAR"},
        {"PHONE", "android.permission.READ_PHONE_STATE", "android.permission.CALL_PHONE", "android.permission.READ_CALL_LOG",
            "android.permission.WRITE_CALL_LOG", "android.permission.ADD_VOICEMAIL", "android.permission.USE_SIP",
            "android.permission.PROCESS_OUTGOING_CALLS"},
        {"SENSORS", "android.permission.BODY_SENSORS"},
        {"SMS", "android.permission.SEND_SMS", "android.permission.RECEIVE_SMS", "android.permission.READ_SMS",
            "android.permission.RECEIVE_WAP_PUSH", "android.permission.RECEIVE_MMS"},
    };

    /** Permission names of one group, or null when the group is unknown. */
    static String[] permsOf(String group) {
        for (String[] g : GROUPS) {
            if (g[0].equals(group)) {
                String[] out = new String[g.length - 1];
                System.arraycopy(g, 1, out, 0, out.length);
                return out;
            }
        }
        return null;
    }

    private static int groupIndex(String perm) {
        for (int i = 0; i < GROUPS.length; i++) {
            for (int j = 1; j < GROUPS[i].length; j++) {
                if (GROUPS[i][j].equals(perm)) {
                    return i;
                }
            }
        }
        return -1;
    }

    /** One state per entry of GROUPS for this package. */
    static int[] states(PackageInfo pi) {
        int[] st = new int[GROUPS.length];
        if (pi == null || pi.requestedPermissions == null) {
            return st;
        }
        for (int i = 0; i < pi.requestedPermissions.length; i++) {
            int g = groupIndex(pi.requestedPermissions[i]);
            if (g < 0) {
                continue;
            }
            boolean granted = pi.requestedPermissionsFlags != null && i < pi.requestedPermissionsFlags.length
                && (pi.requestedPermissionsFlags[i] & PackageInfo.REQUESTED_PERMISSION_GRANTED) != 0;
            if (granted) {
                st[g] = 2;
            } else if (st[g] == 0) {
                st[g] = 1;
            }
        }
        return st;
    }

    static JSONObject statesJson(int[] st) throws Exception {
        JSONObject o = new JSONObject();
        for (int i = 0; i < GROUPS.length; i++) {
            o.put(GROUPS[i][0], st[i]);
        }
        return o;
    }

    /** {package: {GROUP: state}} for every installed package. */
    static String allJson(PackageManager pm) {
        JSONObject root = new JSONObject();
        try {
            for (PackageInfo pi : pm.getInstalledPackages(PackageManager.GET_PERMISSIONS)) {
                root.put(pi.packageName, statesJson(states(pi)));
            }
        } catch (Exception e) {
            return "{}";
        }
        return root.toString();
    }

    /** Declared permissions of the named group that this app asks for. */
    static String[] declared(PackageManager pm, String pkg, String group) {
        String[] all = permsOf(group);
        if (all == null) {
            return new String[0];
        }
        try {
            PackageInfo pi = pm.getPackageInfo(pkg, PackageManager.GET_PERMISSIONS);
            JSONArray hit = new JSONArray();
            if (pi.requestedPermissions != null) {
                for (String r : pi.requestedPermissions) {
                    for (String p : all) {
                        if (p.equals(r)) {
                            hit.put(p);
                        }
                    }
                }
            }
            String[] out = new String[hit.length()];
            for (int i = 0; i < out.length; i++) {
                out[i] = hit.getString(i);
            }
            return out;
        } catch (Exception e) {
            return new String[0];
        }
    }

    /** Current state (0/1/2) of one group, or -1 when the package can't be read. */
    static int stateOf(PackageManager pm, String pkg, String group) {
        try {
            int[] st = states(pm.getPackageInfo(pkg, PackageManager.GET_PERMISSIONS));
            for (int i = 0; i < GROUPS.length; i++) {
                if (GROUPS[i][0].equals(group)) {
                    return st[i];
                }
            }
        } catch (Exception e) {
            // fall through
        }
        return -1;
    }

    /** Facts for the "See Details" panel. */
    static String detailsJson(PackageManager pm, String pkg) {
        JSONObject o = new JSONObject();
        try {
            PackageInfo pi = pm.getPackageInfo(pkg, PackageManager.GET_PERMISSIONS);
            ApplicationInfo ai = pi.applicationInfo;
            o.put("package", pkg);
            o.put("name", String.valueOf(pm.getApplicationLabel(ai)));
            o.put("version", pi.versionName == null ? "" : pi.versionName);
            o.put("version_code", pi.versionCode);
            o.put("first_install", pi.firstInstallTime);
            o.put("last_update", pi.lastUpdateTime);
            o.put("system", (ai.flags & ApplicationInfo.FLAG_SYSTEM) != 0);
            o.put("updated_system", (ai.flags & ApplicationInfo.FLAG_UPDATED_SYSTEM_APP) != 0);
            o.put("enabled", ai.enabled);
            o.put("target_sdk", ai.targetSdkVersion);
            o.put("min_sdk", ai.minSdkVersion);
            String inst = pm.getInstallerPackageName(pkg);
            o.put("installer", inst == null ? "" : inst);
            long size = 0;
            if (ai.sourceDir != null) {
                size = new File(ai.sourceDir).length();
            }
            o.put("apk_bytes", size);
            o.put("permissions_total", pi.requestedPermissions == null ? 0 : pi.requestedPermissions.length);
            o.put("groups", statesJson(states(pi)));
            o.put("ok", true);
        } catch (Exception e) {
            try {
                o.put("ok", false);
            } catch (Exception ignored) {
                // nothing
            }
        }
        return o.toString();
    }
}
