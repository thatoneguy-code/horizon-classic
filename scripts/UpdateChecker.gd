extends Node

# Keep LOCAL_VERSION in sync with version.txt and export_presets.cfg version/name.
const LOCAL_VERSION = "1.0.1"
# OldUI-Go has no release server yet. The upstream project's version file used to be checked here, which would have
# announced updates to a different program, so the check is off until OldUI-Go has its own version.txt to point at.
const VERSION_URL = ""
const CHECK_DELAY_SEC = 2.5
const REQUEST_TIMEOUT_SEC = 10.0

var http = null
var banner = null
var label = null
var remote_version = ""
var check_started = false
var check_finished = false
var timeout_timer = null

func _ready():
	http = HTTPRequest.new()
	add_child(http)
	http.connect("request_completed", self, "_on_request_completed")
	Language.connect("language_changed", self, "_on_language_changed")
	# Single delayed check at startup — never retried
	var t = Timer.new()
	t.wait_time = CHECK_DELAY_SEC
	t.one_shot = true
	t.connect("timeout", self, "start_check")
	add_child(t)
	t.start()

func start_check():
	if check_started or check_finished or http == null or VERSION_URL == "":
		return
	check_started = true
	print("[Update] Checking once: ", VERSION_URL)
	var err = http.request(VERSION_URL)
	if err != OK:
		# Silent: no bubble on network/setup failure
		_finish_check()
		return
	timeout_timer = Timer.new()
	timeout_timer.wait_time = REQUEST_TIMEOUT_SEC
	timeout_timer.one_shot = true
	timeout_timer.connect("timeout", self, "_on_request_timeout")
	add_child(timeout_timer)
	timeout_timer.start()

func _on_request_timeout():
	if check_finished:
		return
	# Silent cancel — no UI
	if http:
		http.cancel_request()
	_finish_check()

func _on_request_completed(result, response_code, _headers, body):
	if check_finished:
		return
	_stop_timeout_timer()
	# Any failure / non-200 / bad body → silent, no bubble
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		_finish_check()
		return
	if body == null or body.size() == 0:
		_finish_check()
		return
	var text = body.get_string_from_utf8().strip_edges()
	var line = text.split("\n")[0].strip_edges()
	remote_version = _normalize_version(line)
	if remote_version == "":
		_finish_check()
		return
	print("[Update] local=", LOCAL_VERSION, " remote=", remote_version)
	if _is_newer(remote_version, LOCAL_VERSION) and not _was_dismissed(remote_version):
		_show_banner()
	_finish_check()

func _finish_check():
	check_finished = true
	_stop_timeout_timer()

func _stop_timeout_timer():
	if timeout_timer and is_instance_valid(timeout_timer):
		timeout_timer.stop()
		timeout_timer.queue_free()
	timeout_timer = null

func _normalize_version(v: String) -> String:
	var s = v.strip_edges()
	if s.begins_with("v") or s.begins_with("V"):
		s = s.substr(1)
	var out = ""
	for i in range(s.length()):
		var ch = s[i]
		if (ch >= "0" and ch <= "9") or ch == ".":
			out += ch
		else:
			break
	return out

func _parse_ver(v: String) -> Array:
	var parts = _normalize_version(v).split(".")
	var nums = [0, 0, 0]
	for i in range(min(3, parts.size())):
		nums[i] = int(parts[i])
	return nums

func _is_newer(remote_ver: String, local: String) -> bool:
	var ra = _parse_ver(remote_ver)
	var la = _parse_ver(local)
	for i in range(3):
		if ra[i] > la[i]:
			return true
		if ra[i] < la[i]:
			return false
	return false

func _was_dismissed(ver: String) -> bool:
	var cfg = ConfigFile.new()
	if cfg.load("user://settings.cfg") != OK:
		return false
	return str(cfg.get_value("system", "dismissed_update_version", "")) == ver

func _save_dismissed(ver: String):
	var cfg = ConfigFile.new()
	cfg.load("user://settings.cfg")
	cfg.set_value("system", "dismissed_update_version", ver)
	cfg.save("user://settings.cfg")

func _host_control():
	var main = get_parent()
	if main == null:
		return null
	return main.get_node_or_null("ContentViewport/Control")

func _show_banner():
	var host = _host_control()
	if host == null:
		return
	if banner and is_instance_valid(banner):
		banner.queue_free()
	banner = PanelContainer.new()
	banner.name = "UpdateBanner"
	banner.mouse_filter = Control.MOUSE_FILTER_STOP
	banner.anchor_left = 0.5
	banner.anchor_right = 0.5
	banner.anchor_top = 0.0
	banner.anchor_bottom = 0.0
	banner.margin_left = -280
	banner.margin_right = 280
	banner.margin_top = 12
	banner.margin_bottom = 64
	banner.rect_min_size = Vector2(560, 52)

	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.12, 0.18, 0.94)
	style.border_color = Color(0.0, 0.82, 1.0, 0.85)
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.corner_radius_top_left = 12
	style.corner_radius_top_right = 12
	style.corner_radius_bottom_left = 12
	style.corner_radius_bottom_right = 12
	style.content_margin_left = 14
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	banner.add_stylebox_override("panel", style)

	var row = HBoxContainer.new()
	row.set("custom_constants/separation", 12)
	banner.add_child(row)

	label = Label.new()
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.valign = Label.VALIGN_CENTER
	label.autowrap = true
	label.add_color_override("font_color", Color(0.85, 0.95, 1.0, 1))
	row.add_child(label)

	var close_btn = Button.new()
	close_btn.text = "OK"
	close_btn.rect_min_size = Vector2(72, 40)
	close_btn.connect("pressed", self, "_on_dismiss_pressed")
	row.add_child(close_btn)

	_update_label_text()
	host.add_child(banner)
	host.move_child(banner, host.get_child_count() - 1)

func _update_label_text():
	if label == null or remote_version == "":
		return
	label.text = Language.translate("UPDATE_AVAILABLE") % remote_version

func _on_language_changed(_locale):
	if banner and is_instance_valid(banner):
		_update_label_text()

func _on_dismiss_pressed():
	if remote_version != "":
		_save_dismissed(remote_version)
	if banner and is_instance_valid(banner):
		banner.queue_free()
	banner = null
	label = null
