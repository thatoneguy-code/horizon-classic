extends Reference
# Recursive folder copy / delete for the Files window (uses FilesActions.copy_file for each file).

const MAX_ITEMS = 3000

var acts = null   # FilesActions

func attach(a):
	acts = a

# Lists every folder and file under root. Returns {dirs:[rel], files:[rel], too_big:bool}
func scan(root: String) -> Dictionary:
	var dirs = []
	var files = []
	var stack = [""]
	var too_big = false
	while not stack.empty() and not too_big:
		var rel = stack.pop_back()
		var d = Directory.new()
		var here = root if rel == "" else root + "/" + rel
		if d.open(here) != OK:
			continue
		d.list_dir_begin(true, false)
		var n = d.get_next()
		while n != "":
			var r = n if rel == "" else rel + "/" + n
			if d.current_is_dir():
				dirs.append(r)
				stack.append(r)
			else:
				files.append(r)
			if dirs.size() + files.size() > MAX_ITEMS:
				too_big = true
				break
			n = d.get_next()
		d.list_dir_end()
	return {"dirs": dirs, "files": files, "too_big": too_big}

# Copies the folder src to dest (dest must not exist). Returns true on success; on failure removes what it made.
func copy_tree(src: String, dest: String):
	yield(acts.fe.get_tree(), "idle_frame")
	var t = scan(src)
	if t["too_big"]:
		acts.fe._show_feedback("That folder has more than %d items - too big to copy in one go." % MAX_ITEMS)
		return false
	var d = Directory.new()
	if d.make_dir(dest) != OK:
		return false
	for r in t["dirs"]:
		if d.make_dir_recursive(dest + "/" + r) != OK:
			remove_tree(dest)
			return false
	var i = 0
	for r in t["files"]:
		i += 1
		acts.fe._show_feedback("Copying folder... file %d of %d" % [i, t["files"].size()])
		var ok = yield(acts.copy_file(src + "/" + r, dest + "/" + r), "completed")
		if not ok:
			remove_tree(dest)
			return false
	return true

# Deletes a folder and everything in it. Returns OK or an error code.
func remove_tree(path: String) -> int:
	var t = scan(path)
	var d = Directory.new()
	for r in t["files"]:
		d.remove(path + "/" + r)
	var dirs = t["dirs"]
	dirs.sort()
	dirs.invert()    # deepest first
	for r in dirs:
		d.remove(path + "/" + r)
	return d.remove(path)
