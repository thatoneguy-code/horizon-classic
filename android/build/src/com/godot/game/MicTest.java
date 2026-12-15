package com.godot.game;

import android.app.Activity;
import android.content.pm.PackageManager;
import android.media.AudioFormat;
import android.media.AudioRecord;
import android.media.MediaRecorder;
import android.os.Build;
import java.io.File;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.RandomAccessFile;

/**
 * Stage Z.4 microphone test. Plain android.media.AudioRecord (no speech service, no Meta SDK): records about 3 seconds from
 * the headset microphone, keeps the loudest and the average level, and writes the last recording as a 16 kHz mono .wav so
 * the person can pull it and listen. It answers one question: does the Go let this app read its microphone at all?
 * Only Strings, booleans and ints cross the Godot bridge.
 */
final class MicTest {
    private static final String PERM = "android.permission.RECORD_AUDIO";
    private static final int SECONDS = 3;
    // Z.5: many devices only open the microphone at their own native rate (44100 / 48000), so every rate is tried with every source
    private static final int[] RATES = {16000, 44100, 48000, 8000, 22050};
    private static final int[] SOURCES = {MediaRecorder.AudioSource.MIC, MediaRecorder.AudioSource.VOICE_RECOGNITION,
        MediaRecorder.AudioSource.CAMCORDER, MediaRecorder.AudioSource.VOICE_COMMUNICATION, MediaRecorder.AudioSource.DEFAULT, 9};
    private static final String[] SOURCE_NAMES = {"MIC", "VOICE_RECOGNITION", "CAMCORDER", "VOICE_COMMUNICATION", "DEFAULT", "UNPROCESSED"};

    private volatile boolean running = false;
    private volatile String state = "idle";      // idle / recording / done / error
    private volatile String source = "";
    private volatile String error = "";
    private volatile float peak = 0f;
    private volatile float rms = 0f;
    private volatile float now = 0f;             // level of the most recent block (0..1)
    private volatile int samples = 0;
    private volatile String wav = "";
    private volatile int rate = 16000;
    private volatile String diag = "";
    private final Activity activity;

    MicTest(Activity a) {
        activity = a;
    }

    boolean hasPermission() {
        if (Build.VERSION.SDK_INT < 23) {
            return true;
        }
        return activity.checkSelfPermission(PERM) == PackageManager.PERMISSION_GRANTED;
    }

    /** Shows Android's own permission question (the answer shows up in hasPermission()). */
    void askPermission() {
        if (Build.VERSION.SDK_INT >= 23 && !hasPermission()) {
            activity.runOnUiThread(new Runnable() {
                public void run() {
                    activity.requestPermissions(new String[]{PERM}, 4711);
                }
            });
        }
    }

    /** "" = started, otherwise why not. */
    String start() {
        if (running) {
            return "";
        }
        if (!hasPermission()) {
            return "no permission";
        }
        running = true;
        state = "recording";
        error = "";
        source = "";
        diag = "";
        peak = 0f;
        rms = 0f;
        now = 0f;
        samples = 0;
        wav = "";
        new Thread(new Runnable() {
            public void run() {
                record();
            }
        }, "MicTest").start();
        return "";
    }

    String status() {
        return state + "|" + source + "|" + String.format(java.util.Locale.US, "%.3f", peak) + "|"
            + String.format(java.util.Locale.US, "%.3f", rms) + "|"
            + String.format(java.util.Locale.US, "%.3f", now) + "|" + samples + "|" + wav + "|" + error.replace('|', '/') + "|" + diag.replace('|', '/');
    }

    private void record() {
        AudioRecord ar = null;
        try {
            StringBuilder log = new StringBuilder();
            log.append(environment());
            for (int ri = 0; ri < RATES.length && ar == null; ri++) {
                int min = AudioRecord.getMinBufferSize(RATES[ri], AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT);
                if (min <= 0) {
                    log.append(RATES[ri]).append("Hz: minBuffer=").append(min).append("\n");
                    continue;
                }
                for (int i = 0; i < SOURCES.length && ar == null; i++) {
                    AudioRecord t = null;
                    String res;
                    try {
                        t = new AudioRecord(SOURCES[i], RATES[ri], AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT, min * 4);
                        if (t.getState() != AudioRecord.STATE_INITIALIZED) {
                            res = "not initialised";
                        } else {
                            t.startRecording();
                            if (t.getRecordingState() == AudioRecord.RECORDSTATE_RECORDING) {
                                ar = t;
                                source = SOURCE_NAMES[i] + "@" + RATES[ri];
                                rate = RATES[ri];
                                res = "OK";
                            } else {
                                res = "would not start recording";
                            }
                        }
                    } catch (Throwable e) {
                        res = e.getClass().getSimpleName() + ": " + e.getMessage();
                    }
                    log.append(SOURCE_NAMES[i]).append("@").append(RATES[ri]).append(": ").append(res).append("\n");
                    if (ar == null && t != null) {
                        try {
                            t.release();
                        } catch (Throwable ignore) {
                        }
                    }
                }
            }
            diag = log.toString();
            saveLog(diag);
            if (ar == null) {
                throw new IOException("no microphone source would start; see /sdcard/OldUI-Go/mic-test-log.txt. First lines: "
                    + diag.replace('\n', ' ').trim());
            }
            short[] buf = new short[rate / 10];
            short[] all = new short[rate * SECONDS];
            int total = 0;
            double sum = 0;
            long end = System.currentTimeMillis() + SECONDS * 1000L + 300L;
            while (running && total < all.length && System.currentTimeMillis() < end) {
                int n = ar.read(buf, 0, buf.length);
                if (n <= 0) {
                    if (n < 0) {
                        throw new IOException("AudioRecord.read=" + n);
                    }
                    continue;
                }
                float blockPeak = 0f;
                for (int k = 0; k < n && total < all.length; k++) {
                    all[total++] = buf[k];
                    float v = Math.abs(buf[k]) / 32768f;
                    sum += (double) v * v;
                    if (v > blockPeak) {
                        blockPeak = v;
                    }
                }
                now = blockPeak;
                if (blockPeak > peak) {
                    peak = blockPeak;
                }
                samples = total;
                rms = total > 0 ? (float) Math.sqrt(sum / total) : 0f;
            }
            writeWav(all, total);
            state = "done";
        } catch (Throwable t) {
            error = t.getClass().getSimpleName() + ": " + t.getMessage();
            state = "error";
        } finally {
            if (ar != null) {
                try {
                    ar.stop();
                } catch (Throwable ignore) {
                }
                ar.release();
            }
            running = false;
        }
    }

