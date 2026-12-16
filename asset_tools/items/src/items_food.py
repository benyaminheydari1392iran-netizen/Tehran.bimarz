# Iranian food & drinks. Origins at bottom centre. All brand names invented.
from lib import *
import tex

def T(name, fn):
    return tex._c(name, fn)

def spots(a, h, w, n, rmin, rmax, col, seed, alpha=1.0):
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:h, 0:w]
    for _ in range(n):
        cx, cy, r = rng.random() * w, rng.random() * h, rmin + rng.random() * (rmax - rmin)
        a = mixc(a, hexc(col), (((xx - cx) ** 2 + (yy - cy) ** 2) < r * r).astype(float) * alpha)
    return a

def superell(n=4, jitter=0.0, seed=0):
    rng = np.random.default_rng(seed); ph = rng.random(4) * 6
    def f(t):
        c, s = abs(math.cos(t)), abs(math.sin(t))
        r = 1.0 / ((c ** n + s ** n) ** (1.0 / n))
        return r * (1 + jitter * (math.sin(3 * t + ph[0]) * 0.6 + math.sin(7 * t + ph[1]) * 0.4))
    return f

def half_ell(rx, ry, rz, u=16, v=8):
    bm = bm_sphere(1.0, u, v)
    bmesh.ops.delete(bm, geom=[vv for vv in bm.verts if vv.co.z < -1e-4], context='VERTS')
    edge = [e for e in bm.edges if e.is_boundary]
    bmesh.ops.holes_fill(bm, edges=edge, sides=0)
    bmesh.ops.scale(bm, vec=(rx, ry, rz), verts=bm.verts)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm

def label_tex(name, bg, band, word, wcol, deco=None):
    def f():
        h, w = 64, 256; a = blank(h, w, hexc(bg))
        yy, xx = np.mgrid[0:h, 0:w]
        a = mixc(a, hexc(band), ((yy < 10) | (yy > h - 11)).astype(float))
        for rep in (0, 128):
            text(a, word, rep + 64 - text_w(word, 2.6) / 2, 22, 2.6, hexc(wcol))
            if deco: deco(a, rep, xx, yy)
        return a
    return T(name, f)

# ------------------------------------------------------------------ breads
def sangak():
    def f():
        h, w = 256, 128; a = blank(h, w, hexc('#c99459'))
        a = mixc(a, hexc('#e3b67a'), fbm(h, w, 6, 3, 1) * 0.8)
        a = spots(a, h, w, 140, 2.5, 5.5, '#8a5326', 3, 0.75)  # pebble dimples
        a = spots(a, h, w, 90, 1.5, 3.0, '#5e3415', 4, 0.6)
        a = spots(a, h, w, 60, 1, 2, '#f2d29a', 5, 0.7)
        return a
    T('tx_sangak', f)
    m = mat('sangak', '#c99459', rough=0.85, tex='tx_sangak')
    group('body')
    rng = np.random.default_rng(2)
    top = lambda x, y, rr: 0.008 + 0.006 * (1 - rr ** 3) + 0.0025 * math.sin(x * 60) * math.sin(y * 45)
    add(bm_grid_blob(0.34, 0.72, top, superell(5, 0.05, 2), nr=7, ns=32), m, uv='z', smooth=True)
    ro = assemble('food_sangak')
    finish('food_sangak', 'food', ro, [], notes="sangak flatbread ~72x34cm, pebble-dimpled texture", view=(-25, 40))

def barbari():
    def f():
        h, w = 256, 128; yy, xx = np.mgrid[0:h, 0:w]
        a = blank(h, w, hexc('#d79a4a'))
        a = mixc(a, hexc('#b06a26'), fbm(h, w, 5, 3, 7) * 0.7)
        grooves = (np.abs(np.sin(xx / w * math.pi * 6)) < 0.25).astype(float) * (np.abs(yy - h / 2) < h * 0.44)
        a = mixc(a, hexc('#7a3e14'), grooves * 0.8)
        a = spots(a, h, w, 260, 0.6, 1.3, '#f6e6c2', 8, 0.9)  # sesame
        return a
    T('tx_barbari', f)
    m = mat('barbari', '#d79a4a', rough=0.75, tex='tx_barbari')
    group('body')
    W, L = 0.24, 0.62
    def top(x, y, rr):
        base = 0.012 + 0.02 * (1 - rr ** 2.5)
        return base - 0.004 * max(0.0, math.cos(x / W * math.pi * 12)) * (1 - rr ** 4)
    add(bm_grid_blob(W, L, top, superell(3.0, 0.02, 4), nr=8, ns=48), m, uv='z', smooth=True)
    ro = assemble('food_barbari')
    finish('food_barbari', 'food', ro, [], notes="barbari bread ~62x24cm with long grooves and sesame", view=(-25, 40))

