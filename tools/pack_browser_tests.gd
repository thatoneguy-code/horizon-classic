# Wraps browser_tests/src/** into res://browser_tests/pack.res (re-run after changing any test file).
#   godot --path <project> -s tools/pack_browser_tests.gd
extends SceneTree

func _initialize():
	var pack = load("res://scripts/TestPack.gd").new()
	_add(pack, "res://browser_tests/src/", "")
	pack.built = str(OS.get_unix_time())
	var err = ResourceSaver.save("res://browser_tests/pack.res", pack)
	var total = 0
	for k in pack.files:
		total += pack.files[k].size()
	print("packed ", pack.files.size(), " files, ", total, " bytes, err=", err)
	quit(0 if err == OK else 1)

func _add(pack, dir, prefix):
	var d = Directory.new()
	if d.open(dir) != OK:
		return
	d.list_dir_begin(true, true)
	var n = d.get_next()
	while n != "":
		if d.current_is_dir():
			_add(pack, dir + n + "/", prefix + n + "/")
		else:
			var f = File.new()
			if f.open(dir + n, File.READ) == OK:
				pack.files[prefix + n] = f.get_buffer(f.get_len())
				f.close()
		n = d.get_next()
	d.list_dir_end()
