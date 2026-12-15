#!/usr/bin/env python3
"""Generate the Gallery and Browser dock tiles + glyphs (original art, drawn here)."""
from PIL import Image, ImageDraw, ImageFilter
import os
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

def tile(c1, c2, name):
    S = 72
    g = Image.new("RGBA", (S, S))
    px = g.load()
    for y in range(S):
        for x in range(S):
            t = (x + y) / (2.0 * (S - 1))
            px[x, y] = tuple(int(c1[i] + (c2[i] - c1[i]) * t) for i in range(3)) + (255,)
    m = Image.new("L", (S * 4, S * 4), 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, S * 4 - 1, S * 4 - 1], radius=16 * 4, fill=255)
    m = m.resize((S, S), Image.LANCZOS)
    g.putalpha(m)
    ring = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(ring).rounded_rectangle([0, 0, S - 1, S - 1], radius=16, outline=(255, 255, 255, 60), width=1)
    g.alpha_composite(ring)
    g.save(os.path.join(ROOT, "ui", "tiles", name))

def glyph(draw_fn, name):
    k = 4
    S = 32 * k
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    draw_fn(ImageDraw.Draw(im), k)
    im = im.resize((32, 32), Image.LANCZOS)
    im.save(os.path.join(ROOT, "ui", "icons", name))

W = (255, 255, 255, 255)

def gallery(d, k):
    d.rounded_rectangle([4 * k, 6 * k, 28 * k, 26 * k], radius=3 * k, outline=W, width=3 * k // 2 + 1)
    d.ellipse([19 * k, 10 * k, 23 * k, 14 * k], fill=W)
    d.polygon([(7 * k, 23 * k), (13 * k, 15 * k), (18 * k, 21 * k), (21 * k, 18 * k), (26 * k, 23 * k)], fill=W)

def browser(d, k):
    c = 16 * k
    d.ellipse([c - 11 * k, c - 11 * k, c + 11 * k, c + 11 * k], outline=W, width=3 * k // 2 + 1)
    d.ellipse([c - 5 * k, c - 11 * k, c + 5 * k, c + 11 * k], outline=W, width=k + 2)
    d.line([(c - 11 * k, c), (c + 11 * k, c)], fill=W, width=k + 2)

tile((236, 120, 92), (200, 60, 140), "dock_gallery.png")
tile((70, 140, 235), (110, 80, 205), "dock_browser.png")
glyph(gallery, "icon_gallery.png")
glyph(browser, "icon_browser.png")
print("ok")