def lavash():
    def f():
        h, w = 128, 192; a = blank(h, w, hexc('#f1e2bf'))
        a = mixc(a, hexc('#e4cc98'), fbm(h, w, 8, 3, 9) * 0.6)
        a = spots(a, h, w, 120, 1.5, 4.0, '#c99a5a', 10, 0.55)
        a = spots(a, h, w, 40, 1, 2.0, '#8a5a2a', 11, 0.5)
        return a
    T('tx_lavash', f)
    m = mat('lavash', '#f1e2bf', rough=0.9, tex='tx_lavash')
    group('body')
    top = lambda x, y, rr: 0.003 + 0.006 * math.sin(x * 14 + 1) * math.sin(y * 9) * rr
    add(bm_grid_blob(0.6, 0.42, top, superell(6, 0.03, 6), nr=6, ns=32), m, uv='z', smooth=True)
    ro = assemble('food_lavash')
    finish('food_lavash', 'food', ro, [], notes="lavash thin flatbread ~60x42cm", view=(-25, 45))

# ------------------------------------------------------------------ plates
def kebab_plate():
    def rice():
        h = w = 128; yy, xx = np.mgrid[0:h, 0:w]
        a = blank(h, w, hexc('#f6f1e4'))
        n = np.random.default_rng(1).random((h, w))
        a[..., :3] *= (0.9 + 0.1 * n)[..., None]
        ang = np.random.default_rng(2).random((h, w))
        a = mixc(a, hexc('#ffffff'), (n > 0.8).astype(float) * 0.6)
        r = np.hypot(xx - 64, yy - 64)
        sf = (r < 30 + 6 * np.sin(np.arctan2(yy - 64, xx - 64) * 5)).astype(float)
        a = mixc(a, hexc('#f2a51c'), sf * (0.75 + 0.25 * n))
        return a
    def kebab():
        h, w = 64, 128; yy, xx = np.mgrid[0:h, 0:w]
        a = blank(h, w, hexc('#7a3d1c'))
        a = mixc(a, hexc('#a65a2a'), fbm(h, w, 8, 3, 3) * 0.8)
        a = mixc(a, hexc('#3a1a0a'), ((xx % 21) < 3).astype(float) * 0.7)
        a = spots(a, h, w, 30, 1, 2, '#d08a4a', 5, 0.5)
        return a
    def tomato():
        h = w = 64; a = blank(h, w, hexc('#c8321f'))
        a = mixc(a, hexc('#2a120a'), (fbm(h, w, 5, 3, 4) > 0.62).astype(float) * 0.85)
        a = mixc(a, hexc('#ff6a4a'), (fbm(h, w, 7, 2, 5) > 0.66).astype(float) * 0.4)
        return a
    T('tx_rice', rice); T('tx_kebab', kebab); T('tx_tomato_grill', tomato)
    group('body')
    add(bm_lathe([(0.0, 0.0), (0.09, 0.0), (0.095, 0.006), (0.13, 0.012), (0.17, 0.024), (0.172, 0.028), (0.168, 0.028), (0.12, 0.016), (0.0, 0.012)], 32),
        mat('platter', '#f4f2ee', rough=0.15), scale=(1.35, 1, 1), smooth=True)
    add(bm_torus(0.158, 0.0018, 32, 4), mat('platter_rim', '#2f6fa8', 0.2), scale=(1.35, 1, 0.4), loc=(0, 0, 0.026))
    r = bm_lathe([(0.0, 0.0), (0.085, 0.0), (0.08, 0.02), (0.06, 0.04), (0.03, 0.052), (0.0, 0.055)], 20,
                 rfun=lambda rr, hh, t: rr * (1 + 0.04 * math.sin(t * 5 + hh * 40)))
    add(r, mat('rice', '#f6f1e4', rough=0.9, tex='tx_rice'), loc=(-0.08, 0.0, 0.012), scale=(1.0, 1.2, 1.0), smooth=True, uv='z')
    add(bm_rbox(0.018, 0.018, 0.012, 0.003, 1, 'z'), mat('butter', '#f7e08a', 0.5), loc=(-0.07, -0.01, 0.07), rot=(0, 0, 25))
    km = mat('kebab', '#7a3d1c', rough=0.7, tex='tx_kebab')
    for y in (-0.03, 0.02):
        prof = []
        for i in range(25):
            hh = i / 24 * 0.25
            rr = 0.016 + 0.0025 * math.sin(i * 1.6)
            if i == 0 or i == 24: rr = 0.008
            prof.append((rr, hh))
        prof = [(0.0, 0.0)] + prof + [(0.0, 0.25)]
        k = bm_lathe(prof, 10, 'x')
        bmesh.ops.scale(k, vec=(1, 1.15, 0.75), verts=k.verts)
        add(k, km, loc=(0.0, y, 0.026), smooth=True, uv='cylx')
        add(bm_box(0.06, 0.008, 0.0015), mat('skewer', '#c5c9ce', 0.3, metal=1.0), loc=(0.27, y, 0.03))
    tm = mat('tomato_grill', '#c8321f', rough=0.4, tex='tx_tomato_grill')
    for x, y in ((0.16, 0.07), (0.19, 0.03)):
        add(bm_sphere(0.022, 12, 8), tm, loc=(x, y, 0.035), scale=(1, 1, 0.8), smooth=True)
    add(bm_tube([(0.12, 0.08, 0.02), (0.14, 0.095, 0.022), (0.17, 0.1, 0.022)], 0.008, 6), mat('pepper', '#3f8a2a', 0.4), smooth=True)
    for i in range(3):
        add(bm_torus(0.016, 0.003, 14, 4), mat('onion', '#f2e8f2', 0.5), loc=(0.1 + i * 0.018, -0.085, 0.016))
    ro = assemble('food_kebab_plate')
    finish('food_kebab_plate', 'food', ro, [], notes="chelo kebab koobideh: 2 skewers, saffron rice, butter, grilled tomatoes, pepper, onion", view=(-20, 40))

