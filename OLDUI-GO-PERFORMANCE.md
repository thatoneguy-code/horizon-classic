# Performance notes (what is measured, what is not)

**Everything here was measured on the PC rig** (Godot 3.2.2 under xvfb with *software* GL) **unless it says otherwise. Nothing was measured on a Go.**
Software rendering is fill-rate bound, which makes it a fair proxy for "how much 2D UI gets redrawn", but the absolute milliseconds are not
Go milliseconds. Use the ratios. Benchmark scripts and raw logs are in `tools/perf/`.

## Stage Q: where the choppiness came from

Findings from reading the code and measuring (baseline = Stage O):

1. **Every visible window redrew its whole 2D UI every frame** (viewports on UPDATE_ALWAYS), including while a window was being dragged,
   resized, snapped or focused - none of which changes the window's pixels, only the 3D quad that shows them. Cost grew with every open window.
2. A hidden **debug key console** (its own viewport, 2x MSAA) rendered every frame behind the user and polled 20 buttons + several
   `get_node` lookups per frame.
3. **2x MSAA on the 2D UI viewports.** In PC screenshots the output was pixel-identical with and without it (Library, dock, Settings page).
4. The pointer ran **two recursive walks over the whole UI tree every frame** while aiming at a window (to find the hovered button), and injected a mouse-motion
   event every frame even when the hand had only trembled by a pixel.
5. **Loading Classic Home blocked the main thread for 420 to 515 ms** (one frame).
6. Settings > Storage re-parsed the whole installed-app JSON (every icon inside) and re-decoded every icon on each visit; the Library re-decoded every icon on each sort/filter/search.
7. The pointer log wrote two files every second after any pointer event, on the main thread.

Ruled out: the pop-in fade does **not** flip a material to transparent (all window materials are transparent from the start), so no shader rebuild at window open.

## What changed

- `ViewportGovernor.gd`: a viewport renders every frame only for 0.8 s after it was touched (pointer move/click/scroll, window shown); otherwise one refresh
  frame every 0.25 s (staggered per window) so clocks and progress still update; hidden windows never render. The last picture stays on the quad.
  Resume-from-Home wakes everything for 2 s. Idle refresh and wake-up were verified with colour-change screenshots.
- Debug console off by default (Lab toggle "Debug key console"). MSAA off by default (Lab toggle "Sharper UI edges (2x MSAA)").
- Pointer: moves under 2 px are ignored, the "what is hovered" tree walk runs at most every 90 ms (and on every click).
- Environments load in 3 ms slices per frame (`ResourceLoader.load_interactive`) and can be cancelled by picking another one; a failed load falls back to the dome.
- Cached: installed-app list and icons (Settings > Storage, 30 s), Library icon textures.
- Pointer log is written every 5 s and never while the trigger is held.

## Results (PC rig, software GL; frame time in ms: mean / p50 / max)

Cleanest comparison: interleaved A/B in one run (old settings = governor off + MSAA 2x + debug console on; new = this build), 3 repetitions, 3 windows open:

| Case | Old-like (3 runs, mean) | New (3 runs, mean) |
|---|---|---|
| Idle, 3 windows open | 51.3 / 52.3 / 53.4 | 21.5 / 20.6 / 19.7 |
| Dragging a window, 3 windows open | 55.1 / 54.3 / 54.0 | 20.7 / 21.1 / 17.1 |

Full operation list, Stage O baseline vs Stage Q (single runs, noisier; same rig):

| Operation | Stage O | Stage Q |
|---|---|---|
| idle, launcher only | 30.6 / 30.0 / 37.5 | 16.3 / 15.3 / 32.8 |
| cold open Files | 43.5 / 42.4 / 58.9 | 33.3 / 21.7 / 68.5 |
| cold open Gallery | 57.5 / 57.0 / 91.2 | 34.9 / 22.6 / 63.9 |
| idle 3 windows | 54.3 / 53.6 / 75.1 | 24.2 / 21.2 / 49.1 |
| drag window | 54.4 / 53.7 / 70.4 | 24.2 / 21.3 / 49.6 |
| resize window | 53.7 / 53.0 / 79.7 | 26.3 / 23.0 / 52.7 |
| snap layout side | 53.3 / 52.5 / 68.1 | 22.8 / 20.1 / 45.3 |
| focus switch x6 | 55.2 / 54.9 / 66.5 | 23.1 / 20.6 / 44.1 |
| settings pages x8 | 58.8 / 57.6 / 106.2 | 30.2 / 21.1 / 96.2 |
| env switch Classic Home | 95.0 / 87.3 / **515.1** | 44.6 / 47.6 / **83.9** |

