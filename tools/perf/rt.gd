extends SceneTree

class FakeWeb:
	extends Reference
	# stand-in for WebViewPlugin.java (Stage YZ.4 API): tabs, events, frame sequence, input calls
	var calls = []
	var w = 920
	var h = 482
	var seq = 0
	var tabs = []
	var active = -1
	var next_id = 100
	var events = []
	var buf = null
	var desktop = false
	var zoom = 100
	var fullscreen = false
	var js_seq = 0
	var js_val = ""
	func isAvailable(): return true
	func probeEngine(): calls.append("probe")
	func getEngineInfo(): return '{"sdk":25,"chrome":119,"package":"fake.webview","version":"119.0.0","ua":"fake"}'
	func create(ww, hh, css, soft):
		w = ww
		h = hh
		calls.append("create %d %d css=%d soft=%s" % [ww, hh, css, str(soft)])
	func resize(ww, hh):
		w = ww
		h = hh
		seq += 1
		calls.append("resize %d %d" % [ww, hh])
	func destroy(): calls.append("destroy")
	func setPaused(p): calls.append("paused " + str(p))
	func setLimits(a, b): calls.append("limits %d %d" % [a, b])
	func newTab(u):
		var id = next_id
		next_id += 1
		tabs.append({"id": id, "url": u, "title": "Fake " + u, "alive": true})
		active = id
		seq += 1
		calls.append("newtab %d %s" % [id, u])
		return id
	func switchTab(id):
		active = id
		seq += 1
		calls.append("switch %d" % id)
	func closeTab(id):
		for i in range(tabs.size()):
			if tabs[i]["id"] == id:
				tabs.remove(i)
				break
		if active == id:
			active = tabs[tabs.size() - 1]["id"] if tabs.size() > 0 else -1
		calls.append("closetab %d" % id)
	func _cur():
		for t in tabs:
			if t["id"] == active:
				return t
		return {}
	func loadUrl(u):
		var t = _cur()
		if not t.empty():
			t["url"] = u
			t["title"] = "Fake " + u
		seq += 1
		calls.append("url " + u)
	func goBack(): calls.append("back")
	func goForward(): calls.append("fwd")
	func reload(): calls.append("reload")
	func stopLoading(): calls.append("stop")
	func setDesktopMode(on):
		desktop = on
		calls.append("desktop " + str(on))
	func setTextZoom(p):
		zoom = p
		calls.append("zoom %d" % p)
	func exitFullscreen():
		fullscreen = false
		events.append({"type": "fullscreen", "on": false})
		calls.append("exitfs")
	func clearBrowsingData(): calls.append("cleardata")
	func typeText(t): calls.append("type " + t)
	func setFocusedValue(t): calls.append("setvalue " + t)
	func pressEnter(): calls.append("enter")
	func touch(x, y, a): calls.append("touch %d %d %d" % [x, y, a])
	func mouse(x, y, a, b): calls.append("mouse %d %d %d %d" % [x, y, a, b])
	func wheel(x, y, dx, dy): calls.append("wheel %d %d %.1f %.1f" % [x, y, dx, dy])
	func scrollBy(d): calls.append("scroll %d" % d)
	func key(c, a): calls.append("key %d %d" % [c, a])
	func evalJs(code):
		calls.append("evaljs " + code.left(40))
	func getJsResult(): return "%d:%s" % [js_seq, js_val]
	var broken = false
	var file_mode = false
	func soundTest(): calls.append("sound")
	func getFramePath(): return OS.get_user_data_dir().plus_file("fake_frame.rgba")
	func setFrameFile(on):
		file_mode = on
		calls.append("framefile " + str(on))
		if on:
			var raw = _make()
			var f = File.new()
			if f.open(getFramePath(), File.WRITE) == OK:
				f.store_buffer(raw)
				f.close()
	func _make():
		var b = PoolByteArray()
		b.resize(w * h * 4)
		for i in range(0, b.size(), 4):
			b[i] = 40
			b[i + 1] = 120
			b[i + 2] = 200
			b[i + 3] = 255
		return b
	func getFrameSeq(): return seq
	func getFrame():
		if broken:
			return null
		if buf == null or buf.size() != w * h * 4:
			buf = PoolByteArray()
			buf.resize(w * h * 4)
			for i in range(0, buf.size(), 4):
				var px = (i / 4) % w
				var py = (i / 4) / w
				buf[i] = 255 if (px / 40 + py / 40) % 2 == 0 else 40
				buf[i + 1] = 120
				buf[i + 2] = 120
				buf[i + 3] = 255
		buf[1] = (seq * 40) % 256
		return buf
	func getState():
		var t = _cur()
		return to_json({"mode": "hw", "w": w, "h": h, "fullscreen": fullscreen, "tabs": tabs, "live": tabs.size(), "tab": active, "url": t.get("url", ""), "title": t.get("title", ""), "progress": 100, "canBack": true, "canForward": false, "desktop": desktop, "zoom": zoom, "pageError": "", "error": ""})
	func pollEvents():
		var out = to_json(events)
		events = []
		return out

