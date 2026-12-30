# Build one Tehran Bimarz character (male or female) with MPFB2 (CC0 output),
# modular clothing shells, and keyframed animations; export GLB for Godot.
# Usage: blender -b --python build_char.py -- male|female
import bpy, bmesh, addon_utils, math, random, sys, os, json
from mathutils import Vector, Matrix, Quaternion, Euler

GENDER = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "male"
import os as _os
HERE = _os.path.dirname(_os.path.abspath(__file__))
OUT = _os.environ.get("TB_CHARS_OUT", _os.path.join(HERE, "out"))
_os.makedirs(OUT, exist_ok=True)
os.makedirs(OUT, exist_ok=True)
random.seed(7 if GENDER == "male" else 11)

addon_utils.enable("bl_ext.user_default.mpfb", default_set=True)
from bl_ext.user_default.mpfb.services.humanservice import HumanService
from bl_ext.user_default.mpfb.entities.objectproperties import HumanObjectProperties
from bl_ext.user_default.mpfb.services.targetservice import TargetService

for o in list(bpy.data.objects):
    bpy.data.objects.remove(o, do_unlink=True)

h = HumanService.create_human()
macros = {"gender": 1.0 if GENDER == "male" else 0.0, "age": 0.5,
          "muscle": 0.55 if GENDER == "male" else 0.5, "weight": 0.55,
          "height": 0.5 if GENDER == "male" else 0.52, "proportions": 0.6,
          "caucasian": 0.86, "asian": 0.06, "african": 0.08}
if GENDER == "female":
    macros["cupsize"] = 0.5
    macros["firmness"] = 0.5
for k, v in macros.items():
    HumanObjectProperties.set_value(k, v, entity_reference=h)
TargetService.reapply_macro_details(h)
rig = HumanService.add_builtin_rig(h, "game_engine")
rig.name = "Armature"

# bake shape keys
bpy.context.view_layer.objects.active = h
for o in bpy.context.selected_objects:
    o.select_set(False)
h.select_set(True)
with bpy.context.temp_override(object=h, active_object=h, selected_objects=[h]):
    bpy.ops.object.shape_key_remove(all=True, apply_mix=True)
for m in list(h.modifiers):
    h.modifiers.remove(m)

BONES = [b.name for b in rig.data.bones]
DEFORM = set(b.name for b in rig.data.bones if b.use_deform)
gi = {g.index: g.name for g in h.vertex_groups}
me = h.data
minz = min(v.co.z for v in me.vertices if any(gi[g.group] == "body" for g in v.groups))
print("MINZ", minz)

def vgroups(v):
    return {gi[g.group]: g.weight for g in v.groups}

def dominant(v):
    best, bw = None, 0.0
    for g in v.groups:
        n = gi[g.group]
        if n in DEFORM and g.weight > bw:
            best, bw = n, g.weight
    return best

# landmarks
def centroid(group):
    pts = [v.co.copy() for v in me.vertices if group in vgroups(v)]
    return sum(pts, Vector()) / len(pts), pts
EL, _ = centroid("helper-l-eye")
ER, _ = centroid("helper-r-eye")
E = (EL + ER) / 2
LIP, _ = centroid("lips")
headv = [v.co.copy() for v in me.vertices if "body" in vgroups(v) and dominant(v) == "head"]
HTOP = max(p.z for p in headv)
HBACK = max(p.y for p in headv)
HFRONT = min(p.y for p in headv)
HW = max(abs(p.x) for p in headv)
CHIN = min(p.z for p in headv if p.y < E.y + 0.03 and abs(p.x) < 0.03)
HC = Vector((0, (HFRONT + HBACK) / 2, E.z + 0.01))
print("LANDMARKS E", E, "LIP", LIP, "HTOP", HTOP, "HBACK", HBACK, "HFRONT", HFRONT, "HW", HW, "CHIN", CHIN)

def bone_head(n):
    return rig.data.bones[n].head_local.copy()
SHOULDER_Z = bone_head("upperarm_l").z
NECK_Z = bone_head("neck_01").z

# ------------------------------------------------------------------ helpers
def new_obj_from(src, name, keep_vert):
    """Copy src, delete vertices for which keep_vert(v) is False."""
    ob = src.copy()
    ob.data = src.data.copy()
    ob.name = name
    ob.data.name = name
    bpy.context.collection.objects.link(ob)
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bm.verts.ensure_lookup_table()
    dels = [bm.verts[i] for i in range(len(bm.verts)) if not keep_vert(ob.data.vertices[i])]
    bmesh.ops.delete(bm, geom=dels, context="VERTS")
    bm.to_mesh(ob.data)
    bm.free()
    return ob

def face_filter(ob, keep_face):
    """keep_face(face_vertex_list(MeshVertex), face_center) -> bool; drop other faces + loose verts."""
    mesh = ob.data
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bm.faces.ensure_lookup_table()
    dels = []
    for f in bm.faces:
        vs = [mesh.vertices[v.index] for v in f.verts]
        if not keep_face(vs, f.calc_center_median()):
            dels.append(f)
    bmesh.ops.delete(bm, geom=dels, context="FACES_ONLY")
    loose = [v for v in bm.verts if not v.link_faces]
    bmesh.ops.delete(bm, geom=loose, context="VERTS")
    bm.to_mesh(mesh)
    bm.free()

def smooth_boundary(ob, iters=8, fac=0.6):
    bm = bmesh.new(); bm.from_mesh(ob.data)
    for _ in range(iters):
        bverts = [v for v in bm.verts if v.is_boundary]
        newp = {}
        for v in bverts:
            nb = [e.other_vert(v) for e in v.link_edges if e.is_boundary]
            if len(nb) == 2:
                avg = (nb[0].co + nb[1].co) / 2
                newp[v] = v.co.lerp(avg, fac)
        for v, p in newp.items():
            v.co = p
    bm.to_mesh(ob.data); bm.free()

def inflate(ob, d, noise=0.0, flatten_floor=None):
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bm.normal_update()
    for v in bm.verts:
        off = d + (random.uniform(-noise, noise) if noise else 0.0)
        v.co += v.normal * off
        if flatten_floor is not None and v.co.z < flatten_floor:
            v.co.z = flatten_floor - 0.012
    bm.to_mesh(ob.data)
    bm.free()

def decimate(ob, target_tris):
    tris = sum(len(p.vertices) - 2 for p in ob.data.polygons)
    if tris <= target_tris:
        return
    m = ob.modifiers.new("dec", "DECIMATE")
    m.ratio = max(0.02, target_tris / tris)
    m.use_symmetry = True
    m.symmetry_axis = "X"
    with bpy.context.temp_override(object=ob, active_object=ob):
        bpy.ops.object.modifier_apply(modifier=m.name)

def tri_count(ob):
    return sum(len(p.vertices) - 2 for p in ob.data.polygons)

def set_mat(ob, mname):
    mat = bpy.data.materials.get(mname) or bpy.data.materials.new(mname)
    ob.data.materials.clear()
    ob.data.materials.append(mat)

