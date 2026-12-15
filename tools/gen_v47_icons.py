#!/usr/bin/env python3
"""Draws the Stage Y (Quest v47 look) dock buttons and line glyphs into ui/v47/.
Everything is drawn from simple shapes here (no Meta artwork is copied); colours and proportions follow the v47
dock on the reference screenshots: rounded squares (radius ~14 % of the side) with a diagonal two-colour gradient
and a white glyph, the all-apps button a dark grey square with a 3x3 grid of small rounded squares.
usage: python3 tools/gen_v47_icons.py"""
import math, os
from PIL import Image, ImageDraw

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "ui", "v47")
os.makedirs(OUT, exist_ok=True)
SS = 4  # supersampling


def canvas(px):
    im = Image.new("RGBA", (px * SS, px * SS), (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)


def finish(im, px, name):
    im.resize((px, px), Image.LANCZOS).save(os.path.join(OUT, name))


def gradient(size, c1, c2):
    g = Image.new("RGBA", (size, size))
    px = g.load()
    for y in range(size):
        for x in range(size):
            t = (x + y) / (2.0 * (size - 1))
            px[x, y] = tuple(int(c1[i] + (c2[i] - c1[i]) * t) for i in range(3)) + (255,)
    return g


def rounded_mask(size, r):
    m = Image.new("L", (size, size), 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, size - 1, size - 1), r, fill=255)
    return m


# ---------------- glyphs, drawn in a unit box (0..1) scaled to the canvas ----------------
W = (255, 255, 255, 255)


def g_bag(d, s, o, k):
    x0, y0 = o
    d.rounded_rectangle((x0 + 0.18 * k, y0 + 0.36 * k, x0 + 0.82 * k, y0 + 0.86 * k), 0.05 * k, fill=W)
    d.arc((x0 + 0.34 * k, y0 + 0.14 * k, x0 + 0.66 * k, y0 + 0.5 * k), 180, 360, fill=W, width=int(0.07 * k))
    d.line((x0 + 0.34 * k, y0 + 0.32 * k, x0 + 0.34 * k, y0 + 0.4 * k), fill=W, width=int(0.07 * k))
    d.line((x0 + 0.66 * k, y0 + 0.32 * k, x0 + 0.66 * k, y0 + 0.4 * k), fill=W, width=int(0.07 * k))


def g_camera(d, s, o, k):
    x0, y0 = o
    d.rounded_rectangle((x0 + 0.12 * k, y0 + 0.3 * k, x0 + 0.88 * k, y0 + 0.8 * k), 0.08 * k, fill=W)
    d.polygon([(x0 + 0.36 * k, y0 + 0.3 * k), (x0 + 0.42 * k, y0 + 0.2 * k), (x0 + 0.58 * k, y0 + 0.2 * k), (x0 + 0.64 * k, y0 + 0.3 * k)], fill=W)
    d.ellipse((x0 + 0.35 * k, y0 + 0.38 * k, x0 + 0.65 * k, y0 + 0.68 * k), fill=(0, 0, 0, 0))
    d.ellipse((x0 + 0.42 * k, y0 + 0.45 * k, x0 + 0.58 * k, y0 + 0.61 * k), fill=W)


def g_folder(d, s, o, k):
    x0, y0 = o
    d.rounded_rectangle((x0 + 0.14 * k, y0 + 0.22 * k, x0 + 0.48 * k, y0 + 0.4 * k), 0.04 * k, fill=W)
    d.rounded_rectangle((x0 + 0.14 * k, y0 + 0.3 * k, x0 + 0.86 * k, y0 + 0.78 * k), 0.05 * k, fill=W)


def g_globe(d, s, o, k, color=W):
    x0, y0 = o
    w = max(1, int(0.06 * k))
    d.ellipse((x0 + 0.16 * k, y0 + 0.16 * k, x0 + 0.84 * k, y0 + 0.84 * k), outline=color, width=w)
    d.ellipse((x0 + 0.34 * k, y0 + 0.16 * k, x0 + 0.66 * k, y0 + 0.84 * k), outline=color, width=w)
    d.line((x0 + 0.16 * k, y0 + 0.5 * k, x0 + 0.84 * k, y0 + 0.5 * k), fill=color, width=w)
    d.line((x0 + 0.5 * k, y0 + 0.16 * k, x0 + 0.5 * k, y0 + 0.84 * k), fill=color, width=w)


