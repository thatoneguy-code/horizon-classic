package com.godot.game;

import android.app.Activity;
import android.graphics.Bitmap;
import android.graphics.Canvas;
import android.os.Handler;
import android.os.Looper;
import android.os.SystemClock;
import android.view.MotionEvent;
import android.view.View;
import android.view.ViewGroup;
import android.webkit.WebChromeClient;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import android.widget.FrameLayout;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.json.JSONObject;

import java.nio.ByteBuffer;
import java.util.Arrays;
import java.util.List;

/**
 * Experimental WebView for OldUI-Go (Settings > Experimental Lab > Real web browser). Compiled with the app (javac-checked
 * against android-25 and godot-lib), but only REGISTERED when "plugins/WebViewPlugin=true" is in the Android export preset,
 * and only CREATED when the Lab switch is on. Never run on a Go before Stage X.
 *
 * An Android WebView that draws into an off-screen Bitmap. Godot pulls frames (getFrame) a few times a second and
 * shows them on a 3D panel; pointer input goes back in through touch()/scrollBy(). Everything touching the WebView
 * runs on the UI thread.
 */
public class WebViewPlugin extends GodotPlugin {
    private final Activity activity;
    private final Handler ui = new Handler(Looper.getMainLooper());
    private WebView web;
    private FrameLayout holder;
    private Bitmap bitmap;
    private Canvas canvas;
    private int w = 1024;
    private int h = 640;
    private volatile String url = "";
    private volatile String title = "";
    private volatile int progress = 0;
    private volatile boolean canBack = false;
    private volatile boolean canFwd = false;
    private volatile boolean dirty = true;
    private volatile String lastError = "";
    private byte[] frame = new byte[0];

    public WebViewPlugin(Godot godot) {
        super(godot);
        this.activity = getActivity();
    }

    @Override
    public String getPluginName() {
        return "WebViewPlugin";
    }

    @Override
    public List<String> getPluginMethods() {
        return Arrays.asList("create", "destroy", "loadUrl", "goBack", "goForward", "reload",
                "touch", "scrollBy", "getFrame", "getState", "isAvailable", "typeText", "pressEnter");
    }

    /** true when the system WebView package can be created at all (call before create). */
    public boolean isAvailable() {
        try {
            Class.forName("android.webkit.WebView");
            return true;
        } catch (Throwable t) {
            return false;
        }
    }

