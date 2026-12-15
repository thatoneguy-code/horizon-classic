extends SceneTree

# Converts an editor-imported 3D model (.glb/.gltf in your project) into ONE packed .scn file
# that OldUI-Go can load at runtime from the headset (no APK rebuild, no .import folder needed).
#
# Godot 3.2.2 cannot read .glb files at runtime, only in the editor, so this runs on your PC:
#
#   1. Copy the .glb into the project (e.g. res://environments_src/studio.glb)
#   2. Open the project in the Godot 3.2.2 editor once so it imports the file (then close it)
#   3. Run:  godot --path <project folder> -s tools/convert_environment.gd -- res://environments_src/studio.glb studio
#        (the 2nd value is the environment id, e.g. desert-terrace, studio, cyber-city ...)
#   4. The result is written to  <user data>/environments/<id>.scn  and its path is printed.
#      Copy it to the headset:  /sdcard/OldUI-Go/environments/<id>.scn
#
# Textures are bundled into the .scn. Check the printed size; very big files (>120 MB) are slow on the Go.

func _init():
	var rest = []
	var seen = false
	for a in OS.get_cmdline_args():
		if seen:
			rest.append(str(a))
		elif str(a) == "--":
			seen = true
	if rest.size() < 2:
		print("usage: godot --path <project> -s tools/convert_environment.gd -- <res://model.glb> <environment-id>")
		quit(1)
		return
	var src = str(rest[0])
	var id = str(rest[1]).get_file().get_basename()
	var res = load(src)
	if res == null or not (res is PackedScene):
		print("ERROR: could not load ", src, " as a scene. Open the project in the editor once so it gets imported.")
		quit(2)
		return
	var dir = Directory.new()
	dir.make_dir_recursive("user://environments")
	var out = "user://environments/" + id + ".scn"
	var flags = ResourceSaver.FLAG_BUNDLE_RESOURCES | ResourceSaver.FLAG_COMPRESS
	var err = ResourceSaver.save(out, res, flags)
	if err != OK:
		print("ERROR: save failed (", err, ")")
		quit(3)
		return
	var f = File.new()
	f.open(out, File.READ)
	var mb = f.get_len() / 1048576.0
	f.close()
	print("OK: wrote ", ProjectSettings.globalize_path(out), "  (", stepify(mb, 0.1), " MB)")
	quit(0)
