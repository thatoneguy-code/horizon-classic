#!/usr/bin/env python3
"""Generate simple cyan dock icons for GLES2 (no emoji fonts)."""
from PIL import Image, ImageDraw
import math
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "ui", "icons")
os.makedirs(OUT, exist_ok=True)

CYAN = (0, 209, 255, 255)
WHITE = (230, 236, 245, 255)
DIM = (120, 140, 160, 220)
GREEN = (80, 220, 120, 255)
ORANGE = (255, 170, 60, 255)
RED = (255, 90, 90, 255)
TRANS = (0, 0, 0, 0)


ICON_SIZE = 28
DRAW_SIZE = 48


def save(img, name):
    if img.size[0] != ICON_SIZE:
        img = img.resize((ICON_SIZE, ICON_SIZE), Image.LANCZOS)
    path = os.path.join(OUT, name)
    img.save(path, "PNG")
    print("wrote", path)


def blank(s=DRAW_SIZE):
    return Image.new("RGBA", (s, s), TRANS)


img = blank()
d = ImageDraw.Draw(img)
for x, y in [(10, 10), (26, 10), (10, 26), (26, 26)]:
    d.rounded_rectangle([x, y, x + 12, y + 12], radius=3, fill=CYAN)
save(img, "icon_apps.png")

img = blank()
d = ImageDraw.Draw(img)
cx, cy, r = 24, 24, 14
d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=CYAN, width=5)
for ang in range(0, 360, 45):
    a = math.radians(ang)
    x1 = cx + int(math.cos(a) * 10)
    y1 = cy + int(math.sin(a) * 10)
    x2 = cx + int(math.cos(a) * 20)
    y2 = cy + int(math.sin(a) * 20)
    d.line([(x1, y1), (x2, y2)], fill=CYAN, width=5)
d.ellipse([cx - 7, cy - 7, cx + 7, cy + 7], fill=TRANS, outline=CYAN, width=3)
d.ellipse([cx - 4, cy - 4, cx + 4, cy + 4], fill=(20, 30, 40, 255))
save(img, "icon_settings.png")

img = blank()
d = ImageDraw.Draw(img)
d.rounded_rectangle([8, 18, 40, 38], radius=3, fill=CYAN)
d.rounded_rectangle([8, 14, 22, 22], radius=2, fill=CYAN)
save(img, "icon_files.png")

img = blank()
d = ImageDraw.Draw(img)
for r, w in [(18, 3), (12, 3), (6, 3)]:
    d.arc([24 - r, 28 - r, 24 + r, 28 + r], 210, 330, fill=CYAN, width=w)
d.ellipse([21, 30, 27, 36], fill=CYAN)
save(img, "icon_wifi.png")

img = blank()
d = ImageDraw.Draw(img)
for r, w in [(18, 3), (12, 3), (6, 3)]:
    d.arc([24 - r, 28 - r, 24 + r, 28 + r], 210, 330, fill=DIM, width=w)
d.ellipse([21, 30, 27, 36], fill=DIM)
d.line([(12, 12), (36, 36)], fill=RED, width=3)
save(img, "icon_wifi_off.png")

img = blank()
d = ImageDraw.Draw(img)
d.polygon([(10, 18), (18, 18), (28, 10), (28, 38), (18, 30), (10, 30)], fill=CYAN)
d.arc([28, 14, 40, 34], 300, 60, fill=CYAN, width=3)
d.arc([32, 10, 44, 38], 300, 60, fill=CYAN, width=3)
save(img, "icon_volume.png")

img = blank()
d = ImageDraw.Draw(img)
d.polygon([(10, 18), (18, 18), (28, 10), (28, 38), (18, 30), (10, 30)], fill=DIM)
d.line([(32, 16), (42, 32)], fill=RED, width=3)
d.line([(42, 16), (32, 32)], fill=RED, width=3)
save(img, "icon_volume_mute.png")


def battery(fill_color, pct=0.7, bolt=False):
    im = blank()
    dr = ImageDraw.Draw(im)
    dr.rounded_rectangle([8, 14, 36, 34], radius=3, outline=WHITE, width=2)
    dr.rectangle([36, 20, 40, 28], fill=WHITE)
    inner = [11, 17, 33, 31]
    w = int((inner[2] - inner[0]) * pct)
    if w > 0:
        dr.rounded_rectangle([inner[0], inner[1], inner[0] + w, inner[3]], radius=2, fill=fill_color)
    if bolt:
        dr.polygon([(26, 16), (20, 25), (24, 25), (22, 34), (30, 22), (25, 22)], fill=ORANGE)
    return im


save(battery(GREEN, 0.85), "icon_battery.png")
save(battery(ORANGE, 0.35), "icon_battery_low.png")
save(battery(RED, 0.15), "icon_battery_crit.png")
save(battery(GREEN, 0.7, bolt=True), "icon_battery_charge.png")

img = blank()
d = ImageDraw.Draw(img)
d.ellipse([8, 8, 40, 40], outline=CYAN, width=3)
d.line([(24, 24), (24, 14)], fill=WHITE, width=3)
d.line([(24, 24), (32, 28)], fill=WHITE, width=3)
d.ellipse([22, 22, 26, 26], fill=WHITE)
save(img, "icon_clock.png")

logo = Image.open(os.path.join(ROOT, "icon.png")).convert("RGBA").resize((40, 40), Image.LANCZOS)
logo.save(os.path.join(OUT, "app_logo.png"), "PNG")
print("wrote", os.path.join(OUT, "app_logo.png"))
print("done")
