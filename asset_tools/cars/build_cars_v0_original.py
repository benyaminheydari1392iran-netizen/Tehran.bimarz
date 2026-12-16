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
    mats["paint"] = make_mat("paint", (*paint_rgb, 1), metallic=0.35, rough=0.30)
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
    mats["trim"] = make_mat("trim", (0.055, 0.055, 0.06, 1), metallic=0.1, rough=0.70)
    mats["interior"] = make_mat("interior", (0.13, 0.12, 0.12, 1), rough=0.80)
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
# the car builder
# --------------------------------------------------------------------------- #
def build_vehicle(spec):
    name = spec["name"]
    mats = build_materials(spec["paint"], spec.get("accent", (0.92, 0.92, 0.93)),
                           spec.get("glass_tint", (0.10, 0.13, 0.15)))
    objs = []
    L, W, H = spec["L"], spec["W"], spec["H"]
    hw = W / 2.0
    wb, wr, ww = spec["wb"], spec["wr"], spec["ww"]
    style = spec["style"]
    fF, fR = wb / 2.0, -wb / 2.0            # axle positions
    nose, tail = L / 2.0, -L / 2.0

    z_bot = spec.get("z_bot", wr * 0.52)
    z_sill = spec.get("z_sill", wr * 1.35)
    belt = spec["belt"]                      # beltline / window sill height
    roof = spec.get("roof_z", H)

    cowl = spec["cowl"]                      # windscreen base
    roof_f = spec["roof_f"]
    roof_r = spec["roof_r"]
    rgb = spec["rgb"]                        # rear glass base
    fb = spec.get("bpillar", (roof_f + roof_r) / 2.0)
    pw = spec.get("bpillar_w", 0.055)

    # ---- longitudinal top-surface profile (lower body) --------------------- #
    nose_z = spec.get("nose_z", belt - 0.16)
    tail_z = spec.get("tail_z", belt - 0.10)
    deck_z = spec.get("deck_z", belt)
    top_pts = [(tail, tail_z), (tail + 0.14, tail_z + 0.05), (rgb - 0.05, deck_z),
               (rgb, deck_z), (cowl, belt), (cowl + 0.30, belt - 0.015),
               (nose - 0.30, nose_z + 0.05), (nose - 0.10, nose_z), (nose, nose_z - 0.05)]
    top_pts = sorted(top_pts, key=lambda p: p[0])
    if "top_pts" in spec:
        top_pts = sorted(spec["top_pts"], key=lambda p: p[0])

    # ---- plan-view half width profile -------------------------------------- #
    wscale = spec.get("wscale", [(tail, 0.80), (tail + 0.35, 0.95), (fR, 1.0),
                                 (fF, 1.0), (nose - 0.40, 0.97), (nose, 0.76)])
    wscale = sorted(wscale, key=lambda p: p[0])

    def W_at(f):
        return hw * curve(wscale, f)

    def TOP(f):
        return curve(top_pts, f)

    # ---- door region -------------------------------------------------------- #
    door_f0 = spec.get("door_f0", fb - pw)
    door_f1 = spec.get("door_f1", cowl)
    door_glass_f1 = roof_f
    has_doors = style not in ("bike",)

    # ---- lower body loft ---------------------------------------------------- #
    key_f = [tail, rgb, roof_r, fb - pw, fb + pw, roof_f, cowl, nose,
             door_f0, door_f1, fR, fF]
    key_f += spec.get("extra_stations", [])
    key_f = [f for f in key_f if tail <= f <= nose]
    sts = stations(key_f, spec.get("station_step", 0.28), spec.get("station_limit", 26))

    body = MB()
    door = {-1: MB(), 1: MB()}
    rings = []
    for f in sts:
        w = W_at(f)
        zt = TOP(f)
        zb = z_bot if abs(f) < L / 2 - 0.02 else z_bot + 0.05
        zs = min(z_sill, zt - 0.10)
        zbe = min(belt, zt - 0.02)
        zbe = max(zbe, zs + 0.03)
        wbot = w * 0.84
        wsill = w * 0.965
        wbelt = w
        wtop = w * (0.84 if zt > zbe + 0.03 else 0.97)
        ring = [(0, zb), (wbot, zb), (wsill, zs), (wbelt, zbe), (wtop, zt), (0.0, zt + 0.004),
                (-wtop, zt), (-wbelt, zbe), (-wsill, zs), (-wbot, zb)]
        rings.append([body.vert(x, f, z) for x, z in ring])
    nring = 10

    def band_of(i):
        return {0: "bottom", 1: "lside", 2: "uside", 3: "shoulder", 4: "top",
                5: "top", 6: "shoulder", 7: "uside", 8: "lside", 9: "bottom"}[i]

    for k in range(len(sts) - 1):
        fm = (sts[k] + sts[k + 1]) / 2.0
        a, b = rings[k], rings[k + 1]
        for i in range(nring):
            j = (i + 1) % nring
            band = band_of(i)
            side = -1 if i >= 6 else (1 if i <= 3 else 0)
            tgt = body
            mat = "paint"
            if band == "bottom":
                mat = "trim"
            if spec.get("accent_bands"):
                for (a0, a1, zlo, zhi) in spec["accent_bands"]:
                    zc = (body.v[a[i]][2] + body.v[b[j]][2]) / 2.0
                    if a0 <= fm <= a1 and zlo <= zc <= zhi and band in ("lside", "uside", "shoulder"):
                        mat = "accent"
            if (has_doors and band in ("lside", "uside") and door_f0 <= fm <= door_f1
                    and side != 0):
                tgt = door[side]
            if tgt is body:
                body.quad(a[i], a[j], b[j], b[i], mat)
            else:
                p = [body.v[a[i]], body.v[a[j]], body.v[b[j]], body.v[b[i]]]
                tgt.add_quad_pts(*p, mat)
    body.face(list(reversed(rings[0])), "trim")          # tail cap
    body.face(rings[-1], "trim")                         # nose cap

    body_ob = body.to_object("body", mats)
    recalc(body_ob)
    objs.append(body_ob)

    # ---- greenhouse / glasshouse -------------------------------------------- #
    if style != "bike":
        cab_keys = [cowl, roof_f, roof_r, rgb, fb - pw, fb + pw, door_glass_f1]
        cab_keys += spec.get("extra_cabin_stations", [])
        cab_keys = sorted(set(round(x, 4) for x in cab_keys if rgb <= x <= cowl))
        cst = stations(cab_keys, 0.25, 22)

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
            w = W_at(f) * 0.985
            zb = min(belt, TOP(f) - 0.015)
            zr = zb + (roof - zb) * t
            wroof = w * (1.0 - 0.17 * t)
            wmid = w * (1.0 - 0.03 * t)
            dz = zr - zb
            ring = [(-w, zb), (-wmid, zb + dz * 0.55), (-wroof, zr), (0, zr + 0.012 * t),
                    (wroof, zr), (wmid, zb + dz * 0.55), (w, zb)]
            grings.append([gh.vert(x, f, z) for x, z in ring])

        for k in range(len(cst) - 1):
            f0, f1 = cst[k], cst[k + 1]
            fm = (f0 + f1) / 2.0
            a, b = grings[k], grings[k + 1]
            in_ws = cowl > fm > roof_f
            in_bl = roof_r > fm > rgb
            in_bp = fb - pw <= fm <= fb + pw
            for i in range(6):
                side = -1 if i < 3 else 1
                band = min(i, 5 - i)        # 0 = lower strip, 1 = side, 2 = roof span
                mat = "paint"
                if band == 2:
                    mat = "glass" if (in_ws or in_bl) else "paint"
                elif band == 1:
                    if not in_ws and not in_bl and not in_bp:
                        mat = "glass"
                elif band == 0:
                    mat = "paint"
                if spec.get("glass_all_sides") and band == 1 and not in_bp:
                    mat = "glass"
                tgt = gh
                if (has_doors and band in (0, 1) and door_f0 <= fm <= door_glass_f1
                        and mat == "glass"):
                    tgt = door[side]
                elif (has_doors and band == 0 and door_f0 <= fm <= door_glass_f1):
                    tgt = door[side]
                if tgt is gh:
                    gh.quad(a[i], a[i + 1], b[i + 1], b[i], mat)
                else:
                    p = [gh.v[a[i]], gh.v[a[i + 1]], gh.v[b[i + 1]], gh.v[b[i]]]
                    tgt.add_quad_pts(*p, mat)
        gh_ob = gh.to_object("glasshouse", mats)
        recalc(gh_ob)
        objs.append(gh_ob)

    # ---- doors -------------------------------------------------------------- #
    if has_doors:
        for side, key in ((-1, "door_l"), (1, "door_r")):
            mb = door[side]
            if not mb.f:
                continue
            hinge = (side * W_at(door_f1) * 0.98, door_f1, belt - 0.25)
            ob = mb.to_object(key, mats, origin=hinge)
            recalc(ob)
            sol = ob.modifiers.new("sol", "SOLIDIFY")
            sol.thickness = 0.035
            sol.offset = -1.0 if side > 0 else 1.0
            objs.append(ob)

    # ---- wheels --------------------------------------------------------------#
    seg = spec.get("wheel_seg", 22)
    def wheel(nm, fx, sx):
        mb = MB()
        hwid = ww / 2.0
        rim_r = wr * 0.62
        prof = [(rim_r, -hwid), (wr * 0.93, -hwid), (wr, -hwid * 0.62),
                (wr, hwid * 0.62), (wr * 0.93, hwid), (rim_r, hwid)]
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
        # rim discs (UV = circular mapping into the rim atlas region)
        ru0, rv0, ru1, rv1 = REG["rim"]
        rcu, rcv = (ru0 + ru1) / 2, (rv0 + rv1) / 2
        rsu, rsv = (ru1 - ru0) / 2, (rv1 - rv0) / 2
        for sgn, ax, kidx in ((-1, -hwid * 1.0, 0), (1, hwid * 1.0, len(prof) - 1)):
            cv = mb.vert(ax + sgn * 0.012, 0, 0)
            for i in range(seg):
                j = (i + 1) % seg
                a0 = 2 * math.pi * i / seg
                a1 = 2 * math.pi * j / seg
                uv = [(rcu, rcv),
                      (rcu + rsu * math.cos(a0) * 0.98, rcv + rsv * math.sin(a0) * 0.98),
                      (rcu + rsu * math.cos(a1) * 0.98, rcv + rsv * math.sin(a1) * 0.98)]
                if sgn < 0:
                    mb.face([cv, rows[i][kidx], rows[j][kidx]], "rim",
                            [uv[0], uv[1], uv[2]])
                else:
                    mb.face([cv, rows[j][kidx], rows[i][kidx]], "rim",
                            [uv[0], uv[2], uv[1]])
        ob = mb.to_object(nm, mats, origin=(0, 0, 0))
        ob.location = (sx, fx, wr)
        recalc(ob)
        return ob

    track = spec.get("track", hw - ww * 0.55 - 0.02)
    for nm, fx, sx in (("wheel_fl", fF, -track), ("wheel_fr", fF, track),
                       ("wheel_rl", fR, -track), ("wheel_rr", fR, track)):
        objs.append(wheel(nm, fx, sx))
        # wheel arch liner so the hole under the body reads as dark
        liner = MB()
        liner.add_box((sx, fx, wr + 0.02), (ww * 0.9, wr * 1.9, wr * 1.1), "trim")
        objs.append(liner.to_object(nm + "_arch", mats))

    # ---- lights, grille, bumpers, plates ------------------------------------- #
    det = MB()
    lh = MB()
    lt = MB()
    nz = TOP(nose - 0.05)
    hz = spec.get("light_z", nz - 0.10)
    nw = W_at(nose - 0.08)
    lw = spec.get("light_w", 0.26)
    for sgn in (-1, 1):
        x0 = sgn * nw * 0.42
        x1 = sgn * nw * 0.95
        y = nose - 0.02
        lh.add_quad_pts((min(x0, x1), y, hz - 0.07), (max(x0, x1), y - 0.03, hz - 0.07),
                        (max(x0, x1), y - 0.03, hz + 0.07), (min(x0, x1), y, hz + 0.07),
                        "light_head", quad_uv("headlens"))
        ty = tail + 0.02
        tz = spec.get("tail_light_z", TOP(tail + 0.08) - 0.14)
        lt.add_quad_pts((max(x0, x1), ty, tz - 0.08), (min(x0, x1), ty + 0.03, tz - 0.08),
                        (min(x0, x1), ty + 0.03, tz + 0.08), (max(x0, x1), ty, tz + 0.08),
                        "light_tail", quad_uv("taillens"))
    objs.append(lh.to_object("light_head", mats))
    objs.append(lt.to_object("light_tail", mats))

    # grille
    gz = hz - 0.02
    det.add_quad_pts((-nw * 0.40, nose - 0.005, gz - 0.11), (nw * 0.40, nose - 0.005, gz - 0.11),
                     (nw * 0.40, nose - 0.005, gz + 0.09), (-nw * 0.40, nose - 0.005, gz + 0.09),
                     "decal", quad_uv("grille"))
    # bumpers
    det.add_box((0, nose - 0.08, z_sill + 0.02), (nw * 1.92, 0.22, 0.20), "trim")
    det.add_box((0, tail + 0.08, z_sill + 0.02), (W_at(tail + 0.08) * 1.92, 0.22, 0.20), "trim")
    # number plates (front + rear)
    pz = z_sill + 0.06
    det.add_quad_pts((-0.23, nose + 0.005, pz - 0.055), (0.23, nose + 0.005, pz - 0.055),
                     (0.23, nose + 0.005, pz + 0.055), (-0.23, nose + 0.005, pz + 0.055),
                     "decal", quad_uv("plate"))
    det.add_quad_pts((0.23, tail - 0.005, pz - 0.055), (-0.23, tail - 0.005, pz - 0.055),
                     (-0.23, tail - 0.005, pz + 0.055), (0.23, tail - 0.005, pz + 0.055),
                     "decal", quad_uv("plate", flip=True))
    # mirrors
    if style != "bike":
        for sgn in (-1, 1):
            det.add_box((sgn * (W_at(cowl) + 0.07), cowl - 0.10, belt + 0.07),
                        (0.16, 0.08, 0.09), "trim")
    # side rub strip
    for sgn in (-1, 1):
        det.add_quad_pts((sgn * (W_at(fR) + 0.004), fR - 0.5, z_sill + 0.14),
                         (sgn * (W_at(fF) + 0.004), fF + 0.5, z_sill + 0.14),
                         (sgn * (W_at(fF) + 0.004), fF + 0.5, z_sill + 0.20),
                         (sgn * (W_at(fR) + 0.004), fR - 0.5, z_sill + 0.20), "trim")
    objs.append(det.to_object("details", mats))

    # ---- interior ------------------------------------------------------------ #
    inte = MB()
    fz = z_sill - 0.06
    cab_w = W_at(fb) * 0.92
    inte.add_quad_pts((-cab_w, rgb, fz), (cab_w, rgb, fz), (cab_w, cowl + 0.1, fz),
                      (-cab_w, cowl + 0.1, fz), "interior")
    # dashboard
    inte.add_box((0, cowl - 0.12, belt - 0.13), (cab_w * 1.9, 0.34, 0.20), "interior")
    inte.add_quad_pts((-0.5, cowl - 0.29, belt - 0.12), (0.5, cowl - 0.29, belt - 0.12),
                      (0.5, cowl - 0.29, belt - 0.02), (-0.5, cowl - 0.29, belt - 0.02),
                      "decal", quad_uv("dash"))
    seat_rows = [(cowl - 0.78, True)]
    if spec.get("rear_seat", True):
        seat_rows.append((cowl - 1.48, False))
    for sy, front in seat_rows:
        xs = (-0.33, 0.33) if front else (0.0,)
        for sx in xs:
            wseat = 0.46 if front else cab_w * 1.75
            inte.add_box((sx, sy, fz + 0.14), (wseat, 0.46, 0.18), "interior")
            inte.add_box((sx, sy - 0.26, fz + 0.45), (wseat, 0.14, 0.56), "interior")
    objs.append(inte.to_object("interior", mats))

    # steering wheel (own object, origin at the hub, pointing up the column)
    st = MB()
    Rr, rr_ = 0.165, 0.021
    maj, mnr = 14, 6
    ringv = []
    for i in range(maj):
        a = 2 * math.pi * i / maj
        row = []
        for j in range(mnr):
            b = 2 * math.pi * j / mnr
            x = (Rr + rr_ * math.cos(b)) * math.cos(a)
            y = (Rr + rr_ * math.cos(b)) * math.sin(a)
            z = rr_ * math.sin(b)
            row.append(st.vert(x, y, z))
        ringv.append(row)
    for i in range(maj):
        i2 = (i + 1) % maj
        for j in range(mnr):
            j2 = (j + 1) % mnr
            st.quad(ringv[i][j], ringv[i2][j], ringv[i2][j2], ringv[i][j2], "trim", smooth=True)
    st.add_box((0, 0, 0), (0.11, 0.30, 0.03), "trim")
    st.add_box((0, 0, 0), (0.30, 0.09, 0.03), "trim")
    sw = st.to_object("steering", mats)
    sw.location = (spec.get("driver_x", -0.35), cowl - 0.34, belt - 0.07)
    sw.rotation_euler = (math.radians(spec.get("wheel_tilt", 66)), 0, 0)
    objs.append(sw)

    # ---- style extras --------------------------------------------------------- #
    extra = MB()
    for item in spec.get("extras", []):
        kind = item[0]
        if kind == "box":
            _, c, s, m = item
            extra.add_box(c, s, m)
        elif kind == "decal":
            _, pts, key, m = item
            extra.add_quad_pts(*pts, m, quad_uv(key))
    if spec.get("pickup"):
        bed0, bed1 = spec["pickup"]          # f range of the bed
        bw = W_at((bed0 + bed1) / 2)
        bz = TOP((bed0 + bed1) / 2)
        extra.add_box((0, (bed0 + bed1) / 2, bz + 0.22), (bw * 2, bed1 - bed0, 0.05), "paint")
        for sgn in (-1, 1):
            extra.add_box((sgn * (bw - 0.04), (bed0 + bed1) / 2, bz + 0.33),
                          (0.08, bed1 - bed0, 0.26), "paint")
        extra.add_box((0, bed0 + 0.04, bz + 0.33), (bw * 2, 0.08, 0.26), "paint")
        extra.add_box((0, bed1 - 0.02, bz + 0.33), (bw * 2, 0.08, 0.26), "paint")
    if spec.get("roof_rack"):
        for sgn in (-1, 1):
            extra.add_box((sgn * W_at(fb) * 0.72, (roof_f + roof_r) / 2, roof + 0.04),
                          (0.06, (roof_f - roof_r) * 0.92, 0.05), "trim")
    if extra.f:
        objs.append(extra.to_object("extras", mats))

    if spec.get("lightbar"):
        lb = MB()
        y = spec["lightbar"]
        bw = W_at(y) * 0.80
        lb.add_box((0, y, roof + 0.055), (bw * 2, 0.26, 0.10), "trim")
        lb.add_box((-bw * 0.55, y, roof + 0.07), (bw * 0.7, 0.22, 0.08), "light_beacon")
        lb.add_box((bw * 0.55, y, roof + 0.07), (bw * 0.7, 0.22, 0.08), "light_tail")
        objs.append(lb.to_object("light_bar", mats))

    if spec.get("taxi_sign"):
        ts = MB()
        y = spec["taxi_sign"]
        ts.add_box((0, y, roof + 0.07), (0.56, 0.20, 0.13), "decal_lit", uvs_key="taxi")
        objs.append(ts.to_object("taxi_sign", mats))

    for key, pts in spec.get("side_decals", {}).items():
        dm = MB()
        for sgn in (-1, 1):
            f0, f1, z0, z1 = pts
            x = sgn * (W_at((f0 + f1) / 2) + 0.012)
            p = [(x, f0, z0), (x, f1, z0), (x, f1, z1), (x, f0, z1)]
            if sgn > 0:
                p = [p[1], p[0], p[3], p[2]]
            dm.add_quad_pts(*p, "decal", quad_uv(key, flip=(sgn > 0)))
        objs.append(dm.to_object("decal_" + key, mats))

    return objs, mats

