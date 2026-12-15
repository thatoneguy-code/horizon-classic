extends Reference

# Stage Z.6: tells the person when an app on the headset has been updated ("<app> was updated to 1.2"), as a notice in the
# bell's list and a pop-up banner. The Library's app list is compared with the versions seen last time (user://app_versions.json).
# The first run only records them. Only apps the person installed are announced, at most 3 by name (then one summary notice).
# Switch it off in Settings > Notifications > Device > App updates.

const PATH = "user://app_versions.json"
const MAX_NAMED = 3

static func check(apps: Array, main):
	if main == null or main.get("notifications") == null or main.notifications == null:
		return
	var old = {}
	var f = File.new()
	var first = true
	if f.file_exists(PATH) and f.open(PATH, File.READ) == OK:
		var r = parse_json(f.get_as_text())
		f.close()
		if typeof(r) == TYPE_DICTIONARY:
			old = r
			first = false
	var now = {}
	var changed = []
	for a in apps:
		var pkg = str(a.get("package", ""))
		var ver = str(a.get("version", ""))
		if pkg == "" or ver == "" or a.get("own", false):
			continue
		now[pkg] = ver
		if str(a.get("role", "")) == "system":
			continue
		if old.has(pkg) and str(old[pkg]) != ver:
			changed.append([str(a.get("name", pkg)), str(old[pkg]), ver])
	if now.empty():
		return
	if f.open(PATH, File.WRITE) == OK:
		f.store_string(to_json(now))
		f.close()
	if first:
		return
	if changed.size() > MAX_NAMED:
		main.notifications.post("update", "%d apps were updated" % changed.size(), "", "tab:apps")
		return
	for c in changed:
		main.notifications.post("update", "%s was updated" % c[0], "Now version %s (was %s)" % [c[2], c[1]], "tab:apps")
