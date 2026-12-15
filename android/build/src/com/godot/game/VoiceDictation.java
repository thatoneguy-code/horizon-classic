package com.godot.game;

import android.app.Activity;
import android.media.AudioFormat;
import android.media.AudioRecord;
import android.media.MediaRecorder;
import android.os.Environment;
import java.io.BufferedInputStream;
import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.lang.reflect.Method;
import java.net.HttpURLConnection;
import java.net.URL;
import java.util.zip.ZipEntry;
import java.util.zip.ZipInputStream;
import org.json.JSONObject;

/**
 * Stage Z.6 voice typing for the on-screen keyboard. The Go has no Android speech service, so this uses the Vosk offline
 * recognizer (Apache 2.0, https://alphacephei.com/vosk): everything is recognised on the headset, no audio leaves it.
 * - The Vosk library is reached through reflection, so this file compiles and the app runs even in a build without it
 *   (status "nolib"). The library is added by android/build/build.gradle when gradle.properties says oldui_voice=true.
 * - The small English model (about 40 MB) is NOT in the app: the person starts a one-time download from the keyboard, and it
 *   is unpacked to /sdcard/OldUI-Go/voice/model. A model folder put there by hand works too.
 * - The microphone is read with plain AudioRecord (the same way as MicTest); anything not 16 kHz is averaged down to 16 kHz.
 * Only Strings cross the Godot bridge. Written on a PC without a headset: NOT tested on a Go.
 */
final class VoiceDictation {
    /** language code (the keyboard's layout id) -> small Vosk model zip name. Names from the Vosk model list; not tested on a Go. */
    private static final String[][] MODELS = {
        {"en", "vosk-model-small-en-us-0.15"}, {"es", "vosk-model-small-es-0.42"}, {"fr", "vosk-model-small-fr-0.22"},
        {"de", "vosk-model-small-de-0.15"}, {"it", "vosk-model-small-it-0.22"}, {"pt", "vosk-model-small-pt-0.3"},
        {"nl", "vosk-model-small-nl-0.22"}, {"ru", "vosk-model-small-ru-0.22"}, {"tr", "vosk-model-small-tr-0.3"}
    };
    private volatile String lang = "en";

    private String modelName() {
        for (String[] m : MODELS) {
            if (m[0].equals(lang)) {
                return m[1];
            }
        }
        return MODELS[0][1];
    }

    private String[] modelUrls() {
        String n = modelName();
        return new String[] {
            "https://alphacephei.com/vosk/models/" + n + ".zip",
            "https://alphacephei.com/kaldi/models/" + n + ".zip",
            "https://huggingface.co/rhasspy/vosk-models/resolve/main/" + lang + "/" + n + ".zip"
        };
    }

    /** Switch the voice language (the keyboard layout). 1 = a model for it can be used, 0 = no voice model exists for it. */
    synchronized int setLang(String l) {
        boolean known = false;
        for (String[] m : MODELS) {
            if (m[0].equals(l)) {
                known = true;
            }
        }
        if (!known) {
            return 0;
        }
        if (!l.equals(lang) && !wantListen && !(worker != null && worker.isAlive())) {
            lang = l;
            closeModel();
            state = "";
            detail = "";
        }
        return lang.equals(l) ? 1 : 0;
    }

    private void closeModel() {
        if (model != null) {
            try {
                model.getClass().getMethod("close").invoke(model);
            } catch (Throwable t) {
                // the library frees it anyway when the app ends
            }
        }
        model = null;
    }
    private static final int[] RATES = {16000, 48000, 44100};
    private static final int[] SOURCES = {MediaRecorder.AudioSource.MIC, MediaRecorder.AudioSource.VOICE_RECOGNITION,
        MediaRecorder.AudioSource.CAMCORDER, MediaRecorder.AudioSource.DEFAULT};

    private final Activity activity;
    private volatile String state = "";          // "", downloading, loading, ready, listening, error
    private volatile String detail = "";
    private volatile int pct = 0;
    private volatile boolean wantListen = false;
    private volatile boolean cancel = false;
    private volatile String partial = "";
    private volatile float peak = 0f;
    private final StringBuilder finals = new StringBuilder();
    private Object model = null;
    private Thread worker = null;

    VoiceDictation(Activity a) {
        activity = a;
    }

    /** English keeps the folder of the first voice build (voice/model); the others get voice/model-<code>. */
    private File modelDir() {
        return new File(Environment.getExternalStorageDirectory(), "OldUI-Go/voice/" + (lang.equals("en") ? "model" : "model-" + lang));
    }

    private static boolean hasLib() {
        try {
            Class.forName("org.vosk.Model");
            return true;
        } catch (Throwable t) {
            return false;
        }
    }

