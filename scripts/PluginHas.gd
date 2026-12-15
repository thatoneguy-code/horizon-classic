extends Reference

# "Does the Java half of this app have method X?"
# Godot 3.2.2's Android plugin object (JNISingleton) never answers has_method() (its source only overrides call()), so
# has_method() says "no" even for methods that exist. The Java plugin therefore reports its own list (pluginMethods()).
# A GDScript stand-in (PC tests) answers has_method() normally. An APK older than the scripts has no pluginMethods(): then
# nothing is known to exist, and the Menu Lab says to re-export.

static func list(p) -> Array:
	if p == null:
		return []
	var raw = p.call("pluginMethods")
	if raw == null or str(raw) == "":
		return []
	return Array(str(raw).split(","))

static func has(p, name: String) -> bool:
	if p == null:
		return false
	if p.has_method(name):
		return true
	if p.get_class() != "JNISingleton":
		return false
	return name in list(p)

# why a method is not available, in words for the user
static func why_not(p, name: String) -> String:
	if p == null:
		return "There is no app-manager plugin here (not on the headset, or the plugin isn't in this APK)."
	if p.has_method(name) or name in list(p):
		return ""
	if list(p).empty():
		return "The installed APK is older than these scripts (it has no method list). Re-export the APK from Godot with the new files, then reinstall it."
	return "The installed APK has the plugin but not '" + name + "'. Re-export the APK from Godot and reinstall."
