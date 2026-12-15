extends Reference

# OldUI-Go theme: one place for every colour, Dark and Light.
#
# Light values are approximated from one low-resolution Quest light-mode screenshot
# (light grey window, dark text, blue selection). They are NOT sampled from a full-size reference,
# so treat the exact greys as provisional.
#
# State lives in a const Dictionary (Godot 3 has no static variables, but a const dictionary can be edited).

const UIStyle = preload("res://scripts/UIStyle.gd")

const STATE = {"mode": "dark", "path": "user://settings.cfg", "accent": -1, "radius": 0, "settings_style": "grey"}

# corner roundness. Every call site still passes the old (rounded) radius; the factor maps it to the corners
# measured on the Quest v47 screenshots: tiles ~5 px, buttons ~4 px, store selection ~2 px at 1440 px wide.
# "Sharp (v47)" is the default; the other two exist for people who liked the softer look of earlier stages.
const RADII = [["Sharp (v47)", 0.3], ["Soft", 0.6], ["Round", 1.0]]

# the corner-roundness choice was removed from Settings: corners always follow the UI style (a saved Soft / Round is ignored)
static func radius_index() -> int:
	return 0

static func radius_mult() -> float:
	if UIStyle.is_v50():
		return 0.85   # v50 corners are clearly rounder than v47 / v49 (footage: tiles, cards, popups, buttons)
	return float(RADII[radius_index()][1])

static func rad(n: float) -> int:
	return int(max(2.0, round(n * radius_mult())))

# Settings pages: "grey" (the dark grey of the v47 Store, Library, Quick Settings and Camera panels) or
# "slate" (the blue-grey of the v47 Settings app on the headset screenshot with build 47.0.0.282)
static func settings_style() -> String:
	return str(STATE["settings_style"])

static func set_settings_style(v: String, save: bool = true):
	STATE["settings_style"] = "slate" if v == "slate" else "grey"
	if save:
		var cfg = ConfigFile.new()
		cfg.load(STATE["path"])
		cfg.set_value("ui", "settings_style", STATE["settings_style"])
		cfg.save(STATE["path"])

# colours of the Settings window in the slate style (sampled from the v47 headset screenshot)
const SLATE = {"bg": Color(0.149, 0.188, 0.224, 0.99), "nav": Color(0.176, 0.212, 0.251, 1), "nav_sel": Color(0.247, 0.282, 0.322, 1),
	"card": Color(0.2, 0.24, 0.28, 1), "card_hover": Color(0.25, 0.29, 0.33, 1), "bar": Color(0.11, 0.14, 0.17, 0.98)}

static func set_radius(i: int, save: bool = true):
	STATE["radius"] = int(clamp(i, 0, RADII.size() - 1))
	if save:
		var cfg = ConfigFile.new()
		cfg.load(STATE["path"])
		cfg.set_value("ui", "radius", STATE["radius"])
		cfg.save(STATE["path"])

# name, colour. The first is the original Quest-style blue.
const ACCENTS = [
	["Blue", Color(0.04, 0.31, 0.82, 1)],
	["Purple", Color(0.55, 0.3, 0.92, 1)],
	["Teal", Color(0.0, 0.62, 0.62, 1)],
	["Green", Color(0.18, 0.62, 0.3, 1)],
	["Orange", Color(0.9, 0.5, 0.1, 1)],
	["Pink", Color(0.88, 0.25, 0.55, 1)],
]

static func accent_index() -> int:
	return int(STATE["accent"]) if int(STATE["accent"]) >= 0 else 0

static func set_accent(i: int, save: bool = true):
	STATE["accent"] = int(clamp(i, 0, ACCENTS.size() - 1))
	if save:
		var cfg = ConfigFile.new()
		cfg.load(STATE["path"])
		cfg.set_value("ui", "accent", STATE["accent"])
		cfg.save(STATE["path"])

