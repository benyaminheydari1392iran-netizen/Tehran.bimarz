# ================================================================ job uniforms (v3)
# exec'd from build_char.py just before "finalize meshes"; uses its helpers/landmarks.
# Every part follows the existing slot prefixes so Godot picks the material by name:
#   top_* shirt_mat, jacket_* jacket_mat, bottom_* pants_mat, hat_* hat_mat, acc_* own colour.
# Female parts that sit over a hijab are built one hijab-thickness larger (HOFF).
from mathutils.bvhtree import BVHTree as _BVHT

GF = GENDER == "female"
HOFF = 0.024 if GF else 0.0          # over-hijab clearance for hats / hood
hr = (HBACK - HFRONT) / 2

def bvh_of(*objs):
    cos, polys = [], []
    for ob in objs:
        base = len(cos)
        cos += [v.co.copy() for v in ob.data.vertices]
        polys += [tuple(base + i for i in p.vertices) for p in ob.data.polygons]
    return _BVHT.FromPolygons(cos, polys)

def hood_w(p):
    if p.z > CHIN + 0.01:
        return near_weights(p, {"head"})
    if p.z > SHOULDER_Z + 0.04:
        return near_weights(p, {"head", "neck_01", "spine_03"})
    return near_weights(p, SHOULDER_BONES)

def waist_w(p):
    return near_weights(p, {"spine_01", "pelvis", "spine_02"})

def low_w(p):
    if p.z > PELV.z:
        return {"spine_01": 0.5, "pelvis": 0.5}
    side = "thigh_l" if p.x > 0 else "thigh_r"
    k = min(1.0, (PELV.z - p.z) / 0.6)
    return {"pelvis": 1 - 0.4 * k, side: 0.4 * k}

def coat_w(p):
    if p.z > PELV.z + 0.05:
        return torso_w(p)
    return low_w(p)

def outward(tree, c, d, layer=0.025, maxd=0.6):
    """distance from c along d to the outermost garment layer hit (layers within `layer` of each other)."""
    loc, nrm, idx, dd = tree.ray_cast(c, d, maxd)
    if loc is None:
        return None
    best = (loc - c).length
    for _ in range(4):
        loc2, n2, i2, d2 = tree.ray_cast(c + d * (best + 0.0015), d, layer)
        if loc2 is None:
            break
        best = (loc2 - c).length
    return best

def band(name, tree, zc, h, off, wfn, mat="acc", ncol=30, cy=None, rows=2, skip=None):
    """horizontal ring hugging `tree` (garment BVH) between zc+h/2 and zc-h/2."""
    cy = PELV.y if cy is None else cy
    radii = []
    for i in range(ncol):
        a = i * math.tau / ncol
        d = Vector((math.cos(a), math.sin(a), 0))
        best = 0.0
        for r in range(rows + 1):
            z = zc + h / 2 - h * r / rows
            dist = outward(tree, Vector((0, cy, z)), d)
            if dist is not None:
                best = max(best, dist)
        radii.append(best + off if best > 0 else 0.15)
    v, f, w = [], [], []
    for r in range(rows + 1):
        z = zc + h / 2 - h * r / rows
        for i in range(ncol):
            a = i * math.tau / ncol
            p = Vector((0, cy, z)) + Vector((math.cos(a), math.sin(a), 0)) * radii[i]
            v.append(p); w.append(wfn(p))
    for r in range(rows):
        for i in range(ncol):
            a0 = i * math.tau / ncol
            if skip is not None and skip(a0 + math.pi / ncol):
                continue
            j = (i + 1) % ncol
            f.append((r * ncol + i, r * ncol + j, (r + 1) * ncol + j, (r + 1) * ncol + i))
    ob = build_mesh(name, v, f, w, mat)
    bm = bmesh.new(); bm.from_mesh(ob.data)
    bmesh.ops.delete(bm, geom=[x for x in bm.verts if not x.link_faces], context="VERTS")
    bm.to_mesh(ob.data); bm.free()
    return ob

def limb_ring(name, tree, bone, t0, t1, off, mat="acc", segs=12):
    """short sleeve band around a limb bone between t0..t1 along the bone, hugging `tree`."""
    b = rig.data.bones[bone]
    a_, b_ = b.head_local.copy(), b.tail_local.copy()
    ax = (b_ - a_).normalized()
    u = ax.orthogonal().normalized(); w2 = ax.cross(u).normalized()
    v, f, wt = [], [], []
    for t in (t0, t1):
        c = a_.lerp(b_, t)
        for i in range(segs):
            ang = i * math.tau / segs
            d = u * math.cos(ang) + w2 * math.sin(ang)
            dist = outward(tree, c, d, maxd=0.15)
            rr = (dist if dist is not None else 0.05) + off
            v.append(c + d * rr); wt.append({bone: 1.0})
    for i in range(segs):
        j = (i + 1) % segs
        f.append((i, j, segs + j, segs + i))
    return build_mesh(name, v, f, wt, mat)

