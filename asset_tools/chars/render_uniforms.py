# Contact sheets of the job uniforms, rendered from out/char_<g>.blend with Workbench.
# blender -b out/char_male.blend --python render_uniforms.py -- male OUTDIR [role,role..] [views]
import bpy, sys, os, re, math, json, subprocess
import numpy as np
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
GENDER = argv[0]
OUTDIR = argv[1]
ONLY = argv[2].split(",") if len(argv) > 2 and argv[2] not in ("", "all") else None
VIEWS = argv[3].split(",") if len(argv) > 3 else ["front", "34", "walk"]
G = "m" if GENDER == "male" else "f"
HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.environ.get("TB_GODOT_DIR", os.path.join(HERE, "..", "..", "game"))
sys.path.insert(0, HERE)
import uniforms_catalog as UC

TEX = os.path.join(GAME, "assets", "chars", "tex")     # read only
WARD = os.path.join(GAME, "scripts", "wardrobe.gd")  # read only
SKINS = [(0.82, 0.63, 0.50), (0.76, 0.56, 0.43), (0.68, 0.48, 0.35), (0.57, 0.39, 0.28), (0.45, 0.31, 0.22)]
HAIRC = [(0.07, 0.055, 0.05), (0.22, 0.13, 0.08), (0.45, 0.30, 0.16), (0.55, 0.53, 0.5), (0.42, 0.12, 0.07)]

# ---- item table = existing wardrobe.gd ITEMS + new uniform items
ITEMS = {}
for m in re.finditer(r'^\s*"(\w+)": \["(\w+)", "(\w*)", "[^"]*", "(\w*)", \d+, "(\w?)", (\[[^\]]*\]|C_\w+)', open(WARD, encoding="utf-8").read(), re.M):
    cols = re.findall(r'"([0-9a-f]{6})"', m.group(6))
    ITEMS[m.group(1)] = {"slot": m.group(2), "mesh": m.group(3), "tex": m.group(4), "g": m.group(5), "cols": cols or ["5a5a66"], "meta": {}}
for k, v in UC.META_EXISTING.items():
    if k in ITEMS:
        ITEMS[k]["meta"].update(v)
for k, it in UC.NEW_ITEMS.items():
    ITEMS[k] = {"slot": it[0], "mesh": it[1], "tex": it[3], "g": it[5], "cols": it[6], "meta": it[8]}
PATTERNS = {"stripes": "stripes", "plaid": "plaid", "check": "check", "camo": "camo", "dots": "dots"}
SHORT_SLEEVE = ["tshirt", "polo", "jersey"]
OPEN_JACKETS = ["sport", "leather", "denimjacket", "blazer", "vest"]
BULKY_HAIR = ["afro", "curly", "spiky", "quiff", "medium", "mullet", "longcurly", "long"]

def tex_for(iid, pat):
    if pat and pat != "solid" and pat in PATTERNS:
        return PATTERNS[pat]
    return ITEMS[iid]["tex"] if iid in ITEMS else "weave"

def mesh_of(iid):
    return ITEMS[iid]["mesh"] if iid in ITEMS else ""

def meta(iid):
    return ITEMS[iid]["meta"] if iid in ITEMS else {}

def visibility(o):
    """port of Humanoid._apply_visibility + the uniform metadata rules proposed in the entries file."""
    SEG = ["b_head", "b_neck", "b_chest", "b_belly", "b_hips", "b_uarm", "b_farm", "b_hand", "b_thigh", "b_calf", "b_foot"]
    show = {s: True for s in SEG}
    show["eyes"] = True; show["brows"] = True
    def hide(arr):
        for s in arr: show[s] = False
    hw = o["headwear"]
    top, jk, hat = o["top"], o["jacket"], o["hat"]
    hat_on = hat != "" and (hw == "" or meta(hat).get("over_hijab"))
    hair_hidden = hw != "" or meta(top).get("covers_head")
    if hat_on:
        hh = meta(hat).get("hides_hair")
        if hh is True or (hh == "bulky" and o["hair"] in BULKY_HAIR):
            hair_hidden = True
        if hat in ("beanie", "bucket", "fedora") and o["hair"] in ["afro", "curly", "spiky", "quiff"]:
            hair_hidden = True
    if not hair_hidden and o["hair"] != "bald":
        show[mesh_of(o["hair"])] = True
    if o.get("beard"):
        show[mesh_of(o["beard"])] = True
    if hw == "chador":
        show["head_chador"] = True
        hide(["b_neck", "b_chest", "b_belly", "b_hips", "b_uarm", "b_farm", "b_hand", "b_thigh", "b_calf"])
    else:
        if hw != "":
            show[mesh_of(hw)] = True
            hide(["b_neck"])
        show[mesh_of(top)] = True
        if top == "tank":
            hide(["b_belly"])
        else:
            hide(["b_chest", "b_belly", "b_uarm"])
            ss = meta(top).get("short_sleeve")
            if not (top in SHORT_SLEEVE or ss is True or ss == G):
                hide(["b_farm"])
            for s in meta(top).get("show_skin_" + G, []):
                show[s] = True
        if meta(top).get("covers_head"):
            hide(["b_neck"])
        if jk != "":
            show[mesh_of(jk)] = True
            if jk != "vest":
                if not (jk in OPEN_JACKETS or meta(jk).get("open_front")):
                    show[mesh_of(top)] = False
                hide(["b_chest", "b_belly", "b_uarm", "b_farm"])
        bt = o["bottom"]
        show[mesh_of(bt)] = True
        if bt == "shorts": hide(["b_hips", "b_thigh"])
        elif bt == "skirt": hide(["b_hips"])
        else: hide(["b_hips", "b_thigh", "b_calf"])
    show[mesh_of(o["shoes"])] = True
    if o["shoes"] not in ("sandals", "slippers"):
        hide(["b_foot"])
    if hat_on:
        show[mesh_of(hat)] = True
    for a in o["acc"]:
        if a == "tie" and (hw == "chador" or top not in ["formal", "shirt"]):
            continue
        show[mesh_of(a)] = True
        if a == "gloves":
            hide(["b_hand"])
    return {k for k, v in show.items() if v and k}

