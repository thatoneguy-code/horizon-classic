extends Reference

# A tiny web server for the Browser test suite (Settings > Browser > Run browser tests). It listens on 127.0.0.1 ONLY
# (nothing outside the headset can reach it), serves the test pages and media, and has a few endpoints the tests need:
# /api/echo, /api/cookie, /redirect/N, /status/CODE and /download/sample.bin. It runs only while the test suite is open.
# The files come from res://browser_tests/pack.res on the headset (an exported resource) or, on a PC, straight from
# res://browser_tests/src. Used by BrowserTests.gd; PC-tested with a real Chrome (see the YZ.4 notes).

const PORTS = [18765, 18766, 18767, 18768]
const SRC = "res://browser_tests/src/"
const PACK = "res://browser_tests/pack.res"
const MIME = {"html": "text/html; charset=utf-8", "js": "text/javascript; charset=utf-8", "css": "text/css", "json": "application/json", "mp4": "video/mp4", "webm": "video/webm", "wav": "audio/wav", "mp3": "audio/mpeg", "ogg": "audio/ogg", "png": "image/png", "txt": "text/plain"}

var server = TCP_Server.new()
var clients = []
var port = 0
var files = {}
var served = 0
var last_error = ""

func start() -> bool:
	if port != 0:
		return true
	_load_files()
	for p in PORTS:
		if server.listen(p, "127.0.0.1") == OK:
			port = p
			return true
	last_error = "No free local port (tried " + str(PORTS) + ")"
	return false

func stop():
	for c in clients:
		c["peer"].disconnect_from_host()
	clients.clear()
	server.stop()
	port = 0

func base_url() -> String:
	return "http://127.0.0.1:" + str(port) + "/"

func _load_files():
	files = {}
	if ResourceLoader.exists(PACK):
		var r = load(PACK)
		if r != null and "files" in r:
			files = r.files

func _file(path: String):
	var rel = path.trim_prefix("/")
	if rel.find("..") >= 0 or rel == "":
		return null
	if files.has(rel):
		return files[rel]
	var f = File.new()
	if f.open(SRC + rel, File.READ) == OK:
		var b = f.get_buffer(f.get_len())
		f.close()
		return b
	return null

func poll():
	if port == 0:
		return
	while server.is_connection_available():
		clients.append({"peer": server.take_connection(), "buf": PoolByteArray(), "t0": OS.get_ticks_msec()})
	for c in clients.duplicate():
		var peer = c["peer"]
		if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			clients.erase(c)
			continue
		var n = peer.get_available_bytes()
		if n > 0:
			var r = peer.get_partial_data(n)
			if r[0] == OK:
				var b = c["buf"]          # a PoolByteArray is copied when read from a Dictionary: write it back
				b.append_array(r[1])
				c["buf"] = b
		if OS.get_ticks_msec() - int(c["t0"]) > 20000:
			peer.disconnect_from_host()
			clients.erase(c)
			continue
		if _complete(c["buf"]):
			_handle(peer, c["buf"])
			peer.disconnect_from_host()
			clients.erase(c)

func _complete(buf: PoolByteArray) -> bool:
	var s = buf.get_string_from_ascii()
	var e = s.find("\r\n\r\n")
	if e < 0:
		return false
	var cl = 0
	for line in s.substr(0, e).split("\r\n"):
		if line.to_lower().begins_with("content-length:"):
			cl = int(line.substr(15).strip_edges())
	return buf.size() >= e + 4 + cl

func _handle(peer, buf: PoolByteArray):
	served += 1
	var s = buf.get_string_from_ascii()
	var e = s.find("\r\n\r\n")
	var lines = s.substr(0, e).split("\r\n")
	var parts = str(lines[0]).split(" ")
	var method = parts[0] if parts.size() > 0 else "GET"
	var target = parts[1] if parts.size() > 1 else "/"
	var hdr = {}
	for i in range(1, lines.size()):
		var k = lines[i].find(":")
		if k > 0:
			hdr[lines[i].substr(0, k).to_lower()] = lines[i].substr(k + 1).strip_edges()
	var body = buf.subarray(e + 4, buf.size() - 1).get_string_from_utf8() if buf.size() > e + 4 else ""
	var path = target
	var query = ""
	if target.find("?") >= 0:
		path = target.substr(0, target.find("?"))
		query = target.substr(target.find("?") + 1)
	_route(peer, method, path, query, hdr, body)

func _route(peer, method, path, query, hdr, body):
	if path == "/api/echo":
		_send(peer, 200, {"Content-Type": "application/json", "Cache-Control": "no-store"}, to_json({"method": method, "path": path, "query": query, "body": body, "ua": hdr.get("user-agent", "")}).to_utf8())
	elif path == "/api/cookie":
		_send(peer, 200, {"Content-Type": "application/json", "Set-Cookie": "oldui_srv=1; Path=/", "Cache-Control": "no-store"}, to_json({"cookie": hdr.get("cookie", "")}).to_utf8())
	elif path.begins_with("/redirect/"):
		var n = int(path.substr(10))
		_send(peer, 302, {"Location": ("/redirect/" + str(n - 1)) if n > 0 else "/api/echo?redirected=1", "Cache-Control": "no-store"}, PoolByteArray())
	elif path.begins_with("/status/"):
		_send(peer, int(path.substr(8)), {"Content-Type": "text/plain"}, ("status " + path.substr(8)).to_utf8())
	elif path == "/download/sample.bin":
		var b = PoolByteArray()
		b.resize(1048576)
		for i in range(0, b.size(), 4096):
			b[i] = (i / 4096) % 256
		_send(peer, 200, {"Content-Type": "application/octet-stream", "Content-Disposition": "attachment; filename=\"oldui-sample.bin\""}, b)
	else:
		_static(peer, path if path != "/" else "/index.html", hdr)

func _static(peer, path, hdr):
	var b = _file(path)
	if b == null:
		_send(peer, 404, {"Content-Type": "text/plain"}, "Not found".to_utf8())
		return
	var ext = path.get_extension().to_lower()
	var h = {"Content-Type": MIME.get(ext, "application/octet-stream"), "Accept-Ranges": "bytes", "Cache-Control": "no-store"}
	var rg = str(hdr.get("range", ""))
	if rg.begins_with("bytes="):
		var se = rg.substr(6).split("-")
		var a = int(se[0])
		var z = int(se[1]) if se.size() > 1 and str(se[1]) != "" else b.size() - 1
		z = min(z, b.size() - 1)
		if a > z or a >= b.size():
			_send(peer, 416, {"Content-Range": "bytes */" + str(b.size())}, PoolByteArray())
			return
		h["Content-Range"] = "bytes " + str(a) + "-" + str(z) + "/" + str(b.size())
		_send(peer, 206, h, b.subarray(a, z))
		return
	_send(peer, 200, h, b)

func _send(peer, code, headers, body: PoolByteArray):
	var names = {200: "OK", 206: "Partial Content", 302: "Found", 404: "Not Found", 416: "Range Not Satisfiable"}
	var out = "HTTP/1.1 " + str(code) + " " + str(names.get(code, "Status")) + "\r\n"
	for k in headers:
		out += str(k) + ": " + str(headers[k]) + "\r\n"
	out += "Content-Length: " + str(body.size()) + "\r\nConnection: close\r\n\r\n"
	peer.put_data(out.to_utf8())
	if body.size() > 0:
		peer.put_data(body)
