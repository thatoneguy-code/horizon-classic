# OldUI-Go v0.10 stage S: the Store (first real version)

Open it from Settings > Store (first tile).

## What works
* Catalog = `res/store_catalog.json` (6 starter entries) merged with your own `/sdcard/OldUI-Go/store/catalog.json` (same format; entries with the same id override). Add apps without rebuilding.
* The 8 categories (Games, Entertainment, Media, Productivity, Utilities, Browsers, Community, Classic VR), search (on-screen keyboard), a "Works on Go?" filter, app cards, detail pages.
* Compatibility labels: Works on Go (confirmed), Reported to work, Not tested, Doesn't work on Go. Only Firefox Reality is "reported" (the base project already installed that build for the Go). Everything else says **Not tested** because nobody has tested it. Nothing is labelled confirmed.
* "Developer's page" opens in the new Browser window.
* Download: https only, saved to `/sdcard/OldUI-Go/store/<id>.apk`. If the catalog entry has `sha256`, the file is checked and **deleted if it doesn't match**. No sha256 = shown as unverified.
* Install: only after you tap the install row twice (second tap within 8 s). Uses the plugin's existing `installApkFromPath`.

## What it is not (honest)
* No hosted apps, no payments, no accounts, no ratings or reviews. OldUI-Go does not sell or mirror anything.
* The 6 starter entries are real projects, but only Firefox Reality (Mozilla's GitHub release) and F-Droid have a direct download address. Others open the developer's page. I could not verify download addresses for the rest, so I did not invent them.
* Artwork: none bundled. Cards show a coloured tile with initials. Put `<id>.jpg` or `.png` in `/sdcard/OldUI-Go/store/` to show real art.
* Games, Community and Classic VR have no entries yet.
* Firefox Reality: Mozilla ended support. It still comes from Mozilla's own release page.

## Tested (PC simulation, local test server)
Catalog load (8 apps incl. 2 test entries), category switch, detail page, download, SHA-256 match -> ready, SHA-256 mismatch -> file deleted, install refused on PC with a plain message.
**Not tested:** HTTPS downloads (sandbox can't reach the internet), the real install on the Go, the confirm tap by controller, large APKs.
The install call uses the project's existing `installApkFromPath` (a "silent install via rooted local adbd"); I did not change it, and I don't know whether it works on your Go setup.

## Also in this build
Browser window (stage E2), Bubbles/Classic Home support (stage E), Lab (partly verified).
