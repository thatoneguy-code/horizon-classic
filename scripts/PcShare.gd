extends Node

# Camera > Send to PC: a tiny read-only web page on the headset so a computer on the SAME Wi-Fi can download photos and
# videos with a normal browser. Off until you press the button, needs the secret address shown on screen, only lists
# pictures and videos (never other files), can't upload or delete, and switches itself off after ten idle minutes.
# PC-testable (this is plain Godot networking); not yet tried on a Go or with a real second device.

const PluginHas = preload("res://scripts/PluginHas.gd")
const PORTS = [8765, 8766, 8767, 8768]
const IDLE_SECONDS = 600.0
const CHUNK = 262144
const EXT = ["png", "jpg", "jpeg", "webp", "bmp", "gif", "mp4", "mkv", "webm", "mov", "3gp", "ogv"]
const MIME = {"png": "image/png", "jpg": "image/jpeg", "jpeg": "image/jpeg", "webp": "image/webp", "bmp": "image/bmp", "gif": "image/gif", "mp4": "video/mp4", "mkv": "video/x-matroska", "webm": "video/webm", "mov": "video/quicktime", "3gp": "video/3gpp", "ogv": "video/ogg"}

signal changed

var plugin_override = null
var ip_override = ""
var folders = []          # folders to list (strings)
var running = false
var port = 0
var token = ""
var served = 0            # files sent this time
var last_error = ""
var _server = null
var _conns = []
var _items = {}
var _idle = 0.0

func _ready():
	set_process(false)

func _plugin():
	if plugin_override != null:
		return plugin_override
	if Engine.has_singleton("AppManagerPlugin"):
		return Engine.get_singleton("AppManagerPlugin")
	return null

func local_ip() -> String:
	if ip_override != "":
		return ip_override
	var p = _plugin()
	if p != null and PluginHas.has(p, "wifiIp"):
		var s = str(p.call("wifiIp"))
		if s != "":
			return s
	for a in IP.get_local_addresses():
		var s = str(a)
		if s.find(":") >= 0 or s.begins_with("127.") or s.begins_with("169.254."):
			continue
		if s.begins_with("192.168.") or s.begins_with("10.") or s.begins_with("172."):
			return s
	return ""

func url() -> String:
	if not running:
		return ""
	var ip = local_ip()
	if ip == "":
		return ""
	return "http://" + ip + ":" + str(port) + "/" + token + "/"

func start() -> String:
	if running:
		return ""
	last_error = ""
	_server = TCP_Server.new()
	var ok = false
	for pt in PORTS:
		if _server.listen(pt) == OK:
			port = pt
			ok = true
			break
	if not ok:
		_server = null
		last_error = "Another app is using the sharing ports."
		return last_error
	var rng = RandomNumberGenerator.new()
	rng.seed = OS.get_ticks_usec() + OS.get_unix_time() * 7919
	var chars = "abcdefghjkmnpqrstuvwxyz23456789"
	token = ""
	for i in range(8):
		token += chars[rng.randi() % chars.length()]
	served = 0
	_idle = 0.0
	running = true
	set_process(true)
	emit_signal("changed")
	if local_ip() == "":
		last_error = "No Wi-Fi address found. Connect the headset to Wi-Fi."
	return ""

func stop():
	for c in _conns:
		_close(c)
	_conns.clear()
	if _server != null:
		_server.stop()
	_server = null
	running = false
	set_process(false)
	emit_signal("changed")

func _process(d):
	if not running:
		return
	while _server.is_connection_available():
		var peer = _server.take_connection()
		if peer != null:
			_conns.append({"peer": peer, "buf": PoolByteArray(), "out": PoolByteArray(), "file": null, "left": 0, "state": "req", "age": 0.0})
	var keep = []
	for c in _conns:
		c["age"] += d
		if _step(c):
			keep.append(c)
		else:
			_close(c)
	_conns = keep
	if _conns.empty():
		_idle += d
		if _idle >= IDLE_SECONDS:
			stop()
	else:
		_idle = 0.0

func _close(c):
	if c["file"] != null:
		c["file"].close()
		c["file"] = null
	c["peer"].disconnect_from_host()

# true = keep the connection
func _step(c) -> bool:
	var peer = c["peer"]
	if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		return false
	if c["state"] == "req":
		if c["age"] > 15.0:
			return false
		var n = peer.get_available_bytes()
		if n > 0:
			var r = peer.get_data(int(min(n, 8192)))
			if r[0] == OK:
				var nb = c["buf"]   # a PoolByteArray in a Dictionary is a copy: put it back after appending
				nb.append_array(r[1])
				c["buf"] = nb
		if c["buf"].size() > 16384:
			return false
		var text = c["buf"].get_string_from_utf8()
		if text.find("\r\n\r\n") < 0:
			return true
		_idle = 0.0
		_handle(c, text)
		c["state"] = "send"
		c["age"] = 0.0
	if c["state"] == "send":
		if c["out"].size() == 0 and c["file"] != null and c["left"] > 0:
			var f = c["file"]
			var take = int(min(CHUNK, c["left"]))
			c["out"] = f.get_buffer(take)
			c["left"] -= take
			if c["left"] <= 0:
				f.close()
				c["file"] = null
		if c["out"].size() > 0:
			var res = peer.put_partial_data(c["out"])
			if res[0] != OK:
				return false
			var sent = int(res[1])
			c["age"] = 0.0
			if sent >= c["out"].size():
				c["out"] = PoolByteArray()
			else:
				c["out"] = c["out"].subarray(sent, c["out"].size() - 1)
		if c["out"].size() == 0 and c["file"] == null:
			return false
		if c["age"] > 60.0:
			return false
	return true