    private void writeWav(short[] pcm, int n) {
        try {
            File dir = new File("/sdcard/OldUI-Go");
            dir.mkdirs();
            File f = new File(dir, "mic-test.wav");
            RandomAccessFile out = new RandomAccessFile(f, "rw");
            out.setLength(0);
            int bytes = n * 2;
            out.writeBytes("RIFF");
            out.writeInt(Integer.reverseBytes(36 + bytes));
            out.writeBytes("WAVEfmt ");
            out.writeInt(Integer.reverseBytes(16));
            out.writeShort(Short.reverseBytes((short) 1));
            out.writeShort(Short.reverseBytes((short) 1));
            out.writeInt(Integer.reverseBytes(rate));
            out.writeInt(Integer.reverseBytes(rate * 2));
            out.writeShort(Short.reverseBytes((short) 2));
            out.writeShort(Short.reverseBytes((short) 16));
            out.writeBytes("data");
            out.writeInt(Integer.reverseBytes(bytes));
            byte[] b = new byte[bytes];
            for (int i = 0; i < n; i++) {
                b[2 * i] = (byte) (pcm[i] & 0xff);
                b[2 * i + 1] = (byte) ((pcm[i] >> 8) & 0xff);
            }
            out.write(b);
            out.close();
            wav = f.getAbsolutePath();
        } catch (Throwable t) {
            wav = "";
            if (error.length() == 0) {
                error = "wav not saved: " + t.getMessage();
            }
        }
    }

    /** What Android says about the microphone, written at the top of the log so a failure can be explained. */
    private String environment() {
        StringBuilder b = new StringBuilder();
        b.append("Android ").append(Build.VERSION.RELEASE).append(" (API ").append(Build.VERSION.SDK_INT).append("), ")
            .append(Build.MANUFACTURER).append(" ").append(Build.MODEL).append("\n");
        try {
            b.append("microphone feature: ").append(activity.getPackageManager().hasSystemFeature(PackageManager.FEATURE_MICROPHONE)).append("\n");
        } catch (Throwable e) {
            b.append("microphone feature: ?\n");
        }
        b.append("permission granted: ").append(hasPermission()).append("\n");
        try {
            android.app.AppOpsManager ops = (android.app.AppOpsManager) activity.getSystemService(android.content.Context.APP_OPS_SERVICE);
            int mode = ops.checkOpNoThrow("android:record_audio", android.os.Process.myUid(), activity.getPackageName());
            b.append("app-op record_audio: ").append(mode == android.app.AppOpsManager.MODE_ALLOWED ? "allowed"
                : (mode == android.app.AppOpsManager.MODE_IGNORED ? "IGNORED (blocked by the system)"
                : (mode == android.app.AppOpsManager.MODE_ERRORED ? "ERRORED" : "mode " + mode))).append("\n");
        } catch (Throwable e) {
            b.append("app-op record_audio: ").append(e.getClass().getSimpleName()).append("\n");
        }
        try {
            android.media.AudioManager am = (android.media.AudioManager) activity.getSystemService(android.content.Context.AUDIO_SERVICE);
            b.append("mic muted: ").append(am.isMicrophoneMute()).append(", audio mode: ").append(am.getMode()).append("\n");
        } catch (Throwable e) {
            b.append("audio manager: ").append(e.getClass().getSimpleName()).append("\n");
        }
        return b.toString();
    }

    private void saveLog(String text) {
        try {
            File dir = new File("/sdcard/OldUI-Go");
            dir.mkdirs();
            FileOutputStream o = new FileOutputStream(new File(dir, "mic-test-log.txt"));
            o.write(text.getBytes("UTF-8"));
            o.close();
        } catch (Throwable ignore) {
        }
    }

    void stop() {
        running = false;
    }
}