def sandwich():
    bun = mat('bun', '#d1904a', rough=0.6, tex=tex.stipple('tx_bun', '#d4924b', 0.18, seed=21))
    inner = mat('bun_inner', '#f2dfb5', rough=0.9)
    group('body')
    L = 0.24
    b = half_ell(L / 2, 0.035, 0.02, 16, 6); bmesh.ops.scale(b, vec=(1, 1, -1), verts=b.verts); bmesh.ops.recalc_face_normals(b, faces=b.faces)
    matidx(b, lambda f: 1 if f.normal.z > 0.9 else 0)
    add(b, [bun, inner], loc=(0, 0, 0.02), smooth=True, uv='z')
    for i in range(7):
        add(bm_cyl(0.018, 0.018, 0.006, 12), mat('sausage', '#d98a7c', 0.6), loc=(-0.09 + i * 0.03, 0.0, 0.024), rot=(0, 15 * ((i % 2) * 2 - 1), 0))
    for i in range(4):
        add(bm_cyl(0.017, 0.017, 0.004, 12), mat('tomato', '#d8321f', 0.3), loc=(-0.075 + i * 0.05, 0.012, 0.03), rot=(0, 10, 0))
    lt = bm_grid_blob(0.07, 0.24, lambda x, y, rr: 0.002 + 0.004 * math.sin(y * 90) * rr, None, nr=3, ns=24)
    bmesh.ops.rotate(lt, cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi / 2, 3, 'Z'), verts=lt.verts)
    add(lt, mat('lettuce', '#6dbb3a', 0.5), loc=(0, -0.006, 0.03), smooth=True)
    for i in range(5):
        add(bm_cyl(0.008, 0.008, 0.003, 8), mat('pickle', '#7a9a32', 0.4), loc=(-0.08 + i * 0.04, -0.014, 0.034))
    t = half_ell(L / 2, 0.036, 0.03, 16, 6)
    matidx(t, lambda f: 1 if f.normal.z < -0.9 else 0)
    add(t, [bun, inner], loc=(0, 0.004, 0.036), rot=(8, 0, 0), smooth=True, uv='z')
    for i in range(3):
        add(bm_box(0.004, 0.03, 0.002), mat('bun_cut', '#a8692a', 0.7), loc=(-0.06 + i * 0.06, 0.004, 0.0665), rot=(0, 0, 30))
    ro = assemble('food_sandwich')
    finish('food_sandwich', 'food', ro, [], notes="Tehran-style baguette sandwich (sausage, tomato, pickles, lettuce)", view=(-25, 25))

