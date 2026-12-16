# Numpy software rasterizer for headless previews (EEVEE/Workbench cannot start here).
# Orthographic, z-buffered, Lambert+Blinn, alpha-blended glass, atlas texture lookup.
import bpy, math
import numpy as np
from mathutils import Vector

_TEX = {}

def _srgb(c):
    c = np.clip(np.array(c[:3], float), 0, 1)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * np.power(c, 1 / 2.4) - 0.055)

def _img_arr(img):
    if img.name not in _TEX:
        w, h = img.size
        a = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)
        a = np.flipud(a)[..., :3]
        if img.colorspace_settings.name != "Non-Color" and img.file_format != "PNG":
            pass
        _TEX[img.name] = a
    return _TEX[img.name]

def mat_info(m):
    d = dict(col=np.array([.8, .8, .8]), rough=.5, metal=0., tex=None, emit=None, alpha=1.)
    if m is None or not m.use_nodes:
        return d
    b = m.node_tree.nodes.get("Principled BSDF")
    if b is None:
        return d
    d["col"] = _srgb(b.inputs["Base Color"].default_value)
    d["rough"] = b.inputs["Roughness"].default_value
    d["metal"] = b.inputs["Metallic"].default_value
    d["alpha"] = b.inputs["Alpha"].default_value
    if b.inputs["Emission Strength"].default_value > 0.01:
        e = b.inputs["Emission Color"].default_value
        if max(e[:3]) > 0.01:
            d["emit"] = _srgb(e)
    for n in m.node_tree.nodes:
        if n.type == "TEX_IMAGE" and n.image:
            d["tex"] = _img_arr(n.image)
    return d

