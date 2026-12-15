# OldUI-Go v0.10 Stage N

Includes everything A to M. Store now accepts plain-http addresses on your own network, for testing your own APKs.

How to test an app you built (e.g. QuestMail) in the Store:
1. On your PC, in the folder holding the APK: `python -m http.server 8000`  (PC and headset on the same Wi-Fi).
2. On the headset create `/sdcard/OldUI-Go/store/catalog.json`:
   `{"apps":[{"id":"questmail","name":"QuestMail","category":"Productivity","developer":"you","compat":"untested","source_url":"http://192.168.X.X:8000/","apk_url":"http://192.168.X.X:8000/app-debug.apk"}]}`
   (use your PC's IP; `adb push catalog.json /sdcard/OldUI-Go/store/`)
3. Settings > Store > QuestMail > Download, then tap Install twice.
Needs storage access (see Environment diagnostics) to save the file.