def proj(tree, x, z, off, front=True):
    sgn = 1 if front else -1
    loc, nrm, idx, dd = tree.ray_cast(Vector((x, -0.7 * sgn, z)), Vector((0, sgn, 0)), 1.5)
    if loc is None:
        return Vector((x, -0.12 * sgn, z)), Vector((0, -sgn, 0))
    if nrm.y * -sgn < 0:
        nrm = -nrm
    return loc + nrm * off, nrm

def sheet(name, tree, x0, x1, z0, z1, off, wfn, mat="acc", nc=8, nr=8, front=True, flat_below=None, relax=0):
    """grid projected on the front/back of `tree`; below flat_below the sheet hangs flat (apron)."""
    v, f, w = [], [], []
    rows = []
    for j in range(nr + 1):
        z = z0 + (z1 - z0) * j / nr
        row = []
        for i in range(nc + 1):
            x = x0 + (x1 - x0) * i / nc
            p, _ = proj(tree, x, z, off, front)
            row.append(p)
        if flat_below is not None and z < flat_below:
            yy = min(p.y for p in row) if front else max(p.y for p in row)
            row = [Vector((p.x, yy, p.z)) for p in row]
        rows.append(row)
    for _ in range(relax):   # keep the most-outward y of each 3x3 neighbourhood -> smooth over bumps
        new = [[p.copy() for p in r] for r in rows]
        for j in range(nr + 1):
            for i in range(nc + 1):
                ys = [rows[jj][ii].y for jj in range(max(0, j - 1), min(nr, j + 1) + 1) for ii in range(max(0, i - 1), min(nc, i + 1) + 1)]
                new[j][i].y = (min(ys) if front else max(ys)) * 0.5 + rows[j][i].y * 0.5
        rows = new
    for row in rows:
        for p in row:
            v.append(p); w.append(wfn(p))
    for j in range(nr):
        for i in range(nc):
            a = j * (nc + 1) + i
            q = (a, a + 1, a + nc + 2, a + nc + 1)
            f.append(q if front else q[::-1])
    return build_mesh(name, v, f, w, mat)

def join_all(base, *rest):
    for r_ in rest:
        merge_into(base, r_)
    return base

def plate(name, tree, x, z, off, sx, sz, th, wfn, mat="acc", front=True):
    p, n = proj(tree, x, z, off + th, front)
    rot = Vector((0, -1 if front else 1, 0)).rotation_difference(n).to_matrix()
    return box_mesh(name, p, (sx, th, sz), wfn, mat, rot=rot)

def details(ob, epaulettes=True, pockets=True, off=0.004, pocket_z=None, buttons=None):
    """epaulettes / chest pocket flaps / button rows projected onto garment `ob` (merged into it)."""
    tree = bvh_of(ob)
    extra = []
    if epaulettes:
        for sx in (1, -1):
            x = sx * 0.125
            loc, nrm, idx, dd = tree.ray_cast(Vector((x, SP3.y + 0.0, SHOULDER_Z + 0.4)), Vector((0, 0, -1)), 1.0)
            if loc is None:
                continue
            rot = Vector((0, 0, 1)).rotation_difference(nrm if nrm.z > 0 else -nrm).to_matrix()
            extra.append(box_mesh("ep", loc + Vector((0, 0, 0.005)), (0.04, 0.026, 0.004), lambda p: near_weights(p, {"clavicle_l", "clavicle_r", "spine_03"}), "cloth_top", rot=rot))
    if pockets:
        pz = CHEST_Z - 0.01 if pocket_z is None else pocket_z
        for sx in (1, -1):
            extra.append(plate("pk", tree, sx * 0.07, pz, off, 0.034, 0.012, 0.004, torso_w, "cloth_top"))
            extra.append(plate("pkb", tree, sx * 0.07, pz - 0.05, off * 0.5, 0.032, 0.04, 0.002, torso_w, "cloth_top"))
    if buttons:
        for (bx, z0, z1, n) in buttons:
            for k in range(n):
                z = z0 + (z1 - z0) * k / max(1, n - 1)
                extra.append(plate("bt", tree, bx, z, off, 0.007, 0.007, 0.004, torso_w, "cloth_top"))
    for e in extra:
        merge_into(ob, e)
    return ob

def neck_collar(name, rise=0.04, off=0.0, gap=40, mat="cloth_top"):
    """stand-up / mandarin collar ring around the neck, open at the front by `gap` degrees."""
    v, f = tube(0, NECKB.y + 0.005, NECKB.z + 0.02 + rise, NECKB.z - 0.035, 0.06 + off, 0.058 + off, 0.08 + off, 0.078 + off,
                math.radians(-90 + gap / 2), math.radians(270 - gap / 2), 2, 18)
    return build_mesh(name, [Vector(x) for x in v], f, [torso_w(Vector(x)) for x in v], mat)

