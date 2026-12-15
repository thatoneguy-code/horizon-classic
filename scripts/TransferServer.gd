extends Node

# Stage Z.4: Wi-Fi file transfer. A very small web server inside Horizon Classic, off until you switch it on in
# Settings > System > Wi-Fi Transfer. Open the address shown there from a computer on the same Wi-Fi, type the PIN, then send or
# fetch files. SAFETY RULES (all in this file): only devices on your own network may connect (private / loopback addresses),
# every request except the page itself needs the PIN, 6 wrong PINs lock everybody out for a minute (and 30 stop the server),
# files can only go into two folders (the Store folder and a Transfer folder) under a cleaned-up name, existing files are never
# overwritten, nothing is installed or opened, and it switches itself off after 15 minutes without a request or when the app
# is paused. The connection is plain http: it is not encrypted.

const WebS = preload("res://scripts/TransferWeb.gd")
const PORTS = [8080, 8081, 8082, 8090]
const IDLE_S = 900
const MAX_UPLOAD = 800 * 1048576
const CHUNK = 65536
const BUDGET_MS = 6

var main = null
var running = false
var port = 0
var pin = ""
var last_event = ""
var dirs = {}
var _srv = null
var _cl = []
var _last_use = 0
var _fails = 0
var _lock_until = 0
var _total_fails = 0

func setup(m):
	main = m
	name = "TransferServer"
	var android = OS.get_name() == "Android"
	dirs = {"store": "/sdcard/OldUI-Go/store" if android else "user://store", "transfer": "/sdcard/OldUI-Go/transfer" if android else "user://transfer"}
	set_process(false)

func start() -> bool:
	if running:
		return true
	randomize()
	for d in dirs.values():
		Directory.new().make_dir_recursive(d)
	_srv = TCP_Server.new()
	port = 0
	for p in PORTS:
		if _srv.listen(p) == OK:
			port = p
			break
	if port == 0:
		_srv = null
		return false
	new_pin()
	running = true
	_fails = 0
	_total_fails = 0
	_lock_until = 0
	_last_use = OS.get_unix_time()
	last_event = "Switched on"
	set_process(true)
	return true

func stop(why: String = ""):
	for c in _cl:
		_close(c)
	_cl.clear()
	if _srv != null:
		_srv.stop()
	_srv = null
	running = false
	set_process(false)
	if why != "":
		last_event = why
		if main != null:
			main.notify("system", "Wi-Fi Transfer switched off", why, "")

func new_pin():
	pin = "%06d" % (randi() % 1000000)

func addresses() -> Array:
	var out = []
	for a in IP.get_local_addresses():
		var s = str(a)
		if s.find(":") < 0 and _private(s) and not s.begins_with("127.") and not s.begins_with("169.254."):
			out.append("http://" + s + ":" + str(port))
	return out

static func _private(ip: String) -> bool:
	if ip.begins_with("::ffff:"):
		ip = ip.substr(7)
	if ip == "::1" or ip.begins_with("127.") or ip.begins_with("10.") or ip.begins_with("192.168.") or ip.begins_with("169.254."):
		return true
	if ip.begins_with("172."):
		var p = ip.split(".")
		return p.size() > 1 and int(p[1]) >= 16 and int(p[1]) <= 31
	return false

func _notification(what):
	if what == MainLoop.NOTIFICATION_APP_PAUSED and running:
		stop("It stopped because Horizon Classic went to the background.")

func _process(_d):
	if not running:
		return
	var now = OS.get_unix_time()
	if now - _last_use > IDLE_S:
		stop("It stopped after 15 minutes without use.")
		return
	while _srv != null and _srv.is_connection_available():
		var p = _srv.take_connection()
		if p == null:
			break
		if not _private(p.get_connected_host()):
			p.disconnect_from_host()
			continue
		if _cl.size() >= 6:
			p.disconnect_from_host()
			continue
		_cl.append({"p": p, "buf": PoolByteArray(), "st": "head", "t": OS.get_ticks_msec(), "out": PoolByteArray(), "file": null, "left": 0})
	var t0 = OS.get_ticks_msec()
	for c in _cl.duplicate():
		_step(c)
		if OS.get_ticks_msec() - t0 > BUDGET_MS * 3:
			break
	var keep = []
	for c in _cl:
		if c["st"] == "done" or OS.get_ticks_msec() - int(c["t"]) > 30000:
			_close(c)
		else:
			keep.append(c)
	_cl = keep

func _close(c):
	if c["file"] != null:
		c["file"].close()
		c["file"] = null
	if c.has("tmp") and c["tmp"] != "":
		Directory.new().remove(c["tmp"])
		c["tmp"] = ""
	c["p"].disconnect_from_host()
	c["st"] = "done"

