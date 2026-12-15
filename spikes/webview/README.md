# WebView spike (NOT in the build; COMPILES against Android API 25 + godot-lib; NOT run on any device)

Why it exists: Godot 3.2.2 has no WebView, so a real browser needs an Android plugin. Your project already compiles
`AppManagerPlugin.java` (a `GodotPlugin`) through the gradle template, so a second plugin is possible. I could not
run this. Update (stage L): I downloaded an `android.jar` for API 25 (the Go's Android 7.1) and compiled it with `javac`
against the project's own `godot-lib.release.aar`: **no compile errors** (the existing `AppManagerPlugin.java` compiles the same way, apart from the
androidx `FileProvider` which gradle supplies). That proves the code is valid against those APIs. It does **not** prove it renders, takes
input or survives on the Go. **Treat it as a design + tested-to-compile starting code, not a feature.** The shipped browser (stage E2) is the reader browser and does not depend on this.

## What it does (design)
`WebViewPlugin.java`: creates an Android `WebView` off-screen, paints it into a Bitmap every 200 ms, and lets Godot
pull the pixels with `getFrame()` (RGBA bytes). Godot sends taps with `touch(x, y, action)` and scrolls with `scrollBy(dy)`.
`loadUrl`, `goBack`, `goForward`, `reload`, `getState()` (JSON: url, title, progress, canBack, canForward, error).

## Known risks (why it may not work on the Go)
1. Whether the Go has a usable system WebView (check Settings > Recovery > Compatibility check, WebView row).
2. A WebView that is not attached to the window can draw blank; the spike attaches it at 1 px, almost transparent. Unproven in VR mode.
3. Software-layer drawing of a modern Chromium WebView on Android 7.1 can be slow (expect a few fps) or blank.
4. Frame transfer: 1024x640x4 = 2.6 MB per frame through JNI; fine at 5 fps, unknown on the Go.
5. Text input (keyboard) is not handled; the on-screen keyboard would need to send key events.

## To try it (only if you want to experiment)
1. Copy `WebViewPlugin.java` to `android/build/src/com/godot/game/`.
2. Register it next to AppManagerPlugin where the project registers plugins (GodotApp.java / manifest meta-data, same way as AppManagerPlugin).
3. Build. It compiled with javac against API 25 here; if gradle still reports errors, send them to me.
4. In Godot: `Engine.get_singleton("WebViewPlugin")`, `create(1024, 640)`, `loadUrl("https://...")`,
   then every 0.2 s `var b = p.getFrame()`; `Image.create_from_data(1024, 640, false, Image.FORMAT_RGBA8, b)` into an ImageTexture.