def g_gear(d, s, o, k, color=W, hole=(0, 0, 0, 0)):
    x0, y0 = o
    cx, cy = x0 + 0.5 * k, y0 + 0.5 * k
    for i in range(8):
        a = i * math.pi / 4
        pts = []
        for da, rr in ((-0.2, 0.3), (-0.13, 0.4), (0.13, 0.4), (0.2, 0.3)):
            pts.append((cx + math.cos(a + da) * rr * k, cy + math.sin(a + da) * rr * k))
        d.polygon(pts, fill=color)
    d.ellipse((cx - 0.31 * k, cy - 0.31 * k, cx + 0.31 * k, cy + 0.31 * k), fill=color)
    d.ellipse((cx - 0.13 * k, cy - 0.13 * k, cx + 0.13 * k, cy + 0.13 * k), fill=hole)


def g_grid(d, s, o, k, color=W):
    x0, y0 = o
    c = 0.15 * k
    for r in range(3):
        for q in range(3):
            x = x0 + (0.22 + q * 0.21) * k
            y = y0 + (0.22 + r * 0.21) * k
            d.rounded_rectangle((x, y, x + c, y + c), 0.035 * k, fill=color)


def g_compass(d, s, o, k):
    x0, y0 = o
    cx, cy = x0 + 0.5 * k, y0 + 0.5 * k
    d.ellipse((cx - 0.33 * k, cy - 0.33 * k, cx + 0.33 * k, cy + 0.33 * k), fill=W)
    d.polygon([(cx, cy - 0.26 * k), (cx + 0.08 * k, cy), (cx, cy + 0.26 * k), (cx - 0.08 * k, cy)], fill=(20, 110, 190, 255))


def g_play(d, s, o, k, color=W):
    x0, y0 = o
    d.rounded_rectangle((x0 + 0.14 * k, y0 + 0.24 * k, x0 + 0.86 * k, y0 + 0.72 * k), 0.06 * k, outline=color, width=int(0.06 * k))
    d.line((x0 + 0.38 * k, y0 + 0.82 * k, x0 + 0.62 * k, y0 + 0.82 * k), fill=color, width=int(0.06 * k))
    d.polygon([(x0 + 0.44 * k, y0 + 0.37 * k), (x0 + 0.6 * k, y0 + 0.48 * k), (x0 + 0.44 * k, y0 + 0.59 * k)], fill=color)


def g_image(d, s, o, k, color=W):
    x0, y0 = o
    w = int(0.06 * k)
    d.rounded_rectangle((x0 + 0.14 * k, y0 + 0.2 * k, x0 + 0.86 * k, y0 + 0.8 * k), 0.06 * k, outline=color, width=w)
    d.polygon([(x0 + 0.2 * k, y0 + 0.74 * k), (x0 + 0.42 * k, y0 + 0.46 * k), (x0 + 0.58 * k, y0 + 0.64 * k), (x0 + 0.68 * k, y0 + 0.54 * k), (x0 + 0.8 * k, y0 + 0.74 * k)], fill=color)
    d.ellipse((x0 + 0.62 * k, y0 + 0.3 * k, x0 + 0.72 * k, y0 + 0.4 * k), fill=color)


def g_download(d, s, o, k, color=W):
    x0, y0 = o
    w = int(0.07 * k)
    d.line((x0 + 0.5 * k, y0 + 0.16 * k, x0 + 0.5 * k, y0 + 0.62 * k), fill=color, width=w)
    d.line((x0 + 0.3 * k, y0 + 0.44 * k, x0 + 0.5 * k, y0 + 0.64 * k), fill=color, width=w)
    d.line((x0 + 0.7 * k, y0 + 0.44 * k, x0 + 0.5 * k, y0 + 0.64 * k), fill=color, width=w)
    d.line((x0 + 0.18 * k, y0 + 0.82 * k, x0 + 0.82 * k, y0 + 0.82 * k), fill=color, width=w)


