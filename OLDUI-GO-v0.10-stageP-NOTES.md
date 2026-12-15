# Stage P notes

Supersedes J-O. Install: copy over, import, re-export APK, `adb install -r`. About should say 0.10-stageP.

New: Files > More > Copy now works on folders. Tested on the PC rig: nested tree with an empty folder and a 3 MB file copied identically (recursive diff), second paste named "proj 2", rollback helper remove_tree removed a copy.

Not tested: the failure/rollback path under a real full disk, the cross-volume folder move (the rig only has one volume), and anything on the Go (Android storage permission applies here too).
