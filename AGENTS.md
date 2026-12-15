# AGENTS.md — OculusGo-dot-Launcher

A VR home launcher for the **Oculus Go** headset, built with **Godot 3.2.2** and GDScript.
Inspired by [QuestAppLauncher](https://github.com/woroko/QuestAppLauncher) (a Unity project for the same family of devices).

---

## Project Overview

This is a fully functional 3D VR launcher that runs directly on the Oculus Go. It replaces the default Oculus home shell and lets the user browse installed apps, explore the file system, play local video, and configure the headset — all from inside an immersive VR environment.

**Key interactions are headset-first**: the primary input is the user's **gaze** (where the head is pointing), augmented by volume buttons remapped as click/back, and optionally the Oculus Go 3DOF controller when paired.

---

## Tech Stack

| Layer | Technology |
|---|---|
| Engine | Godot 3.2.2 stable |
| Language | GDScript (Godot 3.x syntax — `onready`, `yield`, `export`, `extends`) |
| Renderer | GLES2 (mandatory for Oculus Go) |
| VR plugin | `godot_ovrmobile` (GDNative, `.gdnlib` + `.gdns`) |
| Android plugins | `AppManagerPlugin.java`, `VolumeKeyPlugin.java` (custom Godot 3.x plugins) |
| Build system | Android Custom Build — Gradle 5.6.4, Android SDK API 29, **JDK 8 required** |
| Architecture | `arm64-v8a` only |
| Target API | Android 10 / API Level 29 |

> **Godot version is fixed at 3.2.2.** Do NOT upgrade to Godot 4. The entire codebase uses 3.x API (`ARVRServer`, `ARVROrigin`, `ARVRController`, `Spatial`, `onready`, etc.).

---

## Repository Layout

```
/
├── scenes/                  # .tscn scene files
│   ├── MainLauncher.tscn    # Root scene (entry point)
│   ├── FileExplorer.tscn    # /sdcard file browser panel
│   └── GazeConfirmationMenu.tscn  # Look-down-to-confirm overlay
├── scripts/                 # GDScript logic
│   ├── MainLauncher.gd      # Scene root: VR init, pointer routing, gaze-confirm state machine
│   ├── AppManager.gd        # App grid (3 backends: plugin / pm / mock)
│   ├── GazePointer.gd       # RayCast-based gaze cursor + dwell system
│   ├── ControllerPointer.gd # ARVRController-based laser beam pointer
│   ├── InteractivePanel3D.gd # 3D→2D input bridge (gaze/controller → Viewport mouse events)
│   ├── InteractiveArea3D.gd  # Simpler Area-based gaze target (signals only)
│   ├── InputManager.gd      # Volume key → click/back + long-press volume control
│   ├── GazeConfirmationMenu.gd # Progress bar overlay for gaze confirm
│   ├── FileExplorer.gd      # /sdcard file browser (APK install / safe delete)
│   ├── FloorPlatform.gd     # Keeps the floor quad under the camera at y=0
│   ├── DebugConsole.gd      # In-VR debug log panel (button/axis polling)
│   └── LanguageManager.gd   # Autoload i18n (en / es), persisted in settings.cfg
├── android/build/           # Android custom build template (do NOT delete)
│   └── src/com/godot/game/
│       ├── AppManagerPlugin.java   # Lists apps + launches them + system shortcuts
│       ├── VolumeKeyPlugin.java    # Intercepts Android volume key events natively
│       └── GodotApp.java           # Hooks dispatchKeyEvent into VolumeKeyPlugin
├── addons/godot_ovrmobile/  # OVR Mobile GDNative plugin (.gdnlib + .gdns + .so libs)
├── shaders/
│   └── MatrixGrid.shader    # Animated matrix-grid background shader
├── res/                     # Background skybox images (6 options)
├── ui/
│   └── Theme.tres           # Global Godot theme resource
├── project.godot            # Project config (autoloads, input map, GLES2, sensors)
├── export_presets.cfg       # Android export preset (Oculus Go / arm64-v8a)
├── BUILD_INSTRUCTIONS.md    # Detailed build setup guide (SDK, JDK, NDK quirks)
├── deploy_to_oculus_go.ps1  # ADB deploy helper script
└── AGENTS.md                # This file
```

---

## Architecture

### VR Initialization (`MainLauncher.gd`)

The scene root tries VR interfaces in order:

1. **OVRMobile** (official Oculus plugin) — enables full positional tracking at 72 fps
2. **Native mobile** (Godot built-in) — fallback with manual display parameters
3. **Manual gyroscope** — last resort using `Input.get_gyroscope()` when no interface works

On **PC/editor** mode, `is_vr_active = false` and `FallbackCamera` is made current. Mouse movement emulates the gaze direction.

Key export variable: `debug_mouse_as_joystick = true` (in `MainLauncher.gd`) controls whether the mouse simulates the gaze pointer (false) or the controller laser beam (true) in PC debug mode. Toggle with the `C` key.

### Dual Pointer System

Two pointers coexist:

| Script | Type | When active |
|---|---|---|
| `GazePointer.gd` | `RayCast` under `ARVRCamera` | Always, unless controller is active or `debug_mouse_as_joystick` is on |
| `ControllerPointer.gd` | `ARVRController` | When `get_is_active()` returns true, or debug forced with `C` |

Both pointers call `handle_gaze_input(collision_point, click)` on the collider they hit. Any 3D node that wants to be interactive must implement this method (and optionally `handle_gaze_exit()` and `handle_scroll(vector)`).

### 3D Panels → 2D Viewports (`InteractivePanel3D.gd`)

All UI is rendered into off-screen `Viewport` nodes and texture-mapped onto `MeshInstance` (QuadMesh) planes. `InteractivePanel3D` converts 3D collision points into 2D viewport coordinates and injects `InputEventMouseMotion` / `InputEventMouseButton` events directly into the viewport, making all standard Godot UI controls work without modification.

### Gaze Confirmation System

When no controller is paired, actions that need explicit confirmation use a **look-down-to-confirm** gesture:

1. Pointer dwells on a target → `gaze_dwell_completed` signal fires (5-second timer)
2. `MainLauncher._on_gaze_dwell_completed()` stores the target and enters `"confirming"` state
3. `GazeConfirmationMenu` appears with a progress bar
4. User looks down ≥20° → action is confirmed
5. User looks up ≥15° or turns ≥25° left/right → cancelled

Constants: `GAZE_CONFIRM_TIME = 5.0`, `GAZE_CONFIRM_PITCH = 20.0`, `GAZE_CANCEL_PITCH = 15.0`, `GAZE_CANCEL_YAW = 25.0`

### Input Mapping (Oculus Go hardware buttons)

The Oculus Go has **no touchscreen** and no USB keyboard. Physical buttons are repurposed:

| Physical button | Short press | Long press (>800ms) |
|---|---|---|
| Volume Down | Click / Select (`short_press_up`) | Lower master volume |
| Volume Up | Recenter HMD (`short_press_down`) | Raise master volume |

This mapping is handled jointly by `VolumeKeyPlugin.java` (Android) and `InputManager.gd`.

Input actions in `project.godot`:
- `ui_click_alternativo` → Volume Down key / Left mouse button / Space
- `ui_atras_alternativo` → Volume Up key / Right mouse button / Escape

The inversion flag `invert_volume_actions` in `InputManager.gd` swaps these roles.

### App Manager (`AppManager.gd` + `AppManagerPlugin.java`)

Three-tier fallback:
1. **`AppManagerPlugin`** (Android custom build) — lists all non-system apps with icons (base64 PNG), classifies them as `GO` / `GEAR` / `QUEST` / `APP`
2. **`pm list packages -3`** (Android, no plugin) — lists packages only, no icons
3. **Mock list** (PC/editor) — hardcoded list of known apps for UI testing

App type badge colors: `GO` = cyan, `GEAR` = purple, `QUEST` = green, `APP` = grey.

### Language Manager (`LanguageManager.gd`)

Autoload singleton registered as `Language`. Supports `en` and `es`. All UI strings go through `Language.translate("KEY")`. Persisted in `user://settings.cfg` under `[system] language`.

To add a new language: add a new key in the `translations` dictionary and add the locale to `set_locale()`.

### Settings Persistence

All user settings are stored in `user://settings.cfg` (Android: `/data/data/<package>/files/settings.cfg`):
- `[system] language` — locale string
- `[system] show_gaze_cursor` — bool

---

## Android Plugin Architecture

Both Java plugins live in `android/build/src/com/godot/game/` and are registered in `AndroidManifest.xml` via `<meta-data>` tags.

### `AppManagerPlugin`

Exposes these methods to GDScript via `Engine.get_singleton("AppManagerPlugin")`:

| Method | Returns | Description |
|---|---|---|
| `getInstalledAppsJson()` | `String` (JSON array) | All non-system apps with name, package, type, icon (base64 PNG) |
| `launchApp(packageName)` | `void` | Tries VR intent first, then standard launcher intent |
| `launchSystemSettings()` | `void` | Opens Oculus Go system settings via `am start` |
| `launchBrowser(url)` | `void` | Opens URL in Oculus Browser |
| `launchControllerPairing()` | `void` | Triggers Oculus controller pairing via CompanionService |

### `VolumeKeyPlugin`

Intercepts `KeyEvent.KEYCODE_VOLUME_UP/DOWN` at the `Activity.dispatchKeyEvent` level. Emits GDNative signals: `volume_up_pressed`, `volume_up_released`, `volume_down_pressed`, `volume_down_released`. These are connected in `InputManager.gd` callbacks `_on_native_volume_up_pressed()` / `_on_native_volume_down_pressed()`.

> If you modify either Java plugin, you must re-run the full custom build (`Use Custom Build = true`) for changes to take effect on device.

---

## Build & Deploy

### Requirements

- **Godot 3.2.2 stable** (exact version)
- **JDK 8** (Gradle 5.6.4 is incompatible with JDK 9+)
  - Install: `winget install --id EclipseAdoptium.Temurin.8.JDK --exact`
- **Android SDK API 29** + **Build Tools 29.0.3**
- **Android NDK 23.x** (see NDK symlink workaround below)

### Godot Editor Settings (Editor → Editor Settings → Export → Android)

| Setting | Value |
|---|---|
| Android Sdk Path | `C:/Users/<user>/AppData/Local/Android/Sdk` |
| Custom Build Sdk Path | same as above |
| Java Sdk Path | `C:/Program Files/Eclipse Adoptium/jdk-8.x.x-hotspot` |
| Adb | `<sdk>/platform-tools/adb.exe` |
| Jarsigner | `<jdk>/bin/jarsigner.exe` |
| Debug Keystore | `C:/Users/<user>/.android/debug.keystore` |

### NDK Toolchain Workaround

Modern NDK (23+) dropped GCC toolchains. Create symlinks so Gradle finds them:

```powershell
$ndkPath = "C:\Users\<user>\AppData\Local\Android\Sdk\ndk\23.x.x\toolchains"
New-Item -ItemType Junction -Path "$ndkPath\arm-linux-androideabi-4.9" -Value "$ndkPath\llvm"
New-Item -ItemType Junction -Path "$ndkPath\aarch64-linux-android-4.9" -Value "$ndkPath\llvm"
New-Item -ItemType Junction -Path "$ndkPath\x86-4.9" -Value "$ndkPath\llvm"
New-Item -ItemType Junction -Path "$ndkPath\x86_64-4.9" -Value "$ndkPath\llvm"
```

Also ensure `android/build/build.gradle` includes `doNotStrip '**/*.so'` inside `packagingOptions`.

### Export Settings (Project → Export → Android Oculus Go)

| Setting | Value |
|---|---|
| Use Custom Build | `true` (required for Java plugins) |
| XR Mode | `Oculus Mobile VR` |
| Degrees of Freedom | `3DOF and 6DOF` |
| Architecture | `arm64-v8a` only |
| Plugins enabled | `AppManagerPlugin`, `VolumeKeyPlugin` |

### Build & Deploy Commands

Export APK from the Godot editor to `bin/oculusgodotlauncher.apk`, then:

```powershell
# Deploy using the included script (adjust adbPath inside the .ps1 if needed)
.\deploy_to_oculus_go.ps1

# Or manually:
adb install -r bin/oculusgodotlauncher.apk
adb shell monkey -p aaa.oculusgodotlauncher.app -c android.intent.category.LAUNCHER 1
```

---

## Code Conventions

- **Godot 3.x GDScript only** — no `class_name` at top level (Godot 3.2.2 has limited support), use `extends` directly.
- `onready` for node references, `export` for inspector-editable properties.
- All UI strings routed through `Language.translate("KEY")` — no hardcoded display text.
- All 3D interactive nodes expose: `handle_gaze_input(point, click)`, `handle_gaze_exit()`, `handle_scroll(vec)`.
- Node paths in `onready` use `$Path/To/Node` syntax; use `get_node_or_null()` for optional nodes.
- Debug logging uses `print("[TAG] message")` format (e.g. `[VR]`, `[DEBUG]`, `[AppMgr]`).
- Do not add `class_name` declarations — they can cause class caching issues in Godot 3.2.2.
- Keep files under ~200 lines; `MainLauncher.gd` is the accepted exception due to complexity.
- `user://settings.cfg` is the only persistence mechanism — use `ConfigFile` to read/write it.

---

## Renderer Constraints (GLES2)

- GLES2 is mandatory — Oculus Go does not support GLES3.
- No HDR, no screen-space effects, no multisampling.
- Shaders must be GLES2-compatible. See `shaders/MatrixGrid.shader` for the existing example.
- `SpatialMaterial` with `flags_unshaded = true` and `flags_no_depth_test = true` is the pattern used for reticle/pointer overlays.

---

## PC / Editor Debug Mode

When running in the Godot editor or on PC:

- `is_vr_active = false`, `FallbackCamera` is made current.
- Mouse is auto-captured; move to rotate the "gaze" camera. Press `Escape`, `Tab`, or middle-click to release.
- **`debug_mouse_as_joystick = true`** (default): mouse drives the controller laser beam (violet). Press `C` to toggle controller force-active.
- **`debug_mouse_as_joystick = false`**: mouse drives the gaze reticle (white dot).
- Left click → trigger click. Right click → back/menu action.
- The gaze pointer reticle and `RayCast` are reparented to `FallbackCamera` at runtime so they align correctly in non-VR mode.

---

## Known Quirks & Important Notes

- **Do NOT call `_disable_vrshell()`** — disabling `com.oculus.vrshell` turns off the VR compositor on Oculus Go and causes a black screen. The call is permanently commented out in `MainLauncher._ready()`.
- Controller ID on Oculus Go is typically `1`. `ControllerPointer.gd` auto-retries with ID `2` if `1` is inactive.
- On Android, the controller position is overridden to `ARVRCamera/VirtualPointer` — a child node positioned below and to the right of the camera — because the Oculus Go controller is 3DOF (rotation only) and has no tracked world position.
- Backgrounds are selected from `res/` images (6 JPG options) or the `MatrixGrid.shader`. The selection is handled in `MainLauncher.gd` and persisted in the scene (not settings.cfg yet).
- `FloorPlatform.gd` always resets to `Basis()` on ready to stay horizontal regardless of parent node rotation.
- The `android/build/` folder is the Android custom build template. Do not delete it — if you do, reinstall it from Godot: **Project → Install Android Build Template**.
- `export_presets.cfg` contains a hardcoded debug keystore path. For CI or other developers, update the keystore paths to match the local environment.
- The package name is `aaa.oculusgodotlauncher.app` — the `aaa.` prefix was used to make the app appear first alphabetically in the Oculus Go app list.

---

## Background Styles

Available backgrounds (set via Settings tab):

| Key | Asset |
|---|---|
| Matrix Grid | `shaders/MatrixGrid.shader` (procedural, animated) |
| Blue Sky | `res/background_bluesky.jpg` |
| Landing | `res/background_landing.jpg` |
| Living Room | `res/background_livingroom.jpg` |
| Nux Space | `res/background_nux.jpg` |
| Deep Space | `res/background_space.jpg` |
| Warehouse | `res/background_warehouse.jpg` |

---

## Internationalization

Supported locales: `en`, `es`. All keys are in `LanguageManager.gd`.

When adding new UI text:
1. Add the key to both `"en"` and `"es"` dictionaries in `LanguageManager.gd`.
2. Use `Language.translate("YOUR_KEY")` in the script.
3. Connect to the `Language.language_changed` signal and call `update_labels()` if the node needs to react to runtime language changes.

---

## File: `project.godot` — Notable Config

- `autoload/Language` → `LanguageManager.gd` (global singleton)
- `gdnative/singletons` → `godot_ovrmobile.gdnlib`
- `input/ui_click_alternativo` → Volume Down / Left Mouse / Space
- `input/ui_atras_alternativo` → Volume Up / Right Mouse / Escape
- `rendering/quality/driver/driver_name` → `GLES2`
- `input_devices/sensors/enable_gyroscope` → `true`
