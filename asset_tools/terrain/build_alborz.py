"""Alborz range north of the city (v0.11): fractal ridge noise + hydraulic droplet erosion
(after Hans Theobald Beyer's particle erosion), then displaced into a mesh with vertex colours
by slope/height (rock, scree, dry grass foothills, snow on the high ridges). Exported to
game/assets/v3/buildings/alborz.glb.  Run:  blender -b --python build_alborz.py [-- out_dir]
Reference: photos of Tochal / the Alborz wall seen from Tehran - long east-west ridge, sharp
gullies cut down the south face, snow above ~3000 m, brown bare foothills."""
import sys, os, math
import numpy as np
import bpy

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../game/assets/v3/buildings")
NX, NZ = 384, 128            # grid
SX, SZ = 3000.0, 700.0      # metres east-west, north-south
rng = np.random.default_rng(1392)

def value_noise(nx, nz, cells, seed):
    r = np.random.default_rng(seed)
    g = r.random((cells[1] + 3, cells[0] + 3))
    xs = np.linspace(0, cells[0], nx); zs = np.linspace(0, cells[1], nz)
    xi = xs.astype(int); zi = zs.astype(int)
    xf = xs - xi; zf = zs - zi
    xf = xf * xf * (3 - 2 * xf); zf = zf * zf * (3 - 2 * zf)
    a = g[zi][:, xi]; b = g[zi][:, xi + 1]; c = g[zi + 1][:, xi]; d = g[zi + 1][:, xi + 1]
    top = a + (b - a) * xf[None, :]; bot = c + (d - c) * xf[None, :]
    return top + (bot - top) * zf[:, None]

# ---- base height: a ridge line that wanders, ridged multifractal on top
h = np.zeros((NZ, NX))
amp, tot = 1.0, 0.0
for o in range(7):
    n = value_noise(NX, NZ, (int(6 * 2 ** o), int(2 * 2 ** o)), 100 + o)
    ridge = 1.0 - np.abs(n * 2 - 1)
    h += ridge ** 2 * amp
    tot += amp; amp *= 0.5
h /= tot
z01 = np.linspace(0, 1, NZ)[:, None]           # 0 = south (city side), 1 = north
x01 = np.linspace(0, 1, NX)[None, :]
ridge_z = 0.62 + 0.08 * np.sin(x01 * 7.1) + 0.04 * np.sin(x01 * 19.0)
mass = np.exp(-((z01 - ridge_z) / 0.28) ** 2)  # the main wall
mass *= 0.75 + 0.25 * np.sin(x01 * math.pi) ** 0.5
foot = np.clip((z01 - 0.05) / 0.35, 0, 1) ** 1.5 * 0.18
h = (h * 0.55 + 0.45) * mass + foot
h *= 1.0 + 0.35 * np.exp(-((x01 - 0.42) / 0.07) ** 2) * np.exp(-((z01 - ridge_z) / 0.2) ** 2)   # Tochal peak
h = h / h.max()

# ---- hydraulic erosion (droplets)
def erode(H, drops=60000, life=34, inertia=0.05, cap=4.0, min_slope=0.01, erosion=0.3, deposit=0.3, evap=0.02, radius=2):
    H = H.copy()
    nz, nx = H.shape
    def grad(px, pz):
        ix, iz = int(px), int(pz); fx, fz = px - ix, pz - iz
        a, b, c, d = H[iz, ix], H[iz, ix + 1], H[iz + 1, ix], H[iz + 1, ix + 1]
        gx = (b - a) * (1 - fz) + (d - c) * fz
        gz = (c - a) * (1 - fx) + (d - b) * fx
        hh = a * (1 - fx) * (1 - fz) + b * fx * (1 - fz) + c * (1 - fx) * fz + d * fx * fz
        return gx, gz, hh
    offs = [(dx, dz, max(0.0, radius - math.hypot(dx, dz))) for dx in range(-radius, radius + 1) for dz in range(-radius, radius + 1)]
    offs = [o for o in offs if o[2] > 0]
    wsum = sum(o[2] for o in offs)
    for _ in range(drops):
        px = rng.uniform(1, nx - 3); pz = rng.uniform(1, nz - 3)
        dx = dz = 0.0; speed = 1.0; water = 1.0; sed = 0.0
        for _ in range(life):
            ix, iz = int(px), int(pz); fx, fz = px - ix, pz - iz
            gx, gz, hh = grad(px, pz)
            dx = dx * inertia - gx * (1 - inertia); dz = dz * inertia - gz * (1 - inertia)
            l = math.hypot(dx, dz)
            if l < 1e-9:
                break
            dx /= l; dz /= l
            px += dx; pz += dz
            if px < 1 or px >= nx - 2 or pz < 1 or pz >= nz - 2:
                break
            nh = grad(px, pz)[2]
            dh = nh - hh
            c = max(-dh, min_slope) * speed * water * cap
            if sed > c or dh > 0:
                amt = min(dh, sed) if dh > 0 else (sed - c) * deposit
                sed -= amt
                H[iz, ix] += amt * (1 - fx) * (1 - fz); H[iz, ix + 1] += amt * fx * (1 - fz)
                H[iz + 1, ix] += amt * (1 - fx) * fz; H[iz + 1, ix + 1] += amt * fx * fz
            else:
                amt = min((c - sed) * erosion, -dh)
                for ox, oz, w in offs:
                    xx, zz = ix + ox, iz + oz
                    if 0 <= xx < nx and 0 <= zz < nz:
                        e = amt * w / wsum
                        H[zz, xx] -= e
                sed += amt
            speed = math.sqrt(max(speed * speed + dh * 0.5, 0.0))
            water *= (1 - evap)
    return H

