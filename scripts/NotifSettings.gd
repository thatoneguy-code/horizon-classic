extends Node

# Stage Z.6: Settings > Notifications. The list of notices is the bell's list (launcher page notifs); this page is the switches,
# like Meta's Settings > Notifications but only with what Horizon Classic really has: Do Not Disturb, pop-up banners, and one
# switch per kind of notice, grouped (Device, Store and Explore). A switched-off kind is not posted at all. Problems are always shown.
# (Meta's phone notifications, Supervision, Scoreboards and so on are gone: they need Meta's online services.)

const UIKit = preload("res://scripts/UIKit.gd")

const GROUPS = [
	["Device", [["update", "App updates", "When Horizon Classic or an app on this headset has been updated"],
		["install", "Installs", "When an app has finished installing or was removed"],
		["storage", "Storage", "When the headset's storage is almost full"],
		["system", "System notices", "Safe mode, restarts and other notices from the launcher"]]],
	["Store and Explore", [["download", "Downloads", "When a Store download finishes or fails"],
		["event", "Events", "Reminders for events you are going to"],
		["env", "Environments", "When a 3D environment could not be loaded"]]],
]

var n = null
var h = null
var sws = {}

static func build(host):
	var me = load("res://scripts/NotifSettings.gd").new()
	me.n = host.main.notifications
	me.h = host
	var col = host.col
	col.add_child(me)
	load("res://scripts/NotifDnd.gd").add(host, me.n)
	col.add_child(UIKit.section("Pop-ups"))
	var rp = UIKit.row("Show pop-up notifications", "A banner for a few seconds when something new arrives", true)
	me.sws["_popups"] = UIKit.add_switch(rp, me.n.popups)
	rp.connect("pressed", me, "_tap_popups")
	col.add_child(rp)
	for g in GROUPS:
		col.add_child(UIKit.section(str(g[0])))
		for k in g[1]:
			var r = UIKit.row(str(k[1]), str(k[2]), true)
			me.sws[str(k[0])] = UIKit.add_switch(r, not me.n.is_muted(str(k[0])))
			r.connect("pressed", me, "_tap_kind", [str(k[0])])
			col.add_child(r)
	col.add_child(UIKit.section("Problems"))
	col.add_child(UIKit.row("Problems", "Things that went wrong are always shown", false))
	col.add_child(UIKit.section("Notifications"))
	var op = UIKit.row("Open notifications", "Your list of notices (also the bell on the dock)", true)
	UIKit.add_chevron(op)
	op.connect("pressed", me, "_open_list")
	col.add_child(op)
	if me.n.items.size() > 0:
		var cl = UIKit.row("Clear all notifications", "", true)
		cl.connect("pressed", me, "_clear")
		col.add_child(cl)

func _tap_popups():
	n.set_popups(not n.popups)
	UIKit.set_switch(sws["_popups"], n.popups)

func _tap_kind(kind: String):
	n.set_muted(kind, not n.is_muted(kind))
	UIKit.set_switch(sws[kind], not n.is_muted(kind))

func _open_list():
	h.main.open_notifications()

func _clear():
	n.clear_all()
	h.show_page("notifications")
