extends Resource

# One app package carried inside the build. Godot only exports files it knows as resources, so an .apk placed in the
# project would be left out of the export; wrapped in this resource (tools/bundle_app.gd) it travels with the app.
# StoreActions / StoreBundled copy the bytes out to /sdcard/OldUI-Go/store/<id>.apk, check them, and hand them to
# Android's own installer.

export var file_name = ""
export var bytes = PoolByteArray()