def g_recent(d, s, o, k, color=W):
    x0, y0 = o
    d.ellipse((x0 + 0.14 * k, y0 + 0.14 * k, x0 + 0.86 * k, y0 + 0.86 * k), fill=color)
    w = int(0.07 * k)
    hole = (0, 0, 0, 0)
    d.line((x0 + 0.5 * k, y0 + 0.28 * k, x0 + 0.5 * k, y0 + 0.52 * k), fill=hole, width=w)
    d.line((x0 + 0.5 * k, y0 + 0.52 * k, x0 + 0.66 * k, y0 + 0.62 * k), fill=hole, width=w)


def g_chevron_right(d, s, o, k, color=W):
    x0, y0 = o
    w = int(0.09 * k)
    d.line((x0 + 0.38 * k, y0 + 0.22 * k, x0 + 0.64 * k, y0 + 0.5 * k), fill=color, width=w)
    d.line((x0 + 0.64 * k, y0 + 0.5 * k, x0 + 0.38 * k, y0 + 0.78 * k), fill=color, width=w)


def g_arrow_left(d, s, o, k, color=W):
    x0, y0 = o
    w = int(0.07 * k)
    d.line((x0 + 0.2 * k, y0 + 0.5 * k, x0 + 0.82 * k, y0 + 0.5 * k), fill=color, width=w)
    d.line((x0 + 0.2 * k, y0 + 0.5 * k, x0 + 0.44 * k, y0 + 0.26 * k), fill=color, width=w)
    d.line((x0 + 0.2 * k, y0 + 0.5 * k, x0 + 0.44 * k, y0 + 0.74 * k), fill=color, width=w)


def g_arrow_right(d, s, o, k, color=W):
    x0, y0 = o
    w = int(0.07 * k)
    d.line((x0 + 0.18 * k, y0 + 0.5 * k, x0 + 0.8 * k, y0 + 0.5 * k), fill=color, width=w)
    d.line((x0 + 0.8 * k, y0 + 0.5 * k, x0 + 0.56 * k, y0 + 0.26 * k), fill=color, width=w)
    d.line((x0 + 0.8 * k, y0 + 0.5 * k, x0 + 0.56 * k, y0 + 0.74 * k), fill=color, width=w)


def g_reload(d, s, o, k, color=W):
    x0, y0 = o
    w = int(0.07 * k)
    d.arc((x0 + 0.2 * k, y0 + 0.2 * k, x0 + 0.8 * k, y0 + 0.8 * k), 30, 330, fill=color, width=w)
    d.polygon([(x0 + 0.86 * k, y0 + 0.2 * k), (x0 + 0.86 * k, y0 + 0.46 * k), (x0 + 0.62 * k, y0 + 0.36 * k)], fill=color)


def g_plus(d, s, o, k, color=W):
    x0, y0 = o
    w = int(0.07 * k)
    d.line((x0 + 0.5 * k, y0 + 0.22 * k, x0 + 0.5 * k, y0 + 0.78 * k), fill=color, width=w)
    d.line((x0 + 0.22 * k, y0 + 0.5 * k, x0 + 0.78 * k, y0 + 0.5 * k), fill=color, width=w)


def g_x(d, s, o, k, color=W):
    x0, y0 = o
    w = int(0.075 * k)
    d.line((x0 + 0.24 * k, y0 + 0.24 * k, x0 + 0.76 * k, y0 + 0.76 * k), fill=color, width=w)
    d.line((x0 + 0.76 * k, y0 + 0.24 * k, x0 + 0.24 * k, y0 + 0.76 * k), fill=color, width=w)


def g_minus(d, s, o, k, color=W):
    x0, y0 = o
    d.line((x0 + 0.24 * k, y0 + 0.5 * k, x0 + 0.76 * k, y0 + 0.5 * k), fill=color, width=int(0.075 * k))


