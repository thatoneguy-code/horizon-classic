/*************************************************************************/
/*  GodotApp.java                                                        */
/*************************************************************************/
package com.godot.game;

import android.content.Intent;
import android.os.Bundle;
import android.util.Log;
import android.view.KeyEvent;
import android.view.WindowManager;

import org.godotengine.godot.Godot;

/**
 * Captures Oculus Go volume rocker. dispatchKeyEvent is primary;
 * onKeyDown/Up are backup when keys only arrive there.
 * Also re-asserts this activity after Oculus/Home transitions (black screen fix).
 */
public class GodotApp extends Godot {
    private static final String TAG = "GodotApp";

    /** Stage YX.3: true while OldUI-Go is the activity in front (read by the boot helper and the return watcher) */
    private static volatile boolean resumedFlag = false;

    static boolean isResumed() {
        return resumedFlag;
    }

    @Override
    public void onPause() {
        resumedFlag = false;
        labLog("onPause");
        super.onPause();
    }

    /** Stage YZ.5: lifecycle lines for the Menu Lab log (only while the probe service is running) */
    private void labLog(String what) {
        try {
            if (MenuLab.flag(this, "running", false)) {
                MenuLab.log(this, "activity", "OldUI-Go " + what);
            }
        } catch (Throwable ignored) {
        }
    }

    @Override
    public void onWindowFocusChanged(boolean hasFocus) {
        super.onWindowFocusChanged(hasFocus);
        labLog("window focus " + (hasFocus ? "GAINED" : "LOST"));
    }

    @Override
    public void onStop() {
        labLog("onStop");
        super.onStop();
    }

    private long lastHandledDownTime = -1L;
    private long lastHandledUpTime = -1L;
    private int lastHandledDownCode = -1;
    private int lastHandledUpCode = -1;

    @Override
    public void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        MenuLab.set(this, "task_id", String.valueOf(getTaskId()));
    }

    @Override
    public void onNewIntent(Intent intent) {
        super.onNewIntent(intent);
        setIntent(intent);
        Log.i(TAG, "onNewIntent action=" + (intent != null ? intent.getAction() : "null"));
    }

    @Override
    public void onResume() {
        super.onResume();
        resumedFlag = true;
        Log.i(TAG, "onResume");
        labLog("onResume");
        // Do NOT startActivity(HOME) here — it loops with onNewIntent/onResume and black-screens.
        try {
            getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        } catch (Exception e) {
            Log.w(TAG, "onResume keep-screen-on failed", e);
        }
    }

    @Override
    public boolean dispatchKeyEvent(KeyEvent event) {
        if (tryHandleVolume(event)) {
            return true;
        }
        return super.dispatchKeyEvent(event);
    }

    @Override
    public boolean onKeyDown(int keyCode, KeyEvent event) {
        if (isVolumeKey(keyCode) && tryHandleVolume(event)) {
            return true;
        }
        return super.onKeyDown(keyCode, event);
    }

    @Override
    public boolean onKeyUp(int keyCode, KeyEvent event) {
        if (isVolumeKey(keyCode) && tryHandleVolume(event)) {
            return true;
        }
        return super.onKeyUp(keyCode, event);
    }

    private static boolean isVolumeKey(int keyCode) {
        return keyCode == KeyEvent.KEYCODE_VOLUME_UP
                || keyCode == KeyEvent.KEYCODE_VOLUME_DOWN;
    }

    private boolean tryHandleVolume(KeyEvent event) {
        if (!isVolumeKey(event.getKeyCode())) {
            return false;
        }

        VolumeKeyPlugin plugin = VolumeKeyPlugin.getInstance();
        if (plugin == null) {
            Log.w(TAG, "VolumeKeyPlugin null key=" + event.getKeyCode());
            return false;
        }

        int keyCode = event.getKeyCode();
        int action = event.getAction();
        long eventTime = event.getEventTime();

        // Same KeyEvent can arrive via dispatchKeyEvent and onKeyDown/Up — dedupe by time+code
        if (action == KeyEvent.ACTION_DOWN) {
            if (keyCode == lastHandledDownCode && eventTime == lastHandledDownTime) {
                return plugin.shouldConsumeVolumeKeys();
            }
            lastHandledDownCode = keyCode;
            lastHandledDownTime = eventTime;
        } else if (action == KeyEvent.ACTION_UP) {
            if (keyCode == lastHandledUpCode && eventTime == lastHandledUpTime) {
                return plugin.shouldConsumeVolumeKeys();
            }
            lastHandledUpCode = keyCode;
            lastHandledUpTime = eventTime;
        }

        boolean consumed = plugin.handleVolumeKeyEvent(event);
        Log.i(TAG, "volume keyCode=" + keyCode
                + " action=" + action
                + " repeat=" + event.getRepeatCount()
                + " consumed=" + consumed);
        return consumed;
    }
}