def clean_groups(ob):
    for g in list(ob.vertex_groups):
        if g.name not in DEFORM:
            ob.vertex_groups.remove(g)

def merge_into(dst, src):
    with bpy.context.temp_override(active_object=dst, selected_editable_objects=[dst, src], selected_objects=[dst, src]):
        bpy.ops.object.join()

def doms_of(vs):
    return set(dominant(v) for v in vs)

# --------------------------------------------------------- base extractions
body_src = new_obj_from(h, "src_body", lambda v: "body" in vgroups(v))
tights_src = new_obj_from(h, "src_tights", lambda v: "helper-tights" in vgroups(v))
skirt_src = new_obj_from(h, "src_skirt", lambda v: "helper-skirt" in vgroups(v))
eyes = new_obj_from(h, "eyes", lambda v: "helper-l-eye" in vgroups(v) or "helper-r-eye" in vgroups(v))
bpy.data.objects.remove(h, do_unlink=True)
gi_cache = {}
# vertex group lookups now per object: rebuild gi per object when needed
def obj_gi(ob):
    return {g.index: g.name for g in ob.vertex_groups}

# rebind helpers to per-object vertex group indices
def make_dom(ob):
    m = obj_gi(ob)
    def dom(v):
        best, bw = None, 0.0
        for g in v.groups:
            n = m.get(g.group)
            if n in DEFORM and g.weight > bw:
                best, bw = n, g.weight
        return best
    def has(v, name):
        return any(m.get(g.group) == name for g in v.groups)
    return dom, has

SEG = {
    "b_head": {"head"}, "b_neck": {"neck_01"},
    "b_chest": {"spine_02", "spine_03", "clavicle_l", "clavicle_r"}, "b_belly": {"spine_01"},
    "b_hips": {"pelvis", "Root"}, "b_uarm": {"upperarm_l", "upperarm_r"}, "b_farm": {"lowerarm_l", "lowerarm_r"},
    "b_hand": set(n for n in BONES if any(n.startswith(p) for p in ("hand_", "index", "middle", "ring", "pinky", "thumb"))),
    "b_thigh": {"thigh_l", "thigh_r"}, "b_calf": {"calf_l", "calf_r"}, "b_foot": {"foot_l", "foot_r", "ball_l", "ball_r"},
}
def seg_of_bone(b):
    for s, bs in SEG.items():
        if b in bs:
            return s
    return "b_hips"

def shell(src, name, bones, d, tris, grow=True, extra=None, noise=0.0, floor=None, smooth=0, off_fn=None, hem=0.0, cut=None):
    ob = src.copy(); ob.data = src.data.copy(); ob.name = name; ob.data.name = name
    bpy.context.collection.objects.link(ob)
    dom, has = make_dom(ob)
    def kf(vs, c):
        ds = [dom(v) for v in vs]
        ok = any(x in bones for x in ds) if grow else all(x in bones for x in ds)
        if ok and extra is not None:
            ok = extra(vs, c)
        if ok and cut is not None and cut(c):
            ok = False
        return ok
    face_filter(ob, kf)
    smooth_boundary(ob)
    if d:
        inflate(ob, d, noise, floor)
    if smooth or off_fn or hem:
        bm = bmesh.new(); bm.from_mesh(ob.data)
        for _ in range(smooth):
            bmesh.ops.smooth_vert(bm, verts=[v for v in bm.verts if not v.is_boundary], factor=0.5,
                                  use_axis_x=True, use_axis_y=True, use_axis_z=True)
        bm.normal_update()
        for v in bm.verts:
            push = (0.0035 * min(smooth, 4) / 4.0) + (off_fn(v.co) if off_fn else 0.0) + (hem if v.is_boundary else 0.0)
            v.co += v.normal * push
        bm.to_mesh(ob.data); bm.free()
    decimate(ob, tris)
    return ob

TORSO = SEG["b_chest"] | SEG["b_belly"]
UARM = SEG["b_uarm"]; FARM = SEG["b_farm"]
LEGS = SEG["b_hips"] | SEG["b_thigh"] | SEG["b_calf"]
pieces = {}   # name -> (obj, material, hides)

# --- body (decimated, split into segments)
body = body_src.copy(); body.data = body_src.data.copy(); body.name = "body"; bpy.context.collection.objects.link(body)
dg = body.vertex_groups.new(name="decim")
_dd, _hh = make_dom(body)
for v in body.data.vertices:
    b_ = _dd(v)
    w_ = 1.0
    dg.add([v.index], w_, "REPLACE")
m_ = body.modifiers.new("dec", "DECIMATE")
m_.ratio = 0.32
m_.use_symmetry = True
m_.vertex_group = "decim"
m_.vertex_group_factor = 1.0
with bpy.context.temp_override(object=body, active_object=body):
    bpy.ops.object.modifier_apply(modifier=m_.name)
def smooth01(x):
    x = max(0.0, min(1.0, x)); return x * x * (3 - 2 * x)
# vertex colours: lips + nails tint, brows / lash line painted, everything else white
dom, has = make_dom(body)
mesh = body.data
col = mesh.color_attributes.new("Col", "BYTE_COLOR", "POINT")
for v in mesh.vertices:
    c = (1, 1, 1, 1)
    p_ = v.co
    br = 0.0
    for EE in (EL, ER):
        dx = (p_.x - EE.x) * (1 if EE.x > 0 else -1)   # + toward the temple
        if -0.03 < dx < 0.032 and p_.y < E.y + 0.02:
            zc_ = E.z + 0.029 + 0.005 * (1 - (dx / 0.031) ** 2) - (0.004 if dx > 0.018 else 0)
            th = 0.0065 * (1.15 - 0.5 * max(0, dx) / 0.032)
            br = max(br, 1 - smooth01(abs(p_.z - zc_) / th))
    lid = 0.0
    for EE in (EL, ER):
        dd = (Vector((p_.x, 0, p_.z)) - Vector((EE.x, 0, EE.z))).length
        if dd < 0.03 and p_.y < E.y + 0.015:
            lid = max(lid, 1 - smooth01(abs(dd - 0.017) / 0.006))
    k_ = 1.0
    c = (k_ * 1.0, k_ * 0.97, k_ * 0.95, 1)
    if has(v, "lips"):
        c = (0.93, 0.76, 0.72, 1) if GENDER == "male" else (0.86, 0.60, 0.58, 1)
    elif has(v, "fingernails") or has(v, "toenails"):
        c = (1.0, 0.9, 0.88, 1)
    col.data[v.index].color = c
# (smooth01 defined above)
# split into segments by face dominant bone
for s in SEG:
    ob = body.copy(); ob.data = body.data.copy(); ob.name = s; ob.data.name = s
    bpy.context.collection.objects.link(ob)
    d2, _h = make_dom(ob)
    def kf(vs, c, s=s, d2=d2):
        from collections import Counter
        cnt = Counter(seg_of_bone(d2(v)) for v in vs)
        return cnt.most_common(1)[0][0] == s
    face_filter(ob, kf)
    set_mat(ob, "skin")
    if s == "b_hand": decimate(ob, 700)
    if s == "b_foot": decimate(ob, 220)
    pieces[s] = ob