def pizza_slice():
    def top():
        h = w = 128; a = blank(h, w, hexc('#f2c14e'))
        a = mixc(a, hexc('#e8973a'), (fbm(h, w, 8, 3, 2) > 0.6).astype(float) * 0.6)
        a = spots(a, h, w, 9, 8, 10, '#b3261e', 3); a = spots(a, h, w, 9, 6, 7, '#c9362a', 3, 0.0)
        a = spots(a, h, w, 14, 2.2, 3.2, '#1c1c1c', 6); a = spots(a, h, w, 25, 1.2, 2.2, '#3f8a2a', 7)
        return a
    T('tx_pizza', top)
    group('body')
    R, ang = 0.18, 38
    arc = [(R * math.cos(math.radians(90 - ang / 2 + ang * i / 10)), R * math.sin(math.radians(90 - ang / 2 + ang * i / 10))) for i in range(11)]
    pts = [(0.0, 0.0)] + arc[::-1]
    add(bm_profile(pts, 0.008, 0.002, plane='xy'), mat('pizza_dough', '#e3b06a', 0.7))
    tp = bm_profile([(0.0, 0.012)] + [(x * 0.93, y * 0.93) for x, y in arc[::-1]], 0.004, 0.0012, plane='xy')
    uv_project(tp, 'z')
    add(tp, mat('pizza_top', '#f2c14e', rough=0.5, tex='tx_pizza'), loc=(0, 0, 0.0075), uv='keep')
    add(bm_tube([(x, y, 0.012) for x, y in arc], 0.012, 8), mat('pizza_crust', '#c98a3e', 0.6, tex=tex.stipple('tx_crust', '#c98a3e', 0.25, seed=30)), loc=(0, -0.004, 0), smooth=True)
    ro = assemble('food_pizza_slice')
    finish('food_pizza_slice', 'food', ro, [], notes="pizza slice, tip at origin, crust toward Godot -Z", view=(-20, 45))

# ------------------------------------------------------------------ drinks
def doogh():
    def deco(a, rep, xx, yy):
        for k in range(3):
            cx, cy = rep + 20 + k * 40 - (0 if k != 1 else 0), 52
            leaf = ((xx - cx) ** 2 / 36 + (yy - cy) ** 2 / 9) < 1
            a[...] = mixc(a, hexc('#3fae4a'), leaf.astype(float))
    label_tex('tx_label_doogh', '#ffffff', '#2f9a4a', 'DASHT', '#2f7a3a', deco)
    group('body')
    prof = [(0.0, 0.0), (0.03, 0.0), (0.033, 0.006), (0.033, 0.13), (0.028, 0.16), (0.016, 0.185), (0.0145, 0.2), (0.0, 0.2)]
    add(bm_lathe(prof, 20), mat('doogh_bottle', '#f4f4f0', rough=0.35), smooth=True)
    add(bm_lathe([(0.0336, 0.04), (0.0336, 0.115)], 20, capb=False, capt=False), mat('doogh_label', '#ffffff', 0.4, tex='tx_label_doogh'), smooth=True, uv='cylz')
    add(bm_cyl(0.0165, 0.0165, 0.018, 16), mat('doogh_cap', '#2f9a4a', 0.4), loc=(0, 0, 0.207))
    empty('grip', (0, 0, 0.09))
    ro = assemble('food_doogh')
    finish('food_doogh', 'food', ro, ['grip'], grip=dict(grip_empty_godot=godot_vec((0, 0, 0.09))), notes="doogh (mint yoghurt drink) bottle, invented brand 'DASHT'", view=(-15, 12))

