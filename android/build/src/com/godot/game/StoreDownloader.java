package com.godot.game;

import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.RandomAccessFile;
import java.net.HttpURLConnection;
import java.net.SocketTimeoutException;
import java.net.URL;
import java.security.MessageDigest;
import java.util.HashMap;
import java.util.Locale;
import java.util.Map;
import java.util.zip.ZipEntry;
import java.util.zip.ZipFile;
import java.util.zip.ZipInputStream;
import javax.net.ssl.SSLException;

/**
 * Stage YX.2: the Store's download engine. Pure Java (no Android classes) so it can be tested on a PC.
 *
 * What it does, in order, for one file:
 *  1. If the finished file is already there and passes every check, it is reused (no second download).
 *  2. Otherwise it downloads to "<dest>.part" over HTTPS (plain http only for this device or a home network), following
 *     redirects itself (never from https down to http), and resumes a half-finished ".part" with a Range request when
 *     the server says it is still the same file (ETag / Last-Modified, If-Range).
 *  3. Checks the size, that the file really is a zip/APK with an AndroidManifest.xml, every entry's CRC when no
 *     SHA-256 is known, and the SHA-256 when the catalog has one.
 *  4. Only then renames ".part" to the final name. A file that is incomplete or fails a check is never left under the
 *     final name.
 * Interrupted connections are retried (up to MAX_ATTEMPTS, resuming each time). Cancel keeps the ".part" so it can be resumed.
 * The caller polls status(id): a small JSON text.
 */
public final class StoreDownloader {
    public static final int MAX_ATTEMPTS = 4;
    static final int CONNECT_MS = 15000;
    static final int READ_MS = 20000;
    static final int MAX_REDIRECTS = 8;
    static final String UA = "OldUI-Go-Store/0.10 (Oculus Go)";

    private static final Map<String, Job> JOBS = new HashMap<String, Job>();

    private StoreDownloader() {}

    /** "started", "running" (same id already in progress: nothing new is started), or "bad_args". */
    public static synchronized String start(String id, String url, String dest, String sha256, long expectedSize, boolean testMode) {
        if (id == null || id.length() == 0 || url == null || dest == null) return "bad_args";
        if (!(dest.startsWith("/sdcard/") || dest.startsWith("/storage/") || testMode) || dest.contains("..")) return "bad_args";
        Job old = JOBS.get(id);
        if (old != null && old.active) return "running";
        Job j = new Job(id, url, dest, sha256 == null ? "" : sha256.toLowerCase(Locale.US), expectedSize);
        JOBS.put(id, j);
        Thread t = new Thread(j, "StoreDownload-" + id);
        t.setDaemon(true);
        t.start();
        return "started";
    }

    /** JSON: {"state","bytes","total","speed","attempt","code","message","path","sha256","cached","resumed"} or {"state":"none"}. */
    public static synchronized String status(String id) {
        Job j = JOBS.get(id);
        return j == null ? "{\"state\":\"none\"}" : j.json();
    }

    /** Stops a running download. The ".part" file is kept (resume) unless deletePartial. */
    public static synchronized String cancel(String id, boolean deletePartial) {
        Job j = JOBS.get(id);
        if (j == null) return "none";
        j.cancelled = true;
        j.deleteOnCancel = deletePartial;
        if (!j.active) {
            if (deletePartial) j.removePartial();
            j.state = "cancelled";
        }
        return "ok";
    }

    /** Bytes already saved in "<dest>.part" for a resume, or 0. */
    public static long partialBytes(String dest) {
        File p = new File(dest + ".part");
        return p.isFile() ? p.length() : 0;
    }

    public static boolean isPlainOk(String url) {
        return plainOk(url);
    }


    // ---------- "Check this source": does the link open, what does it serve? (no file is saved) ----------
    private static final Map<String, String> PROBES = new HashMap<String, String>();

    /** Starts a HEAD-style check of a link on a worker thread. Poll probeResult(url): "" while running. */
    public static synchronized String probeStart(final String url) {
        if (url == null || !plainOk(url)) return "bad_args";
        if (PROBES.containsKey(url) && PROBES.get(url).length() == 0) return "running";
        PROBES.put(url, "");
        Thread t = new Thread(new Runnable() {
            public void run() {
                String r = probeNow(url);
                synchronized (StoreDownloader.class) { PROBES.put(url, r); }
            }
        }, "StoreProbe");
        t.setDaemon(true);
        t.start();
        return "started";
    }

