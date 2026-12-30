# -*- coding: utf-8 -*-
"""
Procedural low-poly vehicle generator for the Godot 4.3 mobile game "تهران بی‌مرز".
All geometry is generated from scratch in Blender python (original work, no brand
names, no logos, no imported assets). Shapes are only *inspired* by familiar
Iranian street traffic.

Blender space used here:  +Y = vehicle forward, +X = vehicle right, +Z = up.
Exported with export_yup=True so in glTF/Godot the vehicle faces -Z (Godot forward)
with +Y up and +X right. Units are metres.

Usage:
    blender -b --python build_cars.py -- [--only name1,name2] [--render]

Outputs (next to this file):
    <name>.glb, cars_report.json, renders/<name>.png
"""
import bpy, bmesh, math, json, os, sys, time
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
RENDERS = os.path.join(HERE, "renders")
ATLAS = os.path.join(HERE, "atlas.png")
os.makedirs(RENDERS, exist_ok=True)

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
ONLY = None
DO_RENDER = "--render" in argv
if "--only" in argv:
    ONLY = argv[argv.index("--only") + 1].split(",")

# --------------------------------------------------------------------------- #
# atlas regions (pixels in a 256x256 image) -> uv rectangles
# --------------------------------------------------------------------------- #
def R(x0, y0, x1, y1):
    return (x0 / 256.0, 1.0 - y1 / 256.0, x1 / 256.0, 1.0 - y0 / 256.0)  # u0,v0,u1,v1

REG = {
    "plate":   R(0, 0, 256, 56),
    "tread":   R(0, 56, 128, 120),
    "rim":     R(129, 57, 191, 119),
    "grille":  R(192, 56, 256, 120),
    "police":  R(0, 120, 128, 168),
    "ambu":    R(128, 120, 256, 168),
    "taxi":    R(0, 168, 128, 208),
    "busside": R(128, 168, 256, 208),
    "busled":  R(0, 208, 256, 240),
    "headlens": R(2, 242, 62, 254),
    "taillens": R(66, 242, 126, 254),
    "dash":    R(130, 242, 190, 254),
    "amber":   R(194, 242, 254, 254),
}

def quad_uv(key, flip=False):
    u0, v0, u1, v1 = REG[key]
    if flip:
        u0, u1 = u1, u0
    return [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]

# --------------------------------------------------------------------------- #
# materials
# --------------------------------------------------------------------------- #
_atlas_img = None

def atlas_image():
    global _atlas_img
    if _atlas_img is None:
        _atlas_img = bpy.data.images.load(ATLAS, check_existing=True)
    return _atlas_img

def make_mat(name, base=(0.8, 0.8, 0.8, 1), metallic=0.0, rough=0.5,
             emission=None, alpha=1.0, textured=False, double=False):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = base
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = rough
    if emission is not None:
        bsdf.inputs["Emission Color"].default_value = emission
        bsdf.inputs["Emission Strength"].default_value = 3.0
    if alpha < 1.0:
        bsdf.inputs["Alpha"].default_value = alpha
        for attr, val in (("surface_render_method", "BLENDED"), ("blend_method", "BLEND")):
            if hasattr(m, attr):
                try:
                    setattr(m, attr, val)
                except Exception:
                    pass
    if textured:
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = atlas_image()
        tex.interpolation = "Closest"
        tex.location = (-400, 200)
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    m.use_backface_culling = not double
    return m

def build_materials(paint_rgb, accent_rgb=(0.9, 0.9, 0.9), glass_tint=(0.10, 0.13, 0.15)):
    """Fresh material set for one vehicle. Material names are the Godot contract."""
    mats = {}
    mats["paint"] = make_mat("paint", (*paint_rgb, 1), metallic=0.35, rough=0.30, double=True)
    mats["accent"] = make_mat("accent", (*accent_rgb, 1), metallic=0.25, rough=0.35)
    mats["glass"] = make_mat("glass", (*glass_tint, 1), metallic=0.0, rough=0.05,
                             alpha=0.34, double=True)
    mats["light_head"] = make_mat("light_head", (1, 0.97, 0.9, 1), rough=0.12,
                                  emission=(1, 0.96, 0.86, 1))
    mats["light_tail"] = make_mat("light_tail", (0.75, 0.05, 0.06, 1), rough=0.15,
                                  emission=(0.9, 0.06, 0.06, 1))
    mats["light_beacon"] = make_mat("light_beacon", (0.08, 0.15, 0.85, 1), rough=0.15,
                                    emission=(0.1, 0.25, 1.0, 1))
    mats["chrome"] = make_mat("chrome", (0.86, 0.87, 0.89, 1), metallic=1.0, rough=0.18)
    mats["trim"] = make_mat("trim", (0.055, 0.055, 0.06, 1), metallic=0.1, rough=0.70, double=True)
    mats["interior"] = make_mat("interior", (0.13, 0.12, 0.12, 1), rough=0.80, double=True)
    mats["tyre"] = make_mat("tyre", (1, 1, 1, 1), rough=0.92, textured=True)
    mats["rim"] = make_mat("rim", (1, 1, 1, 1), metallic=0.85, rough=0.25, textured=True)
    mats["decal"] = make_mat("decal", (1, 1, 1, 1), rough=0.45, textured=True, double=True)
    mats["decal_lit"] = make_mat("decal_lit", (1, 1, 1, 1), rough=0.4, textured=True,
                                 emission=(1, 1, 1, 1), double=True)
    return mats

# --------------------------------------------------------------------------- #
# tiny mesh builder
# --------------------------------------------------------------------------- #
class MB:
    def __init__(self):
        self.v = []
        self.f = []      # (indices, matname, uvs|None, smooth)

    def vert(self, x, y, z):
        self.v.append((x, y, z))
        return len(self.v) - 1

    def face(self, idx, mat, uvs=None, smooth=False):
        if len(set(idx)) < 3:
            return
        self.f.append((list(idx), mat, uvs, smooth))

    def quad(self, a, b, c, d, mat, uvs=None, smooth=False):
        self.face([a, b, c, d], mat, uvs, smooth)

    def add_quad_pts(self, p0, p1, p2, p3, mat, uvs=None, smooth=False):
        i = [self.vert(*p) for p in (p0, p1, p2, p3)]
        self.face(i, mat, uvs, smooth)

    def add_box(self, center, size, mat, uvs_key=None, taper=1.0):
        cx, cy, cz = center
        sx, sy, sz = (s / 2.0 for s in size)
        tx = sx * taper
        p = [(cx - sx, cy - sy, cz - sz), (cx + sx, cy - sy, cz - sz),
             (cx + sx, cy + sy, cz - sz), (cx - sx, cy + sy, cz - sz),
             (cx - tx, cy - sy, cz + sz), (cx + tx, cy - sy, cz + sz),
             (cx + tx, cy + sy, cz + sz), (cx - tx, cy + sy, cz + sz)]
        b = [self.vert(*q) for q in p]
        uv = quad_uv(uvs_key) if uvs_key else None
        self.quad(b[0], b[3], b[2], b[1], mat)            # bottom
        self.quad(b[4], b[5], b[6], b[7], mat)            # top
        self.quad(b[0], b[1], b[5], b[4], mat, uv)        # -Y (rear)
        self.quad(b[2], b[3], b[7], b[6], mat, uv)        # +Y (front)
        self.quad(b[1], b[2], b[6], b[5], mat, uv)        # +X
        self.quad(b[3], b[0], b[4], b[7], mat, uv)        # -X
        return b

    def to_object(self, name, mats, origin=(0, 0, 0), smooth_all=False):
        me = bpy.data.meshes.new(name)
        verts = [(x - origin[0], y - origin[1], z - origin[2]) for x, y, z in self.v]
        me.from_pydata(verts, [], [fc[0] for fc in self.f])
        used = []
        for _, mat, _, _ in self.f:
            if mat not in used:
                used.append(mat)
        for mname in used:
            me.materials.append(mats[mname])
        uvl = me.uv_layers.new(name="UVMap")
        for pi, poly in enumerate(me.polygons):
            idx, mat, uvs, smooth = self.f[pi]
            poly.material_index = used.index(mat)
            poly.use_smooth = smooth or smooth_all
            if uvs:
                for k, li in enumerate(poly.loop_indices):
                    uvl.data[li].uv = uvs[k % len(uvs)]
        me.validate(clean_customdata=False)
        me.update()
        ob = bpy.data.objects.new(name, me)
        ob.location = origin
        bpy.context.collection.objects.link(ob)
        return ob

def recalc(ob):
    me = ob.data
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()

# --------------------------------------------------------------------------- #
# curve helpers
# --------------------------------------------------------------------------- #
def ss(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3 - 2 * t)

def curve(pts, x):
    """Smooth piecewise interpolation over sorted (x, value) control points."""
    if x <= pts[0][0]:
        return pts[0][1]
    if x >= pts[-1][0]:
        return pts[-1][1]
    for i in range(len(pts) - 1):
        x0, v0 = pts[i]
        x1, v1 = pts[i + 1]
        if x0 <= x <= x1:
            u = ss((x - x0) / (x1 - x0)) if x1 > x0 else 0.0
            return v0 + (v1 - v0) * u
    return pts[-1][1]

