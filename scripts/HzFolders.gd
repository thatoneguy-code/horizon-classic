extends Reference
# Horizon OS 2.10 beta: the order of the app grid, the folders and the hidden apps (saved in user://hz_layout.json).
# order holds keys: "a:<package>" for an app and "f:<id>" for a folder. An app that lives in a folder is not in order.

const PATH = "user://hz_layout.json"

var folders = {}      # id (String) -> {"name": String, "apps": [package, ...]}
var order = []
var hidden = []
var next_id = 1

func _init():
	var f = File.new()
	if f.file_exists(PATH) and f.open(PATH, File.READ) == OK:
		var d = parse_json(f.get_as_text())
		f.close()
		if typeof(d) == TYPE_DICTIONARY:
			folders = d.get("folders", {})
			order = d.get("order", [])
			hidden = d.get("hidden", [])
			next_id = int(d.get("next_id", 1))

func save():
	var f = File.new()
	if f.open(PATH, File.WRITE) == OK:
		f.store_string(to_json({"folders": folders, "order": order, "hidden": hidden, "next_id": next_id}))
		f.close()

# make order match the installed apps: forget removed ones, add new ones at the end (in the list's own order)
func sync(pkgs: Array):
	var have = {}
	for p in pkgs:
		have[p] = true
	for fid in folders.keys():
		var keep = []
		for p in folders[fid]["apps"]:
			if have.has(p):
				keep.append(p)
		folders[fid]["apps"] = keep
		if keep.empty():
			folders.erase(fid)
	var clean = []
	var seen = {}
	for k in order:
		var ks = str(k)
		if ks.begins_with("a:"):
			var p = ks.substr(2)
			if have.has(p) and in_folder(p) == "" and not seen.has(ks):
				clean.append(ks)
				seen[ks] = true
		elif ks.begins_with("f:") and folders.has(ks.substr(2)) and not seen.has(ks):
			clean.append(ks)
			seen[ks] = true
	for p in pkgs:
		var k2 = "a:" + p
		if not seen.has(k2) and in_folder(p) == "":
			clean.append(k2)
			seen[k2] = true
	for fid in folders:
		if not seen.has("f:" + fid):
			clean.append("f:" + fid)
	order = clean

func in_folder(pkg: String) -> String:
	for fid in folders:
		if pkg in folders[fid]["apps"]:
			return fid
	return ""

func is_hidden(pkg: String) -> bool:
	return pkg in hidden

func set_hidden(pkg: String, on: bool):
	if on and not (pkg in hidden):
		hidden.append(pkg)
	elif not on:
		hidden.erase(pkg)
	save()

# drop app a onto app b: a new folder takes b's place with both inside
func make_folder(a: String, b: String) -> String:
	var fid = str(next_id)
	var at = order.find("a:" + b)
	next_id += 1
	order.erase("a:" + a)
	order.erase("a:" + b)
	folders[fid] = {"name": "Folder " + fid, "apps": [b, a]}
	order.insert(clamp(at, 0, order.size()), "f:" + fid)
	save()
	return fid

func add_to(fid: String, pkg: String):
	if not folders.has(fid) or pkg in folders[fid]["apps"]:
		return
	var old = in_folder(pkg)
	if old != "":
		folders[old]["apps"].erase(pkg)
		_drop_if_empty(old)
	order.erase("a:" + pkg)
	folders[fid]["apps"].append(pkg)
	save()

func remove_from(fid: String, pkg: String):
	if not folders.has(fid):
		return
	folders[fid]["apps"].erase(pkg)
	var at = order.find("f:" + fid)
	_drop_if_empty(fid)
	order.insert(order.size() if at < 0 else clamp(at + 1, 0, order.size()), "a:" + pkg)
	save()

func _drop_if_empty(fid: String):
	if folders.has(fid) and folders[fid]["apps"].empty():
		folders.erase(fid)
		order.erase("f:" + fid)

# put key where the item `before` is (or at the end when before is "")
func move(key: String, before: String):
	if key == before:
		return
	order.erase(key)
	var at = order.find(before) if before != "" else -1
	order.insert(order.size() if at < 0 else at, key)
	save()

func new_folder_with(pkg: String) -> String:
	var fid = str(next_id)
	next_id += 1
	var old = in_folder(pkg)
	if old != "":
		folders[old]["apps"].erase(pkg)
		_drop_if_empty(old)
	var at = order.find("a:" + pkg)
	order.erase("a:" + pkg)
	folders[fid] = {"name": "Folder " + fid, "apps": [pkg]}
	order.insert(order.size() if at < 0 else at, "f:" + fid)
	save()
	return fid