    public static synchronized String probeResult(String url) {
        String r = PROBES.get(url);
        return r == null ? "none" : r;
    }

    /** JSON {"ok","code","length","type","host","detail"}. Follows redirects like the downloader; GET with Range 0-0 (HEAD is refused by some hosts). */
    static String probeNow(String url) {
        String cur = url;
        try {
            for (int hop = 0; hop <= MAX_REDIRECTS; hop++) {
                if (!plainOk(cur)) return pj(false, 0, -1, "", cur, "Refused a non-HTTPS address.");
                HttpURLConnection c = (HttpURLConnection) new URL(cur).openConnection();
                c.setInstanceFollowRedirects(false);
                c.setConnectTimeout(CONNECT_MS);
                c.setReadTimeout(READ_MS);
                c.setRequestProperty("User-Agent", UA);
                c.setRequestProperty("Accept-Encoding", "identity");
                c.setRequestProperty("Range", "bytes=0-0");
                int rc = c.getResponseCode();
                String loc = c.getHeaderField("Location");
                String type = c.getHeaderField("Content-Type");
                String cr = c.getHeaderField("Content-Range");
                long len = cr != null && cr.contains("/") ? parse(cr.substring(cr.indexOf('/') + 1)) : parse(c.getHeaderField("Content-Length"));
                c.disconnect();
                if (rc >= 300 && rc < 400 && loc != null) {
                    cur = new URL(new URL(cur), loc).toString();
                    continue;
                }
                String host = new URL(cur).getHost();
                boolean ok = rc == 200 || rc == 206;
                return pj(ok, rc, len, type == null ? "" : type, host, ok ? "" : httpText(rc));
            }
            return pj(false, 0, -1, "", cur, "Too many redirects.");
        } catch (SSLException e) {
            return pj(false, 0, -1, "", cur, "The secure connection failed (" + e.getMessage() + ").");
        } catch (Exception e) {
            return pj(false, 0, -1, "", cur, "Couldn't reach it (" + e + ").");
        }
    }

    static String pj(boolean ok, int code, long len, String type, String host, String detail) {
        return "{\"ok\":" + ok + ",\"code\":" + code + ",\"length\":" + len + ",\"type\":\"" + esc(type) + "\",\"host\":\"" + esc(host) + "\",\"detail\":\"" + esc(detail) + "\"}";
    }

    static boolean plainOk(String url) {
        String u = url.toLowerCase(Locale.US);
        if (u.startsWith("https://")) return true;
        if (!u.startsWith("http://")) return false;
        String host = u.substring(7);
        int cut = host.indexOf('/');
        if (cut >= 0) host = host.substring(0, cut);
        int colon = host.indexOf(':');
        if (colon >= 0) host = host.substring(0, colon);
        if (host.equals("localhost") || host.startsWith("127.") || host.startsWith("10.") || host.startsWith("192.168.")) return true;
        if (host.startsWith("172.")) {
            try {
                int second = Integer.parseInt(host.split("\\.")[1]);
                return second >= 16 && second <= 31;
            } catch (Exception e) {
                return false;
            }
        }
        return false;
    }

    static String esc(String s) {
        StringBuilder b = new StringBuilder();
        for (int i = 0; i < s.length(); i++) {
            char c = s.charAt(i);
            if (c == '"' || c == '\\') b.append('\\').append(c);
            else if (c == '\n') b.append("\\n");
            else if (c < 0x20) b.append(' ');
            else b.append(c);
        }
        return b.toString();
    }

    /** A failure with a short stable code (the Store maps it to plain words) and a detail text. */
    static final class Fail extends Exception {
        final String code;
        final boolean retry;
        Fail(String code, String msg, boolean retry) {
            super(msg);
            this.code = code;
            this.retry = retry;
        }
    }

    static final class Job implements Runnable {
        final String id, url, dest, sha;
        final long expected;
        volatile boolean active = true, cancelled = false, deleteOnCancel = false;
        volatile String state = "connecting", code = "", message = "", finalSha = "";
        volatile long bytes = 0, total = 0;
        volatile long speed = 0;
        volatile int attempt = 1;
        volatile boolean cached = false, resumed = false;
        private long t0 = 0, b0 = 0;

        Job(String id, String url, String dest, String sha, long expected) {
            this.id = id;
            this.url = url;
            this.dest = dest;
            this.sha = sha;
            this.expected = expected;
        }

