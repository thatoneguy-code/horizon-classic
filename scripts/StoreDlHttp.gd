extends Reference

# Stage YX.2: GDScript download engine. Used on the PC rig and by any build without the native downloader. It behaves like
# StoreDownloader.java (same states, same status fields): downloads to "<dest>.part", resumes with Range + If-Range,
# follows redirects itself (never from https down to http), retries cut connections, checks the size, that the file is a
# complete APK, and the SHA-256, then renames. Call tick() every frame; it does a small slice of work each time.

const Verify = preload("res://scripts/StoreDlVerify.gd")
const MAX_REDIRECTS = 8
const MAX_FAILS = 4
const IDLE_MS = 20000

var id = ""
var url = ""
var dest = ""
var sha = ""
var expected = 0
var state = "connecting"
var code = ""
var message = ""
var bytes = 0
var total = 0
var speed = 0
var attempt = 1
var final_sha = ""
var cached = false
var resumed = false
var cancelled = false
var delete_on_cancel = false
var finished = false

var _h = HTTPClient.new()
var _phase = ""
var _cur = ""
var _hops = 0
var _have = 0
var _file = null
var _fails = 0
var _tries = 0
var _last_b = -1
var _wait_until = 0
var _t0 = 0
var _b0 = 0
var _active_at = 0
var _vctx = null
var _vf = null
var _voff = 0
var _vlen = 0
var _vtarget = ""
var _asked_range = false

static func plain_ok(u: String) -> bool:
	if u.begins_with("https://"):
		return true
	for p in ["http://localhost", "http://127.", "http://10.", "http://192.168."]:
		if u.begins_with(p):
			return true
	if u.begins_with("http://172."):
		var second = int(u.substr(11).split(".")[0])
		return second >= 16 and second <= 31
	return false

func start(p_id: String, p_url: String, p_dest: String, p_sha: String, p_size: int):
	id = p_id
	url = p_url
	dest = p_dest
	sha = p_sha.to_lower()
	expected = p_size
	Directory.new().make_dir_recursive(dest.get_base_dir())
	if File.new().file_exists(dest):
		_begin_verify(dest, true)
	else:
		_begin_attempt()

func status() -> Dictionary:
	return {"state": state, "bytes": bytes, "total": total, "speed": speed, "attempt": attempt, "code": code, "message": message,
		"path": dest, "sha256": final_sha, "cached": cached, "resumed": resumed}

func cancel(delete_partial: bool):
	cancelled = true
	delete_on_cancel = delete_partial

func _fail(c: String, msg: String, retry: bool):
	_h.close()
	if _file != null:
		_file.close()
		_file = null
	if cancelled:
		return
	if not retry:
		_end("failed", c, msg)
		return
	if bytes > _last_b:
		_fails = 0
	else:
		_fails += 1
	_last_b = bytes
	_tries += 1
	if _fails >= MAX_FAILS or _tries > 40:
		_end("failed", c, msg)
		return
	attempt = _fails + 1
	code = c
	message = msg
	state = "retrying"
	_phase = "wait"
	_wait_until = OS.get_ticks_msec() + int(min(1000 * (_fails + 1), 4000))

func _end(s: String, c: String, msg: String):
	state = s
	code = c
	message = msg
	finished = true
	_phase = "end"

func _part() -> String:
	return dest + ".part"

func _meta() -> String:
	return dest + ".part.json"

func _begin_attempt():
	state = "connecting"
	_have = 0
	var f = File.new()
	var etag = ""
	var lm = ""
	if f.file_exists(_part()):
		if f.open(_part(), File.READ) == OK:
			_have = int(f.get_len())
			f.close()
		var m = {}
		if f.open(_meta(), File.READ) == OK:
			var r = JSON.parse(f.get_as_text())
			f.close()
			if r.error == OK and typeof(r.result) == TYPE_DICTIONARY:
				m = r.result
		if str(m.get("url", "")) != url:
			Directory.new().remove(_part())
			_have = 0
		else:
			etag = str(m.get("etag", ""))
			lm = str(m.get("lastmod", ""))
	_asked_range = _have > 0
	_cur = url
	_hops = 0
	_etag_req = etag if etag != "" else lm
	_open(_cur)

var _etag_req = ""

