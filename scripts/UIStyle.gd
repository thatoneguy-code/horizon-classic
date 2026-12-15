extends Reference

# UI Style: which generation of the Meta Quest interface OldUI-Go draws.
#   47 = the existing interface (default, never changed by this file)
#   49 = experimental redesign of the parts that changed in v49: dock, App Library, window bar, Store, Profile.
# Everything else (Settings, Quick Settings, Files, Camera, Events, dialogs) is the same in both, so it is NOT restyled.
#   50 = Stage Z: the v50 interface (dock, windows, App Library, Settings, Quick Settings, Notifications, Profile, Files,
#        Camera, rounder Store). Built from the user's Quest 1 v50 footage, see OLDUI-GO-V50-REFERENCE-SPEC.md.
# Each generation is separate: v49 code only runs when gen() == 49, v50 code only when gen() == 50.

const Experimental = preload("res://scripts/Experimental.gd")

const STYLES = [["v47", "Default: the interface Horizon Classic has had so far", 47], ["v49", "Experimental: redesigned dock, App Library, window bar, Store and Profile", 49], ["v50", "Experimental: the v50 interface", 50]]
const GENS = [47, 49, 50]
const KEY = "ui_style"

static func current() -> int:
	var v = int(Experimental.get_val(KEY))
	return v if v in GENS else 47

# the generation being drawn right now. Safe mode always draws v47 (the proven look) without losing the saved choice.
static func gen() -> int:
	if bool(Experimental.CACHE.get("safe", false)) and Experimental.CACHE.get("loaded", false):
		return 47
	return current()

static func is_v49() -> bool:
	return gen() == 49

static func is_v50() -> bool:
	return gen() == 50

# v49 and v50 both use the "new" dock layout (status cluster after the avatar and bell, coloured tiles)
static func is_new_dock() -> bool:
	return gen() >= 49

static func set_style(v: int):
	Experimental.set_val(KEY, v if v in GENS else 47)

# colours used by the v49 pieces (sampled by eye from the six reference screenshots; not measured)
const BAR = Color(0.15, 0.15, 0.16, 0.97)
const BAR_EDGE = Color(1, 1, 1, 0.07)
const TILE_RADIUS = 18
const GLYPH = {
	"store": "res://ui/v47/g_bag.png", "browser": "res://ui/v47/g_globe.png", "events": "res://ui/v47/g_compass.png",
	"files": "res://ui/v47/g_folder.png", "gallery": "res://ui/v47/g_camera.png", "settings": "res://ui/v47/g_gear.png",
	"notifications": "res://ui/v47/g_bell.png", "diagnostics": "res://ui/v47/g_cube.png", "recovery": "res://ui/v47/g_reload.png",
	"profile": "res://ui/icons/avatar_sil.png",
}

static func dock_tile(id: String) -> String:
	var p = "res://ui/v" + str(gen()) + "/dock_" + id + ".png"
	return p if ResourceLoader.exists(p) else ""
