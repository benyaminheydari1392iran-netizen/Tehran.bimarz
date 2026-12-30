"""Roughness + ambient-occlusion maps for every game/assets/tex/<name>_diff.jpg (v0.10).
Height is estimated from the normal map (integrated slopes) mixed with the albedo's luminance;
AO = how far a texel sits below its blurred surroundings (mortar joints, grout, cracks get dark),
roughness = per-material base + more rough in crevices and dirty/dark spots.
Run:  python3 asset_tools/textures/make_pbr_maps.py [tex_dir]"""
import sys, os, glob
import numpy as np
from PIL import Image, ImageFilter

TEX = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "../../game/assets/tex")
BASE = {"marble_01": 0.25, "blue_floor_tiles_01": 0.35, "wood_floor": 0.5, "asphalt_02": 0.85,
        "concrete_floor_02": 0.8, "brick_4": 0.88, "grey_plaster": 0.9, "painted_plaster_wall": 0.75,
        "concrete_tile_facade": 0.7, "rectangular_facade_tiles": 0.55, "rectangular_paving": 0.8}

def blur(a, r):
    im = Image.fromarray(np.uint8(np.clip(a, 0, 1) * 255))
    return np.asarray(im.filter(ImageFilter.GaussianBlur(r)), np.float32) / 255.0

for dp in sorted(glob.glob(os.path.join(TEX, "*_diff.jpg"))):
    name = os.path.basename(dp)[:-9]
    d = Image.open(dp).convert("RGB").resize((512, 512), Image.LANCZOS)
    lum = np.asarray(d.convert("L"), np.float32) / 255.0
    h = lum.copy()
    npth = os.path.join(TEX, name + "_nor_gl.jpg")
    if os.path.exists(npth):
        n = np.asarray(Image.open(npth).convert("RGB").resize((512, 512)), np.float32) / 127.5 - 1.0
        hx = np.cumsum(n[..., 0], axis=1); hx -= blur((hx - hx.min()) / (np.ptp(hx) + 1e-6), 24) * np.ptp(hx) + hx.min()
        hy = np.cumsum(n[..., 1], axis=0); hy -= blur((hy - hy.min()) / (np.ptp(hy) + 1e-6), 24) * np.ptp(hy) + hy.min()
        hn = hx + hy
        hn = (hn - hn.min()) / (np.ptp(hn) + 1e-6)
        h = 0.55 * hn + 0.45 * lum
    cav = np.clip(blur(h, 6) - h, 0, 1)
    ao = np.clip(1.0 - cav * 4.0, 0.35, 1.0)
    ao = 0.6 * ao + 0.4 * np.clip(1.0 - (blur(h, 18) - h) * 2.0, 0.4, 1.0)
    base = BASE.get(name, 0.75)
    rough = np.clip(base + cav * 1.2 + (blur(lum, 12) - lum) * 0.6, 0.05, 1.0)
    Image.fromarray(np.uint8(ao * 255)).save(os.path.join(TEX, name + "_ao.jpg"), quality=90)
    Image.fromarray(np.uint8(rough * 255)).save(os.path.join(TEX, name + "_rough.jpg"), quality=90)
    print(name, "ao %.2f" % ao.mean(), "rough %.2f" % rough.mean())