def stations(keys, step=0.26, limit=30):
    keys = sorted(set(round(k, 4) for k in keys))
    out = []
    for i in range(len(keys) - 1):
        a, b = keys[i], keys[i + 1]
        n = max(1, min(6, int(round((b - a) / step))))
        for k in range(n):
            out.append(a + (b - a) * k / n)
    out.append(keys[-1])
    if len(out) > limit:                       # thin out, keep key stations
        keep = set(keys)
        thinned = [f for j, f in enumerate(out) if round(f, 4) in keep or j % 2 == 0]
        out = thinned
    return out
# --------------------------------------------------------------------------- #
# the car builder (v2: real wheel arches, cut door openings, 4 doors)
# --------------------------------------------------------------------------- #
DOOR_OPEN_DEG = {"door_l": -68.0, "door_r": 68.0, "door_rl": -65.0, "door_rr": 65.0}

def merge_stations(keys, step, protect=()):
    keys = sorted(set(round(k, 4) for k in keys))
    out = []
    for i in range(len(keys) - 1):
        a, b = keys[i], keys[i + 1]
        n = max(1, int(math.ceil((b - a) / step - 1e-6)))
        for k in range(n):
            out.append(a + (b - a) * k / n)
    out.append(keys[-1])
    prot = set(round(p, 4) for p in protect)
    res = []
    for f in out:
        if res and f - res[-1] < 0.012 and round(f, 4) not in prot:
            continue
        if res and f - res[-1] < 0.012 and round(res[-1], 4) not in prot:
            res[-1] = f
            continue
        res.append(f)
    return res

def flip_if_inward(ob, side):
    """make an open patch face away from the car centre (side = -1 left, +1 right)."""
    me = ob.data
    s = sum((p.normal.x * side) * p.area for p in me.polygons)
    if s < 0:
        for p in me.polygons:
            p.flip()
        me.update()

