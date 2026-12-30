"""v0.12 outer districts: facade atlases for the far-out apartment blocks.
One tile = 4 bays x 3 floors (bay 3.2 m, floor 3.1 m) built on the CC0 Poly Haven scans already
in game/assets/tex, with window frames, sills, balconies; plus a matching night-emission map
(random lit windows) and a ground-floor shop strip. Usage: python3 make_outer_facades.py [game_dir]
"""
import sys, random
from PIL import Image, ImageDraw, ImageFilter, ImageEnhance
G = sys.argv[1] if len(sys.argv) > 1 else "game"
T = G + "/assets/tex/"
OUT = G + "/assets/tex/outer/"
import os; os.makedirs(OUT, exist_ok=True)
BW, FH = 128, 128            # px per bay / floor
W, H = BW * 4, FH * 3
STYLES = {
    # name: base scan, tint, window kind, frame colour
    "travertine": ("painted_plaster_wall", (246, 232, 205), "arch", (120, 104, 84)),
    "brick": ("brick_4", (226, 180, 140), "rect", (70, 60, 52)),
    "plaster": ("grey_plaster", (214, 208, 198), "rect", (235, 235, 232)),
    "modern": ("concrete_tile_facade", (200, 204, 210), "band", (60, 66, 72)),
}
def base(scan, tint, w, h):
    im = Image.open(T + scan + "_diff.jpg").convert("RGB").resize((512, 512))
    tile = Image.new("RGB", (w, h))
    for y in range(0, h, 512):
        for x in range(0, w, 512):
            tile.paste(im, (x, y))
    g = tile.convert("L").convert("RGB")
    col = Image.new("RGB", (w, h), tint)
    return Image.blend(Image.composite(col, g, Image.new("L", (w, h), 170)), tile, 0.25)
random.seed(1404)
for name, (scan, tint, kind, frame) in STYLES.items():
    im = base(scan, tint, W, H)
    em = Image.new("RGB", (W, H), (0, 0, 0))
    d = ImageDraw.Draw(im); e = ImageDraw.Draw(em)
    for fl in range(3):
        y0 = fl * FH
        if kind == "band":
            # continuous glass ribbon + spandrel
            d.rectangle([0, y0 + 30, W, y0 + 112], fill=(58, 74, 90))
            for bx in range(0, W, 32):
                d.line([bx, y0 + 30, bx, y0 + 112], fill=frame, width=3)
            d.rectangle([0, y0 + 26, W, y0 + 30], fill=frame)
            for b in range(4):
                if random.random() < 0.45:
                    e.rectangle([b * BW + 4, y0 + 34, b * BW + BW - 4, y0 + 108], fill=(255, 205, 140))
            continue
        for b in range(4):
            x0 = b * BW
            wx0, wx1, wy0, wy1 = x0 + 30, x0 + 98, y0 + 30, y0 + 108
            glass = (38, 46, 56) if random.random() < 0.7 else (62, 74, 84)
            if kind == "arch":
                d.rectangle([wx0 - 6, wy0 - 6, wx1 + 6, wy1 + 4], fill=tuple(int(c * 0.92) for c in tint))
                d.pieslice([wx0, wy0 - 10, wx1, wy0 + 40], 180, 360, fill=glass)
                d.rectangle([wx0, wy0 + 14, wx1, wy1], fill=glass)
                d.line([(wx0 + wx1) // 2, wy0 - 8, (wx0 + wx1) // 2, wy1], fill=frame, width=3)
            else:
                d.rectangle([wx0 - 4, wy0 - 4, wx1 + 4, wy1 + 4], fill=frame)
                d.rectangle([wx0, wy0, wx1, wy1], fill=glass)
                d.line([(wx0 + wx1) // 2, wy0, (wx0 + wx1) // 2, wy1], fill=frame, width=3)
            # curtain in some windows
            if random.random() < 0.4:
                d.rectangle([wx0 + 2, wy0 + 2, wx0 + 20, wy1 - 2], fill=(200, 190, 170))
            # sill
            d.rectangle([wx0 - 8, wy1 + 4, wx1 + 8, wy1 + 10], fill=(232, 226, 214))
            # balcony rail on some bays
            if b in (1, 2) and kind != "arch" and fl % 2 == 0:
                for rx in range(wx0 - 10, wx1 + 12, 7):
                    d.line([rx, wy1 - 30, rx, wy1 + 4], fill=(40, 42, 46), width=2)
                d.rectangle([wx0 - 12, wy1 - 32, wx1 + 12, wy1 - 28], fill=(40, 42, 46))
            if random.random() < 0.42:
                warm = random.choice([(255, 196, 120), (255, 222, 170), (210, 225, 255)])
                if kind == "arch":
                    e.pieslice([wx0, wy0 - 10, wx1, wy0 + 40], 180, 360, fill=warm)
                    e.rectangle([wx0, wy0 + 14, wx1, wy1], fill=warm)
                else:
                    e.rectangle([wx0, wy0, wx1, wy1], fill=warm)
        # floor band / cornice line
        d.rectangle([0, y0 + FH - 4, W, y0 + FH], fill=tuple(int(c * 0.85) for c in tint))
    im = im.filter(ImageFilter.SMOOTH)
    im.save(OUT + name + "_up.jpg", quality=88)
    em.filter(ImageFilter.GaussianBlur(1.2)).save(OUT + name + "_up_em.jpg", quality=85)
# ground floor shop strip (shared): 4 bays, shutters / glass / signs
SIGN = [(20, 90, 150), (150, 30, 36), (20, 115, 64), (190, 140, 15), (90, 40, 115), (40, 40, 40)]
for v in range(2):
    im = base("concrete_floor_02", (190, 186, 180), W, FH)
    em = Image.new("RGB", (W, FH), (0, 0, 0))
    d = ImageDraw.Draw(im); e = ImageDraw.Draw(em)
    for b in range(4):
        x0 = b * BW
        sc = random.choice(SIGN)
        d.rectangle([x0 + 4, 8, x0 + BW - 4, 34], fill=sc)
        d.rectangle([x0 + 18, 18, x0 + BW - 18, 24], fill=(250, 240, 210))
        e.rectangle([x0 + 4, 8, x0 + BW - 4, 34], fill=tuple(min(255, c + 60) for c in sc))
        if random.random() < 0.3:
            for sy in range(40, 124, 6):        # rolling shutter
                d.line([x0 + 8, sy, x0 + BW - 8, sy], fill=(150, 152, 155), width=3)
        else:
            d.rectangle([x0 + 8, 40, x0 + BW - 8, 124], fill=(52, 62, 70))
            d.rectangle([x0 + 14, 70, x0 + BW - 14, 124], fill=(120, 100, 70))  # goods
            e.rectangle([x0 + 8, 40, x0 + BW - 8, 124], fill=(230, 200, 150))
        d.line([x0 + 2, 0, x0 + 2, FH], fill=(90, 90, 90), width=4)
    im.save(OUT + "shop%d.jpg" % v, quality=88)
    em.filter(ImageFilter.GaussianBlur(1.0)).save(OUT + "shop%d_em.jpg" % v, quality=85)
print("ok")