def g_more(d, s, o, k, color=W):
    x0, y0 = o
    for i in range(3):
        cx = x0 + (0.26 + i * 0.24) * k
        d.ellipse((cx - 0.06 * k, y0 + 0.44 * k, cx + 0.06 * k, y0 + 0.56 * k), fill=color)


def g_lock(d, s, o, k, color=W):
    x0, y0 = o
    d.rounded_rectangle((x0 + 0.24 * k, y0 + 0.44 * k, x0 + 0.76 * k, y0 + 0.84 * k), 0.06 * k, fill=color)
    d.arc((x0 + 0.33 * k, y0 + 0.16 * k, x0 + 0.67 * k, y0 + 0.56 * k), 180, 360, fill=color, width=int(0.07 * k))
    d.line((x0 + 0.33 * k, y0 + 0.36 * k, x0 + 0.33 * k, y0 + 0.46 * k), fill=color, width=int(0.07 * k))
    d.line((x0 + 0.67 * k, y0 + 0.36 * k, x0 + 0.67 * k, y0 + 0.46 * k), fill=color, width=int(0.07 * k))


def g_bookmark(d, s, o, k, color=W):
    x0, y0 = o
    d.polygon([(x0 + 0.28 * k, y0 + 0.16 * k), (x0 + 0.72 * k, y0 + 0.16 * k), (x0 + 0.72 * k, y0 + 0.84 * k), (x0 + 0.5 * k, y0 + 0.66 * k), (x0 + 0.28 * k, y0 + 0.84 * k)], outline=color, width=int(0.06 * k))


def g_home(d, s, o, k, color=W):
    x0, y0 = o
    w = int(0.065 * k)
    d.line((x0 + 0.16 * k, y0 + 0.5 * k, x0 + 0.5 * k, y0 + 0.18 * k), fill=color, width=w)
    d.line((x0 + 0.5 * k, y0 + 0.18 * k, x0 + 0.84 * k, y0 + 0.5 * k), fill=color, width=w)
    d.rectangle((x0 + 0.27 * k, y0 + 0.46 * k, x0 + 0.73 * k, y0 + 0.82 * k), outline=color, width=w)


def g_star(d, s, o, k, color=W):
    x0, y0 = o
    pts = []
    for i in range(10):
        a = -math.pi / 2 + i * math.pi / 5
        r = 0.36 if i % 2 == 0 else 0.15
        pts.append((x0 + (0.5 + math.cos(a) * r) * k, y0 + (0.53 + math.sin(a) * r) * k))
    d.polygon(pts, fill=color)


def g_sort(d, s, o, k, color=W):
    x0, y0 = o
    w = int(0.065 * k)
    for i, ln in enumerate((0.62, 0.46, 0.3)):
        y = y0 + (0.3 + i * 0.2) * k
        d.line((x0 + 0.18 * k, y, x0 + (0.18 + ln) * k, y), fill=color, width=w)


def g_newfolder(d, s, o, k, color=W):
    g_folder(d, s, o, k)
    x0, y0 = o
    hole = (0, 0, 0, 0)
    w = int(0.07 * k)
    d.line((x0 + 0.5 * k, y0 + 0.42 * k, x0 + 0.5 * k, y0 + 0.68 * k), fill=hole, width=w)
    d.line((x0 + 0.37 * k, y0 + 0.55 * k, x0 + 0.63 * k, y0 + 0.55 * k), fill=hole, width=w)


def g_headset(d, s, o, k, color=W):
    x0, y0 = o
    d.rounded_rectangle((x0 + 0.12 * k, y0 + 0.3 * k, x0 + 0.88 * k, y0 + 0.72 * k), 0.14 * k, outline=color, width=int(0.065 * k))
    d.ellipse((x0 + 0.24 * k, y0 + 0.42 * k, x0 + 0.42 * k, y0 + 0.6 * k), fill=color)
    d.ellipse((x0 + 0.58 * k, y0 + 0.42 * k, x0 + 0.76 * k, y0 + 0.6 * k), fill=color)