H = erode(h * 60.0) / 60.0
# keep the south edge low and flat so it sits behind the city haze
H *= np.clip(z01 / 0.1, 0, 1)
HMAX = 700.0
Y = H * HMAX

# ---- mesh + vertex colours
xs = np.linspace(-SX / 2, SX / 2, NX); zs = np.linspace(0, SZ, NZ)
gzz, gxx = np.gradient(Y, SZ / (NZ - 1), SX / (NX - 1))
slope = np.sqrt(gxx ** 2 + gzz ** 2)
rock = np.array([0.43, 0.39, 0.35]); scree = np.array([0.58, 0.52, 0.45]); grass = np.array([0.55, 0.48, 0.32])
snow = np.array([0.93, 0.94, 0.97]); dark = np.array([0.3, 0.27, 0.25])
cn = value_noise(NX, NZ, (60, 20), 7)[..., None]
col = grass[None, None, :] * np.ones((NZ, NX, 1))
t_scree = np.clip((Y / HMAX - 0.12) / 0.15, 0, 1)[..., None]
col = col * (1 - t_scree) + scree * t_scree
t_rock = np.clip((slope - 0.55) / 0.5, 0, 1)[..., None]
col = col * (1 - t_rock) + rock * t_rock
gully = np.clip((h - H) * 40.0, 0, 1)[..., None]           # eroded channels a bit darker
col = col * (1 - gully * 0.5) + dark * gully * 0.5
snowline = 0.58 + 0.06 * (cn[..., 0] - 0.5)
t_snow = np.clip((Y / HMAX - snowline) / 0.08, 0, 1) * np.clip(1.2 - slope, 0, 1)
col = col * (1 - t_snow[..., None]) + snow * t_snow[..., None]
col *= (0.9 + 0.2 * cn)

verts = [(float(xs[i]), float(zs[j]), float(Y[j, i])) for j in range(NZ) for i in range(NX)]   # Blender +y = north (Godot -z)
faces = []
for j in range(NZ - 1):
    for i in range(NX - 1):
        a = j * NX + i
        faces.append((a, a + NX, a + NX + 1, a + 1))
bpy.ops.wm.read_factory_settings(use_empty=True)
me = bpy.data.meshes.new("alborz")
me.from_pydata(verts, [], faces)
me.update()
ca = me.color_attributes.new("Col", 'FLOAT_COLOR', 'POINT')
flat = col.reshape(-1, 3)
ca.data.foreach_set("color", np.concatenate([flat, np.ones((flat.shape[0], 1))], 1).ravel().astype(np.float32))
for p in me.polygons:
    p.use_smooth = True
ob = bpy.data.objects.new("alborz", me)
bpy.context.scene.collection.objects.link(ob)
m = bpy.data.materials.new("alborz_rock")
m.use_nodes = True
bsdf = m.node_tree.nodes["Principled BSDF"]
vc = m.node_tree.nodes.new("ShaderNodeVertexColor"); vc.layer_name = "Col"
m.node_tree.links.new(vc.outputs["Color"], bsdf.inputs["Base Color"])
bsdf.inputs["Roughness"].default_value = 0.95
me.materials.append(m)
os.makedirs(OUT, exist_ok=True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "alborz.glb"), export_format='GLB', use_selection=False, export_apply=True)
print("DONE alborz", NX * NZ, "verts, relief", round(float(Y.max()), 1))