# --------------------------------------------------------------------------- #
# motorbike (bespoke)
# --------------------------------------------------------------------------- #
def build_bike(spec):
    mats = build_materials(spec["paint"], spec.get("accent", (0.1, 0.1, 0.1)))
    objs = []
    wr = spec["wr"]
    wb = spec["wb"]
    fF, fR = wb / 2, -wb / 2
    seg = 18

    def wheel(nm, fx, r, width):
        mb = MB()
        hwid = width / 2
        prof = [(r * 0.55, -hwid), (r * 0.93, -hwid), (r, -hwid * 0.5),
                (r, hwid * 0.5), (r * 0.93, hwid), (r * 0.55, hwid)]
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
        ru0, rv0, ru1, rv1 = REG["rim"]
        rcu, rcv = (ru0 + ru1) / 2, (rv0 + rv1) / 2
        rsu, rsv = (ru1 - ru0) / 2, (rv1 - rv0) / 2
        for sgn, kidx in ((-1, 0), (1, len(prof) - 1)):
            cv = mb.vert(sgn * hwid, 0, 0)
            for i in range(seg):
                j = (i + 1) % seg
                a0, a1 = 2 * math.pi * i / seg, 2 * math.pi * j / seg
                uv = [(rcu, rcv), (rcu + rsu * math.cos(a0), rcv + rsv * math.sin(a0)),
                      (rcu + rsu * math.cos(a1), rcv + rsv * math.sin(a1))]
                if sgn < 0:
                    mb.face([cv, rows[i][kidx], rows[j][kidx]], "rim", uv)
                else:
                    mb.face([cv, rows[j][kidx], rows[i][kidx]], "rim",
                            [uv[0], uv[2], uv[1]])
        ob = mb.to_object(nm, mats)
        ob.location = (0, fx, r)
        recalc(ob)
        return ob

    objs.append(wheel("wheel_fl", fF, wr, 0.085))
    objs.append(wheel("wheel_rl", fR, wr, 0.105))

    b = MB()
    # engine block, frame tubes, tank, seat, fenders, exhaust
    b.add_box((0, -0.05, 0.42), (0.26, 0.40, 0.30), "trim")                 # engine
    b.add_box((0, 0.12, 0.78), (0.30, 0.56, 0.22), "paint")                 # tank
    b.add_box((0, -0.34, 0.74), (0.28, 0.46, 0.09), "interior")             # seat
    b.add_box((0, -0.50, 0.86), (0.26, 0.10, 0.20), "paint")                # tail hump
    b.add_box((0, 0.42, 0.62), (0.10, 0.44, 0.07), "trim")                  # down tube
    b.add_box((0, -0.18, 0.66), (0.09, 0.62, 0.07), "trim")                 # spine
    b.add_box((0.12, -0.52, 0.42), (0.07, 0.46, 0.09), "chrome")            # exhaust
    b.add_box((0, fF - 0.02, wr + 0.17), (0.20, 0.30, 0.06), "paint")       # front fender
    b.add_box((0, fR - 0.04, wr + 0.20), (0.22, 0.34, 0.05), "paint")       # rear fender
    for sgn in (-1, 1):                                                      # forks
        b.add_box((sgn * 0.10, fF - 0.03, wr + 0.30), (0.05, 0.07, 0.52), "chrome")
        b.add_box((sgn * 0.15, -0.32, 0.30), (0.05, 0.07, 0.30), "trim")     # footpeg strut
    objs.append(b.to_object("body", mats))

    lh = MB()
    lh.add_box((0, fF + 0.03, 0.92), (0.20, 0.10, 0.17), "light_head")
    objs.append(lh.to_object("light_head", mats))
    lt = MB()
    lt.add_box((0, fR - 0.26, 0.92), (0.14, 0.07, 0.09), "light_tail")
    objs.append(lt.to_object("light_tail", mats))

    g = MB()
    g.add_quad_pts((-0.19, fF + 0.01, 1.00), (0.19, fF + 0.01, 1.00),
                   (0.17, fF - 0.05, 1.18), (-0.17, fF - 0.05, 1.18), "glass")
    objs.append(g.to_object("glass", mats))

    pl = MB()
    pl.add_quad_pts((0.17, fR - 0.30, 0.56), (-0.17, fR - 0.30, 0.56),
                    (-0.17, fR - 0.30, 0.64), (0.17, fR - 0.30, 0.64),
                    "decal", quad_uv("plate", flip=True))
    objs.append(pl.to_object("details", mats))

    st = MB()
    st.add_box((0, 0, 0), (0.62, 0.05, 0.05), "trim")
    for sgn in (-1, 1):
        st.add_box((sgn * 0.26, -0.03, 0), (0.12, 0.09, 0.055), "interior")
    sw = st.to_object("steering", mats)
    sw.location = (0, fF - 0.10, 1.02)
    objs.append(sw)
    return objs, mats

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
                   cowl=0.50, roof_f=-0.10, roof_r=-0.86, rgb=-1.18, belt=0.94,
                   nose_z=0.80, tail_z=0.98, deck_z=1.02, bpillar=-0.44,
                   tail_light_z=1.00,
                   top_pts=[(-2.02, 1.12), (-1.70, 1.14), (-1.18, 1.10), (0.50, 0.94),
                            (0.80, 0.925), (1.72, 0.85), (1.92, 0.80), (2.02, 0.74)]))
