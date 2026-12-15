# OldUI-Go v0.10 stage E2: Browser window

## WebView feasibility (honest answer)
* Godot 3.2.2 has **no WebView**. A real one means an Android plugin (Java, gradle build) that draws an Android WebView into a texture.
  I cannot compile or run that here, so I did **not** ship an untested plugin and did not fake one.
* Whether the Go even has a usable WebView is checked on the headset: Settings > Recovery > Compatibility check (WebView row).
  Send me that result; if WebView exists, the plugin route becomes worth building as a separate module.
* So this build ships a real **reader browser** that works today, plus a button that hands any page to the headset browser.

## What the browser does (new "Browser" dock tile -> its own window in the window manager)
* Up to 4 tabs (+ and x on each), back / forward / reload / home, address+search bar with an on-screen keyboard that has URL symbols.
  Words that are not a web address become a DuckDuckGo search.
* Pages are fetched over HTTP/HTTPS (CA bundle added: `res/ca-bundle.crt`, `project.godot [network]`) and shown as readable text:
  headings, paragraphs, lists, links (tap to follow), picture links (tap to view the picture, png/jpg/webp/bmp), redirects, error pages (404, no internet, TLS failure).
* Bookmarks (4 starter ones) and history (200) saved in `user://browser.json`, tabs are restored on the next start. Remove buttons, Clear history.
* Up / Down / Top buttons scroll long pages. "Browser" button opens the current page in the headset browser.
* It is one of the managed windows: dock tile, Windows page, minimise/close, layouts and snapping, at most three windows open at once
  (the oldest unfocused one is minimised, with a notification).

## What it cannot do (by design of a reader view)
No JavaScript, no CSS layout, no video/audio, no forms or logins, no downloads, no inline pictures (picture links only). Sites that need JavaScript will show "Nothing readable here".

## Tested (PC simulation, local test web server)
Opening through the dock path, load + parse, link follow, back, forward, bookmark toggle, history, new tab, 404 page, picture viewer, history list.
**Not tested:** HTTPS (the sandbox only has a proxy, so I could not reach a real site), anything on the Oculus Go, the project.godot CA setting being exported into the APK.
If HTTPS pages say "certificate wasn't trusted", tell me; the fix is adding `*.crt` to the export's non-resource filter (your export_presets.cfg, which I never touch).
Typing in the bar and tapping links by controller ray is untested (I called the same functions directly).

## Also in this build
Environment brightness/motion, Bubbles support (stage E), Experimental Lab (partly verified, see stage E notes).
