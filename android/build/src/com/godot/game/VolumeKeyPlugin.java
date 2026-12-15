package com.godot.game;

import android.app.Activity;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.media.AudioManager;
import android.util.Log;
import android.view.KeyEvent;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;

import java.util.Arrays;
import java.util.HashSet;
import java.util.List;
import java.util.Set;

/**
 * Oculus Go routes the HMD volume rocker through VrApi InputHooks, which
 * often swallows Activity KeyEvents ("Ignoring Injected Event"). The reliable
 * signal on-device is android.media.VOLUME_CHANGED_ACTION.
 *
 * We still handle KeyEvent for adb / non-VR paths, with dedupe against the
 * broadcast so each physical click fires once.
 */
public class VolumeKeyPlugin extends GodotPlugin {
    private static final String TAG = "VolumeKeyPlugin";
    private static final String VOLUME_CHANGED_ACTION = "android.media.VOLUME_CHANGED_ACTION";
    private static final String EXTRA_VOLUME_STREAM_TYPE = "android.media.EXTRA_VOLUME_STREAM_TYPE";
    private static final String EXTRA_VOLUME_STREAM_VALUE = "android.media.EXTRA_VOLUME_STREAM_VALUE";
    private static final String EXTRA_PREV_VOLUME_STREAM_VALUE = "android.media.EXTRA_PREV_VOLUME_STREAM_VALUE";

    private static VolumeKeyPlugin instance;

    private Activity activity;
    private boolean consumeVolumeKeys = false;
    private AudioManager audioManager;
    private int lastMusicVolume = -1;
    /** Volume restored when unmuting (0 means "was silent / unknown"). */
    private int volumeBeforeMute = 8;
    private boolean muted = false;
    private long lastBroadcastEmitMs = 0L;
    private long lastKeyEmitMs = 0L;
    private static final long DEDUPE_MS = 350L;

    private boolean volumeUpDown = false;
    private boolean volumeDownDown = false;
    private boolean ignoringSelfVolumeChange = false;

    private final BroadcastReceiver volumeReceiver = new BroadcastReceiver() {
        @Override
        public void onReceive(Context context, Intent intent) {
            if (intent == null || !VOLUME_CHANGED_ACTION.equals(intent.getAction())) {
                return;
            }
            if (!consumeVolumeKeys) {
                return;
            }
            if (ignoringSelfVolumeChange) {
                return;
            }

            int stream = intent.getIntExtra(EXTRA_VOLUME_STREAM_TYPE, -1);
            // Oculus Go typically changes STREAM_MUSIC for the HMD rocker
            if (stream != AudioManager.STREAM_MUSIC && stream != AudioManager.STREAM_SYSTEM) {
                return;
            }

            int prev = intent.getIntExtra(EXTRA_PREV_VOLUME_STREAM_VALUE, -1);
            int curr = intent.getIntExtra(EXTRA_VOLUME_STREAM_VALUE, -1);
            if (curr < 0) {
                return;
            }
            if (prev < 0 && lastMusicVolume >= 0) {
                prev = lastMusicVolume;
            }
            lastMusicVolume = curr;
            if (prev < 0 || prev == curr) {
                return;
            }

            long now = System.currentTimeMillis();
            if (now - lastKeyEmitMs < DEDUPE_MS) {
                // KeyEvent path already handled this click
                return;
            }
            if (now - lastBroadcastEmitMs < DEDUPE_MS) {
                return;
            }
            lastBroadcastEmitMs = now;

            if (curr > prev) {
                Log.i(TAG, "VOLUME_CHANGED up " + prev + "→" + curr + " (broadcast)");
                emitSignal("volume_up_short");
            } else {
                Log.i(TAG, "VOLUME_CHANGED down " + prev + "→" + curr + " (broadcast)");
                emitSignal("volume_down_short");
            }
            // Keep headroom so the next rocker click still produces a change event
            nudgeVolumeAwayFromEdges(curr);
        }
    };

    public static VolumeKeyPlugin getInstance() {
        return instance;
    }

    public VolumeKeyPlugin(Godot godot) {
        super(godot);
        instance = this;
        this.activity = getActivity();
        Log.i(TAG, "VolumeKeyPlugin constructed");
    }

    @Override
    public String getPluginName() {
        return "VolumeKeyPlugin";
    }

    @Override
    public List<String> getPluginMethods() {
        return Arrays.asList(
                "setConsumeVolumeKeys",
                "getMusicVolume",
                "getMusicVolumeMax",
                "setMusicVolume",
                "adjustMusicVolume",
                "isMusicMuted",
                "toggleMusicMute",
                "setMusicMuted",
                "setMusicVolumePercent"
        );
    }