        String json() {
            return "{\"state\":\"" + state + "\",\"bytes\":" + bytes + ",\"total\":" + total + ",\"speed\":" + speed
                + ",\"attempt\":" + attempt + ",\"code\":\"" + esc(code) + "\",\"message\":\"" + esc(message)
                + "\",\"path\":\"" + esc(dest) + "\",\"sha256\":\"" + finalSha + "\",\"cached\":" + cached
                + ",\"resumed\":" + resumed + "}";
        }

        void removePartial() {
            new File(dest + ".part").delete();
            new File(dest + ".part.json").delete();
        }

        public void run() {
            try {
                File d = new File(dest);
                File dir = d.getParentFile();
                if (dir != null && !dir.isDirectory() && !dir.mkdirs()) throw new Fail("storage", "Couldn't create " + dir + ". Allow storage access and try again.", false);
                if (d.isFile()) {
                    state = "verifying";
                    try {
                        verify(d);
                        cached = true;
                        bytes = total = d.length();
                        state = "done";
                        return;
                    } catch (Fail f) {
                        d.delete();           // an earlier file that does not pass: never reuse it
                    }
                }
                int fails = 0, tries = 0;
                long lastB = -1;
                while (true) {
                    if (cancelled) break;
                    try {
                        state = "connecting";
                        download();
                        break;
                    } catch (Fail f) {
                        if (cancelled) break;
                        if (!f.retry) throw f;
                        // a try that saved more bytes than the one before does not use up an attempt
                        if (bytes > lastB) fails = 0; else fails++;
                        lastB = bytes;
                        tries++;
                        if (fails >= MAX_ATTEMPTS || tries > 40) throw f;
                        attempt = fails + 1;
                        code = f.code;
                        message = f.getMessage();
                        state = "retrying";
                        sleep(Math.min(1000L * (fails + 1), 4000L));
                    }
                }
                if (cancelled) {
                    if (deleteOnCancel) removePartial();
                    state = "cancelled";
                    code = "cancelled";
                    return;
                }
                File part = new File(dest + ".part");
                state = "verifying";
                verify(part);
                if (d.exists() && !d.delete()) throw new Fail("storage", "Couldn't replace the old file.", false);
                if (!part.renameTo(d)) throw new Fail("storage", "Couldn't save the finished file.", false);
                new File(dest + ".part.json").delete();
                code = "";
                message = "";
                state = "done";
            } catch (Fail f) {
                code = f.code;
                message = f.getMessage();
                state = "failed";
            } catch (Throwable t) {
                code = "error";
                message = String.valueOf(t);
                state = "failed";
            } finally {
                active = false;
            }
        }

        static void sleep(long ms) {
            try { Thread.sleep(ms); } catch (InterruptedException ignored) {}
        }