def build_vehicle(spec):
    name = spec["name"]
    mats = build_materials(spec["paint"], spec.get("accent", (0.92, 0.92, 0.93)),
                           spec.get("glass_tint", (0.10, 0.13, 0.15)))
    objs = []
    L, W, H = spec["L"], spec["W"], spec["H"]
    hw = W / 2.0
    wb, wr, ww = spec["wb"], spec["wr"], spec["ww"]
    style = spec["style"]
    boxy = style in ("van", "bus")
    fF, fR = wb / 2.0, -wb / 2.0
    nose, tail = L / 2.0, -L / 2.0
    z_bot = spec.get("z_bot", wr * 0.52)
    z_sill = spec.get("z_sill", wr * 1.35)
    belt = spec["belt"]
    roof = spec.get("roof_z", H)
    cowl, roof_f, roof_r, rgb = spec["cowl"], spec["roof_f"], spec["roof_r"], spec["rgb"]
    fb = spec.get("bpillar", (roof_f + roof_r) / 2.0)
    pw = spec.get("bpillar_w", 0.055)
    shoulder = spec.get("shoulder", 0.985 if boxy else 0.93)
    tumble = spec.get("tumble", 0.04 if boxy else 0.17)
    crown = spec.get("crown", 0.012 if boxy else 0.035)
    R_arch = wr + spec.get("arch_gap", 0.05)
    track = spec.get("track", hw - ww * 0.55 - 0.02)

    nose_z = spec.get("nose_z", belt - 0.16)
    tail_z = spec.get("tail_z", belt - 0.10)
    deck_z = spec.get("deck_z", belt)
    top_pts = [(tail, tail_z), (tail + 0.14, tail_z + 0.05), (rgb - 0.05, deck_z),
               (rgb, deck_z), (cowl, belt), (cowl + 0.30, belt - 0.015),
               (nose - 0.30, nose_z + 0.05), (nose - 0.10, nose_z), (nose, nose_z - 0.05)]
    if "top_pts" in spec:
        top_pts = spec["top_pts"]
    top_pts = sorted(top_pts, key=lambda p: p[0])
    wscale = sorted(spec.get("wscale", [(tail, 0.80), (tail + 0.35, 0.95), (fR, 1.0),
                                        (fF, 1.0), (nose - 0.40, 0.97), (nose, 0.76)]),
                    key=lambda p: p[0])

    def W_at(f):
        return hw * curve(wscale, f)

    def TOP(f):
        return curve(top_pts, f)

    def arch_z(f):
        for a in (fF, fR):
            d = abs(f - a)
            if d <= R_arch + 1e-6:
                return wr + math.sqrt(max(0.0, R_arch * R_arch - d * d))
        return None

    def in_cabin(f):
        return rgb - 1e-4 <= f <= cowl + 1e-4

    # ---- doors: (name, side, f_rear, f_front/hinge) ---------------------- #
    doors = spec.get("doors")
    if doors is None:
        if spec.get("four_door", style in ("sedan", "suv")) and spec.get("rear_seat", True):
            d0 = spec.get("rdoor_f0", fR + 0.12)
            doors = [("door_l", -1, fb + pw, spec.get("door_f1", cowl)),
                     ("door_r", 1, fb + pw, spec.get("door_f1", cowl)),
                     ("door_rl", -1, d0, fb - pw), ("door_rr", 1, d0, fb - pw)]
        else:
            d0 = spec.get("door_f0", fb - pw)
            doors = [("door_l", -1, d0, spec.get("door_f1", cowl)),
                     ("door_r", 1, d0, spec.get("door_f1", cowl))]
    door_mb = {d[0]: MB() for d in doors}
    door_gl = {d[0]: MB() for d in doors}

    def door_at(side, fm, upper=False):
        for nm, sd, f0, f1 in doors:
            if sd != side:
                continue
            if upper:
                lo = f0 if spec.get("rear_quarter_glass") or f0 >= roof_r else max(f0, roof_r)
                if lo <= fm <= min(f1, cowl):
                    return nm
            elif f0 <= fm <= f1:
                return nm
        return None

    # ---- stations ------------------------------------------------------------ #
    keys = [tail, tail + 0.05, tail + 0.16, rgb, roof_r, roof_f, cowl, fb - pw, fb + pw,
            nose - 0.16, nose - 0.05, nose]
    for _, _, f0, f1 in doors:
        keys += [f0, f1]
    protect = list(keys)
    for a in (fF, fR):
        for k in range(9):
            keys.append(a + R_arch * math.cos(math.pi * k / 8.0))
        keys += [a - R_arch - 0.015, a + R_arch + 0.015]
        protect += [a - R_arch, a + R_arch, a - R_arch - 0.015, a + R_arch + 0.015]
    keys += spec.get("extra_stations", [])
    for p0, p1 in spec.get("pillars", []):
        keys += [p0, p1]; protect += [p0, p1]
    keys = [f for f in keys if tail <= f <= nose]
    sts = merge_stations(keys, spec.get("station_step", 0.16), protect)

    # ---- lower body loft ------------------------------------------------------ #
    body = MB()
    rings = []
    ring_xz = []
    for f in sts:
        w = W_at(f)
        zt = TOP(f)
        cab = in_cabin(f)
        zb = z_bot if abs(f) < L / 2 - 0.02 else z_bot + 0.05
        az = arch_z(f)
        zw = zb if az is None else max(zb, az)
        zs = min(z_sill, zt - 0.12)
        zs = max(zs, zw + 0.045) if az is not None else zs
        if cab:
            zt = belt + 0.02
        zbe = min(belt, zt - 0.03)
        zbe = max(zbe, zs + 0.04)
        zt = max(zt, zbe + 0.02)
        zmid = (zs + zbe) / 2.0
        xin = track - ww * 0.5 - 0.04
        half = [(xin - 0.06, zb),                # c1 floor
                (xin, zw),                       # c2 inner well wall top
                (w * 0.86, zw),                  # c3 well ceiling / rocker bottom
                (w * 0.965, zs),                 # c4 sill
                (w * 1.0, zmid),                 # c5 door mid
                (w * 0.985, zbe),                # c6 belt
                (w * (0.96 if cab else shoulder), zt - (0.0 if cab else 0.025)),  # c7
                (w * (0.70 if not boxy else 0.85), zt + (0 if cab else crown * 0.5))]  # c8
        ring = [(0.0, zb)] + half + [(0.0, zt + (0 if cab else crown))] + \
               [(-x, z) for x, z in reversed(half)]
        ring_xz.append(ring)
        rings.append([body.vert(x, f, z) for x, z in ring])
    NR = len(rings[0])                                  # 18

    def band_side(seg):
        return (seg, 1) if seg <= 8 else (17 - seg, -1)

    for k in range(len(sts) - 1):
        fm = (sts[k] + sts[k + 1]) / 2.0
        a, b = rings[k], rings[k + 1]
        cab = in_cabin(sts[k]) and in_cabin(sts[k + 1])
        for seg in range(NR):
            j = (seg + 1) % NR
            band, side = band_side(seg)
            if cab and band in (7, 8):
                continue
            mat = "paint"
            if band in (0, 1, 2):
                mat = "trim"
            zc = (body.v[a[seg]][2] + body.v[b[j]][2]) / 2.0
            for (a0, a1, zlo, zhi) in spec.get("accent_bands", []):
                if a0 <= fm <= a1 and zlo <= zc <= zhi and band in (3, 4, 5, 6):
                    mat = "accent"
            dn = door_at(side, fm) if band in (4, 5) else None
            if dn:
                p = [body.v[a[seg]], body.v[a[j]], body.v[b[j]], body.v[b[seg]]]
                door_mb[dn].add_quad_pts(*p, mat)
            else:
                body.quad(a[seg], a[j], b[j], b[seg], mat)
    # nose / tail caps (paint), split into fan around centre for clean triangulation
    for ring, cap_f, rev in ((rings[0], sts[0], True), (rings[-1], sts[-1], False)):
        cz = sum(body.v[i][2] for i in ring) / len(ring)
        c = body.vert(0.0, cap_f, cz)
        for i in range(NR):
            j = (i + 1) % NR
            tri = [ring[i], ring[j], c]
            body.face(list(reversed(tri)) if rev else tri, "paint")
    body_ob = body.to_object("body", mats)
    recalc(body_ob)
    objs.append(body_ob)

    # ---- greenhouse ------------------------------------------------------------ #
    cst = [f for f in sts if rgb - 1e-4 <= f <= cowl + 1e-4]

    def roof_t(f):
        if f >= roof_f:
            return 1.0 - ss((f - roof_f) / max(1e-4, cowl - roof_f))
        if f <= roof_r:
            return ss((f - rgb) / max(1e-4, roof_r - rgb))
        return 1.0

    gh = MB()
    grings = []
    for f in cst:
        t = roof_t(f)
        w = W_at(f)
        zb = belt + 0.02
        x0 = w * 0.96
        zr = zb + (roof - zb) * t
        wroof = w * (1.0 - tumble * t)
        dz = zr - zb
        half = [(x0, zb),
                (x0 + (wroof - x0) * 0.06, zb + dz * 0.05),
                (x0 + (wroof - x0) * 0.86, zb + dz * 0.88),
                (wroof * (0.985 if boxy else 0.97), zr),
                (wroof * 0.55, zr + crown * t)]
        ring = [(-x, z) for x, z in half] + [(0.0, zr + crown * 1.1 * t)] + \
               [(x, z) for x, z in reversed(half)]
        grings.append([gh.vert(x, f, z) for x, z in ring])
    pillars = spec.get("pillars", [])
    for k in range(len(cst) - 1):
        f0, f1 = cst[k], cst[k + 1]
        fm = (f0 + f1) / 2.0
        a, b = grings[k], grings[k + 1]
        in_ws = cowl > fm > roof_f
        in_bl = roof_r > fm > rgb
        in_bp = fb - pw <= fm <= fb + pw or any(p0 <= fm <= p1 for p0, p1 in pillars)
        for s in range(10):
            band, side = (s, -1) if s < 5 else (9 - s, 1)
            mat = "paint"
            if band == 0:
                mat = "trim"
            elif band == 1:
                if in_bp:
                    mat = "trim"
                elif in_bl and not spec.get("rear_quarter_glass"):
                    mat = "paint"
                else:
                    mat = "glass"
            elif band == 2:
                mat = "paint"
            else:
                mat = "glass" if (in_ws or in_bl) else "paint"
                if spec.get("roof_mat") and not (in_ws or in_bl):
                    mat = spec["roof_mat"]
            dn = None
            if band in (0, 1, 2) and not in_bp:
                dn = door_at(side, fm, upper=True)
                if band == 2 and in_ws:
                    dn = None                        # A-pillar stays on the body
            p = [gh.v[a[s]], gh.v[a[s + 1]], gh.v[b[s + 1]], gh.v[b[s]]]
            if dn and mat == "glass":
                door_gl[dn].add_quad_pts(*p, "glass")
            elif dn:
                door_mb[dn].add_quad_pts(*p, mat)
            else:
                gh.quad(a[s], a[s + 1], b[s + 1], b[s], mat)
    gh_ob = gh.to_object("glasshouse", mats)
    recalc(gh_ob)
    objs.append(gh_ob)

    # ---- door objects ---------------------------------------------------------- #
    door_info = []
    gap = 0.006
    for nm, side, f0, f1 in doors:
        mb = door_mb[nm]
        if not mb.f:
            continue
        # small shut-line gap at the front and rear edges
        mb.v = [(x, min(max(y, f0 + gap), f1 - gap), z) for x, y, z in mb.v]
        zs_ = [v[2] for v in mb.v]
        hz = (min(zs_) + max(zs_)) / 2.0
        hinge = (side * W_at(f1) * 1.0, f1 - gap, hz)
        # handle (on the outer skin near the rear edge)
        hy = f0 + 0.11
        hzz = belt - 0.09
        hx = side * (W_at(hy) * 0.998 + 0.012)
        gl = door_gl[nm]
        gl.v = [(x, min(max(y, f0 + gap), f1 - gap), z) for x, y, z in gl.v]
        gl.add_box((hx, hy, hzz), (0.025, 0.16, 0.035), "chrome")
        ob = mb.to_object(nm, mats, origin=hinge)
        flip_if_inward(ob, side)
        # inner shell = interior trim card, rim = trim
        base_n = len(ob.data.materials)
        for _ in range(base_n):
            ob.data.materials.append(mats["interior"])
        sol = ob.modifiers.new("shell", "SOLIDIFY")
        sol.thickness = 0.045
        sol.offset = -1.0
        sol.use_rim = True
        sol.material_offset = base_n
        sol.material_offset_rim = base_n
        objs.append(ob)
        go = gl.to_object(nm + "_glass", mats, origin=hinge)
        go.parent = ob
        go.location = (0, 0, 0)
        objs.append(go)
        door_info.append({"node": nm, "side": "left" if side < 0 else "right",
                          "hinge_edge": "front", "axis": "Y (vertical)",
                          "open_angle_deg": DOOR_OPEN_DEG.get(nm, -68.0 if side < 0 else 68.0),
                          "hinge_m_godot": [round(hinge[0], 3), round(hinge[2], 3),
                                            round(-hinge[1], 3)],
                          "length_m": round(f1 - f0, 3)})

    # ---- wheels ----------------------------------------------------------------#
    seg = spec.get("wheel_seg", 24)

    def wheel(nm, fx, sx):
        mb = MB()
        hwid = ww / 2.0
        rim_r = wr * 0.64
        prof = [(rim_r, -hwid * 0.92), (wr * 0.86, -hwid), (wr * 0.97, -hwid * 0.86),
                (wr, -hwid * 0.5), (wr, hwid * 0.5), (wr * 0.97, hwid * 0.86),
                (wr * 0.86, hwid), (rim_r, hwid * 0.92)]
        rows = []
        for i in range(seg):
            a = 2 * math.pi * i / seg
            ca, sa = math.cos(a), math.sin(a)
            rows.append([mb.vert(ax, r * ca, r * sa) for r, ax in prof])
        tu0, tv0, tu1, tv1 = REG["tread"]
        for i in range(seg):
            j = (i + 1) % seg
            u0 = tu0 + (tu1 - tu0) * (i % 2)
            u1 = tu0 + (tu1 - tu0) * ((i + 1) % 2)
            for k in range(len(prof) - 1):
                v0 = tv0 + (tv1 - tv0) * k / (len(prof) - 1)
                v1 = tv0 + (tv1 - tv0) * (k + 1) / (len(prof) - 1)
                mb.quad(rows[i][k], rows[j][k], rows[j][k + 1], rows[i][k + 1], "tyre",
                        [(u0, v0), (u1, v0), (u1, v1), (u0, v1)], smooth=True)
        ru0, rv0, ru1, rv1 = REG["rim"]
        rcu, rcv = (ru0 + ru1) / 2, (rv0 + rv1) / 2
        rsu, rsv = (ru1 - ru0) / 2, (rv1 - rv0) / 2
        for sgn, kidx in ((-1, 0), (1, len(prof) - 1)):
            ax = sgn * hwid * 0.92
            # recessed dish: a ring slightly inside, then the hub centre
            inner = [mb.vert(ax - sgn * 0.035, rim_r * 0.92 * math.cos(2 * math.pi * i / seg),
                             rim_r * 0.92 * math.sin(2 * math.pi * i / seg)) for i in range(seg)]
            cv = mb.vert(ax - sgn * 0.015, 0, 0)
            for i in range(seg):
                j = (i + 1) % seg
                a0 = 2 * math.pi * i / seg; a1 = 2 * math.pi * j / seg
                o0 = (rcu + rsu * math.cos(a0) * 0.98, rcv + rsv * math.sin(a0) * 0.98)
                o1 = (rcu + rsu * math.cos(a1) * 0.98, rcv + rsv * math.sin(a1) * 0.98)
                i0 = (rcu + rsu * math.cos(a0) * 0.90, rcv + rsv * math.sin(a0) * 0.90)
                i1 = (rcu + rsu * math.cos(a1) * 0.90, rcv + rsv * math.sin(a1) * 0.90)
                if sgn < 0:
                    mb.face([rows[i][kidx], rows[j][kidx], inner[j], inner[i]], "rim",
                            [o0, o1, i1, i0])
                    mb.face([cv, inner[i], inner[j]], "rim", [(rcu, rcv), i0, i1])
                else:
                    mb.face([rows[j][kidx], rows[i][kidx], inner[i], inner[j]], "rim",
                            [o1, o0, i0, i1])
                    mb.face([cv, inner[j], inner[i]], "rim", [(rcu, rcv), i1, i0])
        ob = mb.to_object(nm, mats, origin=(0, 0, 0))
        ob.location = (sx, fx, wr)
        recalc(ob)
        return ob

    for nm, fx, sx in (("wheel_fl", fF, -track), ("wheel_fr", fF, track),
                       ("wheel_rl", fR, -track), ("wheel_rr", fR, track)):
        objs.append(wheel(nm, fx, sx))

    # ---- lights ------------------------------------------------------------------ #
    det = MB()
    lh, lt = MB(), MB()
    nz = TOP(nose - 0.05)
    hz = spec.get("light_z", nz - 0.10)
    nw = W_at(nose)
    lw = spec.get("light_w", 0.26)
    lhh = spec.get("light_h", 0.10)
    tw_ = W_at(tail)
    tz = spec.get("tail_light_z", TOP(tail + 0.08) - 0.14)
    for sgn in (-1, 1):
        xc = sgn * (nw * 0.93 - lw / 2)
        lh.add_box((xc, nose + 0.004, hz), (lw, 0.04, lhh), "light_head")
        xt = sgn * (tw_ * 0.93 - lw / 2)
        lt.add_box((xt, tail - 0.004, tz), (lw, 0.04, 0.12), "light_tail")
        # amber indicator next to the head lamp
        det.add_quad_pts((sgn * nw * 0.97, nose + 0.026, hz - lhh / 2),
                         (sgn * (nw * 0.93 - lw - 0.002), nose + 0.026, hz - lhh / 2),
                         (sgn * (nw * 0.93 - lw - 0.002), nose + 0.026, hz - lhh / 2 + 0.03),
                         (sgn * nw * 0.97, nose + 0.026, hz - lhh / 2 + 0.03), "decal",
                         quad_uv("amber"))
    lh_ob = lh.to_object("light_head", mats); recalc(lh_ob); objs.append(lh_ob)
    lt_ob = lt.to_object("light_tail", mats); recalc(lt_ob); objs.append(lt_ob)

    # grille, bumpers, plates, mirrors
    gz = hz - 0.02
    gw = max(0.2, nw * 0.93 - lw - 0.03)
    det.add_quad_pts((-gw, nose + 0.006, gz - 0.09), (gw, nose + 0.006, gz - 0.09),
                     (gw, nose + 0.006, gz + 0.08), (-gw, nose + 0.006, gz + 0.08),
                     "decal", quad_uv("grille"))
    bz = spec.get("bumper_z", z_sill + 0.02)
    for yy, wv, s_ in ((nose - 0.07, W_at(nose - 0.07), 1), (tail + 0.07, W_at(tail + 0.07), -1)):
        det.add_box((0, yy, bz), (wv * 2.0 + 0.02, 0.20, 0.17), "trim", taper=0.97)
    pz = bz + 0.0
    det.add_quad_pts((-0.23, nose + 0.035, pz - 0.055), (0.23, nose + 0.035, pz - 0.055),
                     (0.23, nose + 0.035, pz + 0.055), (-0.23, nose + 0.035, pz + 0.055),
                     "decal", quad_uv("plate"))
    det.add_quad_pts((0.23, tail - 0.035, pz - 0.055), (-0.23, tail - 0.035, pz - 0.055),
                     (-0.23, tail - 0.035, pz + 0.055), (0.23, tail - 0.035, pz + 0.055),
                     "decal", quad_uv("plate", flip=True))
    my = min(cowl - 0.08, spec.get("mirror_f", cowl - 0.08))
    for sgn in (-1, 1):
        x = sgn * W_at(my)
        det.add_box((x + sgn * 0.03, my, belt + 0.04), (0.07, 0.04, 0.03), "trim")
        det.add_box((x + sgn * 0.085, my - 0.01, belt + 0.07), (0.10, 0.05, 0.09), "paint", taper=0.85)
    det_ob = det.to_object("details", mats); recalc(det_ob); objs.append(det_ob)

    # ---- interior ------------------------------------------------------------------ #
    inte = MB()
    fz = max(z_sill - 0.02, max((ring_xz[i][3][1] for i in range(len(sts))
                                 if in_cabin(sts[i])), default=z_sill) * 0.0 + z_sill - 0.02)
    cab_w = W_at(fb) * 0.90
    i_f0, i_f1 = rgb + 0.05, cowl + 0.05
    inte.add_box((0, (i_f0 + i_f1) / 2, fz - 0.02), (cab_w * 2, i_f1 - i_f0, 0.04), "interior")
    # inner side walls below the belt (so an open door shows a finished cabin)
    for sgn in (-1, 1):
        inte.add_box((sgn * cab_w * 1.02, (i_f0 + i_f1) / 2, (fz + belt) / 2),
                     (0.02, i_f1 - i_f0, belt - fz), "interior")
    # dashboard + console
    dash_y = cowl - 0.10
    inte.add_box((0, dash_y, belt - 0.12), (cab_w * 2, 0.36, 0.22), "interior", taper=0.98)
    inte.add_box((0, dash_y - 0.20, belt - 0.05), (cab_w * 1.9, 0.06, 0.06), "trim")
    inte.add_quad_pts((-0.55, dash_y - 0.181, belt - 0.15), (0.55, dash_y - 0.181, belt - 0.15),
                      (0.55, dash_y - 0.181, belt - 0.04), (-0.55, dash_y - 0.181, belt - 0.04),
                      "decal", quad_uv("dash"))
    dx = spec.get("driver_x", -0.35)
    seat_front_y = spec.get("seat_f", cowl - 0.80)
    if style not in ("bus",):
        inte.add_box((0, seat_front_y + 0.30, fz + 0.12), (0.18, 0.60, 0.20), "trim")
        fronts = (dx, -dx)
    else:
        fronts = (dx,)
    seat_rows = [(seat_front_y, True)]
    if spec.get("rear_seat", True) and style not in ("van", "bus", "pickup"):
        seat_rows.append((spec.get("seat_r", fb - 0.42), False))
    for sy, front in seat_rows:
        xs = fronts if front else (0.0,)
        for sx in xs:
            wseat = 0.48 if front else cab_w * 1.8
            inte.add_box((sx, sy, fz + 0.16), (wseat, 0.48, 0.16), "interior", taper=0.94)
            inte.add_box((sx, sy - 0.27, fz + 0.50), (wseat * 0.96, 0.11, 0.58), "interior", taper=0.9)
            if front:
                inte.add_box((sx, sy - 0.29, fz + 0.88), (0.24, 0.09, 0.16), "interior", taper=0.85)
    if style == "bus":
        # passenger benches along the cabin
        y = cowl - 2.2
        while y > rgb + 0.6:
            if not any(f0 - 0.2 < y < f1 + 0.2 for _, _, f0, f1 in doors):
                for sx in (-0.75, 0.75):
                    inte.add_box((sx, y, fz + 0.24), (0.85, 0.44, 0.10), "interior")
                    inte.add_box((sx, y - 0.22, fz + 0.55), (0.85, 0.06, 0.50), "interior")
            y -= 0.85
    int_ob = inte.to_object("interior", mats); recalc(int_ob); objs.append(int_ob)

    # steering wheel (own node, origin at the hub)
    st = MB()
    Rr, rr_ = 0.17, 0.02
    maj, mnr = 16, 6
    ringv = []
    for i in range(maj):
        a = 2 * math.pi * i / maj
        row = []
        for j in range(mnr):
            b = 2 * math.pi * j / mnr
            row.append(st.vert((Rr + rr_ * math.cos(b)) * math.cos(a),
                               (Rr + rr_ * math.cos(b)) * math.sin(a), rr_ * math.sin(b)))
        ringv.append(row)
    for i in range(maj):
        i2 = (i + 1) % maj
        for j in range(mnr):
            j2 = (j + 1) % mnr
            st.quad(ringv[i][j], ringv[i2][j], ringv[i2][j2], ringv[i][j2], "trim", smooth=True)
    st.add_box((0, -0.08, 0), (0.05, 0.17, 0.025), "trim")
    st.add_box((-0.09, 0.0, 0), (0.17, 0.05, 0.025), "trim")
    st.add_box((0.09, 0.0, 0), (0.17, 0.05, 0.025), "trim")
    st.add_box((0, 0, -0.01), (0.09, 0.09, 0.05), "interior")
    sw = st.to_object("steering_wheel", mats)
    sw.location = (dx, cowl - 0.36, belt - 0.02)
    sw.rotation_euler = (math.radians(spec.get("wheel_tilt", 64)), 0, 0)
    objs.append(sw)

    # ---- style extras ---------------------------------------------------------------- #
    extra = MB()
    for item in spec.get("extras", []):
        if item[0] == "box":
            _, c, s, m = item
            extra.add_box(c, s, m)
        elif item[0] == "decal":
            _, pts, key, m = item
            extra.add_quad_pts(*pts, m, quad_uv(key))
    if spec.get("pickup"):
        bed0, bed1 = spec["pickup"]
        bm = (bed0 + bed1) / 2
        bw = W_at(bm)
        bz = TOP(bm)
        extra.add_box((0, bm, bz + 0.012), (bw * 1.9, bed1 - bed0 - 0.1, 0.02), "trim")
        for sgn in (-1, 1):
            extra.add_box((sgn * (bw - 0.04), bm, bz + 0.17), (0.07, bed1 - bed0, 0.32), "paint")
        extra.add_box((0, bed0 + 0.04, bz + 0.17), (bw * 2, 0.07, 0.32), "paint")
        extra.add_box((0, bed1 - 0.04, bz + 0.17), (bw * 2, 0.07, 0.32), "paint")
    if spec.get("roof_rack"):
        for sgn in (-1, 1):
            extra.add_box((sgn * W_at(fb) * 0.70, (roof_f + roof_r) / 2, roof + 0.05),
                          (0.05, (roof_f - roof_r) * 0.92, 0.04), "trim")
            for yy in (roof_r + 0.05, roof_f - 0.05):
                extra.add_box((sgn * W_at(fb) * 0.70, yy, roof + 0.02), (0.06, 0.06, 0.05), "trim")
    if spec.get("spoiler"):
        y = spec["spoiler"]
        extra.add_box((0, y, TOP(y) + 0.06), (W_at(y) * 1.7, 0.18, 0.025), "trim")
        for sgn in (-1, 1):
            extra.add_box((sgn * W_at(y) * 0.6, y, TOP(y) + 0.03), (0.04, 0.10, 0.05), "trim")
    if spec.get("spare_wheel"):
        extra.add_box((0, tail - 0.10, belt), (0.62, 0.20, 0.62), "trim")
    if extra.f:
        ex = extra.to_object("extras", mats); recalc(ex); objs.append(ex)

    if spec.get("lightbar") is not None:
        lb = MB()
        y = spec["lightbar"]
        bw = W_at(y) * 0.78
        lb.add_box((0, y, roof + crown + 0.04), (bw * 2, 0.24, 0.07), "trim")
        lb.add_box((-bw * 0.52, y, roof + crown + 0.10), (bw * 0.9, 0.20, 0.07), "light_beacon")
        lb.add_box((bw * 0.52, y, roof + crown + 0.10), (bw * 0.9, 0.20, 0.07),
                   spec.get("lightbar_b", "light_tail"))
        objs.append(lb.to_object("lightbar", mats))

    if spec.get("taxi_sign") is not None:
        ts = MB()
        y = spec["taxi_sign"]
        ts.add_box((0, y, roof + crown + 0.075), (0.56, 0.20, 0.13), "decal_lit", uvs_key="taxi")
        objs.append(ts.to_object("taxi_sign", mats))

    by_name = {o.name: o for o in objs}
    for key, pts in spec.get("side_decals", {}).items():
        f0, f1, z0, z1 = pts
        loose = MB()
        for sgn in (-1, 1):
            p = []
            for (yy, zz) in ((f0, z0), (f1, z0), (f1, z1), (f0, z1)):
                p.append((sgn * (W_at(yy) * 1.0 + 0.008), yy, zz))
            if sgn > 0:
                p = [p[1], p[0], p[3], p[2]]
            dn = None
            for nm, sd, a0, a1 in doors:
                if sd == sgn and a0 <= f0 and f1 <= a1:
                    dn = nm
            if dn and dn in by_name:
                dmb = MB()
                dmb.add_quad_pts(*p, "decal", quad_uv(key, flip=(sgn > 0)))
                door = by_name[dn]
                dob = dmb.to_object(dn + "_decal", mats, origin=tuple(door.location))
                dob.parent = door
                dob.location = (0, 0, 0)
                objs.append(dob)
            else:
                loose.add_quad_pts(*p, "decal", quad_uv(key, flip=(sgn > 0)))
        if loose.f:
            objs.append(loose.to_object("decal_" + key, mats))

    return objs, mats, door_info

