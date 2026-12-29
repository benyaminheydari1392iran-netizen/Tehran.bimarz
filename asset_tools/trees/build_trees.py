"""Street trees for Tehran (v0.11): the chenar (oriental plane, Platanus orientalis) that lines Vali-Asr
and every old Tehran street - pale mottled bark that peels in olive/grey/cream patches, a straight
trunk forking at ~3 m into upward limbs, a broad dome of large 5-lobed leaves. Built procedurally:
recursive tapered limbs + leaf cards (alpha-clipped atlas of drawn chenar leaves).
Output: game/assets/v3/buildings/tree_chenar.glb (+ tree_chenar_b.glb variant).
Run: blender -b --factory-startup --python asset_tools/trees/build_trees.py"""
import os, math, random
import numpy as np
import bpy, bmesh
from mathutils import Vector, Matrix
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../game/assets/v3/buildings")

def img(name, arr, alpha=False):
    h, w = arr.shape[:2]
    im = bpy.data.images.new(name, w, h, alpha=alpha)
    a = np.ones((h, w, 4), np.float32)
    a[..., :arr.shape[2]] = arr
    im.pixels.foreach_set(a[::-1].ravel())
    im.pack()
    return im

def bark_tex(n=256, seed=3):
    r = np.random.default_rng(seed)
    base = np.ones((n, n, 3)) * np.array([0.72, 0.70, 0.60])
    yy, xx = np.mgrid[0:n, 0:n]
    cols = [np.array(c) for c in ([0.55, 0.56, 0.42], [0.82, 0.80, 0.68], [0.5, 0.5, 0.48], [0.66, 0.62, 0.5])]
    for _ in range(70):                          # peeling patches
        cx, cy = r.integers(0, n, 2); rx, ry = r.integers(8, 34), r.integers(14, 50)
        d = ((np.minimum(abs(xx - cx), n - abs(xx - cx)) / rx) ** 2 + ((yy - cy) / ry) ** 2)
        base[d < 1] = cols[r.integers(0, 4)] * r.uniform(0.92, 1.05)
    base *= 0.9 + 0.1 * r.random((n, n, 1))
    return base

def leaf_atlas(n=512, seed=5):
    """4x4 atlas of chenar leaves: palmate, 5 pointed lobes, a little colour variety."""
    r = np.random.default_rng(seed)
    a = np.zeros((n, n, 4), np.float32)
    cell = n // 4
    yy, xx = np.mgrid[0:cell, 0:cell] / cell - 0.5
    for i in range(4):
        for j in range(4):
            ang = np.arctan2(xx, -yy + 0.18)
            rad = np.hypot(xx, yy - 0.18)
            lobes = 0.30 + 0.13 * np.cos(5 * ang) ** 3 * (np.abs(ang) < 2.4)
            leaf = (rad < lobes) & (yy < 0.42)
            stem = (np.abs(xx) < 0.012) & (yy > 0.3) & (yy < 0.48)
            m = leaf | stem
            g = np.array([0.22, 0.38, 0.12]) * r.uniform(0.8, 1.2) + np.array([0.05, 0.05, 0]) * r.random()
            vein = (np.abs(np.sin(ang * 5 + 1.57)) < 0.06) & leaf
            col = np.zeros((cell, cell, 4))
            col[..., :3] = g * (0.85 + 0.25 * (0.5 - rad)) [..., None] if False else g
            col[vein, :3] = g * 1.35
            col[..., 3] = m
            a[j * cell:(j + 1) * cell, i * cell:(i + 1) * cell] = col
    return a

