# ---------------------------------------------------------- wrap generators
# Clean parametric shells (hair, hats, hijab, chador) projected onto the head/torso
# by ray casting, so every edge is a smooth parametric curve instead of a jagged face cut.
from mathutils.bvhtree import BVHTree
from collections import Counter

_bm_mesh = body_src.data
_dom_b, _ = make_dom(body_src)
_vg_map = obj_gi(body_src)
_ALLOWED_SEGS = {"b_head", "b_neck", "b_chest", "b_belly", "b_hips", "b_thigh", "b_calf"}
_polys = []
for p in _bm_mesh.polygons:
    cnt = Counter(seg_of_bone(_dom_b(_bm_mesh.vertices[i])) for i in p.vertices)
    if cnt.most_common(1)[0][0] in _ALLOWED_SEGS:
        _polys.append(tuple(p.vertices))
_cos = [v.co.copy() for v in _bm_mesh.vertices]
BVH = BVHTree.FromPolygons(_cos, _polys)

def near_weights(p, allowed):
    loc, nrm, idx, d = BVH.find_nearest(p)
    acc = {}
    if idx is not None:
        for vi in _polys[idx]:
            for g in _bm_mesh.vertices[vi].groups:
                n = _vg_map.get(g.group)
                if n in allowed:
                    acc[n] = acc.get(n, 0.0) + g.weight
    tot = sum(acc.values())
    if tot <= 0:
        return {sorted(allowed)[0] if "head" not in allowed else "head": 1.0}
    return {k: v / tot for k, v in acc.items()}

HCEN = Vector((0, (HFRONT + HBACK) / 2 + 0.005, E.z + 0.005))
R0 = 0.105
FWD = -math.pi / 2   # alpha of the face direction (-Y)

def surf(alpha, s, off, prev_rh=None, mono=False, flare=0.0):
    """point on the wrap surface at column alpha, path length s from the crown."""
    q = math.pi / 2 * R0
    if s <= q:
        beta = s / R0
        d = Vector((math.sin(beta) * math.cos(alpha), math.sin(beta) * math.sin(alpha), math.cos(beta)))
        org = HCEN + d * 0.6
        z_nom = HCEN.z + R0 * math.cos(beta)
    else:
        z_nom = HCEN.z - (s - q)
        d = Vector((math.cos(alpha), math.sin(alpha), 0))
        org = Vector((HCEN.x, HCEN.y, z_nom)) + d * 0.8
    loc, nrm, idx, dist = BVH.ray_cast(org, -d, 2.0)
    if loc is None:
        loc = org - d * 0.7
        nrm = d
    outd = (nrm * 0.4 + d * 0.6).normalized()
    p = loc + outd * off
    if s > q:
        axis = Vector((HCEN.x, HCEN.y, p.z))
        rh = (p - axis).length
        if mono and prev_rh is not None:
            rh = max(rh, prev_rh + flare)
        p = axis + d * rh
        return p, rh, z_nom
    return p, None, z_nom

def s_of_z(z):
    q = math.pi / 2 * R0
    if z >= HCEN.z:
        return R0 * math.acos(max(-1, min(1, (z - HCEN.z) / R0)))
    return q + (HCEN.z - z)

def smoothstep(a, b, x):
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)

def zb_profile(front, side, back):
    def f(alpha):
        da = abs(math.atan2(math.sin(alpha - FWD), math.cos(alpha - FWD)))  # 0 front .. pi back
        deg = math.degrees(da)
        if deg < 80:
            return front + (side - front) * smoothstep(35, 80, deg)
        return side + (back - side) * smoothstep(95, 160, deg)
    return f

def build_mesh(name, verts, faces, weights, mat):
    m = bpy.data.meshes.new(name)
    m.from_pydata([tuple(v) for v in verts], [], faces)
    m.update()
    ob = bpy.data.objects.new(name, m)
    bpy.context.collection.objects.link(ob)
    for vi, w in enumerate(weights):
        for bn, ww in w.items():
            g = ob.vertex_groups.get(bn) or ob.vertex_groups.new(name=bn)
            g.add([vi], ww, "REPLACE")
    set_mat(ob, mat)
    # weld seam duplicates
    bm = bmesh.new(); bm.from_mesh(m)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0008)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(m); bm.free()
    uv = m.uv_layers.new(name="UVMap")
    for poly in m.polygons:
        for li in poly.loop_indices:
            co = m.vertices[m.loops[li].vertex_index].co
            uv.data[li].uv = ((math.atan2(co.y - HCEN.y, co.x) / math.tau) * 4.0, co.z * 3.0)
    return ob

