extends Reference

# Stage YX.2: checks on a finished download for the GDScript engine (the Java engine does its own, with a real zip reader).
# Godot 3.2 has no zip reader, so this reads the zip's end record and central directory by hand: enough to tell a complete
# APK from a cut-off file, an HTML error page, or some other kind of zip.

static func _u16(b: PoolByteArray, i: int) -> int:
	return b[i] | (b[i + 1] << 8)

static func _u32(b: PoolByteArray, i: int) -> int:
	return b[i] | (b[i + 1] << 8) | (b[i + 2] << 16) | (b[i + 3] << 24)

# Returns [code, message]: ["", ""] when the file looks like a complete Android app, else why not.
static func apk_problem(path: String) -> Array:
	var f = File.new()
	if f.open(path, File.READ) != OK:
		return ["error", "Couldn't open the file to check it."]
	var n = int(f.get_len())
	if n < 100:
		f.close()
		return ["empty", "The file is empty or far too small."]
	var head = f.get_buffer(4)
	if head.size() < 4 or head[0] != 0x50 or head[1] != 0x4B or head[2] != 3 or head[3] != 4:
		f.close()
		return ["not_zip", "The file is incomplete or damaged (it isn't a zip). It was deleted."]
	var tl = int(min(n, 65557))
	f.seek(n - tl)
	var tail = f.get_buffer(tl)
	var e = -1
	var i = tl - 22
	while i >= 0:
		if tail[i] == 0x50 and tail[i + 1] == 0x4B and tail[i + 2] == 5 and tail[i + 3] == 6:
			e = i
			break
		i -= 1
	if e < 0:
		f.close()
		return ["not_zip", "The file is incomplete (its end is missing). It was deleted."]
	var count = _u16(tail, e + 10)
	var cd_size = _u32(tail, e + 12)
	var cd_off = _u32(tail, e + 16)
	if count == 0 or cd_off + cd_size > n:
		f.close()
		return ["not_zip", "The file is damaged (its index points outside the file). It was deleted."]
	f.seek(cd_off)
	var cd = f.get_buffer(cd_size)
	f.close()
	var p = 0
	var seen = 0
	var manifest = false
	while p + 46 <= cd.size() and seen < count:
		if _u32(cd, p) != 0x02014b50:
			return ["not_zip", "The file is damaged (its index is broken). It was deleted."]
		var nl = _u16(cd, p + 28)
		var xl = _u16(cd, p + 30)
		var cl = _u16(cd, p + 32)
		if nl == 19 and cd.subarray(p + 46, p + 46 + nl - 1).get_string_from_ascii() == "AndroidManifest.xml":
			manifest = true
		p += 46 + nl + xl + cl
		seen += 1
	if not manifest:
		return ["not_apk", "This is a zip file but not an Android app (no AndroidManifest.xml). It was deleted."]
	return ["", ""]