bpy.data.objects.remove(body, do_unlink=True)

# eyes vertex colours
mesh = eyes.data
col = mesh.color_attributes.new("Col", "BYTE_COLOR", "POINT")
for v in mesh.vertices:
    cen = EL if v.co.x > 0 else ER
    n = (v.co - cen).normalized()
    f = -n.y
    c = (0.86, 0.83, 0.79, 1)
    if f > 0.94: c = (0.02, 0.015, 0.015, 1)
    elif f > 0.80: c = (0.22, 0.13, 0.07, 1)
    col.data[v.index].color = c
set_mat(eyes, "eyes")
pieces["eyes"] = eyes

# ------------------------------------------------------------ face regions
def is_face(p):
    return p.y < E.y + 0.03 and p.z < E.z + 0.045 and p.z > CHIN - 0.012 and abs(p.x) < HW - 0.012
def is_scalp(p, hairline=0.045):
    if p.z > E.z + hairline: return True
    if p.y > E.y + 0.065 and p.z > LIP.z - 0.02: return True     # back of head / nape
    if p.y > E.y + 0.035 and p.z > E.z - 0.015 and abs(p.x) > HW * 0.55: return True  # sides above ears
    return False
HEADB = {"head"}
dom_b, has_b = make_dom(body_src)

def head_shell(name, keep, d, tris, noise=0.0, bones=HEADB, src=body_src):
    ob = src.copy(); ob.data = src.data.copy(); ob.name = name; ob.data.name = name
    bpy.context.collection.objects.link(ob)
    dm, hs = make_dom(ob)
    def kf(vs, c):
        if not all(dm(v) in bones for v in vs): return False
        return keep(vs, c)
    face_filter(ob, kf)
    smooth_boundary(ob, 10)
    inflate(ob, d, noise)
    decimate(ob, tris)
    return ob

def no_ears(vs, ob_has):
    return not any(ob_has(v, "ears") for v in vs)

_, has_src = make_dom(body_src)
def hair_keep(hl):
    return lambda vs, c: is_scalp(c, hl) and not any(has_src(v, "ears") for v in vs)

# procedural long hair sheet / bun (weighted to head -> neck -> spine_03)
def weighted_mesh(name, verts, faces, weight_fn, mat):
    m = bpy.data.meshes.new(name)
    m.from_pydata(verts, [], faces)
    m.update()
    ob = bpy.data.objects.new(name, m)
    bpy.context.collection.objects.link(ob)
    for vi, co in enumerate(verts):
        for bn, w in weight_fn(Vector(co)).items():
            g = ob.vertex_groups.get(bn) or ob.vertex_groups.new(name=bn)
            g.add([vi], w, "REPLACE")
    set_mat(ob, mat)
    return ob

def head_weights(p):
    return {"head": 1.0}

def drape_weights(p):
    if p.z > NECK_Z + 0.08: return {"head": 1.0}
    if p.z > NECK_Z: t = (p.z - NECK_Z) / 0.08; return {"head": t, "neck_01": 1 - t}
    if p.z > SHOULDER_Z - 0.02: return {"neck_01": 0.5, "spine_03": 0.5}
    return {"spine_03": 1.0}

def tube(cx, cy, z_top, z_bot, rx_top, ry_top, rx_bot, ry_bot, a0, a1, rings, segs, closed=False, wobble=0.0):
    verts, faces = [], []
    n = segs if closed else segs + 1
    for r in range(rings + 1):
        t = r / rings
        z = z_top + (z_bot - z_top) * t
        rx = rx_top + (rx_bot - rx_top) * t
        ry = ry_top + (ry_bot - ry_top) * t
        for s in range(n):
            a = a0 + (a1 - a0) * s / segs
            w = 1.0 + wobble * math.sin(a * 7 + r * 1.3)
            verts.append((cx + math.cos(a) * rx * w, cy + math.sin(a) * ry * w, z))
    for r in range(rings):
        for s in range(segs):
            a = r * n + s
            b = r * n + (s + 1) % n
            c = (r + 1) * n + (s + 1) % n
            d = (r + 1) * n + s
            faces.append((a, b, c, d))
    return verts, faces

hy = (HFRONT + HBACK) / 2 + 0.012
# (hair/hats/hijab are generated by the wrap generators below)

# beards (male)
if GENDER == "male":
    def beard_keep(vs, c):
        if any(has_src(v, "lips") for v in vs): return False
        if c.z > LIP.z + 0.02: return False
        if c.z < CHIN - 0.045: return False
        if c.y > E.y + 0.07: return False
        if c.z > E.z - 0.035 and c.y < E.y + 0.02 and abs(c.x) < HW - 0.02: return False  # cheeks high
        if c.z > LIP.z - 0.005 and abs(c.x) < 0.035 and c.y > HFRONT + 0.02: return False
        if c.z < CHIN - 0.005 and c.y > E.y + 0.06: return False
        return True
    def stache_keep(vs, c):
        return LIP.z + 0.004 < c.z < LIP.z + 0.024 and abs(c.x) < 0.033 and c.y < E.y and not any(has_src(v, "lips") for v in vs)
    def goatee_keep(vs, c):
        return (CHIN - 0.03 < c.z < LIP.z - 0.006 and abs(c.x) < 0.03 and c.y < E.y + 0.03 and not any(has_src(v, "lips") for v in vs)) or stache_keep(vs, c)
    pieces["beard_full"] = head_shell("beard_full", lambda vs, c: beard_keep(vs, c) or stache_keep(vs, c), 0.011, 500, noise=0.003, bones={"head", "neck_01"})
    pieces["beard_stubble"] = head_shell("beard_stubble", lambda vs, c: beard_keep(vs, c) or stache_keep(vs, c), 0.0018, 450, bones={"head", "neck_01"})
    pieces["beard_mustache"] = head_shell("beard_mustache", stache_keep, 0.006, 150)
    pieces["beard_goatee"] = head_shell("beard_goatee", goatee_keep, 0.008, 300, noise=0.002)
    for n in ("beard_full", "beard_stubble", "beard_mustache", "beard_goatee"):
        set_mat(pieces[n], "hair")

# ---------------------------------------------------------------- clothes
NECKB = bone_head("neck_01"); SP3 = bone_head("spine_03"); PELV = bone_head("pelvis")
KNEE_Z = bone_head("calf_l").z; WAIST_Z = bone_head("spine_01").z + 0.02
def sm(a, b, x):
    t = max(0.0, min(1.0, (x - a) / (b - a))); return t * t * (3 - 2 * t)
def sleeve(k):
    return lambda co: k * sm(0.19, 0.3, abs(co.x))
