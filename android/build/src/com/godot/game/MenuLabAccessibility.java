package com.godot.game;

import android.accessibilityservice.AccessibilityService;
import android.content.Intent;
import android.view.KeyEvent;
import android.view.accessibility.AccessibilityEvent;

/**
 * Stage YZ.5: OPTIONAL and OFF until the owner switches it on from a PC (adb shell settings put secure enabled_accessibility_services ...).
 * It only LOGS: which window/activity came to the front (package and class, which also shows system dialogs) and which key events the
 * system hands to accessibility services while another app is in front. It always returns false from onKeyEvent, so it never
 * consumes or delays a button. If volume or Back events show up here while a VR app is running, that is a second trigger source;
 * if only some do, the log shows which. It does not read screen content (canRetrieveWindowContent is off).
 */
public class MenuLabAccessibility extends AccessibilityService {
    private long lastVolTs = 0;
    private final VolumePattern pat = new VolumePattern(4, 2500L);

    @Override
    protected void onServiceConnected() {
        super.onServiceConnected();
        MenuLab.log(this, "a11y", "accessibility probe connected");
    }

    @Override
    public void onAccessibilityEvent(AccessibilityEvent e) {
        try {
            if (e != null && e.getEventType() == AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED) {
                MenuLab.log(this, "a11y", "window: " + e.getPackageName() + " / " + e.getClassName());
            }
        } catch (Throwable ignored) {
        }
    }

    @Override
    protected boolean onKeyEvent(KeyEvent k) {
        try {
            MenuLab.log(this, "a11y", "key " + KeyEvent.keyCodeToString(k.getKeyCode()) + (k.getAction() == KeyEvent.ACTION_DOWN ? " down" : " up")
                    + " repeat " + k.getRepeatCount() + " device " + k.getDeviceId() + " source 0x" + Integer.toHexString(k.getSource()) + " flags 0x" + Integer.toHexString(k.getFlags()));
            if (k.getAction() == KeyEvent.ACTION_DOWN && k.getRepeatCount() == 0
                    && (k.getKeyCode() == KeyEvent.KEYCODE_VOLUME_UP || k.getKeyCode() == KeyEvent.KEYCODE_VOLUME_DOWN)
                    && MenuLab.flag(this, "trig_a11y", false)) {
                int dir = k.getKeyCode() == KeyEvent.KEYCODE_VOLUME_UP ? 1 : -1;
                if (pat.feed(System.currentTimeMillis(), dir)) {
                    Intent i = new Intent(this, MenuLabService.class);
                    i.setAction(MenuLabService.A_TRIGGER);
                    i.putExtra("source", "volume keys (accessibility)");
                    startService(i);
                }
            }
        } catch (Throwable ignored) {
        }
        return false;   // never consume a key
    }

    @Override
    public void onInterrupt() {
    }
}