func _open(u: String):
	if not plain_ok(u):
		_fail("insecure", "Refused a non-HTTPS address: " + u, false)
		return
	var ssl = u.begins_with("https://")
	var rest = u.substr(8 if ssl else 7)
	var slash = rest.find("/")
	var hostport = rest if slash < 0 else rest.substr(0, slash)
	var path = "/" if slash < 0 else rest.substr(slash)
	var host = hostport
	var port = 443 if ssl else 80
	if hostport.find(":") >= 0:
		host = hostport.split(":")[0]
		port = int(hostport.split(":")[1])
	_h.close()
	_h.read_chunk_size = 65536
	var err = _h.connect_to_host(host, port, ssl, true)
	if err != OK:
		_fail("offline", "Couldn't start the connection (error " + str(err) + ").", true)
		return
	_path = path
	_phase = "connect"
	_active_at = OS.get_ticks_msec()

var _path = "/"

func tick():
	if finished:
		return
	if cancelled and _phase != "verify":
		if _file != null:
			_file.close()
			_file = null
		_h.close()
		if delete_on_cancel:
			var d = Directory.new()
			d.remove(_part())
			d.remove(_meta())
		_end("cancelled", "cancelled", "")
		return
	match _phase:
		"wait":
			if OS.get_ticks_msec() >= _wait_until:
				_begin_attempt()
		"connect", "request", "response":
			_tick_http()
		"body":
			_tick_body()
		"verify":
			_tick_verify()

func _tick_http():
	if OS.get_ticks_msec() - _active_at > IDLE_MS:
		_fail("timeout", "The server stopped answering.", true)
		return
	_h.poll()
	var s = _h.get_status()
	if s == HTTPClient.STATUS_CANT_RESOLVE:
		_fail("offline", "Couldn't find the server. Check Wi-Fi.", true)
	elif s == HTTPClient.STATUS_CANT_CONNECT or s == HTTPClient.STATUS_CONNECTION_ERROR:
		_fail("network", "The connection failed.", true)
	elif s == HTTPClient.STATUS_SSL_HANDSHAKE_ERROR:
		_fail("tls", "The secure connection failed. The headset's date may be wrong or it may not trust this site's certificate.", false)
	elif s == HTTPClient.STATUS_CONNECTED and _phase == "connect":
		var hd = PoolStringArray(["User-Agent: OldUI-Go-Store/0.10 (Oculus Go)", "Accept-Encoding: identity", "Accept: */*"])
		if _have > 0:
			hd.append("Range: bytes=" + str(_have) + "-")
			if _etag_req != "":
				hd.append("If-Range: " + _etag_req)
		_h.request(HTTPClient.METHOD_GET, _path, hd)
		_phase = "request"
		_active_at = OS.get_ticks_msec()
	elif (s == HTTPClient.STATUS_BODY or (s == HTTPClient.STATUS_CONNECTED and _phase == "request")) and _h.has_response():
		_on_headers()

func _hdr(h: Dictionary, k: String) -> String:
	for key in h.keys():
		if str(key).to_lower() == k:
			return str(h[key])
	return ""

func _on_headers():
	var rc = _h.get_response_code()
	var h = _h.get_response_headers_as_dictionary()
	if rc in [301, 302, 303, 307, 308]:
		var loc = _hdr(h, "location")
		if loc == "":
			_fail("redirects", "The server redirected without saying where.", false)
			return
		_hops += 1
		if _hops > MAX_REDIRECTS:
			_fail("redirects", "Too many redirects.", false)
			return
		var nxt = loc
		if loc.begins_with("/"):
			nxt = _cur.substr(0, _cur.find("/", 8)) + loc
		elif not loc.begins_with("http"):
			nxt = _cur.get_base_dir() + "/" + loc
		if _cur.begins_with("https://") and not nxt.begins_with("https://"):
			_fail("insecure", "The server tried to move the download to plain http. Refused.", false)
			return
		_cur = nxt
		_open(_cur)
		return
	if rc == 416 and _have > 0:
		var cr = _hdr(h, "content-range")
		var tot = int(cr.split("/")[1]) if cr.find("/") >= 0 else -1
		_h.close()
		if tot == _have:
			total = _have
			bytes = _have
			_begin_verify(_part(), false)
			return
		Directory.new().remove(_part())
		_fail("stale", "The saved part didn't match the server. Starting again.", true)
		return
	if rc != 200 and rc != 206:
		var t = "The server answered " + str(rc) + ((" (file not found). The link may be out of date.") if rc == 404 or rc == 410 else ".")
		_fail("http_" + str(rc), t, rc >= 500 or rc == 429 or rc == 408)
		return
	var cl = _h.get_response_body_length()
	var start = 0
	if rc == 206:
		var cr2 = _hdr(h, "content-range")
		var rng = cr2.split(" ")[1]
		var s0 = int(rng.split("-")[0])
		var tt = int(rng.split("/")[1]) if rng.find("/") >= 0 else -1
		if s0 != _have:
			Directory.new().remove(_part())
			_fail("stale", "The server resumed at the wrong place. Starting again.", true)
			return
		start = _have
		total = tt if tt > 0 else (_have + cl if cl >= 0 else 0)
		resumed = true
	else:
		total = cl if cl >= 0 else 0
		_have = 0
		resumed = false
	if expected > 0 and total > 0 and total != expected:
		_fail("size_mismatch", "The server's file is " + str(total) + " bytes but the catalog expects " + str(expected) + ". The listing may be out of date.", false)
		return
	var et = _hdr(h, "etag")
	var lm = _hdr(h, "last-modified")
	var mf = File.new()
	if mf.open(_meta(), File.WRITE) == OK:
		mf.store_string(JSON.print({"url": url, "etag": "" if et.begins_with("W/") else et, "lastmod": lm, "total": total}))
		mf.close()
	_file = File.new()
	if _file.open(_part(), File.READ_WRITE if File.new().file_exists(_part()) else File.WRITE) != OK:
		_file = null
		_fail("storage", "Couldn't write to " + dest.get_base_dir() + ". Allow storage access and try again.", false)
		return
	if start == 0:
		_file.close()
		_file.open(_part(), File.WRITE)
	else:
		_file.seek(start)
	bytes = start
	state = "downloading"
	_t0 = OS.get_ticks_msec()
	_b0 = start
	_phase = "body"
	_active_at = OS.get_ticks_msec()