def leg_loose(k, k_thigh=0.0):
    return lambda co: (k * sm(KNEE_Z + 0.15, KNEE_Z - 0.3, co.z) + k_thigh * sm(PELV.z, KNEE_Z + 0.1, co.z)) if co.z < PELV.z else 0.0
def v_open(w0, w1, z0, z1):
    return lambda c: c.y < PELV.y - 0.02 and abs(c.x) < (w0 + (w1 - w0) * sm(z0, z1, c.z)) and c.z > PELV.z - 0.2
FRONT_OPEN = v_open(0.022, 0.03, 1.0, 1.3)
BLAZER_OPEN = v_open(0.02, 0.075, SP3.z - 0.15, SP3.z + 0.1)

def tsrc(name, bones, d, tris, src=None, **kw):
    return shell(src or tights_src, name, bones, d, tris, **kw)

pieces["top_tshirt"] = tsrc("top_tshirt", TORSO | UARM, 0.007, 1300, smooth=6, off_fn=sleeve(0.006), hem=0.005)
pieces["top_shirt"] = tsrc("top_shirt", TORSO | UARM | FARM, 0.007, 1500, smooth=5, off_fn=sleeve(0.008), hem=0.004)
pieces["top_sweater"] = tsrc("top_sweater", TORSO | UARM | FARM, 0.010, 1500, smooth=6, off_fn=sleeve(0.008), hem=0.006)
# hoodie = sweater + hood bunched at the back of the neck
v, f = tube(0, bone_head("neck_01").y + 0.035, NECK_Z + 0.09, NECK_Z - 0.05, 0.085, 0.07, 0.13, 0.09,
            math.radians(-20), math.radians(200), 4, 12, wobble=0.05)
hood = weighted_mesh("hood", v, f, drape_weights, "cloth")
hoodie = tsrc("top_hoodie", TORSO | UARM | FARM, 0.013, 1500, smooth=7, off_fn=sleeve(0.01), hem=0.007)
merge_into(hoodie, hood)
pieces["top_hoodie"] = hoodie
pieces["jacket_jacket"] = tsrc("jacket_jacket", TORSO | UARM | FARM, 0.02, 1600, smooth=6, off_fn=sleeve(0.012), hem=0.006, cut=FRONT_OPEN)
pieces["jacket_puffer"] = tsrc("jacket_puffer", TORSO | UARM | FARM | {"pelvis"}, 0.030, 1600, smooth=8, hem=0.004,
                               extra=lambda vs, c: c.z > bone_head("pelvis").z - 0.06)
pieces["bottom_pants"] = tsrc("bottom_pants", LEGS, 0.012, 1300, smooth=5, off_fn=leg_loose(0.022, 0.008), hem=0.003, extra=lambda vs, c: c.z < bone_head("spine_01").z + 0.02)
pieces["bottom_jeans"] = tsrc("bottom_jeans", LEGS, 0.007, 1300, smooth=3, off_fn=leg_loose(0.012), hem=0.003, extra=lambda vs, c: c.z < bone_head("spine_01").z + 0.02)
if True:
    man = tsrc("jacket_manteau", TORSO | UARM | FARM, 0.018, 1500, smooth=6, off_fn=sleeve(0.01), hem=0.004)
    sk = skirt_src.copy(); sk.data = skirt_src.data.copy(); sk.name = "mskirt"; bpy.context.collection.objects.link(sk)
    face_filter(sk, lambda vs, c: c.z > KNEE_Z - 0.06)
    smooth_boundary(sk, 8)
    inflate(sk, 0.022)
    decimate(sk, 600)
    merge_into(man, sk)
    pieces["jacket_manteau"] = man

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

SHOULDER_BONES = {"neck_01", "spine_03", "spine_02", "clavicle_l", "clavicle_r", "upperarm_l", "upperarm_r"}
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

def surf(alpha, s, off, prev_rh=None, mono=False, flare=0.0, max_in=None):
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
        elif max_in is not None and prev_rh is not None:
            rh = max(rh, prev_rh - max_in)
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

def cap_gen(name, zb, off, mat="hair", ncol=28, nrow=11, bones=("head",), mono_z=None, flare=0.0, noise=0.0, wbones_fn=None, off_fn=None):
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
            ex = (noise * (math.sin(a * 9 + j * 2.1) * math.cos(a * 5 - j * 1.3)) if noise else 0.0)
            if off_fn: ex += off_fn(a, j / nrow)
            p, rh, _ = surf(a, sj, off + ex, prev, mono, flare if mono else 0.0)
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

def hood_gen(name, z_bottom, face_top, face_bot, half_w_deg, off, mat="cloth_scarf", n=30, nrow=21,
             mono_z=None, flare=0.0, flare_z=None, wfn=None, off_low=None, trim=None, max_in=None):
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
        w = math.radians(half_w_deg) * max(0.0, 1 - abs(k) ** 3) ** (1 / 3)
        if w < math.radians(5): w = 0.0
        row = []
        closed = w == 0.0
        for i in range(n):
            if closed and i == n - 1:
                row.append(row[0])
                continue
            a = FWD + w + (math.tau - 2 * w) * i / (n - 1)
            mono = mono_z is not None and z_nom < mono_z
            fl = flare if (flare_z is not None and z_nom < flare_z) else 0.0
            o_ = off if (off_low is None or z_nom > CHIN - 0.02) else off + (off_low - off) * min(1.0, (CHIN - 0.02 - z_nom) / 0.06)
            p, rh, _ = surf(a, sj, o_, prev[i], mono, fl, max_in if z_nom < CHIN else None)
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
            q = (rows[j][i], rows[j][i + 1], rows[j + 1][i + 1], rows[j + 1][i])
            if trim is not None:
                c = sum((verts[x] for x in q), Vector()) / 4
                if c.z < trim(math.atan2(c.y - HCEN.y, c.x)):
                    continue
            faces.append(q)
    ob = build_mesh(name, verts, faces, wts, mat)
    if trim is not None:
        bm = bmesh.new(); bm.from_mesh(ob.data)
        loose = [v for v in bm.verts if not v.link_faces]
        bmesh.ops.delete(bm, geom=loose, context="VERTS")
        bm.to_mesh(ob.data); bm.free()
        smooth_boundary(ob, 12)
    return ob

def hair_w(p):
    if p.z > LIP.z:
        return {"head": 1.0}
    return near_weights(p, {"head", "neck_01", "spine_03"}) if p.z > SHOULDER_Z - 0.02 else {"spine_03": 0.7, "neck_01": 0.3}

