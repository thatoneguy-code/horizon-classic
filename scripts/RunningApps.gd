extends Reference

# Horizon Classic: which apps the launcher has SEEN open. Android doesn't tell a launcher what is running, so this only holds the
# apps that were in front when the Meta button was pressed (the card for them was shown) and have not been quit from the card since.
# It lives in memory only: after the launcher restarts nothing is assumed. The dock draws a small bar under these icons, and
# tapping one opens the Resume / Quit card instead of starting the app again.

var seen = {}

func mark(pkg: String):
	if pkg != "" and not seen.has(pkg):
		seen[pkg] = OS.get_unix_time()

func clear(pkg: String):
	seen.erase(pkg)

func is_running(pkg: String) -> bool:
	return seen.has(pkg)