    public void create(final int width, final int height) {
        w = Math.max(256, Math.min(width, 1280));
        h = Math.max(256, Math.min(height, 800));
        ui.post(new Runnable() {
            @Override
            public void run() {
                try {
                    if (web != null) {
                        return;
                    }
                    web = new WebView(activity);
                    // software layer so draw(canvas) produces pixels
                    web.setLayerType(View.LAYER_TYPE_SOFTWARE, null);
                    WebSettings s = web.getSettings();
                    s.setJavaScriptEnabled(true);
                    s.setDomStorageEnabled(true);
                    s.setLoadWithOverviewMode(true);
                    s.setUseWideViewPort(true);
                    s.setBuiltInZoomControls(false);
                    s.setUserAgentString(s.getUserAgentString() + " OldUI-Go");
                    bitmap = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888);
                    canvas = new Canvas(bitmap);
                    web.setWebViewClient(new WebViewClient() {
                        @Override
                        public void onPageFinished(WebView v, String u) {
                            url = u;
                            dirty = true;
                            refreshNav();
                        }

                        @Override
                        public void onReceivedError(WebView v, int code, String desc, String failing) {
                            lastError = desc;
                            dirty = true;
                        }
                    });
                    web.setWebChromeClient(new WebChromeClient() {
                        @Override
                        public void onProgressChanged(WebView v, int p) {
                            progress = p;
                            dirty = true;
                        }

                        @Override
                        public void onReceivedTitle(WebView v, String t) {
                            title = t;
                        }
                    });
                    // a WebView that is never attached often stays blank: attach it, transparent and 1 px visible.
                    holder = new FrameLayout(activity);
                    holder.setAlpha(0.01f);
                    holder.addView(web, new ViewGroup.LayoutParams(w, h));
                    activity.addContentView(holder, new ViewGroup.LayoutParams(1, 1));
                    web.layout(0, 0, w, h);
                    schedulePaint();
                } catch (Throwable t) {
                    lastError = "create failed: " + t;
                }
            }
        });
    }

    private void schedulePaint() {
        ui.postDelayed(new Runnable() {
            @Override
            public void run() {
                if (web == null) {
                    return;
                }
                try {
                    web.measure(View.MeasureSpec.makeMeasureSpec(w, View.MeasureSpec.EXACTLY),
                            View.MeasureSpec.makeMeasureSpec(h, View.MeasureSpec.EXACTLY));
                    web.layout(0, 0, w, h);
                    web.draw(canvas);
                    ByteBuffer bb = ByteBuffer.allocate(w * h * 4);
                    bitmap.copyPixelsToBuffer(bb);
                    synchronized (WebViewPlugin.this) {
                        frame = bb.array();
                    }
                    dirty = true;
                } catch (Throwable t) {
                    lastError = "paint failed: " + t;
                }
                schedulePaint();
            }
        }, 200);
    }

    private void refreshNav() {
        if (web != null) {
            canBack = web.canGoBack();
            canFwd = web.canGoForward();
        }
    }

    public void destroy() {
        ui.post(new Runnable() {
            @Override
            public void run() {
                if (web != null) {
                    web.stopLoading();
                    if (holder != null && holder.getParent() instanceof ViewGroup) {
                        ((ViewGroup) holder.getParent()).removeView(holder);
                    }
                    web.destroy();
                    web = null;
                    holder = null;
                    bitmap = null;
                }
            }
        });
    }

    public void loadUrl(final String u) {
        ui.post(new Runnable() {
            @Override
            public void run() {
                if (web != null) {
                    lastError = "";
                    url = u;
                    web.loadUrl(u);
                }
            }
        });
    }

    public void goBack() {
        ui.post(new Runnable() { @Override public void run() { if (web != null && web.canGoBack()) { web.goBack(); } } });
    }

    public void goForward() {
        ui.post(new Runnable() { @Override public void run() { if (web != null && web.canGoForward()) { web.goForward(); } } });
    }

    public void reload() {
        ui.post(new Runnable() { @Override public void run() { if (web != null) { web.reload(); } } });
    }

    /** action: 0 = down, 1 = up, 2 = move. x/y are pixels inside the w x h frame. */
    public void touch(final int x, final int y, final int action) {
        ui.post(new Runnable() {
            @Override
            public void run() {
                if (web == null) {
                    return;
                }
                long t = SystemClock.uptimeMillis();
                int a = action == 0 ? MotionEvent.ACTION_DOWN : (action == 1 ? MotionEvent.ACTION_UP : MotionEvent.ACTION_MOVE);
                MotionEvent e = MotionEvent.obtain(t, t, a, x, y, 0);
                web.dispatchTouchEvent(e);
                e.recycle();
            }
        });
    }

    /** Inserts text into whatever field the page has focused (input, textarea, contenteditable). */
    public void typeText(final String text) {
        ui.post(new Runnable() {
            @Override
            public void run() {
                if (web == null || text == null) {
                    return;
                }
                String js = "(function(t){var e=document.activeElement;if(!e){return;}"
                        + "if(e.isContentEditable){document.execCommand('insertText',false,t);return;}"
                        + "if('value' in e){var a=e.selectionStart,b=e.selectionEnd;"
                        + "if(a==null){a=e.value.length;b=a;}"
                        + "e.value=e.value.slice(0,a)+t+e.value.slice(b);"
                        + "try{e.selectionStart=e.selectionEnd=a+t.length;}catch(x){}"
                        + "e.dispatchEvent(new Event('input',{bubbles:true}));"
                        + "e.dispatchEvent(new Event('change',{bubbles:true}));}})(" + JSONObject.quote(text) + ")";
                web.evaluateJavascript(js, null);
                dirty = true;
            }
        });
    }

    /** Presses Enter in the focused field: submits its form when it has one. */
    public void pressEnter() {
        ui.post(new Runnable() {
            @Override
            public void run() {
                if (web == null) {
                    return;
                }
                String js = "(function(){var e=document.activeElement;if(!e){return;}"
                        + "['keydown','keypress','keyup'].forEach(function(n){e.dispatchEvent(new KeyboardEvent(n,{key:'Enter',code:'Enter',keyCode:13,which:13,bubbles:true}));});"
                        + "if(e.form){if(e.form.requestSubmit){e.form.requestSubmit();}else{e.form.submit();}}})()";
                web.evaluateJavascript(js, null);
                dirty = true;
            }
        });
    }

    public void scrollBy(final int dy) {
        ui.post(new Runnable() { @Override public void run() { if (web != null) { web.scrollBy(0, dy); } } });
    }

    /** Pixels of the last painted frame. ARGB_8888 bitmaps are stored as R,G,B,A bytes, so use Image.FORMAT_RGBA8 in Godot. */
    public synchronized byte[] getFrame() {
        dirty = false;
        return frame;
    }

    public String getState() {
        try {
            JSONObject o = new JSONObject();
            o.put("url", url);
            o.put("title", title);
            o.put("progress", progress);
            o.put("canBack", canBack);
            o.put("canForward", canFwd);
            o.put("dirty", dirty);
            o.put("w", w);
            o.put("h", h);
            o.put("error", lastError);
            return o.toString();
        } catch (Throwable t) {
            return "{}";
        }
    }
}