def skirt_open(ob, gap=0.03, cy=None):
    """delete front faces |x|<gap to make an open coat front."""
    cy = PELV.y if cy is None else cy
    face_filter(ob, lambda vs, c: not (abs(c.x) < gap and c.y < cy))
    return ob

U = {}
CHEST_Z = SHOULDER_Z - 0.08

# ----------------------------------------------------------------- TOPS
uni = tsrc("top_uniform", TORSO | UARM | FARM, 0.008, 1350, smooth=5, off_fn=sleeve(0.007), hem=0.004)
merge_into(uni, collar("ucollar", 0.004))
details(uni, buttons=[(0.0, NECKB.z - 0.09, WAIST_Z + 0.02, 6)])
U["top_uniform"] = uni

if GF:
    # long tunic scrubs (hips covered, long sleeves)
    scr = tsrc("top_scrubs", TORSO | UARM | FARM | {"pelvis"}, 0.009, 1350, smooth=6, off_fn=sleeve(0.008), hem=0.004,
               extra=lambda vs, c: c.z > PELV.z - 0.05)
    merge_into(scr, skirt_gen("scrskirt", PELV.z + 0.02, PELV.z - 0.22, 0.036, 0.004, ncol=24, nrow=4))
else:
    vneck = lambda c: c.y < SP3.y - 0.02 and c.z > NECKB.z - 0.14 and abs(c.x) < max(0.0, (c.z - (NECKB.z - 0.14))) * 0.42
    scr = tsrc("top_scrubs", TORSO | UARM, 0.010, 1150, smooth=6, off_fn=sleeve(0.008), hem=0.005, cut=vneck)
details(scr, epaulettes=False, pockets=False)
scr_t = bvh_of(scr)
merge_into(scr, plate("spk", scr_t, 0.075, CHEST_Z - 0.04, 0.002, 0.035, 0.035, 0.003, torso_w, "cloth_top"))
U["top_scrubs"] = scr

chef = tsrc("top_chef", TORSO | UARM | FARM | ({"pelvis"} if GF else set()), 0.012, 1350, smooth=6, off_fn=sleeve(0.01), hem=0.005,
            extra=(lambda vs, c: c.z > PELV.z - 0.05) if GF else None)
if GF:
    merge_into(chef, skirt_gen("chskirt", PELV.z + 0.02, PELV.z - 0.24, 0.036, 0.004, ncol=24, nrow=4))
merge_into(chef, neck_collar("chcollar", rise=0.025, off=0.006, gap=30))
details(chef, epaulettes=False, pockets=False, buttons=[(0.055, CHEST_Z + 0.04, WAIST_Z + 0.04, 5), (-0.055, CHEST_Z + 0.04, WAIST_Z + 0.04, 5)])
U["top_chef"] = chef

# hacker hoodie, hood up (female hood clears the maghnae; female body is mid-thigh long)
hb = tsrc("top_hoodup", TORSO | UARM | FARM | ({"pelvis"} if GF else set()), 0.013, 1300, smooth=7, off_fn=sleeve(0.01), hem=0.007,
          extra=(lambda vs, c: c.z > PELV.z - 0.05) if GF else None)
hood_up = hood_gen("hoodup", NECK_Z - 0.06, E.z + 0.075 + HOFF * 0.5, CHIN - 0.025, 62, 0.03 + HOFF, n=26, nrow=16, wfn=hood_w, off_low=0.045 + HOFF)
merge_into(hb, hood_up)
if GF:
    merge_into(hb, skirt_gen("hbskirt", PELV.z + 0.02, PELV.z - 0.22, 0.038, 0.004, ncol=24, nrow=4))
U["top_hoodup"] = hb

# ----------------------------------------------------------------- JACKETS
def long_coat(name, z_bot, off, d=0.02, gap=0.03, flare=0.006, lapel=True, belt=False):
    up = tsrc(name, TORSO | UARM | FARM | {"pelvis"}, d, 1250, smooth=6, off_fn=sleeve(0.012), hem=0.004, cut=BLAZER_OPEN,
              extra=lambda vs, c: c.z > PELV.z - 0.04)
    sk = skirt_gen(name + "sk", PELV.z + 0.06, z_bot, off, flare, ncol=26, nrow=10)
    skirt_open(sk, gap)
    merge_into(up, sk)
    if lapel:
        merge_into(up, neck_collar(name + "col", rise=0.03, off=0.018, gap=70, mat="cloth_jacket"))
    if belt:
        merge_into(up, band(name + "belt", bvh_of(up), WAIST_Z - 0.02, 0.035, 0.004, waist_w, "cloth_jacket", skip=lambda a: abs(math.cos(a)) < 0.12 and math.sin(a) < 0))
    return up