# --------------------------------------------------------------------------- #
# motorbike (bespoke, round parts)
# --------------------------------------------------------------------------- #
def cyl_between(mb, p0, p1, r, mat, seg=10, caps=True, r1=None):
    p0, p1 = Vector(p0), Vector(p1)
    ax = (p1 - p0)
    ln = ax.length
    ax.normalize()
    tmp = Vector((1, 0, 0)) if abs(ax.x) < 0.9 else Vector((0, 1, 0))
    u = ax.cross(tmp).normalized(); v = ax.cross(u)
    r1 = r if r1 is None else r1
    a_ring, b_ring = [], []
    for i in range(seg):
        t = 2 * math.pi * i / seg
        d = u * math.cos(t) + v * math.sin(t)
        a_ring.append(mb.vert(*(p0 + d * r)))
        b_ring.append(mb.vert(*(p1 + d * r1)))
    for i in range(seg):
        j = (i + 1) % seg
        mb.quad(a_ring[i], a_ring[j], b_ring[j], b_ring[i], mat, smooth=True)
    if caps:
        mb.face(list(reversed(a_ring)), mat)
        mb.face(b_ring, mat)

def ellipsoid(mb, c, rx, ry, rz, mat, u=14, v=8, zcut=None):
    cx, cy, cz = c
    rows = []
    for j in range(v + 1):
        ph = -math.pi / 2 + math.pi * j / v
        row = []
        for i in range(u):
            th = 2 * math.pi * i / u
            z = cz + rz * math.sin(ph)
            if zcut is not None:
                z = max(z, zcut)
            row.append(mb.vert(cx + rx * math.cos(ph) * math.sin(th),
                               cy + ry * math.cos(ph) * math.cos(th), z))
        rows.append(row)
    for j in range(v):
        for i in range(u):
            i2 = (i + 1) % u
            mb.quad(rows[j][i], rows[j][i2], rows[j + 1][i2], rows[j + 1][i], mat, smooth=True)

