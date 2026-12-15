# Stage Z: v50 dock tiles (ui/v50/dock_*.png). Gradient rounded squares with OldUI-Go's own white glyphs.
# Colours picked by eye from the user's Quest 1 v50 footage (dock in S01, App Library tiles in V10). Not Meta artwork.
import sys
from PIL import Image, ImageDraw
RADIUS = 0.27
OUT = sys.argv[1] if len(sys.argv) > 1 else 'ui/v50/'
S = 96
K = 4
V = 'ui/v47/'
def tile(name, c1, c2, glyph, gs=0.52):
    big = S * K
    g = Image.new('RGBA', (big, big))
    px = g.load()
    for y in range(big):
        for x in range(big):
            t = (x * 0.35 + y * 0.65) / big
            px[x, y] = tuple(int(c1[i] + (c2[i] - c1[i]) * t) for i in range(3)) + (255,)
    m = Image.new('L', (big, big), 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, big - 1, big - 1], radius=int(big * RADIUS), fill=255)
    g.putalpha(m)
    gl = Image.open(glyph).convert('RGBA')
    n = int(big * gs)
    gl = gl.resize((n, n), Image.LANCZOS)
    g.alpha_composite(gl, ((big - n) // 2, (big - n) // 2))
    g.resize((S, S), Image.LANCZOS).save(OUT + name + '.png')
tile('dock_browser', (150, 120, 235), (88, 108, 225), V + 'g_globe.png')
tile('dock_store', (246, 160, 44), (222, 112, 22), V + 'g_bag.png')
tile('dock_files', (44, 200, 196), (24, 150, 172), V + 'g_folder.png')
tile('dock_camera', (243, 105, 140), (220, 62, 100), V + 'g_camera.png')
tile('dock_settings', (52, 200, 140), (20, 150, 125), V + 'g_gear.png')
tile('dock_apps', (62, 80, 88), (52, 68, 76), V + 'g_grid.png', gs=0.46)
tile('dock_events', (240, 95, 140), (196, 70, 170), V + 'g_star.png')