U["jacket_labcoat"] = long_coat("jacket_labcoat", KNEE_Z - 0.02, 0.03, gap=0.035)
lt = bvh_of(U["jacket_labcoat"])
for sx in (1, -1):
    merge_into(U["jacket_labcoat"], plate("lpk", lt, sx * 0.12, PELV.z - 0.08, 0.002, 0.045, 0.05, 0.003, low_w, "cloth_jacket"))
U["jacket_trench"] = long_coat("jacket_trench", KNEE_Z - 0.2, 0.035, d=0.024, gap=0.025, flare=0.009, belt=True)

hv = tsrc("acc_hivis", TORSO | {"pelvis"}, 0.022 + (0.008 if GF else 0.0), 850, smooth=5, hem=0.003,
          extra=lambda vs, c: c.z > PELV.z - 0.03 and not (abs(c.x) > 0.11 and c.z > SHOULDER_Z - 0.18)
          and not (abs(c.x) < 0.052 and c.z > NECKB.z - 0.06)
          and not (c.y < SP3.y - 0.02 and abs(c.x) < 0.05 * sm(CHEST_Z - 0.03, NECKB.z - 0.05, c.z) and c.z > CHEST_Z - 0.03)
          and not (c.z > SHOULDER_Z + 0.01 and abs(c.x) > 0.115))
set_mat(hv, "acc")
U["acc_hivis"] = hv

pm = tsrc("jacket_paramedic", TORSO | UARM | FARM | {"pelvis"}, 0.022, 1400, smooth=7, off_fn=sleeve(0.012), hem=0.004,
          extra=lambda vs, c: c.z > PELV.z - 0.06)
merge_into(pm, neck_collar("pmcol", rise=0.03, off=0.02, gap=24, mat="cloth_jacket"))
if GF:   # women's version reaches mid-thigh (manteau length)
    merge_into(pm, skirt_gen("pmsk", PELV.z + 0.02, PELV.z - 0.26, 0.036, 0.005, ncol=24, nrow=5))
U["jacket_paramedic"] = pm

# courier jacket (zip-up, stand collar); women's version mid-thigh
cj = tsrc("jacket_courier", TORSO | UARM | FARM | {"pelvis"}, 0.024, 1400, smooth=7, off_fn=sleeve(0.012), hem=0.004,
          extra=lambda vs, c: c.z > PELV.z - 0.04)
merge_into(cj, neck_collar("cjcol", rise=0.035, off=0.022, gap=20, mat="cloth_jacket"))
if GF:
    merge_into(cj, skirt_gen("cjsk", PELV.z + 0.02, PELV.z - 0.26, 0.038, 0.005, ncol=24, nrow=5))
U["jacket_courier"] = cj

fc = tsrc("jacket_fire", TORSO | UARM | FARM | {"pelvis"}, 0.026 if GF else 0.034, 1300, smooth=8, off_fn=sleeve(0.012), hem=0.004,
          extra=lambda vs, c: c.z > PELV.z - 0.04)
merge_into(fc, skirt_gen("fcsk", PELV.z + 0.04, PELV.z - 0.26, 0.05, 0.006, ncol=24, nrow=5))
if not GF:
    merge_into(fc, neck_collar("fccol", rise=0.05, off=0.03, gap=16, mat="cloth_jacket"))
U["jacket_fire"] = fc

if GF:
    # Iranian women's service manteau (police / army / security / work): knee length, closed, epaulettes + pockets
    um = tsrc("jacket_uniform_f", TORSO | UARM | FARM | {"pelvis"}, 0.018, 1300, smooth=6, off_fn=sleeve(0.01), hem=0.004,
              extra=lambda vs, c: c.z > PELV.z - 0.04)
    usk = skirt_gen("umsk", PELV.z + 0.06, KNEE_Z - 0.04, 0.03, 0.006, ncol=26, nrow=9)
    face_filter(usk, lambda vs, c: not (abs(c.x) < 0.012 and c.y < PELV.y and c.z < PELV.z - 0.25))  # front slit
    merge_into(um, usk)
    merge_into(um, collar("umcol", 0.012))
    details(um, buttons=[(0.0, CHEST_Z - 0.06, PELV.z - 0.15, 7)])
    U["jacket_uniform_f"] = um

# ----------------------------------------------------------------- BOTTOMS
ov = tsrc("bottom_overalls", LEGS, 0.014, 1150, smooth=5, off_fn=leg_loose(0.024, 0.012), hem=0.003, extra=lambda vs, c: c.z < bone_head("spine_01").z + 0.05)
top_ref = bvh_of(U["top_uniform"])
bib = sheet("bib", top_ref, -0.095, 0.095, WAIST_Z + 0.03, CHEST_Z - 0.02, 0.012, torso_w, "cloth_bottom", nc=6, nr=7)
bbk = sheet("bibb", top_ref, -0.1, 0.1, WAIST_Z + 0.03, WAIST_Z + 0.1, 0.012, torso_w, "cloth_bottom", nc=6, nr=2, front=False)
bib_t = bvh_of(bib)
merge_into(ov, bib); merge_into(ov, bbk)
for sx in (1, -1):
    merge_into(ov, strip_on_body("strapf", [(sx * 0.08, CHEST_Z - 0.02 + i * 0.035) for i in range(4)], 0.018, 0.024, torso_w, "cloth_bottom"))
    merge_into(ov, strip_on_body("strapb", [(sx * (0.085 - i * 0.012), SHOULDER_Z + 0.02 - i * 0.07) for i in range(6)], 0.018, 0.024, torso_w, "cloth_bottom", from_front=False))