SPECS.append(sedan("lander", "لندر", 4.95, 1.98, 1.90, 2.85, 0.385,
                   (0.92, 0.92, 0.90), ["#E8E8E4 white", "#2A2C30 black", "#5B6A52 olive",
                                        "#8A8D92 silver", "#6B4B2E sand"],
                   cowl=0.72, roof_f=0.18, roof_r=-1.18, rgb=-1.78, belt=1.22,
                   nose_z=1.12, tail_z=1.30, deck_z=1.42, bpillar=-0.40, ww=0.265,
                   z_sill=0.56, roof_rack=True, style="suv",
                   tail_light_z=1.40,
                   top_pts=[(-2.475, 1.60), (-2.0, 1.62), (-1.78, 1.56), (0.72, 1.22),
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
                  belt=1.72, cowl=5.40, roof_f=5.10, roof_r=-5.30, rgb=-5.70,
                  deck_z=3.05, nose_z=2.30, tail_z=3.05, z_sill=0.86, z_bot=0.42,
                  bpillar=1.90, bpillar_w=0.09, door_f0=0.20, door_f1=1.60,
                  rear_seat=False, roof_z=3.15, wheel_seg=18, track=1.02,
                  station_step=0.9, station_limit=26, wheel_tilt=40, driver_x=-0.90,
                  light_w=0.4, tail_light_z=1.10,
                  extra_cabin_stations=[3.6, 3.45, 2.0, 1.80, 0.3, 0.15,
                                        -1.4, -1.55, -3.0, -3.15],
                  glass_all_sides=True,
                  top_pts=[(-6.0, 3.05), (-5.7, 3.08), (5.10, 3.08), (5.40, 1.90),
                           (5.80, 1.74), (6.0, 1.50)],
                  wscale=[(-6.0, 0.92), (-5.4, 1.0), (5.2, 1.0), (5.7, 0.96), (6.0, 0.82)],
                  accent_bands=[(-6.0, 6.0, 0.90, 1.30)],
                  side_decals={"busside": (-4.6, -2.0, 1.90, 2.40)},
                  extras=[("decal", ((-1.0, 5.95, 2.10), (1.0, 5.95, 2.10),
                                     (1.0, 5.95, 2.42), (-1.0, 5.95, 2.42)), "busled",
                           "decal_lit")]))
SPECS.append(dict(name="motor", fa="موتور ۱۲۵", L=1.95, W=0.72, H=1.18, wb=1.26,
                  wr=0.30, style="bike", paint=(0.75, 0.12, 0.14),
                  colours=["#BF1F22 red", "#1B1C20 black", "#1E5FA8 blue",
                           "#D8D9DB silver"]))

# --------------------------------------------------------------------------- #
# scene / export / render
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

def dims(objs):
    lo = Vector((1e9, 1e9, 1e9))
    hi = Vector((-1e9, -1e9, -1e9))
    for ob in objs:
        if ob.type != "MESH":
            continue
        for c in ob.bound_box:
            p = ob.matrix_world @ Vector(c)
            for i in range(3):
                lo[i] = min(lo[i], p[i])
                hi[i] = max(hi[i], p[i])
    return [round(hi[0] - lo[0], 3), round(hi[1] - lo[1], 3), round(hi[2] - lo[2], 3)]

def setup_render(spec):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = int(os.environ.get("SAMPLES", 24))
    sc.cycles.use_denoising = True
    sc.render.resolution_x = 520
    sc.render.resolution_y = 390
    sc.render.film_transparent = False
    sc.view_settings.view_transform = "Standard"
    w = bpy.data.worlds.new("w")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.42, 0.46, 0.52, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 1.2
    sc.world = w
    # ground
    bpy.ops.mesh.primitive_plane_add(size=max(40, spec["L"] * 6))
    gp = bpy.context.object
    gm = make_mat("ground", (0.30, 0.31, 0.33, 1), rough=0.9)
    gp.data.materials.append(gm)
    # key + fill
    for loc, energy, rot in (((6, 6, 9), 5.0, None), ((-7, -4, 5), 2.0, None)):
        bpy.ops.object.light_add(type="AREA", location=loc)
        lt = bpy.context.object
        lt.data.energy = energy * 400 * max(1.0, spec["L"] / 4.5) ** 2
        lt.data.size = 8
        d = Vector((0, 0, 0)) - Vector(loc)
        lt.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    bpy.ops.object.light_add(type="SUN", location=(0, 0, 10))
    bpy.context.object.data.energy = 2.2
    bpy.context.object.rotation_euler = (math.radians(50), 0, math.radians(35))
    # 3/4 camera
    L = spec["L"]
    d = L * 1.35 + 1.6
    cam_loc = Vector((d * 0.72, d * 0.80, L * 0.42 + 0.9))
    bpy.ops.object.camera_add(location=cam_loc)
    cam = bpy.context.object
    tgt = Vector((0, 0, spec["H"] * 0.42))
    cam.rotation_euler = (tgt - cam_loc).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = 52
    sc.camera = cam

def main():
    report = {"generated": time.strftime("%Y-%m-%d %H:%M"), "units": "metres",
              "orientation": "exported +Y up, vehicle faces -Z (Godot forward)",
              "texture": "atlas.png (256x256, embedded in each GLB)",
              "vehicles": []}
    rp = os.path.join(HERE, "cars_report.json")
    if os.path.exists(rp):
        try:
            report["vehicles"] = json.load(open(rp)).get("vehicles", [])
        except Exception:
            pass
    for spec in SPECS:
        if ONLY and spec["name"] not in ONLY:
            continue
        t0 = time.time()
        clear_scene()
        objs, mats = (build_bike(spec) if spec["style"] == "bike" else build_vehicle(spec))
        path = os.path.join(HERE, spec["name"] + ".glb")
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True,
                                  export_apply=True, use_selection=False,
                                  export_materials="EXPORT", export_image_format="AUTO")
        ent = {"name": spec["name"], "persian_name": spec["fa"], "file": spec["name"] + ".glb",
               "style": spec["style"], "triangles": tri_count(objs),
               "dimensions_LxWxH_m": dims(objs),
               "wheelbase_m": spec["wb"], "wheel_radius_m": spec["wr"],
               "nodes": sorted(o.name for o in objs),
               "materials": sorted({m.name for o in objs if o.type == "MESH"
                                    for m in o.data.materials}),
               "paint_colour_variants": spec["colours"],
               "build_seconds": round(time.time() - t0, 1)}
        report["vehicles"] = [v for v in report["vehicles"] if v["name"] != spec["name"]]
        report["vehicles"].append(ent)
        print("BUILT", spec["name"], ent["triangles"], ent["dimensions_LxWxH_m"])
        if DO_RENDER:
            setup_render(spec)
            bpy.context.scene.render.filepath = os.path.join(RENDERS, spec["name"] + ".png")
            bpy.ops.render.render(write_still=True)
            print("RENDERED", spec["name"])
    report["vehicles"].sort(key=lambda v: v["name"])
    with open(rp, "w") as fh:
        json.dump(report, fh, indent=2, ensure_ascii=False)
    print("REPORT_OK", len(report["vehicles"]))

main()