def arc_strip(mb, cy, cz, r, a0, a1, width, mat, n=12, thick=0.02):
    hw_ = width / 2
    outer, inner = [], []
    for k in range(n + 1):
        a = a0 + (a1 - a0) * k / n
        y, z = cy + r * math.cos(a), cz + r * math.sin(a)
        yi, zi = cy + (r - thick) * math.cos(a), cz + (r - thick) * math.sin(a)
        outer.append((mb.vert(-hw_, y, z), mb.vert(hw_, y, z)))
        inner.append((mb.vert(-hw_, yi, zi), mb.vert(hw_, yi, zi)))
    for k in range(n):
        mb.quad(outer[k][0], outer[k + 1][0], outer[k + 1][1], outer[k][1], mat, smooth=True)
        mb.quad(inner[k][1], inner[k + 1][1], inner[k + 1][0], inner[k][0], mat, smooth=True)
        mb.quad(outer[k][0], inner[k][0], inner[k + 1][0], outer[k + 1][0], mat)
        mb.quad(outer[k][1], outer[k + 1][1], inner[k + 1][1], inner[k][1], mat)

def build_bike(spec):
    mats = build_materials(spec["paint"], spec.get("accent", (0.1, 0.1, 0.1)))
    objs = []
    wr = spec["wr"]
    wb = spec["wb"]
    fF, fR = wb / 2, -wb / 2
    seg = 32

    def wheel(nm, fx, r, width):
        mb = MB()
        hwid = width / 2
        prof = [(r * 0.80, -hwid * 0.6), (r * 0.86, -hwid), (r * 0.96, -hwid * 0.9),
                (r, -hwid * 0.45), (r, hwid * 0.45), (r * 0.96, hwid * 0.9),
                (r * 0.86, hwid), (r * 0.80, hwid * 0.6)]
        rows = []
        for i in range(seg):
            a = 2 * math.pi * i / seg
            rows.append([mb.vert(ax, rr * math.cos(a), rr * math.sin(a)) for rr, ax in prof])
        tu0, tv0, tu1, tv1 = REG["tread"]
        for i in range(seg):
            j = (i + 1) % seg
            for k in range(len(prof) - 1):
                v0 = tv0 + (tv1 - tv0) * k / (len(prof) - 1)
                v1 = tv0 + (tv1 - tv0) * (k + 1) / (len(prof) - 1)
                mb.quad(rows[i][k], rows[j][k], rows[j][k + 1], rows[i][k + 1], "tyre",
                        [(tu0, v0), (tu1, v0), (tu1, v1), (tu0, v1)], smooth=True)
        # inner rim ring (chrome band) closing the tyre
        rim_in = [mb.vert(0, r * 0.74 * math.cos(2 * math.pi * i / seg),
                          r * 0.74 * math.sin(2 * math.pi * i / seg)) for i in range(seg)]
        for i in range(seg):
            j = (i + 1) % seg
            mb.quad(rows[i][0], rows[j][0], rim_in[j], rim_in[i], "chrome")
            mb.quad(rows[j][-1], rows[i][-1], rim_in[i], rim_in[j], "chrome")
        # hub + spokes
        cyl_between(mb, (-hwid * 0.8, 0, 0), (hwid * 0.8, 0, 0), r * 0.16, "chrome", seg=12)
        for k in range(12):
            a = 2 * math.pi * k / 12
            sx = -hwid * 0.6 if k % 2 else hwid * 0.6
            cyl_between(mb, (sx, 0, 0), (0, r * 0.74 * math.cos(a), r * 0.74 * math.sin(a)),
                        0.004, "chrome", seg=4, caps=False)
        # brake disc
        cyl_between(mb, (-hwid * 0.85, 0, 0), (-hwid * 0.80, 0, 0), r * 0.45, "chrome", seg=20)
        ob = mb.to_object(nm, mats)
        ob.location = (0, fx, r)
        recalc(ob)
        return ob

    objs.append(wheel("wheel_fl", fF, wr, 0.085))
    objs.append(wheel("wheel_rl", fR, wr, 0.105))

    b = MB()
    # engine: crankcase + finned cylinder
    ellipsoid(b, (0, -0.02, 0.36), 0.13, 0.20, 0.13, "chrome", u=14, v=8)
    for k in range(5):
        b.add_box((0, 0.10 + 0.0 * k, 0.48 + k * 0.035), (0.20 - k * 0.012, 0.16, 0.018), "trim")
    b.add_box((0, 0.10, 0.66), (0.10, 0.10, 0.06), "chrome")
    # tank (rounded) + side covers
    ellipsoid(b, (0, 0.14, 0.80), 0.15, 0.27, 0.11, "paint", u=16, v=10, zcut=0.73)
    for sgn in (-1, 1):
        b.add_box((sgn * 0.11, -0.22, 0.62), (0.05, 0.26, 0.16), "paint", taper=0.9)
    # seat
    ellipsoid(b, (0, -0.32, 0.77), 0.14, 0.30, 0.06, "interior", u=14, v=6, zcut=0.74)
    # tail + rear rack
    b.add_box((0, -0.56, 0.80), (0.20, 0.18, 0.10), "paint", taper=0.8)
    cyl_between(b, (-0.12, -0.45, 0.82), (-0.12, -0.74, 0.84), 0.012, "chrome", seg=6)
    cyl_between(b, (0.12, -0.45, 0.82), (0.12, -0.74, 0.84), 0.012, "chrome", seg=6)
    cyl_between(b, (-0.12, -0.74, 0.84), (0.12, -0.74, 0.84), 0.012, "chrome", seg=6)
    # frame tubes
    cyl_between(b, (0, 0.52, 0.86), (0, 0.18, 0.40), 0.028, "trim", seg=10)   # down tube
    cyl_between(b, (0, 0.52, 0.86), (0, -0.20, 0.72), 0.028, "trim", seg=10)  # spine
    cyl_between(b, (0, -0.20, 0.72), (0, -0.10, 0.34), 0.025, "trim", seg=10)
    for sgn in (-1, 1):                                                       # swingarm + shocks
        cyl_between(b, (sgn * 0.08, -0.08, 0.36), (sgn * 0.08, fR, wr), 0.02, "trim", seg=8)
        cyl_between(b, (sgn * 0.09, fR + 0.08, wr + 0.04), (sgn * 0.09, -0.40, 0.78), 0.022,
                    "chrome", seg=8)
        cyl_between(b, (sgn * 0.18, -0.12, 0.30), (sgn * 0.05, -0.12, 0.30), 0.015, "trim", seg=6)  # pegs
    # exhaust
    cyl_between(b, (0.06, 0.12, 0.52), (0.13, 0.05, 0.28), 0.022, "chrome", seg=10, caps=False)
    cyl_between(b, (0.13, 0.05, 0.28), (0.15, -0.35, 0.30), 0.022, "chrome", seg=10, caps=False)
    cyl_between(b, (0.15, -0.35, 0.30), (0.16, -0.72, 0.38), 0.045, "chrome", seg=12, r1=0.038)
    # fenders and chain guard
    arc_strip(b, fR, wr, wr + 0.04, math.radians(40), math.radians(150), 0.13, "paint", n=12)
    cyl_between(b, (-0.07, -0.05, 0.33), (-0.07, fR, wr), 0.035, "trim", seg=8)
    objs.append(b.to_object("body", mats))

    # steering assembly: forks, front fender, headlight shell, bars, mirrors
    st = MB()
    for sgn in (-1, 1):
        cyl_between(st, (sgn * 0.075, fF, wr), (sgn * 0.075, fF - 0.13, wr + 0.62), 0.022, "chrome", seg=10)
        cyl_between(st, (sgn * 0.30, fF - 0.16, wr + 0.74), (sgn * 0.33, fF - 0.20, wr + 0.74), 0.022, "interior", seg=8)
        cyl_between(st, (sgn * 0.20, fF - 0.15, wr + 0.74), (sgn * 0.25, fF - 0.12, wr + 0.88), 0.007, "trim", seg=5)
        ellipsoid(st, (sgn * 0.26, fF - 0.115, wr + 0.90), 0.05, 0.015, 0.035, "chrome", u=8, v=4)
    cyl_between(st, (-0.31, fF - 0.17, wr + 0.74), (0.31, fF - 0.17, wr + 0.74), 0.012, "chrome", seg=8)
    cyl_between(st, (-0.08, fF - 0.13, wr + 0.62), (0.08, fF - 0.13, wr + 0.62), 0.03, "trim", seg=8)
    arc_strip(st, fF, wr, wr + 0.035, math.radians(30), math.radians(140), 0.10, "paint", n=10)
    cyl_between(st, (0, fF - 0.05, wr + 0.60), (0, fF + 0.03, wr + 0.60), 0.09, "trim", seg=16)
    sw = st.to_object("steering_wheel", mats, origin=(0, fF - 0.13, wr + 0.62))
    objs.append(sw)

    lh = MB()
    cyl_between(lh, (0, fF + 0.03, wr + 0.60), (0, fF + 0.045, wr + 0.60), 0.08, "light_head", seg=16)
    objs.append(lh.to_object("light_head", mats))
    lt = MB()
    lt.add_box((0, -0.66, 0.84), (0.12, 0.05, 0.06), "light_tail")
    objs.append(lt.to_object("light_tail", mats))

    g = MB()
    g.add_quad_pts((-0.15, fF - 0.02, wr + 0.70), (0.15, fF - 0.02, wr + 0.70),
                   (0.13, fF - 0.09, wr + 0.92), (-0.13, fF - 0.09, wr + 0.92), "glass")
    objs.append(g.to_object("glass", mats))

    pl = MB()
    pl.add_quad_pts((0.15, -0.71, 0.66), (-0.15, -0.71, 0.66),
                    (-0.15, -0.71, 0.75), (0.15, -0.71, 0.75),
                    "decal", quad_uv("plate", flip=True))
    objs.append(pl.to_object("details", mats))
    return objs, mats, []


