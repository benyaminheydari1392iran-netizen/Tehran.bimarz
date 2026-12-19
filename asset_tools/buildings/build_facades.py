# Tehran Bi-Marz — modular apartment facade bays (Blender 4.3, headless).
#
#   blender -b --factory-startup --python asset_tools/buildings/build_facades.py
#
# Modelled from photos of real Tehran residential facades:
#   * "nama-ye romi" (Roman-style) travertine: arched windows with a keystone, pilasters with
#     capitals, a projecting floor cornice, baluster balconies, a heavy crown cornice on top.
#     (reference: travertine Abbasabad facades, sangevazin.com gallery)
#   * 1970s-80s Tehran brick apartment: long thin "ajor" brick, flat concrete lintel and sill,
#     dark steel window frame, a soldier-course band per floor.
# Every bay is 3.0 m wide x 3.1 m tall (one floor, one window) so city.gd can tile it with a
# MultiMesh over any generic building. Facade plane y = 0, protrusions toward -Y (Godot +Z).
#
# Output ($TB_OUT, default game/assets/v3/buildings):
#   facade_romi_win.glb  facade_romi_balc.glb  facade_romi_crown.glb  facade_brick_win.glb
import os, sys, math
HERE = os.path.dirname(os.path.abspath(__file__))
_argv = sys.argv
sys.argv = [_argv[0], "--", "none"]
exec(open(os.path.join(HERE, "build_buildings.py")).read().replace('print("DONE")', ''))
sys.argv = _argv

BW, BH = 3.0, 3.1

def mats():
    return {
        "trav": mat("trav", img=image("trav", tex_stone(512, '#E6D8BD', 21, rows=8, cols=3)), rough=0.75),
        "trav_d": mat("trav_d", color=hexc('#CDBE9F'), rough=0.7),
        "white": mat("white", color=hexc('#F2ECDF'), rough=0.6),
        "glass": mat("glass", img=image("glass", tex_glass()), rough=0.12, metal=0.4),
        "frame": mat("frame", color=hexc('#3A3D40'), rough=0.5, metal=0.5),
        "brick": mat("brick", img=image("brick", tex_brick(512, '#B9774A', '#DCC9A6', rows=24, cols=6, seed=4)), rough=0.85),
        "conc": mat("conc", color=hexc('#BDB6A8'), rough=0.9),
    }

def round_arch(cx, w, spring, n=10):
    r = w / 2
    return [(cx - r * math.cos(math.pi * i / n), spring + r * math.sin(math.pi * i / n)) for i in range(n + 1)]

def wall_with_opening(mb, m, outline, y=0.0, tile=1.5):
    """Wall panel covering the bay minus a window opening.
    outline: left jamb bottom -> ... -> right jamb bottom (x, z), convex top."""
    x0, x1 = -BW / 2, BW / 2
    lx, sill = outline[0]
    rx = outline[-1][0]
    # below sill
    mb.face([(x0, y, 0), (x1, y, 0), (x1, y, sill), (x0, y, sill)], m, tile)
    # left / right of opening (full height)
    mb.face([(x0, y, sill), (lx, y, sill), (lx, y, BH), (x0, y, BH)], m, tile)
    mb.face([(rx, y, sill), (x1, y, sill), (x1, y, BH), (rx, y, BH)], m, tile)
    # above the opening: strip quads from each outline segment up to the top edge
    for (ax, az), (bx, bz) in zip(outline[1:-2], outline[2:-1]):
        mb.face([(ax, y, az), (bx, y, bz), (bx, y, BH), (ax, y, BH)], m, tile)
    # jamb tops to first/last outline points (between straight jamb and arch spring)
    a = outline[1]; b = outline[-2]
    if a[0] > lx + 1e-4:
        mb.face([(lx, y, a[1]), (a[0], y, a[1]), (a[0], y, BH), (lx, y, BH)], m, tile)
    if b[0] < rx - 1e-4:
        mb.face([(b[0], y, b[1]), (rx, y, b[1]), (rx, y, BH), (b[0], y, BH)], m, tile)

def reveal(mb, outline, depth, m, tile=1.0):
    """Side faces of the opening from the facade (y=0) back to y=depth."""
    for (ax, az), (bx, bz) in zip(outline[:-1], outline[1:]):
        mb.face([(ax, 0, az), (ax, depth, az), (bx, depth, bz), (bx, 0, bz)], m, tile)

def glass_fill(mb, outline, y, m):
    pts = [(x, y, z) for x, z in outline]
    mb.face(pts[::-1], m, tile=1.0)

