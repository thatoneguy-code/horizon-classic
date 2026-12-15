package com.godot.game;

import android.app.Activity;
import android.app.Presentation;
import android.content.Context;
import android.graphics.Bitmap;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.PixelFormat;
import android.hardware.display.DisplayManager;
import android.hardware.display.VirtualDisplay;
import android.media.Image;
import android.media.ImageReader;
import android.os.Handler;
import android.os.HandlerThread;
import android.os.Looper;
import android.util.Log;
import android.view.View;
import android.view.ViewGroup;
import android.view.WindowManager;
import android.widget.FrameLayout;

import java.io.File;
import java.io.FileOutputStream;
import java.nio.ByteBuffer;

/**
 * Where the browser draws. Mode "hw" (the supported way, see Chromium's android_webview/docs/software_draw_deprecated.md):
 * the WebView lives in a Presentation on a private VirtualDisplay whose surface is an ImageReader, so it is drawn
 * hardware-accelerated and video / canvas / WebGL show up. Mode "soft" (fallback only): the WebView is attached 1 px
 * to the activity and drawn into a Bitmap with a software canvas, which is slower and shows NO video or WebGL.
 * Created and used on the UI thread; frames are copied on a worker thread into a ring of three buffers.
 * COMPILES against API 25. Never run on a Go.
 */
class WebSurfaceHost {
    private final Activity activity;
    private final Handler ui = new Handler(Looper.getMainLooper());
    private HandlerThread thread;
    private Handler worker;
    private ImageReader reader;
    private VirtualDisplay display;
    private Presentation presentation;
    private FrameLayout root;
    private Bitmap bitmap;
    private Canvas canvas;
    private boolean softRunning;
    private final byte[][] ring = new byte[3][];
    private int writeIdx = 0;
    private volatile int frontIdx = -1;
    private volatile int seq = 0;
    private long lastFrameMs = 0;
    private int w;
    private int h;
    private int dpi;
    String mode = "none";
    String error = "";
    // diagnostics: how many pictures arrived, how many had more than one colour, the newest picture's size
    private volatile int pictures = 0;
    private volatile int pictureNonBlank = 0;
    private volatile int lastLen = 0;
    // frame hand-over through a file instead of a byte[] return (used when Godot cannot take the byte[])
    private volatile boolean fileMode = false;
    private long lastFileMs = 0;
    private File frameFile;
    private static final String TAG = "OldUIGoWeb";

    WebSurfaceHost(Activity a) {
        activity = a;
    }

    int frameSeq() {
        return seq;
    }

    int pictures() {
        return pictures;
    }

    int pictureNonBlank() {
        return pictureNonBlank;
    }

    int lastLen() {
        return lastLen;
    }

    boolean fileMode() {
        return fileMode;
    }

    /** where the newest picture is written when file mode is on */
    String framePath() {
        File dir = activity.getCacheDir();
        frameFile = new File(dir, "oldui_web_frame.rgba");
        return frameFile.getAbsolutePath();
    }

    void setFileMode(boolean on) {
        fileMode = on;
        Log.i(TAG, "frame file mode " + on);
    }

    long msSinceFrame() {
        return lastFrameMs == 0 ? Long.MAX_VALUE : System.currentTimeMillis() - lastFrameMs;
    }

    FrameLayout root() {
        return root;
    }

    /** the context WebViews must be created with (the presentation's, so they are drawn on the virtual display) */
    Context context() {
        return presentation != null ? presentation.getContext() : activity;
    }

    int width() {
        return w;
    }

    int height() {
        return h;
    }

    /** UI thread. Tries hardware first; falls back to software when forceSoft or hardware cannot start. */
    boolean start(int width, int height, int density, boolean forceSoft) {
        w = width;
        h = height;
        dpi = density;
        error = "";
        pictures = 0;
        pictureNonBlank = 0;
        if (!forceSoft && startHardware()) {
            return true;
        }
        String hwError = error;
        boolean ok = startSoft();
        if (hwError.length() > 0) {
            error = "hardware path: " + hwError + (ok ? "" : "; software path: " + error);
        }
        return ok;
    }