merge_into(ov, plate("ovpk", bib_t, 0.0, CHEST_Z - 0.09, 0.001, 0.05, 0.04, 0.003, torso_w, "cloth_bottom"))
U["bottom_overalls"] = ov
U["bottom_bulky"] = tsrc("bottom_bulky", LEGS, 0.026, 1200, smooth=6, off_fn=leg_loose(0.03, 0.015), hem=0.004, extra=lambda vs, c: c.z < bone_head("spine_01").z + 0.02)

# ----------------------------------------------------------------- HATS
def peaked_cap(name, h_crown=0.055, visor=True, top_flare=0.03):
    bz = E.z + 0.045 + HOFF * 0.4
    rx0, ry0 = HW + 0.016 + HOFF, hr + 0.012 + HOFF
    v, f = tube(0, HCEN.y, HTOP + h_crown * 0.55 + HOFF * 0.7, bz, rx0 + top_flare, ry0 + top_flare * 1.3, rx0, ry0, 0, math.tau, 3, 20, closed=True)
    ctop = len(v); v.append((0, HCEN.y + 0.008, HTOP + h_crown * 0.62 + HOFF * 0.7)); f += [(i, (i + 1) % 20, ctop) for i in range(20)]
    ob = build_mesh(name, [Vector(x) for x in v], f, [{"head": 1.0}] * len(v), "cloth_hat")
    vb, fb = tube(0, HCEN.y, bz + 0.022, bz - 0.004, rx0 + 0.004, ry0 + 0.004, rx0 + 0.004, ry0 + 0.004, 0, math.tau, 1, 20, closed=True)
    merge_into(ob, build_mesh(name + "b", [Vector(x) for x in vb], fb, [{"head": 1.0}] * len(vb), "cloth_hat"))
    if visor:
        pv = []
        for i in range(9):
            a = math.radians(215 + i * 110 / 8)
            pv.append(Vector((math.cos(a) * (rx0 + 0.003), HCEN.y + math.sin(a) * (ry0 + 0.003), bz)))
        for i in range(9):
            a = math.radians(215 + i * 110 / 8)
            pv.append(Vector((math.cos(a) * (rx0 - 0.005) * 0.95, HCEN.y + math.sin(a) * (ry0 + 0.06), bz - 0.028)))
        merge_into(ob, build_mesh(name + "v", pv, [(i, i + 1, 9 + i + 1, 9 + i) for i in range(8)], [{"head": 1.0}] * 18, "cloth_hat"))
    return ob
U["hat_police"] = peaked_cap("hat_police")

def dome(name, rx, ry, rz, cz, cy=None, segs=18, rings=7, squash_back=0.0):
    cy = HCEN.y if cy is None else cy
    v, f = [], []
    for r in range(rings + 1):
        th = (math.pi / 2) * r / rings          # 0 top .. pi/2 rim
        for s in range(segs):
            a = s * math.tau / segs
            v.append(Vector((math.sin(th) * math.cos(a) * rx, cy + math.sin(th) * math.sin(a) * ry, cz + math.cos(th) * rz)))
    for r in range(rings):
        for s in range(segs):
            a0 = r * segs + s; b0 = r * segs + (s + 1) % segs
            f.append((a0, b0, b0 + segs, a0 + segs))
    return v, f

def brim(rin_x, rin_y, rout_x, rout_y, z_in, z_out, cy=None, segs=18, back_extra=0.0, front_extra=0.0):
    cy = HCEN.y if cy is None else cy
    v, f = [], []
    for s in range(segs):
        a = s * math.tau / segs
        v.append(Vector((math.cos(a) * rin_x, cy + math.sin(a) * rin_y, z_in)))
    for s in range(segs):
        a = s * math.tau / segs
        ex = back_extra * max(0.0, math.sin(a)) + front_extra * max(0.0, -math.sin(a))
        v.append(Vector((math.cos(a) * (rout_x + ex * 0.4), cy + math.sin(a) * (rout_y + ex), z_out - ex * 0.5)))
    for s in range(segs):
        t = (s + 1) % segs
        f.append((s, t, segs + t, segs + s))
    return v, f

def hat_from(name, parts):
    obs = [build_mesh(name + str(i), p[0], p[1], [{"head": 1.0}] * len(p[0]), "cloth_hat") for i, p in enumerate(parts)]
    base = join_all(obs[0], *obs[1:])
    base.name = name
    return base