func _tick_body():
	var t_end = OS.get_ticks_msec() + 8
	_h.poll()
	while OS.get_ticks_msec() < t_end:
		var st = _h.get_status()
		if st != HTTPClient.STATUS_BODY:
			break
		var ch = _h.read_response_body_chunk()
		if ch.size() == 0:
			break
		_file.store_buffer(ch)
		bytes += ch.size()
		_active_at = OS.get_ticks_msec()
		_h.poll()
	var now = OS.get_ticks_msec()
	if now - _t0 > 700:
		speed = int((bytes - _b0) * 1000.0 / float(now - _t0))
		_t0 = now
		_b0 = bytes
	var s = _h.get_status()
	if s == HTTPClient.STATUS_BODY:
		if now - _active_at > IDLE_MS:
			_fail("timeout", "The server stopped answering.", true)
		return
	_file.close()
	_file = null
	if total > 0 and bytes != total:
		_fail("truncated", "The connection ended after " + str(bytes) + " of " + str(total) + " bytes.", true)
		return
	if total <= 0:
		total = bytes
	_h.close()
	_begin_verify(_part(), false)

func _begin_verify(path: String, existing: bool):
	state = "verifying"
	_vtarget = path
	_phase = "verify"
	cached = existing
	var f = File.new()
	if expected > 0 and f.open(path, File.READ) == OK:
		var ln = int(f.get_len())
		f.close()
		if ln != expected:
			_verify_fail("size_mismatch", "The file is " + str(ln) + " bytes but should be " + str(expected) + ".", existing)
			return
	var pr = Verify.apk_problem(path)
	if pr[0] != "":
		_verify_fail(pr[0], pr[1], existing)
		return
	_vf = File.new()
	_vf.open(path, File.READ)
	_vlen = int(_vf.get_len())
	_voff = 0
	_vctx = HashingContext.new()
	_vctx.start(HashingContext.HASH_SHA256)

func _verify_fail(c: String, msg: String, existing: bool):
	if _vf != null:
		_vf.close()
		_vf = null
	var d = Directory.new()
	if existing:
		d.remove(dest)
		cached = false
		_begin_attempt()
		return
	d.remove(_vtarget)
	d.remove(_meta())
	_end("failed", c, msg)

func _tick_verify():
	if _vf == null:
		return
	var n = int(min(2097152, _vlen - _voff))
	if n > 0:
		_vctx.update(_vf.get_buffer(n))
		_voff += n
	bytes = _voff
	total = _vlen
	if _voff < _vlen:
		return
	_vf.close()
	_vf = null
	final_sha = _vctx.finish().hex_encode()
	var existing = cached
	if sha != "" and final_sha != sha:
		_verify_fail("bad_hash", "The file doesn't match its checksum (got " + final_sha.substr(0, 12) + "..., expected " + sha.substr(0, 12) + "...).", existing)
		return
	if existing:
		_end("done", "", "")
		return
	var d = Directory.new()
	if d.file_exists(dest):
		d.remove(dest)
	if d.rename(_part(), dest) != OK:
		_end("failed", "storage", "Couldn't save the finished file.")
		return
	d.remove(_meta())
	_end("done", "", "")
