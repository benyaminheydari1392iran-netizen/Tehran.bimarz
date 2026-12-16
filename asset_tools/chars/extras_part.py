# ================================================================ wardrobe extras
def box_mesh(name, center, size, wfn, mat, rot=None):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for vv in bm.verts:
        co = Vector((vv.co.x * size[0], vv.co.y * size[1], vv.co.z * size[2]))
        if rot is not None:
            co = rot @ co
        vv.co = co + center
    m = bpy.data.meshes.new(name); bm.to_mesh(m); bm.free()
    ob = bpy.data.objects.new(name, m); bpy.context.collection.objects.link(ob)
    for vi, vv in enumerate(m.vertices):
        for bn, ww in wfn(vv.co).items():
            g = ob.vertex_groups.get(bn) or ob.vertex_groups.new(name=bn)
            g.add([vi], ww, "REPLACE")
    m.uv_layers.new(name="UVMap")
    set_mat(ob, mat)
    return ob

def ring_mesh(name, center, axis, R, r, wfn, mat, seg=16, sides=6, flat=1.0):
    axis = axis.normalized()
    u = axis.orthogonal().normalized(); v2 = axis.cross(u).normalized()
    verts, faces, wts = [], [], []
    for i in range(seg):
        a = i * math.tau / seg
        c = center + (u * math.cos(a) + v2 * math.sin(a)) * R
        radial = (c - center).normalized()
        for j in range(sides):
            b = j * math.tau / sides
            p = c + radial * math.cos(b) * r + axis * math.sin(b) * r * flat
            verts.append(p); wts.append(wfn(p))
    for i in range(seg):
        for j in range(sides):
            a0 = i * sides + j; a1 = i * sides + (j + 1) % sides
            b0 = ((i + 1) % seg) * sides + j; b1 = ((i + 1) % seg) * sides + (j + 1) % sides
            faces.append((a0, b0, b1, a1))
    return build_mesh(name, verts, faces, wts, mat)

def const_w(bn):
    return lambda p: {bn: 1.0}

def strip_on_body(name, pts_xz, half_w, off, wfn, mat, from_front=True):
    """vertical ribbon projected onto the body front (tie, mask straps...). pts_xz: list of (x, z)."""
    v, f, w = [], [], []
    for (x, z) in pts_xz:
        for dx in (-half_w, half_w):
            org = Vector((x + dx, -0.6 if from_front else 0.6, z))
            loc, nrm, idx, dd = BVH.ray_cast(org, Vector((0, 1 if from_front else -1, 0)), 1.5)
            if loc is None:
                loc = Vector((x + dx, -0.1, z)); nrm = Vector((0, -1, 0))
            p = loc + nrm * off
            v.append(p); w.append(wfn(p))
    for i in range(len(pts_xz) - 1):
        a = i * 2
        f.append((a, a + 1, a + 3, a + 2))
    return build_mesh(name, v, f, w, mat)

NECKB = bone_head("neck_01")
SP3 = bone_head("spine_03")
PELV = bone_head("pelvis")
KNEE_Z = bone_head("calf_l").z
WAIST_Z = bone_head("spine_01").z + 0.02

def torso_w(p):
    if p.z > SHOULDER_Z - 0.05: return near_weights(p, {"spine_03", "neck_01"})
    return near_weights(p, {"spine_03", "spine_02", "spine_01"})

def collar(name, off=0.0):
    v, f = tube(0, NECKB.y + 0.005, NECKB.z + 0.035, NECKB.z - 0.035, 0.062 + off, 0.058 + off, 0.085 + off, 0.08 + off,
                math.radians(-80), math.radians(260), 2, 18)
    return build_mesh(name, [Vector(x) for x in v], f, [torso_w(Vector(x)) for x in v], "cloth_top")

# ---- tops
tank = tsrc("top_tank", TORSO, 0.006, 900,
            extra=lambda vs, c: not (abs(c.x) > 0.105 and c.z > SHOULDER_Z - 0.2) and not (c.z > SHOULDER_Z - 0.02 and abs(c.x) > 0.06))
pieces["top_tank"] = tank
polo = tsrc("top_polo", TORSO | UARM, 0.0065, 1200)
merge_into(polo, collar("polocollar", 0.004))
pieces["top_polo"] = polo
pieces["top_jersey"] = tsrc("top_jersey", TORSO | UARM, 0.013, 1200)
formal = tsrc("top_formal", TORSO | UARM | FARM, 0.007, 1350)
merge_into(formal, collar("fcollar", 0.003))
tie_pts = [(0.0, NECKB.z - 0.045 - i * 0.05) for i in range(8)]
pieces["acc_tie"] = strip_on_body("acc_tie", tie_pts, 0.022, 0.017, torso_w, "acc")
pieces["top_formal"] = formal