def g_casting(d, s, o, k, color=W):
    x0, y0 = o
    w = int(0.06 * k)
    d.rounded_rectangle((x0 + 0.14 * k, y0 + 0.22 * k, x0 + 0.86 * k, y0 + 0.72 * k), 0.05 * k, outline=color, width=w)
    for r in (0.12, 0.22):
        d.arc((x0 + (0.18 - r) * k, y0 + (0.8 - r) * k, x0 + (0.18 + r) * k, y0 + (0.8 + r) * k), 270, 360, fill=color, width=w)


def g_record(d, s, o, k, color=W):
    x0, y0 = o
    d.rounded_rectangle((x0 + 0.12 * k, y0 + 0.28 * k, x0 + 0.62 * k, y0 + 0.72 * k), 0.06 * k, fill=color)
    d.polygon([(x0 + 0.66 * k, y0 + 0.44 * k), (x0 + 0.88 * k, y0 + 0.3 * k), (x0 + 0.88 * k, y0 + 0.7 * k), (x0 + 0.66 * k, y0 + 0.56 * k)], fill=color)


def g_photo(d, s, o, k, color=W):
    x0, y0 = o
    w = int(0.06 * k)
    for (ax, ay, bx, by) in ((0.16, 0.16, 0.36, 0.16), (0.16, 0.16, 0.16, 0.36), (0.84, 0.16, 0.64, 0.16), (0.84, 0.16, 0.84, 0.36),
                             (0.16, 0.84, 0.36, 0.84), (0.16, 0.84, 0.16, 0.64), (0.84, 0.84, 0.64, 0.84), (0.84, 0.84, 0.84, 0.64)):
        d.line((x0 + ax * k, y0 + ay * k, x0 + bx * k, y0 + by * k), fill=color, width=w)
    d.ellipse((x0 + 0.38 * k, y0 + 0.38 * k, x0 + 0.62 * k, y0 + 0.62 * k), fill=color)


def g_bell(d, s, o, k, color=W):
    x0, y0 = o
    d.pieslice((x0 + 0.24 * k, y0 + 0.18 * k, x0 + 0.76 * k, y0 + 0.74 * k), 180, 360, fill=color)
    d.rectangle((x0 + 0.24 * k, y0 + 0.45 * k, x0 + 0.76 * k, y0 + 0.7 * k), fill=color)
    d.polygon([(x0 + 0.24 * k, y0 + 0.66 * k), (x0 + 0.76 * k, y0 + 0.66 * k), (x0 + 0.84 * k, y0 + 0.74 * k), (x0 + 0.16 * k, y0 + 0.74 * k)], fill=color)
    d.ellipse((x0 + 0.43 * k, y0 + 0.76 * k, x0 + 0.57 * k, y0 + 0.88 * k), fill=color)


def g_keyboard(d, s, o, k, color=W):
    x0, y0 = o
    d.rounded_rectangle((x0 + 0.1 * k, y0 + 0.26 * k, x0 + 0.9 * k, y0 + 0.74 * k), 0.06 * k, fill=color)
    hole = (0, 0, 0, 0)
    for r in range(2):
        for q in range(5):
            x = x0 + (0.18 + q * 0.13) * k
            y = y0 + (0.34 + r * 0.12) * k
            d.rectangle((x, y, x + 0.07 * k, y + 0.06 * k), fill=hole)
    d.rectangle((x0 + 0.3 * k, y0 + 0.6 * k, x0 + 0.7 * k, y0 + 0.66 * k), fill=hole)


def g_link(d, s, o, k, color=W):
    x0, y0 = o
    w = int(0.065 * k)
    d.rounded_rectangle((x0 + 0.16 * k, y0 + 0.2 * k, x0 + 0.72 * k, y0 + 0.62 * k), 0.05 * k, outline=color, width=w)
    d.line((x0 + 0.3 * k, y0 + 0.74 * k, x0 + 0.58 * k, y0 + 0.74 * k), fill=color, width=w)
    for r in (0.1, 0.2):
        d.arc((x0 + (0.84 - r) * k, y0 + (0.84 - r) * k, x0 + (0.84 + r) * k, y0 + (0.84 + r) * k), 180, 270, fill=color, width=w)