# --------------------------------------------------------------------------- #
# specs
# --------------------------------------------------------------------------- #
def sedan(name, fa, L, W, H, wb, wr, paint, colours, **kw):
    belt = kw.pop("belt", H - 0.46)
    s = dict(name=name, fa=fa, L=L, W=W, H=H, wb=wb, wr=wr, ww=kw.pop("ww", 0.21),
             style="sedan", paint=paint, colours=colours, belt=belt,
             cowl=kw.pop("cowl", wb * 0.08 + 0.18), roof_f=kw.pop("roof_f", -0.05),
             roof_r=kw.pop("roof_r", -0.82), rgb=kw.pop("rgb", -1.42),
             z_sill=kw.pop("z_sill", wr * 1.30))
    s.update(kw)
    return s

SPECS = []

SPECS.append(sedan("parandeh", "پرنده", 3.70, 1.60, 1.42, 2.40, 0.275,
                   (0.86, 0.87, 0.90), ["#DCDEE2 silver", "#2C6FB5 blue", "#B9C0C6 grey",
                                        "#E8E6E0 white", "#1E2A33 dark"],
                   cowl=0.46, roof_f=0.00, roof_r=-0.68, rgb=-1.12, belt=0.93,
                   nose_z=0.80, tail_z=0.86, deck_z=0.90, bpillar=-0.30))
SPECS.append(sedan("pars_no", "پارس‌نو", 4.40, 1.69, 1.44, 2.52, 0.29,
                   (0.78, 0.80, 0.84), ["#C9CDD2 silver", "#1C3F7A navy", "#8C1F24 maroon",
                                        "#EDEDE8 white", "#3A4A3F green"],
                   cowl=0.56, roof_f=-0.06, roof_r=-0.86, rgb=-1.40, belt=0.95,
                   nose_z=0.80, tail_z=0.88, deck_z=0.93, bpillar=-0.40))
SPECS.append(sedan("saman", "سمن", 4.50, 1.73, 1.47, 2.67, 0.30,
                   (0.90, 0.90, 0.92), ["#E6E8EA white", "#9AA3AB silver", "#30455C steel",
                                        "#6E1F2A wine", "#20262B graphite"],
                   cowl=0.60, roof_f=-0.02, roof_r=-0.90, rgb=-1.48, belt=0.97,
                   nose_z=0.84, tail_z=0.90, deck_z=0.95, bpillar=-0.42))
