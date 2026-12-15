# GeckoView spike (NOT BUILT, NOT COMPILED, NOT IN THE APK)

Status: **research only.** Nothing in this folder is compiled into OldUI-Go. The Java skeleton in `GeckoTabSketch.java.txt` is
deliberately named `.txt` so it can never be picked up by Gradle by accident. It has never been compiled: `maven.mozilla.org`
(where GeckoView is published) is not reachable from the build machine, so none of the GeckoView API names below could be checked.

## Why this exists
YZ.4 ships the Android system WebView as the engine. What the Go's WebView actually is (package, Chromium version) is unknown until
someone opens Browser menu > engine line or Recovery > Compatibility on the headset. If that Chromium turns out to be very old
(the menu warns below Chromium 80), many modern sites will not run, and the only way to get a modern engine on Android 7.1.1 without
touching the system is to **bundle one inside the APK**. GeckoView is the one candidate that can be bundled.

## Facts used (from public sources, not tested here)
- Mozilla stopped supporting Android 5/6/7 after Firefox 143. GeckoView's minSdk went 21 -> 26 in GeckoView 145. So the newest GeckoView
  that can run on API 25 is about 143. It would be frozen: no security updates after that.
- A bundled Chromium WebView cannot replace the system one (the OS only accepts packages listed in its own config), so "bundle Chromium"
  is not an option; GeckoView is a library inside your own app, which is why it can work.
- Size: GeckoView AARs are large (tens of MB per ABI). The APK is arm64-v8a only, which helps. Real size not measured.
- Firefox Reality and Wolvic are Gecko-based VR browsers; neither targets the Go any more. They are evidence that Gecko can render in
  VR on Android, not evidence that it runs on a Go.

## Decision rule
1. Run the YZ.4 browser tests on the Go and read the engine line.
2. WebView Chromium >= ~80 and the test report mostly passes: stay on WebView. Do nothing here.
3. WebView Chromium < 80 or the tests fail badly: this spike is the next step. First check that `maven.mozilla.org` is reachable
   (claude.ai Settings > Capabilities > allow that host), or attach the GeckoView AAR, so the API can at least be compile-checked.
4. Even then, GeckoView on a Go is untested, needs ~hundreds of MB RAM, and has its own rendering path (GeckoSession -> Surface), which
   would need the same frame-to-Godot transport as the WebView path (`WebSurfaceHost`).

## What a backend would need to provide (same contract as WebViewPlugin)
`create/resize/destroy`, `newTab/closeTab/switchTab`, `loadUrl/back/forward/reload/stop`, `touch/mouse/wheel/key/typeText`,
`getFrame/getFrameSeq`, `getState`, `pollEvents`, `evalJs`, downloads. The Godot side (`BrowserWeb.gd`, `WebViewBridge.gd`) already only
talks to that contract, so a second engine would be a second plugin class, not a rewrite of the GDScript.

## Gradle sketch (UNVERIFIED, version and coordinates not checked)
```
repositories { maven { url "https://maven.mozilla.org/maven2/" } }
dependencies { implementation "org.mozilla.geckoview:geckoview-arm64-v8a:143.0.+" }   // coordinates/version NOT verified
```
