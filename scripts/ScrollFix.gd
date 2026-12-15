extends Reference

# Scrolling that always reaches the real end of the content.
#
# Godot 3.2's ScrollContainer takes the size of what it scrolls from a value it caches when its own minimum size
# is recalculated. When the content changes height after that (rows added, text that wraps later, a page that
# finished building) the cache is stale: the container still believes the content is shorter, so it refuses to
# scroll to the real bottom and snaps you back up. Here every scroll step first makes the container recalculate
# from the content's real height, sets the scroll range to match, and only then moves. The step is the same size
# as Godot's own wheel step (one eighth of the visible height).
#
# The numbers are written to scroll-diag.txt whenever a scroll hits an end, so a real headset can show whether the
# container and the content agree.

const LOG_USER = "user://scroll-diag.txt"
const LOG_SD = "/sdcard/OldUI-Go/scroll-diag.txt"
const MAX_LOG = 120

# the innermost visible, scrollable ScrollContainer under a viewport position (null if none)
static func find_at(node: Node, pos: Vector2):
	for i in range(node.get_child_count() - 1, -1, -1):
		var c = node.get_child(i)
		var deeper = find_at(c, pos)
		if deeper != null:
			return deeper
		if c is ScrollContainer and c.is_visible_in_tree() and c.scroll_vertical_enabled and c.get_global_rect().has_point(pos):
			return c
	return null

static func content_of(sc: ScrollContainer):
	for c in sc.get_children():
		if c is Control and c.visible:
			return c
	return null

const END_PAD = 16     # a little air under the last item so it is never flush against the edge

# real height of what the container scrolls: what the content's layout asks for. (The content's current rect_size is not
# used: after a page gets shorter it can still hold the old, taller size and would let the page scroll into empty space.)
static func content_height(sc: ScrollContainer) -> float:
	var c = content_of(sc)
	if c == null:
		return 0.0
	return c.get_combined_minimum_size().y

static func view_height(sc: ScrollContainer) -> float:
	var h = sc.rect_size.y
	var hb = sc.get_h_scrollbar()
	if hb != null and hb.visible:
		h -= hb.get_combined_minimum_size().y
	return h

# bottom edge of the lowest visible thing inside the content, in content coordinates (what is really drawn)
static func drawn_bottom(sc: ScrollContainer) -> float:
	var c = content_of(sc)
	if c == null:
		return 0.0
	var top = c.get_global_rect().position.y
	return _lowest(c) - top

static func _lowest(n: Node) -> float:
	var m = 0.0
	for ch in n.get_children():
		if ch is Control and ch.visible and not (ch is ScrollBar):
			var r = ch.get_global_rect()
			if r.size.y > 0.0:
				m = max(m, r.end.y)
			m = max(m, _lowest(ch))
	return m

# Godot's own idea of how far the page can scroll (after settle()): the scroll bar's range minus its page
static func max_scroll(sc: ScrollContainer) -> int:
	settle(sc)
	return _bar_max(sc)

# the range the container will compute for itself at its next layout (the content's combined minimum size, which now
# includes the end padding). The scroll bar is set to the same numbers right away, so setting a position is never
# clamped by an older, smaller range (that is what threw the page back towards the top).
static func _bar_max(sc: ScrollContainer) -> int:
	var c = content_of(sc)
	var view = view_height(sc)
	var need = c.get_combined_minimum_size().y if c != null else 0.0
	var vb = sc.get_v_scrollbar()
	vb.max_value = max(need, view)
	vb.page = view
	return int(max(0.0, ceil(need - view - 0.01)))

const MIN_META = "sf_orig_min"

