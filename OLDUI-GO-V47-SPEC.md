# OldUI-Go: Quest v47 look (Stage Y reference sheet)

Rule: Meta's pages come first and follow the reference screenshots; OldUI-Go additions come second.
Settings structure comes from the owner's v50 headset screenshots; rounded v50 corners become the sharp v47 ones.

## Font
- Meta: devices use **Optimistic Display** (Meta Horizon design docs). It is Meta's font and has no licence that lets
  OldUI-Go ship it, and no legitimate copy could be obtained here.
- Shipped: **Onest** (SIL OFL, `ui/fonts/OFL-Onest.txt`), static weights Regular/Medium/SemiBold/Bold made from the
  variable font. Chosen from 20+ open fonts by rendering "Language and Region / Software Update / Headset Tracking"
  next to crops of the headset screenshots (wide geometric letters, single-storey g, double-storey a, straight y).
- Own copy of the real font: put `*-Regular/Medium/SemiBold/Bold.ttf|otf` in `/sdcard/OldUI-Go/fonts` (FontSwap.gd).

## Colours (sampled from the screenshots)
window #2b2b2b, side panes #242424, tiles/cards #424242, fields #3d3d3d, window bar #1f1f1f, dock #262626,
dock status block #3a3a3a, blue #0a4fd2, secondary text #b0b0b0.

## Corners
Measured: tiles ~5 px, buttons/dropdowns ~4 px, Store selection ~2 px, windows ~8 px (top only; the bar below is
square on top). Search fields and toggles stay fully round, as on the headset. "Sharp (v47)" is the default.

## Pages and their references
| Page | Reference | Notes |
|---|---|---|
| Dock | v47 dock screenshots | status block, avatar over bell, Store/Files/Camera/Browser, divider, Settings + apps, all-apps |
| Window bar | all window screenshots | X and - on the left, title centred, pill under the window |
| Library | Apps screenshot | header, Recent / All dropdowns, shortcut row, 4-column tiles |
| Store home | Wishlist screenshot | Games, Apps, Entertainment, Wishlist; search; 3-column cards; Filter by (Genre, Works on Oculus Go, Sort by) |
| Store product | FNaF: Help Wanted screenshots | title + sections left, content centre, facts right, buttons bottom |
| Settings home | grid screenshot | search + 4-column tiles |
| Settings sections | v50 screenshots | gear + category on the left with its sections, page name centred |
| Quick Settings | Quick Settings screenshot | two sliders, two tiles, six icon buttons |
| Virtual Environment | v50 screenshot | 3-column picture grid, Active / Apply |
| Files | Files panel next to Sharing | Media, Downloads, Locations: This headset |
| Gallery | Camera / Sharing panel | big buttons, "Recent", two rows of pictures |
| Browser | Browser window in the 3-window screenshot | icon buttons, round address field |

## Left out on purpose (would be fake on the Go)
Store: Reviews, Add-ons, prices, Gift, ratings, Meta privacy data. Settings: Voice Commands, Camera, Quest Link,
Headset Tracking, Backup, Keyboard, Night Display, Guardian, Accounts, Privacy, Security, Permissions, App Locks,
Phone Notifications, Mouse, Mute Microphone. Library shortcuts Explore, Events and TV.

## Still without a reference
Store home's featured page, Notifications panel (built from the Settings list style), Browser start page.
