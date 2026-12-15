# Stage YX.3 - start when the headset starts, return when an app closes

Status: built, **not packaged**. Version string `0.10-stageYX3`. Needs an APK re-export (new Java and a manifest change).
Tested on: PC rig (GDScript page), PC JVM (decision logic, /proc scan), javac against the API 25 jar (all Java). **Not tested on an Oculus Go.**

## 1. What the Go and Android 7.1.1 actually allow

| Question | Answer for Android 7.1.1 (API 25) | Used? |
|---|---|---|
| Can an app start itself at boot? | Yes: `BOOT_COMPLETED` / `RECEIVE_BOOT_COMPLETED`. Android does not send it to an app that was never opened since install/update ("stopped state"). | Yes, with retries |
| Can an app start an activity from the background? | Yes on API 25. (The restriction arrives in Android 10.) | Yes |
| Can an app ask "which app is in front?" | `getRunningTasks` / `getRunningAppProcesses` return only the app's own data since API 21/22. `UsageStatsManager.queryEvents` works (MOVE_TO_FOREGROUND / MOVE_TO_BACKGROUND) but needs the special Usage access permission. | Yes (UsageStats) |
| How is Usage access granted without root? | Settings > Usage access (the Go's firmware may not have the screen), or `adb shell appops set <package> GET_USAGE_STATS allow` (shell-level, not root, nothing system-wide changes). The app can send that same command to the headset's own debug service when it is reachable, the way silent install already does. | Yes, three routes |
| Can the app see whether another app's process is alive? | `/proc/<pid>/cmdline` is readable on Android 7; newer Android hides it. | Best effort: alive / dead / unknown |
| Foreground service needed? | Not on API 25 (`FOREGROUND_SERVICE` is API 28+). A short-lived started service is enough. | Plain service, never restarted |
| Accessibility service? | Could see window changes, but must be switched on by hand, is far more invasive and is meant for assistive tools. | Rejected |
| Make OldUI-Go the real Android HOME (via adb)? | Already supported by the manifest and `install_oculus_go.ps1 -Action home`; Android then returns to home itself. Not verified on a Go, replaces the Oculus home, and the controller's Oculus button may still open the stock home. | Left as the optional existing route, not changed |
| Root, system partitions, disabling VrShell | Not used. Disabling VrShell kills the VR compositor (AGENTS.md). | No |

**There is no supported "an app I launched has exited" callback in Android for other apps.** Everything below is the safest reliable approximation.

## 2. How it works

**Start at boot** (`BootCompletedReceiver` + `ReturnWatchService` ACTION_BOOT)
1. Android sends BOOT_COMPLETED. The receiver stores the time and count (shown in Settings), checks the "Open OldUI-Go when the headset starts" switch, and starts OldUI-Go immediately.
2. A helper service then checks 4 s, 12 s and 26 s after boot whether OldUI-Go is in front and launches it again if not (the Oculus home can start after us and cover us). It stops as soon as OldUI-Go is in front, or after three tries.

**Return after an app** (`AppManagerPlugin.launchApp` -> `AutoReturn.onLaunched` -> `ReturnWatchService` ACTION_WATCH -> `ReturnPolicy`)
- Only an app launched from OldUI-Go starts a watch. Own package and the stock home packages are refused.
- The service reads UsageStats events once a second and the `/proc` state of the last watched app, and asks `ReturnPolicy.tick()`.
- Policy (pure Java, tested on a PC):
  - OldUI-Go still in front or the stock home flashing while the app starts: ignored (up to 20 s); no app within 45 s: stop.
  - The app opens another app or activity (YouTube -> browser): navigation, nothing happens, the watch follows the new app.
  - System dialogs (`android`, system UI, installer, settings, system utilities) are ignored.
  - Stock home in front after the app: process gone -> return after 1.2 s (crash, force-close); process alive or unknown -> return after the chosen wait (default 5 s).
  - Home goes away again before the wait ends (menu closed): no return.
  - You arrive in OldUI-Go yourself: the watch ends.
  - Loop protection: at most 2 returns per launch, at least 10 s apart (a second try happens only if the home is still in front 8 s later), then it gives up and logs why.
- The return is `startActivity` of OldUI-Go with `NEW_TASK | REORDER_TO_FRONT` (GodotApp is `singleTask`, so the running copy is reused, no restart, no `onNewIntent` loop). Nothing calls startActivity from `onResume`.

**Why Java and not GDScript:** Godot stops running while another app is in front, so GDScript can never notice an app closing.

**Settings** (System > Startup and Return): two switches, wait time, usage-access status with Allow (tries local debug service, then Android's Usage access screen, then shows the PC command), Test the return (8 s timer, jumps to the front once), and the last 10 log lines with Clear. The options live in `settings.cfg` and are copied to Java's SharedPreferences at every start and every change (the boot receiver cannot read `settings.cfg`).

## 3. Limits you should know about
1. **Usage access is required** for returning. Without it the switch is inert and the page says "Not allowed yet".
2. **Oculus button menu vs closed app.** While the Oculus menu is open the stock home is in front and the app is only paused, which looks the same as "closed". `/proc` says the process is alive in both cases, and a normally closed Android app usually stays alive in the background too, so the wait time is the only separator. Default 5 s; a quick menu visit does not trigger it, a long one does. Raise the wait or turn it off if it interrupts you.
3. **Boot** only works once OldUI-Go has been opened by hand since the last install/update.
4. The helper can be killed by the system; then there is no return for that launch (no persistent notification is used).
5. Apps not started from OldUI-Go are never watched.
6. Everything about the Go's real behaviour (which package its home reports, whether the Usage access screen exists, whether the debug service accepts `appops`, whether `/proc` is readable, boot timing) is **unverified**; the Return log records what the headset really did so the next step can be fixed from facts.

## 4. What to test on the Go (not done)
1. Install, open OldUI-Go once, Settings > System > Startup and Return. Allow usage access (try the Allow button; else run the shown `adb shell appops ...` line).
2. Open YouTube from OldUI-Go, press back / the Oculus button > quit. Expect OldUI-Go within the wait. Read the log lines.
3. Open the Oculus button menu in an app and wait: does it interrupt you? Try 10 s and 20 s.
4. Open an app that opens another app; expect no return until the last one ends.
5. Force a crash or Force stop: expect return in about a second.
6. Restart the headset with "Open OldUI-Go when the headset starts" on: does the log show "boot broadcast received"? Does OldUI-Go end up in front?
7. Turn each switch off and repeat.
If the log shows a different stock-home package name, send it so it can be added.

## 5. Test results (labelled)
- **PC JVM** (`tools/ReturnPolicyTest.java`, compile and run per the lines below): 27 passed, 0 failed.
- **Android compile only** (javac `-source 8 -target 8` against `android25.jar`, with stub classes for the Godot plugin classes kept outside the project): all 46 classes compile. Nothing run on Android.
- **PC rig, stand-in plugin**: options persisted and synced, delay dropdown, grant routes (granted / opened screen / PC command), Test, log view and clear, PC notice; dead-button scan 43 Settings pages 0 dead; Store and Events dead scan 0; three-window layout, window height, startup check: no script errors.
- **Go**: nothing tested.

Run the JVM test (stubs for Godot classes: see `work/jt/stub`, not part of the project):
```
javac -source 8 -target 8 -cp android25.jar -sourcepath <godot-stubs>:android/build/src -d out android/build/src/com/godot/game/{ReturnPolicy,AutoReturn,ReturnWatchService}.java
javac -source 8 -target 8 -cp out:android25.jar -d out tools/ReturnPolicyTest.java
java -cp out:android25.jar com.godot.game.ReturnPolicyTest
```