    @Override
    public Set<SignalInfo> getPluginSignals() {
        Set<SignalInfo> signals = new HashSet<>();
        signals.add(new SignalInfo("volume_up_pressed"));
        signals.add(new SignalInfo("volume_up_released"));
        signals.add(new SignalInfo("volume_down_pressed"));
        signals.add(new SignalInfo("volume_down_released"));
        // Instant short-press (broadcast path / when release never arrives)
        signals.add(new SignalInfo("volume_up_short"));
        signals.add(new SignalInfo("volume_down_short"));
        return signals;
    }

    @Override
    public void onMainResume() {
        super.onMainResume();
        registerVolumeReceiver();
        syncVolumeBaseline();
    }

    @Override
    public void onMainPause() {
        unregisterVolumeReceiver();
        super.onMainPause();
    }

    public void setConsumeVolumeKeys(boolean consume) {
        this.consumeVolumeKeys = consume;
        Log.i(TAG, "setConsumeVolumeKeys=" + consume);
        if (consume) {
            registerVolumeReceiver();
            syncVolumeBaseline();
        }
    }

    public boolean shouldConsumeVolumeKeys() {
        return consumeVolumeKeys;
    }

    private AudioManager ensureAudioManager() {
        if (activity == null) {
            activity = getActivity();
        }
        if (activity == null) {
            return null;
        }
        if (audioManager == null) {
            audioManager = (AudioManager) activity.getSystemService(Context.AUDIO_SERVICE);
        }
        return audioManager;
    }

    /** Current STREAM_MUSIC index (what the HMD rocker normally changes). */
    public int getMusicVolume() {
        AudioManager am = ensureAudioManager();
        if (am == null) {
            return 0;
        }
        return am.getStreamVolume(AudioManager.STREAM_MUSIC);
    }

    public int getMusicVolumeMax() {
        AudioManager am = ensureAudioManager();
        if (am == null) {
            return 15;
        }
        return am.getStreamMaxVolume(AudioManager.STREAM_MUSIC);
    }

    public void setMusicVolume(int index) {
        AudioManager am = ensureAudioManager();
        if (am == null) {
            return;
        }
        int max = am.getStreamMaxVolume(AudioManager.STREAM_MUSIC);
        int clamped = Math.max(0, Math.min(max, index));
        ignoringSelfVolumeChange = true;
        am.setStreamVolume(AudioManager.STREAM_MUSIC, clamped, 0);
        lastMusicVolume = clamped;
        ignoringSelfVolumeChange = false;
        Log.i(TAG, "setMusicVolume=" + clamped + "/" + max);
    }

    /** direction: negative = lower, positive = raise (one step). */
    public void adjustMusicVolume(int direction) {
        AudioManager am = ensureAudioManager();
        if (am == null) {
            return;
        }
        if (muted && direction > 0) {
            // Raising volume while muted → unmute first
            setMusicMuted(false);
            return;
        }
        int adj = direction >= 0
                ? AudioManager.ADJUST_RAISE
                : AudioManager.ADJUST_LOWER;
        ignoringSelfVolumeChange = true;
        am.adjustStreamVolume(AudioManager.STREAM_MUSIC, adj, 0);
        lastMusicVolume = am.getStreamVolume(AudioManager.STREAM_MUSIC);
        ignoringSelfVolumeChange = false;
        if (lastMusicVolume > 0) {
            muted = false;
            volumeBeforeMute = lastMusicVolume;
        } else {
            muted = true;
        }
        Log.i(TAG, "adjustMusicVolume dir=" + direction + " now=" + lastMusicVolume);
    }

    public boolean isMusicMuted() {
        if (muted) {
            return true;
        }
        return getMusicVolume() <= 0;
    }

    public boolean toggleMusicMute() {
        boolean nowMuted = !isMusicMuted();
        setMusicMuted(nowMuted);
        return nowMuted;
    }

    public void setMusicMuted(boolean wantMute) {
        AudioManager am = ensureAudioManager();
        if (am == null) {
            return;
        }
        int cur = am.getStreamVolume(AudioManager.STREAM_MUSIC);
        if (wantMute) {
            if (cur > 0) {
                volumeBeforeMute = cur;
            }
            muted = true;
            setMusicVolume(0);
            Log.i(TAG, "Muted (restore=" + volumeBeforeMute + ")");
        } else {
            muted = false;
            int restore = volumeBeforeMute > 0 ? volumeBeforeMute : Math.max(1, am.getStreamMaxVolume(AudioManager.STREAM_MUSIC) / 2);
            setMusicVolume(restore);
            Log.i(TAG, "Unmuted → " + restore);
        }
    }