def romi_bay(balcony):
    M = mats()
    mb = MB("romi_balc" if balcony else "romi_win")
    ow, sill, spring = 1.3, 0.95 if not balcony else 0.12, 2.15
    arch = round_arch(0.0, ow, spring, 10)
    outline = [(-ow / 2, sill)] + arch + [(ow / 2, sill)]
    wall_with_opening(mb, M["trav"], outline)
    reveal(mb, outline, 0.2, M["trav_d"])
    glass_fill(mb, [(x, z) for x, z in outline], 0.2, M["glass"])
    # glazing bars: mullion + transom at the arch spring
    mb.box((0, 0.17, (sill + spring + ow / 2) / 2), (0.05, 0.05, spring + ow / 2 - sill), M["white"])
    mb.box((0, 0.17, spring), (ow, 0.05, 0.05), M["white"])
    # arch moulding (archivolt) + keystone
    for (ax, az), (bx, bz) in zip(arch[:-1], arch[1:]):
        nx, nz = (ax + bx) / 2, (az + bz) / 2
        d = math.hypot(nx, nz - spring) or 1
        ox, oz = nx / d * 0.12, (nz - spring) / d * 0.12
        mb.face([(ax, -0.06, az), (bx, -0.06, bz), (bx + ox, -0.06, bz + oz), (ax + ox, -0.06, az + oz)], M["white"])
    mb.box((0, -0.07, spring + ow / 2 + 0.1), (0.22, 0.14, 0.3), M["trav_d"])
    # pilasters with base + capital
    for s in (-1, 1):
        x = s * (BW / 2 - 0.14)
        mb.box((x, -0.06, BH / 2), (0.22, 0.12, BH - 0.2), M["trav_d"], skip=('back',))
        mb.box((x, -0.09, BH - 0.22), (0.32, 0.18, 0.2), M["white"], skip=('back',))
        mb.box((x, -0.09, 0.32), (0.3, 0.18, 0.2), M["white"], skip=('back',))
    # floor cornice (two steps) at the bottom of the bay
    mb.box((0, -0.12, 0.1), (BW, 0.24, 0.2), M["white"], skip=('back',))
    mb.box((0, -0.2, 0.2), (BW, 0.4, 0.08), M["trav_d"], skip=('back',))
    if balcony:
        # bellied balcony slab + baluster rail
        D = 0.62
        mb.box((0, -D / 2 - 0.05, 0.12), (2.1, D, 0.16), M["trav_d"])
        for i in range(9):
            x = -0.88 + i * 0.22
            mb.box((x, -D + 0.04, 0.42), (0.09, 0.09, 0.44), M["white"])
            mb.box((x, -D + 0.04, 0.38), (0.13, 0.13, 0.14), M["white"])
        for s in (-1, 1):
            mb.box((s * 1.0, -D / 2 - 0.02, 0.48), (0.14, D, 0.62), M["white"])
        mb.box((0, -D + 0.04, 0.82), (2.14, 0.16, 0.08), M["white"])
        for s in (-1, 1):
            for i in range(2):
                mb.box((s * 1.0, -0.15 - i * 0.22, 0.42), (0.09, 0.09, 0.44), M["white"])
    else:
        mb.box((0, -0.06, sill - 0.04), (ow + 0.3, 0.14, 0.1), M["white"])
    return mb.obj()

def romi_crown():
    M = mats()
    mb = MB("romi_crown")
    # heavy crown cornice + parapet with a shallow arched crest in the middle
    mb.box((0, -0.1, 0.2), (BW, 0.2, 0.4), M["trav"])
    mb.box((0, -0.3, 0.48), (BW, 0.6, 0.16), M["white"])
    mb.box((0, -0.18, 0.62), (BW, 0.36, 0.12), M["trav_d"])
    mb.box((0, -0.05, 0.95), (BW, 0.1, 0.55), M["trav"])
    crest = round_arch(0.0, 1.6, 1.15, 8)
    for (ax, az), (bx, bz) in zip(crest[:-1], crest[1:]):
        mb.face([(ax, -0.1, 1.15), (bx, -0.1, 1.15), (bx, -0.1, bz), (ax, -0.1, az)], M["trav"])
        mb.face([(ax, -0.1, az), (bx, -0.1, bz), (bx, 0.0, bz), (ax, 0.0, az)], M["white"])
    mb.box((0, -0.12, 1.4), (0.36, 0.06, 0.36), M["white"])   # rosette disc stand-in
    return mb.obj()

def brick_bay():
    M = mats()
    mb = MB("brick_win")
    ow, sill, top = 1.6, 0.9, 2.55
    outline = [(-ow / 2, sill), (-ow / 2, top), (ow / 2, top), (ow / 2, sill)]
    wall_with_opening(mb, M["brick"], outline, tile=1.2)
    reveal(mb, outline, 0.16, M["brick"], tile=1.2)
    glass_fill(mb, outline, 0.16, M["glass"])
    # steel frame: outer + centre mullion + upper fanlight transom
    for (x, z, sx, sz) in [(0, sill + 0.03, ow, 0.06), (0, top - 0.03, ow, 0.06), (-ow / 2 + 0.03, (sill + top) / 2, 0.06, top - sill),
                           (ow / 2 - 0.03, (sill + top) / 2, 0.06, top - sill), (0, (sill + top) / 2, 0.05, top - sill), (0, top - 0.45, ow, 0.05)]:
        mb.box((x, 0.13, z), (sx, 0.05, sz), M["frame"])
    # concrete lintel + sill
    mb.box((0, -0.05, top + 0.1), (ow + 0.4, 0.14, 0.2), M["conc"], skip=('back',))
    mb.box((0, -0.08, sill - 0.05), (ow + 0.3, 0.2, 0.1), M["conc"], skip=('back',))
    # soldier-course band at floor level
    mb.box((0, -0.04, 0.12), (BW, 0.08, 0.24), M["conc"], skip=('back',))
    return mb.obj()

reset()
for name, fn in [("facade_romi_win", lambda: romi_bay(False)), ("facade_romi_balc", lambda: romi_bay(True)),
                 ("facade_romi_crown", romi_crown), ("facade_brick_win", brick_bay)]:
    reset()
    _MAT_CACHE.clear(); _IMG_CACHE.clear()
    o = fn()
    export(os.path.join(OUT, name + ".glb"), [o])
print("DONE")