def water_bottle():
    label_tex('tx_label_water', '#e8f4ff', '#2f8bff', 'CHESHME', '#1f5aa8')
    group('body')
    prof = [(0.0, 0.0), (0.03, 0.0), (0.033, 0.008)]
    for i in range(8):
        z = 0.02 + i * 0.018
        prof += [(0.033, z), (0.0305, z + 0.009)]
    prof += [(0.033, 0.17), (0.026, 0.2), (0.014, 0.225), (0.0135, 0.235), (0.0, 0.235)]
    add(bm_lathe(prof, 20), mat('pet_clear', '#bfe2f5', rough=0.05, alpha=0.4), smooth=True)
    add(bm_lathe([(0.0, 0.003), (0.03, 0.003), (0.0315, 0.16), (0.0, 0.16)], 16), mat('water_in', '#8fd0f0', 0.05, alpha=0.35), smooth=True)
    add(bm_lathe([(0.0338, 0.07), (0.0338, 0.12)], 20, capb=False, capt=False), mat('water_label', '#e8f4ff', 0.4, tex='tx_label_water'), smooth=True, uv='cylz')
    add(bm_cyl(0.015, 0.015, 0.016, 16), mat('water_cap', '#2f8bff', 0.4), loc=(0, 0, 0.243))
    empty('grip', (0, 0, 0.1))
    ro = assemble('food_water_bottle')
    finish('food_water_bottle', 'food', ro, ['grip'], grip=dict(grip_empty_godot=godot_vec((0, 0, 0.1))), notes="500ml water bottle, invented brand 'CHESHME'", view=(-15, 12))

def juice_box():
    def f():
        h, w = 128, 128; yy, xx = np.mgrid[0:h, 0:w]
        a = blank(h, w, hexc('#ff9a1f'))
        a = mixc(a, hexc('#ffd23e'), (yy > 96).astype(float))
        a = mixc(a, hexc('#ff7a00'), disk(h, w, 64, 60, 28).astype(float))
        a = mixc(a, hexc('#ffb84a'), ((np.hypot(xx - 64, yy - 60) < 24) & ((np.arctan2(yy - 60, xx - 64) * 8 / math.pi) % 2 < 1)).astype(float))
        a = mixc(a, hexc('#3f9a3a'), (((xx - 76) ** 2 / 80 + (yy - 30) ** 2 / 20) < 1).astype(float))
        text(a, "ABMIVE", 64 - text_w("ABMIVE", 2) / 2, 104, 2, hexc('#b3261e'))
        return a
    T('tx_juicebox', f)
    group('body')
    W, D, H = 0.062, 0.04, 0.105
    bx = bm_box(W, D, H); uv_project(bx, 'box')
    add(bx, mat('juice_box', '#ff9a1f', rough=0.5, tex='tx_juicebox'), loc=(0, 0, H / 2), uv='keep')
    add(bm_profile([(-D / 2, H), (D / 2, H), (0.0, H + 0.012)], W, 0.0, plane='yz'), mat('juice_top', '#ffd23e', 0.5))
    add(bm_tube([(0.018, 0.0, H - 0.01), (0.018, 0.0, H + 0.05), (0.025, 0.0, H + 0.065)], 0.0028, 6), mat('straw', '#ff5a8a', 0.4))
    ro = assemble('food_juice_box')
    finish('food_juice_box', 'food', ro, [], notes="orange juice box, invented brand 'ABMIVE'", view=(-25, 15))

def tea_glass():
    group('body'); group('tea')
    gl = mat('estekan_glass', '#e8f4f8', rough=0.03, alpha=0.3)
    prof = [(0.0, 0.0), (0.02, 0.0), (0.022, 0.006), (0.0175, 0.035), (0.0205, 0.06), (0.025, 0.08), (0.0235, 0.08), (0.0192, 0.06), (0.0162, 0.035), (0.0185, 0.008), (0.0, 0.006)]
    add(bm_lathe(prof, 20), gl, loc=(0, 0, 0.012), smooth=True)
    add(bm_lathe([(0.0, 0.0), (0.0182, 0.0), (0.0158, 0.028), (0.019, 0.054), (0.0, 0.054)], 16), mat('tea', '#9a2e0c', rough=0.05, alpha=0.85), 'tea', loc=(0, 0, 0.019), smooth=True)
    add(bm_lathe([(0.0, 0.0), (0.04, 0.0), (0.06, 0.008), (0.062, 0.012), (0.058, 0.012), (0.04, 0.004), (0.0, 0.004)], 24), mat('saucer_glass', '#f0f6f8', 0.05, alpha=0.5), smooth=True)
    add(bm_torus(0.0605, 0.0015, 28, 4), mat('gold_rim', '#d9b45a', 0.25, metal=1.0), loc=(0, 0, 0.012))
    add(bm_torus(0.0245, 0.0012, 20, 4), mat('gold_rim', '#d9b45a', 0.25, metal=1.0), loc=(0, 0, 0.092))
    add(bm_box(0.014, 0.014, 0.012), mat('sugar', '#fbfbf8', 0.8), loc=(0.04, -0.008, 0.012), rot=(0, 0, 20))
    add(bm_box(0.012, 0.012, 0.01), mat('sugar', '#fbfbf8', 0.8), loc=(0.036, 0.016, 0.011), rot=(0, 0, -12))
    ro = assemble('food_tea_glass')
    finish('food_tea_glass', 'food', ro, ['tea'], notes="estekan tea glass on saucer with sugar cubes. 'tea' node scale Godot Y for level", view=(-15, 25))

