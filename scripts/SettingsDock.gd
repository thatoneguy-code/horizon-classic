extends Reference
# Settings > Personalization > App Library: the dock's pinned apps, recent apps in the dock, and where system apps are listed.
# (This used to be the top of Settings > Apps, which is now Permissions / App Locks / Installed Apps.)

const UIKit = preload("res://scripts/UIKit.gd")
const SysAppsUI = preload("res://scripts/SettingsSysApps.gd")

static func build(h):
	h.col.add_child(UIKit.section("Dock"))
	var shown = 0
	for pkg in h.main.pinned_packages:
		var a = h.main.app_manager.find_app(pkg)
		if a == null:
			continue
		shown += 1
		var r = UIKit.row(str(a.get("name", pkg)), "Pinned to the dock", false)
		var unpin = Button.new()
		unpin.text = "Unpin"
		unpin.anchor_left = 1.0
		unpin.anchor_right = 1.0
		unpin.anchor_bottom = 1.0
		unpin.margin_left = -190
		unpin.margin_right = -20
		unpin.margin_top = 16
		unpin.margin_bottom = -16
		UIKit.dialog_button(unpin, false)
		unpin.rect_min_size.y = 0
		unpin.connect("pressed", h, "_on_unpin", [pkg])
		r.add_child(unpin)
		h.col.add_child(r)
	if shown == 0:
		var empty = UIKit.row("No pinned apps", "Press the three dots on an app in the App Library, then choose Pin to Dock", false)
		h.col.add_child(empty)
	h.col.add_child(h.SYS.switch_row(h, "Show recent apps in the dock", "The apps you opened last (up to 3) after the divider. Pinned apps never appear twice", h.main.show_dock_recents, h.main, "set_show_recents"))
	var clr = UIKit.row("Clear recent apps", "Forget what you opened lately. Pinned apps stay pinned")
	clr.connect("pressed", h, "_on_clear_recents", [clr])
	h.col.add_child(clr)
	h.col.add_child(UIKit.section("Where recent apps come from"))
	h._note(_recent_sources(h.main.app_manager))
	h._note(_recent_trace(h.main))
	SysAppsUI.new().build(h)


# one honest line: what the recents list is built from right now
static func _recent_sources(am) -> String:
	var ours = am.last_launched.size()
	var t = "Opened from Horizon Classic: " + str(ours) + " app(s). "
	if not am.usage_known:
		return t + "Android's usage list: not available (the installed APK is older than these scripts: re-export it)."
	if not am.usage_access:
		return t + "Android's usage list: off. Allow Usage access (Settings > Startup and Return) to also see apps opened any other way."
	return t + "Android's usage list: " + str(am.usage_last.size()) + " app(s), so apps opened any way are included."


# where the list loses apps, in plain numbers (so a headset screenshot shows the exact step)
static func _recent_trace(main) -> String:
	var am = main.app_manager
	var r = am.recents_report(main.pinned_packages)
	var shown = 0
	if main.dock and main.dock.dock_recents != null:
		shown = main.dock.dock_recents.get_child_count()
	return ("Setting 'Show recent apps in the dock': " + ("on" if main.show_dock_recents else "OFF") + ". Installed apps known: " + str(r["apps"]) + ". Opened from Horizon Classic and still installed: " + str(r["ours_installed"]) + " of " + str(r["ours"]) + ". In Android's usage list and installed (not system): " + str(r["usage_installed"]) + " (system ones left out: " + str(r["usage_system"]) + "). Candidates: " + str(r["candidates"]) + ", not pinned: " + str(r["not_pinned"]) + ". Tiles in the dock right now: " + str(shown) + ".")