    private boolean hasModel() {
        File d = modelDir();
        return new File(d, "am").isDirectory() || new File(d, "conf").isDirectory();
    }

    /** nolib / nomodel / downloading / loading / ready / listening / error | detail | percent | loudest level so far (0..1) */
    synchronized String status() {
        String s = state;
        if (s.equals("") || s.equals("error")) {
            if (!hasLib()) {
                s = "nolib";
            } else if (!hasModel()) {
                s = s.equals("error") ? "error" : "nomodel";
            } else if (s.equals("")) {
                s = model != null ? "ready" : "idle";
            }
        }
        return s + "|" + detail.replace('|', '/') + "|" + pct + "|" + String.format(java.util.Locale.US, "%.3f", peak);
    }

    synchronized String partial() {
        return partial;
    }

    /** Text recognised since the last call (finished phrases), then cleared. */
    synchronized String take() {
        String t = finals.toString();
        finals.setLength(0);
        return t;
    }

    // ---------------- model download ----------------
    synchronized void download() {
        if (worker != null && worker.isAlive()) {
            return;
        }
        state = "downloading";
        detail = "";
        pct = 0;
        cancel = false;
        worker = new Thread(new Runnable() {
            public void run() {
                doDownload();
            }
        }, "VoiceModelDownload");
        worker.start();
    }

    private void doDownload() {
        File root = new File(Environment.getExternalStorageDirectory(), "OldUI-Go/voice");
        File zip = new File(root, "model.zip.part");
        String fail = "";
        for (String u : modelUrls()) {
            try {
                root.mkdirs();
                HttpURLConnection c = (HttpURLConnection) new URL(u).openConnection();
                c.setConnectTimeout(15000);
                c.setReadTimeout(20000);
                if (c.getResponseCode() != 200) {
                    fail = "HTTP " + c.getResponseCode();
                    continue;
                }
                long total = c.getContentLengthLong();
                InputStream in = new BufferedInputStream(c.getInputStream());
                OutputStream out = new FileOutputStream(zip);
                byte[] buf = new byte[32768];
                long got = 0;
                int n;
                while ((n = in.read(buf)) > 0) {
                    if (cancel) {
                        break;
                    }
                    out.write(buf, 0, n);
                    got += n;
                    if (total > 0) {
                        pct = (int) (got * 90 / total);       // the last 10 % is unpacking
                    }
                }
                out.close();
                in.close();
                if (cancel) {
                    zip.delete();
                    state = "";
                    return;
                }
                unpack(zip, modelDir());
                zip.delete();
                pct = 100;
                state = "";
                detail = "";
                return;
            } catch (Throwable t) {
                fail = t.getClass().getSimpleName() + ": " + t.getMessage();
            }
        }
        zip.delete();
        state = "error";
        detail = "Download failed (" + fail + ")";
    }

    /** Unpacks the zip into dest, dropping the one top folder the zip has (vosk-model-small-en-us-0.15/). */
    private void unpack(File zip, File dest) throws Exception {
        deleteTree(dest);
        dest.mkdirs();
        String destPath = dest.getCanonicalPath() + File.separator;
        ZipInputStream zin = new ZipInputStream(new BufferedInputStream(new java.io.FileInputStream(zip)));
        try {
            ZipEntry e;
            byte[] buf = new byte[32768];
            while ((e = zin.getNextEntry()) != null) {
                String name = e.getName();
                int slash = name.indexOf('/');
                if (slash < 0) {
                    continue;
                }
                name = name.substring(slash + 1);
                if (name.length() == 0) {
                    continue;
                }
                File f = new File(dest, name);
                if (!f.getCanonicalPath().startsWith(destPath)) {
                    continue;                      // never write outside the model folder
                }
                if (e.isDirectory()) {
                    f.mkdirs();
                    continue;
                }
                f.getParentFile().mkdirs();
                OutputStream o = new FileOutputStream(f);
                int n;
                while ((n = zin.read(buf)) > 0) {
                    o.write(buf, 0, n);
                }
                o.close();
            }
        } finally {
            zin.close();
        }
    }

    private static void deleteTree(File f) {
        File[] kids = f.listFiles();
        if (kids != null) {
            for (File k : kids) {
                deleteTree(k);
            }
        }
        f.delete();
    }

    synchronized void deleteModel() {
        stop();
        closeModel();
        deleteTree(modelDir());
        state = "";
        detail = "";
    }