def ice_cream():
    def waffle():
        h = w = 64; yy, xx = np.mgrid[0:h, 0:w]
        a = blank(h, w, hexc('#d9a45a'))
        g = (((xx + yy) % 12) < 2) | (((xx - yy) % 12) < 2)
        return mixc(a, hexc('#9a6228'), g.astype(float) * 0.8)
    def saffron():
        h = w = 64; a = blank(h, w, hexc('#f3c64a'))
        a = mixc(a, hexc('#ffe7a0'), fbm(h, w, 6, 2, 1) * 0.6)
        a = spots(a, h, w, 30, 1, 2.2, '#5fa53a', 2)
        a = spots(a, h, w, 10, 1.5, 3, '#fff6dc', 3)
        return a
    T('tx_waffle', waffle); T('tx_bastani', saffron)
    group('body')
    add(bm_lathe([(0.0, 0.0), (0.03, 0.12), (0.032, 0.125), (0.0, 0.125)], 16), mat('cone', '#d9a45a', 0.7, tex='tx_waffle'), smooth=True, uv='cylz')
    rng = np.random.default_rng(5)
    for z, sc, col in ((0.14, 1.0, 'bastani'), (0.185, 0.85, 'bastani')):
        s = bm_sphere(0.034 * sc, 16, 10)
        for v in s.verts:
            v.co *= 1 + 0.06 * math.sin(v.co.x * 300) * math.cos(v.co.y * 260)
            if v.co.z < -0.02 * sc: v.co.z = -0.02 * sc + (v.co.z + 0.02 * sc) * 0.3
        add(s, mat('bastani', '#f3c64a', 0.6, tex='tx_bastani'), loc=(0, 0, z), smooth=True)
    add(bm_rbox(0.03, 0.02, 0.006, 0.003, 1, 'z'), mat('wafer', '#e8c07a', 0.7), loc=(0.02, 0, 0.215), rot=(0, 50, 0))
    empty('grip', (0, 0, 0.06))
    ro = assemble('food_ice_cream')
    finish('food_ice_cream', 'food', ro, ['grip'], grip=dict(grip_empty_godot=godot_vec((0, 0, 0.06))), notes="bastani sonnati (saffron-pistachio) cone, 2 scoops", view=(-15, 18))