# ---- eyebrows: projected tapered strips
bv, bf_, bw_ = [], [], []
for side in (1, -1):
    EE = EL if side > 0 else ER
    N_ = 9
    base = len(bv)
    for i in range(N_):
        t = i / (N_ - 1)
        dx = -0.022 + 0.052 * t
        x = EE.x + side * dx
        zc = E.z + 0.026 + 0.007 * math.sin(math.pi * min(1, t * 1.25)) - 0.004 * t
        th = 0.0058 * (1.0 - 0.55 * t) + 0.0012
        for zz in (zc + th / 2, zc - th / 2):
            loc, nrm, idx, dd = BVH.ray_cast(Vector((x, E.y - 0.4, zz)), Vector((0, 1, 0)), 1.0)
            if loc is None:
                loc = Vector((x, E.y - 0.02, zz)); nrm = Vector((0, -1, 0))
            bv.append(loc + nrm * 0.0016)
            bw_.append({"head": 1.0})
    for i in range(N_ - 1):
        a = base + i * 2
        q = (a, a + 2, a + 3, a + 1) if side > 0 else (a, a + 1, a + 3, a + 2)
        bf_.append(q)
pieces["brows"] = build_mesh("brows", bv, bf_, bw_, "hair")

# ---- hair styles (same set for both bodies; the game offers all of them to everyone)
def front_of(a):
    return max(0.0, math.cos(a - FWD))           # 1 at the face, 0 at the sides/back
def top_of(t):
    return max(0.0, 1 - t * 1.6)                 # 1 at the crown

def tail_mesh(name, top, bottom, r_top, r_bot, segs=8, rings=8, wobble=0.0, braid=False):
    """hanging tube (ponytail/braid) from top point to bottom point, weighted head->neck->spine."""
    v, f, w = [], [], []
    axis = (bottom - top)
    for r in range(rings + 1):
        t = r / rings
        c = top + axis * t + Vector((0, 0.035 * math.sin(t * math.pi), 0))
        rad = r_top + (r_bot - r_top) * t
        if braid:
            rad *= 0.8 + 0.25 * abs(math.sin(t * rings * 1.6))
        for sgi in range(segs):
            a = sgi * math.tau / segs
            v.append(c + Vector((math.cos(a) * rad, math.sin(a) * rad * 0.8, 0)))
            w.append(hair_w(c) if c.z < LIP.z else {"head": 1.0})
    for r in range(rings):
        for sgi in range(segs):
            a0 = r * segs + sgi; b0 = r * segs + (sgi + 1) % segs
            f.append((a0, b0, b0 + segs, a0 + segs))
    tip = len(v); v.append(bottom + Vector((0, 0.03, -0.02))); w.append(w[-1])
    f += [((rings) * segs + sgi, (rings) * segs + (sgi + 1) % segs, tip) for sgi in range(segs)]
    return build_mesh(name, v, f, w, "hair")

BACKTOP = Vector((0, HBACK + 0.01, HTOP - 0.06))
H = {}
H["buzz"] = cap_gen("hair_buzz", zb_profile(E.z + 0.052, E.z + 0.012, LIP.z + 0.005), 0.006)
H["short"] = cap_gen("hair_short", zb_profile(E.z + 0.05, E.z + 0.008, LIP.z - 0.005), 0.014, off_fn=lambda a, t: 0.012 * top_of(t) + 0.005 * front_of(a) * max(0, 1 - t * 2))
H["fade"] = cap_gen("hair_fade", zb_profile(E.z + 0.05, E.z + 0.01, LIP.z + 0.0), 0.005,
                    off_fn=lambda a, t: 0.026 * max(0, 1 - t * 1.9) + 0.012 * front_of(a) * max(0, 1 - t * 2.2))
H["quiff"] = cap_gen("hair_quiff", zb_profile(E.z + 0.05, E.z + 0.01, LIP.z), 0.008,
                     off_fn=lambda a, t: 0.05 * front_of(a) ** 2 * max(0, 1 - abs(t - 0.5) * 2.2) + 0.016 * top_of(t))
H["slick"] = cap_gen("hair_slick", zb_profile(E.z + 0.056, E.z + 0.008, LIP.z - 0.02), 0.014,
                     off_fn=lambda a, t: 0.012 * top_of(t) + 0.008 * (1 - front_of(a)) * t)
H["spiky"] = cap_gen("hair_spiky", zb_profile(E.z + 0.05, E.z + 0.01, LIP.z), 0.012, ncol=36, nrow=12,
                     off_fn=lambda a, t: 0.022 * top_of(t) * max(0, math.sin(a * 11) * math.sin(t * 40)))
H["medium"] = cap_gen("hair_medium", zb_profile(E.z + 0.04, E.z - 0.012, LIP.z - 0.03), 0.022, mono_z=LIP.z, off_fn=lambda a, t: 0.012 * top_of(t))
H["curly"] = cap_gen("hair_curly", zb_profile(E.z + 0.045, E.z + 0.0, LIP.z - 0.01), 0.026, noise=0.008, ncol=32, nrow=12)
H["afro"] = cap_gen("hair_afro", zb_profile(E.z + 0.045, E.z - 0.01, LIP.z - 0.02), 0.05, noise=0.012, ncol=32, nrow=12,
                    off_fn=lambda a, t: 0.015 * top_of(t))
H["mullet"] = cap_gen("hair_mullet", zb_profile(E.z + 0.048, E.z + 0.004, NECK_Z - 0.02), 0.013, mono_z=LIP.z, wbones_fn=hair_w)
H["bob"] = cap_gen("hair_bob", zb_profile(E.z + 0.04, CHIN + 0.005, CHIN - 0.01), 0.02, ncol=30, nrow=13, mono_z=LIP.z + 0.01, flare=0.001)
H["long"] = cap_gen("hair_long", zb_profile(E.z + 0.045, CHIN - 0.01, SHOULDER_Z - 0.13), 0.019,
                    ncol=30, nrow=16, mono_z=LIP.z, flare=0.002, wbones_fn=hair_w)
H["longcurly"] = cap_gen("hair_longcurly", zb_profile(E.z + 0.045, CHIN - 0.03, SHOULDER_Z - 0.16), 0.026,
                         ncol=32, nrow=16, mono_z=LIP.z, flare=0.003, noise=0.01, wbones_fn=hair_w)
