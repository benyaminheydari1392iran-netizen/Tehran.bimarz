# Tehran Bi-Marz — Tehran-style architecture kit (Blender 4.3, headless, no GPU needed).
#
#   blender -b --factory-startup --python asset_tools/buildings/build_buildings.py -- [all|mosque|shops]
#
# Output: GLBs written to $TB_OUT (default: <repo>/game/assets/v3/buildings), textures embedded.
#   mosque.glb            Persian mosque: pishtaq (iwan) with a pointed arch + muqarnas hood,
#                         tiled dome on a windowed drum, two minarets with balconies, arcades.
#   shopfront_<style>_<W>.glb  storefront dressing for a shop of width W (m): pilasters, glazing
#                         frames, sign frame, awning or canopy, cornice, upper-floor arched windows.
#
# Conventions (same as items/cars): Blender -Y = Godot +Z (front). Facade plane at y = 0,
# protrusions toward -Y; the building body is toward +Y (Godot -Z). Units are metres.
# Geometry is plain bmesh; textures are small procedural numpy images (512 px max).
import bpy, bmesh, math, os, sys
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", ".."))
OUT = os.environ.get("TB_OUT", os.path.join(REPO, "game", "assets", "v3", "buildings"))
os.makedirs(OUT, exist_ok=True)
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["all"]
WHAT = ARGS[0] if ARGS else "all"

# ------------------------------------------------------------ scene helpers
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for m in list(bpy.data.materials):
        bpy.data.materials.remove(m)
    for i in list(bpy.data.images):
        bpy.data.images.remove(i)

def hexc(h):
    h = h.lstrip('#')
    return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))

def lin(c):
    return tuple(((x + 0.055) / 1.055) ** 2.4 if x > 0.04045 else x / 12.92 for x in c)

# ------------------------------------------------------------ procedural textures (numpy, sRGB 0..1)
def vnoise(h, w, cells, seed=0):
    rng = np.random.default_rng(seed)
    cy, cx = max(1, int(cells * h / max(h, w))), max(1, int(cells * w / max(h, w)))
    g = rng.random((cy + 1, cx + 1))
    ys = np.linspace(0, cy, h, endpoint=False); xs = np.linspace(0, cx, w, endpoint=False)
    y0 = ys.astype(int); x0 = xs.astype(int); fy = ys - y0; fx = xs - x0
    fy = fy * fy * (3 - 2 * fy); fx = fx * fx * (3 - 2 * fx)
    a = g[y0][:, x0]; b = g[y0][:, x0 + 1]; c = g[y0 + 1][:, x0]; d = g[y0 + 1][:, x0 + 1]
    top = a + (b - a) * fx[None]; bot = c + (d - c) * fx[None]
    return top + (bot - top) * fy[:, None]

def fbm(h, w, cells=4, octv=4, seed=0):
    r = np.zeros((h, w)); amp = 1; tot = 0
    for o in range(octv):
        r += amp * vnoise(h, w, cells * 2 ** o, seed + o * 17); tot += amp; amp *= 0.5
    return r / tot

def tex_brick(n=512, base='#C8925E', mortar='#E8D9BE', rows=16, cols=8, seed=1):
    """Persian 'ajor' brick: long thin bricks, wide light mortar, slight colour variation."""
    rng = np.random.default_rng(seed)
    img = np.ones((n, n, 3)) * np.array(hexc(mortar))
    rh = n / rows; cw = n / cols
    noise = fbm(n, n, 8, 3, seed)
    bc = np.array(hexc(base))
    for r in range(rows):
        off = (cw / 2) if r % 2 else 0
        y0 = int(r * rh + 2); y1 = int((r + 1) * rh - 2)
        for c in range(-1, cols + 1):
            x0 = int(c * cw + off + 2); x1 = int((c + 1) * cw + off - 2)
            xa, xb = max(0, x0), min(n, x1)
            if xb <= xa:
                continue
            col = bc * rng.uniform(0.82, 1.12) + rng.uniform(-0.03, 0.03, 3)
            img[y0:y1, xa:xb] = col
    img *= (0.88 + 0.24 * noise)[..., None]
    return np.clip(img, 0, 1)

def tex_girih(n=512, c1='#1B6E8F', c2='#0F2E4E', c3='#F1E7D0', c4='#E2A93B', seed=3):
    """Haft-rangi style tile: 8-point star lattice in turquoise / navy / cream with gold accents."""
    yy, xx = np.mgrid[0:n, 0:n] / n
    cells = 4
    u = (xx * cells) % 1.0 - 0.5; v = (yy * cells) % 1.0 - 0.5
    img = np.ones((n, n, 3)) * np.array(hexc(c2))
    # 8-point star = union of two rotated squares
    def sq(u, v, r, rot):
        ca, sa = math.cos(rot), math.sin(rot)
        a = u * ca - v * sa; b = u * sa + v * ca
        return np.maximum(abs(a), abs(b)) < r
    star = sq(u, v, 0.30, 0) | sq(u, v, 0.30, math.pi / 4)
    inner = sq(u, v, 0.17, 0) | sq(u, v, 0.17, math.pi / 4)
    ring = star & ~(sq(u, v, 0.26, 0) | sq(u, v, 0.26, math.pi / 4))
    # cross shapes between stars (offset lattice)
    u2 = ((xx * cells + 0.5) % 1.0) - 0.5; v2 = ((yy * cells + 0.5) % 1.0) - 0.5
    cross = ((abs(u2) < 0.07) & (abs(v2) < 0.24)) | ((abs(v2) < 0.07) & (abs(u2) < 0.24))
    img[star] = hexc(c1)
    img[ring] = hexc(c3)
    img[inner] = hexc(c4)
    img[cross] = hexc(c3)
    img[cross & (np.maximum(abs(u2), abs(v2)) < 0.05)] = hexc(c4)
    # glaze variation + grout lines
    img *= (0.92 + 0.12 * fbm(n, n, 6, 3, seed))[..., None]
    g = (np.minimum((xx * cells * 2) % 1.0, 1 - (xx * cells * 2) % 1.0) < 0.012) | \
        (np.minimum((yy * cells * 2) % 1.0, 1 - (yy * cells * 2) % 1.0) < 0.012)
    img[g] = img[g] * 0.75 + 0.25 * np.array(hexc(c3))
    return np.clip(img, 0, 1)