    // ---------------- listening ----------------
    /** "" = started (or loading the model first), otherwise why not. */
    synchronized String start() {
        if (!hasLib()) {
            return "This build has no voice engine";
        }
        if (!hasModel()) {
            return "No voice model yet";
        }
        if (wantListen) {
            return "";
        }
        wantListen = true;
        partial = "";
        peak = 0f;
        state = model == null ? "loading" : "listening";
        detail = "";
        worker = new Thread(new Runnable() {
            public void run() {
                listen();
            }
        }, "VoiceDictation");
        worker.start();
        return "";
    }

    synchronized void stop() {
        wantListen = false;
    }

    private void listen() {
        AudioRecord ar = null;
        Object rec = null;
        try {
            if (model == null) {
                Class<?> mc = Class.forName("org.vosk.Model");
                model = mc.getConstructor(String.class).newInstance(modelDir().getAbsolutePath());
            }
            Class<?> mc2 = Class.forName("org.vosk.Model");
            Class<?> rc = Class.forName("org.vosk.Recognizer");
            rec = rc.getConstructor(mc2, float.class).newInstance(model, 16000.0f);
            Method accept = rc.getMethod("acceptWaveForm", byte[].class, int.class);
            Method getResult = rc.getMethod("getResult");
            Method getPartial = rc.getMethod("getPartialResult");
            Method getFinal = rc.getMethod("getFinalResult");
            int rate = 0;
            for (int r : RATES) {
                for (int src : SOURCES) {
                    int min = AudioRecord.getMinBufferSize(r, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT);
                    if (min <= 0) {
                        continue;
                    }
                    AudioRecord t = null;
                    try {
                        t = new AudioRecord(src, r, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT, Math.max(min, r));
                        if (t.getState() == AudioRecord.STATE_INITIALIZED) {
                            t.startRecording();
                            if (t.getRecordingState() == AudioRecord.RECORDSTATE_RECORDING) {
                                ar = t;
                                rate = r;
                                break;
                            }
                        }
                        t.release();
                    } catch (Throwable e) {
                        if (t != null) {
                            try {
                                t.release();
                            } catch (Throwable ignore) {
                            }
                        }
                    }
                }
                if (ar != null) {
                    break;
                }
            }
            if (ar == null) {
                throw new RuntimeException("The microphone could not be opened");
            }
            state = "listening";
            double ratio = rate / 16000.0;
            double acc = 0;
            double accW = 0;
            short[] in = new short[rate / 10];
            byte[] out = new byte[(int) (in.length / ratio) * 2 + 16];
            long lastAudio = System.currentTimeMillis();
            while (wantListen) {
                int n = ar.read(in, 0, in.length);
                if (n <= 0) {
                    Thread.sleep(10);
                    continue;
                }
                int o = 0;
                for (int i = 0; i < n; i++) {
                    float lv = Math.abs(in[i]) / 32768f;
                    if (lv > peak) {
                        peak = lv;
                    }
                    double w = 1.0;
                    while (w > 0) {
                        double room = ratio - accW;
                        if (w < room) {
                            acc += in[i] * w;
                            accW += w;
                            w = 0;
                        } else {
                            acc += in[i] * room;
                            w -= room;
                            int v = (int) Math.round(acc / ratio);
                            if (o + 2 <= out.length) {
                                out[o++] = (byte) (v & 0xff);
                                out[o++] = (byte) ((v >> 8) & 0xff);
                            }
                            acc = 0;
                            accW = 0;
                        }
                    }
                }
                boolean finalPhrase = (Boolean) accept.invoke(rec, out, o);
                if (finalPhrase) {
                    addFinal(new JSONObject((String) getResult.invoke(rec)).optString("text", ""));
                    partial = "";
                    lastAudio = System.currentTimeMillis();
                } else {
                    String p = new JSONObject((String) getPartial.invoke(rec)).optString("partial", "");
                    partial = p;
                    if (p.length() > 0) {
                        lastAudio = System.currentTimeMillis();
                    }
                }
                if (System.currentTimeMillis() - lastAudio > 60000) {
                    break;                       // a minute of nothing: stop by itself
                }
            }
            addFinal(new JSONObject((String) getFinal.invoke(rec)).optString("text", ""));
            partial = "";
            state = "ready";
        } catch (Throwable t) {
            Throwable c = t.getCause() != null ? t.getCause() : t;
            state = "error";
            detail = c.getClass().getSimpleName() + ": " + c.getMessage();
        } finally {
            wantListen = false;
            if (ar != null) {
                try {
                    ar.stop();
                } catch (Throwable ignore) {
                }
                ar.release();
            }
            if (rec != null) {
                try {
                    rec.getClass().getMethod("close").invoke(rec);
                } catch (Throwable ignore) {
                }
            }
        }
    }

    private synchronized void addFinal(String t) {
        t = t == null ? "" : t.trim();
        if (t.length() > 0) {
            finals.append(t).append('\n');
        }
    }
}