def g_power(d, s, o, k, color=W):
    x0, y0 = o
    w = int(0.075 * k)
    d.arc((x0 + 0.2 * k, y0 + 0.22 * k, x0 + 0.8 * k, y0 + 0.82 * k), 300, 600, fill=color, width=w)
    d.line((x0 + 0.5 * k, y0 + 0.14 * k, x0 + 0.5 * k, y0 + 0.5 * k), fill=color, width=w)


def g_bulb(d, s, o, k, color=W):
    x0, y0 = o
    d.ellipse((x0 + 0.28 * k, y0 + 0.12 * k, x0 + 0.72 * k, y0 + 0.56 * k), fill=color)
    d.polygon([(x0 + 0.36 * k, y0 + 0.48 * k), (x0 + 0.64 * k, y0 + 0.48 * k), (x0 + 0.6 * k, y0 + 0.68 * k), (x0 + 0.4 * k, y0 + 0.68 * k)], fill=color)
    d.rounded_rectangle((x0 + 0.4 * k, y0 + 0.72 * k, x0 + 0.6 * k, y0 + 0.86 * k), 0.04 * k, fill=color)


def g_cloud(d, s, o, k, color=W):
    x0, y0 = o
    d.ellipse((x0 + 0.12 * k, y0 + 0.44 * k, x0 + 0.42 * k, y0 + 0.74 * k), fill=color)
    d.ellipse((x0 + 0.28 * k, y0 + 0.26 * k, x0 + 0.66 * k, y0 + 0.64 * k), fill=color)
    d.ellipse((x0 + 0.54 * k, y0 + 0.4 * k, x0 + 0.88 * k, y0 + 0.74 * k), fill=color)
    d.rectangle((x0 + 0.27 * k, y0 + 0.56 * k, x0 + 0.72 * k, y0 + 0.74 * k), fill=color)


def g_cube(d, s, o, k, color=W):
    x0, y0 = o
    c = (x0 + 0.5 * k, y0 + 0.5 * k)
    top = [(x0 + 0.5 * k, y0 + 0.14 * k), (x0 + 0.84 * k, y0 + 0.32 * k), (x0 + 0.5 * k, y0 + 0.5 * k), (x0 + 0.16 * k, y0 + 0.32 * k)]
    d.polygon(top, fill=color)
    d.polygon([(x0 + 0.16 * k, y0 + 0.37 * k), (x0 + 0.47 * k, y0 + 0.55 * k), (x0 + 0.47 * k, y0 + 0.88 * k), (x0 + 0.16 * k, y0 + 0.7 * k)], fill=color)
    d.polygon([(x0 + 0.84 * k, y0 + 0.37 * k), (x0 + 0.53 * k, y0 + 0.55 * k), (x0 + 0.53 * k, y0 + 0.88 * k), (x0 + 0.84 * k, y0 + 0.7 * k)], fill=color)


def g_wave(d, s, o, k, color=W):
    x0, y0 = o
    w = int(0.06 * k)
    for i, hh in enumerate((0.12, 0.26, 0.4, 0.2, 0.34, 0.16, 0.08)):
        x = x0 + (0.14 + i * 0.12) * k
        d.line((x, y0 + (0.5 - hh) * k, x, y0 + (0.5 + hh) * k), fill=color, width=w)


def g_mic(d, s, o, k, color=W):
    x0, y0 = o
    w = int(0.065 * k)
    d.rounded_rectangle((x0 + 0.38 * k, y0 + 0.12 * k, x0 + 0.62 * k, y0 + 0.6 * k), 0.12 * k, fill=color)
    d.arc((x0 + 0.26 * k, y0 + 0.3 * k, x0 + 0.74 * k, y0 + 0.72 * k), 0, 180, fill=color, width=w)
    d.line((x0 + 0.5 * k, y0 + 0.72 * k, x0 + 0.5 * k, y0 + 0.86 * k), fill=color, width=w)


