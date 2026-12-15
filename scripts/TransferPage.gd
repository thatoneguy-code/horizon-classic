extends Node

# Settings > System > Wi-Fi Transfer (see TransferServer.gd for what the server does and does not do)

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")

var h = null
var main = null

static func build(host):
	var me = load("res://scripts/TransferPage.gd").new()
	me.h = host
	me.main = host.main
	host.col.add_child(me)
	me._rows()

func _rows():
	var t = main.transfer
	var on = t != null and t.running
	var sw = UIKit.row("Wi-Fi Transfer", "Send files to the headset from a computer on the same Wi-Fi. Off until you switch it on.")
	var s = UIKit.add_switch(sw, on)
	s.set_meta("on", on)
	sw.connect("pressed", self, "_toggle")
	h.col.add_child(sw)
	if on:
		h.col.add_child(UIKit.section("On your computer"))
		var adr = t.addresses()
		var line = "Open this address in a web browser: " + (PoolStringArray(adr).join("   or   ") if not adr.empty() else "(no Wi-Fi address found - is the headset on Wi-Fi?)")
		_note("Address", line)
		_note("PIN: " + t.pin, "Type this PIN on the page. Wrong guesses lock it for a minute.")
		var np = UIKit.row("New PIN", "Change the PIN now", true)
		np.connect("pressed", self, "_new_pin")
		h.col.add_child(np)
		h.col.add_child(UIKit.row("Last thing that happened", t.last_event, false))
	h.col.add_child(UIKit.section("Good to know"))
	_note("Where files go", "Store folder: /sdcard/OldUI-Go/store (the Store looks there for APKs). Transfer folder: /sdcard/OldUI-Go/transfer. Existing files are never overwritten.")
	_note("Safety", "Only devices on your own network can connect, and everything needs the PIN. The connection is plain http (not encrypted), so use it on a Wi-Fi you trust. Nothing is installed by itself. It switches off after 15 minutes without use, or when you leave the app.")

func _toggle():
	var t = main.transfer
	if t.running:
		t.stop()
	elif not t.start():
		main.notify("error", "Wi-Fi Transfer couldn't start", "None of the ports 8080, 8081, 8082, 8090 is free.", "")
	h.show_page("transfer")

func _new_pin():
	main.transfer.new_pin()
	h.show_page("transfer")

# a title and a wrapped grey paragraph (the normal row only shows one line)
func _note(title: String, text: String):
	var v = VBoxContainer.new()
	v.add_constant_override("separation", 4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var m = MarginContainer.new()
	m.add_constant_override("margin_left", 18)
	m.add_constant_override("margin_right", 18)
	m.add_constant_override("margin_top", 10)
	m.add_constant_override("margin_bottom", 10)
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.add_child(v)
	v.add_child(UIKit.label(title, "f_name", OTheme.c("text")))
	var l = UIKit.label(text, "f_small", OTheme.c("text_dim"))
	l.autowrap = true
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(l)
	h.col.add_child(m)
