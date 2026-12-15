## Horizon Classic 1.0.0

First public release. A recreation of the classic Meta Quest (v47) interface for the Oculus Go.

**Download:** `HorizonClassic-1.0.0.apk` (about 558 MB)
**SHA-256:** `F7B80F01A7182C5EFC6D7AED85E11D7E92E365FF566A5573510394A4F3FB79C0`

### Install
```
adb install -r HorizonClassic-1.0.0.apk
```
Then run the one-time permission commands from the README (Usage access, log reading, storage, unknown sources).

If you tested an earlier unsigned/debug build of this app, **uninstall it first** (`adb uninstall aaa.oculusgodotlauncher.app`): this release is signed with a different key, so Android will not install it over the old one. Your settings in the old build will be lost.

### Highlights
- Quest-style dock, Library, Settings, Quick Settings, Notifications and Profile in three looks (v47, v49, v50)
- Three windows side by side, curved windows, minimise / close
- 17 real 3D home environments
- Explore, Store, Files, Camera and Browser
- On-screen keyboard with emoji, voice typing and auto-correct
- Do Not Disturb, sleep timer, Wi-Fi file transfer

### Last fixes in this release
- Explore now shows icons for the system apps (Store, Settings, Files, Camera, Browser, Explore, Profile, Diagnostics, Recovery) in v47, v49 and v50.
- Diagnostics and Recovery have dock icons.
- Emoji now show in the Library's "Nothing matches" message.

### Known limits
- Built and tested on the Oculus Go only.
- This APK is a **debug-engine build signed with the release key**. A release-engine build crashed at start-up, and that is being investigated.
- Full list: `OLDUI-GO-KNOWN-BUGS.md`.

Not affiliated with Meta. See `NOTICE.md`.
