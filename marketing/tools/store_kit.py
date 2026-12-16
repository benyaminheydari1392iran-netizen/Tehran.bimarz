#!/usr/bin/env python3
"""Builds the store kit images from fresh Godot renders (stills dir)."""
import os, sys
from PIL import Image, ImageDraw, ImageFont, ImageFilter

FONT_B = "/workspace/work/teaser_proj/assets/fonts/Vazirmatn-Bold.ttf"
FONT_R = "/workspace/work/teaser_proj/assets/fonts/Vazirmatn-Regular.ttf"
STILLS = "/tmp/teaser_frames/stills/"
OUT = "/workspace/output/store_listing/"
RED = (196, 58, 48); DARK = (40, 14, 12); CREAM = (253, 233, 181); GOLD = (240, 182, 60)

def font(path, size):
    return ImageFont.truetype(path, size, layout_engine=ImageFont.Layout.RAQM)

def fa_text(d, xy, text, f, fill, anchor="mm", shadow=True):
    if shadow:
        d.text((xy[0] + 3, xy[1] + 4), text, font=f, fill=(0, 0, 0, 160), anchor=anchor, direction="rtl")
    d.text(xy, text, font=f, fill=fill, anchor=anchor, direction="rtl")

# (still name, output name, caption)
SHOTS = [
    ("s3_bus", "01_bus_station", "از ایستگاه اتوبوس، زندگی‌ات را شروع کن"),
    ("s3b_street", "02_street", "محلهٔ چنار؛ خیابان‌ها و مغازه‌های تهران"),
    ("s4b_door", "03_cars", "ماشین بخر، در را باز کن و رانندگی کن"),
    ("s2_creator", "04_character_creator", "شخصیتت را بساز؛ از روسری تا لباس شغلی"),
    ("s5_super", "05_supermarket", "خرید از سوپرمارکت و لباس‌فروشی"),
    ("s5c_fridge", "06_kitchen", "آشپزخانه: یخچال، نان و توستر"),
    ("s6_phone", "07_phone_snap", "با اپ اسنپ مسافر سوار کن و پول دربیاور"),
    ("s7b_wanted", "08_police", "خلاف کنی، پلیس دنبالت می‌آید"),
]

