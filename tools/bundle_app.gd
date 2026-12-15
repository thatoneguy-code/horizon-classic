# Wraps an .apk into a resource the export carries: res://store_apps/<id>.res
#   godot --path <project> -s tools/bundle_app.gd -- <path/to/app.apk> <id>
# Then add "bundled": "res://store_apps/<id>.res" (plus package, sha256, version, size_mb) to the app's entry in
# res/store_catalog.json and run tools/gen_store_catalog.py.
extends SceneTree

func _initialize():
	var args = OS.get_cmdline_args()
	var i = -1
	for k in range(args.size()):
		if args[k] == "--":
			i = k
	if i < 0 or args.size() < i + 3:
		print("usage: godot --path <project> -s tools/bundle_app.gd -- <app.apk> <id>")
		quit(1)
		return
	var apk = args[i + 1]
	var id = args[i + 2]
	var f = File.new()
	if f.open(apk, File.READ) != OK:
		print("can't read ", apk)
		quit(1)
		return
	var r = load("res://scripts/BundledApp.gd").new()
	r.file_name = apk.get_file()
	r.bytes = f.get_buffer(f.get_len())
	f.close()
	var d = Directory.new()
	d.make_dir_recursive("res://store_apps")
	var out = "res://store_apps/" + id + ".res"
	var err = ResourceSaver.save(out, r)
	print("saved ", out, " err=", err, " sha256=", File.new().get_sha256(apk), " bytes=", r.bytes.size())
	quit(0 if err == OK else 1)