        // ---------- one connection ----------
        void download() throws Fail {
            File part = new File(dest + ".part");
            File meta = new File(dest + ".part.json");
            long have = part.isFile() ? part.length() : 0;
            String etag = "", lastMod = "";
            if (have > 0) {
                String m = readText(meta);
                if (m.indexOf("\"url\":\"" + esc(url) + "\"") < 0) {      // a leftover from another file
                    part.delete();
                    have = 0;
                } else {
                    etag = field(m, "etag");
                    lastMod = field(m, "lastmod");
                }
            }
            String cur = url;
            HttpURLConnection c = null;
            try {
                for (int hop = 0; ; hop++) {
                    if (hop > MAX_REDIRECTS) throw new Fail("redirects", "Too many redirects.", false);
                    if (!plainOk(cur)) throw new Fail("insecure", "Refused a non-HTTPS address: " + cur, false);
                    c = (HttpURLConnection) new URL(cur).openConnection();
                    c.setInstanceFollowRedirects(false);
                    c.setConnectTimeout(CONNECT_MS);
                    c.setReadTimeout(READ_MS);
                    c.setRequestProperty("User-Agent", UA);
                    c.setRequestProperty("Accept-Encoding", "identity");
                    c.setRequestProperty("Accept", "application/vnd.android.package-archive, application/octet-stream, */*");
                    if (have > 0) {
                        c.setRequestProperty("Range", "bytes=" + have + "-");
                        String cond = etag.length() > 0 ? etag : lastMod;
                        if (cond.length() > 0) c.setRequestProperty("If-Range", cond);
                    }
                    int rc = c.getResponseCode();
                    if (rc == 301 || rc == 302 || rc == 303 || rc == 307 || rc == 308) {
                        String loc = c.getHeaderField("Location");
                        c.disconnect();
                        if (loc == null || loc.length() == 0) throw new Fail("redirects", "The server redirected without saying where.", false);
                        String next = new URL(new URL(cur), loc).toString();
                        if (cur.toLowerCase(Locale.US).startsWith("https://") && !next.toLowerCase(Locale.US).startsWith("https://")) throw new Fail("insecure", "The server tried to move the download to plain http. Refused.", false);
                        cur = next;
                        continue;
                    }
                    if (rc == 416 && have > 0) {      // asked for bytes the file doesn't have: the saved part is complete or stale
                        String cr = c.getHeaderField("Content-Range");
                        long tot = cr != null && cr.contains("/") ? parse(cr.substring(cr.indexOf('/') + 1)) : -1;
                        c.disconnect();
                        if (tot == have) {
                            total = bytes = have;
                            return;
                        }
                        part.delete();
                        have = 0;
                        throw new Fail("stale", "The saved part didn't match the server. Starting again.", true);
                    }
                    if (rc != 200 && rc != 206) {
                        boolean transient_ = rc >= 500 || rc == 429 || rc == 408;
                        throw new Fail("http_" + rc, httpText(rc), transient_);
                    }
                    break;
                }
                int rc = c.getResponseCode();
                long cl = parse(c.getHeaderField("Content-Length"));
                long start = 0;
                if (rc == 206) {
                    String cr = c.getHeaderField("Content-Range");       // bytes START-END/TOTAL
                    long s = -1, tot = -1;
                    try {
                        String r = cr.substring(cr.indexOf(' ') + 1);
                        s = Long.parseLong(r.substring(0, r.indexOf('-')));
                        tot = parse(r.substring(r.indexOf('/') + 1));
                    } catch (Exception ignored) {}
                    if (s != have) {
                        part.delete();
                        throw new Fail("stale", "The server resumed at the wrong place. Starting again.", true);
                    }
                    start = have;
                    total = tot > 0 ? tot : (cl >= 0 ? have + cl : 0);
                    resumed = true;
                } else {
                    start = 0;                  // 200: the whole file (a resume was refused or none was asked)
                    total = cl;
                    if (have > 0) have = 0;
                    resumed = false;
                }
                if (expected > 0 && total > 0 && total != expected) {
                    throw new Fail("size_mismatch", "The server's file is " + total + " bytes but the catalog expects " + expected + ". The listing may be out of date.", false);
                }
                File dir = new File(dest).getParentFile();
                long need = total > 0 ? total - start : 0;
                if (need > 0 && dir != null && dir.getUsableSpace() > 0 && dir.getUsableSpace() < need + 16L * 1048576L) {
                    throw new Fail("space", "Not enough free storage: needs about " + (need / 1048576L + 16) + " MB.", false);
                }
                String e2 = c.getHeaderField("ETag");
                String lm = c.getHeaderField("Last-Modified");
                writeText(meta, "{\"url\":\"" + esc(url) + "\",\"etag\":\"" + esc(e2 == null || e2.startsWith("W/") ? "" : e2) + "\",\"lastmod\":\"" + esc(lm == null ? "" : lm) + "\",\"total\":" + total + "}");
                state = "downloading";
                bytes = start;
                t0 = System.nanoTime();
                b0 = start;
                RandomAccessFile out = new RandomAccessFile(part, "rw");
                try {
                    out.setLength(start);
                    out.seek(start);
                    InputStream in = c.getInputStream();
                    byte[] buf = new byte[65536];
                    int n;
                    while ((n = in.read(buf)) != -1) {
                        if (cancelled) return;
                        out.write(buf, 0, n);
                        bytes += n;
                        long now = System.nanoTime();
                        if (now - t0 > 700000000L) {
                            speed = (long) ((bytes - b0) * 1e9 / (now - t0));
                            t0 = now;
                            b0 = bytes;
                        }
                    }
                } finally {
                    out.close();
                }
                if (total > 0 && bytes != total) throw new Fail("truncated", "The connection ended after " + bytes + " of " + total + " bytes.", true);
                if (total <= 0) total = bytes;
            } catch (Fail f) {
                throw f;
            } catch (SocketTimeoutException e) {
                throw new Fail("timeout", "The server stopped answering.", true);
            } catch (SSLException e) {
                throw new Fail("tls", "The secure connection failed (" + e.getMessage() + "). The headset's date may be wrong or it may not trust this site's certificate.", false);
            } catch (java.net.UnknownHostException e) {
                throw new Fail("offline", "Couldn't find " + e.getMessage() + ". Check Wi-Fi.", true);
            } catch (IOException e) {
                throw new Fail("network", "The connection dropped (" + e.getMessage() + ").", true);
            } finally {
                if (c != null) c.disconnect();
            }
        }