rim_z = E.z + 0.04 + HOFF * 0.3
HX, HY = HW + 0.022 + HOFF, hr + 0.022 + HOFF
U["hat_hardhat"] = hat_from("hat_hardhat", [dome("hh", HX, HY, HTOP - rim_z + 0.035 + HOFF * 0.6, rim_z),
                                            brim(HX, HY, HX + 0.022, HY + 0.022, rim_z, rim_z - 0.008, front_extra=0.03)])
U["hat_firehelmet"] = hat_from("hat_firehelmet", [dome("fh", HX + 0.006, HY + 0.008, HTOP - rim_z + 0.045 + HOFF * 0.6, rim_z),
                                                  brim(HX + 0.006, HY + 0.008, HX + 0.03, HY + 0.03, rim_z, rim_z - 0.012, back_extra=0.07, front_extra=0.02)])
# a ridge comb on top of the fire helmet
fr_t = bvh_of(U["hat_firehelmet"])
loc, nrm, idx, dd = fr_t.ray_cast(Vector((0, HCEN.y, 2.5)), Vector((0, 0, -1)), 2.0)
if loc is not None:
    merge_into(U["hat_firehelmet"], box_mesh("comb", loc + Vector((0, 0.0, 0.004)), (0.008, hr + 0.01, 0.01), const_w("head"), "cloth_hat"))

scz = E.z + 0.035
U["hat_scrubcap"] = cap_gen("hat_scrubcap", zb_profile(E.z + 0.058, E.z + 0.03, LIP.z + 0.03), 0.012 + HOFF, mat="cloth_hat", nrow=8)
# chef toque: band + puffy top
tq = []
v, f = tube(0, HCEN.y, E.z + 0.10 + HOFF, E.z + 0.04 + HOFF * 0.3, HX - 0.004, HY - 0.004, HX - 0.004, HY - 0.004, 0, math.tau, 1, 18, closed=True)
tq.append((v, f))
v, f = tube(0, HCEN.y, HTOP + 0.11 + HOFF, E.z + 0.10 + HOFF, HX + 0.03, HY + 0.03, HX - 0.004, HY - 0.004, 0, math.tau, 4, 18, closed=True, wobble=0.05)
c_ = len(v); v.append((0, HCEN.y, HTOP + 0.13 + HOFF)); f += [(4 * 18 + i, 4 * 18 + (i + 1) % 18, c_) for i in range(18)]
tq.append((v, f))
U["hat_chef"] = hat_from("hat_chef", [([Vector(x) for x in a], b) for a, b in tq])
# beret: flattened dome tilted to the right side
bv_, bf_ = dome("br", HX + 0.035, HY + 0.035, 0.05, HTOP - 0.045 + HOFF * 0.8, segs=20, rings=6)
tilt = Matrix.Rotation(math.radians(-14), 3, "Y")
pivot = Vector((0, HCEN.y, HTOP - 0.02 + HOFF))
bv_ = [pivot + tilt @ (p - pivot) + Vector((-0.012, 0, 0)) for p in bv_]
rb, rbf = tube(0, HCEN.y, E.z + 0.075 + HOFF * 0.5, E.z + 0.055 + HOFF * 0.4, HX - 0.002, HY - 0.002, HX - 0.002, HY - 0.002, 0, math.tau, 1, 20, closed=True)
U["hat_beret"] = hat_from("hat_beret", [(bv_, bf_), ([Vector(x) for x in rb], rbf)])
# nurse cap: small folded cap on the crown (female over maghnae)
ncz = HTOP + 0.012 + HOFF
if GF and "head_maghnae" in pieces:
    _l, _n, _i, _d = bvh_of(pieces["head_maghnae"]).ray_cast(Vector((0, HCEN.y - 0.03, 2.5)), Vector((0, 0, -1)), 2.0)
    if _l is not None:
        ncz = _l.z + 0.006
nc = box_mesh("hat_nursecap", Vector((0, HCEN.y - 0.03, ncz)), (0.07, 0.04, 0.013), const_w("head"), "cloth_hat",
              rot=Matrix.Rotation(math.radians(-22), 3, "X"))
U["hat_nursecap"] = nc

# ----------------------------------------------------------------- ACCESSORIES
# reference garment surfaces the accessories are fitted to
if GF:
    TORSO_REF = bvh_of(U["jacket_uniform_f"])           # women wear these over the service manteau
else:
    TORSO_REF = bvh_of(U["top_uniform"], pieces["bottom_pants"])
badge_off = 0.004
U["acc_badge"] = plate("acc_badge", TORSO_REF, 0.08 if GF else 0.075, (SHOULDER_Z - 0.21) if GF else (CHEST_Z + 0.035), badge_off, 0.022, 0.028, 0.003, torso_w, "acc_gold")