# Make the container's OWN layout agree with the content, then run its layout pass right now.
#  - the little air under the last item (END_PAD) is part of the content's size, so the container's range already
#    includes it. (Before, this file aimed 16 px beyond the container's range: the container clamped the page back
#    every time you reached the bottom, and the page bounced up.)
#  - the content's cached size is dropped first, so a size the container cached before the page finished building
#    cannot make it clamp the page back towards the top.
#  - with check_drawn, anything drawn below the layout's bottom (children that overflow) is counted too.
static func settle(sc: ScrollContainer, check_drawn: bool = false):
	var c = content_of(sc)
	if c == null:
		return
	if not c.has_meta(MIN_META):
		c.set_meta(MIN_META, c.rect_min_size)
	var orig = c.get_meta(MIN_META)
	var need = c.get_minimum_size().y
	if check_drawn:
		need = max(need, drawn_bottom(sc))
	need += END_PAD
	var want = Vector2(orig.x, max(orig.y, need))
	if c.rect_min_size == want:
		c.rect_min_size = want + Vector2(0, 1)    # same size: poke it so the cached minimum size is rebuilt
	c.rect_min_size = want
	sc.notification(Container.NOTIFICATION_SORT_CHILDREN)

# keep the older name: callers that only want the container up to date
static func sync(sc: ScrollContainer):
	settle(sc)

# one notch. dir: +1 = towards the end. Returns the new scroll position.
static func step(sc: ScrollContainer, dir: int) -> int:
	return scroll_by(sc, dir * max(40.0, view_height(sc) / 8.0))

# move by an exact number of pixels (positive = towards the end). Sub-pixel amounts add up, so a slow swipe still moves.
static func scroll_by(sc: ScrollContainer, px: float) -> int:
	var cur = sc.scroll_vertical
	settle(sc, px > 0 and cur >= _bar_max(sc) - 4)
	var mx = _bar_max(sc)
	var want = px + (float(sc.get_meta("sf_frac")) if sc.has_meta("sf_frac") else 0.0)
	var whole = int(want)
	sc.set_meta("sf_frac", want - whole)
	var nv = int(clamp(cur + whole, 0, mx))
	if px > 0 and nv < cur and cur <= mx + 2:
		nv = cur           # asked to go forward: never end up further back
	sc.scroll_vertical = nv
	if nv == cur or nv == mx or nv == 0:
		_log(sc, cur, nv, mx)
	return nv

# scroll to the very end / start (used by tests and "Top" style buttons)
static func to_end(sc: ScrollContainer):
	settle(sc, true)
	sc.scroll_vertical = _bar_max(sc)

# Writes the diagnostics line. This runs while the person is swiping at the end of a page, so it must be cheap: it
# does nothing unless the numbers changed, and at most once every 3 seconds (reading and rewriting a file on the
# headset's storage on every notch made the pointer stall at the end of a page).
static func _log(sc: ScrollContainer, cur: int, nv: int, mx: int):
	var vb = sc.get_v_scrollbar()
	var c = content_of(sc)
	var key = "%s view=%d content_min=%d content_rect=%d bar_max=%d bar_page=%d value %d->%d my_max=%d" % [
		str(sc.get_path()).get_file(), int(view_height(sc)),
		int(c.get_combined_minimum_size().y) if c else -1, int(c.rect_size.y) if c else -1,
		int(vb.max_value), int(vb.page), cur, nv, mx]
	var now = OS.get_ticks_msec()
	if sc.has_meta("sf_key") and sc.get_meta("sf_key") == key:
		return
	if sc.has_meta("sf_t") and now - int(sc.get_meta("sf_t")) < 3000:
		return
	sc.set_meta("sf_key", key)
	sc.set_meta("sf_t", now)
	var line = "%d ms  %s  vp=%s" % [now, key, str(sc.get_viewport().size)]
	var path = LOG_SD if OS.get_name() == "Android" else LOG_USER
	var f = File.new()
	var lines = []
	if f.file_exists(path) and f.open(path, File.READ) == OK:
		lines = f.get_as_text().split("\n", false)
		f.close()
	lines.append(line)
	while lines.size() > MAX_LOG:
		lines.remove(0)
	if f.open(path, File.WRITE) == OK:
		f.store_string(PoolStringArray(lines).join("\n") + "\n")
		f.close()