    /** percent: 0..100 of STREAM_MUSIC max. Clears mute if percent > 0. */
    public void setMusicVolumePercent(int percent) {
        AudioManager am = ensureAudioManager();
        if (am == null) {
            return;
        }
        int max = Math.max(1, am.getStreamMaxVolume(AudioManager.STREAM_MUSIC));
        int p = Math.max(0, Math.min(100, percent));
        int index = (int) Math.round(max * (p / 100.0));
        if (p > 0 && index < 1) {
            index = 1;
        }
        muted = index <= 0;
        if (index > 0) {
            volumeBeforeMute = index;
        }
        setMusicVolume(index);
        Log.i(TAG, "setMusicVolumePercent=" + p + "% → " + index + "/" + max);
    }

    private void syncVolumeBaseline() {
        try {
            if (activity == null) {
                activity = getActivity();
            }
            if (activity == null) {
                return;
            }
            if (audioManager == null) {
                audioManager = (AudioManager) activity.getSystemService(Context.AUDIO_SERVICE);
            }
            if (audioManager != null) {
                lastMusicVolume = audioManager.getStreamVolume(AudioManager.STREAM_MUSIC);
            }
        } catch (Exception e) {
            Log.w(TAG, "syncVolumeBaseline failed", e);
        }
    }

    private void registerVolumeReceiver() {
        if (activity == null) {
            activity = getActivity();
        }
        if (activity == null) {
            return;
        }
        try {
            activity.unregisterReceiver(volumeReceiver);
        } catch (Exception ignored) {
        }
        try {
            IntentFilter filter = new IntentFilter(VOLUME_CHANGED_ACTION);
            activity.registerReceiver(volumeReceiver, filter);
            Log.i(TAG, "VOLUME_CHANGED_ACTION receiver registered");
        } catch (Exception e) {
            Log.e(TAG, "registerReceiver failed", e);
        }
    }

    private void unregisterVolumeReceiver() {
        if (activity == null) {
            return;
        }
        try {
            activity.unregisterReceiver(volumeReceiver);
        } catch (Exception ignored) {
        }
    }

    private void nudgeVolumeAwayFromEdges(int curr) {
        try {
            if (audioManager == null && activity != null) {
                audioManager = (AudioManager) activity.getSystemService(Context.AUDIO_SERVICE);
            }
            if (audioManager == null) {
                return;
            }
            int max = audioManager.getStreamMaxVolume(AudioManager.STREAM_MUSIC);
            int target = curr;
            if (curr >= max) {
                target = Math.max(0, max - 1);
            } else if (curr <= 0) {
                target = Math.min(max, 1);
            } else {
                return;
            }
            ignoringSelfVolumeChange = true;
            audioManager.setStreamVolume(AudioManager.STREAM_MUSIC, target, 0);
            lastMusicVolume = target;
            // Clear flag shortly after; broadcast is synchronous on many devices
            ignoringSelfVolumeChange = false;
        } catch (Exception e) {
            ignoringSelfVolumeChange = false;
            Log.w(TAG, "nudgeVolumeAwayFromEdges failed", e);
        }
    }

    /**
     * Called from GodotApp.dispatchKeyEvent / onKeyDown / onKeyUp.
     * Returns true if the event was consumed.
     */
    public boolean handleVolumeKeyEvent(KeyEvent event) {
        int keyCode = event.getKeyCode();
        if (keyCode != KeyEvent.KEYCODE_VOLUME_UP && keyCode != KeyEvent.KEYCODE_VOLUME_DOWN) {
            return false;
        }

        int action = event.getAction();
        boolean isUp = keyCode == KeyEvent.KEYCODE_VOLUME_UP;

        if (action == KeyEvent.ACTION_DOWN) {
            if (event.getRepeatCount() > 0) {
                return consumeVolumeKeys;
            }
            if (isUp) {
                if (!volumeUpDown) {
                    volumeUpDown = true;
                    lastKeyEmitMs = System.currentTimeMillis();
                    Log.i(TAG, "VOLUME_UP pressed (KeyEvent)");
                    emitSignal("volume_up_pressed");
                }
            } else {
                if (!volumeDownDown) {
                    volumeDownDown = true;
                    lastKeyEmitMs = System.currentTimeMillis();
                    Log.i(TAG, "VOLUME_DOWN pressed (KeyEvent)");
                    emitSignal("volume_down_pressed");
                }
            }
        } else if (action == KeyEvent.ACTION_UP) {
            if (isUp) {
                if (volumeUpDown) {
                    volumeUpDown = false;
                    Log.i(TAG, "VOLUME_UP released (KeyEvent)");
                    emitSignal("volume_up_released");
                }
            } else {
                if (volumeDownDown) {
                    volumeDownDown = false;
                    Log.i(TAG, "VOLUME_DOWN released (KeyEvent)");
                    emitSignal("volume_down_released");
                }
            }
        }

        return consumeVolumeKeys;
    }
}