def tex_dome(n=512, seed=5):
    """Dome tiling: turquoise field with cream/yellow arabesque scroll (islimi) bands."""
    yy, xx = np.mgrid[0:n, 0:n] / n
    img = np.ones((n, n, 3)) * np.array(hexc('#2A9DB5'))
    k = 6.0
    s = np.sin(xx * math.pi * 2 * k + np.sin(yy * math.pi * 2 * 4) * 1.6)
    t = np.sin(yy * math.pi * 2 * 4 + np.cos(xx * math.pi * 2 * k) * 1.6)
    vine = np.abs(s * t) < 0.10
    flower = (s > 0.93) & (t > 0.6)
    img[vine] = hexc('#F2E8CF')
    img[flower] = hexc('#E8B53A')
    dark = (np.abs(s) < 0.03)
    img[dark] = hexc('#0F3E5C')
    img *= (0.9 + 0.15 * fbm(n, n, 5, 3, seed))[..., None]
    return np.clip(img, 0, 1)

def tex_kufic(n=512):
    """Calligraphy band: cream geometric (banna'i-like) pattern on deep blue. Abstract, no real text."""
    yy, xx = np.mgrid[0:n, 0:n]
    img = np.ones((n, n, 3)) * np.array(hexc('#0E2F55'))
    cell = n // 16
    gx = (xx // cell); gy = (yy // cell) % 4
    pat = ((gx * 7 + gy * 3) % 5 < 2) | (gy == 0) | (gy == 3)
    fine = ((xx % cell) > 2) & ((yy % cell) > 2)
    img[pat & fine] = hexc('#F2E8CF')
    border = (yy < n * 0.06) | (yy > n * 0.94)
    img[border] = hexc('#E2A93B')
    return img

def tex_carpet(n=512, seed=11):
    """Persian prayer-carpet rows: red field, navy border, cream medallions, one mihrab arch per 1.2 m."""
    y, x = np.mgrid[0:n, 0:n] / n
    img = np.zeros((n, n, 3), np.float32)
    red = np.array(hexc('#8E1B1B')); navy = np.array(hexc('#16233F')); cream = np.array(hexc('#E8D7AE'))
    gold = np.array(hexc('#C99A3A'))
    img[:] = red
    bx = np.minimum(x, 1 - x); by = np.minimum(y, 1 - y)
    border = np.minimum(bx, by) < 0.07
    img[border] = navy
    img[(np.minimum(bx, by) > 0.075) & (np.minimum(bx, by) < 0.09)] = gold
    cx, cy = x - 0.5, y - 0.55
    med = (np.abs(cx) / 0.22) ** 1.5 + (np.abs(cy) / 0.28) ** 1.5 < 1.0
    img[med & ~border] = cream
    med2 = (np.abs(cx) / 0.12) ** 1.5 + (np.abs(cy) / 0.16) ** 1.5 < 1.0
    img[med2] = navy
    arch = (y > 0.12) & (y < 0.2) & (np.abs(x - 0.5) < 0.3 * (1 - (y - 0.12) / 0.1))
    img[arch & ~border] = gold
    img *= (0.9 + 0.1 * fbm(n, n, 16, 3, seed))[..., None]
    return np.clip(img, 0, 1)

def tex_plaster(n=256, base='#E9DFCB', seed=7):
    img = np.ones((n, n, 3)) * np.array(hexc(base))
    img *= (0.9 + 0.16 * fbm(n, n, 6, 4, seed))[..., None]
    return np.clip(img, 0, 1)

def tex_stone(n=512, base='#D9CDB5', seed=9, rows=6, cols=3):
    """Travertine cladding (very common on Tehran facades): large slabs with thin joints."""
    rng = np.random.default_rng(seed)
    img = np.ones((n, n, 3)) * np.array(hexc('#B8AC95'))
    rh = n / rows; cw = n / cols
    nz = fbm(n, n, 10, 4, seed)
    streak = np.sin(np.linspace(0, 40, n))[None, :] * 0.02
    for r in range(rows):
        off = (cw / 2) if r % 2 else 0
        for c in range(-1, cols + 1):
            x0 = int(c * cw + off + 1); x1 = int((c + 1) * cw + off - 1)
            xa, xb = max(0, x0), min(n, x1)
            if xb <= xa:
                continue
            y0 = int(r * rh + 1); y1 = int((r + 1) * rh - 1)
            img[y0:y1, xa:xb] = np.array(hexc(base)) * rng.uniform(0.93, 1.05)
    img *= (0.9 + 0.14 * nz)[..., None]
    img += streak[..., None]
    return np.clip(img, 0, 1)

def tex_stripes(n=256, c1='#C8102E', c2='#F4EBDD', k=8):
    xx = np.mgrid[0:n, 0:n][1]
    img = np.where(((xx * k // n) % 2 == 0)[..., None], np.array(hexc(c1)), np.array(hexc(c2)))
    img = img * (0.94 + 0.08 * fbm(n, n, 8, 2, 11))[..., None]
    return np.clip(img, 0, 1)

def tex_shutter(n=256):
    yy = np.mgrid[0:n, 0:n][0]
    v = 0.55 + 0.25 * np.sin(yy / n * math.pi * 2 * 24)
    img = np.ones((n, n, 3)) * v[..., None] * np.array([0.78, 0.8, 0.82])
    return np.clip(img, 0, 1)

def tex_glass(n=128):
    yy, xx = np.mgrid[0:n, 0:n] / n
    img = np.ones((n, n, 3)) * np.array([0.16, 0.22, 0.27])
    refl = np.clip(1 - np.abs((xx + yy * 0.6) % 1.0 - 0.45) * 6, 0, 1) * 0.25
    img += refl[..., None]
    return np.clip(img, 0, 1)

_IMG_CACHE = {}
def image(name, arr):
    if name in _IMG_CACHE:
        return _IMG_CACHE[name]
    h, w = arr.shape[:2]
    im = bpy.data.images.new(name, w, h, alpha=False)
    rgba = np.ones((h, w, 4), dtype=np.float32)
    rgba[..., :3] = arr[::-1]       # blender rows go bottom-up
    im.pixels.foreach_set(rgba.ravel())
    im.file_format = 'PNG'
    im.pack()
    _IMG_CACHE[name] = im
    return im

_MAT_CACHE = {}
def mat(name, color=None, img=None, rough=0.7, metal=0.0, emit=None, alpha=None):
    key = name
    if key in _MAT_CACHE:
        return _MAT_CACHE[key]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    if color is not None:
        bsdf.inputs["Base Color"].default_value = (*lin(color), 1)
    if img is not None:
        tn = nt.nodes.new("ShaderNodeTexImage")
        tn.image = img
        nt.links.new(tn.outputs["Color"], bsdf.inputs["Base Color"])
    if emit is not None:
        bsdf.inputs["Emission Color"].default_value = (*lin(emit[0]), 1)
        bsdf.inputs["Emission Strength"].default_value = emit[1]
    if alpha is not None:
        bsdf.inputs["Alpha"].default_value = alpha
        m.blend_method = 'BLEND'
    _MAT_CACHE[key] = m
    return m

# ------------------------------------------------------------ mesh builder
class MB:
    """Accumulates faces with per-face material + planar UVs (metres / tile size)."""
    def __init__(self, name):
        self.name = name
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")
        self.mats = []

    def mi(self, m):
        if m not in self.mats:
            self.mats.append(m)
        return self.mats.index(m)

    def face(self, pts, m, tile=1.0, uvs=None):
        vs = [self.bm.verts.new(p) for p in pts]
        try:
            f = self.bm.faces.new(vs)
        except ValueError:
            return None
        f.material_index = self.mi(m)
        if uvs is None:
            f.normal_update()
            nx, ny, nz = (abs(c) for c in f.normal)
            for lp in f.loops:
                co = lp.vert.co
                if nz >= nx and nz >= ny:
                    uv = (co.x, co.y)
                elif nx >= ny:
                    uv = (co.y, co.z)
                else:
                    uv = (co.x, co.z)
                lp[self.uv].uv = (uv[0] / tile, uv[1] / tile)
        else:
            for lp, uv in zip(f.loops, uvs):
                lp[self.uv].uv = uv
        return f

    def box(self, c, s, m, tile=1.0, skip=()):
        """axis-aligned box centre c, size s. skip: subset of {'top','bottom','front','back','left','right'}"""
        x, y, z = c; hx, hy, hz = s[0] / 2, s[1] / 2, s[2] / 2
        P = lambda a, b, d: (x + a * hx, y + b * hy, z + d * hz)
        F = {
            'front': [P(-1, -1, -1), P(1, -1, -1), P(1, -1, 1), P(-1, -1, 1)],
            'back': [P(1, 1, -1), P(-1, 1, -1), P(-1, 1, 1), P(1, 1, 1)],
            'left': [P(-1, 1, -1), P(-1, -1, -1), P(-1, -1, 1), P(-1, 1, 1)],
            'right': [P(1, -1, -1), P(1, 1, -1), P(1, 1, 1), P(1, -1, 1)],
            'top': [P(-1, -1, 1), P(1, -1, 1), P(1, 1, 1), P(-1, 1, 1)],
            'bottom': [P(-1, 1, -1), P(1, 1, -1), P(1, -1, -1), P(-1, -1, -1)],
        }
        for k, pts in F.items():
            if k not in skip:
                self.face(pts, m, tile)

    def lathe(self, prof, m, seg=32, c=(0, 0, 0), urep=1.0, vscale=1.0, a0=0.0, a1=2 * math.pi, cap_top=False):
        """revolve profile [(r, z), ...] (bottom -> top) around Z at centre c"""
        cx, cy, cz = c
        full = abs(a1 - a0 - 2 * math.pi) < 1e-6
        rings = []
        n = seg if full else seg + 1
        for (r, z) in prof:
            ring = []
            for i in range(n):
                a = a0 + (a1 - a0) * i / seg
                ring.append((cx + r * math.cos(a), cy + r * math.sin(a), cz + z))
            rings.append(ring)
        # cumulative profile length for v
        L = [0.0]
        for i in range(1, len(prof)):
            L.append(L[-1] + math.hypot(prof[i][0] - prof[i - 1][0], prof[i][1] - prof[i - 1][1]))
        for j in range(len(prof) - 1):
            for i in range(seg):
                i2 = (i + 1) % n if full else i + 1
                pts = [rings[j][i], rings[j][i2], rings[j + 1][i2], rings[j + 1][i]]
                if prof[j][0] < 1e-5:
                    pts = [rings[j][i], rings[j + 1][i2], rings[j + 1][i]]
                    uvs = [(i / seg * urep, L[j] * vscale), ((i + 1) / seg * urep, L[j + 1] * vscale), (i / seg * urep, L[j + 1] * vscale)]
                elif prof[j + 1][0] < 1e-5:
                    pts = [rings[j][i], rings[j][i2], rings[j + 1][i]]
                    uvs = [(i / seg * urep, L[j] * vscale), ((i + 1) / seg * urep, L[j] * vscale), (i / seg * urep, L[j + 1] * vscale)]
                else:
                    uvs = [(i / seg * urep, L[j] * vscale), ((i + 1) / seg * urep, L[j] * vscale),
                           ((i + 1) / seg * urep, L[j + 1] * vscale), (i / seg * urep, L[j + 1] * vscale)]
                self.face(pts, m, uvs=uvs)
        if cap_top and prof[-1][0] > 1e-5:
            self.face(list(rings[-1]) if full else list(rings[-1]), m)

    def obj(self, parent=None):
        me = bpy.data.meshes.new(self.name)
        bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts, dist=1e-5)
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        self.bm.to_mesh(me)
        self.bm.free()
        for m in self.mats:
            me.materials.append(m)
        for p in me.polygons:
            p.use_smooth = False
        o = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(o)
        if parent:
            o.parent = parent
        return o

# ------------------------------------------------------------ architectural shapes
def pointed_arch(w, spring, rise, n=10):
    """Persian four-centred style pointed arch outline (left springing -> apex -> right springing).
    Returns [(x, z)]. w = span, spring = springing height, rise = apex above springing."""
    pts = []
    half = w / 2
    # two arcs whose centres sit inside the span, meeting at the apex
    for side in (-1, 1):
        seq = []
        for i in range(n + 1):
            t = i / n
            a = t * math.pi / 2
            x = side * half * math.cos(a) ** 0.85
            z = spring + rise * math.sin(a) ** 1.2
            seq.append((x, z))
        if side == -1:
            pts.extend(seq)
        else:
            pts.extend(reversed(seq[:-1]))
    return pts

def wall_with_arch(mb, x0, x1, z0, z1, y, aw, spring, rise, cx, m, tile=1.0, n=10):
    """Vertical wall (facing -Y at plane y) from x0..x1, z0..z1 with a pointed arch opening of width aw
    centred at cx, from z0 up to spring+rise. Built by bridging the outer outline to the arch outline."""
    arch = [(cx + p[0], p[1]) for p in pointed_arch(aw, spring, rise, n)]
    inner = [(cx - aw / 2, z0)] + arch + [(cx + aw / 2, z0)]
    # left part
    mb.face([(x0, y, z0), (cx - aw / 2, y, z0), (cx - aw / 2, y, spring), (x0, y, spring)], m, tile)
    mb.face([(cx + aw / 2, y, z0), (x1, y, z0), (x1, y, spring), (cx + aw / 2, y, spring)], m, tile)
    # above springing: fan from arch points to top edge
    top = arch
    k = len(top)
    for i in range(k - 1):
        xa, za = top[i]; xb, zb = top[i + 1]
        # project to the top edge proportionally
        ta = x0 + (x1 - x0) * i / (k - 1); tb = x0 + (x1 - x0) * (i + 1) / (k - 1)
        mb.face([(xa, y, za), (xb, y, zb), (tb, y, z1), (ta, y, z1)], m, tile)
    # left/right strips under the fan corners
    mb.face([(x0, y, spring), (cx - aw / 2, y, spring), (x0, y, z1)], m, tile)
    mb.face([(cx + aw / 2, y, spring), (x1, y, spring), (x1, y, z1)], m, tile)
    return arch

def arch_reveal(mb, arch, y0, y1, m, tile=1.0, z0=0.0):
    """soffit / jambs of an arch opening between planes y0 (front) and y1 (back)"""
    pts = [(arch[0][0], z0)] + arch + [(arch[-1][0], z0)]
    for i in range(len(pts) - 1):
        (xa, za), (xb, zb) = pts[i], pts[i + 1]
        mb.face([(xa, y0, za), (xa, y1, za), (xb, y1, zb), (xb, y0, zb)], m, tile)

def arch_back(mb, arch, y, m, tile=1.0, z0=0.0):
    pts = [(arch[0][0], z0)] + arch + [(arch[-1][0], z0)]
    vs = [(p[0], y, p[1]) for p in reversed(pts)]
    mb.face(vs, m, tile)

def muqarnas(mb, cx, y_front, depth, aw, spring, rise, m1, m2, tiers=5):
    """Stepped honeycomb hood for the iwan recess: tiers of small faceted niches shrinking upward."""
    for t in range(tiers):
        f = t / tiers
        z = spring + rise * f * 0.85
        w = aw * (1 - f * 0.85)
        d = depth * (1 - f * 0.75)
        cells = max(2, int(7 - t))
        cw = w / cells
        for c in range(cells):
            x = cx - w / 2 + cw * (c + 0.5)
            mm = m1 if (c + t) % 2 == 0 else m2
            yb = y_front + d
            h = rise * 0.85 / tiers
            # a small faceted niche: back face + two angled sides + top
            mb.face([(x - cw / 2, y_front + d * 0.15, z), (x + cw / 2, y_front + d * 0.15, z),
                     (x + cw * 0.3, yb, z + h), (x - cw * 0.3, yb, z + h)], mm)
            mb.face([(x - cw * 0.3, yb, z + h), (x + cw * 0.3, yb, z + h),
                     (x + cw / 2, y_front + d * 0.15, z + h), (x - cw / 2, y_front + d * 0.15, z + h)], mm)

def persian_dome_profile(r, h, n=14):
    """Onion-ish Persian dome: slight bulge then a pointed top. [(radius, z)] bottom->top"""
    pts = []
    for i in range(n + 1):
        t = i / n
        a = t * math.pi / 2
        rr = r * (1 + 0.06 * math.sin(t * math.pi * 1.2)) * math.cos(a) ** 0.9
        z = h * math.sin(a) ** 1.25
        pts.append((max(rr, 0.0), z))
    pts[-1] = (0.0, h * 1.08)
    return pts

def export(path, objs):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True,
                              export_yup=True, export_apply=True, export_image_format='AUTO')
    tris = 0
    for o in objs:
        if o.type == 'MESH':
            for p in o.data.polygons:
                tris += len(p.vertices) - 2
    print("WROTE", path, "tris=", tris, "size=", os.path.getsize(path))

# ------------------------------------------------------------ MOSQUE
def build_mosque():
    reset()
    _IMG_CACHE.clear(); _MAT_CACHE.clear()
    brick = mat("m_brick", img=image("brick", tex_brick()), rough=0.85)
    tile = mat("m_tile", img=image("girih", tex_girih()), rough=0.35)
    dome = mat("m_dome", img=image("dome", tex_dome()), rough=0.3)
    kufic = mat("m_kufic", img=image("kufic", tex_kufic()), rough=0.35)
    plaster = mat("m_plaster", img=image("plaster", tex_plaster()), rough=0.9)
    navy = mat("m_navy", color=hexc('#13304F'), rough=0.4)
    turq = mat("m_turq", color=hexc('#2BA3B8'), rough=0.3)
    cream = mat("m_cream", color=hexc('#EFE3C8'), rough=0.6)
    gold = mat("m_gold", color=hexc('#D9A441'), rough=0.25, metal=1.0)
    wood = mat("m_wood", color=hexc('#5A3A22'), rough=0.6)
    glass = mat("m_window", color=hexc('#1E2B33'), rough=0.2)
    objs = []

    # ---- prayer hall (brick body), front plane y=2.0 behind the pishtaq, back y=18
    # v0.5: the hall is walk-in: a doorway (2.4 m pointed arch) in the front wall lines up with the
    # portal's door, walls are 0.5 m thick and an interior object (hall_in) dresses the inside.
    hall = MB("hall")
    W = 16.0; D = 16.0; H = 8.0; y0 = 2.0
    hall.box((0, y0 + D / 2, H / 2), (W, D, H), brick, tile=2.0, skip=('bottom', 'front'))
    hd = wall_with_arch(hall, -W / 2, W / 2, 0.0, H, y0, 2.4, 2.4, 0.9, 0.0, brick, tile=2.0, n=6)
    arch_reveal(hall, hd, y0, y0 + 0.5, plaster, tile=1.5)
    # tile frieze + kufic band under the roof line on all four sides
    hall.box((0, y0 + D / 2, H - 0.45), (W + 0.06, D + 0.06, 0.7), kufic, tile=2.8, skip=('top', 'bottom'))
    hall.box((0, y0 + D / 2, H + 0.12), (W + 0.4, D + 0.4, 0.24), cream, skip=())
    # side arcades: blind pointed arches with tile spandrels
    for side in (-1, 1):
        x = side * (W / 2 + 0.01)
        for i in range(5):
            yc = y0 + 1.8 + i * 3.1
            arch = pointed_arch(1.8, 2.6, 1.3, 8)
            pts = [(-0.9, 0.3)] + arch + [(0.9, 0.3)]
            vs = [(x, yc + p[0] * -side, p[1]) for p in pts]
            hall.face(vs, navy)
            # tile frame around each arch
            hall.face([(x + side * 0.005, yc - 1.2, 0.2), (x + side * 0.005, yc + 1.2, 0.2), (x + side * 0.005, yc + 1.2, 4.4), (x + side * 0.005, yc - 1.2, 4.4)][::side], tile, tile=1.2)
    objs.append(hall.obj())

    # ---- drum + dome over the hall
    dm = MB("dome")
    dc = (0, y0 + D / 2 + 1.0, H + 0.24)
    R = 4.6
    # square-to-round transition (octagonal zone)
    dm.lathe([(R * 1.12, 0), (R * 1.12, 1.0), (R * 1.02, 1.3)], brick, seg=8, c=dc, urep=8, vscale=0.5)
    drum_z = dc[2] + 1.3
    dm.lathe([(R, 0), (R, 3.2)], brick, seg=32, c=(dc[0], dc[1], drum_z), urep=10, vscale=0.5)
    dm.lathe([(R + 0.05, 2.5), (R + 0.05, 3.2)], kufic, seg=32, c=(dc[0], dc[1], drum_z), urep=12, vscale=1.4)
    # drum windows: 12 pointed arch panels
    for i in range(12):
        a = i * math.tau / 12
        ca, sa = math.cos(a), math.sin(a)
        rr = R + 0.02
        arch = pointed_arch(0.9, 1.5, 0.6, 6)
        pts = [(-0.45, 0.4)] + arch + [(0.45, 0.4)]
        vs = []
        for (px, pz) in pts:
            vs.append((dc[0] + ca * rr - sa * px, dc[1] + sa * rr + ca * px, drum_z + pz))
        dm.face(vs[::-1], glass)
    # the dome itself (tile), lip ring, finial
    dome_z = drum_z + 3.2
    dm.lathe([(R + 0.25, 0), (R + 0.25, 0.25), (R, 0.3)], cream, seg=32, c=(dc[0], dc[1], dome_z))
    dm.lathe(persian_dome_profile(R, 6.4), dome, seg=40, c=(dc[0], dc[1], dome_z + 0.3), urep=6, vscale=0.35)
    top = dome_z + 0.3 + 6.4 * 1.08
    dm.lathe([(0.0, 0), (0.18, 0.05), (0.12, 0.5), (0.28, 0.75), (0.1, 1.0), (0.2, 1.25), (0.0, 1.9)], gold, seg=12, c=(dc[0], dc[1], top - 0.15))
    objs.append(dm.obj())

    # ---- pishtaq (monumental portal), front plane y=0, 10 m wide, 13.5 m tall, 2 m deep
    pw = 10.0; ph = 13.5; pd = 2.0
    pk = MB("pishtaq")
    aw = 5.6; spring = 6.2; rise = 3.2
    arch = wall_with_arch(pk, -pw / 2, pw / 2, 0.0, ph, 0.0, aw, spring, rise, 0.0, tile, tile=3.2)
    # fill the side strips above springing that the fan skipped (left/right of arch up to top)
    # frame band (kufic) around the portal: top + sides, slightly proud
    pk.box((0, -0.06, ph - 0.7), (pw, 0.12, 1.0), kufic, tile=2.2, skip=('back',))
    for s in (-1, 1):
        pk.box((s * (pw / 2 - 0.4), -0.06, ph / 2 - 0.5), (0.8, 0.12, ph - 1.0), kufic, tile=2.2, skip=('back',))
        # turquoise corner columns (engaged)
        pk.lathe([(0.32, 0), (0.32, 0.6), (0.24, 0.8), (0.24, spring - 0.4), (0.34, spring - 0.1), (0.28, spring)], turq,
                 seg=12, c=(s * (aw / 2 + 0.36), -0.25, 0.0), urep=2)
    # sides + top + back of the portal block
    pk.box((-pw / 2, pd / 2, ph / 2), (0.02, pd, ph), brick, tile=2.0, skip=('right',))
    pk.box((pw / 2, pd / 2, ph / 2), (0.02, pd, ph), brick, tile=2.0, skip=('left',))
    pk.box((0, pd / 2, ph + 0.15), (pw + 0.5, pd + 0.5, 0.3), cream)
    # recess: arch reveal (tile) back to the inner wall at y = pd - 0.3
    arch_reveal(pk, arch, 0.0, pd - 0.3, tile, tile=2.4)
    # muqarnas hood inside the arch head
    muqarnas(pk, 0.0, 0.05, pd - 0.45, aw - 0.2, spring - 0.2, rise, turq, cream, tiers=5)
    # inner wall: plaster + doorway (wooden doors) + small arched window above
    back_y = pd - 0.3
    # inner wall with a real doorway: side panels, fan over the door, arch head above springing
    door = pointed_arch(2.4, 2.4, 0.9, 6)
    ha = aw / 2
    pk.face([(-ha, back_y, 0.0), (-1.2, back_y, 0.0), (-1.2, back_y, spring), (-ha, back_y, spring)][::-1], plaster, 1.5)
    pk.face([(1.2, back_y, 0.0), (ha, back_y, 0.0), (ha, back_y, spring), (1.2, back_y, spring)][::-1], plaster, 1.5)
    for i in range(len(door) - 1):
        (xa, za), (xb, zb) = door[i], door[i + 1]
        pk.face([(xa, back_y, za), (xb, back_y, zb), (xb, back_y, spring), (xa, back_y, spring)][::-1], plaster, 1.5)
    pk.face([(p[0], back_y, p[1]) for p in arch], plaster, 1.5)
    # door passage through to the hall (jambs + soffit), tiled
    arch_reveal(pk, door, back_y, y0 + 0.5, tile, tile=1.0)
    # two wooden door leaves, hinged at the jambs (objects door_l / door_r, origin on the hinge)
    wood.use_backface_culling = False
    left_half = [p for p in door if p[0] <= 1e-6]          # (-1.2, 2.4) .. apex
    right_half = [p for p in door if p[0] >= -1e-6]        # apex .. (1.2, 2.4)
    for s2, nm in ((-1, "door_l"), (1, "door_r")):
        lf = MB(nm)
        if s2 < 0:
            pts = [(0.0, 0.0), (1.2, 0.0)] + [(p[0] + 1.2, p[1]) for p in reversed(left_half)]
        else:
            pts = [(-1.2, 0.0), (0.0, 0.0)] + [(p[0] - 1.2, p[1]) for p in reversed(right_half)]
        lf.face([(x, 0.0, z) for (x, z) in pts], wood)
        for j in range(5):
            for i in range(2):
                lf.box((-s2 * (0.3 + i * 0.55), -0.03, 0.5 + j * 0.45), (0.06, 0.03, 0.06), gold)
        o = lf.obj()
        o.location = (s2 * 1.2, back_y + 0.04, 0.0)
        objs.append(o)
    win = pointed_arch(1.4, 4.0, 0.8, 6)
    wpts = [(-0.7, 3.2)] + win + [(0.7, 3.2)]
    pk.face([(p[0], back_y - 0.02, p[1]) for p in reversed(wpts)], glass)
    # tile dado around the inner walls
    pk.box((0, back_y - 0.03, 0.5), (aw - 0.1, 0.02, 1.0), tile, tile=0.8, skip=('back',))
    # steps
    for i in range(3):
        pk.box((0, -0.5 - i * 0.35, 0.08 + (2 - i) * 0.16), (aw + 1.0 + i * 0.6, 0.35, 0.16), cream)
    objs.append(pk.obj())

    # ---- minarets flanking the portal
    for s in (-1, 1):
        mn = MB("minaret_l" if s < 0 else "minaret_r")
        c = (s * (pw / 2 + 0.95), 1.0, 0.0)
        mn.lathe([(1.05, 0), (1.05, 3.0)], brick, seg=12, c=c, urep=3, vscale=0.5)        # base (octagon-ish)
        mn.lathe([(0.95, 3.0), (0.85, 15.5)], tile, seg=20, c=c, urep=2, vscale=0.33)       # tiled shaft
        for zb in (6.0, 10.5):
            mn.lathe([(0.9, zb), (0.9, zb + 0.6)], kufic, seg=20, c=c, urep=4, vscale=1.5)
        # muqarnas corbel ring + balcony
        mn.lathe([(0.85, 15.5), (1.0, 15.9), (1.2, 16.3), (1.38, 16.6)], turq, seg=20, c=c)
        mn.lathe([(1.4, 16.6), (1.4, 16.75)], cream, seg=20, c=c, cap_top=True)
        # balustrade: little posts + rail
        for i in range(16):
            a = i * math.tau / 16
            mn.box((c[0] + math.cos(a) * 1.32, c[1] + math.sin(a) * 1.32, 17.1), (0.07, 0.07, 0.7), cream)
        mn.lathe([(1.36, 17.42), (1.36, 17.5), (1.28, 17.5)], cream, seg=20, c=c)
        # lantern, cap, finial
        mn.lathe([(0.65, 16.75), (0.65, 18.6)], tile, seg=16, c=c, urep=2)
        mn.lathe([(0.8, 18.6), (0.8, 18.75)], cream, seg=16, c=c)
        mn.lathe(persian_dome_profile(0.78, 1.5, 8), dome, seg=16, c=(c[0], c[1], 18.75), urep=2, vscale=0.6)
        mn.lathe([(0.0, 0), (0.08, 0.02), (0.06, 0.3), (0.13, 0.42), (0.0, 0.85)], gold, seg=8, c=(c[0], c[1], 18.75 + 1.6))
        objs.append(mn.obj())

    # ---- hall interior (faces turned inward; materials double sided so orientation never hides them)
    carpet = mat("m_carpet", img=image("carpet", tex_carpet()), rough=0.95)
    for mm in (carpet, tile, plaster, kufic, navy, cream, wood, gold, turq):
        mm.use_backface_culling = False
    hin = MB("hall_in")
    t = 0.5
    xi0, xi1 = -W / 2 + t, W / 2 - t
    yi0, yi1 = y0 + t, y0 + D - t
    # carpet rows (1.2 m prayer rows) over the whole floor
    hin.face([(xi0, yi0, 0.03), (xi1, yi0, 0.03), (xi1, yi1, 0.03), (xi0, yi1, 0.03)], carpet, tile=1.2)
    # walls: tile dado (0..1.3), plaster field, kufic frieze under the ceiling
    def inner_wall(a, b, axis, at, inward):
        for (z0, z1, m, tl) in ((0.0, 1.3, tile, 1.0), (1.3, H - 1.2, plaster, 1.5), (H - 1.2, H - 0.5, kufic, 0.7)):
            if axis == 'y':
                q = [(a, at, z0), (b, at, z0), (b, at, z1), (a, at, z1)]
            else:
                q = [(at, a, z0), (at, b, z0), (at, b, z1), (at, a, z1)]
            hin.face(q if inward > 0 else q[::-1], m, tl)
    inner_wall(xi0, xi1, 'y', yi1, 1)            # back (qibla) wall
    inner_wall(yi0, yi1, 'x', xi0, 1)
    inner_wall(yi0, yi1, 'x', xi1, -1)
    # front wall inside, with the doorway
    hd2 = wall_with_arch(hin, xi0, xi1, 0.0, H - 0.5, yi0, 2.4, 2.4, 0.9, 0.0, plaster, tile=1.5, n=6)
    # ceiling: navy with a gold girih roundel under the dome
    hin.face([(xi0, yi0, H - 0.5), (xi1, yi0, H - 0.5), (xi1, yi1, H - 0.5), (xi0, yi1, H - 0.5)], navy)
    hin.lathe([(3.2, H - 0.52), (0.0, H - 0.52)], tile, seg=24, c=(0, y0 + D / 2 + 1.0, 0), urep=4)
    # mihrab: tiled pointed niche with a muqarnas head in the qibla wall
    mh = pointed_arch(1.8, 2.4, 1.2, 8)
    mpts = [(-0.9, 0.0)] + mh + [(0.9, 0.0)]
    hin.face([(p[0] * 1.35, yi1 - 0.01, p[1] * 1.15) for p in mpts], kufic, tile=0.9)
    hin.face([(p[0], yi1 - 0.02, p[1]) for p in mpts], tile, tile=0.6)
    arch_reveal(hin, mh, yi1 - 0.45, yi1 - 0.02, turq)
    hin.face([(p[0], yi1 - 0.45, p[1]) for p in mpts], tile, tile=0.5)
    muqarnas(hin, 0.0, yi1 - 0.45, 0.4, 1.7, 2.3, 1.1, turq, cream, tiers=4)
    # minbar: wooden stair-pulpit right of the mihrab
    for i in range(7):
        hin.box((2.3, yi1 - 2.2 + i * 0.28, 0.12 + i * 0.13), (0.9, 0.3, 0.24 + i * 0.26), wood)
    hin.box((2.3, yi1 - 0.3, 1.5), (1.0, 0.5, 0.08), wood)
    for s3 in (-1, 1):
        hin.box((2.3 + s3 * 0.47, yi1 - 1.2, 1.0), (0.06, 2.2, 2.0), wood)
    # four columns with tiled bases and capitals
    for cxp in (-3.6, 3.6):
        for cyp in (y0 + 5.2, y0 + 10.8):
            hin.lathe([(0.45, 0.0), (0.45, 0.9)], tile, seg=12, c=(cxp, cyp, 0.0), urep=2)
            hin.lathe([(0.32, 0.9), (0.32, H - 1.2)], cream, seg=12, c=(cxp, cyp, 0.0), urep=1)
            hin.lathe([(0.32, H - 1.2), (0.55, H - 0.8), (0.55, H - 0.5)], turq, seg=12, c=(cxp, cyp, 0.0))
    # inner side windows (glowing arched panels)
    for side in (-1, 1):
        x = side * (xi1 - 0.01)
        for i in range(4):
            yc = y0 + 3.5 + i * 3.4
            arch = pointed_arch(1.2, 4.2, 0.9, 6)
            pts = [(-0.6, 2.6)] + arch + [(0.6, 2.6)]
            hin.face([(x, yc + p[0], p[1]) for p in pts], mat("m_winlight", color=hexc('#F4E7C1'), rough=0.5, emit=(hexc('#FFE8B0'), 1.6)))
    objs.append(hin.obj())

    # ---- entrance paving strip in front of the portal (stays inside the reserved plot)
    gr = MB("forecourt")
    gr.box((0, -0.8, 0.03), (12.0, 1.6, 0.06), mat("m_pave", img=image("pave", tex_stone(256, '#CFC3AA', 13, 8, 4)), rough=0.8), tile=3.0, skip=('bottom',))
    objs.append(gr.obj())
    export(os.path.join(OUT, "mosque.glb"), objs)

# ------------------------------------------------------------ SHOPFRONTS
STYLES = {
    # name: (upper cladding, pilaster, awning colours or None for canopy, sign frame colour)
    "stone":   ("stone", '#3A3A3A', ('#2F6B3F', '#F4EBDD'), '#1E1E1E'),
    "brick":   ("brick", '#4A2E1E', ('#B22222', '#F4EBDD'), '#2B1A10'),
    "modern":  ("plaster", '#2C3440', None, '#111820'),
    "tile":    ("stone", '#1F3B57', ('#1F5FA0', '#F4EBDD'), '#0E2033'),
}

def build_shopfront(kind, style, W, H):
    reset()
    _IMG_CACHE.clear(); _MAT_CACHE.clear()
    clad_kind, pil_hex, awn, frame_hex = STYLES[style]
    if clad_kind == "stone":
        clad = mat("sf_stone", img=image("stone", tex_stone()), rough=0.75)
    elif clad_kind == "brick":
        clad = mat("sf_brick", img=image("brick", tex_brick(512, '#B9774A')), rough=0.85)
    else:
        clad = mat("sf_plaster", img=image("plaster", tex_plaster(256, '#DCD6CC')), rough=0.85)
    pil = mat("sf_pilaster", color=hexc(pil_hex), rough=0.4, metal=0.3)
    frame = mat("sf_frame", color=hexc(frame_hex), rough=0.35, metal=0.5)
    alu = mat("sf_alu", color=hexc('#9DA3A8'), rough=0.3, metal=0.9)
    shutter = mat("sf_shutter", img=image("shutter", tex_shutter()), rough=0.4, metal=0.7)
    cream = mat("sf_cream", color=hexc('#EDE4D3'), rough=0.6)
    dark = mat("sf_dark", color=hexc('#1A1A1A'), rough=0.6)
    glassm = mat("sf_upper_glass", img=image("glass", tex_glass()), rough=0.1)
    iron = mat("sf_iron", color=hexc('#202224'), rough=0.5, metal=0.8)
    lamp = mat("sf_lamp", color=hexc('#FFF2D0'), rough=0.3, emit=(hexc('#FFE9B0'), 2.0))
    objs = []
    gh = 4.4; door_w = 2.4; door_h = 3.0
    mb = MB("front")
    half = W / 2
    # pilasters at the ends and around the door (proud by 0.12 m)
    for x in (-half + 0.25, half - 0.25):
        mb.box((x, -0.06, gh / 2), (0.5, 0.14, gh), pil, skip=('back',))
    for s in (-1, 1):
        mb.box((s * (door_w / 2 + 0.17), -0.05, 1.65), (0.34, 0.1, 3.3), pil, skip=('back',))
    # storefront window frames + mullions + kick plate
    seg = (W - door_w) / 2
    for s in (-1, 1):
        x0 = s * (door_w / 2 + 0.35); x1 = s * (half - 0.5)
        lo, hi = min(x0, x1), max(x0, x1)
        mb.box(((lo + hi) / 2, -0.04, 0.35), (hi - lo, 0.08, 0.7), dark, skip=('back',))       # stall riser
        mb.box(((lo + hi) / 2, -0.06, 0.72), (hi - lo, 0.12, 0.05), alu, skip=('back',))      # sill
        mb.box(((lo + hi) / 2, -0.05, 3.3), (hi - lo, 0.1, 0.08), alu, skip=('back',))        # head
        nm = max(1, int((hi - lo) / 1.6))
        for i in range(1, nm):
            x = lo + (hi - lo) * i / nm
            mb.box((x, -0.05, 2.0), (0.06, 0.08, 2.6), alu, skip=('back',))
    # door frame + transom
    mb.box((0, -0.05, door_h + 0.04), (door_w + 0.1, 0.1, 0.08), alu, skip=('back',))
    # roller shutter boxes above glazing (very Tehran)
    mb.box((0, -0.16, 3.5), (W - 1.0, 0.32, 0.32), shutter, tile=1.0, skip=('back',))
    # fascia / sign frame (the game puts the Label3D text on it at y=3.82 Godot)
    mb.box((0, -0.2, 3.95), (W - 1.0, 0.08, 1.05), frame, skip=('back',))
    mb.box((0, -0.26, 3.95), (W - 0.8, 0.04, 0.06), alu, skip=())   # top lip light strip support
    for i in range(max(2, int(W / 3))):
        x = -W / 2 + 1.2 + i * ((W - 2.4) / max(1, int(W / 3) - 1))
        mb.box((x, -0.45, 4.52), (0.12, 0.4, 0.05), iron)
        mb.box((x, -0.62, 4.48), (0.22, 0.12, 0.08), lamp)
    objs.append(mb.obj())
    # awning (striped canvas, sloped) or flat metal canopy
    aw = MB("awning")
    if awn:
        stripes = mat("sf_awning", img=image("awn", tex_stripes(256, awn[0], awn[1], 10)), rough=0.85)
        for s in (-1, 1):
            x0 = s * (door_w / 2 + 0.4); x1 = s * (half - 0.45)
            lo, hi = min(x0, x1), max(x0, x1)
            z_top = 3.3; z_bot = 2.75; proj = 1.2
            uvs = [(0, 1), (1, 1), (1, 0), (0, 0)]
            ww = (hi - lo) / 1.0
            aw.face([(lo, -0.05, z_top), (lo, -proj, z_bot), (hi, -proj, z_bot), (hi, -0.05, z_top)], stripes,
                    uvs=[(0, 1), (0, 0), (ww, 0), (ww, 1)])
            aw.face([(lo, -proj, z_bot), (lo, -proj, z_bot - 0.25), (hi, -proj, z_bot - 0.25), (hi, -proj, z_bot)], stripes,
                    uvs=[(0, 1), (0, 0), (ww, 0), (ww, 1)])
            for x in (lo, hi):
                aw.face([(x, -0.05, z_top), (x, -proj, z_bot), (x, -proj, z_bot - 0.25)], stripes)
    else:
        aw.box((0, -0.7, 3.32), (W - 0.6, 1.4, 0.1), alu, skip=())
        aw.box((0, -1.39, 3.27), (W - 0.6, 0.02, 0.2), frame, skip=())
    objs.append(aw.obj())
    # upper floors: cladding panel + arched windows with sills, small balconies with iron rails
    if H > gh + 0.5:
        up = MB("upper")
        up.box((0, -0.03, gh + (H - gh) / 2), (W, 0.06, H - gh), clad, tile=2.0, skip=('back',))
        floors = int((H - gh) / 3.0)
        cols = max(1, int((W - 1.0) / 3.0))
        for f in range(floors):
            zb = gh + 0.3 + f * 3.0 + 0.6
            for c in range(cols):
                x = -((cols - 1) * 3.0) / 2 + c * 3.0
                a = pointed_arch(1.3, zb + 1.3, 0.45, 6) if style in ("brick", "tile") else None
                if a:
                    pts = [(x - 0.65, zb)] + [(x + p[0], p[1]) for p in a] + [(x + 0.65, zb)]
                else:
                    pts = [(x - 0.7, zb), (x - 0.7, zb + 1.7), (x + 0.7, zb + 1.7), (x + 0.7, zb)]
                up.face([(p[0], -0.07, p[1]) for p in reversed(pts)] if False else [(p[0], -0.07, p[1]) for p in pts][::-1], glassm,
                        uvs=None)
                # frame lines
                up.box((x, -0.09, zb - 0.06), (1.6, 0.16, 0.1), cream)        # sill
                up.box((x, -0.08, zb + 0.85), (0.05, 0.04, 1.7), frame)        # mullion
                if f % 2 == 0 and style != "modern":
                    # balcony slab + rail
                    up.box((x, -0.5, zb - 0.2), (1.9, 0.9, 0.08), cream)
                    up.box((x, -0.93, zb + 0.75), (1.9, 0.04, 0.04), iron)
                    for i in range(9):
                        up.box((x - 0.9 + i * 0.225, -0.93, zb + 0.28), (0.025, 0.025, 0.95), iron)
                    for s in (-1, 1):
                        up.box((x + s * 0.93, -0.5, zb + 0.75), (0.04, 0.88, 0.04), iron)
                        for i in range(4):
                            up.box((x + s * 0.93, -0.12 - i * 0.22, zb + 0.28), (0.025, 0.025, 0.95), iron)
            # floor band
            up.box((0, -0.08, gh + f * 3.0 + 0.15), (W, 0.12, 0.18), cream)
        # cornice
        up.box((0, -0.18, H - 0.1), (W + 0.2, 0.36, 0.28), cream)
        objs.append(up.obj())
    name = "shopfront_%s.glb" % kind
    export(os.path.join(OUT, name), objs)

# The specials in city.gd: kind -> (style, W, H). Must match City._specials().
SHOPS = {"restaurant": ("brick", 14, 7.6), "clothes": ("stone", 14, 10.0), "school": ("tile", 18, 7.6),
         "hostel": ("brick", 14, 10.0), "supermarket": ("modern", 18, 5.2), "phone": ("modern", 10, 10.0),
         "hospital": ("stone", 26, 13.0)}

if WHAT in ("all", "mosque"):
    build_mosque()
if WHAT in ("all", "shops"):
    for kind, (st, w, h) in SHOPS.items():
        build_shopfront(kind, st, w, h)
print("DONE")
