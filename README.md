# Horizon Classic

A recreation of the classic **Meta Quest (v47) interface** for the original **Oculus Go**: dock, Library, Store, Settings, Explore, Files, Camera, Browser and real 3D home environments, all running as a launcher on the Go.

Built with **Godot 3.2.2** (GLES2), starting from [OculusGo-dot-Launcher](https://github.com/jonathanhecl/OculusGo-dot-Launcher) by Jonathan Hecl (MIT).

> **Not affiliated with Meta.** Meta, Oculus and Quest are trademarks of Meta Platforms, Inc. This is an independent fan project. See [NOTICE.md](NOTICE.md).

## What it does

- **Quest-style interface**: floating dock, App Library, Settings, Quick Settings, Notifications, Profile. Three looks, switchable under Settings > Experimental: **v47** (default), **v49** and **v50**.
- **Windows**: up to three windows side by side (left / middle / right), movable, resizable, curved, with minimise and close.
- **Home environments**: 17 real 3D environments (Desert Trance, Bubbles, Classic Home, Winter Lodge, Quest Dome, Space Station, Cascadia and more).
- **Explore and Store**: browse apps, environments and events; install apps from the Store (needs a one-time PC step, see below).
- **Files, Camera, Browser**: file manager, screenshots, and a built-in browser.
- **On-screen keyboard**: emoji, voice typing, auto-correct in several languages.
- **Extras**: Do Not Disturb, sleep timer, Wi-Fi file transfer, controller battery in Quick Settings, optional "Back button opens the dock".

## Requirements

- An **Oculus Go** (Android 7.1.1, arm64). It was built and tested on the Go only.
- **Developer Mode** turned on for the headset (Meta/Oculus phone app: your Go > More Settings > Developer Mode).
- A PC with [`adb`](https://developer.android.com/tools/releases/platform-tools) or [SideQuest](https://sidequestvr.com/) to sideload the APK.

## Install

1. Download `HorizonClassic-1.0.0.apk` from the [Releases](../../releases) page.
2. Check the file if you like: its SHA-256 is in the release notes.
3. Plug in the headset, put it on and allow USB debugging, then:
   ```
   adb install -r HorizonClassic-1.0.0.apk
   ```
   (or drag the APK into SideQuest).
4. Open **Horizon Classic** from Unknown Sources in the Go's library.

### One-time permissions (recommended)

Some features need permissions that Android only lets a PC grant. Run these once after installing:

```
adb shell appops set aaa.oculusgodotlauncher.app GET_USAGE_STATS allow
adb shell pm grant aaa.oculusgodotlauncher.app android.permission.READ_LOGS
adb shell pm grant aaa.oculusgodotlauncher.app android.permission.WRITE_EXTERNAL_STORAGE
adb shell appops set aaa.oculusgodotlauncher.app SYSTEM_ALERT_WINDOW allow
adb shell settings put secure install_non_market_apps 1
```

- Usage access and log reading: the Quit / Resume cards and coming back to the launcher after an app closes.
- Storage: Files, Camera and your own environments.
- Unknown sources: installing APKs from the Store.

Updating later: `adb install -r` the new APK. Your settings are kept.

## Using it

- **Back button**: hides / shows the dock (Settings > Experimental > "Back button opens / closes the dock").
- **Hold** a dock icon or Library app to move it, pin it or open its menu.
- **No controller?** Look at a button for about one second (it highlights) and keep looking for three more to click.

## Known problems

Everything found so far is in [OLDUI-GO-KNOWN-BUGS.md](OLDUI-GO-KNOWN-BUGS.md). Nothing here is guaranteed to work on every Go; please open an issue with what you were doing and, if you can, the output of `adb logcat -d | findstr godot`.

## Building from source

Godot **3.2.2** with Android export templates, GLES2, Custom Build enabled, arm64-v8a only. See [BUILD_INSTRUCTIONS.md](BUILD_INSTRUCTIONS.md) (in Spanish) and [OLDUI-GO-CHANGELOG.md](OLDUI-GO-CHANGELOG.md).

You need your own signing key to make a release build. **Never commit `export_presets.cfg` or a keystore**: they are in `.gitignore`.

## Licence

The launcher code is released under the **MIT licence** (see [LICENSE](LICENSE), based on the original project). Third-party material, and artwork that is not covered by that licence, is listed in [NOTICE.md](NOTICE.md).
