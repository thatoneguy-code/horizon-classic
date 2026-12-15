# Generates the v49 dock tile images (ui/v49/dock_*.png): gradient squares with the existing white glyphs.
# v49 is SHARP (small corner radius). The rounder look the user called "v50" used RADIUS = 0.24 (and bar radius 36, window bar 40).
import sys
from PIL import Image, ImageDraw
RADIUS = float(sys.argv[1]) if len(sys.argv) > 1 else 0.15
OUT = sys.argv[2] if len(sys.argv) > 2 else 'ui/v49/'
S = 96
K = 4
V = 'ui/v47/'
def tile(name, c1, c2, glyph, gs=0.54):
    big = S * K
    g = Image.new('RGBA', (big, big))
    px = g.load()
    for y in range(big):
        for x in range(big):
            t = (x + y) / (2 * big)
            px[x, y] = tuple(int(c1[i] + (c2[i] - c1[i]) * t) for i in range(3)) + (255,)
    m = Image.new('L', (big, big), 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, big - 1, big - 1], radius=int(big * RADIUS), fill=255)
    g.putalpha(m)
    gl = Image.open(glyph).convert('RGBA')
    n = int(big * gs)
    gl = gl.resize((n, n), Image.LANCZOS)
    g.alpha_composite(gl, ((big - n) // 2, (big - n) // 2))
    g.resize((S, S), Image.LANCZOS).save(OUT + name + '.png')
tile('dock_browser', (66, 140, 222), (36, 100, 200), V + 'g_globe.png')
tile('dock_store', (240, 150, 40), (222, 110, 10), V + 'g_bag.png')
tile('dock_files', (172, 92, 206), (128, 66, 190), V + 'g_folder.png')
tile('dock_camera', (240, 80, 120), (214, 52, 98), V + 'g_camera.png')
tile('dock_settings', (40, 184, 150), (20, 140, 130), V + 'g_gear.png')
tile('dock_apps', (66, 66, 66), (52, 52, 52), V + 'g_grid.png', gs=0.5)
tile('dock_events', (226, 90, 146), (160, 64, 170), V + 'g_star.png')