func _handle(c, text: String):
	var line = text.split("\r\n")[0]
	var parts = line.split(" ")
	if parts.size() < 2 or not (parts[0] in ["GET", "HEAD"]):
		_reply(c, 405, "text/plain", "Only viewing and downloading is allowed.".to_utf8())
		return
	var path = parts[1].split("?")[0].http_unescape()
	var segs = path.split("/", false)
	if segs.size() == 0 or segs[0] != token:
		_reply(c, 403, "text/plain", "Use the address shown on the headset.".to_utf8())
		return
	if segs.size() == 1:
		_reply(c, 200, "text/html; charset=utf-8", _index().to_utf8(), parts[0] == "HEAD")
		return
	if segs.size() == 4 and segs[1] == "f" and segs[2].is_valid_integer():
		var id = int(segs[2])
		if _items.has(id):
			_send_file(c, _items[id], parts[0] == "HEAD")
			return
	_reply(c, 404, "text/plain", "Not found. Reload the page.".to_utf8())

func _reply(c, code: int, mime: String, body: PoolByteArray, head_only: bool = false):
	var names = {200: "OK", 403: "Forbidden", 404: "Not Found", 405: "Method Not Allowed"}
	var h = "HTTP/1.1 %d %s\r\nContent-Type: %s\r\nContent-Length: %d\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n" % [code, names.get(code, "OK"), mime, body.size()]
	var out = h.to_utf8()
	if not head_only:
		out.append_array(body)
	c["out"] = out

func _send_file(c, path: String, head_only: bool):
	var f = File.new()
	if f.open(path, File.READ) != OK:
		_reply(c, 404, "text/plain", "Could not open that file.".to_utf8())
		return
	var flen = f.get_len()
	var mime = MIME.get(path.get_extension().to_lower(), "application/octet-stream")
	var h = "HTTP/1.1 200 OK\r\nContent-Type: %s\r\nContent-Length: %d\r\nContent-Disposition: attachment; filename=\"%s\"\r\nConnection: close\r\n\r\n" % [mime, flen, path.get_file().replace("\"", "_")]
	c["out"] = h.to_utf8()
	served += 1
	if head_only or flen == 0:
		f.close()
		return
	c["file"] = f
	c["left"] = flen
	emit_signal("changed")

func _scan(dir: String, depth: int, out: Array):
	var d = Directory.new()
	if d.open(dir) != OK:
		return
	d.list_dir_begin(true, true)
	var n = d.get_next()
	while n != "":
		var full = dir.plus_file(n)
		if d.current_is_dir():
			if depth < 2 and out.size() < 600:
				_scan(full, depth + 1, out)
		elif n.get_extension().to_lower() in EXT and out.size() < 600:
			var f = File.new()
			var size = 0
			if f.open(full, File.READ) == OK:
				size = f.get_len()
				f.close()
			out.append({"path": full, "name": n, "size": size, "mtime": f.get_modified_time(full)})
		n = d.get_next()
	d.list_dir_end()

func _newest(a, b):
	return a["mtime"] > b["mtime"]

static func _size(n: int) -> String:
	if n >= 1048576:
		return str(stepify(n / 1048576.0, 0.1)) + " MB"
	return str(int(n / 1024)) + " KB"

static func _esc(t: String) -> String:
	return t.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;").replace("\"", "&quot;")

func _index() -> String:
	var list = []
	var seen = {}
	for fo in folders:
		if not seen.has(fo):
			seen[fo] = true
			_scan(fo, 0, list)
	list.sort_custom(self, "_newest")
	_items.clear()
	var rows = ""
	var id = 0
	for it in list:
		_items[id] = it["path"]
		var dt = OS.get_datetime_from_unix_time(int(it["mtime"]))
		var stamp = "%04d-%02d-%02d %02d:%02d" % [dt["year"], dt["month"], dt["day"], dt["hour"], dt["minute"]]
		var nm = str(it["name"])
		rows += "<tr><td><a href=\"f/%d/%s\" download=\"%s\">%s</a></td><td>%s</td><td>%s</td></tr>\n" % [id, nm.http_escape(), _esc(nm), _esc(nm), _size(int(it["size"])), stamp]
		id += 1
	if id == 0:
		rows = "<tr><td colspan=3>No photos or videos found yet.</td></tr>"
	return "<!doctype html><html><head><meta charset=utf-8><meta name=viewport content=\"width=device-width,initial-scale=1\"><title>Horizon Classic photos and videos</title><style>body{font-family:sans-serif;background:#16202b;color:#e8eef5;margin:24px}a{color:#6db3ff}td,th{padding:8px 14px;text-align:left;border-bottom:1px solid #2c3a49}table{border-collapse:collapse}</style></head><body><h2>Horizon Classic photos and videos</h2><p>Click a name to download it. This page only lists pictures and videos and can't change anything on the headset.</p><table><tr><th>File</th><th>Size</th><th>Date</th></tr>\n" + rows + "</table></body></html>"
