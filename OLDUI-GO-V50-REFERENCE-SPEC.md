# OldUI-Go — Stage Z: Quest v50 Reference Specification

Status: **reference audit only. No v50 code has been written yet.**
Source of truth: the user's Quest 1 running v50 (10 videos + 10 screenshots, uploaded 2026-12-13).
Target: original Oculus Go (Android 7.1.1 / API 25, Godot 3.2.2, GLES2, 3DoF, one controller).

How to read the tags:
- **[SEEN]** visible in the footage (file + timestamp given).
- **[MEASURED]** timed from frame timestamps. Recordings are ~24 fps, so ±0.04 s at best, and only one or two samples each.
- **[UNVERIFIED]** not clearly shown, or only partly. Must not be invented; ask or record more.
- Go column: **R** = can be recreated, **A** = needs an approximation, **X** = cannot work on the Go (Meta services / hardware).

## 0. Reference files

Videos (single-eye captures, 1024×1024, ~24 fps; V08 is 48 fps). Names used everywhere below:

| ID | Length | What it shows |
|---|---|---|
| V01 | 26.7 s | Dock bell → Notifications panel, filter dropdown, → Settings > Notifications (Phone Notifications, Meta Quest list, per-app pages) |
| V02 | 28.7 s | Dock avatar → Profile, Add Another Account dialog, Edit Profile, ⋮ menu; Meta button hides/shows the universal menu |
| V03 | 24.8 s | Dock hover; Camera window dragged by its grab bar; dock icon toggles the window away and back |
| V04 | 14.9 s | Dock status cluster → Quick Settings; → Settings > Notifications |
| V05 | 25.3 s | App Library → Files (Recents, Media, Downloads, This Headset, View panel) |
| V06 | 21.1 s | Dock tooltips (Store, Notifications), Store page, App Library, Notifications panel |
| V07 | 8.3 s | Camera recents hover (blue outline), View All → Files |
| V08 | 70.8 s | Store: home, category chips, Filter By panel (Genre expanded), Back to Top, product page (Gallery, Summary + Description, Privacy, More Info, Reviews) |
| V09 | 51.4 s | Settings home grid + search; System (Display, Software Update, About); Personalization (Virtual Environment, Display Theme, Text); Experimental; Security; Privacy; Accessibility; Apps |
| V10 | 53.5 s | App Library dropdowns, search + system keyboard, tile ⋮ menu, See Details → Store page, app Permissions page. Frames at 42, 43, 47 s are black (recording glitch, not UI) |

Screenshots (1440×1440): S01 Camera, S02 Personalization > Virtual Environment, S03 Storage > This Headset, S04 Store product (FNAF Help Wanted), S05 Virtual Environment hover ("Apply"), S06 Notifications > Device, S07 Apps > Installed Apps, S08 Apps > App Locks, S09 Permissions > Location, S10 Apps > Permissions.

Copies and crops are in `docs/v50-ref/`: S01–S10.jpg; montages A_profile, B_qs, C_lib, C2_lib, D_files, E_store, F_set1–3, G_cam, H_misc, dock_hover (each panel labelled with video + second); frame strips store_hover.png (tooltip timing), hide.png / show.png (Meta button), move.png (window drag + toggle).

## 1. Global look (applies to every window)