# ---- jackets
pieces["jacket_blazer"] = tsrc("jacket_blazer", TORSO | UARM | FARM | {"pelvis"}, 0.024, 1600,
                               extra=lambda vs, c: c.z > PELV.z - 0.12)
pieces["jacket_bomber"] = tsrc("jacket_bomber", TORSO | UARM | FARM, 0.032, 1500)
pieces["jacket_vest"] = tsrc("jacket_vest", TORSO | {"pelvis"}, 0.024, 900,
                             extra=lambda vs, c: c.z > PELV.z - 0.02 and not (abs(c.x) > 0.11 and c.z > SHOULDER_Z - 0.18)
                             and not (c.z > SHOULDER_Z - 0.01 and abs(c.x) > 0.065))

# ---- bottoms
pieces["bottom_shorts"] = tsrc("bottom_shorts", LEGS, 0.012, 800,
                               extra=lambda vs, c: c.z < bone_head("spine_01").z + 0.02 and c.z > KNEE_Z + 0.07)
cargo = tsrc("bottom_cargo", LEGS, 0.013, 1250, extra=lambda vs, c: c.z < bone_head("spine_01").z + 0.02)
for side in (1, -1):
    th = bone_head("thigh_l" if side > 0 else "thigh_r")
    cz = (th.z + KNEE_Z) / 2 - 0.02
    org = Vector((side * 0.6, th.y, cz))
    loc, nrm, idx, dd = BVH.ray_cast(org, Vector((-side, 0, 0)), 1.0)
    if loc is None: loc = Vector((side * 0.16, th.y, cz))
    pk = box_mesh("pocket", loc + Vector((side * 0.028, 0, 0)), (0.025, 0.13, 0.15), const_w("thigh_l" if side > 0 else "thigh_r"), "cloth_bottom")
    merge_into(cargo, pk)
pieces["bottom_cargo"] = cargo

def skirt_gen(name, z_top, z_bot, off, flare, ncol=26, nrow=12):
    cy = PELV.y + 0.005
    v, f, w = [], [], []
    prev = [None] * ncol
    for j in range(nrow + 1):
        t = j / nrow
        z = z_top + (z_bot - z_top) * t
        for i in range(ncol):
            a = i * math.tau / ncol
            d = Vector((math.cos(a), math.sin(a), 0))
            org = Vector((0, cy, z)) + d * 0.8
            loc, nrm, idx, dd = BVH.ray_cast(org, -d, 1.0)
            rh = ((loc - Vector((0, cy, z))).length if loc is not None else 0.12) + off
            if prev[i] is not None:
                rh = max(rh, prev[i] + flare)
            prev[i] = rh
            p = Vector((0, cy, z)) + d * rh
            v.append(p)
            if z > PELV.z:
                w.append({"spine_01": 0.5, "pelvis": 0.5})
            else:
                side = "thigh_l" if p.x > 0 else "thigh_r"
                k = min(1.0, (PELV.z - z) / 0.6)
                w.append({"pelvis": 1 - 0.35 * k, side: 0.35 * k})
    for j in range(nrow):
        for i in range(ncol):
            a0 = j * ncol + i; a1 = j * ncol + (i + 1) % ncol
            f.append((a0, a1, a1 + ncol, a0 + ncol))
    return build_mesh(name, v, f, w, "cloth_bottom")

pieces["bottom_skirt"] = skirt_gen("bottom_skirt", WAIST_Z, KNEE_Z - 0.03, 0.014, 0.006)
pieces["bottom_longskirt"] = skirt_gen("bottom_longskirt", WAIST_Z, 0.1 + minz, 0.014, 0.008, nrow=18)

# ---- shoes
pieces["shoes_hightops"] = shell(body_src, "shoes_hightops", SEG["b_foot"] | SEG["b_calf"], 0.016, 550, floor=0.014 + minz,
                                 extra=lambda vs, c: c.z < bone_head("calf_l").z * 0.3 + minz)
def foot_bounds(side):
    pts = [v.co for v in body_src.data.vertices if _dom_b(v) in (("foot_l", "ball_l") if side > 0 else ("foot_r", "ball_r"))]
    xs = [p.x for p in pts]; ys = [p.y for p in pts]
    return (min(xs), max(xs), min(ys), max(ys))