def g_windows(d, s, o, k, color=W):
    x0, y0 = o
    w = int(0.06 * k)
    d.rounded_rectangle((x0 + 0.12 * k, y0 + 0.2 * k, x0 + 0.62 * k, y0 + 0.6 * k), 0.04 * k, outline=color, width=w)
    d.rounded_rectangle((x0 + 0.38 * k, y0 + 0.4 * k, x0 + 0.88 * k, y0 + 0.8 * k), 0.04 * k, fill=color)


def g_update(d, s, o, k, color=W):
    x0, y0 = o
    w = int(0.07 * k)
    d.arc((x0 + 0.16 * k, y0 + 0.16 * k, x0 + 0.84 * k, y0 + 0.84 * k), 100, 420, fill=color, width=w)
    d.polygon([(x0 + 0.1 * k, y0 + 0.4 * k), (x0 + 0.34 * k, y0 + 0.44 * k), (x0 + 0.16 * k, y0 + 0.6 * k)], fill=color)
    d.line((x0 + 0.5 * k, y0 + 0.32 * k, x0 + 0.5 * k, y0 + 0.52 * k), fill=color, width=w)
    d.line((x0 + 0.5 * k, y0 + 0.52 * k, x0 + 0.64 * k, y0 + 0.6 * k), fill=color, width=w)


def g_input(d, s, o, k, color=W):
    x0, y0 = o
    d.rounded_rectangle((x0 + 0.36 * k, y0 + 0.12 * k, x0 + 0.64 * k, y0 + 0.88 * k), 0.14 * k, outline=color, width=int(0.06 * k))
    d.ellipse((x0 + 0.44 * k, y0 + 0.24 * k, x0 + 0.56 * k, y0 + 0.36 * k), fill=color)
    d.ellipse((x0 + 0.44 * k, y0 + 0.44 * k, x0 + 0.56 * k, y0 + 0.56 * k), fill=color)


def g_volume(d, s, o, k, color=W):
    x0, y0 = o
    d.polygon([(x0 + 0.14 * k, y0 + 0.38 * k), (x0 + 0.3 * k, y0 + 0.38 * k), (x0 + 0.5 * k, y0 + 0.2 * k), (x0 + 0.5 * k, y0 + 0.8 * k), (x0 + 0.3 * k, y0 + 0.62 * k), (x0 + 0.14 * k, y0 + 0.62 * k)], fill=color)
    w = int(0.06 * k)
    d.arc((x0 + 0.42 * k, y0 + 0.34 * k, x0 + 0.68 * k, y0 + 0.66 * k), 300, 60, fill=color, width=w)
    d.arc((x0 + 0.42 * k, y0 + 0.22 * k, x0 + 0.84 * k, y0 + 0.78 * k), 300, 60, fill=color, width=w)


def g_sun(d, s, o, k, color=W):
    x0, y0 = o
    cx, cy = x0 + 0.5 * k, y0 + 0.5 * k
    d.ellipse((cx - 0.16 * k, cy - 0.16 * k, cx + 0.16 * k, cy + 0.16 * k), fill=color)
    w = int(0.06 * k)
    for i in range(8):
        a = i * math.pi / 4
        d.line((cx + math.cos(a) * 0.25 * k, cy + math.sin(a) * 0.25 * k, cx + math.cos(a) * 0.36 * k, cy + math.sin(a) * 0.36 * k), fill=color, width=w)


def g_moon(d, s, o, k, color=W):
    x0, y0 = o
    d.ellipse((x0 + 0.18 * k, y0 + 0.18 * k, x0 + 0.82 * k, y0 + 0.82 * k), fill=color)
    d.ellipse((x0 + 0.38 * k, y0 + 0.08 * k, x0 + 0.94 * k, y0 + 0.64 * k), fill=(0, 0, 0, 0))


