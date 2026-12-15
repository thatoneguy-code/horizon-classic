# Stage YZ notes (version string `0.10-stageYZ`) - NOT PACKAGED YET

Work done on top of finished Stage YX (frozen copy: `oldui-go-stageYX-checkpoint`, zip `oldui-go-v0.10-stageYX.zip`).
**Needs an APK re-export** (AppManagerPlugin.java changed, AppPerms.java is new). Nothing here has run on a real Oculus Go.
"PC rig" = Godot 3.2.2 under xvfb with software GL. Your reference screenshots and video are the source of truth; where I could
not see something in them I say so instead of guessing.

## 1. Dock pointer and hover
- The dock did not turn blue from my colour code. The one thing in the project that tinted a hovered button cyan was the
  gaze-dwell highlight (InteractivePanel3D.update_gaze_dwell). It now only brightens the button (neutral, no tint). I could not
  reproduce "the dock turns blue" on the PC rig, so this is a hypothesis about the cause, not a confirmed fix - please check on the Go.
- Pointer look (`PointerLook.gd`): the ray is white and has a small white dot where it hits when the controller is still; while the
  controller turns the ray turns blue and the dot is hidden; after about 0.12 s of stillness it returns to white. Taken from the
  48 video frames you sent (white when still, blue while moving, dot hidden then). The speed thresholds (14 deg/s on, 6 deg/s off,
  0.12 s settle) are my measurements of the video, NOT Meta's numbers, and the fade time between the two looks is not known.
- Rig: unit test of the state machine (still / fast sweep / stop / slow drift). Not seen on a real controller.

## 2. Three window slots (Left, Middle, Right)
- `WindowSlots.gd`: three fixed positions around you, same height, spacing set by the two widest open windows. A newly opened window
  takes Middle, then Right, then Left (my assumption - not confirmed from the references).
- Dragging a window moves it sideways only; on release it snaps to the nearest slot and swaps with whoever was there (also my assumption).
- Windows > Layout presets (Single / Side by side / Three) now just choose which windows are open and in which slot. "Free arrangement" is gone.
- Rig: drop to Right swaps Camera to Middle; drop back restores; 4th window gets a free slot; minimise/restore; reset all.

## 3. Resizing
- Four blue L-shaped corner brackets (like your corner screenshot) are the resize handles. They only show while hovered or dragged.
- Size follows the pointer's distance from the window's centre line; the bottom edge stays put and the window grows upward;
  minimum 55%, maximum 190%; the slots re-space afterwards. Curved windows: the handles sit on the curved surface.
- Rig: ray hits on the corners, sizes 0.647 / 1.305 / 1.865, minimum clamp. Real controller dragging is untested. v47-v50 exact limits and the
  exact feel of the original are not known from the references.

## 4. Three-dot app menus (Library "..." button)
Menu now matches your reference order: **See Details, Lock, Permissions, Uninstall, Pin to Dock** (the reference's "Pin to Universal
Menu" is greyed in the Quest; OldUI-Go's equivalent, the dock, really works, so it is enabled).
- **See Details**: package, type, version + code, installed / updated dates, size of the app file, Android version it was built for,
  installer, enabled, locked, pinned. Read from PackageManager (`getAppDetailsJson`). Button "Android App info" opens Android's own page.
- **Lock / Remove Lock**: OldUI-Go's own PIN lock. First lock asks you to choose a 4-digit PIN (twice). A locked app asks for the PIN when
  opened from the Library, dock (a closed or minimised Library window is brought back so you can see the pad) or search. Removing a lock and
  uninstalling a locked app ask for the PIN too. 5 wrong tries = 30 s wait. The PIN is stored only as a salted SHA-256. Locked tiles show a padlock.
  **Limit:** it guards launching from OldUI-Go only. It cannot stop another launcher, adb or the headset's own menus from starting the app.
  If you forget the PIN: Android App info for OldUI-Go > Clear data (this also clears all OldUI-Go settings).
- **Permissions**: lists what the app asks for (Location, Microphone, Storage, Camera, Contacts, Calendar, Phone, Body sensors, SMS) with
  a switch each. Reading the state is normal Android (`getPackageInfo(GET_PERMISSIONS)`). **Changing it:** Android only lets the system shell
  grant or revoke runtime permissions, a launcher cannot. OldUI-Go does it through the headset's local adb port (127.0.0.1:5555), the same
  route silent uninstall already uses. If that port isn't open the switch snaps back and a message says why, with "Android App info" as the
  fallback. After every change the state is read back from Android; the switch shows what Android reports, not what was asked.
  Apps built for old Android versions can have permissions Android refuses to change; that is reported too.
- **Uninstall**: unchanged two-tap flow (silent via local adbd, else Android's own confirmation). For system apps the entry is greyed and
  labelled "Uninstall (system app)", because Android does not let an app remove system apps. OldUI-Go's own entries (Files, Camera...) show
  only See Details and Pin to Dock.
- Java: `AppPerms.java` (new) + `getAppDetailsJson`, `getAppPermissionsJson`, `setAppPermission` in AppManagerPlugin.java. **Compile-checked with
  javac against the API 25 jar (stubs for Godot); never run on a device.**
- Rig: menu for a user app / system app / OldUI-Go app, Details panel, Permissions toggles (PC stand-in data), create PIN, wrong PIN, right PIN
  launches, unlock, dock launch with the Library minimised, uninstall-needs-PIN path.

## 5. Settings > Apps (Privacy-style)
Left list **Permissions / App Locks / Installed Apps**.
- Permissions: Location, Microphone, Storage, each "N of M apps allowed"; tapping opens the list of apps that ask for it, with a switch per app
  (same real behaviour and limits as above).
- App Locks: "Select Apps to Lock", Select All / Unlock All Apps, a Show filter (All / Locked / Not locked), Change PIN, one switch per app with its icon.
  **Not built:** the star rating in your App Locks screenshot - sideloaded apps and Go games have no rating data on the headset.
- Installed Apps: every app with a chevron, opening a page for that app (See Details, Lock, Permissions, Pin to Dock, Android App info, Uninstall).
- Removed from Settings > Apps: "Manage app storage" (still in Settings > Storage). The dock pins list, "Show recent apps in the dock",
  "Clear recent apps" and the system-apps section moved, unchanged, to **Settings > Personalization > App Library**.
- Rig: all new pages build, dead-button scan finds 0 dead buttons, Select All / flip / Unlock All with PIN.
- On the PC the permission states are stand-ins and the page says so.

## 6. Curved windows
- Curvature is now a fixed bend around you, so a larger window is more curved and a smaller one flatter, like in your video. Combined with the
  slots and resize brackets (rig render of three windows of different sizes with Medium curve).
- **Vertical adjustment: not built.** From the video and screenshots I can see the window growing and its look changing, but I cannot identify
  a separate vertical control or what it does, and you told me not to guess. In OldUI-Go the bottom edge stays at one height and a window grows upward.
  Please point me at the frame or screenshot that shows the vertical control.

## Not done / not verified
- Nothing in this stage ran on a real Go (pointer look, slots, resize, curved windows, permission change over adb, lock pad with the real controller).
- The APK cannot be built here.