def material(name, image, clip=False, rough=0.8):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    b = nt.nodes["Principled BSDF"]
    t = nt.nodes.new("ShaderNodeTexImage"); t.image = image
    nt.links.new(t.outputs["Color"], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = rough
    if clip:
        nt.links.new(t.outputs["Alpha"], b.inputs["Alpha"])
        m.blend_method = "CLIP"
        m.alpha_threshold = 0.5
        m.use_backface_culling = False
    return m

def build(seed, name, height=9.0):
    random.seed(seed)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UV")
    mat_idx = {"bark": 0, "leaf": 1}
    leaves = []

    def limb(p0, d, length, r0, r1, depth):
        seg = 7 if depth < 2 else 5
        p1 = p0 + d * length
        z = d.normalized()
        x = z.orthogonal().normalized(); y = z.cross(x)
        rings = []
        for k, (p, rr) in enumerate(((p0, r0), (p1, r1))):
            ring = [bm.verts.new(p + (x * math.cos(a) + y * math.sin(a)) * rr) for a in [i * 2 * math.pi / seg for i in range(seg)]]
            rings.append(ring)
        for i in range(seg):
            f = bm.faces.new((rings[0][i], rings[0][(i + 1) % seg], rings[1][(i + 1) % seg], rings[1][i]))
            f.material_index = 0
            for li, (u, v) in zip(f.loops, ((i / seg, 0), ((i + 1) / seg, 0), ((i + 1) / seg, length / 1.5), (i / seg, length / 1.5))):
                li[uv].uv = (u, v)
        if depth >= 4 or r1 < 0.018:
            leaves.append(p1)
            return
        n = 2 if depth == 0 else random.choice((2, 3))
        for b in range(n):
            ang = random.uniform(0, 2 * math.pi) + b * 2 * math.pi / n
            tilt = random.uniform(0.35, 0.75) if depth == 0 else random.uniform(0.4, 0.9)
            nd = (z * math.cos(tilt) + (x * math.cos(ang) + y * math.sin(ang)) * math.sin(tilt)).normalized()
            nd = (nd + Vector((0, 0, 0.25))).normalized()
            limb(p1, nd, length * random.uniform(0.62, 0.78), r1, r1 * 0.62, depth + 1)
            if depth >= 1:
                leaves.append(p1 + nd * length * 0.4)

    trunk_h = height * 0.34
    limb(Vector((0, 0, 0)), Vector((random.uniform(-0.04, 0.04), random.uniform(-0.04, 0.04), 1)).normalized(), trunk_h, 0.24, 0.17, 0)
    # leaf cards: crossed quads in clusters around every twig end
    for c in leaves:
        for _ in range(14):
            p = c + Vector((random.gauss(0, 0.7), random.gauss(0, 0.7), random.gauss(0.15, 0.45)))
            s = random.uniform(0.55, 0.85)
            rot = Matrix.Rotation(random.uniform(0, 6.28), 3, 'Z') @ Matrix.Rotation(random.uniform(-1.2, 1.2), 3, 'X')
            i, j = random.randrange(4), random.randrange(4)
            u0, v0 = i / 4, j / 4
            corners = [rot @ Vector(v) * s for v in ((-0.5, 0, -0.5), (0.5, 0, -0.5), (0.5, 0, 0.5), (-0.5, 0, 0.5))]
            vs = [bm.verts.new(p + q) for q in corners]
            f = bm.faces.new(vs)
            f.material_index = 1
            for li, (u, v) in zip(f.loops, ((u0, 1 - v0 - 0.25), (u0 + 0.25, 1 - v0 - 0.25), (u0 + 0.25, 1 - v0), (u0, 1 - v0))):
                li[uv].uv = (u, v)
    me = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(me); bm.free()
    for p in me.polygons:
        p.use_smooth = p.material_index == 0
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    me.materials.append(material("bark", img("bark_tex", bark_tex(seed=seed)), rough=0.9))
    me.materials.append(material("leaf", img("leaf_tex", leaf_atlas(seed=seed), alpha=True), clip=True, rough=0.7))
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format='GLB', export_apply=True)
    print("TREE", name, len(me.polygons), "faces")

build(11, "tree_chenar", 9.5)
build(29, "tree_chenar_b", 8.0)
print("DONE trees")
