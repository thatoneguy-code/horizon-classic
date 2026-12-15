# Horizon Classic

The classic Meta Quest (v47) interface, rebuilt as a launcher for the **Oculus Go**: dock, Library, Store, Settings, Explore, Files, Camera, Browser and real 3D home environments, on a headset that never got them.

Built with **Godot 3.2.2** (GLES2), starting from [OculusGo-dot-Launcher](https://github.com/jonathanhecl/OculusGo-dot-Launcher) by Jonathan Hecl (MIT).

> **Unofficial fan project. Not affiliated with, endorsed by, or supported by Meta.** Meta, Oculus and Quest are trademarks of Meta Platforms, Inc. See [NOTICE.md](NOTICE.md).

## Features

- **Quest-style interface:** floating dock, App Library, Settings, Quick Settings, Notifications and Profile, in three looks: v47, v49 and v50
- **Windows:** up to three side by side, curved, with minimise and close
- **17 real 3D home environments**
- **Explore and Store:** browse apps and environments, and install apps from the Store
- **Files, Camera and Browser**
- **On-screen keyboard** with emoji, voice typing and auto-correct in several languages
- **Extras:** Do Not Disturb, sleep timer, Wi-Fi file transfer

## Requirements

- An **Oculus Go** (Android 7.1.1). Built and tested on the Go only.
- **Developer Mode** on for the headset (phone app: your Go > More Settings > Developer Mode)
- A Windows, Mac or Linux PC with [`adb`](https://developer.android.com/tools/releases/platform-tools), or [SideQuest](https://sidequestvr.com/)

## Install

1. Download `HorizonClassic-1.0.0.apk` from the [Releases](../../releases) page (about 558 MB).
2. Optional: check the download. Its SHA-256 is in the release notes.
3. Plug in the headset, put it on and accept the **Allow USB debugging** prompt, then run:

   ```
   adb install -r HorizonClassic-1.0.0.apk
   ```

   You can also drag the APK into SideQuest.
4. Open **Horizon Classic** from **Unknown Sources** in the Go's library.

**If you tried an earlier test build,** uninstall it first (`adb uninstall aaa.oculusgodotlauncher.app`). This release is signed with a different key, so Android won't install over the old one, and settings in the old build are lost.

**Updating later:** run `adb install -r` with the new APK. Your settings are kept.

## One-time setup

Some features need permissions that only a PC can grant. With the headset plugged in, run these once after installing:

```
adb shell settings put global install_non_market_apps 1
adb shell settings put secure install_non_market_apps 1
adb shell pm grant aaa.oculusgodotlauncher.app android.permission.READ_LOGS
adb shell pm grant aaa.oculusgodotlauncher.app android.permission.WRITE_EXTERNAL_STORAGE
adb shell appops set aaa.oculusgodotlauncher.app SYSTEM_ALERT_WINDOW allow
adb shell appops set aaa.oculusgodotlauncher.app GET_USAGE_STATS allow
```

Then restart the app so it picks them up:

```
adb shell am force-stop aaa.oculusgodotlauncher.app
```

### What each one is for

**Required for the Store: the first two lines (Unknown sources).**
Android blocks the Store from installing apps until Unknown sources is switched on, and only a PC can switch it on. **Skip this and the Store gets stuck on "Android is blocking installs."** After running it, go back to the Store and tap **Try again**.

**Storage (`WRITE_EXTERNAL_STORAGE`):** lets Files, Camera and the Gallery read the headset's storage, and lets you add your own environments.

**Log access (`READ_LOGS`) and overlay (`SYSTEM_ALERT_WINDOW`):** let the launcher notice when an app closes and bring itself back.

**Usage access (`GET_USAGE_STATS`), optional:** lets the launcher see which app is in front. It powers the **Quit / Resume cards** and **coming back to the launcher after an app closes**. Without it the launcher still works, but those features don't. You can also allow it inside the app instead of using the command: **Settings > Startup and Return > Allow usage access**.

## Known problems

- Tested on the Oculus Go only. It may not work on other headsets.
- This APK is a **debug-engine build signed with the release key**. A release-engine build crashed on start-up, and that is being investigated.
- The full list is in [OLDUI-GO-KNOWN-BUGS.md](OLDUI-GO-KNOWN-BUGS.md).

Found a bug? Open an issue and say what you were doing. If you can, add the output of:

```
adb logcat -d | findstr godot
```

## Building from source

You need Godot **3.2.2** with Android export templates, GLES2, Custom Build enabled, and arm64-v8a only. See [BUILD_INSTRUCTIONS.md](BUILD_INSTRUCTIONS.md) (in Spanish) and [OLDUI-GO-CHANGELOG.md](OLDUI-GO-CHANGELOG.md).

To make a release build you need your own signing key. **Never commit `export_presets.cfg` or a keystore.** Both are in `.gitignore`.

## Licence

The launcher code is under the **MIT licence** (see [LICENSE](LICENSE)), based on the original project. Third-party material and artwork that isn't covered by that licence is listed in [NOTICE.md](NOTICE.md).