# Dark = the Quest v47 dark grey look. Sampled from the headset screenshots (Settings grid, Quick Settings, Camera,
# Store, Library): window #2b2b2b, tiles #424242, fields #3d3d3d, blue #0a4fd2, bottom bar #1f1f1f.
const DARK = {
	"bg": Color(0.169, 0.169, 0.169, 0.99),
	"pane": Color(0.141, 0.141, 0.141, 1),
	"card": Color(0.259, 0.259, 0.259, 1),
	"card_hover": Color(0.31, 0.31, 0.31, 1),
	"card_pressed": Color(0.365, 0.365, 0.365, 1),
	"field": Color(0.239, 0.239, 0.239, 1),
	"text": Color(1, 1, 1, 1),
	"text_dim": Color(0.69, 0.69, 0.69, 1),
	"text_value": Color(0.8, 0.8, 0.8, 1),
	"accent": Color(0.04, 0.31, 0.82, 1),
	"accent_hover": Color(0.12, 0.38, 0.88, 1),
	"track": Color(0.259, 0.259, 0.259, 1),
	"switch_off": Color(0.36, 0.36, 0.36, 1),
	"dock_bar": Color(0.149, 0.149, 0.149, 0.97),
	"dock_block": Color(0.227, 0.227, 0.227, 1),
	"dock_text": Color(0.93, 0.93, 0.93, 1),
	"dock_text_dim": Color(0.78, 0.78, 0.78, 1),
	"dock_icon": Color(1, 1, 1, 1),
	"window_bar": Color(0.122, 0.122, 0.122, 0.98),
	"pill": Color(0.86, 0.86, 0.86, 0.95),
	"dialog_bg": Color(0.169, 0.169, 0.169, 0.99),
	"dialog_border": Color(1, 1, 1, 0.06),
	"dialog_btn": Color(0.259, 0.259, 0.259, 1),
	"dialog_btn_hover": Color(0.31, 0.31, 0.31, 1),
	"dialog_btn_pressed": Color(0.365, 0.365, 0.365, 1),
	"icon": Color(1, 1, 1, 1),
	"divider": Color(1, 1, 1, 0.12),
	"dock_divider": Color(1, 1, 1, 0.38),
	"overlay_hover": Color(1, 1, 1, 0.08),
	"overlay_pressed": Color(1, 1, 1, 0.16),
	"nav_selected_text": Color(1, 1, 1, 1),
	"viewer_bg": Color(0.03, 0.03, 0.035, 0.97),
	"scrollbar": Color(0.85, 0.85, 0.85, 0.85),
}

# Stage Z: v50 dark colours, sampled from the user's Quest 1 v50 screenshots (S01 Camera, S02 Personalization, S06).
# Sampled colours include lighting and compression, so they are approximate. Only these roles change; the rest are DARK.
const V50 = {
	"bg": Color(0.125, 0.17, 0.215, 0.99),
	"pane": Color(0.118, 0.165, 0.215, 1),
	"card": Color(0.212, 0.263, 0.325, 1),
	"card_hover": Color(0.275, 0.325, 0.39, 1),
	"card_pressed": Color(0.335, 0.385, 0.45, 1),
	"field": Color(0.18, 0.225, 0.28, 1),
	"text_dim": Color(0.70, 0.73, 0.77, 1),
	"text_value": Color(0.82, 0.84, 0.87, 1),
	"accent": Color(0.027, 0.396, 0.867, 1),
	"accent_hover": Color(0.13, 0.47, 0.93, 1),
	"track": Color(0.212, 0.263, 0.325, 1),
	"switch_off": Color(0.42, 0.46, 0.5, 1),
	"dock_bar": Color(0.094, 0.173, 0.208, 0.97),
	"dock_block": Color(0.2, 0.28, 0.32, 1),
	"window_bar": Color(0.055, 0.095, 0.115, 0.98),
	"dialog_bg": Color(0.075, 0.105, 0.135, 0.99),
	"dialog_border": Color(1, 1, 1, 0.05),
	"dialog_btn": Color(0.22, 0.27, 0.33, 1),
	"dialog_btn_hover": Color(0.28, 0.33, 0.395, 1),
	"dialog_btn_pressed": Color(0.34, 0.39, 0.455, 1),
	"overlay_hover": Color(1, 1, 1, 0.10),
	"overlay_pressed": Color(1, 1, 1, 0.18),
	"pill": Color(0.84, 0.83, 0.82, 0.95),
}

const LIGHT = {
	"bg": Color(0.855, 0.86, 0.87, 0.98),
	"card": Color(0.925, 0.93, 0.937, 1),
	"card_hover": Color(0.87, 0.88, 0.9, 1),
	"card_pressed": Color(0.81, 0.82, 0.85, 1),
	"text": Color(0.09, 0.1, 0.12, 1),
	"text_dim": Color(0.36, 0.38, 0.42, 1),
	"text_value": Color(0.24, 0.26, 0.3, 1),
	"accent": Color(0.09, 0.4, 0.95, 1),
	"track": Color(0.72, 0.73, 0.75, 1),
	"switch_off": Color(0.63, 0.64, 0.66, 1),
	"dock_bar": Color(0.885, 0.89, 0.895, 0.97),
	"dock_text": Color(0.1, 0.11, 0.13, 1),
	"dock_text_dim": Color(0.28, 0.3, 0.34, 1),
	"dock_icon": Color(0.2, 0.22, 0.26, 1),
	"window_bar": Color(0.93, 0.93, 0.94, 0.88),
	"dialog_bg": Color(0.93, 0.935, 0.94, 0.99),
	"dialog_border": Color(0, 0, 0, 0.1),
	"dialog_btn": Color(0.82, 0.83, 0.85, 1),
	"dialog_btn_hover": Color(0.76, 0.77, 0.8, 1),
	"dialog_btn_pressed": Color(0.7, 0.71, 0.75, 1),
	"icon": Color(0.12, 0.13, 0.15, 1),
	"divider": Color(0, 0, 0, 0.2),
	"dock_divider": Color(0, 0, 0, 0.3),
	"overlay_hover": Color(0, 0, 0, 0.1),
	"overlay_pressed": Color(0, 0, 0, 0.2),
	"nav_selected_text": Color(1, 1, 1, 1),
	"viewer_bg": Color(0.93, 0.93, 0.94, 0.97),
	"pane": Color(0.88, 0.885, 0.89, 1),
	"field": Color(0.87, 0.875, 0.88, 1),
	"accent_hover": Color(0.12, 0.38, 0.88, 1),
	"dock_block": Color(0.82, 0.825, 0.83, 1),
	"pill": Color(0.35, 0.35, 0.35, 0.9),
	"scrollbar": Color(0.35, 0.35, 0.35, 0.85),
}

