extends Reference

# Stage YX.2: what the Store has done on this headset, kept in user://store_ledger.cfg (one section per catalog id):
# which version was downloaded, its SHA-256 and size, when, where the file is, and when Android's installer was last
# handed it. It is a log for the Store's own display ("Downloaded", "Installed by the Store"); whether an app is really
# installed is always asked of Android (installed_by_package), never taken from this file.

const PATH = "user://store_ledger.cfg"

func _cfg() -> ConfigFile:
	var c = ConfigFile.new()
	c.load(PATH)
	return c

func get_entry(id: String) -> Dictionary:
	var c = _cfg()
	var d = {}
	if c.has_section(id):
		for k in c.get_section_keys(id):
			d[k] = c.get_value(id, k)
	return d

func set_values(id: String, d: Dictionary):
	var c = _cfg()
	for k in d.keys():
		c.set_value(id, k, d[k])
	c.save(PATH)

func record_download(a: Dictionary, st: Dictionary):
	set_values(str(a["id"]), {"version": str(a.get("version", "")), "sha256": str(st.get("sha256", "")), "size": int(st.get("total", 0)),
		"path": str(st.get("path", "")), "downloaded": OS.get_unix_time(), "source": str(a.get("apk_url", ""))})

func record_install_handoff(id: String):
	set_values(id, {"handed_to_installer": OS.get_unix_time()})

func forget(id: String):
	var c = _cfg()
	if c.has_section(id):
		c.erase_section(id)
		c.save(PATH)

func ids() -> Array:
	return Array(_cfg().get_sections())