def chips_bag():
    def f():
        h, w = 192, 128; yy, xx = np.mgrid[0:h, 0:w]
        a = blank(h, w, hexc('#d62b25'))
        a = mixc(a, hexc('#ffcf2e'), ((yy > 40 + 8 * np.sin(xx / 14)) & (yy < 70 + 8 * np.sin(xx / 14))).astype(float))
        text(a, "CHIPSI", 64 - text_w("CHIPSI", 3) / 2, 46 + 0, 3, hexc('#d62b25'))
        for cx, cy, r in ((50, 120, 26), (80, 135, 22), (62, 150, 18)):
            a = mixc(a, hexc('#f5c860'), disk(h, w, cx, cy, r).astype(float))
            a = mixc(a, hexc('#e0a33a'), (disk(h, w, cx, cy, r) & ((xx + yy) % 9 < 1)).astype(float))
        a = mixc(a, hexc('#ffffff'), ((yy > 172) & (yy < 180) & (xx > 30) & (xx < 98)).astype(float))
        return a
    T('tx_chips', f)
    m = mat('chips_bag', '#d62b25', rough=0.25, metal=0.3, tex='tx_chips')
    crimp = mat('chips_crimp', '#c9c9cc', rough=0.3, metal=0.8, tex=tex.rubber_rings('tx_crimp', '#b9bcc0', 32, 32))
    group('body')
    W, H, B = 0.17, 0.24, 0.035
    nx, nz = 10, 12
    for side in (-1, 1):
        bm = bmesh.new(); vs = {}
        for i in range(nx + 1):
            for j in range(nz + 1):
                u, v = i / nx, j / nz
                x, z = (u - 0.5) * W, v * H
                bulge = B * (1 - (2 * u - 1) ** 2) ** 0.7 * (1 - (2 * v - 1) ** 6)
                vs[i, j] = bm.verts.new((x * (1 - 0.06 * (1 - (2 * v - 1) ** 2)), side * bulge, z + 0.01))
        uvl = bm.loops.layers.uv.verify()
        for i in range(nx):
            for j in range(nz):
                q = [vs[i, j], vs[i + 1, j], vs[i + 1, j + 1], vs[i, j + 1]]
                if side > 0: q = q[::-1]
                f_ = bm.faces.new(q)
                for l in f_.loops:
                    ii, jj = [k for k, vv in vs.items() if vv == l.vert][0]
                    l[uvl].uv = (ii / nx if side < 0 else 1 - ii / nx, jj / nz)
        add(bm, m, uv='keep', smooth=True)
    for z in (0.012, H + 0.008):
        add(bm_box(W * 0.95, 0.004, 0.018), crimp, loc=(0, 0, z))
    ro = assemble('food_chips_bag')
    finish('food_chips_bag', 'food', ro, [], notes="crisps bag, invented brand 'CHIPSI', stands upright", view=(-25, 12))

# ------------------------------------------------------------------ fruit, egg, cheese
def apple():
    def f():
        h, w = 64, 64; yy, xx = np.mgrid[0:h, 0:w]
        a = blank(h, w, hexc('#c4221c'))
        a = mixc(a, hexc('#e9c34a'), np.clip((yy / h - 0.65) * 2.5, 0, 1) * 0.6)
        a = mixc(a, hexc('#7a0e0a'), (np.sin(xx / w * 40 + fbm(h, w, 4, 2, 1) * 6) * 0.5 + 0.5) ** 2 * 0.35)
        a = mixc(a, hexc('#ff5a4a'), fbm(h, w, 5, 2, 8) * 0.25)
        return a
    T('tx_apple', f)
    group('body')
    prof = [(0.0, 0.004), (0.012, 0.0), (0.03, 0.008), (0.04, 0.03), (0.039, 0.05), (0.03, 0.068), (0.014, 0.072), (0.0, 0.064)]
    add(bm_lathe(prof, 20, rfun=lambda r, h, t: r * (1 + 0.03 * math.sin(5 * t))), mat('apple', '#c4221c', 0.35, tex='tx_apple'), smooth=True, uv='cylz')
    add(bm_tube([(0, 0, 0.062), (0.002, 0, 0.078), (0.006, 0, 0.088)], 0.0018, 5), mat('stem', '#5a3a1c', 0.7))
    add(bm_profile([(0.0, 0.0), (0.012, 0.006), (0.026, 0.0), (0.012, -0.006)], 0.0012, 0.0, plane='xy'), mat('leaf', '#4f9a2a', 0.5), loc=(0.005, 0, 0.082), rot=(0, -25, 20))
    ro = assemble('food_apple')
    finish('food_apple', 'food', ro, [], notes="red apple ~8cm", view=(-20, 18))

def orange():
    def f():
        h = w = 64; a = blank(h, w, hexc('#f28a1a'))
        n = fbm(h, w, 32, 1, 3)
        a[..., :3] *= (0.9 + 0.14 * n)[..., None]
        a = mixc(a, hexc('#ffb04a'), fbm(h, w, 4, 2, 2) * 0.35)
        return a
    T('tx_orange', f)
    group('body')
    s = bm_sphere(0.038, 18, 12)
    add(s, mat('orange', '#f28a1a', 0.55, tex='tx_orange'), loc=(0, 0, 0.036), scale=(1, 1, 0.94), smooth=True, uv='cylz')
    add(bm_cyl(0.005, 0.004, 0.004, 8), mat('orange_nub', '#5a7a2a', 0.6), loc=(0, 0, 0.0715))
    ro = assemble('food_orange')
    finish('food_orange', 'food', ro, [], notes="orange ~7.6cm", view=(-20, 18))