def sole_parts(name, thick, strap):
    parts = None
    for side in (1, -1):
        x0, x1, y0, y1 = foot_bounds(side)
        fb = "foot_l" if side > 0 else "foot_r"
        bb = "ball_l" if side > 0 else "ball_r"
        wf = lambda p, fb=fb, bb=bb, ym=(y0 + y1) / 2: {bb: 1.0} if p.y < ym - 0.03 else {fb: 1.0}
        sole = box_mesh(name + "s", Vector(((x0 + x1) / 2, (y0 + y1) / 2, minz + thick / 2)),
                        ((x1 - x0) / 2 + 0.008, (y1 - y0) / 2 + 0.01, thick / 2), wf, "cloth_shoes")
        if strap:
            st = box_mesh(name + "t", Vector(((x0 + x1) / 2, y0 + (y1 - y0) * 0.3, minz + thick + 0.025)),
                          ((x1 - x0) / 2 + 0.006, 0.018, 0.012), wf, "cloth_shoes")
            merge_into(sole, st)
        if parts is None: parts = sole
        else: merge_into(parts, sole)
    return parts
pieces["shoes_sandals"] = sole_parts("shoes_sandals", 0.02, True)
pieces["shoes_slippers"] = sole_parts("shoes_slippers", 0.028, True)
heels = shell(body_src, "shoes_heels", SEG["b_foot"], 0.008, 420, floor=0.006 + minz)
for side in (1, -1):
    x0, x1, y0, y1 = foot_bounds(side)
    hb = box_mesh("heel", Vector(((x0 + x1) / 2, y1 - 0.025, minz + 0.03)), (0.016, 0.016, 0.03),
                  const_w("foot_l" if side > 0 else "foot_r"), "cloth_shoes")
    merge_into(heels, hb)
pieces["shoes_heels"] = heels

# ---- hats
capb = cap_gen("hat_capback", zb_profile(E.z + 0.058, E.z + 0.04, E.z + 0.012), 0.03, mat="cloth_hat", nrow=8)
bv2 = []
for i in range(11):
    a = math.radians(25 + i * 130 / 10)
    bv2.append(Vector((math.cos(a) * (HW + 0.03), HCEN.y + math.sin(a) * (hr + 0.03), E.z + 0.055)))
for i in range(11):
    a = math.radians(25 + i * 130 / 10)
    bv2.append(Vector((math.cos(a) * (HW + 0.02) * 0.92, HCEN.y + math.sin(a) * (hr + 0.09), E.z + 0.04)))
merge_into(capb, build_mesh("brimb", bv2, [(i, 11 + i, 11 + i + 1, i + 1) for i in range(10)], [{"head": 1.0}] * 22, "cloth_hat"))
pieces["hat_capback"] = capb
# bucket hat: dome + sloped brim
bucket = cap_gen("hat_bucket", zb_profile(E.z + 0.05, E.z + 0.035, E.z + 0.02), 0.034, mat="cloth_hat", nrow=8)
v, f = tube(0, HCEN.y, E.z + 0.05, E.z + 0.015, HW + 0.035, hr + 0.035, HW + 0.075, hr + 0.075, 0, math.tau, 1, 20, closed=True)
merge_into(bucket, build_mesh("bbrim", [Vector(x) for x in v], f, [{"head": 1.0}] * len(v), "cloth_hat"))
pieces["hat_bucket"] = bucket
pieces["hat_bandana"] = cap_gen("hat_bandana", zb_profile(E.z + 0.06, E.z + 0.025, E.z - 0.01), 0.013, mat="cloth_hat", nrow=8)

# ---- third hijab style (loose shawl, hairline further back, long drape)
if GENDER == "female":
    pieces["head_shawl"] = hood_gen("head_shawl", SHOULDER_Z - 0.2, E.z + 0.085, CHIN - 0.012, 70, 0.03,
                                    mono_z=CHIN - 0.005, wfn=scarf_w, off_low=0.055, flare=0.002, flare_z=SHOULDER_Z)