# Render-test rig: runs commands from $RT_STEPS (one per line)
#   eval <expr>            evaluated on the MainLauncher node
#   wait <frames>
#   shot <content|dock|ctl> <file>
#   click <content|dock> x y
#   hover <content|dock> x y
#   evalroot <expr>        evaluated on scene root's child path given as first token? (not used)
var fake_web = null
var main = null
var steps = []
var idx = 0
var wait_left = 0
var cam_pending = []
var gap = 4
var ft_on = false
var ft = []
var last_us = 0
func _init():
	var f = File.new()
	f.open(OS.get_environment("RT_STEPS"), File.READ)
	while not f.eof_reached():
		var l = f.get_line().strip_edges()
		if l != "" and not l.begins_with("#"):
			steps.append(l)
	f.close()
	var ps = load("res://scenes/MainLauncher.tscn")
	main = ps.instance()
	root.add_child(main)
	wait_left = 20
func _all(n):
	var out = [n]
	for c in n.get_children():
		out += _all(c)
	return out
func _vp(name):
	if name == "browser":
		return main.browser_instance.vp
	if name == "files":
		return main.file_explorer_instance.get_node("BrowserViewport")
	if name == "gallery":
		return main.gallery_instance.vp
	if name == "store":
		return main.store_instance.vp
	if name == "events":
		return main.events_instance.vp
	return main.get_node("ContentViewport") if name == "content" else main.get_node("DockViewport")
