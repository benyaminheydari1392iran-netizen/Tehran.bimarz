"""Tileable cloth-fold normal maps (v0.11) for the clothing materials: soft diagonal drape folds +
fine creases (cotton), horizontal 'whisker' creases (denim), broad soft wrinkles (leather), ribbed
(knit). Height field from domain-warped ridged sine waves -> normal map (OpenGL convention).
Run: python3 asset_tools/textures/make_fold_normals.py"""
import os, math
import numpy as np
from PIL import Image
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../game/assets/chars/tex")
N = 512
yy, xx = np.mgrid[0:N, 0:N] / N * 2 * math.pi
rng = np.random.default_rng(7)

def warp(k=2, amp=0.6):
    wx = np.zeros((N, N)); wy = np.zeros((N, N))
    for _ in range(3):
        fx, fy = rng.integers(1, k + 1, 2); ph = rng.random(2) * 6.28
        wx += np.sin(xx * fx + yy * fy + ph[0]) * amp / 3
        wy += np.cos(xx * fy - yy * fx + ph[1]) * amp / 3
    return wx, wy

def folds(dirs, sharp, fine):
    wx, wy = warp()
    h = np.zeros((N, N))
    for (fx, fy, a) in dirs:
        ph = rng.random() * 6.28
        s = np.sin((xx + wx) * fx + (yy + wy) * fy + ph)
        h += a * (1 - np.abs(s)) ** sharp
    for _ in range(fine):
        fx, fy = rng.integers(-9, 10, 2)
        if fx == 0 and fy == 0:
            continue
        h += 0.08 * np.sin(xx * fx + yy * fy + rng.random() * 6.28)
    return h

def to_normal(h, strength):
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    n = np.stack([-gx, gy, np.ones_like(h)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return np.uint8((n * 0.5 + 0.5) * 255)

maps = {
    "fold_cotton": (folds([(1, 2, 1.0), (2, -1, 0.7), (3, 1, 0.4)], 3.0, 6), 2.6),
    "fold_denim": (folds([(0, 3, 1.0), (1, 5, 0.5), (0, 7, 0.3)], 5.0, 4), 2.8),
    "fold_leather": (folds([(1, 1, 1.0), (1, -2, 0.6)], 1.6, 3), 2.0),
    "fold_knit": (folds([(16, 0, 1.0), (2, 3, 0.4)], 1.0, 2), 1.6),
}
for k, (h, st) in maps.items():
    Image.fromarray(to_normal(h, st)).save(os.path.join(OUT, k + ".png"))
    print(k)