def g_recenter(d, s, o, k, color=W):
    x0, y0 = o
    w = int(0.06 * k)
    d.ellipse((x0 + 0.22 * k, y0 + 0.22 * k, x0 + 0.78 * k, y0 + 0.78 * k), outline=color, width=w)
    d.ellipse((x0 + 0.42 * k, y0 + 0.42 * k, x0 + 0.58 * k, y0 + 0.58 * k), fill=color)
    for (ax, ay, bx, by) in ((0.5, 0.06, 0.5, 0.2), (0.5, 0.8, 0.5, 0.94), (0.06, 0.5, 0.2, 0.5), (0.8, 0.5, 0.94, 0.5)):
        d.line((x0 + ax * k, y0 + ay * k, x0 + bx * k, y0 + by * k), fill=color, width=w)


def glyph(name, fn, px=64):
    im, d = canvas(px)
    k = px * SS
    fn(d, k, (0, 0), k)
    finish(im, px, name)


def dock_button(name, c1, c2, fn, px=128):
    size = px * SS
    base = gradient(size, c1, c2)
    im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    im.paste(base, (0, 0), rounded_mask(size, int(size * 0.16)))
    gl = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(gl)
    k = int(size * 0.62)
    fn(d, k, (int(size * 0.19), int(size * 0.19)), k)
    im.alpha_composite(gl)
    im.resize((px, px), Image.LANCZOS).save(os.path.join(OUT, name))


def grey_button(name, fn, px=128, col=(58, 58, 58)):
    size = px * SS
    im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    ImageDraw.Draw(im).rounded_rectangle((0, 0, size - 1, size - 1), int(size * 0.16), fill=col + (255,))
    gl = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(gl)
    k = int(size * 0.56)
    fn(d, k, (int(size * 0.22), int(size * 0.22)), k)
    im.alpha_composite(gl)
    im.resize((px, px), Image.LANCZOS).save(os.path.join(OUT, name))


if __name__ == "__main__":
    # dock: the v47 system buttons (colours from the reference dock) + OldUI-Go's own apps in the same style
    dock_button("dock_store.png", (246, 152, 30), (229, 92, 12), g_bag)
    dock_button("dock_camera.png", (244, 96, 126), (226, 32, 84), g_camera)
    dock_button("dock_files.png", (38, 156, 232), (22, 102, 206), g_folder)
    dock_button("dock_browser.png", (88, 110, 240), (60, 66, 196), g_globe)
    dock_button("dock_settings.png", (52, 196, 140), (22, 150, 120), g_gear)
    dock_button("dock_explore.png", (34, 150, 226), (10, 104, 186), g_compass)
    grey_button("dock_apps.png", g_grid)
    for name, fn in (("g_bag", g_bag), ("g_camera", g_camera), ("g_folder", g_folder), ("g_globe", g_globe), ("g_gear", g_gear),
                     ("g_grid", g_grid), ("g_play", g_play), ("g_image", g_image), ("g_download", g_download),
                     ("g_recent", g_recent), ("g_chevron_right", g_chevron_right), ("g_arrow_left", g_arrow_left),
                     ("g_arrow_right", g_arrow_right), ("g_reload", g_reload), ("g_plus", g_plus), ("g_x", g_x),
                     ("g_minus", g_minus), ("g_more", g_more), ("g_lock", g_lock), ("g_bookmark", g_bookmark),
                     ("g_home", g_home), ("g_star", g_star), ("g_sort", g_sort), ("g_newfolder", g_newfolder),
                     ("g_headset", g_headset), ("g_casting", g_casting), ("g_record", g_record), ("g_photo", g_photo),
                     ("g_bell", g_bell), ("g_keyboard", g_keyboard), ("g_link", g_link), ("g_power", g_power),
                     ("g_bulb", g_bulb), ("g_cloud", g_cloud), ("g_cube", g_cube), ("g_wave", g_wave), ("g_mic", g_mic),
                     ("g_windows", g_windows), ("g_update", g_update), ("g_input", g_input), ("g_volume", g_volume),
                     ("g_sun", g_sun), ("g_moon", g_moon), ("g_recenter", g_recenter)):
        glyph(name + ".png", fn)
    print("wrote", len(os.listdir(OUT)), "files to", OUT)
