extends Node

# In-headset smoothness test (Settings > Recovery and Diagnostics > Smoothness test).
# Runs a fixed script of the same actions the PC benchmark uses (idle, three windows, layout changes, settings pages,
# environment switches), records every frame time, prints mean / p50 / p95 / worst and how many frames missed the
# Go's 72 Hz budget (13.9 ms), and writes a report file so the numbers can be read back without ADB.
# The test puts the launcher back the way it was when it finishes.

signal finished
const BUDGET_MS = 13.9
const REPORT_ANDROID = "/sdcard/OldUI-Go/perf-report.txt"
const REPORT_PC = "user://perf-report.txt"

var main = null
var running = false
var status = ""
var results = []          # [label, stats dict]
var _rec = false
var _buf = []
var _cancel = false

func setup(m):
	main = m
	set_process(false)

func _process(delta):
	if _rec:
		_buf.append(delta * 1000.0)

func cancel():
	_cancel = true

func report_path() -> String:
	return REPORT_ANDROID if OS.get_name() == "Android" else REPORT_PC

static func stats(b: Array) -> Dictionary:
	if b.empty():
		return {"n": 0}
	var s = b.duplicate()
	s.sort()
	var sum = 0.0
	var late = 0
	for v in s:
		sum += v
		if v > BUDGET_MS * 1.5:
			late += 1
	return {"n": s.size(), "mean": sum / s.size(), "p50": s[int(s.size() * 0.5)], "p95": s[min(s.size() - 1, int(s.size() * 0.95))],
		"max": s[s.size() - 1], "late": late, "late_pct": 100.0 * late / s.size()}

func _begin():
	_buf = []
	_rec = true

func _end(label: String):
	_rec = false
	var st = stats(_buf)
	results.append([label, st])
	status = label + " done"
	return st

func _wait(sec: float):
	yield(main.get_tree().create_timer(sec), "timeout")

func _frames(n: int):
	for i in range(n):
		yield(main.get_tree(), "idle_frame")

# ---- the script ----
func run():
	if running:
		return
	running = true
	_cancel = false
	results = []
	set_process(true)
	var w = main.windows
	var tab0 = main.current_tab
	var layout0 = w.layout
	var bg0 = main.current_background
	status = "Starting..."
	yield(_frames(30), "completed")
	# 1 idle launcher
	w.close_all()
	main._on_Tab_pressed("apps")
	yield(_wait(1.0), "completed")
	status = "Idle launcher (5 s)"
	_begin()
	yield(_wait(5.0), "completed")
	_end("Idle, launcher only")
	# 2 three windows
	if not _cancel:
		main._on_Tab_pressed("files")
		main._on_Tab_pressed("gallery")
		main._on_Tab_pressed("apps")
		w.set_layout("three")
		yield(_wait(1.5), "completed")
		status = "Idle, 3 windows (5 s)"
		_begin()
		yield(_wait(5.0), "completed")
		_end("Idle, 3 windows open")
	# 3 layout changes
	if not _cancel:
		status = "Changing layouts"
		_begin()
		for k in range(3):
			for l in ["single", "side", "three", "free"]:
				w.set_layout(l)
				yield(_wait(0.5), "completed")
		_end("Layout changes (12 switches)")
	# 4 settings pages
	if not _cancel:
		status = "Opening settings pages"
		_begin()
		for p in ["personalization", "storage", "apps", "experimental", "recovery"]:
			main.open_settings_page(p)
			yield(_wait(0.6), "completed")
		_end("Settings pages (6 pages)")
	# 5 environment switches: worst frame during each load
	if not _cancel and main.envm:
		var ids = []
		for id in main.envm.builtin_ids():
			if main.envm.is_installed(id):
				ids.append(id)
		for id in ids:
			if _cancel:
				break
			status = "Loading environment: " + id
			_begin()
			main.set_background_style(main.envm.style_for(id))
			var guard = 0
			while main.envm.loading and guard < 1500:
				yield(main.get_tree(), "idle_frame")
				guard += 1
			yield(_wait(1.0), "completed")
			var st = _end("Environment " + id + (" (load " + str(main.envm.last_load.get("ms", 0)) + " ms)"))
	# put things back
	main.set_background_style(bg0)
	w.set_layout(layout0 if layout0 != "" else "free")
	main._on_Tab_pressed(tab0)
	_rec = false
	set_process(false)
	running = false
	status = "Cancelled" if _cancel else "Finished"
	_write_report()
	emit_signal("finished")

func summary_lines() -> Array:
	var out = []
	for r in results:
		var s = r[1]
		if s["n"] == 0:
			out.append([r[0], "no frames"])
			continue
		out.append([r[0], "mean %.1f ms, p95 %.1f, worst %.1f, %d%% frames over 21 ms (%d frames)" % [s["mean"], s["p95"], s["max"], int(s["late_pct"]), s["n"]]])
	return out

func _write_report():
	var lines = ["Horizon Classic smoothness test", "Version: " + str(main.settings_pages.launcher_version()) if main.settings_pages else "",
		"Date: " + str(OS.get_datetime()["year"]) + "-" + str(OS.get_datetime()["month"]) + "-" + str(OS.get_datetime()["day"]),
		"OS: " + OS.get_name() + "   driver: " + str(OS.get_current_video_driver()) + "   VR: " + str(main.is_vr_active),
		"Budget: 13.9 ms per frame at 72 Hz. 'late' = over 21 ms.", ""]
	for l in summary_lines():
		lines.append(l[0] + ": " + l[1])
	lines.append("")
	lines.append("Frame times include the work of the action itself. Compare runs on the same device only.")
	var d = Directory.new()
	if report_path().begins_with("/sdcard"):
		d.make_dir_recursive("/sdcard/OldUI-Go")
	var f = File.new()
	if f.open(report_path(), File.WRITE) == OK:
		f.store_string(PoolStringArray(lines).join("\n"))
		f.close()
