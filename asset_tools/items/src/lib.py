# Shared helpers for Tehran Bi-Marz item builds (Blender 4.3, headless, no GPU).
# Geometry via bmesh, tiny procedural textures via numpy, GLB export,
# and a numpy software rasterizer for preview tiles (EEVEE cannot start here).
import bpy, bmesh, math, os, json
import numpy as np
from mathutils import Vector, Matrix, Euler

OUT = os.environ.get("TB_ITEMS_OUT", os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "out"))
TEXD = OUT + "/_tex"
TILES = OUT + "/renders/tiles"
for d in (OUT, TEXD, TILES):
    os.makedirs(d, exist_ok=True)

MINFO = {}   # material name -> dict for rasterizer
TEXA = {}    # image name -> np array (H,W,4) sRGB, row0 = top

# ------------------------------------------------------------ colour utils
def hexc(h):
    h = h.lstrip('#')
    return tuple(int(h[i:i+2], 16) / 255 for i in (0, 2, 4))

def lin(c):
    return tuple(((x + 0.055) / 1.055) ** 2.4 if x > 0.04045 else x / 12.92 for x in c)

# ------------------------------------------------------------ textures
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

def fbm(h, w, cells=4, oct=4, seed=0):
    r = np.zeros((h, w)); amp = 1; tot = 0
    for o in range(oct):
        r += amp * vnoise(h, w, cells * 2 ** o, seed + o * 17); tot += amp; amp *= 0.5
    return r / tot

def blank(h, w, col):
    a = np.ones((h, w, 4)); a[..., :3] = col; return a

def mixc(a, col, t):
    """blend colour col into array a with weight map t (h,w)"""
    t = np.clip(t, 0, 1)[..., None]
    a[..., :3] = a[..., :3] * (1 - t) + np.array(col) * t
    return a

def disk(h, w, cx, cy, r):
    yy, xx = np.mgrid[0:h, 0:w]
    return ((xx - cx) ** 2 + (yy - cy) ** 2) <= r * r

def rrect_mask(h, w, x0, y0, x1, y1, r):
    yy, xx = np.mgrid[0:h, 0:w]
    cx = np.clip(xx, x0 + r, x1 - r); cy = np.clip(yy, y0 + r, y1 - r)
    return ((xx - cx) ** 2 + (yy - cy) ** 2 <= r * r) & (xx >= x0) & (xx <= x1) & (yy >= y0) & (yy <= y1)

# tiny 5x7 bitmap font: digits, a few latin letters and Persian digits (keys p0..p9)
FONT = {
 '0': ["01110","10001","10011","10101","11001","10001","01110"],
 '1': ["00100","01100","00100","00100","00100","00100","01110"],
 '2': ["01110","10001","00001","00010","00100","01000","11111"],
 '5': ["11111","10000","11110","00001","00001","10001","01110"],
 '3': ["11110","00001","00001","01110","00001","00001","11110"],
 '4': ["00010","00110","01010","10010","11111","00010","00010"],
 '6': ["01110","10000","10000","11110","10001","10001","01110"],
 '7': ["11111","00001","00010","00100","01000","01000","01000"],
 '8': ["01110","10001","10001","01110","10001","10001","01110"],
 '9': ["01110","10001","10001","01111","00001","00001","01110"],
 ',': ["00000","00000","00000","00000","00110","00100","01000"],
 'p0': ["00000","00000","00100","01010","00100","00000","00000"],
 'p1': ["00100","00100","00100","00100","00100","00100","00100"],
 'p5': ["00100","01010","10001","10001","10001","01110","00000"],
 'T': ["11111","00100","00100","00100","00100","00100","00100"],
 'N': ["10001","11001","10101","10011","10001","10001","10001"],
 'O': ["01110","10001","10001","10001","10001","10001","01110"],
 'V': ["10001","10001","10001","10001","01010","01010","00100"],
 'A': ["01110","10001","10001","11111","10001","10001","10001"],
 'R': ["11110","10001","10001","11110","10100","10010","10001"],
 'K': ["10001","10010","10100","11000","10100","10010","10001"],
 'U': ["10001","10001","10001","10001","10001","10001","01110"],
 'C': ["01110","10001","10000","10000","10000","10001","01110"],
 'H': ["10001","10001","10001","11111","10001","10001","10001"],
 'S': ["01111","10000","10000","01110","00001","00001","11110"],
 'E': ["11111","10000","10000","11110","10000","10000","11111"],
 'L': ["10000","10000","10000","10000","10000","10000","11111"],
 'I': ["01110","00100","00100","00100","00100","00100","01110"],
 'M': ["10001","11011","10101","10101","10001","10001","10001"],
 'D': ["11110","10001","10001","10001","10001","10001","11110"],
 'G': ["01110","10001","10000","10111","10001","10001","01111"],
 'B': ["11110","10001","10001","11110","10001","10001","11110"],
 'P': ["11110","10001","10001","11110","10000","10000","10000"],
 'Y': ["10001","10001","01010","00100","00100","00100","00100"],
 'Z': ["11111","00001","00010","00100","01000","10000","11111"],
 'X': ["10001","10001","01010","00100","01010","10001","10001"],
 'F': ["11111","10000","10000","11110","10000","10000","10000"],
 'W': ["10001","10001","10001","10101","10101","10101","01010"],
 ' ': ["00000"] * 7,
}