def watermelon():
    def f():
        h = w = 128; yy, xx = np.mgrid[0:h, 0:w]
        a = blank(h, w, hexc('#e8324a'))
        a = mixc(a, hexc('#ff6a7a'), fbm(h, w, 6, 2, 4) * 0.5)
        rng = np.random.default_rng(6)
        for _ in range(26):
            cx, cy = rng.random() * w, 20 + rng.random() * (h - 40)
            a = mixc(a, hexc('#1a0e0a'), ((((xx - cx) / 2.2) ** 2 + ((yy - cy) / 4) ** 2) < 1).astype(float))
        return a
    T('tx_watermelon', f)
    group('body')
    R, ang = 0.13, 64
    def arc(r): return [(r * math.cos(math.radians(90 - ang / 2 + ang * i / 12)), r * math.sin(math.radians(90 - ang / 2 + ang * i / 12))) for i in range(13)]
    T_ = 0.035
    fl = bm_profile([(0.0, 0.0)] + arc(R)[::-1], T_, 0.0015, plane='xz')
    uv_project(fl, 'y')
    add(fl, mat('melon_flesh', '#e8324a', 0.5, tex='tx_watermelon'), uv='keep')
    a1, a2 = arc(R), arc(R + 0.01)
    add(bm_profile(a1 + a2[::-1], T_ * 0.99, 0.001, plane='xz'), mat('melon_white', '#e9f0c8', 0.5))
    a3 = arc(R + 0.022)
    add(bm_profile(a2 + a3[::-1], T_ * 0.98, 0.002, plane='xz'), mat('melon_rind', '#2f7a2a', 0.45, tex=tex.fabric('tx_rind', '#2f7a2a', 32, 32, seed=7, stripe='#1f5a1f')))
    ro = assemble('food_watermelon_slice')
    finish('food_watermelon_slice', 'food', ro, [], notes="watermelon wedge, tip at origin, rind up (Godot +Y). lay on side: rotate Godot X 90", view=(-20, 10))

def egg():
    group('body')
    prof = []
    for i in range(15):
        t = i / 14
        h = 0.056 * t
        r = 0.0215 * math.sqrt(max(0.0, 1 - (2 * t - 1) ** 2)) * (1 + 0.16 * (0.5 - t))
        prof.append((max(r, 0.0) if 0 < i < 14 else 0.0, h))
    add(bm_lathe(prof, 16), mat('egg_shell', '#f1dcc0', 0.5), smooth=True)
    ro = assemble('food_egg')
    finish('food_egg', 'food', ro, [], notes="chicken egg ~5.6cm, standing", view=(-20, 15))

def cheese():
    def f():
        h = w = 64; a = blank(h, w, hexc('#f7f5ee'))
        a = spots(a, h, w, 30, 0.8, 2.0, '#e3ddcc', 2)
        a[..., :3] *= (0.96 + 0.05 * fbm(h, w, 6, 2, 3))[..., None]
        return a
    T('tx_feta', f)
    group('body')
    add(bm_rbox(0.1, 0.07, 0.045, 0.006, 2, 'z', bevel2=0.003), mat('feta', '#f7f5ee', 0.75, tex='tx_feta'), loc=(0, 0, 0.0225))
    add(bm_lathe([(0.0, 0.0), (0.07, 0.0), (0.085, 0.01), (0.087, 0.013), (0.083, 0.013), (0.068, 0.004), (0.0, 0.004)], 24), mat('cheese_dish', '#e8f0f2', 0.2), scale=(1.2, 1, 1), loc=(0, 0, -0.004), smooth=True)
    for i in range(3):
        add(bm_profile([(0.0, 0.0), (0.01, 0.004), (0.02, 0.0), (0.01, -0.004)], 0.001, plane='xy'), mat('herb', '#3f8a2a', 0.5), loc=(0.055 + i * 0.006, -0.03 + i * 0.012, 0.004), rot=(0, 0, 30 + i * 40))
    ro = assemble('food_cheese')
    finish('food_cheese', 'food', ro, [], notes="Iranian white cheese (panir) block on dish with herbs", view=(-20, 30))

ITEMS = [sangak, barbari, lavash, kebab_plate, sandwich, pizza_slice, doogh, water_bottle, juice_box, tea_glass,
         ice_cream, chips_bag, apple, orange, watermelon, egg, cheese]
