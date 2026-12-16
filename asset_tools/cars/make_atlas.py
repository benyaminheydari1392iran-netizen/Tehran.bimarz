# Builds the shared 256x256 decal atlas used by every car (plate, tread, rim, grille, livery text).
# Run with system python3 (Pillow + raqm for Persian shaping). Output: atlas.png next to this file.
from PIL import Image, ImageDraw, ImageFont
import os, math
HERE = os.path.dirname(os.path.abspath(__file__))
FB = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
FC = "/usr/share/fonts/truetype/dejavu/DejaVuSansCondensed-Bold.ttf"
def F(sz, path=FB): return ImageFont.truetype(path, sz, layout_engine=ImageFont.Layout.RAQM)
im = Image.new("RGBA", (256, 256), (40, 40, 40, 255))
d = ImageDraw.Draw(im)

def fa(xy, text, size, fill, anchor="mm", path=FB):
    d.text(xy, text, font=F(size, path), fill=fill, anchor=anchor, direction="rtl", language="fa")

# ---- Iranian-style number plate: rows 0..56 (fictional number) ----
d.rectangle([0, 0, 255, 55], fill=(250, 250, 248), outline=(20, 20, 20), width=3)
d.rectangle([3, 3, 34, 52], fill=(20, 60, 170))
for i, c in enumerate([(35, 160, 60), (255, 255, 255), (220, 30, 40)]):
    d.rectangle([8, 7 + i * 5, 29, 11 + i * 5], fill=c)
d.text((18, 32), "I.R.", font=F(9), fill="white", anchor="mm")
d.text((18, 44), "IRAN", font=F(9), fill="white", anchor="mm")
d.line([200, 3, 200, 52], fill=(20, 20, 20), width=3)
fa((228, 15), "ایران", 13, (20, 20, 20))
fa((228, 38), "۱۱", 24, (20, 20, 20))
fa((70, 30), "۲۲", 30, (20, 20, 20))
fa((112, 28), "ج", 30, (20, 20, 20))
fa((160, 30), "۳۶۵", 30, (20, 20, 20))

# ---- tyre tread: x0..128, y56..120 ----
d.rectangle([0, 56, 127, 119], fill=(28, 28, 30))
for k in range(0, 128, 16):
    d.polygon([(k, 56), (k + 6, 56), (k + 14, 88), (k + 8, 88)], fill=(12, 12, 13))
    d.polygon([(k + 8, 88), (k + 14, 88), (k + 6, 119), (k, 119)], fill=(12, 12, 13))
d.line([0, 87, 127, 87], fill=(15, 15, 15), width=2)

# ---- alloy rim face: x128..192, y56..120 (circle, centre 160,88) ----
cx, cy = 160, 88
d.rectangle([128, 56, 191, 119], fill=(30, 30, 32))
d.ellipse([cx - 31, cy - 31, cx + 31, cy + 31], fill=(45, 45, 48))
d.ellipse([cx - 29, cy - 29, cx + 29, cy + 29], fill=(190, 192, 196))
d.ellipse([cx - 24, cy - 24, cx + 24, cy + 24], fill=(25, 25, 28))
for s in range(5):
    a = s * 2 * math.pi / 5 - math.pi / 2
    pts = []
    for da, r in [(-0.22, 6), (-0.13, 27), (0.13, 27), (0.22, 6)]:
        pts.append((cx + r * math.cos(a + da), cy + r * math.sin(a + da)))
    d.polygon(pts, fill=(200, 202, 206))
d.ellipse([cx - 8, cy - 8, cx + 8, cy + 8], fill=(170, 172, 176))
d.ellipse([cx - 3, cy - 3, cx + 3, cy + 3], fill=(60, 60, 64))

# ---- grille: x192..256, y56..120 horizontal slats ----
d.rectangle([192, 56, 255, 119], fill=(15, 15, 16))
for yy in range(59, 119, 7):
    d.rectangle([194, yy, 253, yy + 2], fill=(120, 122, 128))

# ---- police door panel: x0..128 y120..168, green band with white text ----
d.rectangle([0, 120, 127, 167], fill=(18, 110, 60))
fa((64, 136), "پلیس", 24, (255, 255, 255))
d.text((64, 158), "110", font=F(14), fill=(255, 255, 255), anchor="mm")
# ---- ambulance panel: x128..256 y120..168, red text on white ----
d.rectangle([128, 120, 255, 167], fill=(250, 250, 250))
fa((192, 136), "اورژانس", 22, (210, 20, 30))
d.text((192, 158), "115", font=F(14), fill=(210, 20, 30), anchor="mm")
# ---- taxi roof sign: x0..128 y168..208 ----
d.rectangle([0, 168, 127, 207], fill=(250, 200, 20))
d.rectangle([2, 170, 125, 205], outline=(20, 20, 20), width=2)
fa((64, 188), "تاکسی", 24, (20, 20, 20))
# ---- bus side text: x128..256 y168..208 ----
d.rectangle([128, 168, 255, 207], fill=(200, 25, 35))
fa((192, 181), "اتوبوس تندرو", 14, (255, 255, 255))
fa((192, 198), "شهر تهران", 12, (255, 255, 255))
# ---- bus destination LED sign: x0..256 y208..240 ----
d.rectangle([0, 208, 255, 239], fill=(10, 10, 10))
fa((128, 224), "آزادی ◄ تهرانپارس", 18, (255, 150, 20))
# ---- small misc swatches row 240..256: headlight lens / tail lens / dashboard gauges ----
d.rectangle([0, 240, 63, 255], fill=(235, 240, 250))
d.rectangle([64, 240, 127, 255], fill=(200, 20, 25))
d.rectangle([128, 240, 191, 255], fill=(20, 20, 22))
for gx in (144, 176):
    d.ellipse([gx - 7, 241, gx + 7, 254], outline=(220, 220, 220), width=1)
    d.line([gx, 248, gx + 5, 243], fill=(255, 80, 40))
d.rectangle([192, 240, 255, 255], fill=(240, 120, 20))
im.convert("RGB").save(os.path.join(HERE, "atlas.png"))
print("atlas ok")
