package com.godot.game;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.util.Log;

/**
 * Launches the launcher after device boot when installed as HOME / kiosk.
 * Does not disable Oculus VrShell — that breaks the Go compositor.
 */
public class BootCompletedReceiver extends BroadcastReceiver {
    private static final String TAG = "BootCompletedReceiver";

    @Override
    public void onReceive(Context context, Intent intent) {
        if (intent == null || intent.getAction() == null) {
            return;
        }
        String action = intent.getAction();
        if (!Intent.ACTION_BOOT_COMPLETED.equals(action)
                && !"android.intent.action.QUICKBOOT_POWERON".equals(action)
                && !"com.htc.intent.action.QUICKBOOT_POWERON".equals(action)) {
            return;
        }

        Log.i(TAG, "Boot completed");
        // Stage YX.3: remember that Android really delivered the broadcast (shown in Settings), then follow the option
        try {
            android.content.SharedPreferences p = AutoReturn.prefs(context);
            p.edit().putLong("last_boot", System.currentTimeMillis()).putInt("boot_count", p.getInt("boot_count", 0) + 1).apply();
            if (!AutoReturn.startupOn(context)) {
                AutoReturn.log(context, "boot broadcast received; start-at-boot is off, leaving the stock home alone");
                return;
            }
            AutoReturn.log(context, "boot broadcast received; start-at-boot is on");
        } catch (Throwable t) {
            Log.w(TAG, "boot bookkeeping failed", t);
        }
        // Keep local adbd reachable so in-VR silent uninstall can talk to pm
        try {
            Runtime.getRuntime().exec(new String[]{"setprop", "persist.adb.tcp.port", "5555"});
            Runtime.getRuntime().exec(new String[]{"setprop", "service.adb.tcp.port", "5555"});
        } catch (Exception e) {
            Log.w(TAG, "Could not set adb tcp port", e);
        }
        // first try right away; the helper service then retries up to 3 times (the Go's own home can start after us and cover us)
        try {
            context.startActivity(AutoReturn.frontIntent(context));
        } catch (Exception e) {
            Log.e(TAG, "Failed to start launcher on boot", e);
            AutoReturn.log(context, "immediate launch at boot failed: " + e);
        }
        try {
            Intent s = new Intent(context, ReturnWatchService.class);
            s.setAction(ReturnWatchService.ACTION_BOOT);
            context.startService(s);
        } catch (Throwable t) {
            Log.w(TAG, "could not start the boot helper", t);
        }
    }
}