        // ---------- checks on the finished ".part" (or an existing final file) ----------
        void verify(File f) throws Fail {
            if (!f.isFile() || f.length() == 0) throw new Fail("empty", "The file is empty.", false);
            if (expected > 0 && f.length() != expected) throw new Fail("size_mismatch", "The file is " + f.length() + " bytes but should be " + expected + ".", false);
            ZipFile z = null;
            try {
                z = new ZipFile(f);
                if (z.getEntry("AndroidManifest.xml") == null) throw new Fail("not_apk", "This is a zip file but not an Android app (no AndroidManifest.xml).", false);
            } catch (Fail x) {
                throw x;
            } catch (Exception e) {
                throw new Fail("not_zip", "The file is incomplete or damaged (" + e.getMessage() + "). It was deleted.", false);
            } finally {
                if (z != null) try { z.close(); } catch (IOException ignored) {}
            }
            finalSha = sha256(f);
            if (sha.length() > 0) {
                if (!finalSha.equals(sha)) throw new Fail("bad_hash", "The file doesn't match its checksum (got " + finalSha.substring(0, 12) + "..., expected " + sha.substring(0, 12) + "...).", false);
            } else {
                crcScan(f);                  // nothing to compare with: at least make sure every entry decompresses cleanly
            }
        }

        void crcScan(File f) throws Fail {
            ZipInputStream zi = null;
            try {
                zi = new ZipInputStream(new java.io.BufferedInputStream(new FileInputStream(f), 65536));
                byte[] buf = new byte[65536];
                ZipEntry e;
                while ((e = zi.getNextEntry()) != null) {
                    while (zi.read(buf) != -1) { if (cancelled) throw new Fail("cancelled", "Cancelled.", false); }
                    zi.closeEntry();
                }
            } catch (Fail x) {
                throw x;
            } catch (Exception e) {
                throw new Fail("crc", "A part of the file is damaged (" + e.getMessage() + ").", false);
            } finally {
                if (zi != null) try { zi.close(); } catch (IOException ignored) {}
            }
        }

        static String sha256(File f) throws Fail {
            try {
                MessageDigest md = MessageDigest.getInstance("SHA-256");
                FileInputStream in = new FileInputStream(f);
                try {
                    byte[] buf = new byte[262144];
                    int n;
                    while ((n = in.read(buf)) != -1) md.update(buf, 0, n);
                } finally {
                    in.close();
                }
                StringBuilder sb = new StringBuilder();
                for (byte b : md.digest()) sb.append(String.format(Locale.US, "%02x", b));
                return sb.toString();
            } catch (Exception e) {
                throw new Fail("error", "Couldn't read the file to check it (" + e + ").", false);
            }
        }
    }

    static long parse(String s) {
        try { return s == null ? -1 : Long.parseLong(s.trim()); } catch (Exception e) { return -1; }
    }

    static String httpText(int rc) {
        if (rc == 404 || rc == 410) return "The server answered " + rc + " (file not found). The link may be out of date.";
        if (rc == 401 || rc == 403) return "The server answered " + rc + " (not allowed). The file may need a login or is no longer public.";
        return "The server answered " + rc + ".";
    }

    static String readText(File f) {
        try {
            FileInputStream in = new FileInputStream(f);
            try {
                byte[] b = new byte[(int) Math.min(f.length(), 4096)];
                int n = in.read(b);
                return n > 0 ? new String(b, 0, n, "UTF-8") : "";
            } finally {
                in.close();
            }
        } catch (Exception e) {
            return "";
        }
    }

    static void writeText(File f, String s) {
        try {
            FileOutputStream o = new FileOutputStream(f);
            try { o.write(s.getBytes("UTF-8")); } finally { o.close(); }
        } catch (Exception ignored) {}
    }

    static String field(String json, String key) {
        String k = "\"" + key + "\":\"";
        int i = json.indexOf(k);
        if (i < 0) return "";
        StringBuilder b = new StringBuilder();
        for (int j = i + k.length(); j < json.length(); j++) {
            char c = json.charAt(j);
            if (c == '\\' && j + 1 < json.length()) {
                b.append(json.charAt(++j));
            } else if (c == '"') {
                break;
            } else {
                b.append(c);
            }
        }
        return b.toString();
    }
}