# The colours the original (dark-only) code used, mapped to a role. remap() lets old call sites
# such as UIKit.label(text, font, Color(1,1,1,1)) follow the theme without being edited.
const LEGACY = [
	[Color(1, 1, 1, 1), "text"],
	[Color(0.72, 0.74, 0.78, 1), "text_dim"],
	[Color(0.78, 0.8, 0.85, 1), "text_dim"],
	[Color(0.82, 0.84, 0.88, 1), "text_value"],
	[Color(0.92, 0.93, 0.95, 1), "text"],
	[Color(0.215, 0.22, 0.23, 1), "card"],
	[Color(0.29, 0.295, 0.31, 1), "card_hover"],
	[Color(0.30, 0.31, 0.32, 1), "card_hover"],
	[Color(0.36, 0.365, 0.38, 1), "card_pressed"],
	[Color(0.40, 0.41, 0.43, 1), "card_pressed"],
	[Color(0.38, 0.39, 0.41, 1), "track"],
	[Color(0.4, 0.41, 0.43, 1), "switch_off"],
	[Color(0.14, 0.145, 0.155, 0.99), "dialog_bg"],
	[Color(0.14, 0.145, 0.155, 0.97), "dock_bar"],
	[Color(0.125, 0.13, 0.14, 0.99), "dialog_bg"],
	[Color(0.27, 0.28, 0.3, 1), "dialog_btn"],
	[Color(0.35, 0.36, 0.38, 1), "dialog_btn_hover"],
	[Color(0.42, 0.43, 0.46, 1), "dialog_btn_pressed"],
	[Color(1, 1, 1, 0.16), "overlay_hover"],
	[Color(1, 1, 1, 0.28), "overlay_pressed"],
	[Color(0.02, 0.02, 0.025, 0.82), "window_bar"],
]

static func is_dark() -> bool:
	return STATE["mode"] == "dark"

static func mode() -> String:
	return STATE["mode"]

static func pal() -> Dictionary:
	return DARK if STATE["mode"] == "dark" else LIGHT

static func c(role: String) -> Color:
	if role == "accent" and int(STATE["accent"]) > 0:
		return ACCENTS[int(STATE["accent"])][1]
	if STATE["mode"] == "dark" and V50.has(role) and UIStyle.is_v50():
		return V50[role]
	var p = pal()
	if p.has(role):
		return p[role]
	return Color(1, 0, 1, 1)

static func remap(col: Color) -> Color:
	# old call sites pass the colours of the pre-v47 palette: give them the role's current colour
	for pair in LEGACY:
		if _same(col, pair[0]):
			return c(pair[1])
	return col

static func _same(a: Color, b: Color) -> bool:
	return abs(a.r - b.r) < 0.004 and abs(a.g - b.g) < 0.004 and abs(a.b - b.b) < 0.004 and abs(a.a - b.a) < 0.004

# Load/save. Returns the mode that is now active.
static func load_mode() -> String:
	var cfg = ConfigFile.new()
	if cfg.load(STATE["path"]) == OK:
		var m = str(cfg.get_value("ui", "theme", "dark"))
		STATE["mode"] = "light" if m == "light" else "dark"
		STATE["accent"] = int(cfg.get_value("ui", "accent", 0))
		STATE["radius"] = int(cfg.get_value("ui", "radius", 0))
		if not bool(cfg.get_value("ui", "v47_radius_reset", false)):
			# Stage Y: everyone starts on the sharp v47 corners once (the old default was the rounded "Normal")
			STATE["radius"] = 0
			cfg.set_value("ui", "radius", 0)
			cfg.set_value("ui", "v47_radius_reset", true)
			cfg.save(STATE["path"])
		STATE["settings_style"] = str(cfg.get_value("ui", "settings_style", "grey"))
	return STATE["mode"]

static func set_mode(m: String, save: bool = true) -> String:
	STATE["mode"] = "light" if m == "light" else "dark"
	if save:
		var cfg = ConfigFile.new()
		cfg.load(STATE["path"])
		cfg.set_value("ui", "theme", STATE["mode"])
		cfg.save(STATE["path"])
	return STATE["mode"]