# ---- materials (tinted textures, Godot style albedo * texture)
_imgcache = {}
def tinted(texname, hexcol, key):
    k = (texname, hexcol)
    if k in _imgcache:
        return _imgcache[k]
    c = np.array([int(hexcol[i:i + 2], 16) / 255.0 for i in (0, 2, 4)] + [1.0], dtype=np.float32)
    if texname:
        src = bpy.data.images.load(os.path.join(TEX, texname + ".png"), check_existing=True)
        w, h = src.size
        px = np.empty(w * h * 4, dtype=np.float32); src.pixels.foreach_get(px)
        px = (px.reshape(-1, 4) * c).reshape(-1)
    else:
        w = h = 4
        px = np.tile(c, w * h)
    im = bpy.data.images.new("t_%s_%s" % (texname, hexcol), w, h)
    im.pixels.foreach_set(px)
    im.pack()
    _imgcache[k] = im
    return im

def make_mat(name, texname, hexcol):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bs = nt.nodes.new("ShaderNodeBsdfPrincipled")
    tx = nt.nodes.new("ShaderNodeTexImage")
    tx.image = tinted(texname, hexcol, name)
    nt.links.new(tx.outputs[0], bs.inputs[0]); nt.links.new(bs.outputs[0], out.inputs[0])
    nt.nodes.active = tx
    m.diffuse_color = [int(hexcol[i:i + 2], 16) / 255.0 for i in (0, 2, 4)] + [1.0]
    return m

def rgbhex(c):
    return "".join("%02x" % int(max(0, min(1, x)) * 255) for x in c)

# ---- scene setup
scn = bpy.context.scene
rig = bpy.data.objects["Armature"]
MESHES = {o.name: o for o in bpy.data.objects if o.type == "MESH"}
UVS = {}
for nm, ob in MESHES.items():
    uv = ob.data.uv_layers.active
    if uv is None:
        continue
    arr = np.empty(len(uv.data) * 2, dtype=np.float32); uv.data.foreach_get("uv", arr)
    UVS[nm] = arr
def set_uv_scale(nm, s):
    ob = MESHES[nm]; uv = ob.data.uv_layers.active
    if uv is None or nm not in UVS: return
    uv.data.foreach_set("uv", UVS[nm] * s)

scn.render.engine = "CYCLES"
scn.cycles.device = "CPU"
scn.cycles.samples = 24
scn.cycles.use_denoising = False
try:
    scn.cycles.denoiser = "OPENIMAGEDENOISE"
except Exception:
    pass
scn.cycles.max_bounces = 3
scn.render.film_transparent = False
if scn.world is None:
    scn.world = bpy.data.worlds.new("w")
scn.world.use_nodes = True
bg = scn.world.node_tree.nodes.get("Background")
bg.inputs[0].default_value = (0.78, 0.78, 0.76, 1); bg.inputs[1].default_value = 0.9
sun_d = bpy.data.lights.new("key", "SUN"); sun_d.energy = 3.2; sun_d.angle = math.radians(25)
sun = bpy.data.objects.new("key", sun_d); scn.collection.objects.link(sun)
sun.rotation_euler = (math.radians(50), 0, math.radians(-35))
fill_d = bpy.data.lights.new("fill", "SUN"); fill_d.energy = 1.0
fill = bpy.data.objects.new("fill", fill_d); scn.collection.objects.link(fill)
fill.rotation_euler = (math.radians(70), 0, math.radians(150))
scn.render.resolution_x = 360; scn.render.resolution_y = 720
scn.render.resolution_percentage = 100
scn.render.image_settings.file_format = "PNG"
scn.view_settings.view_transform = "Standard"