def cap_gen(name, zb, off, mat="hair", ncol=28, nrow=11, bones=("head",), mono_z=None, flare=0.0, noise=0.0, wbones_fn=None):
    verts, faces, wts = [], [], []
    top, _, _ = surf(0, 0.0, off)
    verts.append(top); wts.append({"head": 1.0})
    cols = []
    for i in range(ncol):
        a = math.tau * i / ncol
        sb = s_of_z(zb(a))
        col = []
        prev = None
        for j in range(1, nrow + 1):
            sj = sb * (j / nrow) ** 0.9
            mono = mono_z is not None and (HCEN.z - (sj - math.pi / 2 * R0)) < mono_z
            p, rh, _ = surf(a, sj, off + (random.uniform(-noise, noise) if noise else 0.0), prev, mono, flare if mono else 0.0)
            if rh is not None:
                prev = rh
            col.append(len(verts))
            verts.append(p)
            wts.append(wbones_fn(p) if wbones_fn else near_weights(p, set(bones)))
        cols.append(col)
    for i in range(ncol):
        a, b = cols[i], cols[(i + 1) % ncol]
        faces.append((0, b[0], a[0]))
        for j in range(nrow - 1):
            faces.append((a[j], b[j], b[j + 1], a[j + 1]))
    return build_mesh(name, verts, faces, wts, mat)

def hood_gen(name, z_bottom, face_top, face_bot, half_w_deg, off, mat="cloth_scarf", n=34, nrow=26,
             mono_z=None, flare=0.0, flare_z=None, wfn=None):
    """rows from crown to z_bottom; each row leaves an elliptical face opening in front."""
    sb = s_of_z(z_bottom)
    verts, faces, wts = [], [], []
    rows = []
    zc = (face_top + face_bot) / 2
    hz = (face_top - face_bot) / 2
    prev = [None] * n
    for j in range(1, nrow + 1):
        sj = sb * (j / nrow) ** 1.15
        # nominal z of this row
        q = math.pi / 2 * R0
        z_nom = HCEN.z + R0 * math.cos(sj / R0) if sj <= q else HCEN.z - (sj - q)
        k = (z_nom - zc) / hz
        w = math.radians(half_w_deg) * math.sqrt(max(0.0, 1 - k * k))
        row = []
        for i in range(n):
            a = FWD + w + (math.tau - 2 * w) * i / (n - 1)
            mono = mono_z is not None and z_nom < mono_z
            fl = flare if (flare_z is not None and z_nom < flare_z) else 0.0
            p, rh, _ = surf(a, sj, off, prev[i], mono, fl)
            if rh is not None:
                prev[i] = rh
            row.append(len(verts))
            verts.append(p)
            wts.append(wfn(p))
        rows.append(row)
    # crown cap
    top, _, _ = surf(0, 0.0, off)
    ti = len(verts); verts.append(top); wts.append({"head": 1.0})
    for i in range(n - 1):
        faces.append((ti, rows[0][i + 1], rows[0][i]))
    for j in range(nrow - 1):
        for i in range(n - 1):
            faces.append((rows[j][i], rows[j][i + 1], rows[j + 1][i + 1], rows[j + 1][i]))
    return build_mesh(name, verts, faces, wts, mat)

def hair_w(p):
    if p.z > LIP.z:
        return {"head": 1.0}
    return near_weights(p, {"head", "neck_01", "spine_03"}) if p.z > SHOULDER_Z - 0.02 else {"spine_03": 0.7, "neck_01": 0.3}

# ---- hair styles
pieces["hair_buzz"] = cap_gen("hair_buzz", zb_profile(E.z + 0.052, E.z + 0.012, LIP.z + 0.005), 0.004)
pieces["hair_short"] = cap_gen("hair_short", zb_profile(E.z + 0.05, E.z + 0.008, LIP.z - 0.005), 0.012)
pieces["hair_medium"] = cap_gen("hair_medium", zb_profile(E.z + 0.04, E.z - 0.012, LIP.z - 0.03), 0.02, mono_z=LIP.z)
pieces["hair_curly"] = cap_gen("hair_curly", zb_profile(E.z + 0.045, E.z + 0.0, LIP.z - 0.01), 0.026, noise=0.007, ncol=32, nrow=12)
if GENDER == "female":
    pieces["hair_long"] = cap_gen("hair_long", zb_profile(E.z + 0.045, CHIN - 0.01, SHOULDER_Z - 0.13), 0.019,
                                  ncol=30, nrow=16, mono_z=LIP.z, flare=0.002, wbones_fn=hair_w)
    bun_base = cap_gen("hair_bun", zb_profile(E.z + 0.048, E.z + 0.004, LIP.z - 0.005), 0.012)
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=8, radius=0.05)
    for vv in bm.verts:
        vv.co.y *= 0.8
        vv.co += Vector((0, HBACK + 0.03, HTOP - 0.05))
    m = bpy.data.meshes.new("bun"); bm.to_mesh(m); bm.free()
    bun = bpy.data.objects.new("bun", m); bpy.context.collection.objects.link(bun)
    g = bun.vertex_groups.new(name="head"); g.add(list(range(len(m.vertices))), 1.0, "REPLACE")
    bun.data.uv_layers.new(name="UVMap")
    merge_into(bun_base, bun)
    pieces["hair_bun"] = bun_base