SPECS.append(sedan("paykanak", "پیکانک", 4.17, 1.60, 1.47, 2.49, 0.30,
                   (0.92, 0.88, 0.70), ["#EADFA8 cream", "#D8DDE0 white", "#2E5E3A green",
                                        "#8FB4D6 sky", "#6B4A2A brown"],
                   cowl=0.62, roof_f=0.10, roof_r=-0.76, rgb=-1.18, belt=0.98,
                   nose_z=0.90, tail_z=0.94, deck_z=0.98, bpillar=-0.33,
                   wscale=[(-2.085, 0.88), (-1.6, 0.98), (-1.245, 1.0), (1.245, 1.0),
                           (1.75, 0.98), (2.085, 0.86)]))
SPECS.append(sedan("donya", "دنیا", 4.52, 1.75, 1.46, 2.67, 0.31,
                   (0.10, 0.12, 0.16), ["#1A1E26 black", "#D9DBDE pearl", "#2B5FAE blue",
                                        "#8E1B22 red", "#7E858C titanium"],
                   cowl=0.58, roof_f=-0.10, roof_r=-0.92, rgb=-1.52, belt=0.95,
                   nose_z=0.80, tail_z=0.88, deck_z=0.93, bpillar=-0.46))
SPECS.append(sedan("mersedeh", "مرسده", 5.00, 1.90, 1.47, 3.00, 0.33,
                   (0.06, 0.06, 0.07), ["#0E0E10 black", "#C8CBCF silver", "#20303F midnight",
                                        "#F0EFEA white", "#4A3B2E bronze"],
                   cowl=0.78, roof_f=-0.06, roof_r=-1.06, rgb=-1.76, belt=0.96,
                   nose_z=0.84, tail_z=0.90, deck_z=0.94, bpillar=-0.50, ww=0.235))
SPECS.append(sedan("beemer", "بیمر", 4.70, 1.85, 1.40, 2.85, 0.33,
                   (0.10, 0.22, 0.45), ["#1A3A73 blue", "#C7CBD0 silver", "#111214 black",
                                        "#9C1B1F red", "#E9EAEA white"],
                   cowl=0.70, roof_f=-0.18, roof_r=-0.98, rgb=-1.72, belt=0.90,
                   nose_z=0.74, tail_z=0.84, deck_z=0.88, bpillar=-0.52, ww=0.235,
                   z_sill=0.40))
SPECS.append(sedan("porche", "پورچه", 4.45, 1.86, 1.29, 2.46, 0.32,
                   (0.85, 0.65, 0.10), ["#D9A41A yellow", "#B0121A red", "#15161A black",
                                        "#DADDE0 silver", "#2C6E4B green"],
                   cowl=0.46, roof_f=-0.16, roof_r=-0.62, rgb=-1.70, belt=0.82,
                   nose_z=0.62, tail_z=0.80, deck_z=0.86, bpillar=-0.62, ww=0.26,
                   z_sill=0.36, rear_seat=False,
                   door_f0=-0.60, roof_z=1.29,
                   wscale=[(-2.225, 0.86), (-1.7, 1.0), (-1.23, 1.0), (1.23, 1.0),
                           (1.8, 0.95), (2.225, 0.70)]))
SPECS.append(sedan("hodai", "هُدای", 4.04, 1.73, 1.45, 2.58, 0.30,
                   (0.72, 0.14, 0.16), ["#B8232A red", "#D7DADD silver", "#1B1D22 black",
                                        "#2F6FB0 blue", "#EFEFEA white"],
                   cowl=0.50, roof_f=-0.10, roof_r=-1.52, rgb=-1.94, belt=0.94,
                   nose_z=0.80, tail_z=0.96, deck_z=0.98, bpillar=-0.46,
                   tail_light_z=0.88, rdoor_f0=-1.18,
                   top_pts=[(-2.02, 0.96), (-1.94, 0.98), (0.50, 0.94),
                            (0.80, 0.925), (1.72, 0.85), (1.92, 0.80), (2.02, 0.74)]))
SPECS.append(sedan("lander", "لندر", 4.95, 1.98, 1.90, 2.85, 0.385,
                   (0.92, 0.92, 0.90), ["#E8E8E4 white", "#2A2C30 black", "#5B6A52 olive",
                                        "#8A8D92 silver", "#6B4B2E sand"],
                   cowl=0.80, roof_f=0.22, roof_r=-2.20, rgb=-2.36, belt=1.22,
                   nose_z=1.12, tail_z=1.20, deck_z=1.22, bpillar=-0.30, ww=0.265,
                   z_sill=0.56, roof_rack=True, style="suv", rear_quarter_glass=True,
                   tail_light_z=1.05, rdoor_f0=-1.20, spare_wheel=True, crown=0.02,
                   tumble=0.08, shoulder=0.97,
                   top_pts=[(-2.475, 1.20), (-2.36, 1.22), (0.80, 1.22),
                            (1.10, 1.20), (2.05, 1.14), (2.35, 1.10), (2.475, 1.02)]))
SPECS.append(sedan("vanti", "وانتی", 4.20, 1.62, 1.46, 2.60, 0.285,
                   (0.86, 0.87, 0.90), ["#DDE0E3 white", "#2E6DA4 blue", "#9AA0A6 grey",
                                        "#7A1F23 red", "#2F3A33 green"],
                   cowl=0.70, roof_f=0.22, roof_r=-0.30, rgb=-0.52, belt=0.95,
                   nose_z=0.82, tail_z=0.86, deck_z=0.86, bpillar=-0.12,
                   rear_seat=False, style="pickup", pickup=(-2.02, -0.52),
                   door_f0=-0.22,
                   top_pts=[(-2.10, 0.86), (-0.60, 0.88), (-0.52, 0.90), (0.70, 0.95),
                            (1.05, 0.93), (1.80, 0.86), (2.10, 0.78)]))
# taxi: Samand-like with roof sign and yellow paint
SPECS.append(sedan("taxi", "تاکسی", 4.50, 1.73, 1.47, 2.67, 0.30,
                   (0.95, 0.72, 0.05), ["#F2B707 taxi yellow", "#F2E707 lemon (airport)",
                                        "#1C8A4B green (telephone taxi)"],
                   cowl=0.60, roof_f=-0.02, roof_r=-0.90, rgb=-1.48, belt=0.97,
                   nose_z=0.84, tail_z=0.90, deck_z=0.95, bpillar=-0.42,
                   taxi_sign=-0.30,
                   side_decals={"taxi": (-0.95, -0.35, 1.00, 1.22)}))
# police: Samand-like, white body with green doors + light bar
SPECS.append(sedan("police", "پلیس", 4.50, 1.73, 1.49, 2.67, 0.30,
                   (0.95, 0.95, 0.94), ["#F2F2F0 white + #126E3C green (standard NAJA)",
                                        "#126E3C green body (highway patrol)"],
                   accent=(0.07, 0.43, 0.24),
                   cowl=0.60, roof_f=-0.02, roof_r=-0.90, rgb=-1.48, belt=0.97,
                   nose_z=0.84, tail_z=0.90, deck_z=0.95, bpillar=-0.42,
                   lightbar=-0.20,
                   accent_bands=[(-1.0, 0.62, 0.40, 0.98)],
                   side_decals={"police": (-0.85, -0.05, 1.00, 1.30)}))
# ambulance: tall van box
SPECS.append(dict(name="ambulance", fa="آمبولانس", L=5.40, W=2.00, H=2.45, wb=3.20,
                  wr=0.36, ww=0.25, style="van", paint=(0.95, 0.95, 0.95),
                  accent=(0.85, 0.10, 0.12),
                  colours=["#F2F2F2 white + #D81B22 red stripe",
                           "#F2F2F2 white + #F28C18 orange stripe"],
                  belt=1.42, cowl=1.12, roof_f=0.72, roof_r=0.66, rgb=0.60,
                  deck_z=2.30, nose_z=1.30, tail_z=2.30, z_sill=0.62,
                  bpillar=0.90, bpillar_w=0.05, door_f0=0.68, door_f1=1.12,
                  rear_seat=False, lightbar=0.95, tail_light_z=1.00,
                  roof_z=2.45,
                  top_pts=[(-2.70, 2.34), (-2.2, 2.38), (0.60, 2.38), (0.72, 1.60),
                           (1.12, 1.42), (1.60, 1.36), (2.40, 1.30), (2.70, 1.16)],
                  wscale=[(-2.70, 0.95), (-2.2, 1.0), (1.2, 1.0), (2.2, 0.95), (2.70, 0.80)],
                  accent_bands=[(-2.7, 2.7, 0.95, 1.25)],
                  side_decals={"ambu": (-1.30, 0.10, 1.45, 1.95)},
                  extras=[("box", (0, -2.60, 1.50), (1.70, 0.08, 1.30), "glass"),
                          ("box", (-0.86, -0.60, 1.90), (0.06, 1.70, 0.70), "glass"),
                          ("box", (0.86, -0.60, 1.90), (0.06, 1.70, 0.70), "glass")]))
