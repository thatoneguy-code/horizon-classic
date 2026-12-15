package com.godot.game;

import android.content.Context;
import android.os.Environment;
import android.util.Log;

import java.io.BufferedReader;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.FileReader;
import java.io.IOException;
import java.io.InputStreamReader;
import java.text.SimpleDateFormat;
import java.util.ArrayList;
import java.util.Date;
import java.util.LinkedList;
import java.util.List;
import java.util.Locale;
import java.util.Properties;

/**
 * Stage YZ.5: shared helpers for the Menu Lab and the session menu. Everything here goes through FILES, because the probe service
 * runs in its own process (so it stays small and is less likely to be killed when a big VR app is in front) and Godot runs in
 * the main one.
 *   menulab.log      the readable diagnostic log (kept on /sdcard/OldUI-Go/ when that works, so it can be pulled with adb)
 *   menulab.cfg      options (key=value), read by the service
 *   menulab_pending  written when a trigger fired: which app was in front, when, why. Godot reads it when OldUI-Go comes back.
 */
final class MenuLab {
    private static final String TAG = "MenuLab";
    private static final long LOG_MAX_BYTES = 256L * 1024L;
    private static final Object LOCK = new Object();

    private MenuLab() {
    }

    static File dir(Context c) {
        try {
            if (Environment.MEDIA_MOUNTED.equals(Environment.getExternalStorageState())) {
                File d = new File(Environment.getExternalStorageDirectory(), "OldUI-Go");
                if ((d.isDirectory() || d.mkdirs()) && d.canWrite()) {
                    return d;
                }
            }
        } catch (Throwable t) {
            Log.w(TAG, "external dir not usable: " + t);
        }
        return c.getFilesDir();
    }

    static File logFile(Context c) {
        return new File(dir(c), "menulab.log");
    }

    private static File cfgFile(Context c) {
        return new File(c.getFilesDir(), "menulab.cfg");
    }

    static File pendingFile(Context c) {
        return new File(c.getFilesDir(), "menulab_pending");
    }

    // ---------------- log ----------------
    static void log(Context c, String src, String msg) {
        String line = new SimpleDateFormat("HH:mm:ss.SSS", Locale.US).format(new Date()) + " [" + src + "] " + msg;
        Log.i("OldUIGoLab", line);
        synchronized (LOCK) {
            try {
                File f = logFile(c);
                if (f.length() > LOG_MAX_BYTES) {
                    List<String> keep = tailLines(f, 800);
                    FileOutputStream o = new FileOutputStream(f, false);
                    for (String s : keep) {
                        o.write((s + "\n").getBytes("UTF-8"));
                    }
                    o.close();
                }
                FileOutputStream o = new FileOutputStream(f, true);
                o.write((line + "\n").getBytes("UTF-8"));
                o.close();
            } catch (IOException e) {
                Log.w(TAG, "log write failed: " + e);
            }
        }
    }

    static String readTail(Context c, int maxLines) {
        synchronized (LOCK) {
            StringBuilder sb = new StringBuilder();
            for (String s : tailLines(logFile(c), maxLines)) {
                sb.append(s).append('\n');
            }
            return sb.toString();
        }
    }

    private static List<String> tailLines(File f, int max) {
        LinkedList<String> q = new LinkedList<String>();
        if (!f.exists()) {
            return q;
        }
        BufferedReader r = null;
        try {
            r = new BufferedReader(new InputStreamReader(new FileInputStream(f), "UTF-8"));
            String s;
            while ((s = r.readLine()) != null) {
                q.add(s);
                if (q.size() > max) {
                    q.removeFirst();
                }
            }
        } catch (IOException e) {
            Log.w(TAG, "log read failed: " + e);
        } finally {
            try {
                if (r != null) {
                    r.close();
                }
            } catch (IOException ignored) {
            }
        }
        return q;
    }

    static void clearLog(Context c) {
        synchronized (LOCK) {
            logFile(c).delete();
        }
    }

    // ---------------- options ----------------
    static String get(Context c, String key, String def) {
        synchronized (LOCK) {
            Properties p = load(c);
            return p.getProperty(key, def);
        }
    }

    static boolean flag(Context c, String key, boolean def) {
        return "1".equals(get(c, key, def ? "1" : "0"));
    }

    static long num(Context c, String key, long def) {
        try {
            return Long.parseLong(get(c, key, String.valueOf(def)));
        } catch (NumberFormatException e) {
            return def;
        }
    }

    static void set(Context c, String key, String val) {
        synchronized (LOCK) {
            Properties p = load(c);
            if (val == null) {
                p.remove(key);
            } else {
                p.setProperty(key, val);
            }
            try {
                FileOutputStream o = new FileOutputStream(cfgFile(c));
                p.store(o, null);
                o.close();
            } catch (IOException e) {
                Log.w(TAG, "cfg write failed: " + e);
            }
        }
    }

    private static Properties load(Context c) {
        Properties p = new Properties();
        File f = cfgFile(c);
        if (f.exists()) {
            try {
                FileInputStream in = new FileInputStream(f);
                p.load(in);
                in.close();
            } catch (IOException e) {
                Log.w(TAG, "cfg read failed: " + e);
            }
        }
        return p;
    }

    // ---------------- pending menu request ----------------
    static void writePending(Context c, String pkg, String source) {
        try {
            FileOutputStream o = new FileOutputStream(pendingFile(c), false);
            o.write((pkg + "\n" + System.currentTimeMillis() + "\n" + source + "\n").getBytes("UTF-8"));
            o.close();
        } catch (IOException e) {
            Log.w(TAG, "pending write failed: " + e);
        }
    }

    /** JSON {"pkg":..,"ts":..,"source":..} or "" when nothing is waiting (or the request is older than 60 s) */
    static String readPending(Context c) {
        File f = pendingFile(c);
        if (!f.exists()) {
            return "";
        }
        try {
            BufferedReader r = new BufferedReader(new FileReader(f));
            String pkg = r.readLine();
            String ts = r.readLine();
            String src = r.readLine();
            r.close();
            long t = Long.parseLong(ts == null ? "0" : ts.trim());
            if (System.currentTimeMillis() - t > 60000L) {
                f.delete();
                return "";
            }
            return "{\"pkg\":\"" + (pkg == null ? "" : pkg.replace("\"", "")) + "\",\"ts\":" + t + ",\"source\":\"" + (src == null ? "" : src.replace("\"", "")) + "\"}";
        } catch (Exception e) {
            return "";
        }
    }

    static void clearPending(Context c) {
        pendingFile(c).delete();
    }

    static List<String> extraActions(Context c) {
        List<String> out = new ArrayList<String>();
        File f = new File(dir(c), "menulab_actions.txt");
        for (String s : tailLines(f, 100)) {
            String t = s.trim();
            if (t.length() > 0 && !t.startsWith("#")) {
                out.add(t);
            }
        }
        return out;
    }
}