The remaining spikes (p95 about 45 to 55 ms in the rig) are the idle refresh frames: one window's full redraw, which is what *every* frame used to cost per window.

## Not measured / still open
- **Real frame times on the Go.** Needs a headset. The expected direction (less GPU fill) is the same, the size of the gain is unknown.
- Whether anything else on the Go is the main cause (for example the VR compositor, thermal throttling, or the cost of the Oculus runtime) - not visible in the rig.
- First-draw shader compile of the environment materials (unshaded copies) on the Adreno 530: the rig compiles with Mesa, not the Go driver.
- Script cost of building Settings pages (3 to 28 ms on the PC, first Personalization visit is the slowest because of thumbnails). On the Go, expect several times that.
- Window open/close are instant (a 0.18 s scale/alpha pop-in only); true minimise/restore animations were not added.

## Resource counts (carry over to the Go, unchanged since stage L)

| State | Draw calls / frame | Texture memory | Video memory | Nodes |
|---|---|---|---|---|
| Launcher only (dome background) | 9 | 28.7 MB | 28.7 MB | 618 |
| + Bubbles environment (55,512 tris, 2 textures at 512) | 21 | 30.7 MB | 31.5 MB | 664 |
| + Classic Home (147,703 tris, 18 textures at 1024/512) | 28 | 73.9 MB | 77.3 MB | 660 |
| Classic Home + Files + Gallery open | 33 | 74.2 MB | 77.6 MB | 667 |


## Measuring on the Go (Stage U)
Settings > Recovery and Diagnostics > Smoothness test runs the same kinds of actions as `tools/perf/` and saves `/sdcard/OldUI-Go/perf-report.txt`. The PC rig numbers in this document come from software rendering and only their ratios mean anything; the first real Go report will be the first real absolute numbers. Things to compare once a report exists: idle launcher vs 3 windows (Stage Q should make them close), layout changes, settings page builds, and the worst frame of each environment load (Classic Home has 148k triangles and about 45 MB of textures).


## Stage X environments (estimates, not Go measurements)
| Environment | Triangles | Meshes (= draw calls from the scene) | Textures | Estimated GPU texture memory (RGBA8 + mips) |
|---|---|---|---|---|
| Desert Trance | 147,703 | 41 | 18 | ~60 MB |
| Bubbles | 55,776 | 45 | 2 | ~3 MB |
| Classic Home | 104,882 | 25 | 10 | ~27 MB |
| Winter Lodge | 140,262 | 21 | 14 | ~33 MB |
| Abstraction | 100,510 | 56 (29 alpha-blended) | 11 | ~17 MB |

PC rig load times (software GL, async slices): Winter Lodge ~0.6 s, Abstraction ~0.36 s, Desert Trance ~1.0 s. Frame times in the Stage X bench run were within the run-to-run noise of the Stage Q numbers (idle launcher 14-20 ms on the same software renderer between runs); no regression was seen, but these are not Go numbers. The one environment to watch on the headset is Abstraction (fog overdraw).

## Stage YX.1: environment weight (nothing measured on a Go)
Seam-safe triangle reduction (needed so textures stop tearing) cannot shrink baked-lighting meshes as far as the old reducer. Triangles now: Quest Dome 188k,
Winter Lodge 213k, Space Station 221k, Cascadia 186k, Crystal Atrium 215k, Mogu Hall 156k, Futurescape 256k, Cyber City 403k, Polar Village 373k,
Storybook 341k, Oceanarium 757k, Blue Hill 505k (the four you confirmed are 56k-148k). Texture memory is 39-161 MB per environment (validator figures).
Window curvature no longer scales depth by size squared; flat windows (size <= 0.75) use a plain quad. The pointer state machine keeps a short list of the
last ~0.1 s of ray directions (a handful of vectors per physics tick). None of this has been timed on a Go.


## Stage YZ.4: browser (NOTHING measured on a Go)
Design numbers, not measurements: frame size = window content area x Picture (Fast 0.6 / Balanced 0.8 / Sharp 1.0), capped 1280x800; a 1150x602 frame is 2.8 MB RGBA and is copied only when the page changed (frame sequence number), at most about 15 times a second. Default live WebViews: 2 (menu: 1-3); older tabs are saved and discarded. A Chromium WebView page typically costs on the order of 100-300 MB; that is a general expectation, not measured here. On the PC rig only the Godot side was timed with a stand-in plugin (no real page, no real frame cost), which says nothing about the Go. First thing to measure on the Go: pictures/s in the status line and menu, RAM with 1/2/3 tabs, video playback smoothness.
