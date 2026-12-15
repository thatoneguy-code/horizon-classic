# WebView browser (Stage X): what is in the build, what you have to do, what is NOT proven

Status: **in the build, off by default, never run on a Go.** The Java half (`android/build/src/com/godot/game/WebViewPlugin.java`)
compiles with javac against android-25 and the real godot-lib. The Godot half (`scripts/WebViewBridge.gd`, `scripts/BrowserWeb.gd`,
wired into `scripts/BrowserWindow.gd`) is tested on the PC against a fake plugin. Nobody has seen a real page render on a Go yet.

## To try it (one edit, in your file)
1. In `export_presets.cfg`, in the Android preset's options, add the line `plugins/WebViewPlugin=true`
   (next to `plugins/AppManagerPlugin=true`). I never edit that file for you. Re-export the APK, install it.
2. On the headset: Settings > Experimental Lab > "Real web browser (WebView)" ON.
3. Open the Browser window, type an address. With the plugin missing you get the reader and a one-line reason.

## How it behaves
- A tap/drag with the trackpad becomes a touch on the page (links, scrolling by dragging). Swipes scroll. Up / Down / Top buttons scroll too.
- "Type" opens the on-screen keyboard; Done inserts the text into the field the page has focused and presses Enter (search boxes work that way).
- Back / forward / reload use the WebView's own history. Address bar and tab titles follow the page.
- One WebView is shared by all tabs: switching a tab reloads its address (the page state is not kept).
- "Reader" in the window switches back to the old reader browser for that session. Turning the Lab switch off does the same.
- The WebView is created when the Browser window opens and destroyed when it closes (frees memory). Minimising keeps it.
- Safe mode forces the switch off.

## Honest limits (not measured on a Go)
- The page is drawn off-screen into a 920x482 bitmap and copied to Godot a few times a second (4/s while something happens, then 1 per 1.5 s).
  Expect a slideshow, not smooth scrolling. Video will not be smooth. Pages are laid out at 920 px wide.
- A WebView that is never attached to a window sometimes stays blank, so the plugin attaches it (1 px, almost transparent) to the activity.
  Whether that works in VR mode on the Go is exactly what is unknown.
- Text input is injected with JavaScript into the focused element: it will not work on every site (canvas editors, some custom inputs).
- Images, CSS, JavaScript, links, search: all depend on the system WebView on the Go (an old Chromium). Nothing is claimed until you test it.

## What to report back
Does the Browser window show a page at all, how many seconds per frame, do taps open links, does scrolling by dragging work, does typing + Done fill a search box.

(YZ.4: the preset line above is NOT what enables the plugin; the manifest `plugins` value is. See known bug 94.)