func _step(c):
	var p = c["p"]
	if p.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		c["st"] = "done"
		return
	if c["out"].size() > 0 or c["st"] == "send_file":
		_flush(c)
		return
	var avail = p.get_available_bytes()
	if avail <= 0:
		return
	c["t"] = OS.get_ticks_msec()
	var r = p.get_partial_data(min(avail, CHUNK))
	if r[0] != OK:
		c["st"] = "done"
		return
	if c["st"] == "head":
		var nb = c["buf"]       # pool arrays are copied out of a Dictionary: take it, add, put it back
		nb.append_array(r[1])
		c["buf"] = nb
		if c["buf"].size() > 16384 and c["buf"].get_string_from_ascii().find("\r\n\r\n") < 0:
			_reply(c, 431, "text/plain", "Header too large")
			return
		var text = c["buf"].get_string_from_ascii()
		var e = text.find("\r\n\r\n")
		if e >= 0:
			_head_done(c, text.substr(0, e), c["buf"].subarray(e + 4, c["buf"].size() - 1) if c["buf"].size() > e + 4 else PoolByteArray())
	elif c["st"] == "body":
		_body(c, r[1])

func _head_done(c, head: String, rest: PoolByteArray):
	var lines = head.split("\r\n")
	var rl = str(lines[0]).split(" ")
	if rl.size() < 2:
		_reply(c, 400, "text/plain", "Bad request")
		return
	var h = {}
	for i in range(1, lines.size()):
		var k = str(lines[i]).find(":")
		if k > 0:
			h[str(lines[i]).substr(0, k).to_lower()] = str(lines[i]).substr(k + 1).strip_edges()
	var target = str(rl[1])
	var qs = {}
	var path = target
	var qi = target.find("?")
	if qi >= 0:
		path = target.substr(0, qi)
		for kv in target.substr(qi + 1).split("&"):
			var eq = str(kv).find("=")
			if eq > 0:
				qs[str(kv).substr(0, eq)] = str(kv).substr(eq + 1).http_unescape()
	c["method"] = str(rl[0])
	c["path"] = path
	c["q"] = qs
	c["h"] = h
	_last_use = OS.get_unix_time()
	if path == "/" and c["method"] == "GET":
		_reply(c, 200, "text/html; charset=utf-8", WebS.PAGE)
		return
	if not path.begins_with("/api/"):
		_reply(c, 404, "text/plain", "Not found")
		return
	var now = OS.get_unix_time()
	if now < _lock_until:
		_reply(c, 429, "text/plain", "Too many wrong PINs")
		return
	var given = str(h.get("x-pin", qs.get("pin", "")))
	if given != pin:
		_fails += 1
		_total_fails += 1
		if _fails >= 6:
			_fails = 0
			_lock_until = now + 60
		if _total_fails >= 30:
			_reply(c, 403, "text/plain", "Locked")
			stop("It stopped after too many wrong PINs.")
			return
		_reply(c, 401, "text/plain", "Wrong PIN")
		return
	_fails = 0
	var d = str(qs.get("dir", ""))
	if not dirs.has(d):
		_reply(c, 400, "text/plain", "Unknown folder")
		return
	c["dir"] = dirs[d]
	match path:
		"/api/list":
			_list(c)
		"/api/get":
			_serve_get(c, clean_name(str(qs.get("name", ""))))
		"/api/del":
			_del(c, clean_name(str(qs.get("name", ""))))
		"/api/put":
			_put(c, clean_name(str(qs.get("name", ""))), rest)
		_:
			_reply(c, 404, "text/plain", "Not found")

# a file name that can only ever be a plain name inside the chosen folder
static func clean_name(n: String) -> String:
	n = n.replace("\\", "/").get_file()
	var o = ""
	for i in range(n.length()):
		var ch = n.substr(i, 1)
		if ch.to_lower() != ch.to_upper() or (ch >= "0" and ch <= "9") or ch in [" ", ".", "_", "-", "(", ")"]:
			o += ch
		else:
			o += "_"
	o = o.strip_edges()
	while o.begins_with("."):
		o = o.substr(1)
	if o.length() > 120:
		o = o.substr(o.length() - 120)
	return o

func _list(c):
	var out = []
	var dir = Directory.new()
	if dir.open(c["dir"]) == OK:
		dir.list_dir_begin(true, true)
		var f = dir.get_next()
		while f != "":
			if not dir.current_is_dir() and not f.ends_with(".part"):
				var fh = File.new()
				var sz = 0
				if fh.open(c["dir"] + "/" + f, File.READ) == OK:
					sz = fh.get_len()
					fh.close()
				out.append({"name": f, "size": sz})
			f = dir.get_next()
	_reply(c, 200, "application/json", JSON.print(out))

