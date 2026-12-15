# OldUI-Go v0.8 (based on OculusGo-dot-Launcher 1.0.1, MIT)

Unzip over a clean OculusGo-dot-Launcher 1.0.1 checkout (this zip contains the v0.7 files too, so v0.7 is not needed).
Your own export_presets.cfg is NOT in this zip and is not touched. Godot 3.2.2 only.

## What is new
- Window manager: bar above Launcher / Files / Gallery, bar under the dock; click to pick up, click to drop.
  Corner handle = resize. Saved to user://windows.cfg (only windows you moved). Reset: Settings > System > Display.
- Light / Dark theme (Settings > System > Display, or Experimental). Saved.
- All 22 Meta-Homes environments in Settings > Personalization (main collection + "Later Quest environments").
  Cards say "Not installed" until the file exists. See environments/README.txt and tools/convert_environment.gd.
- Gallery (own window) and Browser (opens the headset browser) in the dock.
- System settings split into pages (Display, Sound, Language, Time, Software, Power, About, Developer ...).
- Experimental page: Meta features (unavailable ones greyed) kept apart from OldUI-Go additions.
- MainLauncher.gd split into modules (Dock, Profile, Sound, Chrome, ShellTheme, EnvManager, WindowManager ...).

## Not tested on a headset
Everything was run on a PC (Godot 3.2.2, software GL, simulated pointer rays). Nothing was run on an Oculus Go.

## Known issues
- UpdateChecker.gd (upstream) fails to parse in 3.2.2 (`remote` is a reserved word); left alone on purpose.
- Light theme colours are approximate (one low-res reference).
- Files beside the launcher (Experimental) closes Files when you switch to another dock tab.
- No environment thumbnails yet (cards use coloured initials).
