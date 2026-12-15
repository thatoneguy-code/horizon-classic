extends Reference
# Explicit registry that separates OldUI-Go's system applications and Android/Oculus system packages from the
# apps the user installed. The Library lists only user apps; nothing here depends on matching display names
# (the old name filter survives only as a fallback when an old Java plugin doesn't report the "system" flag).
#
# Roles:
#   user    an ordinary installed Android app
#   vr      an installed app that declares itself a VR app (Go / Gear / Quest metadata)
#   game    an installed app flagged as a game by Android (FLAG_IS_GAME)
#   system  Android / Oculus system applications (the Go's own Settings, Browser, Gallery, Store, Files ...)
#   tool    OldUI-Go itself and launcher plumbing: never listed anywhere

const ROLE_USER = "user"
const ROLE_VR = "vr"
const ROLE_GAME = "game"
const ROLE_SYSTEM = "system"
const ROLE_TOOL = "tool"

# Android packages that are this launcher or helper launchers: never shown.
const TOOLS = {
	"aaa.oculusgodotlauncher.app": "Horizon Classic (this launcher)",
	"com.godot.game": "Horizon Classic (older export with the default Godot package id)",
	"com.gyrojoe.oculustvlauncher.appstarter": "Oculus TV launcher helper",
}

# Known Oculus platform packages: system infrastructure whatever Android reports.
const SYSTEM = {
	"com.oculus.socialplatform": "Oculus social platform",
	"com.oculus.assistant": "Oculus assistant",
	"com.oculus.mediaplayer": "Oculus media player service",
	"com.oculus.systemutilities": "Oculus system utilities",
	"com.oculus.systemactivities": "Oculus system activities",
	"com.oculus.home": "Oculus Home",
	"com.oculus.horizon": "Oculus Horizon",
	"com.oculus.vrshell": "Oculus VR shell",
}

# OldUI-Go's own system applications. They are not Android packages and never appear in the Library;
# "where" says which part of the interface they live in. "kind" tells the Settings page how to open them.
const OWN = [
	{"id": "launcher", "name": "Library", "where": "Dock > Apps", "kind": "window"},
	{"id": "files", "name": "Files", "where": "Dock > Files", "kind": "window"},
	{"id": "gallery", "name": "Camera", "where": "Dock > Camera", "kind": "window"},
	{"id": "browser", "name": "Browser", "where": "Dock > Browser", "kind": "window"},
	{"id": "settings", "name": "Settings", "where": "Dock > Settings", "kind": "page"},
	{"id": "store", "name": "Store", "where": "Dock > Store", "kind": "window"},
	{"id": "events", "name": "Explore", "where": "Dock > Explore, Library > Explore", "kind": "window"},
	{"id": "profile", "name": "Profile", "where": "Dock, Settings > Personalization > Profile Picture", "kind": "page"},
	{"id": "recovery", "name": "Recovery", "where": "Settings > Recovery", "kind": "page"},
	{"id": "diagnostics", "name": "Diagnostics", "where": "Settings > Experimental Lab", "kind": "page"},
]

# Only used when the plugin did not send a "system" field (older Java build): last-resort name matching.
const LEGACY_NAMES = ["socialplatform", "social platform", "oculus social platform", "oculus vr", "gear vr",
	"oculus system utilities", "oculus system activities", "quest app launcher"]
const LEGACY_PARTS = ["oculus assistant", "oculus media plugin", "appstarter"]

static func is_vr_type(t) -> bool:
	return t == "GO" or t == "GEAR" or t == "QUEST"

# Returns the role for one entry of the installed-apps list ({name, package, type, system?, game?}).
static func role_of(app: Dictionary) -> String:
	var pkg = str(app.get("package", ""))
	if pkg == "" or TOOLS.has(pkg):
		return ROLE_TOOL
	if SYSTEM.has(pkg):
		return ROLE_SYSTEM
	if app.has("system"):
		if bool(app["system"]):
			return ROLE_SYSTEM
	else:
		var n = str(app.get("name", "")).strip_edges().to_lower()
		if n in LEGACY_NAMES:
			return ROLE_SYSTEM
		for part in LEGACY_PARTS:
			if n.find(part) >= 0:
				return ROLE_SYSTEM
	if is_vr_type(str(app.get("type", ""))):
		return ROLE_VR
	if bool(app.get("game", false)):
		return ROLE_GAME
	return ROLE_USER

static func is_listed(role: String) -> bool:
	return role == ROLE_USER or role == ROLE_VR or role == ROLE_GAME

# why an app got its role (for the diagnostics list)
static func reason(app: Dictionary) -> String:
	var pkg = str(app.get("package", ""))
	if TOOLS.has(pkg):
		return "registry: " + str(TOOLS[pkg])
	if SYSTEM.has(pkg):
		return "registry: " + str(SYSTEM[pkg])
	if app.has("system"):
		return "Android system flag" if bool(app["system"]) else "installed by the user"
	return "plugin has no system flag (old Java build): name fallback"
