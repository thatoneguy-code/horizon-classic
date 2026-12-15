extends Node

# Stage Z.4: Do Not Disturb rows on the Notifications settings page (Settings > Notifications, the gear on that page, and
# the moon button in Quick Settings). While it is on, new notices are kept in the list but filed as read: the dock bell shows
# no count. Errors are always kept unread. A daily schedule (default 22:00 to 07:00) can switch it on by itself.

const UIKit = preload("res://scripts/UIKit.gd")

var n = null
var vals = {}
var sws = {}

static func add(h, notes):
	h.col.add_child(UIKit.section("Do Not Disturb"))
	var me = load("res://scripts/NotifDnd.gd").new()
	me.n = notes
	var r1 = UIKit.row("Do Not Disturb", "New notices go to the list quietly (no count on the bell)", true)
	me.sws["dnd"] = UIKit.add_switch(r1, notes.dnd)
	r1.add_child(me)
	r1.connect("pressed", me, "_tap_dnd")
	h.col.add_child(r1)
	var r2 = UIKit.row("Schedule", "Turns it on by itself every day between these hours", true)
	me.sws["sched"] = UIKit.add_switch(r2, notes.dnd_sched)
	r2.connect("pressed", me, "_tap_sched")
	h.col.add_child(r2)
	var r3 = UIKit.row("From", "Tap to add an hour", true)
	me.vals["from"] = UIKit.add_value(r3, me.hour_text(notes.dnd_from))
	r3.connect("pressed", me, "_tap_from")
	h.col.add_child(r3)
	var r4 = UIKit.row("Until", "Tap to add an hour", true)
	me.vals["to"] = UIKit.add_value(r4, me.hour_text(notes.dnd_to))
	r4.connect("pressed", me, "_tap_to")
	h.col.add_child(r4)

func hour_text(h: int) -> String:
	return "%02d:00" % h

func _tap_dnd():
	n.set_dnd(not n.dnd)
	UIKit.set_switch(sws["dnd"], n.dnd)

func _tap_sched():
	n.set_dnd_sched(not n.dnd_sched)
	UIKit.set_switch(sws["sched"], n.dnd_sched)

func _tap_from():
	n.set_dnd_hours(n.dnd_from + 1, n.dnd_to)
	vals["from"].text = hour_text(n.dnd_from)

func _tap_to():
	n.set_dnd_hours(n.dnd_from, n.dnd_to + 1)
	vals["to"].text = hour_text(n.dnd_to)
