extends SceneTree

# Stage YX.2: tests the GDScript download engine against a local fault-injecting server (tools/dl_test_server.py).
# usage: godot --path . -s res://tools/dl_test_gd.gd -- http://127.0.0.1:PORT /dir/with/good.sha /tmp/outdir
const Eng = preload("res://scripts/StoreDlHttp.gd")
var base = ""
var out = ""
var gsha = ""
var gsize = 0
var passed = 0
var failed = 0

func _initialize():
	var a = OS.get_cmdline_args()
	base = a[a.size() - 3]
	var ref = a[a.size() - 2]
	out = a[a.size() - 1]
	var f = File.new()
	f.open(ref + "/good.sha", File.READ)
	gsha = f.get_as_text().strip_edges()
	f.close()
	f.open(ref + "/good.size", File.READ)
	gsize = int(f.get_as_text().strip_edges())
	f.close()
	Directory.new().make_dir_recursive(out)
	_all()

func chk(what: String, ok: bool):
	print(("PASS " if ok else "FAIL ") + what)
	if ok:
		passed += 1
	else:
		failed += 1

func run(name: String, path: String, sha: String, size: int, cancel_after_ms: int = -1, delete_part: bool = false):
	var e = Eng.new()
	e.start(name, base + path, out + "/" + name + ".apk", sha, size)
	var t0 = OS.get_ticks_msec()
	var seen = []
	while not e.finished and OS.get_ticks_msec() - t0 < 60000:
		e.tick()
		if e.state != "" and not (e.state in seen):
			seen.append(e.state)
		if cancel_after_ms >= 0 and OS.get_ticks_msec() - t0 > cancel_after_ms and not e.cancelled:
			e.cancel(delete_part)
		yield(self, "idle_frame")
	print("   [" + name + "] " + str(seen) + " -> " + JSON.print(e.status()).replace(out, "").substr(0, 230))
	return e

func fexists(n: String) -> bool:
	return File.new().file_exists(out + "/" + n + ".apk")

func _all():
	var e = yield(run("g_good", "/good.apk", gsha, gsize), "completed")
	chk("plain download with sha+size passes", e.state == "done" and e.final_sha == gsha and fexists("g_good") and not File.new().file_exists(out + "/g_good.apk.part"))
	e = yield(run("g_good", "/good.apk", gsha, gsize), "completed")
	chk("second request reuses the verified file", e.state == "done" and e.cached)
	e = yield(run("g_nosha", "/good.apk", "", 0), "completed")
	chk("no sha, no size: structure check passes, sha reported", e.state == "done" and e.final_sha == gsha)
	e = yield(run("g_redirect", "/redirect", gsha, gsize), "completed")
	chk("302 redirect followed", e.state == "done")
	e = yield(run("g_dropone", "/drop-once.apk", gsha, gsize), "completed")
	chk("cut at 40%: resumed with Range, complete", e.state == "done" and e.resumed and e.final_sha == gsha)
	e = yield(run("g_dropall", "/drop-always.apk", gsha, gsize), "completed")
	chk("every connection cut at 1.5 MB: several resumes still finish", e.state == "done" and e.final_sha == gsha)
	e = yield(run("g_ignore", "/ignore-range.apk", gsha, gsize), "completed")
	chk("server ignores Range (200): restarted cleanly", e.state == "done" and e.final_sha == gsha)
	e = yield(run("g_503", "/503-twice", gsha, gsize), "completed")
	chk("503 twice then ok: retried", e.state == "done")
	e = yield(run("g_404", "/404", gsha, gsize), "completed")
	chk("404 -> http_404, no file", e.state == "failed" and e.code == "http_404" and not fexists("g_404"))
	e = yield(run("g_garb", "/garbage.bin", "", 0), "completed")
	chk("HTML page refused (not a zip), nothing under the final name", e.state == "failed" and e.code == "not_zip" and not fexists("g_garb"))
	e = yield(run("g_noman", "/nomanifest.apk", "", 0), "completed")
	chk("zip without AndroidManifest.xml refused", e.state == "failed" and e.code == "not_apk")
	e = yield(run("g_corrupt", "/corrupt.apk", gsha, gsize), "completed")
	chk("one flipped byte caught by SHA-256", e.state == "failed" and e.code == "bad_hash" and not fexists("g_corrupt"))
	e = yield(run("g_size", "/good.apk", gsha, gsize + 5), "completed")
	chk("catalog size differs from the server's: refused", e.state == "failed" and e.code == "size_mismatch")
	e = yield(run("g_loop", "/loop", "", 0), "completed")
	chk("redirect loop stops", e.state == "failed" and e.code == "redirects")
	e = yield(run("g_insec", "/to-insecure", "", 0), "completed")
	chk("redirect to plain-http internet address refused", e.state == "failed" and e.code == "insecure")
	e = yield(run("g_stuck", "/stuck.apk", gsha, gsize), "completed")
	chk("no progress on retries: gives up", e.state == "failed")
	e = yield(run("g_cancel", "/slow.apk", gsha, gsize, 700, false), "completed")
	chk("cancel keeps the .part, no final file", e.state == "cancelled" and File.new().file_exists(out + "/g_cancel.apk.part") and not fexists("g_cancel"))
	e = yield(run("g_cancel", "/slow.apk", gsha, gsize), "completed")
	chk("resume after cancel finishes", e.state == "done" and e.resumed and e.final_sha == gsha)
	e = yield(run("g_cancel2", "/slow.apk", gsha, gsize, 600, true), "completed")
	chk("cancel with delete removes the part", e.state == "cancelled" and not File.new().file_exists(out + "/g_cancel2.apk.part"))
	var f = File.new()
	f.open(out + "/g_bad.apk", File.WRITE)
	f.store_buffer(PoolByteArray([1, 2, 3]))
	f.close()
	e = yield(run("g_bad", "/good.apk", gsha, gsize), "completed")
	chk("a damaged file at the final name is not trusted; re-downloaded", e.state == "done" and not e.cached)
	print("RESULT pass=" + str(passed) + " fail=" + str(failed))
	quit()