# ---- hats
cap = cap_gen("hat_cap", zb_profile(E.z + 0.058, E.z + 0.04, E.z + 0.012), 0.03, mat="cloth_hat", nrow=8)
brim_v, wb = [], []
hr = (HBACK - HFRONT) / 2
for i in range(11):
    a = math.radians(205 + i * 130 / 10)
    brim_v.append(Vector((math.cos(a) * (HW + 0.03), HCEN.y + math.sin(a) * (hr + 0.03), E.z + 0.06)))
for i in range(11):
    a = math.radians(205 + i * 130 / 10)
    brim_v.append(Vector((math.cos(a) * (HW + 0.02) * 0.92, HCEN.y + math.sin(a) * (hr + 0.10), E.z + 0.045)))
bf = [(i, i + 1, 11 + i + 1, 11 + i) for i in range(10)]
brim = build_mesh("brim", brim_v, bf, [{"head": 1.0}] * len(brim_v), "cloth_hat")
merge_into(cap, brim)
pieces["hat_cap"] = cap
pieces["hat_beanie"] = cap_gen("hat_beanie", zb_profile(E.z + 0.05, E.z + 0.0, LIP.z + 0.01), 0.032, mat="cloth_hat", nrow=9)
v, f = tube(0, HCEN.y, HTOP + 0.05, E.z + 0.05, HW * 0.86, hr * 0.86, HW + 0.02, hr + 0.02, 0, math.tau, 3, 16, closed=True)
top_c = len(v); v.append((0, HCEN.y, HTOP + 0.045)); f += [(i, (i + 1) % 16, top_c) for i in range(16)]
nb = len(v)
for i in range(16):
    a = i * math.tau / 16
    v.append((math.cos(a) * (HW + 0.08), HCEN.y + math.sin(a) * (hr + 0.08), E.z + 0.045))
ring0 = 3 * 16
f += [(ring0 + i, ring0 + (i + 1) % 16, nb + (i + 1) % 16, nb + i) for i in range(16)]
pieces["hat_fedora"] = build_mesh("hat_fedora", [Vector(x) for x in v], f, [{"head": 1.0}] * len(v), "cloth_hat")

# ---- hijab (female)
if GENDER == "female":
    def scarf_w(p):
        if p.z > CHIN + 0.01:
            return near_weights(p, {"head"})
        if p.z > SHOULDER_Z - 0.02:
            return near_weights(p, {"head", "neck_01", "spine_03"})
        return near_weights(p, {"spine_03", "spine_02"})
    pieces["head_rousari"] = hood_gen("head_rousari", SHOULDER_Z - 0.09, E.z + 0.062, CHIN - 0.004, 66, 0.024, mono_z=CHIN - 0.005, wfn=scarf_w)
    pieces["head_maghnae"] = hood_gen("head_maghnae", SHOULDER_Z - 0.17, E.z + 0.042, CHIN + 0.012, 58, 0.02, mono_z=CHIN, wfn=scarf_w)
    def chador_w(p):
        if p.z > SHOULDER_Z - 0.02:
            return scarf_w(p)
        if p.z > 1.15: return {"spine_03": 1.0}
        if p.z > 0.92: return {"spine_02": 0.5, "spine_01": 0.5}
        side = "thigh_l" if p.x > 0 else "thigh_r"
        t = min(1.0, max(0.0, (0.92 - p.z) / 0.8))
        return {"pelvis": 1.0 - 0.3 * t, side: 0.3 * t}
    pieces["head_chador"] = hood_gen("head_chador", 0.11 + minz, E.z + 0.05, CHIN + 0.004, 60, 0.026, n=36, nrow=40,
                                     mono_z=CHIN, flare=0.0065, flare_z=SHOULDER_Z - 0.12, wfn=chador_w)