def screenshots():
    os.makedirs(OUT + "screenshots", exist_ok=True)
    os.makedirs(OUT + "promo", exist_ok=True)
    fcap = font(FONT_B, 76)
    ftag = font(FONT_B, 40)
    for src, name, cap in SHOTS:
        p = STILLS + src + ".png"
        if not os.path.exists(p):
            print("MISSING", p); continue
        im = Image.open(p).convert("RGB")
        assert im.size == (1920, 1080), im.size
        im.save(OUT + "screenshots/" + name + ".png", optimize=True)
        # framed promo: red frame, caption band on top, shot inset below
        W, H = 1920, 1080
        bg = Image.new("RGB", (W, H), RED)
        g = Image.new("L", (1, H))
        for y in range(H):
            g.putpixel((0, y), int(255 * (y / H) ** 1.2))
        bg = Image.composite(Image.new("RGB", (W, H), DARK), bg, g.resize((W, H)))
        iw, ih = 1488, 837  # 16:9 inset
        shot = im.resize((iw, ih), Image.LANCZOS)
        x0, y0 = (W - iw) // 2, H - ih - 40
        sh = Image.new("RGBA", (iw + 60, ih + 60), (0, 0, 0, 0))
        ImageDraw.Draw(sh).rounded_rectangle((30, 30, iw + 30, ih + 30), 28, fill=(0, 0, 0, 170))
        sh = sh.filter(ImageFilter.GaussianBlur(16))
        bg.paste(sh, (x0 - 30, y0 - 22), sh)
        mask = Image.new("L", (iw, ih), 0)
        ImageDraw.Draw(mask).rounded_rectangle((0, 0, iw - 1, ih - 1), 26, fill=255)
        bg.paste(shot, (x0, y0), mask)
        d = ImageDraw.Draw(bg, "RGBA")
        d.rounded_rectangle((x0 - 4, y0 - 4, x0 + iw + 3, y0 + ih + 3), 30, outline=CREAM + (200,), width=4)
        fa_text(d, (W // 2, 100), cap, fcap, CREAM)
        fa_text(d, (W - 60, 52), "تهران بی‌مرز", ftag, GOLD, anchor="rm", shadow=False)
        bg.save(OUT + "promo/" + name + ".png", optimize=True)
        print("ok", name)

def feature_graphic():
    src = STILLS + "s8_title_bg.png"
    if not os.path.exists(src):
        src = STILLS + "s2b_aerial.png"
    im = Image.open(src).convert("RGB")
    W, H = 1024, 500
    # cover-crop
    s = max(W / im.width, H / im.height)
    im = im.resize((int(im.width * s + 0.5), int(im.height * s + 0.5)), Image.LANCZOS)
    l, t = (im.width - W) // 2, (im.height - H) // 2
    im = im.crop((l, t, l + W, t + H))
    ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    for x in range(W):
        a = int(200 * max(0.0, 1 - abs(x - W / 2) / (W * 0.62)))
        od.line([(x, 0), (x, H)], fill=(60, 14, 10, a))
    im = Image.alpha_composite(im.convert("RGBA"), ov)
    d = ImageDraw.Draw(im, "RGBA")
    fa_text(d, (W // 2, 215), "تهران بی‌مرز", font(FONT_B, 132), CREAM)
    fa_text(d, (W // 2, 340), "زندگی، رانندگی و کار در محله‌ای از تهران", font(FONT_R, 40), (255, 240, 225))
    im.convert("RGB").save(OUT + "feature_graphic_1024x500.png", optimize=True)

def icon():
    S = 512
    im = Image.new("RGB", (S, S), RED)
    d = ImageDraw.Draw(im, "RGBA")
    for y in range(S):  # sunset gradient
        k = y / S
        c = tuple(int(a * (1 - k) + b * k) for a, b in zip((236, 112, 74), (120, 24, 20)))
        d.line([(0, y), (S, y)], fill=c)
    d.ellipse((150, 80, 362, 292), fill=(253, 210, 120, 255))  # sun
    d.polygon([(0, 330), (90, 250), (170, 300), (260, 215), (350, 290), (430, 240), (512, 300), (512, 512), (0, 512)], fill=(150, 40, 34))  # Alborz
    d.polygon([(250, 232), (260, 215), (272, 232)], fill=(250, 240, 230))  # snow cap
    sil = (52, 14, 12)
    # Milad tower
    cx = 360
    d.rectangle((cx - 7, 150, cx + 7, 470), fill=sil)
    d.polygon([(cx - 36, 250), (cx + 36, 250), (cx + 26, 285), (cx - 26, 285)], fill=sil)
    d.rectangle((cx - 2, 70, cx + 2, 150), fill=sil)
    d.polygon([(cx - 30, 470), (cx + 30, 470), (cx + 8, 420), (cx - 8, 420)], fill=sil)
    # Azadi tower (stylised)
    ax, base = 150, 470
    d.polygon([(ax - 90, base), (ax - 30, 300), (ax - 18, 262), (ax + 18, 262), (ax + 30, 300), (ax + 90, base)], fill=sil)
    d.ellipse((ax - 30, 380, ax + 30, 480), fill=(236, 140, 90))  # arch opening
    d.rectangle((ax - 30, 430, ax + 30, base), fill=(236, 140, 90))
    # city blocks
    for x, w, h in [(0, 40, 90), (215, 40, 70), (255, 30, 110), (395, 45, 95), (440, 72, 60)]:
        d.rectangle((x, base - h, x + w, S), fill=sil)
    d.rectangle((0, base - 2, S, S), fill=sil)
    fa_text(d, (S // 2, 482), "تهران", font(FONT_B, 70), CREAM, anchor="ms")
    im.save(OUT + "icon_512.png", optimize=True)

if __name__ == "__main__":
    what = sys.argv[1:] or ["shots", "feature", "icon"]
    if "shots" in what: screenshots()
    if "feature" in what: feature_graphic()
    if "icon" in what: icon()