# city bus (BRT-style)
SPECS.append(dict(name="bus", fa="اتوبوس", L=12.0, W=2.55, H=3.15, wb=6.40,
                  wr=0.52, ww=0.30, style="bus", paint=(0.80, 0.09, 0.14),
                  accent=(0.95, 0.95, 0.95),
                  colours=["#CC1722 BRT red + white band", "#F2A81C city orange",
                           "#1C6FB5 suburban blue"],
                  belt=1.40, cowl=5.97, roof_f=5.80, roof_r=-5.80, rgb=-5.92,
                  deck_z=3.05, nose_z=1.40, tail_z=3.05, z_sill=0.80, z_bot=0.36,
                  bpillar=2.60, bpillar_w=0.06,
                  doors=[("door_l", -1, 4.75, 5.55), ("door_r", 1, 4.20, 5.40),
                         ("door_rr", 1, -0.20, 1.10)],
                  rear_seat=False, roof_z=3.15, wheel_seg=24, track=1.02,
                  station_step=0.45, wheel_tilt=30, driver_x=-0.80, seat_f=5.0,
                  light_w=0.34, light_h=0.16, light_z=0.92, tail_light_z=1.00, bumper_z=0.55,
                  mirror_f=5.85, rear_quarter_glass=True, tumble=0.02, crown=0.015,
                  pillars=[(3.55, 3.65), (2.10, 2.20), (-1.45, -1.35), (-2.85, -2.75),
                           (-4.25, -4.15)],
                  top_pts=[(-6.0, 3.05), (-5.92, 1.40), (5.97, 1.40), (6.0, 1.38)],
                  wscale=[(-6.0, 0.97), (-5.6, 1.0), (5.6, 1.0), (6.0, 0.97)],
                  accent_bands=[(-6.0, 6.0, 0.86, 1.18)],
                  side_decals={"busside": (-4.0, -1.6, 0.95, 1.30)},
                  extras=[("decal", ((-1.0, 6.02, 2.85), (1.0, 6.02, 2.85),
                                     (1.0, 6.02, 3.07), (-1.0, 6.02, 3.07)), "busled",
                           "decal_lit"),
                          ("box", (0, 6.02, 1.30), (2.40, 0.06, 0.12), "trim")]))
SPECS.append(dict(name="motor", fa="موتور ۱۲۵", L=1.95, W=0.72, H=1.18, wb=1.26,
                  wr=0.30, style="bike", paint=(0.75, 0.12, 0.14),
                  colours=["#BF1F22 red", "#1B1C20 black", "#1E5FA8 blue",
                           "#D8D9DB silver"]))

# --------------------------------------------------------------------------- #
# scene / export / preview
# --------------------------------------------------------------------------- #
def clear_scene():
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob, do_unlink=True)
    for blk in (bpy.data.meshes, bpy.data.materials, bpy.data.cameras, bpy.data.lights):
        for b in list(blk):
            if b.users == 0:
                blk.remove(b)

def tri_count(objs):
    dg = bpy.context.evaluated_depsgraph_get()
    n = 0
    for ob in objs:
        if ob.type != "MESH":
            continue
        me = ob.evaluated_get(dg).to_mesh()
        me.calc_loop_triangles()
        n += len(me.loop_triangles)
        ob.evaluated_get(dg).to_mesh_clear()
    return n

def bounds(objs):
    dg = bpy.context.evaluated_depsgraph_get()
    lo = Vector((1e9, 1e9, 1e9)); hi = Vector((-1e9, -1e9, -1e9))
    for ob in objs:
        if ob.type != "MESH":
            continue
        for c in ob.bound_box:
            p = ob.matrix_world @ Vector(c)
            for i in range(3):
                lo[i] = min(lo[i], p[i]); hi[i] = max(hi[i], p[i])
    return lo, hi

def godot_pos(v):
    return [round(v[0], 3), round(v[2], 3), round(-v[1], 3)]

def preview(spec, objs, doors):
    import carrender
    bpy.context.view_layer.update()
    a = carrender.render(objs, (-0.95, 1.05, 0.62))              # front-left 3/4, closed
    carrender.save_png(a, os.path.join(TILES, spec["name"] + "_a.png"))
    byn = {o.name: o for o in objs}
    for d in doors:
        byn[d["node"]].rotation_euler[2] = math.radians(d["open_angle_deg"])
    bpy.context.view_layer.update()
    b = carrender.render(objs, (-1.0, -0.75, 0.55))              # rear-left 3/4, doors open
    carrender.save_png(b, os.path.join(TILES, spec["name"] + "_b.png"))
    for d in doors:
        byn[d["node"]].rotation_euler[2] = 0.0
    bpy.context.view_layer.update()

TILES = os.path.join(RENDERS, "tiles")
os.makedirs(TILES, exist_ok=True)

def hard_surface(objs):
    """v0.11 hard-surface pass on the painted shell, doors, bumpers and trim: a small chamfer on
    every edge sharper than 30 deg (1 segment, harden normals) + weighted normals, so panel
    edges catch light like stamped steel instead of the low-poly facet look. ~2-3x the triangles,
    still inside the mobile budget. Set TB_HARD=0 to skip."""
    if os.environ.get("TB_HARD", "1") == "0":
        return
    for o in objs:
        if o.type != "MESH" or o.name.startswith("wheel") or "glass" in o.name:
            continue
        names = {m.name for m in o.data.materials if m}
        if not names & {"paint", "accent", "chrome", "trim"}:
            continue
        bv = o.modifiers.new("hs_bevel", "BEVEL")
        bv.width = 0.012
        bv.segments = 1
        bv.limit_method = "ANGLE"
        bv.angle_limit = math.radians(30)
        bv.harden_normals = True
        bv.miter_outer = "MITER_ARC"
        wn = o.modifiers.new("hs_wn", "WEIGHTED_NORMAL")
        wn.keep_sharp = True
        for p in o.data.polygons:
            p.use_smooth = True

def main():
    sys.path.insert(0, HERE)
    rp = os.path.join(HERE, "cars_report.json")
    report = {"vehicles": []}
    if os.path.exists(rp):
        try:
            report = json.load(open(rp))
        except Exception:
            pass
    report.update({"generated": time.strftime("%Y-%m-%d %H:%M"), "units": "metres",
                   "orientation": "glTF/Godot: +Y up, vehicle front faces -Z, +X = vehicle right",
                   "texture": "atlas.png (256x256, embedded in each GLB)",
                   "door_rotation": "rotate the door node about its local Y; open_angle_deg is "
                                    "rotation.y in degrees (negative = left side swings to -X)"})
    report.setdefault("vehicles", [])
    for spec in SPECS:
        if ONLY and spec["name"] not in ONLY:
            continue
        t0 = time.time()
        clear_scene()
        if spec["style"] == "bike":
            objs, mats, doors = build_bike(spec)
        else:
            objs, mats, doors = build_vehicle(spec)
        hard_surface(objs)
        path = os.path.join(HERE, spec["name"] + ".glb")
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True,
                                  export_apply=True, use_selection=False,
                                  export_materials="EXPORT", export_image_format="AUTO")
        lo, hi = bounds(objs)
        byn = {o.name: o for o in objs}
        wheels = {n: godot_pos(byn[n].matrix_world.translation)
                  for n in ("wheel_fl", "wheel_fr", "wheel_rl", "wheel_rr") if n in byn}
        ent = {"name": spec["name"], "persian_name": spec["fa"], "file": spec["name"] + ".glb",
               "style": spec["style"], "triangles": tri_count(objs),
               "dimensions_m": {"length_z": round(hi[1] - lo[1], 3),
                                "width_x": round(hi[0] - lo[0], 3),
                                "height_y": round(hi[2] - lo[2], 3)},
               "body_length_m": spec["L"], "body_width_m": spec["W"],
               "wheelbase_m": spec["wb"], "wheel_radius_m": spec["wr"],
               "wheel_centres_godot": wheels,
               "nodes": sorted(o.name for o in objs),
               "top_level_nodes": sorted(o.name for o in objs if o.parent is None),
               "doors": doors,
               "steering_node": "steering_wheel",
               "materials": sorted({m.name for o in objs if o.type == "MESH"
                                    for m in o.data.materials}),
               "paint_material": "paint",
               "paint_colour_variants": spec["colours"],
               "build_seconds": round(time.time() - t0, 1)}
        report["vehicles"] = [v for v in report["vehicles"] if v["name"] != spec["name"]]
        report["vehicles"].append(ent)
        print("BUILT", spec["name"], ent["triangles"], ent["dimensions_m"], flush=True)
        if DO_RENDER:
            preview(spec, objs, doors)
            print("RENDERED", spec["name"], round(time.time() - t0, 1), flush=True)
        report["vehicles"].sort(key=lambda v: v["name"])
        with open(rp, "w") as fh:
            json.dump(report, fh, indent=2, ensure_ascii=False)
    print("REPORT_OK", len(report["vehicles"]))

main()
