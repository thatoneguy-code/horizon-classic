#!/usr/bin/env python3
"""Stage YX.2: checks every link in res/store_catalog.json from YOUR computer (the build machine can't reach every site).

  python tools/store_link_audit.py                 check all apps (page links and download links)
  python tools/store_link_audit.py --only vlc      one catalog id
  python tools/store_link_audit.py --sha           also download each apk_url fully and compare size / SHA-256 / APK manifest
  python tools/store_link_audit.py --write         write the result into the catalog's "source_check" fields

It sends only ordinary GET requests (the first byte for a plain check), follows redirects, and never installs anything.
Plain stdlib Python 3, no packages needed. Exit code 1 if any link is broken."""
import argparse, hashlib, json, os, sys, urllib.request, urllib.error, zipfile, io, datetime

CAT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "res", "store_catalog.json")
UA = {"User-Agent": "OldUI-Go-link-audit/1.0"}

def get(url, rng=None, limit=None):
    h = dict(UA)
    if rng:
        h["Range"] = rng
    req = urllib.request.Request(url, headers=h)
    with urllib.request.urlopen(req, timeout=30) as r:
        data = r.read(limit) if limit else r.read()
        return r.status, dict(r.headers), r.geturl(), data

def check_page(url):
    try:
        st, hd, final, _ = get(url, limit=2048)
        return True, "HTTP %d, %s" % (st, final.split("/")[2])
    except urllib.error.HTTPError as e:
        return False, "HTTP %d" % e.code
    except Exception as e:
        return False, type(e).__name__ + ": " + str(e)[:80]

def check_file(url, want_size, want_sha, full):
    try:
        if not full:
            st, hd, final, _ = get(url, rng="bytes=0-0", limit=1)
            total = hd.get("Content-Range", "").split("/")[-1] or hd.get("Content-Length", "?")
            note = "HTTP %d, size %s bytes, %s" % (st, total, hd.get("Content-Type", "?"))
            if want_size and total.isdigit() and int(total) != int(want_size):
                return False, note + " (catalog says %s)" % want_size
            return True, note
        st, hd, final, data = get(url)
        sha = hashlib.sha256(data).hexdigest()
        notes = ["%d bytes" % len(data), "sha256 " + sha]
        ok = True
        try:
            z = zipfile.ZipFile(io.BytesIO(data))
            bad = z.testzip()
            if "AndroidManifest.xml" not in z.namelist():
                ok = False; notes.append("NO AndroidManifest.xml")
            if bad:
                ok = False; notes.append("corrupt entry " + bad)
        except zipfile.BadZipFile:
            ok = False; notes.append("NOT a zip/APK")
        if want_size and len(data) != int(want_size):
            ok = False; notes.append("size differs from catalog (%s)" % want_size)
        if want_sha and sha != want_sha.lower():
            ok = False; notes.append("SHA-256 differs from catalog")
        return ok, ", ".join(notes), sha, len(data)
    except urllib.error.HTTPError as e:
        return False, "HTTP %d" % e.code
    except Exception as e:
        return False, type(e).__name__ + ": " + str(e)[:80]

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--only"); ap.add_argument("--sha", action="store_true"); ap.add_argument("--write", action="store_true")
    a = ap.parse_args()
    cat = json.load(open(CAT))
    bad = 0
    for app in cat["apps"]:
        if a.only and app["id"] != a.only:
            continue
        src, apk = app.get("source_url", ""), app.get("apk_url", "")
        if not src and not apk:
            continue
        print("== %s (%s)" % (app["name"], app["id"]))
        status = None
        if src:
            ok, note = check_page(src)
            print("   page:  %-6s %s  %s" % ("OK" if ok else "BROKEN", note, src))
            status = "page_listed" if ok else "broken"
            bad += 0 if ok else 1
        if apk:
            res = check_file(apk, app.get("size_bytes"), app.get("sha256"), a.sha)
            ok, note = res[0], res[1]
            print("   file:  %-6s %s  %s" % ("OK" if ok else "BROKEN", note, apk))
            bad += 0 if ok else 1
            if ok and a.sha:
                status = "verified"
            elif not ok:
                status = "broken"
            elif status == "page_listed":
                status = "page_listed"
        if a.write and status and not (status != "broken" and app.get("source_check", {}).get("status") == "verified" and not a.sha):
            app["source_check"] = {"status": status, "how": "store_link_audit.py" + (" --sha" if a.sha else ""), "date": datetime.date.today().isoformat()}
    if a.write:
        json.dump(cat, open(CAT, "w"), indent=2)
        print("wrote", CAT, "- now run: python tools/gen_store_catalog.py")
    print("\n%d broken link(s)" % bad)
    sys.exit(1 if bad else 0)

main()
