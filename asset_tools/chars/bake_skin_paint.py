"""Paints skin_face_<g>.png from the position bake of bake_skin.py (see its docstring).
Run: python3 bake_skin_paint.py male|female"""
import sys, os
import numpy as np
from PIL import Image, ImageFilter
G = sys.argv[1] if len(sys.argv) > 1 else "male"
HERE = os.path.dirname(os.path.abspath(__file__))
P = np.load("/tmp/skin_%s_pos.npy" % G)[..., :3]
L = np.load("/tmp/skin_%s_land.npy" % G, allow_pickle=True).item()
ev, hv = L["eyes"], L["head"]
cover = np.linalg.norm(P, axis=-1) > 1e-4
el, er = ev[ev[:, 0] < ev[:, 0].mean()].mean(0), ev[ev[:, 0] >= ev[:, 0].mean()].mean(0)
E = (el + er) / 2
hc = hv.mean(0)
up = np.array([0, 0, 1.0])
f = E - hc; f[2] = 0; f /= np.linalg.norm(f)
r = np.cross(f, up)
s = np.linalg.norm(er - el) / 0.064
d = P - E
u = (d @ r) / s; v = (d @ up) / s; w = (d @ f) / s
front = (w > -0.035) & (np.abs(u) < 0.09) & (v > -0.13) & (v < 0.09)
rng = np.random.default_rng(3)
N = P.shape[0]
base = np.ones((N, N, 3)) * 0.93
noise = np.asarray(Image.fromarray(np.uint8(rng.random((N, N)) * 255)).filter(ImageFilter.GaussianBlur(1.2)), np.float32) / 255
base *= (0.96 + 0.06 * noise)[..., None]
def blend(mask, col, a):
    m = (mask * a)[..., None]
    base[:] = base * (1 - m) + np.array(col) * m
def soft(x, w):
    return np.clip(1 - np.abs(x) / w, 0, 1)
au = np.abs(u)
# eye sockets (soft shade) + lash line
for sx in (-1, 1):
    eu = u - sx * 0.032
    dist = np.sqrt((eu / 1.25) ** 2 + (v - 0.002) ** 2)
    blend(front & (dist < 0.026), (0.62, 0.5, 0.48), np.clip(1 - dist / 0.026, 0, 1) * 0.35)
    ring = front & (np.abs(dist - 0.0135) < 0.0013) & (v > 0.004)
    blend(ring, (0.25, 0.17, 0.14), 0.45)
    # brows
    bu = np.abs(eu)
    bv = 0.026 + 0.004 * np.cos(np.clip(eu / 0.022, -1.6, 1.6)) - 0.003 * (sx * eu > 0.012)
    brow = front & (np.abs(v - bv) < 0.0058 - 0.0022 * np.clip(sx * eu / 0.025, 0, 1)) & (bu < 0.026) & (sx * eu > -0.022)
    blend(brow, (0.3, 0.21, 0.16), 0.55)
# nose: sides shading + nostrils
blend(front & (au < 0.018) & (v < -0.01) & (v > -0.05) & (au > 0.008), (0.7, 0.55, 0.5), soft(au - 0.013, 0.006) * 0.25)
for sx in (-1, 1):
    nd = np.hypot(u - sx * 0.009, (v + 0.046) * 1.6)
    blend(front & (nd < 0.005), (0.25, 0.14, 0.12), np.clip(1 - nd / 0.005, 0, 1) * 0.8)
# lips + mouth line
lip = np.hypot(u / 0.025, (v + 0.071) / 0.0095)
blend(front & (lip < 1.0) & (w > -0.01), (0.66, 0.38, 0.36), np.clip((1 - lip) * 2.5, 0, 1) * 0.75)
blend(front & (np.abs(v + 0.0705) < 0.0012) & (au < 0.023) & (w > -0.01), (0.3, 0.14, 0.13), 0.8)
# cheek warmth + philtrum shadow + chin shading
for sx in (-1, 1):
    cd = np.hypot(u - sx * 0.042, v + 0.035)
    blend(front & (cd < 0.03), (0.9, 0.55, 0.5), np.clip(1 - cd / 0.03, 0, 1) * 0.18)
blend(front & (au < 0.006) & (v < -0.052) & (v > -0.062), (0.7, 0.55, 0.5), 0.25)
blend(front & (v < -0.09) & (au < 0.04), (0.72, 0.6, 0.55), np.clip((-v - 0.09) / 0.03, 0, 1) * 0.2)
if G == "male":   # faint shaved-beard shadow
    jaw = front & (v < -0.05) & (au < 0.06) & ~((lip < 1.2))
    blend(jaw, (0.55, 0.52, 0.52), 0.12)
img = np.uint8(np.clip(base, 0, 1) * 255)
img[~cover] = np.uint8(np.array([0.93, 0.93, 0.93]) * 255)
out = os.path.join(HERE, "../../game/assets/chars/tex/skin_face_%s.png" % ("m" if G == "male" else "f"))
Image.fromarray(img).save(out)
print("PAINTED", out, "eye sep", round(float(np.linalg.norm(er - el)), 4), "front texels", int(front.sum()))