# duty belt (+holster on the right hip, pouches on the left)
belt_z = (PELV.z + 0.02) if GF else (WAIST_Z - 0.035)
belt_tree = TORSO_REF
db = band("acc_dutybelt", belt_tree, belt_z, 0.045, 0.006, waist_w, "acc_bag", ncol=30)
db_t = bvh_of(db)
def side_pt(x_sign, z, out=0.0, yoff=0.0):
    d = Vector((x_sign, 0, 0))
    loc, nrm, idx, dd = db_t.ray_cast(Vector((x_sign * 0.6, PELV.y + yoff, z)), -d, 1.0)
    return (loc if loc is not None else Vector((x_sign * 0.18, PELV.y + yoff, z))) + d * out
hp = side_pt(-1, belt_z - 0.05, 0.022, 0.01)
merge_into(db, box_mesh("holster", hp, (0.02, 0.04, 0.075), lambda p: {"pelvis": 0.6, "thigh_r": 0.4}, "acc_bag"))
merge_into(db, box_mesh("grip", hp + Vector((0, 0.025, 0.07)), (0.014, 0.022, 0.03), lambda p: {"pelvis": 1.0}, "acc_bag",
                        rot=Matrix.Rotation(math.radians(-20), 3, "X")))
pp = side_pt(1, belt_z, 0.014, -0.04)
merge_into(db, box_mesh("pouch", pp, (0.016, 0.03, 0.03), lambda p: {"pelvis": 1.0}, "acc_bag"))
U["acc_dutybelt"] = db

# reflective strips for hi-vis vest, paramedic jacket, fire coat
hv_t = bvh_of(U["acc_hivis"])
rv = band("acc_reflect_vest", hv_t, CHEST_Z - 0.07, 0.035, 0.003, torso_w, "acc")
merge_into(rv, band("rv2", hv_t, WAIST_Z - 0.0, 0.035, 0.003, waist_w, "acc"))
for sx in (1, -1):
    merge_into(rv, sheet("rvf", hv_t, sx * 0.075 - 0.016, sx * 0.075 + 0.016, CHEST_Z - 0.05, SHOULDER_Z - 0.01, 0.003, torso_w, nc=1, nr=5))
    merge_into(rv, sheet("rvb", hv_t, sx * 0.075 - 0.016, sx * 0.075 + 0.016, CHEST_Z - 0.05, SHOULDER_Z - 0.01, 0.003, torso_w, nc=1, nr=5, front=False))
U["acc_reflect_vest"] = rv

pm_t = bvh_of(U["jacket_paramedic"])
rj = band("acc_reflect_jacket", pm_t, CHEST_Z - 0.07, 0.035, 0.003, torso_w, "acc")
merge_into(rj, band("rj2", pm_t, WAIST_Z - 0.06, 0.03, 0.003, waist_w, "acc"))
for side in ("l", "r"):
    merge_into(rj, limb_ring("rja", pm_t, "upperarm_" + side, 0.55, 0.68, 0.003))
    merge_into(rj, limb_ring("rjb", pm_t, "lowerarm_" + side, 0.6, 0.72, 0.003))
U["acc_reflect_jacket"] = rj

fc_t = bvh_of(U["jacket_fire"])
rf = band("acc_reflect_fire", fc_t, CHEST_Z - 0.07, 0.045, 0.004, torso_w, "acc")
merge_into(rf, band("rf2", fc_t, PELV.z - 0.19, 0.045, 0.004, low_w, "acc"))
for side in ("l", "r"):
    merge_into(rf, limb_ring("rfa", fc_t, "upperarm_" + side, 0.5, 0.66, 0.004))
    merge_into(rf, limb_ring("rfb", fc_t, "lowerarm_" + side, 0.62, 0.78, 0.004))
bb_t = bvh_of(U["bottom_bulky"])
for side, sx in (("l", 1), ("r", -1)):
    merge_into(rf, limb_ring("rfl", bb_t, "calf_" + side, 0.55, 0.66, 0.004))
U["acc_reflect_fire"] = rf

# stethoscope (around the neck; women's version lies on the maghnae drape)
st_r = 0.078 + (0.05 if GF else 0.0)
st_c = Vector((0, NECKB.y - 0.01 - (0.03 if GF else 0.0), NECKB.z - 0.035 - (0.03 if GF else 0.0)))
st = ring_mesh("acc_stethoscope", st_c, Vector((0, 0.45, 1)), st_r, 0.0045, torso_w, "acc", seg=18, sides=4)
st_tree = TORSO_REF
for sx in (1, -1):
    pts = [(sx * (0.05 + 0.01 * i), st_c.z - 0.02 - 0.05 * i) for i in range(5)]
    merge_into(st, strip_on_body("stt", pts, 0.004, 0.03 + (0.045 if GF else 0.0), torso_w, "acc"))
