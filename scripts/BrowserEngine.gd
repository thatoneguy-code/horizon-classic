extends Reference

# OldUI-Go browser "reader engine": turns a web page into readable text + links for a RichTextLabel.
# Honest limits: NO JavaScript, no CSS layout, no forms, no video. It shows headings, paragraphs, lists, links, image names.
# (A real WebView needs an Android plugin; see OLDUI-GO-v0.10-stageE2-NOTES.md.)

const MAX_TEXT = 120000

static func decode_entities(s: String) -> String:
	if s.find("&") < 0:
		return s
	var map = {"&amp;": "&", "&lt;": "<", "&gt;": ">", "&quot;": "\"", "&#39;": "'", "&apos;": "'", "&nbsp;": " ", "&ndash;": "-", "&mdash;": "-", "&hellip;": "...", "&rsquo;": "'", "&lsquo;": "'", "&ldquo;": "\"", "&rdquo;": "\"", "&copy;": "(c)", "&middot;": "-", "&bull;": "*", "&raquo;": ">>", "&laquo;": "<<"}
	for k in map:
		s = s.replace(k, map[k])
	var re = RegEx.new()
	re.compile("&#(x?)([0-9a-fA-F]+);")
	for m in re.search_all(s):
		var code = m.get_string(2).hex_to_int() if m.get_string(1) != "" else int(m.get_string(2))
		if code > 31 and code < 0x2FFFF:
			s = s.replace(m.get_string(0), char(code) if code < 0x2000 or code > 0x206F else " ")
	return s

static func esc(s: String) -> String:
	return s.replace("[", "(").replace("]", ")")

# absolute URL from a link found on a page
static func resolve(base: String, href: String) -> String:
	href = href.strip_edges()
	if href == "" or href.begins_with("#") or href.begins_with("javascript:") or href.begins_with("mailto:") or href.begins_with("tel:"):
		return ""
	var scheme = "https"
	var rest = base
	if base.find("://") > 0:
		scheme = base.substr(0, base.find("://"))
		rest = base.substr(base.find("://") + 3)
	var host = rest.split("/")[0]
	var path = rest.substr(host.length())
	if href.begins_with("http://") or href.begins_with("https://"):
		return href
	if href.begins_with("//"):
		return scheme + ":" + href
	if href.begins_with("/"):
		return scheme + "://" + host + href
	var q = path.find("?")
	if q >= 0:
		path = path.substr(0, q)
	var dir = path.substr(0, path.rfind("/") + 1)
	if dir == "":
		dir = "/"
	return scheme + "://" + host + dir + href

# DuckDuckGo wraps result links; give back the real address
static func unwrap(url: String) -> String:
	var i = url.find("uddg=")
	if i >= 0 and url.find("duckduckgo.com/l/") >= 0:
		var t = url.substr(i + 5)
		var a = t.find("&")
		if a >= 0:
			t = t.substr(0, a)
		return t.percent_decode()
	return url

static func looks_like_url(t: String) -> bool:
	t = t.strip_edges()
	if t.find(" ") >= 0:
		return false
	if t.begins_with("http://") or t.begins_with("https://"):
		return true
	return t.find(".") > 0 and t.find(".") < t.length() - 1

static func normalize(input: String) -> String:
	var t = input.strip_edges()
	if t == "":
		return ""
	if t.begins_with("http://") or t.begins_with("https://"):
		return t
	if looks_like_url(t):
		var h = t.split("/")[0]
		if h.begins_with("localhost") or h.begins_with("192.168.") or h.begins_with("10.") or h.begins_with("127."):
			return "http://" + t
		return "https://" + t
	return "https://html.duckduckgo.com/html/?q=" + t.percent_encode()

