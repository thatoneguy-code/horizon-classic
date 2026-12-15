#!/usr/bin/env python3
"""Make an OldUI-Go environment pack folder from a packed .scn.

  python make_env_pack.py my-env.scn --name "Classic Home (mine)" --description "..." --author you \
         --license "mine" --thumb screenshot.png [--id desert-trance] [--out out]

Writes  out/<id>.scn  out/<id>.json  out/<id>.jpg  (thumbnail resized to 512x288 if Pillow is installed).
Copy those three files to the headset (Downloads works) and use Settings > Personalization > Manage environments,
or put them in /sdcard/OldUI-Go/import. Reusing an existing id replaces that environment (the old one is backed up).
Make the .scn with tools/convert_environment.gd (Godot 3.2.2). The headset checks it on import.
"""
import argparse, json, os, re, shutil, sys

ap = argparse.ArgumentParser()
ap.add_argument("scn")
ap.add_argument("--id")
ap.add_argument("--name", required=True)
ap.add_argument("--description", default="")
ap.add_argument("--author", default="")
ap.add_argument("--license", default="")
ap.add_argument("--version", default="1")
ap.add_argument("--source", default="")
ap.add_argument("--thumb")
ap.add_argument("--out", default="out")
a = ap.parse_args()

eid = a.id or os.path.splitext(os.path.basename(a.scn))[0]
eid = re.sub(r"-+", "-", re.sub(r"[^a-z0-9-]", "", eid.lower().replace(" ", "-").replace("_", "-"))).strip("-")
if not eid:
    sys.exit("could not make an id from the file name; pass --id")
os.makedirs(a.out, exist_ok=True)
shutil.copyfile(a.scn, os.path.join(a.out, eid + ".scn"))
json.dump({"format": 1, "id": eid, "name": a.name, "description": a.description, "author": a.author,
           "version": a.version, "license": a.license, "source": a.source},
          open(os.path.join(a.out, eid + ".json"), "w"), indent=2)
if a.thumb:
    try:
        from PIL import Image
        im = Image.open(a.thumb).convert("RGB")
        im.thumbnail((512, 288))
        im.save(os.path.join(a.out, eid + ".jpg"), quality=85)
    except ImportError:
        ext = os.path.splitext(a.thumb)[1].lower()
        shutil.copyfile(a.thumb, os.path.join(a.out, eid + (ext if ext in (".jpg", ".png") else ".jpg")))
print("wrote", os.path.join(a.out, eid + ".*"))
