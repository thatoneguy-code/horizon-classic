# OldUI-Go v0.10 stage G: Files and Gallery upgrades

## Files (header buttons)
* **Sort**: Name / Size / Newest (cycles). Folders stay first.
* **Find**: filters the current folder by name (on-screen keyboard).
* **New folder**: asks for a name, refuses names with / or \ and names that exist.
* **Hide / Close**: minimise or close the Files window from its own header.
Already there from before: browse, Up, file kinds, sizes, APK install (with confirm), delete (with confirm, protected folders).
**Not built:** copy, move, rename, previews in Files, storage-space bar (see Settings > Storage), searching sub-folders.

## Gallery
* **Refresh** (rescans the folders), **Slideshow** (next picture every 4 s, Stop to end), **Delete** (tap twice within 6 s, removes the picture file for good).
Already there: 4 sources, pages, full-size viewer with prev/next and file info.
**Not built:** video playback (Godot 3.2.2 can't play mp4 here; videos are not listed), albums beyond the four folders, sharing, zoom.

## Tested (PC simulation)
Gallery: open via dock path, slideshow start/stop, delete confirm and delete (3 -> 2 files), refresh.
Files: tools attached, sort cycle, New folder created a real folder, Find filtered to it, bad name path, Close hides the window.
**Not tested:** controller-ray taps on the new buttons, anything on the Go, delete on real /sdcard folders.
