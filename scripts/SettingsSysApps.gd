extends Reference
# Settings > Apps > "System applications": shows how OldUI-Go's own apps and the Android system apps are kept apart from the Library.

const SysApps = preload("res://scripts/SystemApps.gd")
const UIKit = preload("res://scripts/UIKit.gd")

const OPEN = {"launcher": ["tab", "apps"], "files": ["tab", "files"], "gallery": ["tab", "gallery"], "browser": ["tab", "browser"],
	"settings": ["tab", "settings"], "store": ["tab", "store"], "events": ["tab", "events"],
	"recovery": ["page", "recovery"], "profile": ["page", "profileview"], "diagnostics": ["page", "experimental"]}

func build(h):
	var col = h.col
	col.add_child(UIKit.section("System apps in the Library"))
	col.add_child(h.SYS.switch_row(h, "Show system apps in the Library", "On: Files, Camera, Settings, Store and the Android system apps are listed with your apps (and under System). Off: only under the System filter", h.main.app_manager.show_system, h.main.app_manager, "set_show_system"))
	col.add_child(UIKit.section("Horizon Classic system applications"))
	h._note("These are part of the launcher. They are marked as system apps and kept apart from the apps you installed; you can also open them from here, the dock or Settings.")
	for o in SysApps.OWN:
		var r = UIKit.row(str(o["name"]), str(o["where"]))
		UIKit.add_chevron(r)
		r.connect("pressed", h, "open_own", [str(o["id"])])
		col.add_child(r)
	col.add_child(UIKit.section("Android system apps"))
	var am = h.main.app_manager
	var n = am.android_system_count()
	h._info_row("Found on this headset", str(n))
	var show = UIKit.row("Show system apps", "Open the Library with the System filter", true)
	UIKit.add_chevron(show)
	show.connect("pressed", h, "show_system_apps")
	col.add_child(show)
	var shown = 0
	for a in am.apps_data:
		if str(a.get("role", "")) != SysApps.ROLE_SYSTEM or a.get("own", false):
			continue
		var rr = UIKit.row(str(a.get("name", "?")), str(a.get("package", "")) + "  -  " + str(a.get("why", "")), false)
		col.add_child(rr)
		shown += 1
		if shown >= 12:
			break
	if n > shown:
		h._note("... and %d more." % (n - shown))