# ---- accessories
def glasses(name, dark):
    parts = []
    lens_z = E.z + 0.002
    fy = min(EL.y, ER.y) - 0.03
    for EE in (EL, ER):
        parts.append(ring_mesh(name + "r", Vector((EE.x, fy, lens_z)), Vector((0, 1, 0)), 0.021, 0.0028, const_w("head"), "acc", seg=14, sides=4))
        if dark:
            v = [Vector((EE.x + math.cos(i * math.tau / 12) * 0.02, fy + 0.001, lens_z + math.sin(i * math.tau / 12) * 0.02)) for i in range(12)]
            c = len(v); v.append(Vector((EE.x, fy + 0.001, lens_z)))
            parts.append(build_mesh(name + "l", v, [(i, (i + 1) % 12, c) for i in range(12)], [{"head": 1.0}] * 13, "acc_lens"))
    parts.append(box_mesh(name + "b", Vector((0, fy, lens_z + 0.004)), (0.012, 0.002, 0.002), const_w("head"), "acc"))
    for sx in (1, -1):
        parts.append(box_mesh(name + "t", Vector((sx * (HW + 0.004), (fy + HCEN.y) / 2, lens_z + 0.006)),
                              (0.002, abs(HCEN.y - fy) / 2 + 0.01, 0.002), const_w("head"), "acc"))
    base = parts[0]
    for p_ in parts[1:]:
        merge_into(base, p_)
    base.name = name
    return base
pieces["acc_glasses"] = glasses("acc_glasses", False)
pieces["acc_sunglasses"] = glasses("acc_sunglasses", True)
hl = bone_head("hand_l"); la = bone_head("lowerarm_l")
wrist = la.lerp(hl, 0.9)
pieces["acc_watch"] = ring_mesh("acc_watch", wrist, hl - la, 0.03, 0.006, const_w("lowerarm_l"), "acc", seg=14, sides=4, flat=2.0)
bp = box_mesh("acc_backpack", Vector((0, SP3.y + 0.16, SP3.z - 0.02)), (0.15, 0.065, 0.2), const_w("spine_03"), "acc_bag")
for sx in (1, -1):
    stp = strip_on_body("strap", [(sx * 0.085, SHOULDER_Z + 0.01 - i * 0.06) for i in range(5)], 0.016, 0.03, torso_w, "acc_bag")
    merge_into(bp, stp)
pieces["acc_backpack"] = bp
pieces["acc_chain"] = ring_mesh("acc_chain", Vector((0, NECKB.y - 0.012, NECKB.z - 0.035)), Vector((0, 0.35, 1)), 0.075, 0.0035,
                                torso_w, "acc_gold", seg=18, sides=4)
pieces["acc_gloves"] = shell(body_src, "acc_gloves", SEG["b_hand"], 0.006, 700)
mask_rows = []
mv, mf, mw = [], [], []
NR, NC = 6, 12
for j in range(NR + 1):
    z = (E.z - 0.03) + ((CHIN - 0.005) - (E.z - 0.03)) * j / NR
    for i in range(NC + 1):
        a = FWD + math.radians(-80 + 160 * i / NC)
        d = Vector((math.cos(a), math.sin(a), 0))
        org = Vector((0, HCEN.y, z)) + d * 0.6
        loc, nrm, idx, dd = BVH.ray_cast(org, -d, 1.0)
        if loc is None: loc = Vector((0, HCEN.y, z)) + d * 0.09; nrm = d
        mv.append(loc + (nrm * 0.3 + d * 0.7).normalized() * (0.012 + 0.006 * math.sin(math.pi * i / NC)))
        mw.append({"head": 1.0})
for j in range(NR):
    for i in range(NC):
        a0 = j * (NC + 1) + i
        mf.append((a0, a0 + 1, a0 + NC + 2, a0 + NC + 1))
pieces["acc_mask"] = build_mesh("acc_mask", mv, mf, mw, "acc_mask")

# ---- more beards (male)
if GENDER == "male":
    def chin_keep(vs, c):
        jaw = c.z < LIP.z - 0.012 and c.y > E.y - 0.03
        return beard_keep(vs, c) and (jaw or (c.z < LIP.z - 0.03))
    pieces["beard_trimmed"] = head_shell("beard_trimmed", lambda vs, c: beard_keep(vs, c) or stache_keep(vs, c), 0.005, 450, bones={"head", "neck_01"})
    pieces["beard_chinstrap"] = head_shell("beard_chinstrap", chin_keep, 0.004, 300, bones={"head", "neck_01"})
    lb = head_shell("beard_long", lambda vs, c: beard_keep(vs, c) or stache_keep(vs, c), 0.012, 500, noise=0.003, bones={"head", "neck_01"})
    bmx = bmesh.new(); bmx.from_mesh(lb.data)
    for vv in bmx.verts:
        if vv.co.z < LIP.z - 0.02 and vv.co.y < E.y + 0.04:
            k = min(1.0, (LIP.z - 0.02 - vv.co.z) / 0.05)
            vv.co.z -= 0.05 * k
            vv.co.y -= 0.012 * k
    bmx.to_mesh(lb.data); bmx.free()
    pieces["beard_long"] = lb
