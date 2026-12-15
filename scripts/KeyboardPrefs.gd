extends Reference

# Stage Z.4: the on-screen keyboard's saved choices (user://settings.cfg, section [keyboard]).

static func autocorrect() -> bool:
	var cfg = ConfigFile.new()
	if cfg.load("user://settings.cfg") != OK:
		return true
	return bool(cfg.get_value("keyboard", "autocorrect", true))

static func set_autocorrect(on: bool):
	var cfg = ConfigFile.new()
	cfg.load("user://settings.cfg")
	cfg.set_value("keyboard", "autocorrect", on)
	cfg.save("user://settings.cfg")

static func layout() -> String:
	var cfg = ConfigFile.new()
	if cfg.load("user://settings.cfg") != OK:
		return "en"
	return str(cfg.get_value("keyboard", "layout", "en"))

static func set_layout(id: String):
	var cfg = ConfigFile.new()
	cfg.load("user://settings.cfg")
	cfg.set_value("keyboard", "layout", id)
	cfg.save("user://settings.cfg")