cam_d = bpy.data.cameras.new("cam"); cam_d.type = "ORTHO"; cam_d.ortho_scale = 1.96 if G == "m" else 1.84
cam = bpy.data.objects.new("cam", cam_d); scn.collection.objects.link(cam); scn.camera = cam
def place_cam(yaw_deg, tz=0.9 if G == "m" else 0.84):
    a = math.radians(yaw_deg)
    # character faces -Y; camera on the -Y side, rotated around Z by yaw
    pos = Vector((math.sin(a) * 6.0, -math.cos(a) * 6.0, tz))
    cam.location = pos
    cam.rotation_euler = (math.radians(90), 0, a)

ad = rig.animation_data
for t in ad.nla_tracks:
    t.mute = True
def pose(action, frame):
    for pb in rig.pose.bones:
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = (1, 0, 0, 0); pb.location = (0, 0, 0)
    ad.action = None
    ad.action = bpy.data.actions[action]
    scn.frame_set(frame)

def apply_look(o):
    vis = visibility(o)
    hexskin = rgbhex(SKINS[o["skin"]])
    for nm, ob in MESHES.items():
        on = nm in vis
        ob.hide_render = not on
        ob.hide_viewport = not on
        if not on:
            continue
        if nm.startswith("b_"):
            mat = make_mat("m_skin", "skin", hexskin); s = 2
        elif nm == "eyes":
            mat = make_mat("m_eyes", "", "2a1e18"); s = 1
        elif nm == "brows" or nm.startswith("hair_") or nm.startswith("beard_"):
            mat = make_mat("m_hair", "hair", rgbhex(HAIRC[o["hair_color"]])); s = 3 if not nm.startswith("beard_") else 14
        elif nm.startswith("top_"):
            mat = make_mat("m_top", tex_for(o["top"], o["top_pat"]), o["shirt"]); s = 6
        elif nm.startswith("jacket_"):
            mat = make_mat("m_jacket", tex_for(o["jacket"], o["jacket_pat"]), o["jacket_col"]); s = 6
        elif nm.startswith("bottom_"):
            mat = make_mat("m_bottom", tex_for(o["bottom"], o["bottom_pat"]), o["pants"]); s = 6
        elif nm.startswith("shoes_"):
            mat = make_mat("m_shoes", tex_for(o["shoes"], "solid"), o["shoes_col"]); s = 6
        elif nm.startswith("head_"):
            mat = make_mat("m_scarf", tex_for(o["headwear"], o["scarf_pat"]), o["scarf_col"]); s = 6
        elif nm.startswith("hat_"):
            mat = make_mat("m_hat", tex_for(o["hat"], o["hat_pat"]), o["hat_col"]); s = 6
        elif nm.startswith("acc_"):
            aid = next((a for a in o["acc"] if mesh_of(a) == nm), None)
            col = o["acc_col"].get(aid) or (ITEMS[aid]["cols"][0] if aid in ITEMS else "1a1a1a")
            mat = make_mat("m_" + nm + "_" + col, tex_for(aid, "solid") if aid else "", col); s = 6
        else:
            mat = make_mat("m_misc", "", "808080"); s = 1
        ob.data.materials.clear(); ob.data.materials.append(mat)
        set_uv_scale(nm, s)
    tris = sum(sum(len(p.vertices) - 2 for p in MESHES[n].data.polygons) for n in vis if n in MESHES)
    return vis, tris

os.makedirs(OUTDIR, exist_ok=True)
tiles = os.path.join(OUTDIR, "_tiles", GENDER)
os.makedirs(tiles, exist_ok=True)
roles = [r for r in UC.OUTFITS if ONLY is None or r in ONLY]
summary = {}
VIEWDEF = {"front": (0, "idle", 1), "34": (-38, "idle", 1), "walk": (-60, "walk", 9), "back": (180, "idle", 1), "side": (-90, "walk", 16)}
for r in roles:
    o = dict(UC.OUTFITS[r][G])
    vis, tris = apply_look(o)
    missing = [k for k in vis if k not in MESHES]
    summary[r] = {"tris": tris, "missing": missing}
    for v in VIEWS:
        yaw, act, fr = VIEWDEF[v]
        pose(act, fr)
        place_cam(yaw)
        scn.render.filepath = os.path.join(tiles, "%s_%s.png" % (r, v))
        bpy.ops.render.render(write_still=True)
    print("ROLE", r, tris, missing)
json.dump(summary, open(os.path.join(OUTDIR, "tris_%s.json" % GENDER), "w"), indent=1)
if ONLY is None:
    for v in VIEWS:
        args = ["montage"]
        for r in roles:
            args += ["-label", "%s  %s  %d tris" % (r, UC.OUTFITS[r]["fa"], summary[r]["tris"]), os.path.join(tiles, "%s_%s.png" % (r, v))]
        args += ["-tile", "7x", "-geometry", "+6+6", "-pointsize", "16", "-font", "DejaVu-Sans", "-background", "#f4f2ee",
                 os.path.join(OUTDIR, "%s_%s.png" % (GENDER, v))]
        subprocess.run(args, check=False)
print("RENDER_DONE", json.dumps(summary))