def render(objs, view_dir, W=320, H=240, ss=2, fit=1.0, bg=((0.86, 0.87, 0.89), (0.62, 0.64, 0.66))):
    """view_dir: direction FROM the model TOWARD the camera (Blender coords)."""
    dg = bpy.context.evaluated_depsgraph_get()
    P, N, UV, MI = [], [], [], []
    infos = []
    for o in objs:
        if o.type != "MESH":
            continue
        oe = o.evaluated_get(dg)
        me = oe.to_mesh()
        me.calc_loop_triangles()
        if len(me.loop_triangles) == 0:
            oe.to_mesh_clear(); continue
        Mw = o.matrix_world
        Mn = Mw.to_3x3().inverted().transposed()
        co = np.array([Mw @ v.co for v in me.vertices])
        cn = np.array([(Mn @ Vector(n.vector)).normalized() for n in me.corner_normals])
        uvd = me.uv_layers.active.data if me.uv_layers.active else None
        uv = np.array([d.uv[:] for d in uvd]) if uvd else np.zeros((len(me.loops), 2))
        lt = me.loop_triangles
        vi = np.array([t.vertices[:] for t in lt]); li = np.array([t.loops[:] for t in lt])
        mi = np.array([t.material_index for t in lt])
        base = len(infos)
        slots = [mat_info(s.material) for s in oe.material_slots] or [mat_info(None)]
        infos += slots
        P.append(co[vi]); N.append(cn[li]); UV.append(uv[li])
        MI.append(np.clip(mi, 0, len(slots) - 1) + base)
        oe.to_mesh_clear()
    P = np.concatenate(P); N = np.concatenate(N); UV = np.concatenate(UV); MI = np.concatenate(MI)
    V = np.array(view_dir, float); V /= np.linalg.norm(V)
    f = -V
    r = np.cross(f, [0, 0, 1]); r /= np.linalg.norm(r); u = np.cross(r, f)
    flat = P.reshape(-1, 3)
    X = flat @ r; Y = flat @ u; Z = flat @ f
    SW, SH = W * ss, H * ss
    cx, cy = (X.max() + X.min()) / 2, (Y.max() + Y.min()) / 2
    sc = min(SW / (X.max() - X.min()), SH / (Y.max() - Y.min())) * 0.90 * fit
    px = ((X - cx) * sc + SW / 2).reshape(-1, 3)
    py = (SH / 2 - (Y - cy) * sc).reshape(-1, 3)
    pz = Z.reshape(-1, 3)
    yy, xx = np.mgrid[0:SH, 0:SW]
    g = (yy / SH)[..., None]
    img = np.array(bg[0]) * (1 - g) + np.array(bg[1]) * g
    zb = np.full((SH, SW), np.inf)
    L1 = np.array([0.35, -0.45, 0.82]); L1 /= np.linalg.norm(L1)
    L2 = np.array([-0.6, 0.5, 0.3]); L2 /= np.linalg.norm(L2)
    Hh = L1 + V; Hh /= np.linalg.norm(Hh)
    trans = np.array([infos[m]["alpha"] < 1 for m in MI])
    order = list(np.where(~trans)[0])
    tz = pz.mean(1)
    tr = np.where(trans)[0]
    order += list(tr[np.argsort(-tz[tr])])          # far to near
    for t in order:
        mi = infos[MI[t]]
        x0, x1 = int(max(0, math.floor(px[t].min()))), int(min(SW - 1, math.ceil(px[t].max())))
        y0, y1 = int(max(0, math.floor(py[t].min()))), int(min(SH - 1, math.ceil(py[t].max())))
        if x1 < x0 or y1 < y0:
            continue
        gx = xx[y0:y1 + 1, x0:x1 + 1] + 0.5; gy = yy[y0:y1 + 1, x0:x1 + 1] + 0.5
        (ax, bx, cx_), (ay, by, cy_) = px[t], py[t]
        den = (by - cy_) * (ax - cx_) + (cx_ - bx) * (ay - cy_)
        if abs(den) < 1e-9:
            continue
        w0 = ((by - cy_) * (gx - cx_) + (cx_ - bx) * (gy - cy_)) / den
        w1 = ((cy_ - ay) * (gx - cx_) + (ax - cx_) * (gy - cy_)) / den
        w2 = 1 - w0 - w1
        m = (w0 >= -1e-6) & (w1 >= -1e-6) & (w2 >= -1e-6)
        if not m.any():
            continue
        z = w0 * pz[t, 0] + w1 * pz[t, 1] + w2 * pz[t, 2]
        zsub = zb[y0:y1 + 1, x0:x1 + 1]
        m &= z < zsub - 1e-5
        if not m.any():
            continue
        W3 = np.stack([w0[m], w1[m], w2[m]], 1)
        n = W3 @ N[t]; n /= (np.linalg.norm(n, axis=1, keepdims=True) + 1e-9)
        n[(n @ V) < 0] *= -1
        if mi["tex"] is not None:
            T = mi["tex"]; th, tw = T.shape[:2]
            uv = W3 @ UV[t]
            ti = ((1 - uv[:, 1]) * th).astype(int) % th; tj = (uv[:, 0] * tw).astype(int) % tw
            base = T[ti, tj, :3] * mi["col"]
        else:
            base = np.broadcast_to(mi["col"], (len(n), 3))
        d1 = np.clip(n @ L1, 0, 1)[:, None]; d2 = np.clip(n @ L2, 0, 1)[:, None]
        shin = 6 + (1 - mi["rough"]) * 90
        sp = (np.clip(n @ Hh, 0, 1) ** shin)[:, None] * (1 - mi["rough"]) * 0.8
        if mi["metal"] > 0.5:
            refl = 2 * (n @ V)[:, None] * n - V
            env = 0.3 + 0.7 * np.clip(refl[:, 2:3] * 0.5 + 0.5, 0, 1)
            c = base * (0.2 + 0.3 * d1 + 0.6 * env) + sp
        else:
            c = base * (0.30 + 0.62 * d1 + 0.20 * d2) + sp * 0.7
        if mi["emit"] is not None:
            c = base * 0.4 + mi["emit"] * 0.75
        sub = img[y0:y1 + 1, x0:x1 + 1]
        if mi["alpha"] < 1:
            a = mi["alpha"]
            sub[m] = sub[m] * (1 - a) + np.clip(c, 0, 1) * a + sp * 0.6
        else:
            sub[m] = c
            zsub[m] = z[m]
    img = np.clip(img, 0, 1)
    img = img.reshape(H, ss, W, ss, 3).mean((1, 3))
    return img

def save_png(arr, path):
    h, w = arr.shape[:2]
    im = bpy.data.images.new("tile_tmp", w, h)
    a4 = np.ones((h, w, 4)); a4[..., :3] = arr
    im.pixels.foreach_set(np.flipud(a4).astype(np.float32).ravel())
    im.filepath_raw = path; im.file_format = "PNG"; im.save()
    bpy.data.images.remove(im)
