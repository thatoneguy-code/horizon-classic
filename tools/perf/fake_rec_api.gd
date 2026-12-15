extends Reference
# rig-only stand-in for the Java recorder (recStart / recFrame / recStop / scanMedia / wifiIp)
var frames = 0
var size = Vector2.ZERO
var started = ""
func has_method(n):
	return n in ["recStart", "recFrame", "recStop", "scanMedia", "wifiIp", "pluginMethods"]
func call(n, a = null, b = null, c = null, d = null, e = null):
	if n == "recStart":
		started = str(a)
		size = Vector2(b, c)
		print("[RT] fake recStart ", a, " ", b, "x", c, " fps ", d, " br ", e)
		return ""
	if n == "recFrame":
		var f = File.new()
		if f.open(str(a), File.READ) != OK:
			return "no file"
		var flen = f.get_len()
		f.close()
		if flen != int(size.x * size.y * 4):
			return "bad size " + str(flen)
		frames += 1
		return ""
	if n == "recStop":
		print("[RT] fake recStop frames=", frames)
		return started
	if n == "wifiIp":
		return "192.168.1.20"
	return ""