tight = lambda nm: cap_gen(nm, zb_profile(E.z + 0.048, E.z + 0.004, LIP.z - 0.005), 0.009)
pt = tight("hair_ponytail")
merge_into(pt, tail_mesh("ptail", BACKTOP + Vector((0, 0.02, -0.01)), Vector((0, HBACK + 0.06, SHOULDER_Z - 0.06)), 0.03, 0.012, wobble=0.0))
H["ponytail"] = pt
bd = tight("hair_braid")
merge_into(bd, tail_mesh("braid", Vector((0, HBACK + 0.005, LIP.z)), Vector((0, HBACK + 0.05, SHOULDER_Z - 0.2)), 0.026, 0.014, rings=12, braid=True))
H["braid"] = bd
bun_base = tight("hair_bun")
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
H["bun"] = bun_base
for k_, ob_ in H.items():
    pieces["hair_" + k_] = ob_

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
        if p.z > SHOULDER_Z + 0.04:
            return near_weights(p, {"head", "neck_01", "spine_03"})
        return near_weights(p, SHOULDER_BONES)
    def hem_curve(front, side, back):
        def f(a):
            da = abs(math.atan2(math.sin(a - FWD), math.cos(a - FWD)))
            t = da / math.pi
            return front + (side - front) * sm(0.0, 0.5, t) + (back - side) * sm(0.5, 1.0, t)
        return f
    pieces["head_rousari"] = hood_gen("head_rousari", SHOULDER_Z - 0.2, E.z + 0.062, CHIN - 0.004, 66, 0.024, mono_z=None, max_in=0.006, wfn=scarf_w, off_low=0.045,
                                      nrow=24, trim=hem_curve(SHOULDER_Z - 0.15, SHOULDER_Z - 0.05, SHOULDER_Z - 0.09))
    pieces["head_maghnae"] = hood_gen("head_maghnae", SHOULDER_Z - 0.22, E.z + 0.042, CHIN + 0.012, 58, 0.02, mono_z=None, max_in=0.004, wfn=scarf_w, off_low=0.04,
                                      nrow=24, trim=hem_curve(SHOULDER_Z - 0.17, SHOULDER_Z - 0.07, SHOULDER_Z - 0.12))
    def chador_w(p):
        if p.z > SHOULDER_Z - 0.02:
            return scarf_w(p)
        if p.z > 1.15: return {"spine_03": 1.0}
        if p.z > 0.92: return {"spine_02": 0.5, "spine_01": 0.5}
        side = "thigh_l" if p.x > 0 else "thigh_r"
        t = min(1.0, max(0.0, (0.92 - p.z) / 0.8))
        return {"pelvis": 1.0 - 0.3 * t, side: 0.3 * t}
    pieces["head_chador"] = hood_gen("head_chador", 0.11 + minz, E.z + 0.05, CHIN + 0.004, 60, 0.026, n=30, nrow=32,
                                     mono_z=CHIN, flare=0.0085, flare_z=SHOULDER_Z - 0.12, wfn=chador_w, off_low=0.05)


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
tank = tsrc("top_tank", TORSO, 0.009, 900, smooth=5, hem=0.003,
            extra=lambda vs, c: not (abs(c.x) > 0.105 and c.z > SHOULDER_Z - 0.2) and not (c.z > SHOULDER_Z - 0.02 and abs(c.x) > 0.06))
pieces["top_tank"] = tank
polo = tsrc("top_polo", TORSO | UARM, 0.008, 1200, smooth=6, off_fn=sleeve(0.006), hem=0.005)
merge_into(polo, collar("polocollar", 0.004))
pieces["top_polo"] = polo
pieces["top_jersey"] = tsrc("top_jersey", TORSO | UARM, 0.011, 1200, smooth=6, off_fn=sleeve(0.008), hem=0.006)
formal = tsrc("top_formal", TORSO | UARM | FARM, 0.007, 1350, smooth=5, off_fn=sleeve(0.006), hem=0.003)
merge_into(formal, collar("fcollar", 0.003))
tie_pts = [(0.0, NECKB.z - 0.045 - i * 0.05) for i in range(8)]
pieces["acc_tie"] = strip_on_body("acc_tie", tie_pts, 0.022, 0.034, torso_w, "acc")
pieces["top_formal"] = formal

# ---- jackets
pieces["jacket_blazer"] = tsrc("jacket_blazer", TORSO | UARM | FARM | {"pelvis"}, 0.02, 1600, smooth=6, off_fn=sleeve(0.011), hem=0.005, cut=BLAZER_OPEN,
                               extra=lambda vs, c: c.z > PELV.z - 0.12)
pieces["jacket_bomber"] = tsrc("jacket_bomber", TORSO | UARM | FARM, 0.025, 1500, smooth=7, off_fn=sleeve(0.012), hem=0.003)
pieces["jacket_vest"] = tsrc("jacket_vest", TORSO | {"pelvis"}, 0.02, 900, smooth=5, hem=0.003, cut=BLAZER_OPEN,
                             extra=lambda vs, c: c.z > PELV.z - 0.02 and not (abs(c.x) > 0.11 and c.z > SHOULDER_Z - 0.18)
                             and not (c.z > SHOULDER_Z - 0.01 and abs(c.x) > 0.065))

# ---- bottoms
pieces["bottom_shorts"] = tsrc("bottom_shorts", LEGS, 0.014, 800, smooth=5, off_fn=leg_loose(0.0, 0.02), hem=0.005,
                               extra=lambda vs, c: c.z < bone_head("spine_01").z + 0.02 and c.z > KNEE_Z + 0.07)
cargo = tsrc("bottom_cargo", LEGS, 0.015, 1250, smooth=5, off_fn=leg_loose(0.026, 0.012), hem=0.003, extra=lambda vs, c: c.z < bone_head("spine_01").z + 0.02)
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
# ---- shoes: procedural lofted shoes (clean shapes instead of foot shells)
def shoe_gen(name, heel_h, toe_h, wscale=1.0, toe_point=0.0, collar=0.0, heel_block=0.0, sole=0.012, rows=14, segs=12):
    v, f, w = [], [], []
    for side in (1, -1):
        x0, x1, y0, y1 = foot_bounds(side)
        fb = "foot_l" if side > 0 else "foot_r"
        bb = "ball_l" if side > 0 else "ball_r"
        cb = "calf_l" if side > 0 else "calf_r"
        hw = (x1 - x0) / 2 * wscale + 0.008
        L = (y1 - y0) + 0.022
        yh = y1 + 0.012
        xc_h = (x0 + x1) / 2 + side * 0.004
        xc_t = (x0 + x1) / 2 - side * 0.006
        base = len(v)
        for r in range(rows + 1):
            t = r / rows                                   # 0 heel .. 1 toe
            y = yh - L * t
            xc = xc_h + (xc_t - xc_h) * t
            wd = hw * (0.72 + 0.28 * math.sin(min(1.0, t / 0.72) * math.pi / 2))
            if t > 0.8:
                wd *= math.sqrt(max(0.02, 1 - ((t - 0.8) / 0.2) ** 2)) * (1 - toe_point) + wd * toe_point * 0.0
            hh = heel_h + (toe_h - heel_h) * sm(0.15, 0.75, t) + collar * (1 - sm(0.0, 0.35, t))
            if t > 0.85:
                hh *= max(0.35, math.sqrt(max(0.0, 1 - ((t - 0.85) / 0.15) ** 2)))
            for k in range(segs):
                a = math.pi * k / (segs - 1)               # 0 .. pi : left side over the top to the right side
                ex = math.cos(a)
                ez = math.sin(a)
                px = xc + ex * wd * (1.0 if abs(ex) > 0.2 else 1.0)
                pz = minz + sole * 0.3 + (abs(ez) ** 0.8) * hh
                v.append(Vector((px, y, pz)))
                ww = {fb: 1.0} if t < 0.55 else ({bb: 1.0} if t > 0.75 else {fb: 1 - sm(0.55, 0.75, t), bb: sm(0.55, 0.75, t)})
                if collar > 0 and t < 0.3 and pz > minz + heel_h:
                    ww = {fb: 0.5, cb: 0.5}
                w.append(ww)
            # sole bottom points
        for r in range(rows):
            for k in range(segs - 1):
                a0 = base + r * segs + k
                q = (a0, a0 + 1, a0 + segs + 1, a0 + segs)
                f.append(q if side > 0 else q[::-1])
        # flat sole underneath: connect first and last column of each row
        for r in range(rows):
            a0 = base + r * segs
            q = (a0, a0 + segs, a0 + 2 * segs - 1, a0 + segs - 1)
            f.append(q if side < 0 else q[::-1])
        # heel cap / toe cap fans
        hc = len(v); v.append(Vector((xc_h, yh + 0.004, minz + heel_h * 0.5))); w.append({fb: 1.0})
        for k in range(segs - 1):
            f.append((base + k + 1, base + k, hc) if side > 0 else (base + k, base + k + 1, hc))
        f.append((base, base + segs - 1, hc) if side > 0 else (base + segs - 1, base, hc))
        if heel_block > 0:
            hb = box_mesh("heelb", Vector((xc_h, y1 - 0.02, minz + 0.02)), (0.017, 0.02, 0.02), const_w(fb), "cloth_shoes")
            heel_objs.append(hb)
    ob = build_mesh(name, v, f, w, "cloth_shoes")
    for hb in heel_objs:
        merge_into(ob, hb)
    heel_objs.clear()
    return ob