    private boolean startHardware() {
        try {
            startWorker();
            reader = ImageReader.newInstance(w, h, PixelFormat.RGBA_8888, 2);
            reader.setOnImageAvailableListener(new ImageReader.OnImageAvailableListener() {
                @Override
                public void onImageAvailable(ImageReader r) {
                    copyImage(r);
                }
            }, worker);
            DisplayManager dm = (DisplayManager) activity.getSystemService(Context.DISPLAY_SERVICE);
            display = dm.createVirtualDisplay("OldUIGoWeb", w, h, dpi, reader.getSurface(),
                    DisplayManager.VIRTUAL_DISPLAY_FLAG_OWN_CONTENT_ONLY);
            if (display == null) {
                error = "createVirtualDisplay returned null";
                stopHardware();
                return false;
            }
            presentation = new Presentation(activity, display.getDisplay());
            root = new FrameLayout(presentation.getContext());
            root.setBackgroundColor(Color.WHITE);
            presentation.setContentView(root, new ViewGroup.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
            presentation.getWindow().setFlags(WindowManager.LayoutParams.FLAG_HARDWARE_ACCELERATED,
                    WindowManager.LayoutParams.FLAG_HARDWARE_ACCELERATED);
            presentation.show();
            mode = "hw";
            Log.i(TAG, "hardware path started " + w + "x" + h + " dpi " + dpi);
            return true;
        } catch (Throwable t) {
            error = String.valueOf(t);
            Log.e(TAG, "hardware path failed: " + error);
            stopHardware();
            return false;
        }
    }

    private void startWorker() {
        if (thread == null) {
            thread = new HandlerThread("OldUIGoWebFrames");
            thread.start();
            worker = new Handler(thread.getLooper());
        }
    }

    private void copyImage(ImageReader r) {
        Image img = null;
        try {
            img = r.acquireLatestImage();
            if (img == null) {
                return;
            }
            Image.Plane p = img.getPlanes()[0];
            ByteBuffer src = p.getBuffer();
            int rowStride = p.getRowStride();
            int fw = img.getWidth();
            int fh = img.getHeight();
            byte[] dst = bufferFor(fw * fh * 4);
            if (rowStride == fw * 4) {
                src.get(dst, 0, fw * fh * 4);
            } else {
                for (int y = 0; y < fh; y++) {
                    src.position(y * rowStride);
                    src.get(dst, y * fw * 4, fw * 4);
                }
            }
            publish();
        } catch (Throwable t) {
            error = "frame copy failed: " + t;
            Log.e(TAG, error);
        } finally {
            if (img != null) {
                img.close();
            }
        }
    }

    private synchronized byte[] bufferFor(int size) {
        if (ring[writeIdx] == null || ring[writeIdx].length != size) {
            ring[writeIdx] = new byte[size];
        }
        return ring[writeIdx];
    }

    private synchronized void publish() {
        byte[] b = ring[writeIdx];
        frontIdx = writeIdx;
        writeIdx = (writeIdx + 1) % ring.length;
        seq++;
        lastFrameMs = System.currentTimeMillis();
        if (b != null) {
            lastLen = b.length;
            pictures++;
            boolean varied = hasMoreThanOneColour(b);
            if (varied) {
                pictureNonBlank++;
            }
            if (pictures == 1) {
                Log.i(TAG, "first picture: " + b.length + " bytes, mode " + mode + ", varied=" + varied);
            }
            if (varied && pictureNonBlank == 1) {
                Log.i(TAG, "first picture with content (picture #" + pictures + ")");
            }
            maybeWriteFile(b);
        }
    }

    /** false when every pixel is the same colour (a blank page / nothing drawn yet) */
    private static boolean hasMoreThanOneColour(byte[] b) {
        if (b.length < 8) {
            return false;
        }
        byte b0 = b[0], b1 = b[1], b2 = b[2], b3 = b[3];
        for (int i = 4; i + 3 < b.length; i += 4) {
            if (b[i] != b0 || b[i + 1] != b1 || b[i + 2] != b2 || b[i + 3] != b3) {
                return true;
            }
        }
        return false;
    }

    private void maybeWriteFile(byte[] b) {
        if (!fileMode) {
            return;
        }
        long now = System.currentTimeMillis();
        if (now - lastFileMs < 60) {
            return;
        }
        lastFileMs = now;
        FileOutputStream fo = null;
        try {
            if (frameFile == null) {
                framePath();
            }
            File tmp = new File(frameFile.getParentFile(), "oldui_web_frame.tmp");
            fo = new FileOutputStream(tmp);
            fo.write(b, 0, b.length);
            fo.close();
            fo = null;
            if (!tmp.renameTo(frameFile)) {
                error = "frame file rename failed";
            }
        } catch (Throwable t) {
            error = "frame file write failed: " + t;
        } finally {
            if (fo != null) {
                try {
                    fo.close();
                } catch (Throwable ignored) {
                }
            }
        }
    }

    /** the newest finished frame (RGBA bytes, width * height * 4), or an empty array */
    synchronized byte[] frame() {
        return frontIdx < 0 || ring[frontIdx] == null ? new byte[0] : ring[frontIdx];
    }

    private boolean startSoft() {
        try {
            root = new FrameLayout(activity);
            root.setAlpha(0.01f);
            root.setLayerType(View.LAYER_TYPE_SOFTWARE, null);
            activity.addContentView(root, new ViewGroup.LayoutParams(1, 1));
            bitmap = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888);
            canvas = new Canvas(bitmap);
            mode = "soft";
            Log.i(TAG, "software path started " + w + "x" + h);
            softRunning = true;
            ui.postDelayed(softTick, 150);
            return true;
        } catch (Throwable t) {
            error = String.valueOf(t);
            return false;
        }
    }

