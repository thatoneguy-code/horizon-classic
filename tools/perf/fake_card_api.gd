extends Reference
# rig-only stand-in for MenuLabApi, to run MainLauncher._check_session_menu without a headset
var left = 1
var notes = []
func available() -> bool:
	return true
func flag(k, d = false) -> bool:
	return true
func pending() -> Dictionary:
	if left > 0:
		return {"pkg": "com.google.android.youtube.vr", "source": "rig", "ts": 1}
	return {}
func clear_pending():
	left = 0
func note(t):
	notes.append(t)
	print("[card-note] ", t)