func _serve_get(c, name: String):
	var path = c["dir"] + "/" + name
	var f = File.new()
	if name == "" or f.open(path, File.READ) != OK:
		_reply(c, 404, "text/plain", "No such file")
		return
	c["file"] = f
	c["left"] = f.get_len()
	_send_head(c, 200, "application/octet-stream", int(c["left"]), "Content-Disposition: attachment; filename=\"" + name.replace("\"", "_") + "\"\r\n")
	c["st"] = "send_file"
	last_event = "Sent " + name

func _del(c, name: String):
	var path = c["dir"] + "/" + name
	if name != "" and File.new().file_exists(path) and Directory.new().remove(path) == OK:
		last_event = "Deleted " + name
		_reply(c, 200, "text/plain", "ok")
	else:
		_reply(c, 404, "text/plain", "No such file")

func _put(c, name: String, rest: PoolByteArray):
	var clen = int(str(c["h"].get("content-length", "-1")))
	if name == "" or clen < 0:
		_reply(c, 400, "text/plain", "A file name and a length are needed")
		return
	if clen > MAX_UPLOAD:
		_reply(c, 413, "text/plain", "Too big (limit 800 MB)")
		return
	var free_name = name
	var n = 1
	var dir = Directory.new()
	while dir.file_exists(c["dir"] + "/" + free_name):
		var base = name.get_basename()
		var ext = name.get_extension()
		free_name = base + "-" + str(n) + ("." + ext if ext != "" else "")
		n += 1
	c["final"] = c["dir"] + "/" + free_name
	c["tmp"] = c["final"] + ".part"
	c["name"] = free_name
	var f = File.new()
	if f.open(c["tmp"], File.WRITE) != OK:
		c["tmp"] = ""
		_reply(c, 500, "text/plain", "Can't write there")
		return
	c["file"] = f
	c["left"] = clen
	c["got"] = 0
	c["st"] = "body"
	if clen == 0 or rest.size() > 0:
		_body(c, rest)

func _body(c, data: PoolByteArray):
	var take = min(int(c["left"]), data.size())
	if take > 0:
		c["file"].store_buffer(data.subarray(0, take - 1) if take < data.size() else data)
		c["left"] = int(c["left"]) - take
		c["got"] = int(c["got"]) + take
	if int(c["left"]) <= 0:
		c["file"].close()
		c["file"] = null
		var d = Directory.new()
		if d.rename(c["tmp"], c["final"]) == OK:
			c["tmp"] = ""
			last_event = "Received " + str(c["name"]) + " (" + str(stepify(float(c["got"]) / 1048576.0, 0.1)) + " MB)"
			if main != null:
				main.notify("system", "Wi-Fi Transfer: file received", str(c["name"]), "tab:files")
			_reply(c, 200, "text/plain", "ok")
		else:
			_reply(c, 500, "text/plain", "Couldn't save the file")

func _add_out(c, data: PoolByteArray):
	var o = c["out"]
	o.append_array(data)
	c["out"] = o

func _send_head(c, code: int, ctype: String, length: int, extra: String = ""):
	var msg = {200: "OK", 400: "Bad Request", 401: "Unauthorized", 403: "Forbidden", 404: "Not Found", 413: "Payload Too Large", 429: "Too Many Requests", 431: "Header Too Large", 500: "Server Error"}
	var s = "HTTP/1.1 " + str(code) + " " + str(msg.get(code, "OK")) + "\r\nContent-Type: " + ctype + "\r\nContent-Length: " + str(length) + "\r\nCache-Control: no-store\r\nX-Content-Type-Options: nosniff\r\nConnection: close\r\n" + extra + "\r\n"
	_add_out(c, s.to_utf8())

func _reply(c, code: int, ctype: String, body: String):
	var b = body.to_utf8()
	_send_head(c, code, ctype, b.size())
	_add_out(c, b)
	if c["file"] != null:
		c["file"].close()
		c["file"] = null
	c["st"] = "send"

func _flush(c):
	var p = c["p"]
	if c["out"].size() > 0:
		var r = p.put_partial_data(c["out"])
		if r[0] != OK:
			c["st"] = "done"
			return
		var sent = int(r[1])
		c["out"] = c["out"].subarray(sent, c["out"].size() - 1) if sent < c["out"].size() else PoolByteArray()
		c["t"] = OS.get_ticks_msec()
		return
	if c["st"] == "send_file":
		var f = c["file"]
		var n = min(CHUNK, int(c["left"]))
		if n <= 0 or f == null:
			c["st"] = "done"
			return
		c["out"] = f.get_buffer(n)
		c["left"] = int(c["left"]) - n
		return
	c["st"] = "done"