heel_objs = []
pieces["shoes_sneakers"] = shoe_gen("shoes_sneakers", 0.085, 0.05, wscale=1.12, sole=0.03)
pieces["shoes_formal"] = shoe_gen("shoes_formal", 0.07, 0.04, wscale=1.0)
pieces["shoes_hightops"] = shoe_gen("shoes_hightops", 0.085, 0.05, wscale=1.12, collar=0.07)
pieces["shoes_boots"] = shoe_gen("shoes_boots", 0.09, 0.055, wscale=1.1, collar=0.13)
pieces["shoes_heels"] = shoe_gen("shoes_heels", 0.06, 0.035, wscale=0.95, heel_block=1.0)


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
    pieces["head_shawl"] = hood_gen("head_shawl", SHOULDER_Z - 0.3, E.z + 0.085, CHIN - 0.012, 70, 0.03,
                                    mono_z=None, max_in=0.008, wfn=scarf_w, off_low=0.05, nrow=26,
                                    trim=hem_curve(SHOULDER_Z - 0.26, SHOULDER_Z - 0.1, SHOULDER_Z - 0.22))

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

exec(open(_os.path.join(HERE, "uniforms_part.py")).read())

# --------------------------------------------------------- finalize meshes
for nm in ["src_body", "src_tights", "src_skirt"]:
    bpy.data.objects.remove(bpy.data.objects[nm], do_unlink=True)

MATS = {"top_": "cloth_top", "jacket_": "cloth_jacket", "bottom_": "cloth_bottom", "shoes_": "cloth_shoes",
        "hat_": "cloth_hat", "head_": "cloth_scarf", "hair_": "hair", "beard_": "hair", "brows": "hair", "b_": "skin", "eyes": "eyes"}
report = {}
for nm, ob in pieces.items():
    ob.name = nm
    ob.data.name = nm
    for pre, mn in MATS.items():
        if nm.startswith(pre):
            set_mat(ob, mn)
            break
    clean_groups(ob)
    # triangulate
    bm = bmesh.new(); bm.from_mesh(ob.data)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.to_mesh(ob.data); bm.free()
    if not ob.data.uv_layers:
        ob.data.uv_layers.new(name="UVMap")
    ob.parent = rig
    am = ob.modifiers.new("Armature", "ARMATURE")
    am.object = rig
    ob.data.shade_smooth() if hasattr(ob.data, "shade_smooth") else None
    report[nm] = tri_count(ob)

# lift whole character so feet sit on z=0
if abs(minz) > 1e-4:
    rig.location.z -= minz

# ------------------------------------------------------------- animations
scn = bpy.context.scene
scn.render.fps = 30
REST = {b.name: b.matrix_local.to_quaternion() for b in rig.data.bones}
REST_M = {b.name: b.matrix_local.copy() for b in rig.data.bones}
PARENT = {b.name: (b.parent.name if b.parent else None) for b in rig.data.bones}

def R(axis, deg):
    ax = {"x": Vector((1, 0, 0)), "y": Vector((0, 1, 0)), "z": Vector((0, 0, 1))}[axis]
    return Quaternion(ax, math.radians(deg))

def to_local(bn, q_arm):
    r = REST[bn]
    return r.inverted() @ q_arm @ r

def key_pose(action_name, frames, pose_fn, loop=True):
    """pose_fn(t in [0,1)) -> {bone: Quaternion(armature-space delta)}, plus optional '_loc': {bone: Vector}"""
    act = bpy.data.actions.new(action_name)
    act.use_fake_user = True
    rig.animation_data_create()
    rig.animation_data.action = act
    pbs = rig.pose.bones
    used = set()
    for fi in range(frames + 1):
        t = (fi / frames) if loop else min(1.0, fi / frames)
        pose = pose_fn(t % 1.0 if (loop and fi < frames) else (0.0 if loop else t))
        locs = pose.pop("_loc", {})
        # limb children are authored in armature axes *after* the parent's rotation
        D = {}
        for bn in ("upperarm_l", "upperarm_r", "thigh_l", "thigh_r"):
            D[bn] = pose.get(bn, Quaternion())
        for child, par in (("lowerarm_l", "upperarm_l"), ("lowerarm_r", "upperarm_r"), ("hand_l", "lowerarm_l"), ("hand_r", "lowerarm_r"),
                           ("calf_l", "thigh_l"), ("calf_r", "thigh_r"), ("foot_l", "calf_l"), ("foot_r", "calf_r")):
            Dp = D.get(par, Quaternion())
            Rg = pose.get(child, Quaternion())
            rel = Dp.inverted() @ Rg @ Dp
            pose[child] = rel
            D[child] = Dp @ rel
        for pb in pbs:
            pb.rotation_mode = "QUATERNION"
        for bn in set(list(pose.keys()) + list(used)):
            q = pose.get(bn, Quaternion())
            pbs[bn].rotation_quaternion = to_local(bn, q)
            pbs[bn].keyframe_insert("rotation_quaternion", frame=fi + 1)
            used.add(bn)
        for bn in set(list(locs.keys()) + ["pelvis"]):
            lv = locs.get(bn, Vector())
            rm = REST_M[bn].to_3x3()
            pbs[bn].location = rm.inverted() @ lv
            pbs[bn].keyframe_insert("location", frame=fi + 1)
    # reset
    for pb in pbs:
        pb.rotation_quaternion = Quaternion(); pb.location = Vector()
    return act