chest_p, _ = proj(TORSO_REF, 0.09, st_c.z - 0.23, 0.012 + (0.03 if GF else 0.0))
merge_into(st, ring_mesh("stdisk", chest_p, Vector((0, 1, 0)), 0.012, 0.006, torso_w, "acc", seg=10, sides=4))
U["acc_stethoscope"] = st

# lanyard + ID card
ly_off = 0.032 + (0.04 if GF else 0.0)
card_z = CHEST_Z - 0.1 - (0.07 if GF else 0.0)
z_ly0 = NECKB.z - 0.03
ly = strip_on_body("acc_lanyard", [(0.05 * (1 - i / 5), z_ly0 + (card_z - z_ly0) * i / 5) for i in range(6)], 0.005, ly_off, torso_w, "acc")
merge_into(ly, strip_on_body("ly2", [(-0.05 * (1 - i / 5), z_ly0 + (card_z - z_ly0) * i / 5) for i in range(6)], 0.005, ly_off, torso_w, "acc"))
cp, _ = proj(TORSO_REF, 0.0, card_z - 0.03, ly_off - 0.012 + 0.004)
merge_into(ly, box_mesh("card", cp, (0.028, 0.003, 0.04), torso_w, "acc"))
U["acc_lanyard"] = ly

# apron (shopkeeper / chef): bib + skirt hanging flat in front of the legs
ap_tree = bvh_of(U["jacket_uniform_f"], pieces["jacket_manteau"]) if GF else bvh_of(pieces["top_shirt"], U["top_chef"], pieces["bottom_pants"])
ap = sheet("acc_apron", ap_tree, -0.15, 0.15, KNEE_Z - 0.0, CHEST_Z - 0.01, 0.012, coat_w, "acc", nc=8, nr=12, flat_below=PELV.z - 0.02, relax=2)
for sx in (1, -1):
    merge_into(ap, strip_on_body("aps", [(sx * (0.075 + 0.006 * i), CHEST_Z - 0.01 + 0.035 * i) for i in range(5)], 0.008, 0.02 + (0.02 if GF else 0.0), torso_w, "acc"))
merge_into(ap, band("apt", ap_tree, WAIST_Z - 0.0, 0.02, 0.004, waist_w, "acc", skip=lambda a: math.sin(a) < -0.2))
U["acc_apron"] = ap

# delivery box backpack (Snapfood-style)
back_p, _ = proj(bvh_of(U["jacket_courier"]), 0.0, SHOULDER_Z - 0.18, 0.0, front=False)
box_c = Vector((0, back_p.y + 0.02 + 0.17 + (0.02 if GF else 0.0), SHOULDER_Z - 0.2))
dbx = box_mesh("acc_deliverybox", box_c, (0.2, 0.17, 0.21), const_w("spine_03"), "acc_bag")
merge_into(dbx, box_mesh("lid", box_c + Vector((0, 0, 0.215)), (0.205, 0.175, 0.008), const_w("spine_03"), "acc_bag"))
for sx in (1, -1):
    merge_into(dbx, strip_on_body("dst", [(sx * 0.085, SHOULDER_Z + 0.01 - i * 0.06) for i in range(5)], 0.016, 0.034 + (0.02 if GF else 0.0), torso_w, "acc_bag"))
U["acc_deliverybox"] = dbx

# hacker face mask (full face plate with eye holes)
mv, mf, mw = [], [], []
NR_, NC_ = 8, 12
z_top_, z_bot_ = E.z + 0.05, CHIN - 0.008
for j in range(NR_ + 1):
    z = z_top_ + (z_bot_ - z_top_) * j / NR_
    for i in range(NC_ + 1):
        a = FWD + math.radians(-75 + 150 * i / NC_)
        d = Vector((math.cos(a), math.sin(a), 0))
        org = Vector((0, HCEN.y, z)) + d * 0.6
        loc, nrm, idx, dd = BVH.ray_cast(org, -d, 1.0)
        if loc is None: loc = Vector((0, HCEN.y, z)) + d * 0.09; nrm = d
        mv.append(loc + (nrm * 0.3 + d * 0.7).normalized() * (0.014 + 0.006 * math.sin(math.pi * i / NC_)))
        mw.append({"head": 1.0})
for j in range(NR_):
    for i in range(NC_):
        a0 = j * (NC_ + 1) + i
        q = (a0, a0 + 1, a0 + NC_ + 2, a0 + NC_ + 1)
        c = sum((mv[x] for x in q), Vector()) / 4
        if any((Vector((c.x - EE.x, 0, c.z - EE.z))).length < 0.016 for EE in (EL, ER)):
            continue
        mf.append(q)
U["acc_facemask"] = build_mesh("acc_facemask", mv, mf, mw, "acc_mask")

for k_, ob_ in U.items():
    ob_.name = k_; ob_.data.name = k_
    pieces[k_] = ob_
print("UNIFORM_PARTS", sorted(U.keys()))
