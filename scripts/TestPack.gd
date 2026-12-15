extends Resource

# The Browser test suite's files (HTML, JS, media) as ONE resource, so the export carries them
# (loose files are not exported with export_filter = all_resources). Built by tools/pack_browser_tests.gd.
# Used by BrowserTestServer.gd.

export var files = {}     # "media/h264.mp4" -> PoolByteArray
export var built = ""
