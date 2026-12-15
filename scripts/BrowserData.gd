extends Reference

# Bookmarks, history and the open tabs, saved to user://browser.json (real, kept between launches).

const PATH = "user://browser.json"
const MAX_HISTORY = 200
const DEFAULT_BOOKMARKS = [
	["DuckDuckGo", "https://html.duckduckgo.com/html/"],
	["Wikipedia", "https://en.m.wikipedia.org/"],
	["Hacker News", "https://news.ycombinator.com/"],
	["NPR text news", "https://text.npr.org/"],
]

var bookmarks = []   # [{title, url}]
var history = []     # [{title, url, t}]
var reading = []     # Stage Z.4 reading list: [{title, url, t, read}] (the link only, not the page text)
var tabs = []        # [url, ...]
var active = 0

func load_data():
	var f = File.new()
	if f.open(PATH, File.READ) == OK:
		var r = JSON.parse(f.get_as_text())
		f.close()
		if r.error == OK and typeof(r.result) == TYPE_DICTIONARY:
			bookmarks = r.result.get("bookmarks", [])
			history = r.result.get("history", [])
			reading = r.result.get("reading", [])
			tabs = r.result.get("tabs", [])
			active = int(r.result.get("active", 0))
	if bookmarks.empty() and not f.file_exists(PATH):
		for b in DEFAULT_BOOKMARKS:
			bookmarks.append({"title": b[0], "url": b[1]})

func save():
	var f = File.new()
	if f.open(PATH, File.WRITE) == OK:
		f.store_string(JSON.print({"bookmarks": bookmarks, "history": history, "reading": reading, "tabs": tabs, "active": active}))
		f.close()

func is_bookmarked(url: String) -> bool:
	for b in bookmarks:
		if b["url"] == url:
			return true
	return false

func toggle_bookmark(title: String, url: String) -> bool:
	for i in range(bookmarks.size()):
		if bookmarks[i]["url"] == url:
			bookmarks.remove(i)
			save()
			return false
	bookmarks.append({"title": title if title != "" else url, "url": url})
	save()
	return true

func add_history(title: String, url: String):
	if url == "":
		return
	if history.size() > 0 and history[0]["url"] == url:
		history[0]["title"] = title
	else:
		history.push_front({"title": title if title != "" else url, "url": url, "t": OS.get_unix_time()})
	while history.size() > MAX_HISTORY:
		history.pop_back()
	save()

func clear_history():
	history.clear()
	save()

func in_reading(url: String) -> bool:
	for r in reading:
		if r["url"] == url:
			return true
	return false

# returns true when added, false when it was already there (then it is left alone)
func add_reading(title: String, url: String) -> bool:
	if url == "" or in_reading(url):
		return false
	reading.push_front({"title": title if title != "" else url, "url": url, "t": OS.get_unix_time(), "read": false})
	while reading.size() > 200:
		reading.pop_back()
	save()
	return true

func toggle_read(i: int):
	if i >= 0 and i < reading.size():
		reading[i]["read"] = not bool(reading[i].get("read", false))
		save()

func unread_count() -> int:
	var n = 0
	for r in reading:
		if not bool(r.get("read", false)):
			n += 1
	return n