def text(a, s, x, y, px, col, rtl=False):
    """draw string s (list of glyph keys or str) at pixel x,y (top-left), glyph pixel size px"""
    keys = list(s) if isinstance(s, str) else s
    cx = x
    for k in keys:
        g = FONT.get(k, FONT[' '])
        for r, row in enumerate(g):
            for c, ch in enumerate(row):
                if ch == '1':
                    yy, xx = int(y + r * px), int(cx + c * px)
                    a[max(0, yy):yy + int(math.ceil(px)), max(0, xx):xx + int(math.ceil(px)), :3] = col
        cx += 6 * px
    return a

def text_w(s, px):
    n = len(s) if isinstance(s, str) else len(s)
    return n * 6 * px - px

def make_tex(name, arr):
    """arr (H,W,3|4) sRGB, row0 = top. Saves PNG, returns bpy image."""
    if arr.shape[2] == 3:
        arr = np.concatenate([arr, np.ones(arr.shape[:2] + (1,))], 2)
    arr = np.clip(arr, 0, 1)
    TEXA[name] = arr
    h, w = arr.shape[:2]
    assert h <= 256 and w <= 256, name
    if name in bpy.data.images:
        bpy.data.images.remove(bpy.data.images[name])
    img = bpy.data.images.new(name, w, h, alpha=True)
    img.pixels.foreach_set(np.flipud(arr).astype(np.float32).ravel())
    p = f"{TEXD}/{name}.png"
    img.filepath_raw = p; img.file_format = 'PNG'; img.save()
    return img