static func parse(html: String, base_url: String) -> Dictionary:
	var title = ""
	var re_title = RegEx.new()
	re_title.compile("(?is)<title[^>]*>(.*?)</title>")
	var mt = re_title.search(html)
	if mt:
		title = decode_entities(mt.get_string(1)).strip_edges()
	for pat in ["(?is)<!--.*?-->", "(?is)<script.*?</script>", "(?is)<style.*?</style>", "(?is)<svg.*?</svg>", "(?is)<noscript.*?</noscript>", "(?is)<head.*?</head>", "(?s)<![^>]*>", "(?is)<template.*?</template>"]:
		var r = RegEx.new()
		r.compile(pat)
		html = r.sub(html, "", true)
	var tag = RegEx.new()
	tag.compile("(?s)<(/?)([a-zA-Z][a-zA-Z0-9]*)([^>]*)>")
	var href_re = RegEx.new()
	href_re.compile("(?is)href\\s*=\\s*(\"([^\"]*)\"|'([^']*)'|([^\\s>]+))")
	var alt_re = RegEx.new()
	alt_re.compile("(?is)alt\\s*=\\s*\"([^\"]*)\"")
	var src_re = RegEx.new()
	src_re.compile("(?is)src\\s*=\\s*(\"([^\"]*)\"|'([^']*)')")
	var out = ""
	var links = 0
	var pos = 0
	var in_a = false
	var in_pre = false
	var open_tags = []
	var images = []
	var blk = ["p", "div", "section", "article", "tr", "table", "ul", "ol", "header", "footer", "main", "nav", "form", "blockquote", "figure", "dl", "dt", "dd"]
	for m in tag.search_all(html):
		var txt = html.substr(pos, m.get_start() - pos)
		pos = m.get_end()
		if txt != "":
			txt = decode_entities(txt)
			if not in_pre:
				var ws = RegEx.new()
				ws.compile("\\s+")
				txt = ws.sub(txt, " ", true)
			out += esc(txt)
		var closing = m.get_string(1) == "/"
		var name = m.get_string(2).to_lower()
		var attrs = m.get_string(3)
		if name in ["h1", "h2", "h3", "h4", "h5", "h6"]:
			if closing:
				out += "[/b][/font]\n\n" if false else "[/b]\n\n"
			else:
				out += "\n\n[b]"
		elif name == "br":
			out += "\n"
		elif name == "li":
			if not closing:
				out += "\n  * "
		elif name in blk:
			out += "\n\n" if (closing or name in ["p", "div", "ul", "ol", "table"]) else "\n"
		elif name == "pre":
			in_pre = not closing
			out += "\n"
		elif name == "a":
			if closing:
				if in_a:
					out += "[/color][/url]"
					in_a = false
			else:
				var hm = href_re.search(attrs)
				var url = ""
				if hm:
					url = hm.get_string(2) if hm.get_string(2) != "" else (hm.get_string(3) if hm.get_string(3) != "" else hm.get_string(4))
					url = resolve(base_url, decode_entities(url))
				if url != "" and not in_a:
					url = unwrap(url)
					out += "[url=" + url.replace("]", "%5D") + "][color=#6ab0ff]"
					in_a = true
					links += 1
		elif name == "img" and not closing:
			var am = alt_re.search(attrs)
			var alt = decode_entities(am.get_string(1)).strip_edges() if am else ""
			var sm = src_re.search(attrs)
			var src = ""
			if sm:
				src = sm.get_string(2) if sm.get_string(2) != "" else sm.get_string(3)
				src = resolve(base_url, decode_entities(src))
			if src != "" and images.size() < 30 and not src.begins_with("data:"):
				images.append(src)
			if alt != "":
				out += "[i](image: " + esc(alt) + ")[/i] "
		if out.length() > MAX_TEXT:
			out += "\n\n[i](page cut: too long for the Go)[/i]"
			break
	if in_a:
		out += "[/color][/url]"
	if pos < html.length() and out.length() < MAX_TEXT:
		out += esc(decode_entities(html.substr(pos)))
	var nl = RegEx.new()
	nl.compile("\\n{3,}")
	out = nl.sub(out, "\n\n", true).strip_edges()
	return {"title": title, "bbcode": out, "links": links, "images": images}