    private final Runnable softTick = new Runnable() {
        @Override
        public void run() {
            if (!softRunning || root == null) {
                return;
            }
            try {
                root.measure(View.MeasureSpec.makeMeasureSpec(w, View.MeasureSpec.EXACTLY), View.MeasureSpec.makeMeasureSpec(h, View.MeasureSpec.EXACTLY));
                root.layout(0, 0, w, h);
                root.draw(canvas);
                ByteBuffer bb = ByteBuffer.wrap(bufferFor(w * h * 4));
                bitmap.copyPixelsToBuffer(bb);
                publish();
            } catch (Throwable t) {
                error = "soft paint failed: " + t;
            }
            ui.postDelayed(this, 150);
        }
    };

    /** UI thread. Hardware: new reader + display size. Software: new bitmap. */
    void resize(int width, int height) {
        if (width == w && height == h) {
            return;
        }
        w = width;
        h = height;
        try {
            if ("hw".equals(mode) && display != null) {
                ImageReader old = reader;
                reader = ImageReader.newInstance(w, h, PixelFormat.RGBA_8888, 2);
                reader.setOnImageAvailableListener(new ImageReader.OnImageAvailableListener() {
                    @Override
                    public void onImageAvailable(ImageReader r) {
                        copyImage(r);
                    }
                }, worker);
                display.resize(w, h, dpi);
                display.setSurface(reader.getSurface());
                if (old != null) {
                    old.close();
                }
            } else if ("soft".equals(mode)) {
                bitmap = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888);
                canvas = new Canvas(bitmap);
            }
        } catch (Throwable t) {
            error = "resize failed: " + t;
        }
    }

    private void stopHardware() {
        try {
            if (presentation != null) {
                presentation.dismiss();
            }
        } catch (Throwable ignored) {
        }
        presentation = null;
        try {
            if (display != null) {
                display.release();
            }
        } catch (Throwable ignored) {
        }
        display = null;
        try {
            if (reader != null) {
                reader.close();
            }
        } catch (Throwable ignored) {
        }
        reader = null;
        if (thread != null) {
            thread.quitSafely();
            thread = null;
            worker = null;
        }
    }

    /** UI thread */
    void stop() {
        softRunning = false;
        stopHardware();
        if (root != null && root.getParent() instanceof ViewGroup) {
            ((ViewGroup) root.getParent()).removeView(root);
        }
        root = null;
        bitmap = null;
        mode = "none";
        frontIdx = -1;
    }
}