# ------------------------------------------------------------ materials
def mat(name, col="#888888", rough=0.6, metal=0.0, tex=None, emit=None, estr=1.0, alpha=1.0):
    """col: hex sRGB. tex: image name (already made). emit: hex or 'tex'."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    c = hexc(col) if isinstance(col, str) else col
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; b = nt.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (*lin(c), 1)
    b.inputs['Roughness'].default_value = rough
    b.inputs['Metallic'].default_value = metal
    img = None
    if tex:
        img = bpy.data.images[tex]
        tn = nt.nodes.new('ShaderNodeTexImage'); tn.image = img; tn.interpolation = 'Linear'
        nt.links.new(tn.outputs['Color'], b.inputs['Base Color'])
        if emit == 'tex':
            nt.links.new(tn.outputs['Color'], b.inputs['Emission Color'])
            b.inputs['Emission Strength'].default_value = estr
    if emit and emit != 'tex':
        b.inputs['Emission Color'].default_value = (*lin(hexc(emit)), 1)
        b.inputs['Emission Strength'].default_value = estr
    if alpha < 1:
        b.inputs['Alpha'].default_value = alpha
        try: m.surface_render_method = 'BLENDED'
        except Exception: m.blend_method = 'BLEND'
    m.diffuse_color = (*lin(c), alpha)
    MINFO[name] = dict(col=np.array(c), rough=rough, metal=metal, tex=tex,
                       emit=(np.array(hexc(emit)) * min(estr, 1.5) if emit and emit != 'tex' else ('tex' if emit == 'tex' else None)),
                       alpha=alpha)
    return m

# ------------------------------------------------------------ scene / parts
PARTS = []    # (object, group)
GROUPS = {}   # group -> dict(pivot, parent)
EMPTIES = []  # (name, loc, parent_group)

def reset():
    global PARTS, GROUPS, EMPTIES
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    for m in list(bpy.data.meshes):
        bpy.data.meshes.remove(m)
    for m in list(bpy.data.materials):
        bpy.data.materials.remove(m)
    MINFO.clear()
    PARTS, GROUPS, EMPTIES = [], {}, []

def group(name, pivot=(0, 0, 0), parent=None):
    GROUPS[name] = dict(pivot=Vector(pivot), parent=parent)

def empty(name, loc, parent=None):
    EMPTIES.append((name, Vector(loc), parent))

def _xf(bm, loc=(0, 0, 0), rot=(0, 0, 0), scale=None):
    if scale is not None:
        bmesh.ops.scale(bm, vec=Vector(scale), verts=bm.verts)
    if any(rot):
        R = Euler([math.radians(r) for r in rot], 'XYZ').to_matrix()
        bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=R, verts=bm.verts)
    bmesh.ops.translate(bm, vec=Vector(loc), verts=bm.verts)

def add(bm, material, grp='body', loc=(0, 0, 0), rot=(0, 0, 0), scale=None, smooth=False, uv=None, name='p'):
    """finish a bmesh into an object part. uv: None|'box'|'x'|'y'|'z'|'keep'"""
    _xf(bm, loc, rot, scale)
    if uv and uv != 'keep':
        uv_project(bm, uv)
    elif uv is None:
        uv_project(bm, 'box')
    for f in bm.faces:
        f.smooth = smooth
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    if isinstance(material, (list, tuple)):
        for mm in material: me.materials.append(mm)
    else:
        me.materials.append(material)
    PARTS.append((ob, grp))
    return ob

def uv_project(bm, mode='box', bounds=None):
    uvl = bm.loops.layers.uv.verify()
    vs = [v.co for v in bm.verts]
    if not vs: return
    mn = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
    mx = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
    if bounds: mn, mx = Vector(bounds[0]), Vector(bounds[1])
    sz = mx - mn
    sz = Vector((max(sz.x, 1e-6), max(sz.y, 1e-6), max(sz.z, 1e-6)))
    if mode.startswith('cyl'):
        ai = 'xyz'.index(mode[3]); o1, o2 = [i for i in range(3) if i != ai]
        c1, c2 = (mn[o1] + mx[o1]) / 2, (mn[o2] + mx[o2]) / 2
        for f in bm.faces:
            us = []
            for l in f.loops:
                p = l.vert.co
                us.append((math.atan2(p[o2] - c2, p[o1] - c1) / (2 * math.pi)) % 1.0)
            if max(us) - min(us) > 0.5:
                us = [u + 1 if u < 0.5 else u for u in us]
            for l, u in zip(f.loops, us):
                l[uvl].uv = (u, (l.vert.co[ai] - mn[ai]) / sz[ai])
        return
    for f in bm.faces:
        n = f.normal
        ax = mode
        if mode == 'box':
            an = (abs(n.x), abs(n.y), abs(n.z)); ax = 'xyz'[an.index(max(an))]
        for l in f.loops:
            p = (l.vert.co - mn)
            if ax == 'z':
                u, v = p.x / sz.x, p.y / sz.y
                if mode == 'box' and n.z < 0: u = 1 - u
            elif ax == 'y':
                u, v = p.x / sz.x, p.z / sz.z
                if n.y > 0 and mode == 'box': u = 1 - u
            else:
                u, v = p.y / sz.y, p.z / sz.z
                if n.x < 0 and mode == 'box': u = 1 - u
            l[uvl].uv = (u, v)

# ------------------------------------------------------------ primitives (return bmesh)
def bm_box(sx, sy, sz, bevel=0.0, seg=1):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1)
    bmesh.ops.scale(bm, vec=(sx, sy, sz), verts=bm.verts)
    if bevel > 0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=min(bevel, min(sx, sy, sz) * 0.49), segments=seg,
                        affect='EDGES', profile=0.5, clamp_overlap=True)
    return bm

def bm_rbox(sx, sy, sz, r, seg=4, axis='z', bevel2=0.0):
    """box with rounded edges parallel to axis (radius r), optional small bevel on rest"""
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1)
    bmesh.ops.scale(bm, vec=(sx, sy, sz), verts=bm.verts)
    ai = 'xyz'.index(axis)
    eds = [e for e in bm.edges if abs((e.verts[0].co - e.verts[1].co)[ai]) > 1e-6]
    dims = [sx, sy, sz]; dims.pop(ai)
    bmesh.ops.bevel(bm, geom=eds, offset=min(r, min(dims) * 0.499), segments=seg, affect='EDGES', profile=0.5, clamp_overlap=True)
    if bevel2 > 0:
        h = [sx, sy, sz][ai] / 2 - 1e-5
        eds = [e for e in bm.edges if abs(e.verts[0].co[ai]) > h and abs(e.verts[1].co[ai]) > h]
        bmesh.ops.bevel(bm, geom=eds, offset=bevel2, segments=1, affect='EDGES', profile=0.5, clamp_overlap=True)
    return bm

def bm_cyl(r1, r2, depth, seg=16, axis='z', caps=True):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=caps, cap_tris=False, segments=seg, radius1=r1, radius2=r2, depth=depth)
    if axis == 'x': bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi / 2, 3, 'Y'), verts=bm.verts)
    if axis == 'y': bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Matrix.Rotation(-math.pi / 2, 3, 'X'), verts=bm.verts)
    return bm

def bm_sphere(r, u=12, v=8):
    bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=u, v_segments=v, radius=r)
    return bm

def bm_lathe(prof, seg=16, axis='z', capb=True, capt=True, rfun=None):
    """prof: list of (r, h) bottom->top. rfun(r,h,theta)->r optional deformer."""
    bm = bmesh.new(); rings = []
    for (r, h) in prof:
        ring = []
        if r <= 1e-6:
            ring = [bm.verts.new((0, 0, h))] * seg
        else:
            for i in range(seg):
                t = 2 * math.pi * i / seg
                rr = rfun(r, h, t) if rfun else r
                ring.append(bm.verts.new((rr * math.cos(t), rr * math.sin(t), h)))
        rings.append(ring)
    for a, b in zip(rings[:-1], rings[1:]):
        for i in range(seg):
            j = (i + 1) % seg
            vs = [a[i], a[j], b[j], b[i]]
            uniq = []
            for v in vs:
                if v not in uniq: uniq.append(v)
            if len(uniq) >= 3:
                try: bm.faces.new(uniq)
                except ValueError: pass
    if capb and prof[0][0] > 1e-6:
        bm.faces.new(list(reversed(rings[0])))
    if capt and prof[-1][0] > 1e-6:
        bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if axis == 'y': bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Matrix.Rotation(-math.pi / 2, 3, 'X'), verts=bm.verts)
    if axis == 'x': bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi / 2, 3, 'Y'), verts=bm.verts)
    return bm

def bm_profile(pts, thick, bevel=0.0, plane='yz', seg=1):
    """extrude 2D polygon. plane 'yz': pts=(y,z), extruded along x (centered).
    plane 'xy': pts=(x,y) extruded along z (bottom at 0)."""
    bm = bmesh.new()
    if plane == 'yz':
        vs = [bm.verts.new((-thick / 2, p[0], p[1])) for p in pts]; d = Vector((thick, 0, 0))
    elif plane == 'xz':
        vs = [bm.verts.new((p[0], thick / 2, p[1])) for p in pts]; d = Vector((0, -thick, 0))
    else:
        vs = [bm.verts.new((p[0], p[1], 0)) for p in pts]; d = Vector((0, 0, thick))
    f = bm.faces.new(vs)
    r = bmesh.ops.extrude_face_region(bm, geom=[f])
    nv = [g for g in r['geom'] if isinstance(g, bmesh.types.BMVert)]
    bmesh.ops.translate(bm, vec=d, verts=nv)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bevel > 0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=seg, affect='EDGES', profile=0.5, clamp_overlap=True)
    # triangulate ngons properly (handles concave)
    ng = [f for f in bm.faces if len(f.verts) > 4]
    if ng: bmesh.ops.triangulate(bm, faces=ng, quad_method='BEAUTY', ngon_method='EAR_CLIP')
    return bm

def bm_torus(R, r, seg=16, rseg=8, arc=360.0, a0=0.0, caps=True):
    """torus around z axis in xy plane. arc<360 makes a bent tube."""
    bm = bmesh.new(); rings = []
    full = arc >= 359.9
    n = seg if full else seg + 1
    for i in range(n):
        t = math.radians(a0 + arc * i / seg)
        c = Vector((R * math.cos(t), R * math.sin(t), 0)); out = Vector((math.cos(t), math.sin(t), 0))
        ring = []
        for j in range(rseg):
            p = 2 * math.pi * j / rseg
            ring.append(bm.verts.new(c + out * (r * math.cos(p)) + Vector((0, 0, r * math.sin(p)))))
        rings.append(ring)
    pairs = list(zip(rings[:-1], rings[1:])) + ([(rings[-1], rings[0])] if full else [])
    for a, b in pairs:
        for j in range(rseg):
            k = (j + 1) % rseg
            bm.faces.new([a[j], b[j], b[k], a[k]])
    if not full and caps:
        bm.faces.new(rings[0]); bm.faces.new(list(reversed(rings[-1])))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm

def bm_tube(path, r, rseg=8, caps=True):
    """sweep circle along polyline path (list of xyz)"""
    bm = bmesh.new(); P = [Vector(p) for p in path]; rings = []
    for i, p in enumerate(P):
        t = (P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]).normalized()
        a = Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((1, 0, 0))
        u = t.cross(a).normalized(); v = t.cross(u)
        rr = r(i) if callable(r) else r
        rings.append([bm.verts.new(p + (u * math.cos(2 * math.pi * j / rseg) + v * math.sin(2 * math.pi * j / rseg)) * rr) for j in range(rseg)])
    for a, b in zip(rings[:-1], rings[1:]):
        for j in range(rseg):
            k = (j + 1) % rseg
            bm.faces.new([a[j], a[k], b[k], b[j]])
    if caps:
        bm.faces.new(list(reversed(rings[0]))); bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm

def bm_grid_blob(w, l, top, outline=None, nr=6, ns=28, bottom=0.0, seed=0):
    """flat food-like blob: elliptical/rounded outline, top(z) = top(x,y,rel_r) height function.
    outline(theta)->radius multiplier."""
    bm = bmesh.new(); rng = np.random.default_rng(seed)
    centre_t = bm.verts.new((0, 0, top(0, 0, 0)))
    centre_b = bm.verts.new((0, 0, bottom))
    rings_t, rings_b = [], []
    for i in range(1, nr + 1):
        rr = i / nr; rt, rb = [], []
        for j in range(ns):
            t = 2 * math.pi * j / ns
            m = outline(t) if outline else 1.0
            x = math.cos(t) * w / 2 * rr * m; y = math.sin(t) * l / 2 * rr * m
            z = top(x, y, rr)
            rt.append(bm.verts.new((x, y, z)))
            if i == nr:
                rb.append(bm.verts.new((x * 0.97, y * 0.97, bottom)))
        rings_t.append(rt)
        if rb: rings_b = rb
    for j in range(ns):
        k = (j + 1) % ns
        bm.faces.new([centre_t, rings_t[0][j], rings_t[0][k]])
    for a, b in zip(rings_t[:-1], rings_t[1:]):
        for j in range(ns):
            k = (j + 1) % ns
            bm.faces.new([a[j], b[j], b[k], a[k]])
    e = rings_t[-1]
    for j in range(ns):
        k = (j + 1) % ns
        bm.faces.new([e[j], rings_b[j], rings_b[k], e[k]])
    bm.faces.new(list(reversed(rings_b)))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm

def rrect_pts(w, h, r, seg=4, cx=0, cy=0):
    pts = []
    for (qx, qy, a0) in ((w / 2 - r, h / 2 - r, 0), (-w / 2 + r, h / 2 - r, 90), (-w / 2 + r, -h / 2 + r, 180), (w / 2 - r, -h / 2 + r, 270)):
        for i in range(seg + 1):
            a = math.radians(a0 + 90 * i / seg)
            pts.append((cx + qx + r * math.cos(a), cy + qy + r * math.sin(a)))
    return pts

def bm_rrect_plane(w, h, r, seg=4, plane='xz'):
    """flat rounded-rect face. plane 'xz' faces -Y; 'xy' faces +Z"""
    bm = bmesh.new()
    pts = rrect_pts(w, h, r, seg)
    if plane == 'xz':
        vs = [bm.verts.new((x, 0, z)) for x, z in pts]
        f = bm.faces.new(list(reversed(vs)))
    else:
        vs = [bm.verts.new((x, y, 0)) for x, y in pts]
        f = bm.faces.new(vs)
    bmesh.ops.triangulate(bm, faces=[f], ngon_method='BEAUTY')
    return bm

# ------------------------------------------------------------ assembly / export
def assemble(root_name):
    root = bpy.data.objects.new(root_name, None)
    bpy.context.scene.collection.objects.link(root)
    if 'body' not in GROUPS: group('body')
    objs = {}
    vl = bpy.context.view_layer
    order = list(GROUPS.keys())
    for g in order:
        parts = [o for o, gg in PARTS if gg == g]
        if not parts: continue
        bpy.ops.object.select_all(action='DESELECT')
        for o in parts: o.select_set(True)
        vl.objects.active = parts[0]
        if len(parts) > 1:
            bpy.ops.object.join()
        ob = vl.objects.active
        ob.name = g; ob.data.name = g
        piv = GROUPS[g]['pivot']
        ob.data.transform(Matrix.Translation(-piv))
        ob.location = piv
        objs[g] = ob
    for g, ob in objs.items():
        par = GROUPS[g]['parent']
        p = objs.get(par, root) if par else root
        ploc = GROUPS[par]['pivot'] if (par and par in objs) else Vector()
        ob.parent = p; ob.location = GROUPS[g]['pivot'] - ploc
    for (n, loc, par) in EMPTIES:
        e = bpy.data.objects.new(n, None); e.empty_display_size = 0.02
        bpy.context.scene.collection.objects.link(e)
        if par and par in objs:
            e.parent = objs[par]; e.location = loc - GROUPS[par]['pivot']
        else:
            e.parent = root; e.location = loc
    bpy.context.view_layer.update()
    return root, objs

def tri_count():
    t = 0
    for o in bpy.data.objects:
        if o.type == 'MESH':
            o.data.calc_loop_triangles(); t += len(o.data.loop_triangles)
    return t

def export(fname):
    p = f"{OUT}/{fname}.glb"
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.export_scene.gltf(filepath=p, export_format='GLB', export_yup=True, export_apply=False,
                              export_image_format='AUTO', export_cameras=False, export_lights=False,
                              export_extras=False, export_animations=False)
    return p

def set_rot(objs, g, rot):
    if g in objs:
        objs[g].rotation_euler = Euler([math.radians(r) for r in rot], 'XYZ')
        bpy.context.view_layer.update()

# ------------------------------------------------------------ software rasterizer
def render_tile(name, az=35.0, el=22.0, size=256, ss=2, fit=1.0):
    S = size * ss
    P, N, UV, M = [], [], [], []
    mnames = []
    for o in bpy.data.objects:
        if o.type != 'MESH': continue
        me = o.data; me.calc_loop_triangles()
        if not len(me.loop_triangles): continue
        W = o.matrix_world; Wn = W.to_3x3().inverted().transposed()
        co = np.array([W @ v.co for v in me.vertices])
        cn = np.array([(Wn @ Vector(n.vector)).normalized() for n in me.corner_normals])
        uvd = me.uv_layers.active.data if me.uv_layers.active else None
        uv = np.array([d.uv[:] for d in uvd]) if uvd else np.zeros((len(me.loops), 2))
        lt = me.loop_triangles
        vi = np.array([t.vertices[:] for t in lt]); li = np.array([t.loops[:] for t in lt])
        mi = np.array([t.material_index for t in lt])
        mats = [s.material.name if s.material else '' for s in o.material_slots]
        P.append(co[vi]); N.append(cn[li]); UV.append(uv[li])
        M += [mats[i] if i < len(mats) else '' for i in mi]
    if not P: return
    P = np.concatenate(P); N = np.concatenate(N); UV = np.concatenate(UV)
    a, e = math.radians(az), math.radians(el)
    f = np.array([-math.sin(a) * math.cos(e), math.cos(a) * math.cos(e), -math.sin(e)])  # camera looks along f
    # camera placed at -f*inf ; default az=0 looks along +Y (sees -Y face, the 'front')
    r = np.cross(f, [0, 0, 1]); r /= np.linalg.norm(r); u = np.cross(r, f)
    flat = P.reshape(-1, 3)
    X = flat @ r; Y = flat @ u; Z = flat @ f
    cx, cy = (X.max() + X.min()) / 2, (Y.max() + Y.min()) / 2
    ext = max(X.max() - X.min(), Y.max() - Y.min()) * 1.12 / fit
    sc = S / ext
    px = ((X - cx) * sc + S / 2).reshape(-1, 3); py = (S / 2 - (Y - cy) * sc).reshape(-1, 3); pz = Z.reshape(-1, 3)
    yy, xx = np.mgrid[0:S, 0:S]
    img = np.zeros((S, S, 3)); g = (yy / S)[..., None]
    img[:] = np.array([0.93, 0.92, 0.90]) * (1 - g) + np.array([0.78, 0.77, 0.76]) * g
    zb = np.full((S, S), np.inf)
    L1 = -f * 0.45 + u * 0.75 - r * 0.45; L1 /= np.linalg.norm(L1)
    L2 = -f * 0.3 - u * 0.2 + r * 0.9; L2 /= np.linalg.norm(L2)
    V = -f
    order = sorted(range(len(M)), key=lambda i: MINFO.get(M[i], {}).get('alpha', 1) < 1)
    for t in order:
        mi = MINFO.get(M[t], dict(col=np.array([.8, .2, .8]), rough=.5, metal=0, tex=None, emit=None, alpha=1))
        x0, x1 = int(max(0, math.floor(px[t].min()))), int(min(S - 1, math.ceil(px[t].max())))
        y0, y1 = int(max(0, math.floor(py[t].min()))), int(min(S - 1, math.ceil(py[t].max())))
        if x1 < x0 or y1 < y0: continue
        gx = xx[y0:y1 + 1, x0:x1 + 1] + 0.5; gy = yy[y0:y1 + 1, x0:x1 + 1] + 0.5
        (ax, bx, cx_), (ay, by, cy_) = px[t], py[t]
        den = (by - cy_) * (ax - cx_) + (cx_ - bx) * (ay - cy_)
        if abs(den) < 1e-9: continue
        w0 = ((by - cy_) * (gx - cx_) + (cx_ - bx) * (gy - cy_)) / den
        w1 = ((cy_ - ay) * (gx - cx_) + (ax - cx_) * (gy - cy_)) / den
        w2 = 1 - w0 - w1
        m = (w0 >= -1e-6) & (w1 >= -1e-6) & (w2 >= -1e-6)
        if not m.any(): continue
        z = w0 * pz[t, 0] + w1 * pz[t, 1] + w2 * pz[t, 2]
        zsub = zb[y0:y1 + 1, x0:x1 + 1]
        m &= z < zsub
        if not m.any(): continue
        W3 = np.stack([w0[m], w1[m], w2[m]], 1)
        n = W3 @ N[t]; n /= (np.linalg.norm(n, axis=1, keepdims=True) + 1e-9)
        fn = np.cross(P[t, 1] - P[t, 0], P[t, 2] - P[t, 0])
        flip = (n @ V) < 0
        n[flip] *= -1
        if mi['tex'] and mi['tex'] in TEXA:
            T = TEXA[mi['tex']]; th, tw = T.shape[:2]
            uv = W3 @ UV[t]
            ti = ((1 - uv[:, 1]) * th).astype(int) % th; tj = (uv[:, 0] * tw).astype(int) % tw
            base = T[ti, tj, :3]
        else:
            base = np.broadcast_to(mi['col'], (len(n), 3))
        d1 = np.clip(n @ L1, 0, 1)[:, None]; d2 = np.clip(n @ L2, 0, 1)[:, None]
        H = (L1 + V); H /= np.linalg.norm(H)
        shin = 8 + (1 - mi['rough']) * 80
        sp = (np.clip(n @ H, 0, 1) ** shin)[:, None] * (1 - mi['rough']) * 0.9
        if mi['metal'] > 0.5:
            refl = 2 * (n @ V)[:, None] * n - V
            env = 0.35 + 0.65 * np.clip(refl @ u * 0.5 + 0.5, 0, 1)[:, None]
            c = base * (0.18 + 0.35 * d1 + 0.75 * env) + sp * (0.6 + 0.4 * base)
        else:
            c = base * (0.36 + 0.66 * d1 + 0.22 * d2) + sp * 0.6
        if mi['emit'] is not None:
            c = base * 1.0 if isinstance(mi['emit'], str) else c + mi['emit']
        sub = img[y0:y1 + 1, x0:x1 + 1]
        if mi['alpha'] < 1:
            sub[m] = sub[m] * (1 - mi['alpha']) + np.clip(c, 0, 1) * mi['alpha'] + sp * 0.5
        else:
            sub[m] = c
            zsub[m] = z[m]
    img = np.clip(img, 0, 1)
    img = img.reshape(size, ss, size, ss, 3).mean((1, 3))
    im = bpy.data.images.new("tile_" + name, size, size)
    a4 = np.ones((size, size, 4)); a4[..., :3] = img
    im.pixels.foreach_set(np.flipud(a4).astype(np.float32).ravel())
    im.filepath_raw = f"{TILES}/{name}.png"; im.file_format = 'PNG'; im.save()
    bpy.data.images.remove(im)

# ------------------------------------------------------------ report
REPORT_PATH = OUT + "/items_report.json"
def report(entry):
    data = {}
    if os.path.exists(REPORT_PATH):
        data = json.load(open(REPORT_PATH))
    data[entry['file']] = entry
    json.dump(data, open(REPORT_PATH, 'w'), indent=1, ensure_ascii=False)

def finish(fname, category, root_objs, anim, grip=None, notes="", view=(35, 22), extra=None, pose=None):
    """export + render + report. anim: list of animatable node names. pose(objs) applied for render only"""
    root, objs = root_objs
    for n in anim:
        if n not in objs and not any(e[0] == n for e in EMPTIES):
            print("WARN missing anim node", fname, n)
    p = export(fname)
    tris = tri_count()
    if pose: pose(objs)
    render_tile(fname, *view)
    ent = dict(file=os.path.basename(p), category=category, tris=tris, animatable_nodes=anim,
               nodes=sorted(o.name for o in bpy.data.objects),
               bytes=os.path.getsize(p))
    if grip is not None:
        ent['hand_grip_offset_godot'] = grip
    if notes: ent['notes'] = notes
    if extra: ent.update(extra)
    report(ent)
    print(f"ITEM {fname} tris={tris} kb={ent['bytes']//1024}")
    return ent

def godot_vec(v):
    """blender xyz -> godot xyz (y-up, -z forward)"""
    return [round(v[0], 4), round(v[2], 4), round(-v[1], 4)]

def matidx(bm, fn):
    for f in bm.faces: f.material_index = fn(f)
    return bm
