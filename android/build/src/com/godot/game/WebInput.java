package com.godot.game;

import android.os.SystemClock;
import android.view.InputDevice;
import android.view.KeyCharacterMap;
import android.view.KeyEvent;
import android.view.MotionEvent;
import android.view.View;

/**
 * Turns the Go pointer into events a WebView understands. Three kinds: a finger (touch: drag = scroll, tap = click),
 * a mouse (hover, buttons, text selection) and a wheel. Keys go in as real KeyEvents so pages see keydown / keyup.
 * All methods run on the UI thread. COMPILES against API 25. Never run on a Go.
 */
class WebInput {
    private long downTime = 0;
    private boolean touching = false;
    private boolean mouseDown = false;

    /** action: 0 = down, 1 = up, 2 = move. A finger. */
    void touch(View v, int x, int y, int action) {
        if (v == null) {
            return;
        }
        long now = SystemClock.uptimeMillis();
        int a;
        if (action == 0) {
            downTime = now;
            touching = true;
            a = MotionEvent.ACTION_DOWN;
        } else if (action == 1) {
            if (!touching) {
                return;
            }
            touching = false;
            a = MotionEvent.ACTION_UP;
        } else {
            if (!touching) {
                return;
            }
            a = MotionEvent.ACTION_MOVE;
        }
        MotionEvent e = MotionEvent.obtain(downTime, now, a, x, y, 0);
        v.dispatchTouchEvent(e);
        e.recycle();
    }

    /** action: 0 = button down, 1 = button up, 2 = drag (button held), 3 = hover (no button). buttons: 1 = primary, 2 = secondary, 4 = middle. */
    void mouse(View v, int x, int y, int action, int buttons) {
        if (v == null) {
            return;
        }
        long now = SystemClock.uptimeMillis();
        int a;
        int state = buttons;
        if (action == 0) {
            downTime = now;
            mouseDown = true;
            a = MotionEvent.ACTION_DOWN;
        } else if (action == 1) {
            a = MotionEvent.ACTION_UP;
            state = 0;
        } else if (action == 2) {
            if (!mouseDown) {
                return;
            }
            a = MotionEvent.ACTION_MOVE;
        } else {
            a = MotionEvent.ACTION_HOVER_MOVE;
            state = 0;
        }
        MotionEvent e = pointerEvent(downTime == 0 ? now : downTime, now, a, x, y, state, 0f, 0f);
        if (action == 3) {
            v.dispatchGenericMotionEvent(e);
        } else {
            v.dispatchTouchEvent(e);
        }
        e.recycle();
        if (action == 1) {
            mouseDown = false;
        }
    }

    /** a wheel turn at (x, y): dy > 0 scrolls the page down (in "clicks"; 1.0 is about three lines) */
    void wheel(View v, int x, int y, float dx, float dy) {
        if (v == null) {
            return;
        }
        long now = SystemClock.uptimeMillis();
        // Android's AXIS_VSCROLL is positive for "up", so flip.
        MotionEvent e = pointerEvent(now, now, MotionEvent.ACTION_SCROLL, x, y, 0, dx, -dy);
        v.dispatchGenericMotionEvent(e);
        e.recycle();
    }

    private MotionEvent pointerEvent(long down, long now, int action, int x, int y, int buttons, float hscroll, float vscroll) {
        MotionEvent.PointerProperties[] props = new MotionEvent.PointerProperties[1];
        props[0] = new MotionEvent.PointerProperties();
        props[0].id = 0;
        props[0].toolType = MotionEvent.TOOL_TYPE_MOUSE;
        MotionEvent.PointerCoords[] coords = new MotionEvent.PointerCoords[1];
        coords[0] = new MotionEvent.PointerCoords();
        coords[0].x = x;
        coords[0].y = y;
        coords[0].pressure = 1f;
        coords[0].size = 1f;
        if (action == MotionEvent.ACTION_SCROLL) {
            coords[0].setAxisValue(MotionEvent.AXIS_HSCROLL, hscroll);
            coords[0].setAxisValue(MotionEvent.AXIS_VSCROLL, vscroll);
        }
        return MotionEvent.obtain(down, now, action, 1, props, coords, 0, buttons, 1f, 1f, 0, 0, InputDevice.SOURCE_MOUSE, 0);
    }

    /** action: 0 = down, 1 = up. keyCode is an Android KEYCODE_*. */
    void key(View v, int keyCode, int action) {
        if (v == null) {
            return;
        }
        long now = SystemClock.uptimeMillis();
        v.dispatchKeyEvent(new KeyEvent(now, now, action == 0 ? KeyEvent.ACTION_DOWN : KeyEvent.ACTION_UP, keyCode, 0));
    }

    /**
     * Types text as real key events (so keydown / keypress / keyup and canvas apps work). Returns the characters it could
     * NOT map to key events; the caller inserts those with JavaScript.
     */
    String typeChars(View v, String text) {
        if (v == null || text == null) {
            return "";
        }
        KeyCharacterMap map = KeyCharacterMap.load(KeyCharacterMap.VIRTUAL_KEYBOARD);
        StringBuilder rest = new StringBuilder();
        for (int i = 0; i < text.length(); i++) {
            char c = text.charAt(i);
            KeyEvent[] ev = map.getEvents(new char[] {c});
            if (ev == null || ev.length == 0) {
                rest.append(c);
                continue;
            }
            for (KeyEvent k : ev) {
                v.dispatchKeyEvent(k);
            }
        }
        return rest.toString();
    }
}
