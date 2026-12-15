# Stage YZ.4: a real web browser (version `0.10-stageYZ4`)

**Needs an APK re-export** (new/rewritten Java: `WebViewPlugin`, `WebTab`, `WebSurfaceHost`, `WebInput`, `WebInjected`, `BrowserTabPolicy`; the manifest is unchanged). The first YZ.4 zip forgot to enable the plugin: `android/build/AndroidManifest.xml` `plugins` value must read `AppManagerPlugin|VolumeKeyPlugin|WebViewPlugin` (fixed in `oldui-go-stageYZ4b.zip`). Without it Godot 3.2.2 skips the plugin and the Browser says it is using the reader.
**Honest status: none of this has run on an Oculus Go, or on any Android device.** It was built and checked on a PC (see "What was tested where").

## 1. What the browser was before
- Default mode: a **reader** (`BrowserEngine.gd`): fetches HTML over HTTP and draws text, links and images. No JavaScript, no CSS layout, no forms, no video, no downloads.
- An experimental WebView mode existed behind a Lab switch (off by default, never run on a headset). It drew the page into a software Bitmap at 4 pictures a second, shared one WebView between all tabs, and could only tap. Software drawing cannot show `<video>` or WebGL (Chromium's own docs say so).

## 2. Engines looked at
Sources are public pages found by search (Chromium docs, Mozilla bug tracker/support pages, APKMirror). **Nothing below was tested on a Go.**

| Engine | Runs on Android 7.1.1 (API 25)? | JS / modern HTML+CSS | Video / audio | WebGL | Embeddable in an OldUI-Go window? | Needs something external? | Verdict |
|---|---|---|---|---|---|---|---|
| **Android System WebView** (what the Go ships, version unknown) | Yes, it is part of the OS (`android.webkit.WebView`, API 1+) | As modern as the Go's installed Chromium; **unknown** | Hardware decode where the Go's codecs allow; H.264/VP8/VP9 typical; no DRM | Yes when hardware drawn | **Yes**: render into a VirtualDisplay and copy frames into a Godot texture | No | **Chosen.** Only option that needs nothing installed and can be embedded. Quality depends on the Go's WebView version. |
| **Chrome / Chromium WebView app updated from a store** | Chrome 119 is the last Chrome for Android that supports Android 7; WebView 119 lists min Android 7.0 | Good (2023-era) | Good | Yes | Same as above | The user would have to update the system WebView (on the Go this is not guaranteed to be possible; the OS only accepts packages in its own list) | Not something OldUI-Go can install or force. If it is updatable on the Go, the chosen engine simply gets better. |
| **Bundled Chromium (own copy in the APK)** | n/a | n/a | n/a | n/a | No: Android only loads a WebView provider the OS lists | n/a | **Not possible** without system changes. |
| **GeckoView (Firefox)** | Up to about version 143 (Mozilla dropped Android 5-7 after Firefox 143; GeckoView minSdk became 26 in 145) | Good, but frozen at 143: no security updates after | Good | Yes | Probably (own rendering path; needs the same frame transport) | No (library inside the APK) but tens of MB per ABI and more RAM | **Fallback plan only.** Not built: its Maven host is unreachable from the build machine, so it cannot even be compile-checked. See `spikes/gecko/`. |
| **Firefox Reality / Wolvic** | Reality: Mozilla ended Go support; Wolvic does not target the Go | n/a | n/a | n/a | They are separate apps with their own windows, not embeddable | Yes | Can be launched from the Store, but not inside an OldUI-Go window. |
| **Stock Oculus browser** | Yes | Old Chromium | Yes | Yes | No (separate app) | Yes | Still available as "Open in headset browser". |
| **The old reader** | Yes | None | None | None | Yes | No | Kept as the fallback ("Switch to reader"). |

## 3. Architecture chosen
One real Android **WebView per tab**, hardware drawn into a private **VirtualDisplay**; every changed frame is copied out (ImageReader, RGBA) and shown by a Godot `TextureRect` inside the Browser window.

```
Godot window (BrowserWindow.gd, BrowserWeb.gd, WebViewBridge.gd)
   |  touch / mouse / wheel / keys / typing        ^ frames (bytes) + state JSON + events
   v                                               |
WebViewPlugin.java  ---- WebTab (one WebView per tab) ---- WebInput (MotionEvents / KeyEvents)
        |                         |
        +---- WebSurfaceHost: VirtualDisplay + Presentation (hardware drawn) -> ImageReader -> 3-buffer ring
                      fallback: 1-px attached view + software Bitmap (no video/WebGL) after 6 s without a frame
```
- Why not draw the WebView into a Canvas: software drawing loses `<video>` and WebGL. Why not a SurfaceView/overlay: the VR compositor has no place for a flat Android view; a texture can sit on the curved/flat window like any other.
- **Tabs**: up to 4. By default only 2 WebViews stay alive; older ones are saved (`saveState`) and discarded (LRU, never the active tab), then restored when opened. "Tabs kept in memory" in the menu: 1, 2 or 3.
- **Windows**: it is still the Browser window: slots, three-window limit, resize, flat/curved all apply. The page frame size follows the window content area x the "Picture" setting (Fast 0.6 / Balanced 0.8 / Sharp 1.0, max 1280x800).
- **Minimise** pauses the page (timers, video); restore resumes. Closing the window destroys all WebViews and the display.
- **Input**: pointer works as a finger (touch) or as a mouse (hover, wheel scroll, clicks) - menu "Pointer acts as". Typing: tapping a text field opens the on-screen keyboard (only after a click, so a page cannot pop it up on its own); keys are sent as real key events, characters that have no key are inserted by script.
- **Fullscreen video**: the page's fullscreen request enlarges the frame to 1280x800 with an "Exit full screen" button.
- **Downloads**: http/https only, through Android's DownloadManager into `Download/` (cookies and user agent passed along); status line reports start/finish/failure.
- **Menu** (the "..." toolbar button / right column "Menu"): desktop site, text size, pointer mode, picture quality, tabs in memory, new tab, run browser tests, save test report, clear cookies+cache, open in headset browser, switch to reader. It also shows the engine line (package, version, Chromium) and warns if Chromium is older than 80.
- **Switches**: Settings > Lab (Experimental) > "Real web browser (WebView)" is now **on by default**; off = reader only. It is still in the safe-mode off list, so Recovery's safe mode turns it off.
- The page can't open other apps (intent:, market: etc. are blocked); camera, microphone and location are always denied; JS dialogs are shown in the status line (alerts) or cancelled (confirm/prompt); pop-ups only open on a user tap.

## 4. Limits (said plainly)
1. **No DRM** (Widevine etc.): Netflix, Disney+, most paid streaming will not play. YouTube and plain H.264/VP8/VP9 video are the realistic targets, and only if the Go's WebView and decoders cope.
2. The Go's WebView version is **unknown**. Everything about "modern sites" depends on it. Chrome 119 is the newest possible on Android 7; a Go that never updated its WebView may be far older (Chrome 70s?). That is a guess, not a finding.
3. The hardware path (VirtualDisplay + Presentation) is the documented method, but nobody has shown it works inside the Go's VR-mode activity. If it fails, the 6-second watchdog falls back to software drawing (works for ordinary pages, no video/WebGL) and the status line says so.
4. Frame copy: each changed frame is ~0.9-2.8 MB (e.g. 1150x602 RGBA = 2.8 MB) through JNI. Pulls are capped at about 15 per second (`MIN_PULL` 0.066 s). **The real frame rate and CPU cost on a Go are unmeasured.** Expect it to be fine for reading pages and sluggish for fast video; I can't promise more.
5. Memory: a Chromium WebView process is heavy (rough order: 100-300 MB per live page; **unmeasured**). That is why only 2 live tabs by default. On a device with ~3 GB total, with Godot already using a lot for environments, a heavy page can get the launcher killed by Android. The Settings > Lab switch and Recovery are the escape hatches.
6. Single WebView renderer process on API 25 (no multiprocess isolation to speak of): a hung page can hang the whole browser; use Close on the tab or window.
7. `blob:` and `data:` downloads are not supported. Uploads (file pickers) are not supported.
8. An `OldUIGo` JavaScript object is exposed to every page/frame (it only reports text-field focus/blur so the keyboard can open). It cannot do anything else, but it is there.
9. Audio from a minimised window is not promised (minimise pauses the page).
10. Bookmarks, history, search, address bar, back/forward/reload and tabs are the existing OldUI-Go ones (unchanged).

## 5. What was tested where
| Thing | PC rig (Godot) | PC JVM | PC desktop Chrome 158 | javac vs API 25 | **Real Go** |
|---|---|---|---|---|---|
| Tab/limit logic (`BrowserTabPolicy`: LRU discard, frame size, density, desktop UA, URL filter, file names) | - | **51/51 pass** | - | compiled | not tested |
| All six browser Java files | - | - | - | **compiled clean** (1 `this-escape` warning, same as other plugins) | not tested; never run on Android |
| Browser window with a stand-in plugin: start, navigate, title sync, texture, tabs, new/close/switch, keyboard open rules, live typing, Enter, fullscreen in/out, menu choices (desktop, zoom, pointer, quality, live tabs), touch vs mouse vs hover vs wheel, download/blocked/alert/too-many-tabs messages, mode-fallback message, minimise/restore pause, close = destroy | **tested** | - | - | - | not tested |
| Reader fallback with the Lab switch off | **tested** | - | - | - | not tested |
| Test suite in the rig: server start (port 18765), pack of 17 files, test tab opens, report saved with a faked page result | **tested** | - | - | - | not tested |
| Test server: echo, redirects, cookies, status codes, 1 MiB download, ranges, traversal refused, POST | tested with curl against the Godot server | - | - | - | n/a |
| Pack bytes == source bytes (index.html, h264.mp4) | **identical** | - | - | - | n/a |
| Compatibility suite (JS, CSS, HTML5, media, WebGL, navigation) | - | - | **84 pass / 0 fail / 18 info** (these prove the *page* works; H.264, VP8, VP9, WAV/MP3/Ogg, WebAudio, WebGL 1 and 2 passed there) | - | **NOT tested** |
| 43 Settings pages dead-button scan, three-window layout, window system regression | **0 dead / no errors** | - | - | - | not tested |

Not tested anywhere: the real WebView, the VirtualDisplay path, ImageReader copies, DownloadManager, on-device typing, fullscreen on a headset, anything about Chromium versions on the Go, GeckoView, and the PowerShell install blocks (never executed).

## 6. How to test it on the Go (this is the step that matters)
1. Install the build (see the report message for the exact blocks), open OldUI-Go once by hand.
2. Open **Browser**. Look at the status line: "hw draw ..." = fast path; "slow drawing" = fell back to software.
3. Browser menu > read the **Engine** line (package, Chromium version). Please send me that line.
4. Browser menu > **Run browser tests**; press the buttons the page asks for; press Finish; then Browser menu > **Save test report**. It writes `/sdcard/OldUI-Go/browser_test_report.json` (and `user://browser_test_report.json`). Pull it with `adb pull /sdcard/OldUI-Go/browser_test_report.json .` and send it.
5. Try YouTube / a normal news site / a video file and tell me what fails.

## 7. What a failed result means
- Engine line shows Chromium < 80: the WebView is too old; next step is the GeckoView spike (`spikes/gecko/`), which needs `maven.mozilla.org` allowed on the build machine (claude.ai Settings > Capabilities) to even be compile-checked.
- "slow drawing": the hardware path does not work in VR mode; I'd then need the error text from the status line / report (`error` field) to pick another transport.
- Pictures/s very low: lower "Picture" to Fast; send the number.

## 8. Technical notes
- `WebView.evaluateJavascript` returns a JSON-encoded string, so a JS `JSON.stringify` result is double encoded; `BrowserTests._write` decodes twice.
- `WebView.getCurrentWebViewPackage()` is API 26+; on API 25 the plugin uses reflection on `WebViewFactory.getLoadedPackageInfo()` and the Chromium version from the user agent.
- Godot 3.2.2: a `PoolByteArray` read out of a Dictionary is a copy; the test server writes it back (this was a real bug found by the rig).
- The loose test files are not exported (`export_filter=all_resources`), so they are packed into `browser_tests/pack.res` by `tools/pack_browser_tests.gd`; if the pack is missing the server serves `res://browser_tests/src/` (PC only).
- PC helpers: `tools/browser_server_run.gd` (serve the suite to a desktop browser), `tools/browser_pc_run.js` (headless Chrome through DevTools), `tools/BrowserTabPolicyTest.java`.