func _idle(delta):
	var now_us = OS.get_ticks_usec()
	if ft_on and last_us > 0:
		ft.append((now_us - last_us) / 1000.0)
	last_us = now_us
	if wait_left > 0:
		wait_left -= 1
		return false
	if idx >= steps.size():
		quit()
		return true
	var parts = steps[idx].split(" ", false, 1)
	idx += 1
	var cmd = parts[0]
	var arg = parts[1] if parts.size() > 1 else ""
	if cmd == "gap":
		gap = int(arg)
	elif cmd == "wait":
		wait_left = int(arg)
		return false
	elif cmd == "ftstart":
		ft = []
		ft_on = true
	elif cmd == "ftend":
		ft_on = false
		var srt = ft.duplicate()
		srt.sort()
		var n = srt.size()
		if n == 0:
			print("[BENCH] ", arg, " no frames")
		else:
			var sum = 0.0
			var over = 0
			for v in ft:
				sum += v
				if v > 30.0:
					over += 1
			print("[BENCH] %s frames=%d mean=%.1fms p50=%.1f p95=%.1f max=%.1f >30ms=%d" % [arg, n, sum / n, srt[n / 2], srt[int(n * 0.95)], srt[n - 1], over])
	elif cmd == "mem":
		print("[RT] mem ", arg, " nodes=", Performance.get_monitor(Performance.OBJECT_NODE_COUNT), " orphans=", Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), " objects=", Performance.get_monitor(Performance.OBJECT_COUNT), " texMB=", "%.1f" % (Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0), " vidMB=", "%.1f" % (Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0), " static=", "%.1f" % (Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0))
	elif cmd == "tm":
		var t0 = OS.get_ticks_usec()
		var ex9 = Expression.new()
		ex9.parse(arg, [])
		ex9.execute([], main, true)
		print("[BENCH] call %s took %.2f ms" % [arg.left(48), (OS.get_ticks_usec() - t0) / 1000.0])
	elif cmd == "eval":
		var ex = Expression.new()
		var err = ex.parse(arg, [])
		if err != OK:
			print("[RT] parse error: ", arg, " -> ", ex.get_error_text())
		else:
			var r = ex.execute([], main, true)
			if ex.has_execute_failed():
				print("[RT] execute failed: ", arg, " -> ", ex.get_error_text())
			else:
				print("[RT] ", arg, " => ", r)
	elif cmd == "setprop":
		# setprop <expression giving an object> | <property> | <json value>
		var sp = arg.split(" | ")
		var exs = Expression.new()
		exs.parse(sp[0], [])
		var tobj = exs.execute([], main, true)
		var jv = JSON.parse(sp[2])
		tobj.set(sp[1], jv.result)
		print("[RT] set ", sp[1], " = ", jv.result)
	elif cmd == "rayto" or cmd == "rayhover":
		var ex2 = Expression.new()
		ex2.parse(arg, [])
		var tgt = ex2.execute([], main, true)
		var cam = main.get_viewport().get_camera()
		var o = cam.global_transform.origin
		var dir = (tgt - o).normalized()
		var space = main.get_world().direct_space_state
		var hit = space.intersect_ray(o, o + dir * 12.0)
		if hit.empty():
			print("[RT] ray: no hit toward ", tgt)
		else:
			var col = hit["collider"]
			print("[RT] ray hit ", col.get_path(), " at ", hit["position"])
			if col.has_method("handle_gaze_input"):
				col.handle_gaze_input(hit["position"], cmd == "rayto")
	elif cmd == "envhide":
		# envhide transp|opaque|show  : hide transparent / opaque surfaces' meshes in the loaded environment
		var st = [main.envm.model_root]
		var nh = 0
		while st.size() > 0:
			var n = st.pop_back()
			for c in n.get_children(): st.append(c)
			if n is MeshInstance and n.mesh:
				var tr = false
				for si in range(n.mesh.get_surface_count()):
					var m = n.mesh.surface_get_material(si)
					if m is SpatialMaterial and m.flags_transparent: tr = true
				if arg == "show": n.visible = true
				elif (arg == "transp" and tr) or (arg == "opaque" and not tr):
					n.visible = false; nh += 1
		print("[RT] envhide ", arg, " hidden=", nh)
	elif cmd == "plook":
		var PL = load("res://scripts/PointerLook.gd").new()
		var d = 0.0139
		var ang = 0.0
		for i in range(30): PL.update(d, Vector3(0, 0, -1))
		print("[RT] plook still: t=", PL.t, " moving=", PL.moving)
		for i in range(25):
			ang += deg2rad(1.0)   # about 72 deg/s
			PL.update(d, Vector3(sin(ang), 0, -cos(ang)))
		print("[RT] plook moving (72deg/s): t=", PL.t, " moving=", PL.moving)
		for i in range(5): PL.update(d, Vector3(sin(ang), 0, -cos(ang)))
		print("[RT] plook stopped 5 frames (70ms): t=", PL.t, " moving=", PL.moving)
		for i in range(25): PL.update(d, Vector3(sin(ang), 0, -cos(ang)))
		print("[RT] plook stopped 30 frames (0.4s): t=", PL.t, " moving=", PL.moving)
		for i in range(60):
			ang += deg2rad(0.08)   # about 6 deg/s drift = hand tremor
			PL.update(d, Vector3(sin(ang), 0, -cos(ang)))
		print("[RT] plook slow drift (6deg/s): t=", PL.t, " moving=", PL.moving)
	elif cmd == "plook2":
		var PL2 = load(arg if arg != "" else "res://scripts/PointerLook.gd").new()
		var ang2 = [0.0]
		var fails = []
		var dts = [0.0139, 0.0083, 0.0139, 0.02]   # irregular frame times (physics/render mismatch)
		var k = [0]
		var ph = [
			["still 0.5s", 0.0, 0.5, false],
			["fast move 70deg/s 0.4s", 70.0, 0.4, true],
			["stop 0.5s", 0.0, 0.5, false],
			["slow move 5deg/s 0.6s", 5.0, 0.6, true],
			["stop 0.5s", 0.0, 0.5, false],
			["very slow 2deg/s 0.6s (below the move threshold)", 2.0, 0.6, false],
			["stop 0.5s", 0.0, 0.5, false],
			["medium 20deg/s 0.3s", 20.0, 0.3, true],
			["pause 0.1s only", 0.0, 0.1, true],
			["move again 12deg/s 0.3s", 12.0, 0.3, true],
			["stop 0.5s", 0.0, 0.5, false],
			["move 8deg/s 0.4s", 8.0, 0.4, true],
		]
		for p in ph:
			var tt = 0.0
			while tt < p[2]:
				var dt = dts[k[0] % dts.size()]
				k[0] += 1
				tt += dt
				ang2[0] += deg2rad(p[1]) * dt
				PL2.update(dt, Vector3(sin(ang2[0]), 0, -cos(ang2[0])))
			var ok = (PL2.moving == p[3])
			if not ok: fails.append(p[0])
			print("[RT] plook2 ", "PASS" if ok else "FAIL", " ", p[0], " -> moving=", PL2.moving, " t=", stepify(PL2.t, 0.01), " speed=", stepify(PL2.speed, 0.1))
		# controller drops out for a frame then comes back (reset) and moves
		PL2.reset()
		for i in range(20):
			ang2[0] += deg2rad(15.0) * 0.0139
			PL2.update(0.0139, Vector3(sin(ang2[0]), 0, -cos(ang2[0])))
		print("[RT] plook2 ", "PASS" if PL2.moving else "FAIL", " moving after reset -> moving=", PL2.moving)
		if not PL2.moving: fails.append("after reset")
		print("[RT] plook2 RESULT fails=", fails)
	elif cmd == "dockpix":
		# dockpix <button index|-1 for whole dock> <label> : mean colour of the control's rect in the dock viewport now
		var a9 = arg.split(" ", false, 1)
		var vp9 = _vp("dock")
		var img9 = vp9.get_texture().get_data()
		img9.lock()
		var r9 = Rect2(Vector2.ZERO, vp9.size)
		var nm9 = "dock"
		if int(a9[0]) >= 0:
			var b9 = main.dock._debug_button(int(a9[0]))
			r9 = b9.get_global_rect()
			nm9 = str(b9.name)
		var sr = 0.0
		var sg = 0.0
		var sb9 = 0.0
		var cnt = 0
		var x0 = int(max(r9.position.x, 0))
		var y0 = int(max(r9.position.y, 0))
		var x1 = int(min(r9.end.x, vp9.size.x))
		var y1 = int(min(r9.end.y, vp9.size.y))
		for yy in range(y0, y1, 2):
			for xx in range(x0, x1, 2):
				var c9 = img9.get_pixel(xx, img9.get_height() - 1 - yy if false else yy)
				sr += c9.r
				sg += c9.g
				sb9 += c9.b
				cnt += 1
		img9.unlock()
		if cnt > 0:
			print("[RT] dockpix ", a9[1] if a9.size() > 1 else "", " ", nm9, " rgb=(", stepify(sr / cnt, 0.001), ",", stepify(sg / cnt, 0.001), ",", stepify(sb9 / cnt, 0.001), ") b-r=", stepify((sb9 - sr) / cnt, 0.001))
	elif cmd == "deadscan":
		var pages = ["permissions","perm_location","perm_microphone","perm_storage","applocks","installed_apps","appitem","profile","display_theme","text","app_library","bluetooth","support","about","software","power","language","developer","media","system","timezone","wifi","personalization","envdiag","storage","apps","hands","accessibility","experimental","guardian","notifications","accounts","privacy","security","recovery","startup","menulab","profileview","workspaces","windows","display","sound","time","network","controllers"]
		for pid in pages:
			main.settings_pages.show_page(pid)
			var dead = []
			for n in _all(main.settings_pages.col):
				if n is BaseButton and not n.disabled and n.is_visible_in_tree() and n.get_signal_connection_list("pressed").size() == 0 and n.get_signal_connection_list("toggled").size() == 0:
					var t = n.text
					if t == "" and n.get_node_or_null("Title"):
						t = n.get_node("Title").text
					dead.append(t)
			var nb = 0
			for n2 in _all(main.settings_pages.col):
				if n2 is BaseButton:
					nb += 1
			print("[RT] deadscan ", pid, " buttons=", nb, " dead=", dead)
	elif cmd == "deadnode":
		# deadnode <store|events>: every visible enabled button on the current page must have a handler
		var inst = main.store_instance if arg == "store" else main.events_instance
		var dead2 = []
		var nb2 = 0
		for n3 in _all(inst.root_holder):
			if n3 is BaseButton and n3.is_visible_in_tree():
				nb2 += 1
				if not n3.disabled and n3.get_signal_connection_list("pressed").size() == 0 and n3.get_signal_connection_list("toggled").size() == 0:
					var t2 = n3.text
					if t2 == "" and n3.get_node_or_null("Title"):
						t2 = n3.get_node("Title").text
					dead2.append(t2)
		print("[RT] deadnode ", arg, " page=", inst.page_id, " buttons=", nb2, " dead=", dead2)
	elif cmd == "sjall" or cmd == "srall":
		var SFa = load("res://scripts/ScrollFix.gd")
		var vpa = _vp(arg)
		for n5 in _all(vpa):
			if n5 is ScrollContainer and n5.is_visible_in_tree() and n5.scroll_vertical_enabled:
				if cmd == "sjall":
					SFa.to_end(n5)
				else:
					var dr = SFa.drawn_bottom(n5)
					var vw = SFa.view_height(n5)
					var slk = (n5.scroll_vertical + vw) - dr
					var tg = (" CUT" if slk < 0 else (" BLANK" if slk > 40 else " ok")) if dr > vw else " (fits)"
					print("[RT] sc ", n5.get_path().get_name(n5.get_path().get_name_count() - 1), " rect=", n5.get_global_rect(), " content_min=", int(SFa.content_height(n5)), " drawn=", int(dr), " view=", int(vw), " at=", n5.scroll_vertical, " slack=", int(slk), tg)
	elif cmd == "rayhit":
		var f = arg.split(" ")
		var o = Vector3(float(f[0]), float(f[1]), float(f[2]))
		var t = Vector3(float(f[3]), float(f[4]), float(f[5]))
		var res = main.get_world().direct_space_state.intersect_ray(o, o + (t - o) * 1.3)
		if res.empty():
			print("[RT] rayhit MISS")
		else:
			var mp = res["collider"].handle_gaze_input(res["position"], false)
			print("[RT] rayhit ", res["collider"].get_parent().name, " pos=", res["position"], " -> vp ", mp, " (vp size ", res["collider"].viewport.size, ")")
	elif cmd == "colinfo":
		var col = main.settings_pages.col
		var n = col.get_child_count()
		print("[RT] col children=", n, " col rect=", col.get_global_rect(), " min=", col.get_combined_minimum_size())
		for i in range(max(0, n - 4), n):
			var ch = col.get_child(i)
			print("[RT]   child ", i, " ", ch.name, " ", ch.get_class(), " rect=", ch.get_global_rect(), " min=", ch.get_combined_minimum_size(), " vis=", ch.visible)
	elif cmd == "scrolljump":
		var SF0 = load("res://scripts/ScrollFix.gd")
		SF0.to_end(main.settings_pages.scroll)
	elif cmd == "scrollstep":
		var SF1 = load("res://scripts/ScrollFix.gd")
		for k in range(int(arg)):
			SF1.step(main.settings_pages.scroll, 1)
	elif cmd == "scrollone":
		var SF = load("res://scripts/ScrollFix.gd")
		var sp = main.settings_pages
		var sc = sp.scroll
		var drawn = SF.drawn_bottom(sc)
		var view = SF.view_height(sc)
		var slack = (sc.scroll_vertical + view) - drawn
		var tag = ""
		if drawn > view:
			tag = " CUT" if slack < 0 else (" BLANK" if slack > 40 else " ok")
		else:
			tag = " (fits, no scroll)" if sc.scroll_vertical == 0 else " SCROLLS-WHEN-FITS"
		print("[RT] scroll ", arg, " content_min=", int(SF.content_height(sc)), " drawn=", int(drawn), " view=", int(view), " at=", sc.scroll_vertical, " max=", SF.max_scroll(sc), " slack=", int(slack), tag)
	elif cmd == "dragc":
		# dragc content <ctrl expr> <from frac> <to frac> : trigger down on the control, move along it, release (through the 3D panel)
		var a5 = arg.split(" ", false, 3)
		var ex5 = Expression.new()
		ex5.parse(a5[1], [])
		var ctl5 = ex5.execute([], main, true)
		var vp5 = _vp(a5[0])
		var panel = null
		for n in _all(main):
			if n.has_method("handle_gaze_input_hold") and n.viewport == vp5:
				panel = n
		if panel == null:
			print("[RT] dragc: no panel for viewport")
		else:
			var r5 = ctl5.get_global_rect()
			var f0 = float(a5[2])
			var f1 = float(a5[3])
			var steps5 = 6
			for i in range(steps5 + 1):
				var fx = lerp(f0, f1, float(i) / steps5)
				var vpp = Vector2(r5.position.x + r5.size.x * fx, r5.position.y + r5.size.y * 0.5)
				var qs = panel.mesh_instance.mesh.size
				var lp = Vector3((vpp.x / vp5.size.x - 0.5) * qs.x, (0.5 - vpp.y / vp5.size.y) * qs.y, 0)
				var wp = panel.mesh_instance.to_global(lp)
				panel.handle_gaze_input_hold(wp, i == 0, i < steps5)
				print("[RT] drag step ", i, " frac ", fx, " value ", ctl5.get("value"))
			print("[RT] drag done active=", panel.drag_active)
	elif cmd == "ptr":
		# ptr <vp> <click 0/1> <ctrl expr> : pointer ray hits the control through the real 3D panel
		var a6 = arg.split(" ", false, 2)
		var ex6 = Expression.new()
		ex6.parse(a6[2], [])
		var ctl6 = ex6.execute([], main, true)
		var vp6 = _vp(a6[0])
		var panel6 = null
		for n6 in _all(main):
			if n6.has_method("handle_gaze_input_hold") and n6.viewport == vp6:
				panel6 = n6
		if panel6 == null:
			print("[RT] ptr: no panel")
		else:
			var r6 = ctl6.get_global_rect()
			var vpp6 = r6.position + r6.size * 0.5
			var qs6 = panel6.mesh_instance.mesh.size
			var lp6 = Vector3((vpp6.x / vp6.size.x - 0.5) * qs6.x, (0.5 - vpp6.y / vp6.size.y) * qs6.y, 0)
			var res6 = panel6.handle_gaze_input_hold(panel6.mesh_instance.to_global(lp6), a6[1] == "1", false)
			print("[RT] ptr -> ", res6)
	elif cmd == "clickc" or cmd == "hoverc":
		var a3 = arg.split(" ", false, 1)
		var ex3 = Expression.new()
		ex3.parse(a3[1], [])
		var ctl = ex3.execute([], main, true)
		var vp3 = _vp(a3[0])
		var r3 = ctl.get_global_rect()
		var pos3 = r3.position + r3.size * 0.5
		print("[RT] target rect ", r3, " center ", pos3)
		var mm3 = InputEventMouseMotion.new()
		mm3.position = pos3
		mm3.global_position = pos3
		vp3.input(mm3)
		if cmd == "clickc":
			var ev3 = InputEventMouseButton.new()
			ev3.position = pos3
			ev3.global_position = pos3
			ev3.button_index = BUTTON_LEFT
			ev3.pressed = true
			vp3.input(ev3)
			ev3 = ev3.duplicate()
			ev3.pressed = false
			vp3.input(ev3)
	elif cmd == "clickf" or cmd == "clickp":
		var a4 = arg.split(" ", false, 2)
		var ex4 = Expression.new()
		ex4.parse(a4[2], [])
		var ctl4 = ex4.execute([], main, true)
		var vp4 = _vp(a4[0])
		var r4 = ctl4.get_global_rect()
		var fx = float(a4[1])
		var pos4 = Vector2(r4.position.x + r4.size.x * fx, r4.position.y + r4.size.y * 0.5)
		if cmd == "clickp":
			pos4 = Vector2(r4.position.x + 40, r4.position.y + r4.size.y * fx)
		var mm4 = InputEventMouseMotion.new()
		mm4.position = pos4
		mm4.global_position = pos4
		vp4.input(mm4)
		var ev4 = InputEventMouseButton.new()
		ev4.position = pos4
		ev4.global_position = pos4
		ev4.button_index = BUTTON_LEFT
		ev4.pressed = true
		vp4.input(ev4)
		ev4 = ev4.duplicate()
		ev4.pressed = false
		vp4.input(ev4)
		print("[RT] click at ", pos4)
	elif cmd == "mdown" or cmd == "mup" or cmd == "mmove":
		var a5 = arg.split(" ")
		var vp5 = _vp(a5[0])
		var pos5 = Vector2(float(a5[1]), float(a5[2]))
		if cmd == "mmove":
			var mm5 = InputEventMouseMotion.new()
			mm5.position = pos5
			mm5.global_position = pos5
			vp5.input(mm5)
		else:
			var ev5 = InputEventMouseButton.new()
			ev5.position = pos5
			ev5.global_position = pos5
			ev5.button_index = BUTTON_LEFT
			ev5.pressed = (cmd == "mdown")
			vp5.input(ev5)
	elif cmd == "shot":
		var a = arg.split(" ")
		var img = null
		if a[0] == "gallery":
			img = main.gallery_instance.vp.get_texture().get_data()
		elif a[0] == "overlay":
			img = main.debug_overlay.vp.get_texture().get_data()
		elif a[0] == "files":
			img = main.file_explorer_instance.get_node("BrowserViewport").get_texture().get_data()
		elif a[0] == "world":
			img = root.get_texture().get_data()
		elif a[0].begins_with("chrome:"):
			img = main.windows.wins[a[0].substr(7)]["chrome"].vp.get_texture().get_data()
		elif a[0] == "tray":
			img = main.windows.tray.vp.get_texture().get_data()
		else:
			img = _vp(a[0]).get_texture().get_data()
		img.save_png("/home/claude/work/shots/" + a[1] + ".png")
		print("[RT] shot ", a[1], " ", img.get_size())
	elif cmd == "fakeweb":
		var fk = FakeWeb.new()
		fake_web = fk
		var br = main.browser_instance
		br.web.bridge = load("res://scripts/WebViewBridge.gd").new(fk)
		print("[RT] fakeweb installed")
	elif cmd == "fakecalls":
		print("[RT] fake calls ", fake_web.calls)
		fake_web.calls = []
	elif cmd == "fakebump":
		fake_web.seq += 1
		print("[RT] fake seq ", fake_web.seq)
	elif cmd == "fakebroken":
		if fake_web != null:
			fake_web.broken = (arg == "on")
		print("[RT] fake getFrame broken=", arg)
	elif cmd == "fileinfo":
		var fi = File.new()
		var ex = fi.file_exists(arg)
		var sz = 0
		var head = ""
		if ex and fi.open(arg, File.READ) == OK:
			sz = fi.get_len()
			head = fi.get_as_text().left(160).replace("\n", " ")
			fi.close()
		print("[RT] file ", arg, " exists=", ex, " size=", sz, " head=", head)
	elif cmd == "fakeevent":
		fake_web.events.append(parse_json(arg))
		print("[RT] fake event queued ", arg)
	elif cmd == "fakejs":
		fake_web.js_val = arg
		fake_web.js_seq += 1
		print("[RT] fake js result set")
	elif cmd == "fakefs":
		fake_web.fullscreen = (arg == "on")
		fake_web.events.append({"type": "fullscreen", "on": arg == "on"})
	elif cmd == "only":
		for c in main.envm.model_root.get_children():
			c.visible = (c.name == arg) or (arg == "all")
		print("[RT] only ", arg)
	elif cmd == "cam":
		var a = arg.split(" ")
		var v = Viewport.new()
		v.size = Vector2(1024, 600)
		v.render_target_update_mode = Viewport.UPDATE_ALWAYS
		v.msaa = Viewport.MSAA_DISABLED
		var c = Camera.new()
		c.fov = 80
		c.far = float(a[6]) if a.size() > 6 else 500.0
		v.add_child(c)
		main.add_child(v)
		c.global_transform = Transform(Basis(Vector3(0, 1, 0), deg2rad(float(a[3]))) * Basis(Vector3(1, 0, 0), deg2rad(float(a[4]))), Vector3(float(a[0]), float(a[1]), float(a[2])))
		c.current = true
		cam_pending = [v, a[5]]
		wait_left = 6
		return false
	elif cmd == "camsave":
		var v2 = cam_pending[0]
		var im = v2.get_texture().get_data()
		im.save_png("/home/claude/work/shots/" + cam_pending[1] + ".png")
		print("[RT] cam shot ", cam_pending[1], " ", im.get_size())
		v2.queue_free()
	elif cmd == "wheel":
		var w = arg.split(" ")
		var wvp = _vp(w[0])
		var wpos = Vector2(float(w[1]), float(w[2]))
		var wm = InputEventMouseMotion.new()
		wm.position = wpos
		wm.global_position = wpos
		wvp.input(wm)
		for i in range(int(w[4])):
			for pr in [true, false]:
				var we = InputEventMouseButton.new()
				we.position = wpos
				we.global_position = wpos
				we.button_index = BUTTON_WHEEL_DOWN if w[3] == "down" else BUTTON_WHEEL_UP
				we.factor = 1.0
				we.pressed = pr
				wvp.input(we)
	elif cmd == "click" or cmd == "hover":
		var a2 = arg.split(" ")
		var vp = _vp(a2[0])
		var pos = Vector2(float(a2[1]), float(a2[2]))
		var mm = InputEventMouseMotion.new()
		mm.position = pos
		mm.global_position = pos
		vp.input(mm)
		if cmd == "click":
			var ev = InputEventMouseButton.new()
			ev.position = pos
			ev.global_position = pos
			ev.button_index = BUTTON_LEFT
			ev.pressed = true
			vp.input(ev)
			ev = ev.duplicate()
			ev.pressed = false
			vp.input(ev)
	wait_left = gap
	return false
