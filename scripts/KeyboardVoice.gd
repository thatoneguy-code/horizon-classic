extends Reference

# Stage Z.6: voice typing for the on-screen keyboard (the mic key). The speech engine lives in Java (VoiceDictation.java, the Vosk
# offline recognizer: nothing leaves the headset). First use: Android's microphone question, then a one-time download of a
# small English voice model (about 40 MB, started by tapping the mic a second time). Then tap the mic, talk, tap again.
# What is heard is added to the text when a phrase is finished; the phrase being spoken shows in the strip meanwhile.
# Written without a headset to hand: only the PC side has been run, never the Java side.

const PluginHas = preload("res://scripts/PluginHas.gd")
const LayoutsS = preload("res://scripts/KeyboardLayouts.gd")

# Stage Z.7: the voice follows the keyboard language (en es fr de it pt nl ru tr). Each language has its own small model,
# downloaded once the first time that language is used (about 30 to 45 MB).
const VOICE_LANGS = ["en", "es", "fr", "de", "it", "pt", "nl", "ru", "tr"]

var win = null
var listening = false
var _confirm_until = 0
var _t = 0.0
var _quiet_s = 0.0
var _busy = false      # a download or a model load is running

func setup(w):
	win = w

func _plugin():
	var am = win.main.app_manager if win.main != null else null
	return am.app_plugin if am != null else null

func is_active() -> bool:
	return listening or _busy

func tap():
	if listening:
		stop()
		return
	var p = _plugin()
	if p == null:
		win.clip.note("Voice typing only works on the headset", 3.0)
		return
	if not PluginHas.has(p, "voiceStart"):
		win.clip.note("Export the APK again to get voice typing", 4.0)
		return
	if not bool(p.call("micPermission")):
		p.call("micAsk")
		win.clip.note("Allow the microphone, then tap the mic again", 5.0)
		return
	var lg = str(win.layout)
	if not (lg in VOICE_LANGS):
		win.clip.note("Voice typing isn't available for this keyboard language yet", 4.0)
		return
	if PluginHas.has(p, "voiceSetLang"):
		if int(p.call("voiceSetLang", lg)) != 1:
			win.clip.note("Voice typing isn't available for this keyboard language yet", 4.0)
			return
	elif lg != "en":
		win.clip.note("Export the APK again to get voice typing in more languages", 5.0)
		return
	var st = str(p.call("voiceStatus")).split("|")
	match st[0]:
		"nolib":
			win.clip.note("This build has no voice engine (see gradle.properties)", 5.0)
		"nomodel", "error":
			if st[0] == "error" and str(st[1]) != "" and OS.get_ticks_msec() > _confirm_until:
				win.clip.note(str(st[1]) + "  Tap the mic to try again", 6.0)
				_confirm_until = OS.get_ticks_msec() + 8000
			elif OS.get_ticks_msec() < _confirm_until or st[0] == "error":
				p.call("voiceDownload")
				_busy = true
				win.clip.note("Downloading the voice model...", 3.0)
			else:
				_confirm_until = OS.get_ticks_msec() + 8000
				win.clip.note("Voice typing in " + _lang_name(lg) + " needs a one-time download of about 40 MB. Tap the mic again to start it", 6.0)
		"downloading":
			_busy = true
			win.clip.note("Downloading the voice model... " + str(st[2]) + "%", 2.0)
		_:
			var err = str(p.call("voiceStart"))
			if err != "":
				win.clip.note(err, 4.0)
				return
			listening = true
			_busy = str(st[0]) != "ready"
			_quiet_s = 0.0
			win.ui.set_mic(true)
			win.clip.note("Listening... talk now", 2.0)

func _lang_name(id: String) -> String:
	for l in LayoutsS.LIST:
		if l[0] == id:
			return str(l[1])
	return id

# the keyboard language changed: stop listening in the old one
func on_layout_changed():
	if listening:
		stop()

func stop():
	var p = _plugin()
	if p != null and PluginHas.has(p, "voiceStop"):
		p.call("voiceStop")
	listening = false
	win.ui.set_mic(false)
	win.clip.note("", 0.0)

# called every frame by the keyboard window while active
func update(d: float):
	_t += d
	if _t < 0.15:
		return
	_quiet_s += _t
	_t = 0.0
	var p = _plugin()
	if p == null:
		listening = false
		_busy = false
		return
	var st = str(p.call("voiceStatus")).split("|")
	var s = str(st[0])
	if s == "downloading":
		win.clip.note("Downloading the voice model... " + str(st[2]) + "%", 1.0)
		return
	if s == "error":
		win.clip.note(str(st[1]) + "  Tap the mic to try again", 6.0)
		_busy = false
		if listening:
			listening = false
			win.ui.set_mic(false)
		return
	if _busy and not listening and s != "downloading":
		_busy = false
		if s != "nomodel":
			win.clip.note("Voice model ready. Tap the mic and talk", 4.0)
		return
	if not listening:
		return
	if s == "loading":
		win.clip.note("Loading the voice model...", 1.0)
		return
	_busy = false
	var text = str(p.call("voiceTake"))
	for line in text.split("\n", false):
		win.voice_text(str(line))
		_quiet_s = 0.0
	var part = str(p.call("voicePartial"))
	if part != "":
		_quiet_s = 0.0
		win.clip.note(part, 1.0)
	elif _quiet_s > 6.0 and float(st[3]) < 0.004:
		win.clip.note("I hear nothing: the headset may be blocking its microphone", 1.0)
	else:
		win.clip.note("Listening...", 1.0)
	if s != "listening":
		listening = false           # it stopped by itself (a minute of silence)
		win.ui.set_mic(false)