| Item | Description | Source | Go |
|---|---|---|---|
| Window shape | Curved (cylindrical) panel, rounded corners (~24 px at 1440 capture scale). Standard window ≈1.45:1 (Camera, Settings, Files, Profile, Library). Store and Store product pages are a much wider window (≈2.4:1 incl. Filter column) with stronger visible curve. | S01, S02, S04, V08 | R (WindowCurve exists; wide window = new size preset) |
| Window colour | Dark navy→teal gradient: ≈#242c43 at top-left to ≈#1a2e37 at the right; content tiles ≈#364353. Colours sampled from screenshots, so lighting and compression affect them: **approximate**. | S01, S02 sampled | R |
| Bottom bar | Thin darker strip along the bottom edge: **X** (close) and **–** (minimise) at bottom-left, window title small and centred ("Camera", "Settings", "Store", "App Library", "Files", "Profile", "Quick Settings", "Notifications"). No buttons on the right. | all windows | R |
| Grab bar | White pill centred under each window (and a second one under the dock). Dragging it moves the window; the window follows the pointer. | S01, V03 0–1.75 s (move.png) | R (3DoF: follow the controller ray, as now) |
| Window open | Window fades in from translucent (~0.1–0.2 s), shows an empty panel with a small spinner (≈0.3–1 s), then content. | V02 22.6–23 s (show.png), V01 1 s, V04 2 s, V08 1 s, V10 1 s, V07 4 s | R |
| Window switch | Content crossfades when one window replaces another (Notifications → Settings). | V01 14 s, V04 11 s | R |
| Minimise/restore | Clicking the dock icon of the open app hides its window; clicking again brings it back with a short fade/scale in (~0.25 s). | V03 13.5–15.5 s (move.png 2.0–3.25) | R [MEASURED ±0.12 s] |
| Meta button | Hides the whole universal menu (dock + windows) within one frame; pressing again shows the dock; windows reappear when opened. | V02 16–23 s (hide.png, show.png) | A (Go: Oculus button is reserved; OldUI-Go has its own show/hide path) |
| Typography | Meta's sans (Optimistic-style), bold titles, light-grey secondary text. | all | A (Go: use the closest bundled font; no Meta fonts shipped) |
| Selected / hover (lists) | Sidebar: selected row = rounded grey pill + bold text + white icon; hover = lighter pill. | V09 12 s, 21 s, 37 s | R |
| Toggles | Blue (#0765dd sampled) track with white knob and a **check mark inside the knob** when on; grey track, white knob when off. | S06, S08, V09 26 s, 30 s | R |
| Dropdown buttons | Rounded pill, label + chevron ("Medium (Default) ⌄", "Dark ⌄", "All ⌄"). Open list = dark rounded popup, selected item = blue pill. | V09 22–23 s, V10 4–7 s, V01 7 s | R |
| Popups / dialogs | Dark rounded card over the window, title bold, back arrow ←, full-width blue primary button. | V02 8 s (Add Another Account) | R |
| Context menus (⋮) | Dark rounded popup aligned to the ⋮ button, plain text rows, icons optional. Disabled row greyed. | V02 24.5 s, V10 19 s, V01 7 s | R |
| Recording-time black bar | A black rounded rectangle above the window in many captures. Probably a system toast/overlay that the capture blanks. Not part of the UI. | S02, S08, V01 0 s | [UNVERIFIED]: do not recreate |

## 2. Universal Menu / Dock

Layout (left→right), from S01 (dock_hover.png, H_misc.jpg):

| Element | Description | Source | Go |
|---|---|---|---|
| Bar | One long dark bar ≈#182c35, ends rounded (large radius, close to pill ends), slightly curved. Grab bar pill under it. | S01 | R |
| Profile picture | Circle, user's picture. Hover tooltip "Profile". Opens Profile window. | V02 0–3 s | R |
| Bell | Bell glyph, **blue dot badge** when there are unread notifications. Hover: grey circle behind it and the glyph changes (animates). Tooltip "Notifications". Opens Notifications panel. | S01, V01 0.6 s, V06 17–18 s | R |
| Status cluster | Wi-Fi, battery (red when low, plug when charging), clock "1:23" (no AM/PM). **One button**: hover = one grey pill around all three. Opens Quick Settings. | V06 10.8 s (store_hover.png frame 0), V04 1 s | R |
| Pinned apps | Explore (blue), Store (orange), People (purple), Camera (pink), YouTube (white): rounded-square tiles (squircle-like, radius ≈25%). A small grey dash under a tile = app has an open window / is running. | S01 | R (dash = OldUI-Go window open / app running) |
| Divider | Thin vertical line between pinned and recent apps. | S01 | R |
| Recent apps | Up to ~4 tiles after the divider (app icons; built-in apps keep their gradient tiles, e.g. Files teal, Settings green). | S01, V06 12 s | R (uses the recents work already done) |
| Grey "4 shapes" tile | Grey tile with three squares + a diamond, between recents in S01. Meaning unknown. | S01 | [UNVERIFIED]: ask the user |
| App Library button | Grey tile with a 3×3 dot grid at the far right. Opens App Library. | S01 | R |
| Hover on an app tile | Tooltip with the app name appears **~0.25–0.33 s** after the pointer enters, above the tile: small dark rounded label, white text, centred. The tile's glyph plays a short animation (~0.4–0.5 s; e.g. Store bag glyph changes). No obvious scale-up. | store_hover.png (V06 11.7–12.5 s) [MEASURED, 1 sample] | R (glyph animation: A, simple bounce/scale of the glyph; exact frames unverified) |
| Press | Not clearly visible. | — | [UNVERIFIED] |

## 3. Notifications panel (dock bell)

| Element | Description | Source | Go |
|---|---|---|---|
| Header | Gear (left) → Settings > Notifications. Centre: two-segment switch (headset icon / phone icon), headset selected. Right: dropdown "🌐 All ⌄". | V01 4 s (n1) | R; phone segment X (no phone link): show the segment disabled with a reason, or omit |
| Filter dropdown | All (globe, selected blue), Meta Quest (avatar icon), Device (headset icon). | V01 7.2 s (n2) | R |
| Cards | Rounded card per notification: app icon left (rounded square), **bold title · age** ("Video saved · Just Now", "· 2m"), body text, optional thumbnail right, **⋯** right. Grouped notifications show stacked card edges behind. Hover = lighter card. | V01 4 s, V06 19 s | R (OldUI-Go's own notifications + Android ones it can read) |
| Examples seen | Video saved; Left controller not connected; Meta Horizon "… is now online in VR"; Media syncing complete. | V01, V06 | A (only local events) |
| Filtered state | Selecting "Device" leaves only device cards. | V01 10–11 s | R |

## 4. Quick Settings (dock status cluster)

From V04 3–9 s (B_qs.jpg):

| Element | Description | Go |
|---|---|---|
| Status row | Left: battery % (red icon when low, "4%"), controller icon, headset battery "100%". Centre: date "Sun, Dec 13, 2026". Right: "⚙ Settings". | R (Go: headset battery; controller battery if readable) |
| Sliders | Volume (left, blue fill, white round knob with speaker icon) and brightness (right, knob icon). | R volume; brightness A (Go brightness via Android if allowed, else hide) |
| Big tiles | Wi-Fi (network name under it), Guardian ("Roomscale"). Hover = lighter tile. | Wi-Fi R; Guardian X (Go has no Guardian): show as unavailable or omit |
| Small tiles | Microphone, Reset view, Night mode, Do Not Disturb, Voice Commands, Multi-window (blue = on), Report problem. | Reset view R, DND R (OldUI-Go notifications), Night mode A (shader tint), Microphone A, Voice Commands X, Multi-window R (OldUI-Go's three windows), Report problem X |

## 5. Profile (dock avatar)

From V02 (A_profile.jpg):

| Element | Description | Go |
|---|---|---|
| Layout | Left: round profile picture with green online dot, name "Po" + lock icon, "@handle", green "Home \| Quest" status, chips "98 Following" "94 Followers", bio "Hello!". Right: full-body avatar render. Top-right pill "Switch Account". Bottom-left: blue "✎ Edit Profile", grey "Edit Avatar", round ⋮. | Picture, name, bio, Edit Profile: R (local). Following/Followers, online status, avatar render: X: omit, no fake numbers |
| Switch Account | Opens "Add Another Account" card: ← back, text about adding up to 3 people, blue "Go to Accounts". | X (Meta accounts). Already explained locally in YZ.6 |
| Edit Profile | ← back, title "Edit Profile", round picture with ✎ overlay, fields Name (hint "You can change your name anytime"), Username (hint "once every 6 months"), Bio; Cancel (grey) / Save (blue). | R for name, picture, bio (local); Username X |
| ⋮ menu | Share Profile, Privacy Settings, Edit Meta Avatar (icons left). | Privacy Settings → our Settings page R; others X |

## 6. App Library (dock grid button)

From V05 1–4 s, V10 (C_lib.jpg, C2_lib.jpg):

| Element | Description | Go |
|---|---|---|
| Header row | Search field "🔍 Search Apps"; dropdown "Quest ⌄" (headset icon, device/platform); "Recent ⌄" (sort); "Installed (38) ⌄" (filter). | R (Quest dropdown: A, one entry) |
| Sort list | Recent, A-Z, Z-A. | R |
| Filter list | All (91), Meta Quest Apps (…), Installed (38), Updates (0), Not Installed (55), Demos (6), Tutorials (3), Unknown Sources (…). Counts in brackets. | R for Installed / Unknown Sources / All (via our Store catalog); Updates, Demos, Tutorials: A (from our catalog data if present, else hidden) |
| Grid | 4 columns, wide rounded tiles (≈1.9:1). Built-in apps = colour gradient tile, white glyph + label (Store orange, Camera pink-red, Explore blue, Settings green, Browser purple, Files teal, TV orange-pink, People purple, Events pink). Other apps = cover art filling the tile. Scrollbar thin on the right. | R (cover art from our Store metadata; else the icon on a colour) |
| Tile hover | Tile darkens; top-centre "▶ Open"; bottom-left app name + last used ("1 minute ago", "21 hours ago"); ⋮ bottom-right. The Camera tile also showed a small white square at top-right, possibly "close running app". | R; white square [UNVERIFIED] |
| Tile ⋮ menu | See Details, Lock, Permissions, Uninstall, Pin to Universal Menu (greyed in the sample). | See Details → our Store page R; Lock A (OldUI-Go app lock if added; else omit); Permissions → Android app info R; Uninstall R (Android uninstall dialog); Pin R |
| Search | Back arrow, focused field with blue outline and ✕ clear, results as tiles, system keyboard below. | R |
| Keyboard | Dark rounded keyboard panel: number hints on top row, blue Enter key with arrow, shift, globe, settings gear, mic, "!123", emoji, close-keyboard key. | A (our OnScreenKeyboard restyled; mic/emoji X) |

## 7. Files

From V05 5–23 s, V07 5–6 s (D_files.jpg):

| Element | Description | Go |
|---|---|---|
| Sidebar | Recents (clock), Media, Downloads; section "Locations": This Headset. Selected = pill. | R |
| Top-right icons | Cloud (sync), sliders (View panel), ⋯. | Cloud X; View R; ⋯ R |
| Grid | Two columns of cards: title above ("Home"), subtitle ("Synced – Less than 1 day left"), ⋯ right of the title, thumbnail below. Hover = lighter card. | R (no sync text) |
| View panel | Slides in from the right edge, rest dims: View / Layout: Grid, List (radio); Sort By: Newest, Oldest, Largest, Smallest. | R |
| This Headset | Folder cards (grey, folder glyph), name + "N items", ⋯. | R |
| Loading | Spinner centred on an empty window, ~1 s. | R |

## 8. Camera

From S01, V07 0–3 s, V01 1 s (G_cam.jpg):

| Element | Description | Go |
|---|---|---|
| Header | Title "Camera", "⚙ Settings" top-right. | R |
| Action tiles | Cast, Take Photo, Record Video (blue with red dot and label "Recording" while recording). | Take Photo: A (OldUI-Go screenshot of its own view only); Record Video, Cast: X |
| Recents | "Recents" label, 2 rows × 4 thumbnails: duration top-left (videos), ▶ in the middle, "HOME / Not Synced" bottom-left, ⋮ bottom-right. Last slot is a "View All" tile → Files. Hover = **blue rounded outline**. | R (OldUI-Go's own captures/gallery) |

## 9. Store (keep our downloader, compatibility checks and install flow)

From V08, V06 13 s, S04 (E_store.jpg). Note: during Stage YZ.6 the user said "store stays the same for now"; Stage Z's brief now lists the Store. **Needs the user's decision** (see §13).

| Element | Description | Go |
|---|---|---|
| Window | Wide curved window. Search pill "Search for Games, Genres and More" top-centre; icons top-right (updates, wishlist ♥, settings). | R |
| Category chips | Home (blue, selected), Shooter, Sandbox, Creation, Coming Soon, Wishlist, Puzzle, Adventure, Games, … | R (from our catalog genres) |
| Hero | Large banner card + a second card to the right; price at bottom-right. | R |
| Rows | Section title ("Thrilling shooters", "Recently updated apps", "Simulation", "Most popular" numbered list, "Get creative", "Based on your interests", "Experiences enjoyed by users like you"…), cards with art, name, "Games \| Shooter", price / "Get" / "Free Trial", "Top Seller" badge. "See all" right. | R (rows from our catalog only; no personalised rows) |
| Back to Top | Floating pill "↑ Back to Top" centred near the bottom while scrolled. | R |
| Filter By | Right column: Genre, Star rating, Age rating, Price, Number of players, Language, Play area, Controls, … each with ›. Genre expands into a checkbox list (Action, Adventure, Arcade, Community, Creativity, Education, Events, Fighting…). | R for fields our catalog has; others hidden |
| Product page | Left column: title (large), sections Gallery / Summary / Privacy / More Info / Reviews (selected = pill). Centre: media with thumbnails strip (selected thumb = white rounded outline). Below: rating "3.7★", "Apps · Media", "Privacy Policy \| Terms of Service", buttons Start/Get (blue), ⋮. Right column: Developer, Release Date, Install Size, Rating (ESRB badge). | R (our metadata); Reviews/ratings X unless our catalog carries them |
| Description | "See All" opens a "Description" modal with ✕. | R |
| Reviews | Score, stars, distribution bars, review cards, filters "All ⌄" "Most relevant ⌄". | X (no review data): omit the section |

## 10. Settings

### 10.1 Settings home (V09 0–11 s, F_set1.jpg)
Search field "Search Settings" at the top. Masonry grid of rounded tiles (icon top-left, bold title, grey subtitle), 4 columns:
- col 1: System (Display, Voice Commands…), Storage (10.24 GB free of 64.00 GB), Devices (Bluetooth, Keyboard, Mouse…), Security (Unlock pattern for headset)
- col 2: Wi-Fi (network), Apps (App Permissions), Movement Tracking (Hand Tracking), Experimental (Features in development)
- col 3: Guardian (Boundary, Passthrough), Notifications (Phone Notifications, Do N…), Accessibility (Color Correction, Text Size), ∞Meta Accounts Center
- col 4: Personalization (Virtual Environment), Accounts (Add Account, App Sharing), Privacy (Audience and Visibility, So…)
Hover = lighter tile. Grid scrolls (thin scrollbar on the right).
Go: R for the grid; tiles for Guardian, Movement Tracking, Meta Accounts Center, Accounts: X (shown with a short "not on Oculus Go" page or omitted; to decide).

### 10.2 Sub-page layout (all categories)
Left sidebar: ⚙ + category title, list of sub-pages with icons; selected = pill. Right: page title centred at the top, rows (title + grey description) with toggle / dropdown / › on the right; ← back arrow for nested pages.

### 10.3 Pages seen

| Page | Content seen | Source | Go |
|---|---|---|---|
| System sidebar | Display, Sound, Voice Commands, Camera, Language and Region, Keyboard, Quest Link, Headset Tracking, Backup, Developer, Software Update, Power, About, Tips and Support | V09 12–15 s | R for the list; Quest Link, Headset Tracking, Voice Commands, Backup: X |
| Display | Night Display toggle ("Change your display to warmer colors…") | V09 12 s | A |
| Software Update | Software Update "Checking for updates…", Version, Runtime Version, OS Version | V09 14 s | R (show Go's real versions) |
| About | Network: MAC Address; Device: Pairing Code; Legal and Safety: Terms of Service, Privacy Policy with external-link icons | V09 15 s | R (real Go values; no invented codes) |
| Personalization | Virtual Environment (3-column grid of environment cards with name + "Meta Quest", "✓ Active" badge, hover shows "▶ Apply" and ⋮), Display Theme (preview image, "Dark ⌄", greyed "Apply Changes"), Text (Text Size "Medium (Default) ⌄"), App Library | S02, S05, V09 21–23 s | R |
| Notifications | Phone Notifications, Do Not Disturb; "Meta Quest" section with app list (Supervision, Scoreboards, Meta Horizon Store, Device, Social, Account… each "On"); "My Library" apps; per-app page: Allow Notifications, Where You'll Get Notifications (Mobile, VR), Types of Notifications (My activity, Follower activity, Updates, Promotions) | S06, V01 14–25 s | R for local apps; Mobile X |
| Experimental | Info banner (risk text), Reset Experimental Features "Reset All to Default", Background Audio Playback, Direct Touch, Advanced Camera Settings, … (toggles) | V09 26–28 s | A: this is where OldUI-Go's own Experimental Lab lives (keep our items, adopt this layout) |
| Security | This Headset: Unlock pattern (Reset / Remove), Require Unlock Pattern For: Headset, Password Autofill, Locked apps | V09 30–31 s | A (only if an OldUI-Go app lock is implemented) |
| Privacy | Audience and Visibility, Social Connections, Device Permissions, Permissions, Data and Analytics, Safety and Legal | V09 33–34 s | mostly X; Permissions R |
| Accessibility | Vision (Color Correction ›, Text Size, Contrast slider), Mobility, Hearing | V09 36–37 s | A |
| Apps | Permissions (info banner; Location / Microphone / Storage with "N of M apps allowed"), App Locks (Select Apps to Lock, Select All, "All ⌄", rows with checkbox, icon, "Rated Teen (13+)", toggle), Installed Apps (list with ›), app page (← name; Storage toggle with permission text) | S07–S10, V09 43–46 s, V10 29–35 s | Permissions R (Android, read-only + open Android app info); App Locks A; Installed Apps R |
| Storage | This Headset: Device Storage bar (Applications, System, Environments, Unknown Sources, Videos colours), "10.60 GB free of 64.00 GB", Manage Storage with two dropdowns (Applic… ⌄, Large… ⌄), rows: checkbox, icon, name, "6.73 GB - 11/30/2026", backup icon, trash icon | S03 | R (real Android sizes where readable) |

## 11. Interactions summary (what must be animated, not just drawn)

1. Dock tooltip after ~0.3 s hover, above the tile [MEASURED].
2. Dock glyph hover animation ~0.4–0.5 s [MEASURED, look UNVERIFIED].
3. Status cluster: one hover pill around Wi-Fi + battery + clock.
4. Bell: grey circle + glyph change on hover.
5. Window open: fade in → spinner → content.
6. Window minimise / restore by the dock icon: fade/scale ~0.25 s.
7. Window drag by grab bar (follows the ray).
8. Content crossfade when a window replaces another.
9. List rows / tiles: hover lightens; selected sidebar pill.
10. Dropdowns: popup opens under the button, selected item blue.
11. Context menus from ⋮.
12. Files View panel slides in from the right and dims the rest.
13. Store: Back to Top pill appears while scrolled; Filter Genre expands in place.
14. Library tile hover reveals "Open", last-used time and ⋮.
15. Camera recent tile hover: blue outline.
16. Toggles: knob slides, check mark appears when on.
Not measurable from this footage: press states, exact easing curves, sounds, haptics.

## 12. Things that cannot work on the Oculus Go (keep honest)
Meta account features (Switch Account, followers, online status, Meta avatar body, Share Profile, Edit Meta Avatar), phone notifications, Guardian / passthrough / hand tracking / movement tracking, Quest Link, Voice Commands, Cast, Record Video, reviews and personalised Store rows, Meta Accounts Center. Where the layout needs them, OldUI-Go shows either nothing or an honest "not available on Oculus Go" note. No fake numbers, no dead buttons.

## 13. Open questions for the user
1. **Store**: redesign it to v50 now (brief says yes), or keep "store stays the same" (said during Stage YZ.6)?
2. The **grey 4-shapes dock tile** in S01: what app is it?
3. The **white square** on the hovered Camera tile in the Library (V10 3 s): is it a "close app" button?
4. Settings tiles for features the Go lacks (Guardian, Movement Tracking, Accounts, Meta Accounts Center): **omit them** or show them with a "not on Oculus Go" page?
5. Press / click states were not visible. A short clip of slow clicks on a dock tile, a toggle and a list row would close that gap.
6. Not covered by the footage, so v50 will **reuse the existing look** unless you record them: Browser, Events, People, Explore, TV, the Meta-button session card in v50 style, Settings > Devices / Sound / Wi-Fi / Power / Developer.

## 14. Checklist

Reference audit (this document): [x] all 10 videos at 1 s; [x] close-ups per area; [x] timing strips for tooltip, hide/show, window move/toggle; [x] all 10 screenshots.

Implementation (Stage Z, after approval). Each item: [ ] built  [ ] PC rig check  [ ] Go check by the user
- [ ] UIStyle v50 entry; v47 default, v49 and v50 separate; safe mode = v47; persists
- [ ] Window chrome v50 (curve, gradient, bottom bar, grab bar, open/minimise/crossfade animations)
- [ ] Dock v50 (layout, hover tooltips + glyph animation, status pill, bell badge, running dash, divider, recents)
- [ ] Notifications panel v50
- [ ] Quick Settings v50
- [ ] Profile v50 (local only)
- [ ] App Library v50 (header dropdowns, tile hover, ⋮ menu, search + keyboard)
- [ ] Files v50 (sidebar, grid cards, View panel, This Headset)
- [ ] Camera v50 (our captures only)
- [ ] Store v50: only if the user says so (§13.1), downloader / checks / install untouched
- [ ] Settings home grid v50 + sub-page layout + pages listed in §10.3
- [ ] Keyboard v50 look
- [ ] Regression: v47 and v49 unchanged; dead-button scan; script errors; perf on the rig
