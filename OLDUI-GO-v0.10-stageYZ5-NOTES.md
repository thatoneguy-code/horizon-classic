# Stage YZ.5: Menu Lab and the OldUI-Go session menu (version 0.10-stageYZ5a)

Goal: get as close to Meta's own app menu (Resume / Quit / ...) as the original Oculus Go lets an ordinary app go, without root,
without touching Meta's system software, without breaking the three windows, the browser, the Store, startup or the return watcher.
Nothing in this stage has run on a Go. Everything below says which kind of statement it is.

## Three kinds of statement
DOCUMENTED (Meta's own docs / developer forums, see OLDUI-GO-YZ5-FEASIBILITY.md for URLs)
- The Oculus (Home) button is reserved: a press opens the system dialog and no Android events reach the app.
- Back long-press (Gear VR era) opens the universal menu; Back short press reaches the app.
- Volume handling is done by the system.
- A custom launcher can't override Meta's system functionality (only an Oculus for Business headset or an unlocked/rooted OS can).

VERIFIED ON THE PC ONLY (rig, JVM, javac against API 25)
- The Java compiles against API 25 (the three old androidx FileProvider lines in AppManagerPlugin are the usual javac-without-androidx noise).
- VolumePattern: 13 / 13 JVM tests (alternating down-up-down-up in 2.5 s fires; repeats and slow presses never do).
- BrowserTabPolicy 51 / 51, ReturnPolicy 27 / 27 still pass.
- The Menu Lab page, the session card (menu, confirm, info, no-app, with and without artwork) render and call the right plugin methods
  against a stand-in plugin; 44 Settings pages, 0 dead buttons; Store, Startup, browser, three-window rig runs show no script errors.

HYPOTHESES (the Lab exists to settle these on the headset)
H1 A service in its own process still receives android.media.VOLUME_CHANGED_ACTION while another VR app is in front (the VolumeKeyPlugin
   already relies on this broadcast when OldUI-Go itself is in front).
H2 The system log on the Go shows the Oculus button's exit-dialog request (`systemux://dialog/exit`, seen in a Quest 2 log; the user's own
   Go log showed an Oculus SystemUX "exit" dialog). Reading it needs READ_LOGS granted from a PC (`pm grant`, a development permission).
H3 startActivity from a background service brings OldUI-Go over a running VR app without a black screen; the other app pauses, keeps its
   process, and Resume (its launch intent) puts it back without reloading. Four ways to come forward are tested.
H4 killBackgroundProcesses ends the other app once OldUI-Go is in front (it never touches a foreground app).
H5 A 2D overlay window (SYSTEM_ALERT_WINDOW) is NOT visible inside a VR app. The probe tests it.
H6 An accessibility service sees Back / volume key events while a VR app is in front. Optional and off; it only logs.
H7 The small probe process survives while a big VR app uses the memory (heartbeat lines every 30 s show gaps; "RESTARTED by Android" is logged).

## What was built
Java (android/build/src/com/godot/game/):
- MenuLab.java: file-based log (/sdcard/OldUI-Go/menulab.log, else app files dir), options file, pending-menu file.
- MenuLabService.java: probe service in process :menulab, bounded by a timer. Logs broadcasts (volume with direction, close-system-dialogs,
  screen, headset, dock, extra names from /sdcard/OldUI-Go/menulab_actions.txt), input devices (and changes), foreground changes (UsageStats,
  with the app's pid), memory heartbeat, optional system log. Triggers (volume pattern, optional system-log exit dialog, optional accessibility
  volume keys) write a pending request, put the volume back and bring OldUI-Go forward. Tests: front (4 methods), resume, quit, restart,
  overlay, whole cycle. Every test logs before/after pid and latency.
- VolumePattern.java (pure): down-up-down-up within 2.5 s. Restores the volume afterwards. Never consumes a key.
- AppLaunch.java: shared launch intent (VR category first, then launcher, then INFO), quit (killBackgroundProcesses), pidOf (/proc).
  AppManagerPlugin.launchApp now uses it (same three attempts as before).
- MenuLabAccessibility.java + res/xml/menulab_a11y.xml: logs window changes and key events, always returns false. Does nothing until it is
  switched on from a PC with `settings put secure enabled_accessibility_services ...`. canRetrieveWindowContent is off.
- AppManagerPlugin: menuLab* methods, menuResume / menuQuit / menuRestart (also logged), bridge probe and bridge force-stop (only if the
  headset's own local debug port answers; used only for comparison in the Lab).
- Manifest: KILL_BACKGROUND_PROCESSES, READ_LOGS (not granted unless the owner runs pm grant), SYSTEM_ALERT_WINDOW (not granted unless the
  owner runs appops), the :menulab service, the accessibility service entry. GodotApp stores its task id and logs lifecycle lines while the probe runs.

GDScript (scripts/): MenuLabApi.gd (wrapper), MenuLabFake.gd (PC stand-in), SettingsMenuLab.gd (System > Menu Lab page),
SettingsSession.gd (the v47-style card: artwork behind the name, round Restart / OldUI-Go Home / App Info buttons, blue Resume, grey Quit,
confirm step for Quit, info view with version / size / permission summary). MainLauncher._check_session_menu opens the card after a trigger
brought OldUI-Go forward. SettingsPages / SettingsCats register the two pages.

## How to test on the Go (all in System > Menu Lab)
1. Settings > Startup and Return: allow Usage access (needed to follow the front app).
2. Menu Lab > Start the probe (15 minutes). Open YouTube VR (or any app) from OldUI-Go.
3. In the app: press volume down, up, down, up quickly. Press the Oculus button and choose Resume. Press Back. Come back to OldUI-Go and read the log.
4. Menu Lab > "Bring OldUI-Go forward": start it, open the app within 10 s, wait. Does OldUI-Go appear over it? Use "What did you see?" to log what happened. Try the four methods in "How OldUI-Go comes forward".
5. Same for Resume, Quit, Restart, "Whole cycle". Then switch on "Open the menu on a trigger" and try the volume pattern inside the app.
6. Optional PC commands (listed on the page): pull the log; grant READ_LOGS; allow the overlay; switch the accessibility probe on.
Send the log (adb pull, or photograph the page).

## Honest limits already known
- Meta's menu cannot be replaced or intercepted (documented). The best case is: Meta's menu keeps working, and an extra trigger gives OldUI-Go's card.
- If OldUI-Go cannot be put in front of a running VR app cleanly (H3), the card can still be reached after Meta's Quit (return watcher) and from the Lab.
- "Size" in App Info is the app file only; saved data size needs an API newer than the Go's Android.
