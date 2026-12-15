# PC-only helper: runs the browser test server alone so a desktop browser can load the suite.
#   SRV_SECONDS=120 xvfb-run -a godot --path . -s tools/browser_server_run.gd
extends SceneTree

var srv = null
var t = 0.0
var limit = 120.0

func _initialize():
	srv = load("res://scripts/BrowserTestServer.gd").new()
	if OS.get_environment("SRV_SECONDS") != "":
		limit = float(OS.get_environment("SRV_SECONDS"))
	print("SERVER start=", srv.start(), " url=", srv.base_url(), " files_in_pack=", srv.files.size())

func _idle(delta):
	srv.poll()
	t += delta
	if t > limit:
		print("SERVER served=", srv.served)
		srv.stop()
		quit()
	return false