S = math.sin; C = math.cos; TAU = math.tau
ARM_DOWN = 40 if GENDER == "male" else 39   # bring A-pose arms down to the sides

ELB0 = 22   # MakeHuman A-pose forearms are bent ~45 deg forward; straighten most of it

def arms_rest(extra_l=0, extra_r=0, fwd_l=0, fwd_r=0, elbow_l=8, elbow_r=8):
    return {
        "upperarm_l": R("x", -fwd_l) @ R("y", ARM_DOWN + extra_l),
        "upperarm_r": R("x", -fwd_r) @ R("y", -(ARM_DOWN + extra_r)),
        "lowerarm_l": R("x", ELB0 - elbow_l), "lowerarm_r": R("x", ELB0 - elbow_r),
        "hand_l": R("x", -4), "hand_r": R("x", -4),
    }

def idle(t):
    p = arms_rest()
    b = S(t * TAU)
    p["spine_02"] = R("x", -1.2 * b)
    p["spine_03"] = R("x", -0.8 * b)
    p["neck_01"] = R("x", 0.6 * b)
    p["head"] = R("z", 3 * S(t * TAU * 1.0 + 1.0))
    p["upperarm_l"] = R("y", 0.8 * b) @ p["upperarm_l"]
    p["upperarm_r"] = R("y", -0.8 * b) @ p["upperarm_r"]
    p["_loc"] = {"pelvis": Vector((0.004 * S(t * TAU), 0, 0))}
    return p

def gait(t, amp_thigh, knee_max, arm_amp, elbow, lean, bob, run=False):
    ph = t * TAU
    sw = S(ph)
    p = arms_rest(extra_l=0, extra_r=0, fwd_l=-arm_amp * sw, fwd_r=arm_amp * sw, elbow_l=elbow, elbow_r=elbow)
    p["thigh_l"] = R("x", -amp_thigh * sw - (6 if run else 2))
    p["thigh_r"] = R("x", amp_thigh * sw - (6 if run else 2))
    # knee bends most while the leg swings forward (after toe-off)
    kl = max(0.0, S(ph + 1.9)) ** 1.5
    kr = max(0.0, S(ph + 1.9 + math.pi)) ** 1.5
    p["calf_l"] = R("x", knee_max * kl + 4)
    p["calf_r"] = R("x", knee_max * kr + 4)
    p["foot_l"] = R("x", -10 * S(ph + 0.6))
    p["foot_r"] = R("x", 10 * S(ph + 0.6))
    p["pelvis"] = R("z", 5 * sw)
    p["spine_01"] = R("x", -lean * 0.4)
    p["spine_02"] = R("z", -4 * sw) @ R("x", -lean * 0.3)
    p["spine_03"] = R("z", -3 * sw) @ R("x", -lean * 0.3)
    p["neck_01"] = R("z", 4 * sw) @ R("x", lean * 0.6)
    p["_loc"] = {"pelvis": Vector((0, 0, -bob * abs(C(ph))))}
    return p

def walk(t): return gait(t, 24, 55, 18, 14, 4, 0.025)
def run(t): return gait(t, 42, 95, 38, 75, 14, 0.05, True)

def sit_base():
    p = arms_rest(fwd_l=14, fwd_r=14, elbow_l=45, elbow_r=45, extra_l=-6, extra_r=-6)
    p["thigh_l"] = R("x", -88) @ R("y", 4)
    p["thigh_r"] = R("x", -88) @ R("y", -4)
    p["calf_l"] = R("x", 88)
    p["calf_r"] = R("x", 88)
    p["foot_l"] = R("x", -4)
    p["foot_r"] = R("x", -4)
    p["spine_01"] = R("x", 4)
    p["_loc"] = {"pelvis": Vector((0, 0.06, -0.40))}
    return p

def sit(t):
    p = sit_base()
    b = S(t * TAU)
    p["spine_02"] = R("x", -1.0 * b)
    p["head"] = R("z", 4 * S(t * TAU + 0.5))
    return p

def drive(t):
    p = sit_base()
    p["upperarm_l"] = R("x", -50) @ R("y", ARM_DOWN - 8)
    p["upperarm_r"] = R("x", -50) @ R("y", -(ARM_DOWN - 8))
    p["lowerarm_l"] = R("x", ELB0 - 35)
    p["lowerarm_r"] = R("x", ELB0 - 35)
    p["head"] = R("z", 5 * S(t * TAU))
    return p

def talk(t):
    p = idle(t)
    ph = t * TAU
    g = 0.5 + 0.5 * S(ph * 2)
    p["upperarm_r"] = R("x", -(18 + 10 * g)) @ R("y", -(ARM_DOWN - 4))
    p["lowerarm_r"] = R("x", ELB0 - (55 + 25 * g)) @ R("z", -15 * S(ph * 3))
    p["upperarm_l"] = R("x", -(8 + 6 * S(ph + 1))) @ R("y", ARM_DOWN - 2)
    p["lowerarm_l"] = R("x", ELB0 - (25 + 15 * max(0, S(ph * 2 + 2))))
    p["head"] = R("x", 5 * S(ph * 4)) @ R("z", 6 * S(ph))
    return p

def wave(t):
    p = idle(t)
    ph = t * TAU
    p["upperarm_r"] = R("y", 95) @ R("y", -(ARM_DOWN)) @ R("x", -10)
    p["upperarm_r"] = R("x", -20) @ R("y", -(ARM_DOWN - 150))
    p["lowerarm_r"] = R("y", -25 * S(ph * 3))
    p["hand_r"] = R("y", -10 * S(ph * 3))
    return p

ACTIONS = [("idle", 90, idle), ("walk", 30, walk), ("run", 20, run), ("sit", 90, sit), ("drive", 60, drive), ("talk", 60, talk), ("wave", 36, wave)]
for nm, fr, fn in ACTIONS:
    act = key_pose(nm, fr, fn)
    tr = rig.animation_data.nla_tracks.new()
    tr.name = nm
    tr.strips.new(nm, 1, act)
rig.animation_data.action = None

# --------------------------------------------------------------- export
blend_path = f"{OUT}/char_{GENDER}.blend"
bpy.ops.wm.save_as_mainfile(filepath=blend_path)
glb = f"{OUT}/char_{GENDER}.glb"
bpy.ops.export_scene.gltf(filepath=glb, export_format="GLB", export_animation_mode="NLA_TRACKS",
                          export_skins=True, export_yup=True, export_apply=False, export_morph=False,
                          export_vertex_color="ACTIVE", export_def_bones=False, export_texcoords=True,
                          export_normals=True, export_materials="EXPORT", export_optimize_animation_size=True)
report["_bones"] = len(rig.data.bones)
report["_height"] = max((rig.matrix_world @ v.co).z for v in pieces["b_head"].data.vertices)
json.dump(report, open(f"{OUT}/char_{GENDER}_report.json", "w"), indent=1)
print("REPORT", json.dumps(report))
print("DONE", glb, os.path.getsize(glb))
