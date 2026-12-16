# Procedural texture generators (all <=256px). Each returns image name (cached).
import math
import numpy as np
from lib import *

def _c(name, fn):
    if name in TEXA and name in bpy.data.images: return name
    make_tex(name, fn()); return name

def wood(name='tx_wood', base='#8a5a32', dark='#5e3a1c', w=128, h=128, freq=14, seed=1):
    def f():
        n = fbm(h, w, 3, 4, seed)
        yy, xx = np.mgrid[0:h, 0:w]
        g = np.sin((xx / w * freq + n * 3.0) * math.pi) * 0.5 + 0.5
        g = g ** 3
        a = blank(h, w, hexc(base))
        a = mixc(a, hexc(dark), g * 0.7 + fbm(h, w, 16, 2, seed + 3) * 0.25)
        return a
    return _c(name, f)

def stipple(name, base, amt=0.12, w=64, h=64, seed=2):
    def f():
        a = blank(h, w, hexc(base)); n = np.random.default_rng(seed).random((h, w))
        a[..., :3] *= (1 - amt / 2 + n[..., None] * amt)
        return a
    return _c(name, f)

def fabric(name, base, w=128, h=128, seed=3, stripe=None):
    def f():
        a = blank(h, w, hexc(base))
        yy, xx = np.mgrid[0:h, 0:w]
        weave = ((xx % 4 < 2) ^ (yy % 4 < 2)).astype(float)
        a[..., :3] *= (0.92 + 0.08 * weave[..., None]) * (0.9 + 0.2 * fbm(h, w, 6, 3, seed)[..., None])
        if stripe:
            a = mixc(a, hexc(stripe), ((xx // 16) % 4 == 0).astype(float) * 0.8)
        return a
    return _c(name, f)

def leather(name, base, w=128, h=128, seed=4):
    def f():
        a = blank(h, w, hexc(base))
        n = fbm(h, w, 24, 2, seed); n2 = fbm(h, w, 4, 3, seed + 1)
        a[..., :3] *= (0.85 + 0.25 * n[..., None]) * (0.9 + 0.2 * n2[..., None])
        # stitched border
        yy, xx = np.mgrid[0:h, 0:w]
        st = (((xx == 5) | (xx == w - 6) | (yy == 5) | (yy == h - 6)) & ((xx + yy) % 6 < 3))
        a = mixc(a, hexc('#e8d6b0'), st.astype(float) * 0.9)
        return a
    return _c(name, f)

def brushed(name, base, w=64, h=64, seed=5):
    def f():
        a = blank(h, w, hexc(base)); rng = np.random.default_rng(seed)
        lines = rng.random((h, 1)) * 0.08
        a[..., :3] *= (0.96 + lines[..., None] * np.ones((1, w, 1)))
        return a
    return _c(name, f)

def rubber_rings(name, base='#1e1f22', w=32, h=64):
    def f():
        a = blank(h, w, hexc(base)); yy, xx = np.mgrid[0:h, 0:w]
        a[..., :3] *= (0.75 + 0.35 * ((yy // 4) % 2))[..., None]
        return a
    return _c(name, f)

def screen_phone(name='tx_screen_phone', seed=0, top='#3b2c8f', bot='#e2558a'):
    def f():
        h, w = 256, 128
        yy, xx = np.mgrid[0:h, 0:w]
        t = yy / h
        a = blank(h, w, (0, 0, 0))
        a[..., :3] = np.array(hexc(top)) * (1 - t[..., None]) + np.array(hexc(bot)) * t[..., None]
        a = mixc(a, (1, 0.85, 0.6), disk(h, w, 96, 70, 40) * 0.25)
        # status bar
        a = mixc(a, (1, 1, 1), ((yy > 5) & (yy < 8) & (xx > 100) & (xx < 116)).astype(float))
        text(a, "12", 10, 3, 1, (1, 1, 1))
        # clock widget
        text(a, "10", 28, 34, 4, (1, 1, 1)); text(a, "25", 28 + 50, 34, 4, (1, 1, 1))
        a[48:52, 74:78, :3] = 1; a[58:62, 74:78, :3] = 1
        cols = ['#ff5a4e', '#ffb02e', '#3ccf6e', '#2f8bff', '#a35bff', '#ff7ac0', '#20c5c5', '#f4f4f4',
                '#ffcf3e', '#4e6bff', '#ff8a3c', '#59d18c', '#e84a8a', '#3fb6ff', '#9b9b9b', '#ffd36b']
        k = 0
        for r in range(4):
            for c in range(4):
                x0 = 12 + c * 28; y0 = 110 + r * 30
                m = rrect_mask(h, w, x0, y0, x0 + 20, y0 + 20, 6)
                a = mixc(a, hexc(cols[k % len(cols)]), m.astype(float)); k += 1
                a = mixc(a, (1, 1, 1), disk(h, w, x0 + 10, y0 + 10, 4) * 0.55)
        # dock
        a = mixc(a, (1, 1, 1), rrect_mask(h, w, 8, 228, 120, 250, 10) * 0.25)
        for c in range(4):
            x0 = 16 + c * 26
            a = mixc(a, hexc(cols[c * 3 % 16]), rrect_mask(h, w, x0, 231, x0 + 16, 247, 5).astype(float))
        return a
    return _c(name, f)

def screen_wide(name='tx_screen_tv', w=256, h=144):
    def f():
        yy, xx = np.mgrid[0:h, 0:w]; t = yy / h
        a = blank(h, w, (0, 0, 0))
        sky = np.array(hexc('#ff9a52')) * (1 - t[..., None]) + np.array(hexc('#7b3fa0')) * t[..., None]
        a[..., :3] = sky
        a = mixc(a, hexc('#ffe08a'), disk(h, w, w * 0.5, h * 0.62, h * 0.2).astype(float))
        # mountain silhouette (Alborz-like, invented)
        ridge = h * 0.62 + np.sin(xx / w * 9) * 8 + np.sin(xx / w * 23 + 1) * 4 - (np.abs(xx - w * 0.35) < w * 0.15) * (w * 0.15 - np.abs(xx - w * 0.35)) * 0.5
        a = mixc(a, hexc('#3a1f4f'), (yy > ridge).astype(float))
        # tower silhouette
        tx = w * 0.72
        tower = ((np.abs(xx - tx) < 2) & (yy > h * 0.25)) | ((np.abs(xx - tx) < 7) & (np.abs(yy - h * 0.36) < 5)) | ((np.abs(xx - tx) < 4) & (yy > h * 0.55))
        a = mixc(a, hexc('#2a1440'), tower.astype(float))
        a = mixc(a, hexc('#20102e'), (yy > h * 0.85).astype(float))
        return a
    return _c(name, f)

def laptop_screen(name='tx_screen_laptop'):
    def f():
        h, w = 160, 256; yy, xx = np.mgrid[0:h, 0:w]; t = xx / w
        a = blank(h, w, (0, 0, 0))
        a[..., :3] = np.array(hexc('#0f6e8a')) * (1 - t[..., None]) + np.array(hexc('#1b2a6b')) * t[..., None]
        a = mixc(a, (1, 1, 1), ((yy > h - 12)).astype(float) * 0.25)
        # window
        a = mixc(a, hexc('#f2f2f2'), rrect_mask(h, w, 40, 20, 200, 120, 4).astype(float))
        a = mixc(a, hexc('#dc4a3e'), ((yy >= 20) & (yy < 30) & (xx >= 40) & (xx <= 200)).astype(float))
        for i in range(6):
            a = mixc(a, hexc('#9aa3ad'), ((yy >= 40 + i * 12) & (yy < 44 + i * 12) & (xx >= 50) & (xx <= 120 + (i * 37) % 60)).astype(float))
        for i in range(5):
            a = mixc(a, hexc(['#ff5a4e', '#ffb02e', '#3ccf6e', '#2f8bff', '#a35bff'][i]), rrect_mask(h, w, 70 + i * 24, h - 10, 84 + i * 24, h - 2, 3).astype(float))
        return a
    return _c(name, f)

def keyboard(name='tx_keyboard'):
    def f():
        h, w = 128, 256; a = blank(h, w, hexc('#b9bec4'))
        yy, xx = np.mgrid[0:h, 0:w]
        for r in range(5):
            for c in range(14):
                x0 = 8 + c * 17; y0 = 6 + r * 13
                if r == 4 and 3 < c < 10:
                    if c == 4:
                        a = mixc(a, hexc('#2a2c30'), rrect_mask(h, w, x0, y0, x0 + 6 * 17 + 14, y0 + 11, 2).astype(float))
                    continue
                a = mixc(a, hexc('#2a2c30'), rrect_mask(h, w, x0, y0, x0 + 14, y0 + 11, 2).astype(float))
        a = mixc(a, hexc('#a6abb1'), rrect_mask(h, w, 84, 76, 172, 122, 4).astype(float))
        return a
    return _c(name, f)

def banknote(value, col, col2, name=None):
    name = name or f'tx_note_{value}'
    def f():
        h, w = 112, 240; yy, xx = np.mgrid[0:h, 0:w]
        a = blank(h, w, hexc(col))
        # guilloche
        g = np.sin(xx / 6 + np.sin(yy / 9) * 3) * np.sin(yy / 5 + np.cos(xx / 13) * 2)
        a = mixc(a, hexc(col2), (g * 0.5 + 0.5) * 0.35)
        # border
        bd = (xx < 6) | (xx > w - 7) | (yy < 6) | (yy > h - 7)
        a = mixc(a, hexc(col2), bd.astype(float) * 0.85)
        inner = ((xx == 9) | (xx == w - 10) | (yy == 9) | (yy == h - 10)) & ~bd
        a = mixc(a, hexc(col2), inner.astype(float))
        # watermark area (left) and portrait medallion (right): invented geometric rosette
        a = mixc(a, (0.97, 0.95, 0.88), disk(h, w, 52, 56, 30).astype(float) * 0.65)
        cx, cy = 175, 54
        rr = np.hypot(xx - cx, yy - cy); th = np.arctan2(yy - cy, xx - cx)
        ros = (rr < 34) & (np.cos(th * 8) * 6 + 24 > rr)
        a = mixc(a, hexc(col2), ros.astype(float) * 0.55)
        a = mixc(a, (0.98, 0.93, 0.75), (rr < 12).astype(float))
        a = mixc(a, hexc(col2), ((rr < 12) & (np.cos(th * 6) * 4 + 7 > rr)).astype(float))
        # dome motif (mosque silhouette, invented) in watermark
        dome = (np.hypot(xx - 52, (yy - 60) * 1.2) < 16) & (yy < 60)
        base = (np.abs(xx - 52) < 20) & (yy >= 60) & (yy < 74)
        min1 = (np.abs(xx - 28) < 2) & (yy > 40) & (yy < 74)
        min2 = (np.abs(xx - 76) < 2) & (yy > 40) & (yy < 74)
        a = mixc(a, hexc(col2), (dome | base | min1 | min2).astype(float) * 0.7)
        # values: latin digits bottom right, persian digits top left
        s = f"{value:,}"
        text(a, s, w - 14 - text_w(s, 2), h - 26, 2, hexc('#1b1b1b'))
        pd = {'0': 'p0', '1': 'p1', '5': 'p5'}
        ps = [pd[c] for c in str(value // 1000)]
        text(a, ps, 16, 12, 3.4, hexc('#1b1b1b'))
        text(a, "BIMARZ", 92, 12, 2, hexc('#1b1b1b'))
        # security strip
        a = mixc(a, (0.85, 0.85, 0.9), ((xx > 118) & (xx < 123)).astype(float) * 0.7)
        return a
    return _c(name, f)

def bankcard(name='tx_card'):
    def f():
        h, w = 128, 204; yy, xx = np.mgrid[0:h, 0:w]
        a = blank(h, w, (0, 0, 0))
        t = (xx + yy * 0.6) / (w + h * 0.6)
        a[..., :3] = np.array(hexc('#dc4a3e')) * (1 - t[..., None]) + np.array(hexc('#5a1230')) * t[..., None]
        a = mixc(a, (1, 1, 1), (np.hypot(xx - 170, yy - 20) < 60).astype(float) * 0.08)
        a = mixc(a, (1, 1, 1), (np.hypot(xx - 190, yy - 40) < 40).astype(float) * 0.08)
        # chip
        a = mixc(a, hexc('#d9b45a'), rrect_mask(h, w, 20, 44, 50, 68, 4).astype(float))
        a = mixc(a, hexc('#a8843a'), (((xx == 35) | (yy == 56)) & rrect_mask(h, w, 20, 44, 50, 68, 4)).astype(float))
        # number groups as digits
        text(a, "5022 2910 1250 0012".replace(' ', ' '), 16, 82, 1.6, (1, 1, 1))
        text(a, "BIMARZ BANK", 16, 12, 1.6, hexc('#fde9b5'))
        # contactless-style arcs (generic) instead of any network logo
        rr = np.hypot(xx - 172, yy - 104)
        for r0 in (6, 11, 16):
            a = mixc(a, hexc('#fde9b5'), ((np.abs(rr - r0) < 1.3) & (xx > 172) & (np.abs(yy - 104) < (xx - 172) * 1.2)).astype(float))
        return a
    return _c(name, f)
