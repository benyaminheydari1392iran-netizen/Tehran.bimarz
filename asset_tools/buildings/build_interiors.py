# Tehran Bi-Marz — shop interiors modelled from real reference photos (Blender 4.3, headless).
#
#   blender -b --factory-startup --python asset_tools/buildings/build_interiors.py -- [all|kababi|chair]
#
# References (2026-12-17, Tehran chelo-kababi interiors: Ali Qapu, Moshir, Nayeb, Shandiz-style
# halls, a neighbourhood kababi display fridge): blind pointed arches with turquoise girih tile
# edging between round brick pilasters, wooden dado, round painted plates above the arches,
# white ornamented ceiling with crystal chandeliers, white tablecloths with a blue gingham runner,
# turned-spindle wooden chairs, a lit glass display of skewers (joojeh, koobideh, tomatoes, herbs),
# a charcoal grill under a stainless hood, a drinks fridge.
#
# Output: $TB_OUT/interior_kababi.glb (room 14 x 14 x 4.4 m, front wall at y = 0 is NOT built:
# the game's storefront provides it) and game/assets/v3/items/chair.glb.
# Convention: Godot (x, y, z) = Blender (x, z, -y). The room lies toward +Y (Godot -Z).
import os, sys, math
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import build_buildings as B           # helpers only: its own build runs for all|mosque|shops
from build_buildings import MB, mat, image, hexc, lin, fbm, pointed_arch, export, reset
import numpy as np

REPO = B.REPO
OUT = B.OUT
ITEMS = os.path.join(REPO, "game", "assets", "v3", "items")
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["all"]
WHAT = ARGS[0] if ARGS else "all"

# Shared with city.gd (_int_restaurant): table centres in Godot (x, z).
TABLES = [(-4.6, -3.4), (-1.4, -3.4), (-4.6, -6.8), (-1.4, -6.8), (-4.6, -10.2), (-1.4, -10.2)]

def G(x, y, z):
    """Godot coords -> Blender coords."""
    return (x, -z, y)

# ------------------------------------------------------------ textures (sRGB 0..1)
def tex_gingham(n=256, c='#2D5B9A', k=8):
    y, x = np.mgrid[0:n, 0:n] / n
    a = (np.floor(x * k) % 2 == 0).astype(float); b = (np.floor(y * k) % 2 == 0).astype(float)
    w = np.array(hexc('#F4F1EA')); cc = np.array(hexc(c))
    mix = (a + b) / 2.0
    img = w[None, None, :] * (1 - mix[..., None] * 0.85) + cc[None, None, :] * (mix[..., None] * 0.85)
    return np.clip(img, 0, 1)

def tex_floor(n=512, seed=21):
    """Iranian octagon-and-square floor tiles (terracotta + cream + turquoise insets)."""
    y, x = np.mgrid[0:n, 0:n] / n * 4.0
    fx, fy = x % 1.0 - 0.5, y % 1.0 - 0.5
    oct_ = (np.abs(fx) + np.abs(fy) < 0.62) & (np.abs(fx) < 0.46) & (np.abs(fy) < 0.46)
    img = np.ones((n, n, 3)) * np.array(hexc('#2E7F86'))
    img[oct_] = np.array(hexc('#C9824F'))
    inner = (np.abs(fx) + np.abs(fy) < 0.5) & (np.abs(fx) < 0.38) & (np.abs(fy) < 0.38)
    img[inner] = np.array(hexc('#D7955F'))
    grout = (np.abs(fx) > 0.485) | (np.abs(fy) > 0.485)
    img[grout] = np.array(hexc('#E9DFCB'))
    img *= (0.88 + 0.14 * fbm(n, n, 12, 3, seed))[..., None]
    return np.clip(img, 0, 1)

def tex_wood(n=256, base='#7A4A26', seed=31):
    y, x = np.mgrid[0:n, 0:n] / n
    grain = np.sin((x * 30 + fbm(n, n, 6, 3, seed) * 6) * math.pi) * 0.06
    img = np.ones((n, n, 3)) * np.array(hexc(base))
    img *= (1.0 + grain)[..., None]
    img *= (0.9 + 0.12 * fbm(n, n, 20, 2, seed + 1))[..., None]
    return np.clip(img, 0, 1)

def tex_plate(n=256, seed=41):
    """Round painted wall plate: cobalt rim, cream field, floral rosette."""
    y, x = np.mgrid[0:n, 0:n] / n - 0.5
    r = np.hypot(x, y); a = np.arctan2(y, x)
    img = np.ones((n, n, 3)) * np.array(hexc('#F1E7D0'))
    img[r > 0.40] = np.array(hexc('#1E4F8F'))
    img[(r > 0.43) & (r < 0.45)] = np.array(hexc('#D9A441'))
    pet = (r < 0.28) & (np.cos(a * 8) * 0.08 + 0.2 > r)
    img[pet] = np.array(hexc('#2BA3B8'))
    img[r < 0.07] = np.array(hexc('#B3262E'))
    return np.clip(img, 0, 1)

def tex_photo(n=256, seed=51):
    """A framed food photo (kebab plate) - blurry shapes are enough at wall distance."""
    y, x = np.mgrid[0:n, 0:n] / n
    img = np.ones((n, n, 3)) * np.array(hexc('#3B2A1E'))
    plate = (x - 0.5) ** 2 / 0.16 + (y - 0.5) ** 2 / 0.09 < 1.0
    img[plate] = np.array(hexc('#F4F1EA'))
    rice = (x - 0.38) ** 2 / 0.02 + (y - 0.5) ** 2 / 0.02 < 1.0
    img[rice] = np.array(hexc('#F2D38A'))
    for k in range(2):
        kb = (np.abs(y - 0.44 - k * 0.1) < 0.025) & (x > 0.5) & (x < 0.82)
        img[kb] = np.array(hexc('#6B3A1F'))
    tom = (x - 0.7) ** 2 + (y - 0.66) ** 2 < 0.0025
    img[tom] = np.array(hexc('#C0392B'))
    return np.clip(img, 0, 1)

# ------------------------------------------------------------ pieces
def chair_geo(mb, wood, at=(0.0, 0.0, 0.0), face=1):
    """Turned-spindle Persian restaurant chair; seat faces -Y*face (Godot +Z when face=1)."""
    ox, oy, oz = at
    s = face
    # seat
    mb.box((ox, oy, oz + 0.46), (0.46, 0.44, 0.05), wood)
    # turned legs (lathe profiles)
    for dx in (-0.19, 0.19):
        for dy in (-0.18, 0.18):
            mb.lathe([(0.022, 0.0), (0.03, 0.08), (0.02, 0.16), (0.032, 0.24), (0.022, 0.32), (0.026, 0.44)], wood,
                     seg=8, c=(ox + dx, oy + dy, oz))
    # stretchers
    for dy in (-0.18, 0.18):
        mb.box((ox, oy + dy, oz + 0.16), (0.38, 0.025, 0.025), wood)
    # back posts rise from the back legs (+Y*s side), arched top rail, spindle gallery
    by = oy + 0.19 * s
    for dx in (-0.2, 0.2):
        mb.lathe([(0.024, 0.46), (0.03, 0.6), (0.022, 0.75), (0.028, 0.9), (0.02, 1.0), (0.035, 1.03), (0.0, 1.07)], wood,
                 seg=8, c=(ox + dx, by, oz))
    for i in range(9):
        t = i / 8
        x0 = -0.2 + 0.4 * t
        zt = 0.98 + 0.05 * math.sin(t * math.pi)
        mb.box((ox + x0, by, oz + zt), (0.06, 0.04, 0.045), wood)
    mb.box((ox, by, oz + 0.84), (0.4, 0.03, 0.035), wood)
    for i in range(5):
        x0 = -0.14 + i * 0.07
        mb.lathe([(0.011, 0.49), (0.016, 0.6), (0.011, 0.7), (0.016, 0.8)], wood, seg=6, c=(ox + x0, by, oz))

def chandelier(mb, c, brass, crystal, glow):
    cx, cy, cz = c          # cz = ceiling height (top)
    mb.lathe([(0.02, 0), (0.02, 0.5)], brass, seg=6, c=(cx, cy, cz - 0.5))
    mb.lathe([(0.0, 0.0), (0.18, 0.05), (0.22, 0.2), (0.12, 0.35), (0.0, 0.4)], brass, seg=12, c=(cx, cy, cz - 0.95))
    for tier, (r, z) in enumerate(((0.75, cz - 1.0), (0.5, cz - 0.82), (0.28, cz - 0.66))):
        mb.lathe([(r, 0.0), (r + 0.03, 0.03), (r, 0.06)], brass, seg=24, c=(cx, cy, z))
        n = 18 if tier == 0 else (12 if tier == 1 else 8)
        for i in range(n):
            a = i * math.tau / n
            px, py = cx + math.cos(a) * r, cy + math.sin(a) * r
            # candle bulb
            mb.lathe([(0.018, 0.0), (0.018, 0.08), (0.03, 0.1), (0.022, 0.16), (0.0, 0.19)], glow, seg=6, c=(px, py, z + 0.04))
            # hanging prism drops (octahedra)
            for k in range(2):
                zz = z - 0.08 - k * 0.09
                d = 0.02
                mb.face([(px, py, zz + d * 1.6), (px + d, py, zz), (px, py + d, zz)], crystal)
                mb.face([(px, py, zz + d * 1.6), (px, py + d, zz), (px - d, py, zz)], crystal)
                mb.face([(px, py, zz + d * 1.6), (px - d, py, zz), (px, py - d, zz)], crystal)
                mb.face([(px, py, zz + d * 1.6), (px, py - d, zz), (px + d, py, zz)], crystal)
                mb.face([(px, py, zz - d * 1.6), (px, py + d, zz), (px + d, py, zz)], crystal)
                mb.face([(px, py, zz - d * 1.6), (px - d, py, zz), (px, py + d, zz)], crystal)
                mb.face([(px, py, zz - d * 1.6), (px, py - d, zz), (px - d, py, zz)], crystal)
                mb.face([(px, py, zz - d * 1.6), (px + d, py, zz), (px, py - d, zz)], crystal)
    # swags between candles of the lowest tier (thin bead strings)
    for i in range(18):
        a = i * math.tau / 18
        a2 = (i + 1) * math.tau / 18
        for k in range(4):
            t = (k + 0.5) / 4
            aa = a + (a2 - a) * t
            sag = math.sin(t * math.pi) * 0.12
            mb.box((cx + math.cos(aa) * 0.75, cy + math.sin(aa) * 0.75, cz - 1.0 - sag), (0.02, 0.02, 0.02), crystal)

def arch_bay(mb, x_or_y, along, a0, a1, wall, inward, tile, plaster_in, plate_m, plate):
    """One blind pointed arch on a wall. wall: 'L' (x=-), 'R' (x=+), 'B' (y=back). a0..a1 along the wall."""
    w = a1 - a0
    cx = (a0 + a1) / 2
    def P(u, z, off):
        if wall == 'B':
            return (u, x_or_y - off, z)
        if wall == 'L':
            return (x_or_y + off, u, z)
        return (x_or_y - off, u, z)
    for (ww, off, m, spring, rise) in ((w * 0.86, 0.015, tile, 2.55, 1.0), (w * 0.72, 0.03, plaster_in, 2.5, 0.85)):
        arch = pointed_arch(ww, spring, rise, 10)
        pts = [(-ww / 2, 1.15)] + arch + [(ww / 2, 1.15)]
        vs = [P(cx + p[0], p[1], off) for p in pts]
        if wall == 'R' or wall == 'B':
            vs = vs[::-1]
        mb.face(vs, m, tile=0.6 if m is tile else 1.2)
    if plate:
        # round plate above the arch apex
        r = 0.26
        ring = []
        for i in range(20):
            a = i * math.tau / 20
            ring.append((cx + math.cos(a) * r, 3.75 + math.sin(a) * r))
        vs = [P(u, z, 0.04) for (u, z) in ring]
        uvs = [(0.5 + math.cos(i * math.tau / 20) * 0.5, 0.5 + math.sin(i * math.tau / 20) * 0.5) for i in range(20)]
        if wall == 'R' or wall == 'B':
            vs = vs[::-1]; uvs = uvs[::-1]
        mb.face(vs, plate_m, uvs=uvs)

def build_kababi():
    reset()
    B._IMG_CACHE.clear(); B._MAT_CACHE.clear()
    brick = mat("k_brick", img=image("k_brick", B.tex_brick(512, '#C58A57', '#E6D6B8', 24, 4)), rough=0.85)
    tile = mat("k_tile", img=image("k_girih", B.tex_girih()), rough=0.35)
    kufic = mat("k_kufic", img=image("k_kufic", B.tex_kufic()), rough=0.4)
    plaster = mat("k_plaster", img=image("k_plaster", B.tex_plaster(256, '#F3EEE3')), rough=0.9)
    plaster_in = mat("k_plaster_in", img=image("k_plaster_in", B.tex_plaster(256, '#E7DCC4', 9)), rough=0.9)
    floor = mat("k_floor", img=image("k_floor", tex_floor()), rough=0.6)
    wood = mat("k_wood", img=image("k_wood", tex_wood()), rough=0.55)
    dado = mat("k_dado", img=image("k_dado", tex_wood(256, '#5A3420', 33)), rough=0.5)
    cloth = mat("k_cloth", color=hexc('#F6F3EC'), rough=0.9)
    check = mat("k_check", img=image("k_check", tex_gingham()), rough=0.85)
    plate_m = mat("k_plate", img=image("k_plate", tex_plate()), rough=0.3)
    photo = mat("k_photo", img=image("k_photo", tex_photo()), rough=0.4)
    brass = mat("k_brass", color=hexc('#C99A3A'), rough=0.25, metal=1.0)
    crystal = mat("k_crystal", color=hexc('#FFF6E0'), rough=0.05, emit=(hexc('#FFE9B8'), 0.8))
    glow = mat("k_bulb", color=hexc('#FFF1C8'), rough=0.2, emit=(hexc('#FFE3A0'), 4.0))
    steel = mat("k_steel", color=hexc('#B9BEC4'), rough=0.25, metal=0.9)
    glass = mat("k_glass", color=hexc('#CFE6F0'), rough=0.05, alpha=0.18)
    ceramic = mat("k_ceramic", color=hexc('#FAFAF7'), rough=0.2)
    coal = mat("k_coal", color=hexc('#FF5A12'), rough=0.9, emit=(hexc('#FF4A0A'), 3.0))
    black = mat("k_black", color=hexc('#1B1B1D'), rough=0.5)
    herbs = mat("k_herbs", color=hexc('#3E8E3A'), rough=0.8)
    joojeh = mat("k_joojeh", color=hexc('#E3B23C'), rough=0.6)
    koob = mat("k_koob", color=hexc('#8A3B22'), rough=0.6)
    tomato = mat("k_tomato", color=hexc('#C8321F'), rough=0.4)
    red = mat("k_red", color=hexc('#B3262E'), rough=0.5)
    for m in (cloth, check, plate_m, photo, crystal, glass):
        m.use_backface_culling = False
    objs = []
    W, D, H = 14.0, 14.0, 4.4
    t = 0.31
    xl, xr = -W / 2 + t, W / 2 - t
    yb = D - t

    room = MB("kababi_room")
    # floor + ceiling
    room.face([(xl, 0.05, 0.065), (xr, 0.05, 0.065), (xr, yb, 0.065), (xl, yb, 0.065)], floor, tile=2.0)
    room.face([(xl, yb, H - 0.06), (xr, yb, H - 0.06), (xr, 0.05, H - 0.06), (xl, 0.05, H - 0.06)], plaster, tile=2.0)
    # walls: wooden dado, plaster field, kufic frieze
    def wall_strip(wall, z0, z1, m, tl, off=0.0):
        if wall == 'L':
            q = [(xl + off, yb, z0), (xl + off, 0.05, z0), (xl + off, 0.05, z1), (xl + off, yb, z1)]
        elif wall == 'R':
            q = [(xr - off, 0.05, z0), (xr - off, yb, z0), (xr - off, yb, z1), (xr - off, 0.05, z1)]
        else:
            q = [(xr, yb - off, z0), (xl, yb - off, z0), (xl, yb - off, z1), (xr, yb - off, z1)]
        room.face(q, m, tl)
    for wl in ('L', 'R', 'B'):
        wall_strip(wl, 0.0, 1.15, dado, 0.8, 0.012)
        wall_strip(wl, 1.15, H - 0.6, plaster, 1.6)
        wall_strip(wl, H - 0.6, H - 0.12, kufic, 0.6, 0.01)
    # dado cap rail
    room.box(((xl + 0.03), yb / 2, 1.17), (0.06, yb, 0.05), wood)
    room.box(((xr - 0.03), yb / 2, 1.17), (0.06, yb, 0.05), wood)
    room.box((0, yb - 0.03, 1.17), (W - 2 * t, 0.06, 0.05), wood)
    objs.append(room.obj())

    # arches between brick pilasters on the side walls and the back wall
    arc = MB("kababi_arches")
    bays = [(0.6, 3.2), (3.4, 6.0), (6.2, 8.8), (9.0, 11.6), (11.8, 13.4)]
    for wall, xv in (('L', xl), ('R', xr)):
        for i, (a0, a1) in enumerate(bays):
            if wall == 'R' and a0 > 9.5:
                continue        # counter + grill corner keeps a plain tiled wall
            arch_bay(arc, xv, 'y', a0, a1, wall, 1, tile, plaster_in, plate_m, True)
        for yp in (0.5, 3.3, 6.1, 8.9, 11.7):
            px = xv + (0.2 if wall == 'L' else -0.2)
            arc.lathe([(0.26, 0.0), (0.26, 0.3), (0.22, 0.36)], plaster, seg=12, c=(px, yp, 0.0))
            arc.lathe([(0.2, 0.36), (0.2, H - 0.95)], brick, seg=14, c=(px, yp, 0.0), urep=2, vscale=0.5)
            arc.lathe([(0.2, H - 0.95), (0.3, H - 0.72), (0.3, H - 0.6)], tile, seg=14, c=(px, yp, 0.0), urep=3)
    for (a0, a1) in ((-6.4, -3.7), (-3.5, -0.8)):
        arch_bay(arc, yb, 'x', a0, a1, 'B', 1, tile, plaster_in, plate_m, True)
    objs.append(arc.obj())

    # ceiling: two plaster rosettes with girih centres + cornice moulding
    ceil = MB("kababi_ceiling")
    for (gx, gz) in ((-3.0, -5.0), (-3.0, -9.6)):
        x, y, _ = G(gx, 0, gz)
        ceil.lathe([(1.25, H - 0.07), (1.1, H - 0.1), (0.9, H - 0.1), (0.85, H - 0.08)], plaster_in, seg=32, c=(x, y, 0.0))
        ceil.lathe([(0.85, H - 0.075), (0.0, H - 0.075)], tile, seg=24, c=(x, y, 0.0), urep=3)
    for wall in ('L', 'R', 'B'):
        if wall == 'L':
            ceil.box((xl + 0.09, yb / 2, H - 0.16), (0.18, yb, 0.12), plaster_in)
        elif wall == 'R':
            ceil.box((xr - 0.09, yb / 2, H - 0.16), (0.18, yb, 0.12), plaster_in)
        else:
            ceil.box((0, yb - 0.09, H - 0.16), (W - 2 * t, 0.18, 0.12), plaster_in)
    objs.append(ceil.obj())

    ch = MB("kababi_chandeliers")
    for (gx, gz) in ((-3.0, -5.0), (-3.0, -9.6)):
        x, y, _ = G(gx, 0, gz)
        chandelier(ch, (x, y, H - 0.08), brass, crystal, glow)
    objs.append(ch.obj())

    # tables: white cloth with skirt, blue gingham runner, napkin box, salt/sumac, glasses
    tb = MB("kababi_tables")
    for (gx, gz) in TABLES:
        x, y, _ = G(gx, 0, gz)
        tb.box((x, y, 0.755), (1.24, 0.84, 0.03), cloth)
        for (dx, dy, sx, sy) in ((0, -0.42, 1.24, 0.0), (0, 0.42, 1.24, 0.0), (-0.62, 0, 0.0, 0.84), (0.62, 0, 0.0, 0.84)):
            if sx > 0:
                tb.face([(x - 0.62, y + dy, 0.5), (x + 0.62, y + dy, 0.5), (x + 0.62, y + dy, 0.74), (x - 0.62, y + dy, 0.74)], cloth)
            else:
                tb.face([(x + dx, y - 0.42, 0.5), (x + dx, y + 0.42, 0.5), (x + dx, y + 0.42, 0.74), (x + dx, y - 0.42, 0.74)], cloth)
        tb.box((x, y, 0.773), (1.24, 0.42, 0.006), check, tile=0.5)
        tb.lathe([(0.05, 0.0), (0.05, 0.5)], wood, seg=8, c=(x, y, 0.0))
        tb.box((x + 0.42, y, 0.83), (0.12, 0.1, 0.1), wood)                  # napkin box
        tb.box((x + 0.42, y, 0.885), (0.1, 0.02, 0.02), ceramic)
        tb.lathe([(0.02, 0.0), (0.022, 0.06), (0.012, 0.075), (0.0, 0.08)], ceramic, seg=8, c=(x + 0.3, y + 0.08, 0.776))
        tb.lathe([(0.02, 0.0), (0.022, 0.06), (0.012, 0.075), (0.0, 0.08)], red, seg=8, c=(x + 0.3, y - 0.08, 0.776))
        for s in (-1, 1):
            tb.lathe([(0.03, 0.0), (0.036, 0.11)], glass, seg=10, c=(x - 0.25, y + s * 0.25, 0.776))
            tb.lathe([(0.12, 0.0), (0.12, 0.012)], ceramic, seg=16, c=(x - 0.05, y + s * 0.22, 0.776))
    objs.append(tb.obj())

    # skewer display fridge (Godot centre (3.2, -7.0), long side along z, facing -x toward the tables)
    dp = MB("kababi_display")
    x0, y0c, _ = G(3.2, 0, -7.0)
    L = 2.6
    dp.box((x0, y0c, 0.42), (0.85, L, 0.84), steel)
    dp.box((x0 - 0.43, y0c, 0.42), (0.01, L - 0.1, 0.6), black)
    # glass case
    for (dx, sx) in ((-0.4, 0.01), (0.4, 0.01)):
        dp.box((x0 + dx, y0c, 1.15), (sx, L, 0.62), glass)
    dp.box((x0, y0c - L / 2, 1.15), (0.8, 0.01, 0.62), glass)
    dp.box((x0, y0c + L / 2, 1.15), (0.8, 0.01, 0.62), glass)
    dp.box((x0, y0c, 1.47), (0.86, L + 0.02, 0.04), steel)
    for k in range(6):
        dp.lathe([(0.0, 0.0), (0.05, 0.02), (0.0, 0.08)], glow, seg=8, c=(x0, y0c - L / 2 + 0.25 + k * 0.42, 1.38))
    # two tiers of trays with herb beds and skewers
    for tier, z in enumerate((0.88, 1.12)):
        dp.box((x0, y0c, z), (0.7, L - 0.1, 0.02), steel)
        dp.box((x0, y0c, z + 0.02), (0.66, L - 0.16, 0.012), herbs)
        n = 22
        for i in range(n):
            yy = y0c - L / 2 + 0.12 + i * (L - 0.24) / (n - 1)
            m = joojeh if (i // 4 + tier) % 3 == 0 else (koob if (i // 4 + tier) % 3 == 1 else tomato)
            if m is tomato:
                for j in range(3):
                    dp.lathe([(0.0, 0.0), (0.03, 0.02), (0.03, 0.04), (0.0, 0.06)], tomato, seg=8, c=(x0 - 0.2 + j * 0.2, yy, z + 0.03))
            else:
                dp.box((x0, yy, z + 0.05), (0.56, 0.035, 0.04), m)
                dp.box((x0 - 0.33, yy, z + 0.05), (0.12, 0.012, 0.012), steel)
    objs.append(dp.obj())

    # charcoal grill (mangal) + stainless hood at the back right (Godot (5.8, -13.1))
    gr = MB("kababi_grill")
    gx, gy, _ = G(5.6, 0, -13.05)
    gr.box((gx, gy, 0.45), (1.6, 0.6, 0.9), steel)
    gr.box((gx, gy, 0.9), (1.5, 0.5, 0.02), coal)
    for i in range(7):
        gr.box((gx - 0.6 + i * 0.2, gy, 0.96), (0.03, 0.62, 0.03), koob if i % 2 else joojeh)
    gr.box((gx, gy + 0.05, 2.5), (1.9, 0.9, 0.08), steel)
    gr.face([(gx - 0.95, gy - 0.4, 2.46), (gx + 0.95, gy - 0.4, 2.46), (gx + 0.45, gy + 0.2, 3.1), (gx - 0.45, gy + 0.2, 3.1)], steel)
    gr.lathe([(0.18, 3.1), (0.18, H - 0.06)], steel, seg=12, c=(gx, gy + 0.2, 0.0))
    # white tiles behind the grill (as in most kababis)
    gr.face([(gx - 1.2, yb - 0.02, 0.9), (gx + 1.2, yb - 0.02, 0.9), (gx + 1.2, yb - 0.02, 2.4), (gx - 1.2, yb - 0.02, 2.4)][::-1],
            mat("k_wtile", img=image("k_wtile", B.tex_stone(256, '#F4F4F2', 5, 8, 8)), rough=0.2), tile=1.0)
    objs.append(gr.obj())

    # drinks fridge (back-left corner) with bottles + framed food photos + a clock
    dr = MB("kababi_fridge")
    fx, fy, _ = G(-6.0, 0, -13.2)
    dr.box((fx, fy, 1.0), (0.9, 0.7, 2.0), mat("k_fridge", color=hexc('#C1121F'), rough=0.4))
    dr.box((fx, fy - 0.351, 1.05), (0.76, 0.01, 1.7), glass)
    for sh in range(4):
        z = 0.35 + sh * 0.42
        dr.box((fx, fy - 0.05, z), (0.74, 0.5, 0.015), steel)
        for b in range(6):
            col = [mat("k_cola", color=hexc('#3A1A10'), rough=0.2), mat("k_doogh", color=hexc('#EDEFE6'), rough=0.3),
                   mat("k_orange", color=hexc('#F08A24'), rough=0.3)][(b + sh) % 3]
            dr.lathe([(0.03, 0.0), (0.03, 0.2), (0.012, 0.28), (0.012, 0.31)], col, seg=8, c=(fx - 0.3 + b * 0.12, fy - 0.2, z + 0.01))
    dr.box((fx, fy - 0.36, 1.95), (0.7, 0.02, 0.12), mat("k_white", color=hexc('#FFFFFF'), rough=0.4, emit=(hexc('#FFFFFF'), 0.6)))
    for (gz, w2) in ((-3.0, 1.0), (-8.4, 1.0)):
        x, y, _ = G(xl + 0.0, 0, gz)
        dr.box((xl + 0.025, y, 2.0), (0.03, w2 + 0.1, 0.75), wood)
        dr.face([(xl + 0.045, y + w2 / 2, 1.68), (xl + 0.045, y - w2 / 2, 1.68), (xl + 0.045, y - w2 / 2, 2.32), (xl + 0.045, y + w2 / 2, 2.32)],
                photo, uvs=[(1, 0), (0, 0), (0, 1), (1, 1)])
    objs.append(dr.obj())
    export(os.path.join(OUT, "interior_kababi.glb"), objs)


# ============================================================ neighbourhood supermarket (سوپرمارکت)
# References (2026-12-17; balad.ir / neshan / behtarino photos of Tehran neighbourhood markets,
# tahaind small-supermarket layout guide): white porcelain floor, white walls, fluorescent strip
# lights, metal gondolas with GREEN shelf edges + white price strips packed tight with colourful
# goods, tall detergent bottles (Persil/Fast-style), snack bags, tins and jars, blue chest
# ice-cream freezers by the door, upright glass-door drink fridges along one wall, an open dairy
# chiller, cartons of water stacked on a pallet, a cashier counter with a glass display.
def tex_products(kind, w=2048, h=256, seed=1):
    """A 4 m x 0.4 m strip of shelf goods seen from the aisle (front faces)."""
    rng = np.random.default_rng(seed)
    img = np.ones((h, w, 3)) * np.array(hexc('#2A2A2E'))       # shadowed shelf back
    pals = {
        'snack': ['#E53935', '#FDD835', '#1E88E5', '#43A047', '#FB8C00', '#8E24AA', '#F06292', '#00ACC1'],
        'tins': ['#C62828', '#2E7D32', '#F9A825', '#1565C0', '#6D4C41', '#EF6C00', '#AD1457', '#ECEFF1'],
        'boxes': ['#D84315', '#1976D2', '#388E3C', '#FBC02D', '#5D4037', '#C2185B', '#0097A7', '#FFFFFF'],
        'bottles': ['#4A148C', '#0D47A1', '#1B5E20', '#E91E63', '#F5F5F5', '#FFB300', '#00897B', '#B71C1C'],
    }[kind]
    x = 0
    while x < w:
        if kind == 'snack':
            iw, ih = rng.integers(70, 120), rng.uniform(0.62, 0.9)
        elif kind == 'tins':
            iw, ih = rng.integers(34, 52), rng.uniform(0.38, 0.62)
        elif kind == 'boxes':
            iw, ih = rng.integers(60, 110), rng.uniform(0.7, 0.95)
        else:
            iw, ih = rng.integers(46, 70), rng.uniform(0.72, 0.96)
        run = rng.integers(2, 6)           # same product faced several times, like real shelves
        c = np.array(hexc(pals[rng.integers(len(pals))]))
        c2 = np.array(hexc(pals[rng.integers(len(pals))]))
        for _ in range(run):
            if x >= w:
                break
            x1 = min(w, x + iw - 3)
            top = int(h * (1 - ih))
            yy, xx = np.mgrid[top:h, x:x1]
            u = (xx - x) / max(1, (x1 - x))
            shade = 0.78 + 0.32 * np.sin(u * math.pi)              # rounded/curved packs catch light
            blk = c[None, None, :] * shade[..., None]
            ph = h - top
            if kind == 'bottles':
                # neck + cap: narrow the top 22 %
                neck = (yy - top) < ph * 0.22
                wide = np.abs(u - 0.5) < 0.18
                blk[neck & ~wide] = np.array(hexc('#2A2A2E'))
                cap = ((yy - top) < ph * 0.07) & wide
                blk[cap] = c2
            # label band + logo blob
            lb = ((yy - top) > ph * 0.38) & ((yy - top) < ph * 0.66)
            blk[lb] = blk[lb] * 0.25 + c2 * 0.75
            cy, cx = top + ph * 0.52, x + (x1 - x) * 0.5
            logo = ((yy - cy) ** 2 / (ph * 0.1) ** 2 + (xx - cx) ** 2 / ((x1 - x) * 0.28) ** 2) < 1
            blk[logo] = np.array(hexc('#FFFFFF')) * 0.92
            if kind == 'tins':
                rim = ((yy - top) < 4) | ((yy - top) > ph - 5)
                blk[rim] = np.array(hexc('#C9CDD2'))
            img[top:h, x:x1] = blk
            x += iw
        x += rng.integers(0, 6)
    img *= (0.92 + 0.1 * fbm(h, w, 16, 2, seed))[..., None]
    return np.clip(img, 0, 1)

def tex_porcelain(n=512, seed=71):
    """60 cm cream porcelain tiles with light veining and thin grey grout (4 x 4 per texture)."""
    img = np.ones((n, n, 3)) * np.array(hexc('#ECE7DE'))
    img *= (0.94 + 0.08 * fbm(n, n, 10, 4, seed))[..., None]
    y, x = np.mgrid[0:n, 0:n] / n * 4.0
    g = ((x % 1.0) < 0.012) | ((y % 1.0) < 0.012)
    img[g] = np.array(hexc('#A9A39A'))
    return np.clip(img, 0, 1)

def tex_ceiling_grid(n=256):
    img = np.ones((n, n, 3)) * np.array(hexc('#F4F4F1'))
    img *= (0.95 + 0.06 * fbm(n, n, 20, 2, 5))[..., None]
    y, x = np.mgrid[0:n, 0:n] / n * 4.0
    g = ((x % 1.0) < 0.025) | ((y % 1.0) < 0.025)
    img[g] = np.array(hexc('#C9CCCF'))
    return np.clip(img, 0, 1)

def tex_poster(n=256, seed=81, a='#7B1FA2', b='#FDD835'):
    y, x = np.mgrid[0:n, 0:n] / n
    img = np.array(hexc(a))[None, None, :] * (1 - y[..., None]) + np.array(hexc(b))[None, None, :] * y[..., None]
    blob = (x - 0.62) ** 2 + (y - 0.45) ** 2 < 0.07
    img[blob] = np.array(hexc('#FFFFFF'))
    band = (y > 0.78) & (y < 0.9)
    img[band] = np.array(hexc('#C62828'))
    return np.clip(img, 0, 1)

# Shared with city.gd (_int_supermarket): Godot coords.
SM_AISLES = [-5.6, -8.6, -11.6]      # gondola centre z, run x from -5.0 to 4.0
SM_FRIDGES = [-3.5, -5.7, -7.9, -10.1]  # right wall, x = W/2 - 0.75

def build_supermarket():
    reset()
    B._IMG_CACHE.clear(); B._MAT_CACHE.clear()
    W, D, H = 18.0, 16.0, 4.4
    t = 0.31
    xl, xr = -W / 2 + t, W / 2 - t
    yb = D - t
    floor = mat("s_floor", img=image("s_floor", tex_porcelain()), rough=0.18)
    wall = mat("s_wall", img=image("s_wall", B.tex_plaster(256, '#F5F4F0', 3)), rough=0.85)
    green = mat("s_green", color=hexc('#1E7B3E'), rough=0.45)
    skirt = mat("s_skirt", color=hexc('#4A4A4E'), rough=0.5)
    ceil = mat("s_ceil", img=image("s_ceil", tex_ceiling_grid()), rough=0.9)
    tube = mat("s_tube", color=hexc('#FFFFFF'), rough=0.2, emit=(hexc('#F2F7FF'), 5.0))
    metal = mat("s_metal", color=hexc('#D9DCDF'), rough=0.35, metal=0.6)
    darkm = mat("s_dark", color=hexc('#3B3E42'), rough=0.5, metal=0.4)
    edge = mat("s_edge", color=hexc('#2E9D4F'), rough=0.4)
    price = mat("s_price", color=hexc('#FAFAFA'), rough=0.6)
    goods = {k: mat("s_" + k, img=image("s_" + k, tex_products(k, seed=i + 3)), rough=0.45)
             for i, k in enumerate(['snack', 'tins', 'boxes', 'bottles'])}
    topm = mat("s_top", color=hexc('#5A5048'), rough=0.7)
    glass = mat("s_glass", color=hexc('#D8EEF7'), rough=0.04, alpha=0.16)
    glass.use_backface_culling = False
    lit = mat("s_lit", color=hexc('#EAF6FF'), rough=0.5, emit=(hexc('#DDEFFF'), 1.2))
    fridge_m = mat("s_fridge", color=hexc('#EDEFF2'), rough=0.35, metal=0.3)
    blue = mat("s_blue", color=hexc('#123E8C'), rough=0.4)
    carton = mat("s_carton", img=image("s_carton", B.tex_plaster(128, '#B98A57', 13)), rough=0.85)
    water = mat("s_water", color=hexc('#9FD3F0'), rough=0.1, alpha=0.55)
    water.use_backface_culling = False
    wood = mat("s_pallet", img=image("s_pallet", tex_wood(256, '#B48A5A', 91)), rough=0.8)
    posters = [mat("s_post%d" % i, img=image("s_post%d" % i, tex_poster(256, 81 + i, a, b)), rough=0.5)
               for i, (a, b) in enumerate([('#6A1B9A', '#FDD835'), ('#0D47A1', '#4FC3F7'), ('#B71C1C', '#FFCC80')])]
    drinks = [mat("s_cola", color=hexc('#3A1A10'), rough=0.15), mat("s_doogh", color=hexc('#EEF1EA'), rough=0.3),
              mat("s_orange", color=hexc('#F08A24'), rough=0.2), mat("s_lime", color=hexc('#7CB342'), rough=0.2),
              mat("s_wat", color=hexc('#BFE3F5'), rough=0.05)]
    milk = [mat("s_milk", color=hexc('#F7F7F4'), rough=0.4), mat("s_yog", color=hexc('#2F6FB7'), rough=0.4),
            mat("s_cheese", color=hexc('#F4D35E'), rough=0.4)]
    objs = []
    rng = np.random.default_rng(5)

    room = MB("super_room")
    room.face([(xl, 0.05, 0.065), (xr, 0.05, 0.065), (xr, yb, 0.065), (xl, yb, 0.065)], floor, tile=2.4)
    room.face([(xl, yb, H - 0.06), (xr, yb, H - 0.06), (xr, 0.05, H - 0.06), (xl, 0.05, H - 0.06)], ceil, tile=2.4)
    def strip(wl, z0, z1, m, tl=1.6, off=0.0):
        if wl == 'L':
            q = [(xl + off, yb, z0), (xl + off, 0.05, z0), (xl + off, 0.05, z1), (xl + off, yb, z1)]
        elif wl == 'R':
            q = [(xr - off, 0.05, z0), (xr - off, yb, z0), (xr - off, yb, z1), (xr - off, 0.05, z1)]
        else:
            q = [(xr, yb - off, z0), (xl, yb - off, z0), (xl, yb - off, z1), (xr, yb - off, z1)]
        room.face(q, m, tl)
    for wl in ('L', 'R', 'B'):
        strip(wl, 0.0, 0.14, skirt, 1.0, 0.01)
        strip(wl, 0.14, H - 0.75, wall)
        strip(wl, H - 0.75, H - 0.35, green, 1.0, 0.01)      # green brand band like the photos
        strip(wl, H - 0.35, H - 0.06, wall)
    objs.append(room.obj())

    # fluorescent strip lights over the aisles
    lt = MB("super_lights")
    for yy in (3.0, 7.1, 10.1, 13.6):
        for xx in (-6.0, -2.0, 2.0, 6.0):
            lt.box((xx, yy, H - 0.09), (1.25, 0.2, 0.05), metal)
            lt.box((xx, yy, H - 0.12), (1.2, 0.12, 0.02), tube)
    objs.append(lt.obj())

    gd = MB("super_gondolas")
    kinds = ['snack', 'tins', 'boxes', 'bottles']
    def goods_front(x0, x1, yf, z0, hgt, depth, kind, face_dir):
        """Shelf of goods from x0..x1 (or y if face_dir in L/R) with its front at yf."""
        m = goods[kind]
        u0 = float(rng.uniform(0, 0.6)); L = abs(x1 - x0)
        uv = [(u0, 0), (u0 + L / 4.0, 0), (u0 + L / 4.0, min(1.0, hgt / 0.4)), (u0, min(1.0, hgt / 0.4))]
        vtop = 1.0 - min(1.0, hgt / 0.4)
        uv = [(a, b if b == 0 else 1.0) for a, b in uv]
        uv = [(a, 0.0 if b == 0 else 1.0) for a, b in uv]
        z1 = z0 + hgt
        if face_dir == -1:   # front faces -Y (toward entrance)
            q = [(x0, yf, z0), (x1, yf, z0), (x1, yf, z1), (x0, yf, z1)]
            back = yf + depth
            gd.face(q, m, uvs=[(u0, 0), (u0 + L / 4, 0), (u0 + L / 4, 1), (u0, 1)])
            gd.face([(x0, yf, z1 - 0.06), (x1, yf, z1 - 0.06), (x1, back, z1 - 0.06), (x0, back, z1 - 0.06)], topm)
        elif face_dir == 1:  # faces +Y
            q = [(x1, yf, z0), (x0, yf, z0), (x0, yf, z1), (x1, yf, z1)]
            back = yf - depth
            gd.face(q, m, uvs=[(u0, 0), (u0 + L / 4, 0), (u0 + L / 4, 1), (u0, 1)])
            gd.face([(x0, back, z1 - 0.06), (x1, back, z1 - 0.06), (x1, yf, z1 - 0.06), (x0, yf, z1 - 0.06)], topm)
        elif face_dir == 'R':  # along y, faces +X  (x0,x1 are y range, yf is x)
            q = [(yf, x1, z0), (yf, x0, z0), (yf, x0, z1), (yf, x1, z1)]
            gd.face(q, m, uvs=[(u0, 0), (u0 + L / 4, 0), (u0 + L / 4, 1), (u0, 1)])
        else:                  # 'L' faces -X
            q = [(yf, x0, z0), (yf, x1, z0), (yf, x1, z1), (yf, x0, z1)]
            gd.face(q, m, uvs=[(u0, 0), (u0 + L / 4, 0), (u0 + L / 4, 1), (u0, 1)])

    def shelf_levels(top):
        return [0.14, 0.52, 0.9, 1.28, 1.66][: (5 if top >= 1.9 else 4)] if top < 2.1 else [0.14, 0.5, 0.86, 1.22, 1.58, 1.94]

    def gondola_x(xa, xb, yc, double=True, top=1.95, kind_seed=0):
        """Gondola running along X centred at yc; double sided faces -Y and +Y."""
        L = xb - xa
        gd.box(((xa + xb) / 2, yc, top / 2), (L, 0.06, top), metal)             # back panel
        gd.box(((xa + xb) / 2, yc, top + 0.02), (L, 0.1, 0.04), darkm)
        for x in np.arange(xa, xb + 0.01, 1.0):
            gd.box((x, yc, top / 2), (0.05, 0.1, top), darkm)                   # uprights every metre
        sides = (-1, 1) if double else (-1,)
        lv = shelf_levels(top)
        for sd in sides:
            yf = yc + sd * 0.47
            gd.box(((xa + xb) / 2, yc + sd * 0.25, 0.07), (L, 0.44, 0.14), darkm)  # kick plinth
            for i, z in enumerate(lv):
                gd.box(((xa + xb) / 2, yc + sd * 0.25, z), (L, 0.44, 0.025), metal)
                gd.box(((xa + xb) / 2, yf, z - 0.005), (L, 0.02, 0.05), edge)        # green edge
                gd.box(((xa + xb) / 2, yf - sd * 0.012 * -1, z - 0.005), (L, 0.004, 0.026), price)
                gap = (lv[i + 1] - z) if i + 1 < len(lv) else 0.34
                hgt = min(0.4, gap - 0.05)
                k = kinds[(i + kind_seed + (0 if sd < 0 else 2)) % 4]
                # break the run into 1 m bays so faces differ bay to bay
                for bx in np.arange(xa, xb - 0.01, 1.0):
                    k2 = kinds[(kinds.index(k) + int(bx * 7) % 3) % 4] if rng.random() < 0.35 else k
                    goods_front(bx + 0.02, min(xb, bx + 1.0) - 0.02, yf - sd * 0.03, z + 0.015, hgt, 0.38, k2,
                                -1 if sd < 0 else 1)
        # end caps with a hanging chips strip
        for ex, s in ((xa - 0.25, -1), (xb + 0.25, 1)):
            gd.box((ex, yc, 0.8), (0.5, 0.9, 1.6), metal)
            gd.box((ex + s * 0.255, yc, 0.8), (0.01, 0.92, 1.62), edge)
            for j in range(5):
                gd.box((ex + s * 0.262, yc - 0.3 + j * 0.15, 1.65 - 0.18 * (j % 2)), (0.01, 0.12, 0.17),
                       mat("s_bag%d" % j, color=hexc(['#E53935', '#FDD835', '#1E88E5', '#FB8C00', '#43A047'][j]), rough=0.3))

    for gz in SM_AISLES:
        gondola_x(-5.0, 4.0, -gz, True, 1.95, int(-gz))
    # back wall: tall single-sided gondola (detergents + boxes like the photos)
    bw = MB("unused")
    yc = yb - 0.3
    L0, L1 = xl + 0.4, xr - 2.6
    gd.box(((L0 + L1) / 2, yb - 0.03, 1.1), (L1 - L0, 0.04, 2.2), metal)
    lv = [0.14, 0.5, 0.86, 1.22, 1.58, 1.94]
    for i, z in enumerate(lv):
        gd.box(((L0 + L1) / 2, yc + 0.03, z), (L1 - L0, 0.5, 0.025), metal)
        gd.box(((L0 + L1) / 2, yc - 0.22, z - 0.005), (L1 - L0, 0.02, 0.05), edge)
        gd.box(((L0 + L1) / 2, yc - 0.232, z - 0.005), (L1 - L0, 0.004, 0.026), price)
        hgt = min(0.4, (lv[i + 1] - z - 0.05) if i + 1 < len(lv) else 0.34)
        for bx in np.arange(L0, L1 - 0.01, 1.0):
            k = 'bottles' if (i < 3 and bx < 0) else kinds[(i + int(bx)) % 4]
            goods_front(bx + 0.02, min(L1, bx + 1.0) - 0.02, yc - 0.2, z + 0.015, hgt, 0.4, k, -1)
    # left wall gondola (behind the till area it stops at y = 4.4)
    xc = xl + 0.3
    gd.box((xl + 0.03, (4.4 + yb - 0.6) / 2, 1.1), (0.04, yb - 0.6 - 4.4, 2.2), metal)
    for i, z in enumerate(lv):
        gd.box((xc, (4.4 + yb - 0.6) / 2, z), (0.5, yb - 0.6 - 4.4, 0.025), metal)
        gd.box((xc + 0.25, (4.4 + yb - 0.6) / 2, z - 0.005), (0.02, yb - 0.6 - 4.4, 0.05), edge)
        hgt = min(0.4, (lv[i + 1] - z - 0.05) if i + 1 < len(lv) else 0.34)
        for by in np.arange(4.4, yb - 0.6 - 0.01, 1.0):
            goods_front(by + 0.02, min(yb - 0.6, by + 1.0) - 0.02, xc + 0.22, z + 0.015, hgt, 0.4,
                        kinds[(i + int(by)) % 4], 'R')
    objs.append(gd.obj())

    # upright glass-door drink fridges on the right wall
    fr = MB("super_fridges")
    for gz in SM_FRIDGES:
        fx, fy = xr - 0.45 - 0.0, -gz
        fx = W / 2 - 0.75
        fr.box((fx + 0.43, fy, 1.1), (0.04, 2.0, 2.2), fridge_m)
        for sz in (-1, 1):
            fr.box((fx, fy + sz * 0.975, 1.1), (0.9, 0.05, 2.2), fridge_m)
        fr.box((fx, fy, 0.15), (0.9, 2.0, 0.3), darkm)
        fr.box((fx, fy, 2.075), (0.9, 2.0, 0.25), fridge_m)
        fr.box((fx - 0.452, fy, 2.075), (0.01, 1.9, 0.2), mat("s_fridge_sign", color=hexc('#C62828'), rough=0.3, emit=(hexc('#FF3B30'), 0.8)))
        fr.box((fx + 0.4, fy, 1.12), (0.02, 1.9, 1.65), lit)
        for lv_ in range(4):
            sy = 0.3 + lv_ * 0.42
            fr.box((fx + 0.02, fy, sy), (0.8, 1.9, 0.02), glass)
            for row in range(2):
                for k in range(7):
                    dm = drinks[(lv_ + k + row) % len(drinks)]
                    tall = 0.3 if dm in (drinks[1], drinks[4]) else 0.26
                    fr.lathe([(0.0, 0.0), (0.045, 0.0), (0.045, tall * 0.68), (0.016, tall * 0.9), (0.016, tall), (0.0, tall)],
                             dm, seg=8, c=(fx - 0.18 + row * 0.26, fy - 0.75 + k * 0.25, sy + 0.012))
        fr.box((fx - 0.455, fy, 1.17), (0.02, 1.9, 1.75), glass)
        fr.box((fx - 0.475, fy - 0.02, 1.17), (0.012, 0.04, 1.75), metal)          # door split
        for hs in (-0.08, 0.04):
            fr.box((fx - 0.49, fy + hs, 1.2), (0.03, 0.03, 0.45), metal)            # handles
    # open dairy chiller (back of the right wall)
    cy0, cy1 = 11.3, yb - 0.4
    cx = W / 2 - 0.75
    fr.box((cx + 0.3, (cy0 + cy1) / 2, 1.0), (0.3, cy1 - cy0, 2.0), fridge_m)
    fr.box((cx - 0.05, (cy0 + cy1) / 2, 0.35), (0.9, cy1 - cy0, 0.7), fridge_m)
    fr.box((cx + 0.14, (cy0 + cy1) / 2, 1.1), (0.02, cy1 - cy0, 1.4), lit)
    fr.box((cx - 0.05, (cy0 + cy1) / 2, 2.05), (0.9, cy1 - cy0, 0.15), fridge_m)
    fr.box((cx - 0.5, (cy0 + cy1) / 2, 2.05), (0.01, cy1 - cy0, 0.12), mat("s_dairy_sign", color=hexc('#1565C0'), rough=0.3, emit=(hexc('#42A5F5'), 0.7)))
    for i, z in enumerate((0.72, 1.08, 1.44, 1.8)):
        fr.box((cx, (cy0 + cy1) / 2, z), (0.6 - i * 0.06, cy1 - cy0, 0.02), metal)
        for yy in np.arange(cy0 + 0.1, cy1 - 0.1, 0.16):
            m = milk[int(yy * 6 + i) % 3]
            hh = 0.2 if m is milk[0] else 0.1
            fr.box((cx - 0.12 + i * 0.03, yy, z + hh / 2 + 0.01), (0.12, 0.12, hh), m)
    objs.append(fr.obj())

    # blue chest ice-cream freezers near the door + cartons + pallet of water + posters
    ex = MB("super_extras")
    for (gx, gz) in ((2.4, -3.0), (4.6, -3.0)):
        bx, by, _ = G(gx, 0, gz)
        ex.box((bx, by, 0.42), (1.9, 0.8, 0.84), blue)
        ex.box((bx, by - 0.401, 0.42), (1.6, 0.01, 0.3), mat("s_ice_logo", color=hexc('#FFFFFF'), rough=0.4))
        ex.box((bx, by, 0.85), (1.86, 0.76, 0.02), glass)
        ex.box((bx, by, 0.86), (1.9, 0.04, 0.03), metal)
        for i in range(12):
            ex.box((bx - 0.75 + (i % 6) * 0.3, by - 0.18 + (i // 6) * 0.36, 0.72), (0.24, 0.3, 0.14),
                   mat("s_ice%d" % (i % 4), color=hexc(['#FFFFFF', '#F8BBD0', '#8D6E63', '#FFE082'][i % 4]), rough=0.5))
    # pallet of bottled water (back-left corner of the shop floor)
    px, py, _ = G(-7.4, 0, -14.4)
    ex.box((px, py, 0.07), (1.2, 1.0, 0.14), wood)
    for i in range(4):
        for j in range(3):
            for k in range(3):
                ex.box((px - 0.45 + i * 0.3, py - 0.33 + j * 0.33, 0.27 + k * 0.32), (0.28, 0.31, 0.3), water)
    # cardboard cartons by the till
    for i, (cx_, cz_, s) in enumerate(((-7.6, -4.6, 0.5), (-7.6, -4.6 + 0.55, 0.45), (-7.15, -4.3, 0.4))):
        x_, y_, _ = G(cx_, 0, cz_)
        ex.box((x_, y_, s / 2), (s, s * 0.9, s), carton)
    ex.box(G(-7.4, 0.5 + 0.22, -4.45), (0.42, 0.4, 0.3), carton)
    # posters above the left gondola and on the back wall
    for i, (yy, w2) in enumerate(((6.5, 1.1), (10.0, 1.1), (13.0, 1.1))):
        ex.face([(xl + 0.02, yy + w2 / 2, 2.5), (xl + 0.02, yy - w2 / 2, 2.5), (xl + 0.02, yy - w2 / 2, 3.45), (xl + 0.02, yy + w2 / 2, 3.45)],
                posters[i], uvs=[(1, 0), (0, 0), (0, 1), (1, 1)])
    objs.append(ex.obj())
    export(os.path.join(OUT, "interior_supermarket.glb"), objs)

# ============================================================ men's / women's clothes boutique (پوشاک)
# References (2026-12-17; Tehran boutique decor posts on Instagram, payatechgroup men's boutique,
# bilbooard.ir Ahmadnia boutique, Tehranica bazaar clothing passage, Foroozan Azizi 11 m2 shop):
# black square-tube wall rails with garments hung side-on, face-out tees on wall arms above,
# shelf cubbies of folded jeans and sweaters, a rough wooden display table with folded stacks,
# a mirror framed with bulbs, light porcelain / wood-look floor, dark ceiling with black track
# spots and an LED cove, fitting booths with a curtain.
GARMENT_COLS = ['#1C1C1E', '#F2F2EE', '#2B4C7E', '#7A8B99', '#B23A3A', '#3F6B4A', '#C9A66B', '#5B3A29',
                '#9DB4C0', '#E6D3B3', '#4A4A52', '#D97C2B', '#6C4A7A', '#2E2E3A', '#A7C4A0', '#E8A0B4']

def tex_swatches(n=512, seed=101):
    """4 x 4 fabric swatches (denim/knit noise) — UV cells pick a garment colour."""
    img = np.zeros((n, n, 3))
    c = n // 4
    for i, h in enumerate(GARMENT_COLS):
        r, q = divmod(i, 4)
        cell = np.ones((c, c, 3)) * np.array(hexc(h))
        weave = 0.9 + 0.1 * np.sin(np.mgrid[0:c, 0:c][1] * 1.7)[..., None] * np.sin(np.mgrid[0:c, 0:c][0] * 1.7)[..., None]
        cell *= weave * (0.92 + 0.12 * fbm(c, c, 6, 3, seed + i))[..., None]
        img[r * c:(r + 1) * c, q * c:(q + 1) * c] = cell
    return np.clip(img, 0, 1)

def sw_uv(i):
    r, q = divmod(i % 16, 4)
    u0, v0 = q / 4 + 0.02, 1 - (r + 1) / 4 + 0.02
    return [(u0, v0), (u0 + 0.21, v0), (u0 + 0.21, v0 + 0.21), (u0, v0 + 0.21)]

def garment(mb, m, cx, cy, ztop, ci, along='x', length=0.72, sleeve=0.5, th=0.035):
    """A shirt/jacket hung side-on from a rail: silhouette in the plane across the rail."""
    uv = sw_uv(ci)
    hw = sleeve / 2
    prof = [(-0.07, ztop - 0.06), (0.07, ztop - 0.06), (hw, ztop - 0.14), (hw * 0.82, ztop - length),
            (-hw * 0.82, ztop - length), (-hw, ztop - 0.14)]          # (across, z)
    def P(a, z, s):
        return (cx + s, cy + a, z) if along == 'x' else (cx + a, cy + s, z)
    for s in (-th / 2, th / 2):
        pts = [P(a, z, s) for a, z in prof]
        if (s > 0) == (along == 'x'):
            pts = pts[::-1]
        mb.face(pts, m, uvs=[uv[k % 4] for k in range(len(pts))])
    for k in range(len(prof)):
        a0, z0 = prof[k]; a1, z1 = prof[(k + 1) % len(prof)]
        q = [P(a0, z0, -th / 2), P(a1, z1, -th / 2), P(a1, z1, th / 2), P(a0, z0, th / 2)]
        if along != 'x':
            q = q[::-1]
        mb.face(q, m, uvs=uv)
    # hanger hook
    mb.box(P(0, ztop - 0.02, 0), (0.008, 0.008, 0.06), m)

def folded_stack(mb, m, cx, cy, z0, n_, w=0.34, d=0.28, h=0.055, seed=0):
    rr = np.random.default_rng(abs(int(seed)))
    for k in range(n_):
        ci = int(rr.integers(16))
        z = z0 + k * h + h / 2
        ox = float(rr.uniform(-0.01, 0.01))
        x0, x1, y0, y1, za, zb = cx - w / 2 + ox, cx + w / 2 + ox, cy - d / 2, cy + d / 2, z - h / 2, z + h / 2 - 0.004
        uv = sw_uv(ci)
        for q in ([(x0, y0, za), (x1, y0, za), (x1, y0, zb), (x0, y0, zb)], [(x1, y1, za), (x0, y1, za), (x0, y1, zb), (x1, y1, zb)],
                  [(x0, y1, za), (x0, y0, za), (x0, y0, zb), (x0, y1, zb)], [(x1, y0, za), (x1, y1, za), (x1, y1, zb), (x1, y0, zb)],
                  [(x0, y0, zb), (x1, y0, zb), (x1, y1, zb), (x0, y1, zb)]):
            mb.face(q, m, uvs=uv)

# Shared with city.gd (_int_clothes): freestanding racks at Godot (±W/4, z) z in CL_RACKS, 3 m long.
CL_RACKS = [-3.5, -6.5, -9.5]

def build_clothes():
    reset()
    B._IMG_CACHE.clear(); B._MAT_CACHE.clear()
    W, D, H = 14.0, 14.0, 4.4
    t = 0.31
    xl, xr = -W / 2 + t, W / 2 - t
    yb = D - t
    floor = mat("c_floor", img=image("c_floor", tex_porcelain(512, 77)), rough=0.15)
    wall = mat("c_wall", img=image("c_wall", B.tex_plaster(256, '#E9E7E2', 4)), rough=0.85)
    feature = mat("c_feature", img=image("c_feature", B.tex_plaster(256, '#3A3D44', 6)), rough=0.8)
    ceil = mat("c_ceil", color=hexc('#26272B'), rough=0.9)
    cove = mat("c_cove", color=hexc('#FFFFFF'), rough=0.3, emit=(hexc('#FFF4E0'), 3.0))
    black = mat("c_black", color=hexc('#18181A'), rough=0.45, metal=0.6)
    wood = mat("c_wood", img=image("c_woodt", tex_wood(256, '#8A5A32', 111)), rough=0.7)
    oak = mat("c_oak", img=image("c_oak", tex_wood(256, '#C49A6C', 112)), rough=0.6)
    fab = mat("c_fabric", img=image("c_fabric", tex_swatches()), rough=0.9)
    mirror = mat("c_mirror", color=hexc('#CFD8DC'), rough=0.02, metal=1.0)
    bulb = mat("c_bulb", color=hexc('#FFF6E0'), rough=0.2, emit=(hexc('#FFE7B0'), 4.0))
    spot = mat("c_spot", color=hexc('#FFFFFF'), rough=0.2, emit=(hexc('#FFF1D6'), 6.0))
    curtain = mat("c_curtain", img=image("c_curtain", B.tex_plaster(128, '#5E7F5A', 15)), rough=0.95)
    curtain.use_backface_culling = False
    fab.use_backface_culling = False
    objs = []
    rng = np.random.default_rng(9)

    room = MB("clothes_room")
    room.face([(xl, 0.05, 0.065), (xr, 0.05, 0.065), (xr, yb, 0.065), (xl, yb, 0.065)], floor, tile=2.4)
    room.face([(xl, yb, H - 0.06), (xr, yb, H - 0.06), (xr, 0.05, H - 0.06), (xl, 0.05, H - 0.06)], ceil, tile=2.0)
    room.face([(xl, 0.05, 0.0), (xl, yb, 0.0), (xl, yb, H), (xl, 0.05, H)][::-1], wall, 1.6)
    room.face([(xr, 0.05, 0.0), (xr, yb, 0.0), (xr, yb, H), (xr, 0.05, H)], wall, 1.6)
    room.face([(xr, yb, 0.0), (xl, yb, 0.0), (xl, yb, H), (xr, yb, H)], feature, 1.6)    # dark feature back wall
    # LED cove around the ceiling edge
    room.box((xl + 0.15, yb / 2, H - 0.3), (0.3, yb, 0.04), cove)
    room.box((xr - 0.15, yb / 2, H - 0.3), (0.3, yb, 0.04), cove)
    room.box((0, yb - 0.15, H - 0.3), (W - 2 * t, 0.3, 0.04), cove)
    objs.append(room.obj())

    # black track lights
    tr = MB("clothes_track")
    for xx in (-3.5, 0.0, 3.5):
        tr.box((xx, yb / 2, H - 0.1), (0.05, yb - 1.0, 0.04), black)
        for yy in np.arange(1.2, yb - 0.6, 1.6):
            tr.lathe([(0.045, 0.0), (0.045, 0.16)], black, seg=10, c=(xx, yy, H - 0.3))
            tr.box((xx, yy, H - 0.14), (0.02, 0.02, 0.1), black)
            tr.lathe([(0.0, 0.0), (0.035, 0.0)], spot, seg=10, c=(xx, yy, H - 0.302))
    objs.append(tr.obj())

    gm = MB("clothes_garments")
    # side walls: two-level black wall rails with garments hung side-on (y runs along the wall)
    for wall_x, s in ((xl, 1), (xr, -1)):
        y0, y1 = (1.6, yb - 3.6) if s > 0 else (1.6, yb - 4.4)
        for yy in np.arange(y0, y1 + 0.01, 1.2):
            gm.box((wall_x + s * 0.02, yy, 1.5), (0.04, 0.04, 2.6), black)         # uprights
        for zr, ln in ((1.05, 0.62), (2.0, 0.62)):
            rx = wall_x + s * 0.34
            gm.box((rx, (y0 + y1) / 2, zr), (0.025, y1 - y0, 0.025), black)
            for yy in np.arange(y0, y1 + 0.01, 1.2):
                gm.box((wall_x + s * 0.17, yy, zr), (0.34, 0.025, 0.025), black)
            for yy in np.arange(y0 + 0.08, y1 - 0.04, 0.075):
                garment(gm, fab, rx, yy, zr, int(rng.integers(16)) if rng.random() < 0.3 else int(yy * 1.3) % 16,
                        along='y', length=ln, sleeve=0.46, th=0.03)
        # face-out tees high up on wall arms
        for yy in np.arange(y0 + 0.6, y1, 1.2):
            gm.box((wall_x + s * 0.15, yy, 3.15), (0.3, 0.02, 0.02), black)
            uv = sw_uv(int(rng.integers(16)))
            fx = wall_x + s * 0.06
            pts = [(fx, yy - 0.26, 2.55), (fx, yy + 0.26, 2.55), (fx, yy + 0.26, 2.98), (fx, yy + 0.36, 3.02),
                   (fx, yy + 0.1, 3.12), (fx, yy - 0.1, 3.12), (fx, yy - 0.36, 3.02), (fx, yy - 0.26, 2.98)]
            if s < 0:
                pts = pts[::-1]
            gm.face(pts, fab, uvs=[uv[k % 4] for k in range(8)])
    # freestanding black racks (the game's pick-a-garment racks)
    for gz in CL_RACKS:
        for sx in (-1, 1):
            cx, cy = sx * W / 4, -gz
            gm.box((cx, cy, 1.65), (3.0, 0.035, 0.035), black)
            for ex in (-1.5, 1.5):
                gm.box((cx + ex, cy, 0.83), (0.04, 0.04, 1.65), black)
                gm.box((cx + ex, cy, 0.02), (0.05, 0.55, 0.04), black)
            for k in range(30):
                garment(gm, fab, cx - 1.4 + k * 0.096, cy, 1.65, (k // 4 + int(gz) + sx * 3) % 16,
                        along='x', length=0.7 if k % 5 else 0.95, sleeve=0.48, th=0.032)
    objs.append(gm.obj())

    # back wall: wooden cubbies of folded jeans/sweaters + centre display table
    sh = MB("clothes_shelves")
    c0, c1 = -4.6, 2.2
    for xx in np.arange(c0, c1 + 0.01, 0.85):
        sh.box((xx, yb - 0.22, 1.25), (0.03, 0.42, 2.5), oak)
    for zz in (0.12, 0.62, 1.12, 1.62, 2.12, 2.5):
        sh.box(((c0 + c1) / 2, yb - 0.22, zz), (c1 - c0, 0.42, 0.03), oak)
    for xx in np.arange(c0 + 0.425, c1, 0.85):
        for zz in (0.135, 0.635, 1.135, 1.635, 2.135):
            folded_stack(sh, fab, xx, yb - 0.25, zz, int(rng.integers(4, 8)), 0.36, 0.3, 0.05, int(xx * 10 + zz * 7))
    # rough wooden display table (wood planks like ref 1) at Godot (0, D-2)
    tx, ty, _ = G(0, 0, -(D - 2.0))
    sh.box((tx, ty, 0.42), (2.4, 1.2, 0.84), wood, tile=0.6)
    for i in range(4):
        for j in range(2):
            folded_stack(sh, fab, tx - 0.85 + i * 0.57, ty - 0.3 + j * 0.6, 0.84, 4 + (i + j) % 3, 0.44, 0.38, 0.06, i * 5 + j)
    # bulb-framed mirror on the left wall near the back
    my = yb - 2.3
    sh.box((xl + 0.03, my, 1.45), (0.04, 0.9, 1.9), oak)
    sh.face([(xl + 0.055, my + 0.38, 0.6), (xl + 0.055, my - 0.38, 0.6), (xl + 0.055, my - 0.38, 2.3), (xl + 0.055, my + 0.38, 2.3)], mirror)
    for k in range(8):
        for sy in (-0.43, 0.43):
            sh.lathe([(0.0, 0.0), (0.035, 0.02), (0.035, 0.05), (0.0, 0.07)], bulb, seg=8, c=(xl + 0.06, my + sy, 0.65 + k * 0.22))
    # fitting booth frame + curtains (the game puts its own mirror + point here: Godot (W/2-1.15, D-2))
    fx0 = xr - 1.95
    fy0, fy1 = yb - 3.15, yb - 0.85
    for yy in (fy0, fy1):
        sh.box((xr - 0.97, yy, 1.25), (1.9, 0.06, 2.5), oak)
    sh.box((fx0, (fy0 + fy1) / 2, 2.45), (0.03, fy1 - fy0, 0.03), black)
    # gathered curtain (half drawn) as a pleated strip
    pts = []
    n_ = 14
    for k in range(n_ + 1):
        yy = fy0 + 0.05 + k * 0.06
        pts.append((fx0 + (0.04 if k % 2 else -0.04), yy))
    for k in range(n_):
        (x0, y0), (x1, y1) = pts[k], pts[k + 1]
        sh.face([(x0, y0, 0.12), (x1, y1, 0.12), (x1, y1, 2.42), (x0, y0, 2.42)], curtain, tile=1.0)
    objs.append(sh.obj())
    export(os.path.join(OUT, "interior_clothes.glb"), objs)

# ============================================================ mobile phone shop (موبایل‌فروشی)
# References (2026-12-17; divar.ir Tehran mobile-shop decor listing, payatechgroup mobile shop
# projects, salamsakhteman "40 mobile shop designs", Instagram decor reels): wood-veneer wall
# cabinets with warm LED strips under every shelf full of boxed phones, glass-top showcases with
# phones on little stands and a glowing kick, grey concrete-look brand panels, a slatwall of
# hanging cases/chargers/earbuds, a green plant wall + wooden slats, potted plants, a stool.
def tex_phonebox(w=1024, h=128, seed=121):
    rng = np.random.default_rng(seed)
    img = np.ones((h, w, 3)) * np.array(hexc('#3A2A1C'))
    x = 0
    while x < w:
        bw = int(rng.integers(44, 60))
        dark = rng.random() < 0.45
        base = np.array(hexc('#16161A' if dark else '#F4F4F2'))
        top = int(h * rng.uniform(0.08, 0.2))
        img[top:h, x:x + bw - 4] = base
        # phone picture on the box front
        px0, px1 = x + bw // 2 - bw // 5, x + bw // 2 + bw // 5
        img[top + 14:h - 14, px0:px1] = np.array(hexc(['#6A5ACD', '#2B6CB0', '#C0C0C8', '#E8B4C8', '#3C8C6A'][int(rng.integers(5))]))
        img[top + 18:h - 18, px0 + 2:px1 - 2] *= 0.75
        x += bw
    img *= (0.95 + 0.06 * fbm(h, w, 12, 2, seed))[..., None]
    return np.clip(img, 0, 1)

def tex_screen(n=128, seed=131):
    y, x = np.mgrid[0:n, 0:n] / n
    img = np.stack([0.15 + 0.5 * x, 0.2 + 0.3 * y, 0.6 + 0.35 * (1 - x)], -1)
    for k in range(4):
        for j in range(4):
            cx, cy = 0.2 + j * 0.2, 0.3 + k * 0.15
            img[(np.abs(x - cx) < 0.06) & (np.abs(y - cy) < 0.05)] = np.array(hexc(['#FFFFFF', '#FFD54F', '#4FC3F7', '#81C784'][(k + j) % 4]))
    return np.clip(img, 0, 1)

def tex_leaves(n=256, seed=141):
    img = np.ones((n, n, 3)) * np.array(hexc('#2F6B2A'))
    f = fbm(n, n, 24, 4, seed)
    img *= (0.55 + 0.8 * f)[..., None]
    img[..., 1] *= 1.08
    return np.clip(img, 0, 1)

def build_phone():
    reset()
    B._IMG_CACHE.clear(); B._MAT_CACHE.clear()
    W, D, H = 10.0, 12.0, 4.4
    t = 0.31
    xl, xr = -W / 2 + t, W / 2 - t
    yb = D - t
    floor = mat("p_floor", img=image("p_floor", tex_porcelain(512, 79)), rough=0.12)
    wall = mat("p_wall", img=image("p_wall", B.tex_plaster(256, '#D9D6D0', 8)), rough=0.85)
    concrete = mat("p_conc", img=image("p_conc", B.tex_plaster(256, '#8C8F93', 12)), rough=0.8)
    ceil = mat("p_ceil", color=hexc('#F2F2F0'), rough=0.9)
    veneer = mat("p_veneer", img=image("p_veneer", tex_wood(256, '#B9874F', 151)), rough=0.5)
    dark = mat("p_dark", color=hexc('#2A2A2E'), rough=0.4)
    led = mat("p_led", color=hexc('#FFE2A8'), rough=0.3, emit=(hexc('#FFC870'), 4.0))
    spot = mat("p_spot", color=hexc('#FFFFFF'), rough=0.2, emit=(hexc('#FFF6E6'), 6.0))
    boxes = mat("p_boxes", img=image("p_boxes", tex_phonebox()), rough=0.4)
    screen = mat("p_screen", img=image("p_screen", tex_screen()), rough=0.1, emit=(hexc('#8FB8FF'), 0.0))
    body = mat("p_body", color=hexc('#1E1E22'), rough=0.25, metal=0.6)
    glass = mat("p_glass", color=hexc('#E3F2F8'), rough=0.03, alpha=0.15)
    glass.use_backface_culling = False
    white = mat("p_white", color=hexc('#F7F7F5'), rough=0.35)
    slat = mat("p_slat", color=hexc('#E9E9E6'), rough=0.6)
    chrome = mat("p_chrome", color=hexc('#C8CCD0'), rough=0.15, metal=1.0)
    leaves = mat("p_leaves", img=image("p_leaves", tex_leaves()), rough=0.9)
    pot = mat("p_pot", color=hexc('#4B4B50'), rough=0.6)
    packs = [mat("p_pack%d" % i, color=hexc(c), rough=0.4) for i, c in
             enumerate(['#111111', '#D32F2F', '#1976D2', '#FAFAFA', '#7B1FA2', '#FFB300'])]
    objs = []
    rng = np.random.default_rng(3)

    room = MB("phone_room")
    room.face([(xl, 0.05, 0.065), (xr, 0.05, 0.065), (xr, yb, 0.065), (xl, yb, 0.065)], floor, tile=2.4)
    room.face([(xl, yb, H - 0.06), (xr, yb, H - 0.06), (xr, 0.05, H - 0.06), (xl, 0.05, H - 0.06)], ceil, tile=2.0)
    room.face([(xl, 0.05, 0.0), (xl, yb, 0.0), (xl, yb, H), (xl, 0.05, H)][::-1], wall, 1.6)
    room.face([(xr, 0.05, 0.0), (xr, yb, 0.0), (xr, yb, H), (xr, 0.05, H)], wall, 1.6)
    room.face([(xr, yb, 0.0), (xl, yb, 0.0), (xl, yb, H), (xr, yb, H)], concrete, 1.6)
    # wooden slats on the back wall behind the till + glowing ceiling recess
    for k in range(26):
        x = -2.6 + k * 0.2
        room.box((x, yb - 0.04, 1.9), (0.09, 0.06, 3.0), veneer, tile=0.5)
    room.box((0, yb - 0.1, 3.5), (5.4, 0.05, 0.04), led)
    for (xx, yy) in [(a, b) for a in (-2.8, 0.0, 2.8) for b in (1.6, 4.4, 7.2, 10.0)]:
        room.lathe([(0.0, 0.0), (0.06, 0.0)], spot, seg=12, c=(xx, yy, H - 0.065))
    objs.append(room.obj())

    # left wall: four lit wooden cabinets full of boxed phones
    cb = MB("phone_cabinets")
    for i in range(4):
        y0 = 1.2 + i * 1.5
        y1 = y0 + 1.4
        x0 = xl + 0.02
        cb.box((x0 + 0.21, y0 + 0.02, 1.35), (0.42, 0.04, 2.7), veneer)
        cb.box((x0 + 0.21, y1 - 0.02, 1.35), (0.42, 0.04, 2.7), veneer)
        cb.box((x0 + 0.21, (y0 + y1) / 2, 2.72), (0.42, y1 - y0, 0.06), veneer)
        cb.box((x0 + 0.21, (y0 + y1) / 2, 0.35), (0.42, y1 - y0, 0.7), veneer)
        cb.face([(x0 + 0.02, y1, 0.7), (x0 + 0.02, y0, 0.7), (x0 + 0.02, y0, 2.69), (x0 + 0.02, y1, 2.69)], dark)
        for k, z in enumerate((0.72, 1.12, 1.52, 1.92, 2.32)):
            cb.box((x0 + 0.21, (y0 + y1) / 2, z), (0.4, y1 - y0 - 0.08, 0.025), glass)
            cb.box((x0 + 0.4, (y0 + y1) / 2, z + 0.37), (0.01, y1 - y0 - 0.1, 0.012), led)   # LED under the next shelf
            u0 = float(rng.uniform(0, 0.6)); L = y1 - y0 - 0.12
            cb.face([(x0 + 0.36, y0 + 0.06, z + 0.015), (x0 + 0.36, y1 - 0.06, z + 0.015), (x0 + 0.36, y1 - 0.06, z + 0.3), (x0 + 0.36, y0 + 0.06, z + 0.3)][::-1],
                    boxes, uvs=[(u0 + L / 2.0, 0), (u0, 0), (u0, 1), (u0 + L / 2.0, 1)][::-1])
            cb.box((x0 + 0.2, (y0 + y1) / 2, z + 0.16), (0.3, L, 0.29), dark, skip=('front', 'back', 'right'))
    objs.append(cb.obj())

    # right wall: slatwall of hanging accessories + plant wall strip
    sw = MB("phone_slatwall")
    sx = xr - 0.03
    y0, y1 = 1.2, 6.6
    for zz in np.arange(0.9, 2.7, 0.15):
        sw.box((sx, (y0 + y1) / 2, zz), (0.04, y1 - y0, 0.11), slat)
    for zz in (1.1, 1.5, 1.9, 2.3):
        for yy in np.arange(y0 + 0.2, y1 - 0.1, 0.24):
            sw.box((sx - 0.1, yy, zz + 0.12), (0.2, 0.006, 0.006), chrome)
            pm = packs[int(rng.integers(len(packs)))]
            sw.box((sx - 0.06, yy, zz), (0.02, 0.15, 0.22), pm)
            sw.box((sx - 0.072, yy, zz - 0.02), (0.005, 0.07, 0.12), white)
    sw.box((sx - 0.01, (y0 + y1) / 2, 2.85), (0.04, y1 - y0, 0.28), dark)
    # plant wall
    pw0, pw1 = 7.0, 9.0
    sw.face([(xr - 0.05, pw0, 0.1), (xr - 0.05, pw1, 0.1), (xr - 0.05, pw1, 3.4), (xr - 0.05, pw0, 3.4)], leaves, tile=1.0)
    for k in range(9):
        yy = pw1 + 0.15 + k * 0.13
        if yy > yb - 0.4:
            break
        sw.box((xr - 0.06, yy, 1.9), (0.08, 0.07, 3.0), veneer, tile=0.5)
    objs.append(sw.obj())

    # two glass-top showcases with phones on stands (Godot (-2.4, -4.0) and (2.1, -4.0), 2.6 x 0.8)
    sc = MB("phone_showcases")
    for gx in (-W / 2 + 2.6, -W / 2 + 7.1):
        bx, by, _ = G(gx, 0, -4.0)
        sc.box((bx, by, 0.38), (2.6, 0.8, 0.66), veneer)
        sc.box((bx, by - 0.402, 0.38), (1.6, 0.01, 0.44), concrete)
        sc.box((bx, by - 0.41, 0.06), (2.5, 0.02, 0.02), led)
        sc.box((bx, by, 0.72), (2.6, 0.8, 0.02), white)
        sc.box((bx, by, 1.0), (2.6, 0.8, 0.02), glass)
        for sxs in (-1.29, 1.29):
            sc.box((bx + sxs, by, 0.86), (0.02, 0.8, 0.28), glass)
        for syy in (-0.39, 0.39):
            sc.box((bx, by + syy, 0.86), (2.6, 0.02, 0.28), glass)
        for k in range(8):
            px = bx - 1.05 + k * 0.3
            for row, pyo in enumerate((-0.15, 0.17)):
                sc.box((px, by + pyo + 0.03, 0.75), (0.06, 0.06, 0.04), chrome)
                # phone leaning back ~20 degrees
                a = math.radians(20)
                h_, w_ = 0.16, 0.075
                c0 = (px, by + pyo, 0.74)
                pts = [(px - w_ / 2, by + pyo, 0.74), (px + w_ / 2, by + pyo, 0.74),
                       (px + w_ / 2, by + pyo + h_ * math.sin(a), 0.74 + h_ * math.cos(a)),
                       (px - w_ / 2, by + pyo + h_ * math.sin(a), 0.74 + h_ * math.cos(a))]
                sc.face(pts, screen, uvs=[(0, 0), (1, 0), (1, 1), (0, 1)])
                sc.face([(p[0], p[1] + 0.006, p[2] - 0.002) for p in pts][::-1], body)
    objs.append(sc.obj())

    # potted plants + a stool
    ex = MB("phone_extras")
    for (gx, gz) in ((-W / 2 + 0.7, -0.9), (W / 2 - 0.7, -0.9)):
        x, y, _ = G(gx, 0, gz)
        ex.lathe([(0.18, 0.0), (0.22, 0.45), (0.0, 0.45)], pot, seg=12, c=(x, y, 0.0))
        for k in range(7):
            a = k / 7 * 2 * math.pi
            ex.face([(x, y, 0.45), (x + 0.32 * math.cos(a), y + 0.32 * math.sin(a), 1.05 + 0.15 * (k % 2)),
                     (x + 0.32 * math.cos(a + 0.4), y + 0.32 * math.sin(a + 0.4), 1.2)], leaves)
    sx_, sy_, _ = G(1.6, 0, -D + 2.9)
    ex.lathe([(0.2, 0.0), (0.03, 0.05), (0.03, 0.68), (0.19, 0.7), (0.19, 0.76), (0.0, 0.77)], dark, seg=14, c=(sx_, sy_, 0.0))
    objs.append(ex.obj())
    export(os.path.join(OUT, "interior_phone.glb"), objs)

# ============================================================ sangak bakery props (نانوایی سنگکی)
# References (2026-12-17; Wikipedia "Sangak" bakery photo, Shahrara News Saadabad 50-year-old
# ovens, damirco sangak oven product photos, Instagram shater reels): a big vaulted oven clad in
# alternating brown/cream brick (checker), dark-brick arch around a wide mouth, glowing bed of
# hot pebbles inside with a sangak on it, granite ledge in front, a steel dough tub, long wooden
# peel; customers cool the bread on a slanted stainless rack.
def tex_checker_brick(n=512, seed=161):
    rng = np.random.default_rng(seed)
    img = np.ones((n, n, 3)) * np.array(hexc('#D8CDBA'))      # mortar
    rows, cols = 16, 8
    bh, bw = n // rows, n // cols
    for r in range(rows):
        off = (bw // 2) if r % 2 else 0
        for c in range(cols + 1):
            x0 = c * bw - off + 2; x1 = x0 + bw - 4
            y0 = r * bh + 2; y1 = y0 + bh - 4
            x0c, x1c = max(0, x0), min(n, x1)
            if x1c <= x0c:
                continue
            col = ['#6E4A36', '#E7D9C0', '#8B5E43', '#CFBFA3'][(r + c) % 2 * 1 + (r % 4 == 1) * 2 % 4]
            img[y0:y1, x0c:x1c] = np.array(hexc(col)) * rng.uniform(0.88, 1.06)
    img *= (0.9 + 0.12 * fbm(n, n, 10, 3, seed))[..., None]
    return np.clip(img, 0, 1)

def tex_pebbles(n=256, seed=171):
    rng = np.random.default_rng(seed)
    img = np.ones((n, n, 3)) * np.array(hexc('#3A1E10'))
    yy, xx = np.mgrid[0:n, 0:n]
    for _ in range(420):
        cx, cy, r = rng.integers(n), rng.integers(n), rng.integers(4, 10)
        m = (xx - cx) ** 2 + (yy - cy) ** 2 < r * r
        img[m] = np.array(hexc(['#C8661E', '#E08A2E', '#8F4A22', '#F2B04A'][int(rng.integers(4))]))
    return np.clip(img, 0, 1)

def tex_sangak(n=256, seed=181):
    rng = np.random.default_rng(seed)
    img = np.ones((n, n, 3)) * np.array(hexc('#D9A55C'))
    img *= (0.85 + 0.25 * fbm(n, n, 8, 4, seed))[..., None]
    yy, xx = np.mgrid[0:n, 0:n]
    for _ in range(160):      # pebble dimples, browned
        cx, cy, r = rng.integers(n), rng.integers(n), rng.integers(3, 7)
        m = (xx - cx) ** 2 + (yy - cy) ** 2 < r * r
        img[m] *= 0.62
    for _ in range(300):      # sesame
        cx, cy = rng.integers(n), rng.integers(n)
        img[cy:cy + 2, cx:cx + 3] = np.array(hexc('#F3E3B8'))
    return np.clip(img, 0, 1)

def bread(mb, m, cx, cy, z, L=0.9, Wd=0.42, tilt=0.0, seg=18, along='y'):
    """Sangak: long rounded-triangle sheet, optionally tilted about the X axis (radians)."""
    pts = []
    for k in range(seg):
        a = k / seg * 2 * math.pi
        u = math.cos(a); v = math.sin(a)
        w = Wd / 2 * (0.75 + 0.25 * u)                # narrower at one end
        px, py = v * w, u * L / 2
        if along == 'x':
            px, py = py, px
        pz = z + py * math.sin(tilt)
        py2 = py * math.cos(tilt)
        pts.append((cx + px, cy + py2, pz))
    uvs = [(0.5 + 0.5 * math.sin(k / seg * 2 * math.pi), 0.5 + 0.5 * math.cos(k / seg * 2 * math.pi)) for k in range(seg)]
    mb.face(pts, m, uvs=uvs)
    mb.face([(p[0], p[1], p[2] - 0.006) for p in pts][::-1], m, uvs=uvs[::-1])

def build_bakery_items():
    reset()
    B._IMG_CACHE.clear(); B._MAT_CACHE.clear()
    chk = mat("b_check", img=image("b_check", tex_checker_brick()), rough=0.8)
    dark = mat("b_darkbrick", img=image("b_darkbrick", B.tex_brick(256, '#4A3A34', '#2A2420', 10, 4)), rough=0.85)
    inner = mat("b_inner", color=hexc('#C2652A'), rough=0.9, emit=(hexc('#FF7A2A'), 0.9))
    peb = mat("b_peb", img=image("b_peb", tex_pebbles()), rough=0.9, emit=(hexc('#FF6A1A'), 0.7))
    granite = mat("b_granite", img=image("b_granite", B.tex_stone(256, '#9A958C', 3, 1, 1)), rough=0.35)
    sang = mat("b_sangak", img=image("b_sangak", tex_sangak()), rough=0.8)
    sang.use_backface_culling = False
    steel = mat("b_steel", color=hexc('#C9CDD1'), rough=0.25, metal=0.9)
    wood = mat("b_peel", img=image("b_peel", tex_wood(128, '#A87A48', 191)), rough=0.7)
    dough = mat("b_dough", color=hexc('#EADBC0'), rough=0.9)
    sack = mat("b_sack", img=image("b_sack", B.tex_plaster(128, '#E8E1D0', 19)), rough=0.95)

    ov = MB("sangak_oven")
    Wd, Dp, Hh, ledge = 2.4, 1.4, 2.1, 0.78
    # body (clad), leaving the front for the arch frame
    ov.box((0, Dp / 2, ledge / 2), (Wd, Dp, ledge), chk, tile=0.9, skip=('front',))
    ov.face([(-Wd / 2, 0, 0), (Wd / 2, 0, 0), (Wd / 2, 0, ledge - 0.06), (-Wd / 2, 0, ledge - 0.06)], chk, tile=0.9)
    ov.box((0, Dp / 2 + 0.05, (ledge + Hh) / 2), (Wd, Dp - 0.1, Hh - ledge), chk, tile=0.9, skip=('front', 'bottom'))
    # granite ledge (the shater's work shelf)
    ov.box((0, -0.12, ledge - 0.03), (Wd + 0.1, 0.4, 0.06), granite, tile=0.8)
    # arch frame on the front: pillars + voussoir ring + spandrels
    mw, mh0, rad = 1.3, ledge + 0.02, 0.65
    spring = mh0 + 0.25
    yf = 0.05
    ov.box((-(mw / 2 + 0.275), yf, (mh0 + Hh) / 2), (0.55, 0.1, Hh - mh0), dark, tile=0.6)
    ov.box(((mw / 2 + 0.275), yf, (mh0 + Hh) / 2), (0.55, 0.1, Hh - mh0), dark, tile=0.6)
    segs = 12
    for k in range(segs):
        a0 = math.pi * k / segs; a1 = math.pi * (k + 1) / segs
        r0, r1 = rad, rad + 0.18
        p = [(math.cos(a0) * r0, spring + math.sin(a0) * r0), (math.cos(a1) * r0, spring + math.sin(a1) * r0),
             (math.cos(a1) * r1, spring + math.sin(a1) * r1), (math.cos(a0) * r1, spring + math.sin(a0) * r1)]
        ov.face([(x, yf - 0.05, z) for x, z in p][::-1], dark, tile=0.4)
        top = Hh
        q = [(math.cos(a0) * r1, spring + math.sin(a0) * r1), (math.cos(a1) * r1, spring + math.sin(a1) * r1),
             (math.cos(a1) * r1, top), (math.cos(a0) * r1, top)]
        ov.face([(x, yf - 0.05, z) for x, z in q][::-1], chk, tile=0.9)
        # intrados (inside of the arch, glowing)
        ov.face([(math.cos(a0) * r0, yf - 0.05, spring + math.sin(a0) * r0), (math.cos(a1) * r0, yf - 0.05, spring + math.sin(a1) * r0),
                 (math.cos(a1) * r0, Dp - 0.15, spring + math.sin(a1) * r0), (math.cos(a0) * r0, Dp - 0.15, spring + math.sin(a0) * r0)], inner)
    for sx in (-1, 1):
        ov.face([(sx * rad, yf - 0.05, mh0), (sx * rad, Dp - 0.15, mh0), (sx * rad, Dp - 0.15, spring), (sx * rad, yf - 0.05, spring)][::(1 if sx > 0 else -1)], inner)
    ov.face([(-rad, Dp - 0.15, mh0), (rad, Dp - 0.15, mh0), (rad, Dp - 0.15, spring + rad), (-rad, Dp - 0.15, spring + rad)][::-1], inner)
    ov.face([(-rad, yf - 0.05, mh0), (rad, yf - 0.05, mh0), (rad, Dp - 0.15, mh0 + 0.12), (-rad, Dp - 0.15, mh0 + 0.12)], peb, tile=0.6)
    bread(ov, sang, 0.05, 0.75, mh0 + 0.1, 0.9, 0.42, tilt=0.12)
    # steel dough tub + peel leaning on the oven
    ov.lathe([(0.0, 0.0), (0.22, 0.0), (0.32, 0.28), (0.34, 0.3), (0.0, 0.3)], steel, seg=18, c=(-Wd / 2 - 0.45, -0.3, 0.55))
    ov.lathe([(0.3, 0.27), (0.0, 0.27)], dough, seg=18, c=(-Wd / 2 - 0.45, -0.3, 0.55))
    for k in range(3):
        a = k * 2 * math.pi / 3
        ov.box((-Wd / 2 - 0.45 + 0.2 * math.cos(a), -0.3 + 0.2 * math.sin(a), 0.275), (0.03, 0.03, 0.55), steel)
    ov.box((Wd / 2 + 0.12, -0.05, 1.3), (0.04, 0.04, 2.5), wood)
    ov.box((Wd / 2 + 0.12, -0.05, 0.12), (0.3, 0.02, 0.4), wood)
    # flour sacks
    for k, (x, y) in enumerate(((-Wd / 2 - 0.5, 0.6), (-Wd / 2 - 0.5, 1.15))):
        ov.lathe([(0.0, 0.0), (0.26, 0.0), (0.28, 0.35), (0.22, 0.62), (0.0, 0.66)], sack, seg=10, c=(x, y, 0.0))
    export(os.path.join(ITEMS, "sangak_oven.glb"), [ov.obj()])

    reset()
    B._IMG_CACHE.clear(); B._MAT_CACHE.clear()
    sang = mat("b_sangak", img=image("b_sangak", tex_sangak()), rough=0.8)
    sang.use_backface_culling = False
    steel = mat("b_steel", color=hexc('#C9CDD1'), rough=0.25, metal=0.9)
    rk = MB("bread_rack")
    # slanted stainless rack: 1.6 wide, top tilts toward the customer
    L, Dd = 1.6, 0.8
    tilt = math.radians(28)
    for sx in (-1, 1):
        rk.box((sx * L / 2, 0.0, 0.42), (0.04, 0.04, 0.84), steel)
        rk.box((sx * L / 2, Dd * math.cos(tilt), 0.42 + Dd * math.sin(tilt) / 2), (0.04, 0.04, 0.84 + Dd * math.sin(tilt)), steel)
    z0 = 0.84
    for k in range(9):
        yy = k / 8 * Dd
        rk.box((0, yy * math.cos(tilt), z0 + yy * math.sin(tilt)), (L, 0.015, 0.015), steel)
    for sx in np.linspace(-L / 2, L / 2, 6):
        rk.face([(sx - 0.006, 0, z0), (sx + 0.006, 0, z0), (sx + 0.006, Dd * math.cos(tilt), z0 + Dd * math.sin(tilt)),
                 (sx - 0.006, Dd * math.cos(tilt), z0 + Dd * math.sin(tilt))], steel)
    for k, x in enumerate((-0.52, 0.0, 0.52)):
        bread(rk, sang, x, Dd * math.cos(tilt) / 2, z0 + Dd * math.sin(tilt) / 2 + 0.02, 0.78, 0.4, tilt=tilt, seg=16)
    export(os.path.join(ITEMS, "bread_rack.glb"), [rk.obj()])

# ============================================================ covered bazaar (بازار سرپوشیده)
# References (2026-12-17; Alamy "porcelain stores in Tehran Grand Bazaar", Tehran Grand Bazaar
# entrance and corridor photos, Tabriz bazaar corridor photos): a long brick corridor of repeated
# bays, each bay roofed by a pointed brick vault with a skylight (rowzan) at its crown and a brick
# rib between bays; shops (hojreh) on both sides behind pointed arches, coloured-glass (orsi)
# windows in the upper arches, stone floor, brass lanterns hanging down the middle, goods spilling
# out: spice barrels, hung carpets, copper/porcelain shelves, fabric bolts; tiled pishtaq portal.
def tex_orsi(n=256, seed=201):
    img = np.ones((n, n, 3)) * np.array(hexc('#3A2616'))
    cols = ['#C62828', '#1565C0', '#F9A825', '#2E7D32', '#E8EAF6']
    k = 6
    c = n // k
    rng = np.random.default_rng(seed)
    for i in range(k):
        for j in range(k):
            img[i * c + 3:(i + 1) * c - 3, j * c + 3:(j + 1) * c - 3] = np.array(hexc(cols[int(rng.integers(len(cols)))]))
    return img

def tex_fabric(n=128, c='#8E244D', seed=211):
    y, x = np.mgrid[0:n, 0:n] / n
    base = np.array(hexc(c))
    img = base * (0.85 + 0.15 * np.sin(x * 40)[..., None])
    return np.clip(img, 0, 1)

def _pointed(half, rise, seg=10, z0=0.0):
    """pointed-arch profile from (-half, z0) over the apex to (half, z0); returns [(x, z)]."""
    # two arcs centred at (+e, z0) / (-e, z0): R = half + e, rise^2 = R^2 - e^2
    e = (rise * rise - half * half) / (2 * half)
    R = half + e
    out = []
    a_apex = math.atan2(rise, -e)
    for k in range(seg + 1):
        a = math.pi + (a_apex - math.pi) * k / seg
        out.append((e + R * math.cos(a), z0 + R * math.sin(a)))
    right = [(-x, z) for (x, z) in reversed(out[:-1])]
    return out + right

def build_bazaar():
    reset()
    B._IMG_CACHE.clear(); B._MAT_CACHE.clear()
    NB, BAY = 8, 4.0
    L = NB * BAY
    HW = 3.0               # corridor half width
    SD = 3.0               # shop depth
    SPR = 5.2              # vault springing height
    RISE = 3.2
    brick = mat("bz_brick", img=image("bz_brick", B.tex_brick(512, '#C79A68', '#E6D5B5', 16, 8, 31)), rough=0.85)
    rib = mat("bz_rib", img=image("bz_rib", B.tex_brick(256, '#A8764A', '#D8C3A0', 10, 4, 32)), rough=0.85)
    kahgel = mat("bz_kahgel", img=image("bz_kahgel", B.tex_plaster(256, '#BFA27C', 33)), rough=0.95)
    floor = mat("bz_floor", img=image("bz_floor", B.tex_stone(512, '#B9AE9A', 34, 6, 4)), rough=0.6)
    sky = mat("bz_sky", color=hexc('#FFF6DE'), rough=0.2, emit=(hexc('#FFF3D6'), 5.0))
    orsi = mat("bz_orsi", img=image("bz_orsi", tex_orsi()), rough=0.2, emit=(hexc('#FFFFFF'), 0.0))
    tile = mat("bz_tile", img=image("bz_tile", B.tex_girih(512)), rough=0.3)
    wood = mat("bz_wood", img=image("bz_wood", tex_wood(128, '#6B4426', 202)), rough=0.6)
    brass = mat("bz_brass", color=hexc('#C9A043'), rough=0.3, metal=0.9)
    lampglow = mat("bz_lamp", color=hexc('#FFD27A'), rough=0.3, emit=(hexc('#FFB84A'), 5.0))
    carpet = mat("bz_carpet", img=image("bz_carpet", B.tex_carpet(512, 41)), rough=0.9)
    carpet2 = mat("bz_carpet2", img=image("bz_carpet2", B.tex_carpet(512, 77)), rough=0.9)
    copper = mat("bz_copper", color=hexc('#B66A3C'), rough=0.3, metal=0.9)
    china = mat("bz_china", img=image("bz_china", tex_plate(256, 43)), rough=0.2)
    sackm = mat("bz_sack", img=image("bz_sack", B.tex_plaster(128, '#D9C9A6', 44)), rough=0.95)
    spices = [mat("bz_sp%d" % i, color=hexc(c), rough=0.95) for i, c in
              enumerate(['#C0392B', '#E67E22', '#F1C40F', '#7D5A3C', '#556B2F', '#8E44AD'])]
    fabrics = [mat("bz_fab%d" % i, img=image("bz_fab%d" % i, tex_fabric(128, c, 211 + i)), rough=0.8) for i, c in
               enumerate(['#8E244D', '#1F4E79', '#C9A227', '#2E6B3A', '#B03A2E', '#EDE3D1'])]
    dark = mat("bz_dark", color=hexc('#1E1712'), rough=0.9)
    objs = []
    rng = np.random.default_rng(9)
    prof = _pointed(HW, RISE, 10, SPR)

    sh = MB("bazaar_shell")
    sh.face([(-HW, 0, 0.02), (HW, 0, 0.02), (HW, L, 0.02), (-HW, L, 0.02)], floor, tile=3.0)
    # vault strips (inside brick, outside kahgel), ribs and skylights per bay
    for b in range(NB):
        y0, y1 = b * BAY, (b + 1) * BAY
        for k in range(len(prof) - 1):
            (xa, za), (xb, zb) = prof[k], prof[k + 1]
            sh.face([(xa, y0, za), (xa, y1, za), (xb, y1, zb), (xb, y0, zb)], brick, tile=1.6)
            o = 0.35
            sh.face([(xa * (1 + o / HW), y0, za + o), (xb * (1 + o / HW), y0, zb + o), (xb * (1 + o / HW), y1, zb + o), (xa * (1 + o / HW), y1, za + o)], kahgel, tile=2.0)
        # rib (transverse arch) at the start of each bay
        for k in range(len(prof) - 1):
            (xa, za), (xb, zb) = prof[k], prof[k + 1]
            for yy in (y0 + 0.02, y0 + 0.36):
                sh.face([(xa, yy, za - 0.25), (xb, yy, zb - 0.25), (xb, yy, zb), (xa, yy, za)][::(1 if yy > y0 + 0.1 else -1)], rib, tile=0.8)
            sh.face([(xa, y0 + 0.02, za - 0.25), (xa, y0 + 0.36, za - 0.25), (xb, y0 + 0.36, zb - 0.25), (xb, y0 + 0.02, zb - 0.25)][::-1], rib, tile=0.8)
        # skylight: octagonal glowing disc just under the crown + little drum on the roof
        cy = (y0 + y1) / 2
        apex = SPR + RISE
        pts = [(0.55 * math.cos(a), cy + 0.55 * math.sin(a), apex - 0.08) for a in np.linspace(0, 2 * math.pi, 9)[:-1]]
        sh.face(pts[::-1], sky)
        sh.lathe([(0.75, apex + 0.2), (0.75, apex + 0.75), (0.0, apex + 0.95)], kahgel, seg=8, c=(0, cy, 0))
    # side walls with pointed shop arches; upper arch glazed with orsi
    for side in (-1, 1):
        x = side * HW
        for b in range(NB):
            y0, y1 = b * BAY, (b + 1) * BAY
            # piers
            sh.box((x, y0 + 0.4, SPR / 2), (0.5, 0.8, SPR), brick, tile=1.6)
            # spandrel over the shop opening with a pointed arch top at 3.6
            ap = _pointed(1.6, 1.2, 8, 2.4)
            for k in range(len(ap) - 1):
                (ya, za), (yb, zb) = ap[k], ap[k + 1]
                cyy = (y0 + 0.8 + y1) / 2
                sh.face([(x, cyy + ya, za), (x, cyy + yb, zb), (x, cyy + yb, SPR), (x, cyy + ya, SPR)][::side], brick, tile=1.6)
            # orsi window in the upper wall
            cyy = (y0 + 0.8 + y1) / 2
            sh.face([(x - side * 0.03, cyy - 0.7, 4.05), (x - side * 0.03, cyy + 0.7, 4.05), (x - side * 0.03, cyy + 0.7, 5.0), (x - side * 0.03, cyy - 0.7, 5.0)][::side], orsi,
                    uvs=[(0, 0), (1, 0), (1, 1), (0, 1)][::side])
            # shop: floor platform, back + side walls, ceiling, wooden shutter box on top
            sx0, sx1 = x, x + side * SD
            sh.box(((sx0 + sx1) / 2, cyy, 0.15), (SD, 3.2, 0.3), mat("bz_stone2", img=image("bz_stone2", B.tex_stone(256, '#A99D88', 35, 4, 2)), rough=0.6), tile=1.5)
            sh.face([(sx1, cyy - 1.6, 0.3), (sx1, cyy + 1.6, 0.3), (sx1, cyy + 1.6, 3.6), (sx1, cyy - 1.6, 3.6)][::-side], brick, tile=1.6)
            sh.face([(sx0, cyy - 1.6, 3.6), (sx1, cyy - 1.6, 3.6), (sx1, cyy + 1.6, 3.6), (sx0, cyy + 1.6, 3.6)][::-side], brick, tile=1.6)
            for sy in (-1.6, 1.6):
                sh.face([(sx0, cyy + sy, 0.3), (sx1, cyy + sy, 0.3), (sx1, cyy + sy, 3.6), (sx0, cyy + sy, 3.6)][::(side if sy > 0 else -side)], brick, tile=1.6)
            sh.box((x + side * 0.05, cyy, 2.3), (0.1, 3.2, 0.12), wood)
        sh.box((x, L - 0.1, SPR / 2), (0.5, 0.2, SPR), brick, tile=1.6)
        # outer wall + flat roof over the shops
        ox = side * (HW + SD + 0.15)
        sh.box((ox, L / 2, 2.85), (0.3, L, 5.7), kahgel, tile=2.0)
        sh.face([(side * HW, 0, 5.6), (ox, 0, 5.6), (ox, L, 5.6), (side * HW, L, 5.6)][::side], kahgel, tile=2.0)
    # far end: blind wall with a dark arch (the bazaar goes on)
    endp = _pointed(HW, RISE, 10, SPR)
    sh.face([(-HW, L, 0), (HW, L, 0), (HW, L, SPR)] + [(x, L, z) for x, z in reversed(endp)][1:-1] + [(-HW, L, SPR)], brick, tile=1.6)
    dp = _pointed(1.4, 1.0, 8, 2.6)
    sh.face([(-1.4, L - 0.05, 0.02), (1.4, L - 0.05, 0.02)] + [(x, L - 0.05, z) for x, z in reversed(dp)], dark)
    # pishtaq portal at the entrance (y = 0, facing -y): brick block with tiled frame + pointed arch
    PW, PH = 9.0, 10.5
    portal = _pointed(HW, RISE, 12, SPR)
    face = [(-PW, -0.01, 0), (-HW, -0.01, 0), (-HW, -0.01, SPR)] + [(x, -0.01, z) for x, z in portal][1:-1] + [(HW, -0.01, SPR), (HW, -0.01, 0), (PW, -0.01, 0), (PW, -0.01, PH), (-PW, -0.01, PH)]
    sh.face(face[::-1], brick, tile=1.6)
    for k in range(len(portal) - 1):
        (xa, za), (xb, zb) = portal[k], portal[k + 1]
        sh.face([(xa, -0.02, za), (xb, -0.02, zb), (xb * 1.18, -0.02, zb + 0.55), (xa * 1.18, -0.02, za + 0.55)][::-1], tile, tile=1.2)
    sh.box((0, -0.05, PH - 0.9), (PW * 1.6, 0.1, 1.1), tile, tile=1.2)
    for sx in (-1, 1):
        sh.box((sx * (HW + 0.35), -0.05, SPR / 2), (0.7, 0.1, SPR), tile, tile=1.2)
        sh.box((sx * PW, 0.3, PH / 2), (0.6, 0.6, PH), brick, tile=1.6)
    sh.box((0, 0.3, PH + 0.15), (PW * 2 + 0.6, 0.6, 0.3), brick, tile=1.6)
    objs.append(sh.obj())

    # goods per shop (alternating trades) + lanterns
    gd = MB("bazaar_goods")
    trades = ['spice', 'carpet', 'copper', 'fabric', 'china', 'spice', 'carpet', 'fabric']
    for side in (-1, 1):
        for b in range(NB):
            cyy = (b * BAY + 0.8 + (b + 1) * BAY) / 2
            tr = trades[(b + (0 if side < 0 else 3)) % len(trades)]
            x0 = side * HW
            xb = x0 + side * (SD - 0.05)
            if tr == 'spice':
                for k in range(6):
                    px = x0 + side * (0.45 + (k // 3) * 0.55)
                    py = cyy - 0.9 + (k % 3) * 0.9
                    gd.lathe([(0.0, 0.3), (0.24, 0.3), (0.26, 0.85), (0.0, 0.85)], sackm, seg=10, c=(px, py, 0.0))
                    gd.lathe([(0.25, 0.85), (0.0, 1.0)], spices[(k + b) % len(spices)], seg=10, c=(px, py, 0.0))
                for lv in range(3):
                    gd.box((xb - side * 0.2, cyy, 1.2 + lv * 0.6), (0.4, 2.8, 0.03), wood)
                    for k in range(9):
                        gd.box((xb - side * 0.2, cyy - 1.2 + k * 0.3, 1.33 + lv * 0.6), (0.18, 0.18, 0.24), spices[(k + lv) % len(spices)])
            elif tr == 'carpet':
                for k, cm in enumerate((carpet, carpet2)):
                    yy = cyy - 0.7 + k * 1.4
                    gd.face([(xb - side * 0.02, yy - 0.6, 0.7), (xb - side * 0.02, yy + 0.6, 0.7), (xb - side * 0.02, yy + 0.6, 3.3), (xb - side * 0.02, yy - 0.6, 3.3)][::-side], cm,
                            uvs=[(0, 0), (1, 0), (1, 1), (0, 1)][::-side])
                for k in range(5):
                    gd.box((x0 + side * 1.2, cyy, 0.34 + k * 0.06), (1.6, 2.2 - k * 0.1, 0.06), carpet if k % 2 else carpet2, tile=2.0)
                # one carpet draped over the arch front, as in the photos (right side only: the
                # left-side carpet shop has its seller standing there)
                if side > 0:
                  gd.face([(x0 + side * 0.02, cyy - 0.65, 1.4), (x0 + side * 0.02, cyy + 0.65, 1.4), (x0 + side * 0.02, cyy + 0.65, 3.1), (x0 + side * 0.02, cyy - 0.65, 3.1)][::side], carpet2,
                          uvs=[(0, 0), (1, 0), (1, 1), (0, 1)][::side])
            elif tr in ('copper', 'china'):
                for lv in range(4):
                    z = 0.8 + lv * 0.62
                    gd.box((xb - side * 0.22, cyy, z), (0.44, 3.0, 0.04), wood)
                    for k in range(7):
                        py = cyy - 1.2 + k * 0.4
                        if tr == 'copper':
                            gd.lathe([(0.0, 0.0), (0.12, 0.02), (0.15, 0.16), (0.08, 0.3), (0.06, 0.36), (0.0, 0.36)], copper, seg=10, c=(xb - side * 0.22, py, z + 0.02))
                        else:
                            pts = [(xb - side * 0.3, py + 0.15 * math.cos(a), z + 0.18 + 0.15 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 13)[:-1]]
                            gd.face(pts[::-side], china, uvs=[(0.5 + 0.5 * math.cos(a), 0.5 + 0.5 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 13)[:-1]][::-side])
                for k in range(4):
                    gd.lathe([(0.0, 0.3), (0.22, 0.3), (0.3, 0.45), (0.0, 0.47)], copper, seg=12, c=(x0 + side * 0.6, cyy - 0.9 + k * 0.6, 0.0))
            elif tr == 'fabric':
                for lv in range(4):
                    z = 0.6 + lv * 0.62
                    gd.box((xb - side * 0.25, cyy, z), (0.5, 3.0, 0.04), wood)
                    for k in range(9):
                        gd.box((xb - side * 0.25, cyy - 1.3 + k * 0.32, z + 0.17), (0.45, 0.28, 0.3), fabrics[(k + lv * 2) % len(fabrics)], tile=0.3)
                gd.box((x0 + side * 1.0, cyy, 0.75), (0.9, 1.8, 0.9), wood)
                for k in range(4):
                    gd.box((x0 + side * 1.0, cyy - 0.6 + k * 0.4, 1.25), (0.7, 0.3, 0.1), fabrics[k % len(fabrics)], tile=0.3)
    for b in range(NB):
        cy = b * BAY + BAY / 2
        top = SPR + RISE - 0.1
        gd.box((0, cy, (top + 4.2) / 2), (0.02, 0.02, top - 4.2), brass)
        gd.lathe([(0.0, 3.55), (0.16, 3.62), (0.2, 3.85), (0.16, 4.05), (0.06, 4.15), (0.0, 4.25)], lampglow, seg=8, c=(0, cy, 0.0))
        gd.lathe([(0.21, 3.6), (0.21, 3.64), (0.0, 3.5)], brass, seg=8, c=(0, cy, 0.0))
    objs.append(gd.obj())
    # hand-wound faces on the mirrored (right) side: render both sides so nothing goes black
    import bpy
    for m_ in bpy.data.materials:
        if m_.name.startswith("bz_"):
            m_.use_backface_culling = False
    export(os.path.join(OUT, "bazaar.glb"), objs)

# ============================================================ school classroom (کلاس درس)
# References (2026-12-17; NRC Iran school rehab + DRR photos, Al Jazeera Iran schools reopen 2022,
# Iranian school furniture makers mehrtajhiz/parstajhiz, moblepedar classroom layout): cream
# plaster walls over a stone/tile dado, cement-tile (mosaic) floor, two-seat desks with a wooden
# top and a blue or green steel frame with the bench attached, chalk-green board in a wood frame,
# cork notice board, map of Iran, wall clock, tall windows with radiators and curtains, wooden
# cabinets, teacher's desk and chair at the front.
# Shared with city.gd (_int_k12): desk columns (x) and rows (z) in Godot coords, two seats each.
K12_COLS = [-4.3, 0.0, 4.3]
K12_ROWS = [-4.6, -6.0, -7.4, -8.8]

def tex_mosaic(n=512, seed=221):
    """Iranian cement-mosaic (terrazzo) floor tiles, 40 cm, grey with flecks."""
    rng = np.random.default_rng(seed)
    img = np.ones((n, n, 3)) * np.array(hexc('#A9A49A'))
    img *= (0.9 + 0.12 * fbm(n, n, 30, 3, seed))[..., None]
    yy, xx = np.mgrid[0:n, 0:n]
    for _ in range(2600):
        x, y = rng.integers(n), rng.integers(n)
        img[y:y + 2, x:x + 2] = np.array(hexc(['#6E6A64', '#D8D2C6', '#8A6E58', '#4C4A46'][int(rng.integers(4))]))
    g = n // 4
    img[(yy % g < 2) | (xx % g < 2)] = np.array(hexc('#7E7A73'))
    return np.clip(img, 0, 1)

def tex_chalkboard(n=512, seed=231):
    img = np.ones((n, n // 2, 3)) * np.array(hexc('#2F5D46'))
    img = np.ones((n // 2, n, 3)) * np.array(hexc('#2F5D46'))
    img *= (0.9 + 0.12 * fbm(n // 2, n, 10, 3, seed))[..., None]
    return np.clip(img, 0, 1)

def tex_iranmap(n=256, seed=241):
    """Stylised wall map: blue sea, beige land shaped roughly like Iran, provinces in colours."""
    y, x = np.mgrid[0:n, 0:n] / n
    img = np.ones((n, n, 3)) * np.array(hexc('#8EC3E6'))
    # rough silhouette: a cat-like shape (north-west bump, Persian Gulf cut in the south-west)
    land = ((x - 0.52) ** 2 / 0.16 + (y - 0.5) ** 2 / 0.11 < 1.0) & ~((x < 0.45) & (y > 0.78)) & ~((x > 0.6) & (y < 0.18))
    land |= (x - 0.2) ** 2 / 0.01 + (y - 0.22) ** 2 / 0.01 < 1.0
    rng = np.random.default_rng(seed)
    cols = ['#E8D9A8', '#D9C48E', '#E6C9A0', '#CFE0A6', '#E9B8A0', '#D5D0A0']
    reg = (np.floor(x * 5) + np.floor(y * 4) * 3).astype(int) % len(cols)
    for k, c in enumerate(cols):
        img[land & (reg == k)] = np.array(hexc(c))
    img[:6, :] = img[-6:, :] = img[:, :6] = img[:, -6:] = np.array(hexc('#5A3A22'))
    return np.clip(img, 0, 1)

def tex_cork(n=256, seed=251):
    img = np.ones((n, n, 3)) * np.array(hexc('#A97C50'))
    img *= (0.8 + 0.3 * fbm(n, n, 40, 2, seed))[..., None]
    rng = np.random.default_rng(seed)
    for k in range(6):   # pinned papers
        x0, y0 = int(rng.integers(10, n - 80)), int(rng.integers(10, n - 90))
        img[y0:y0 + 70, x0:x0 + 55] = np.array(hexc(['#FFFFFF', '#FFF59D', '#B3E5FC', '#F8BBD0'][k % 4]))
        img[y0 + 10:y0 + 60:8, x0 + 6:x0 + 48] = np.array(hexc('#9E9E9E'))
    return np.clip(img, 0, 1)

def tex_curtain(n=128, c='#C9A27A'):
    y, x = np.mgrid[0:n, 0:n] / n
    img = np.array(hexc(c)) * (0.8 + 0.2 * np.sin(x * 40)[..., None])
    return np.clip(img, 0, 1)

def build_k12():
    reset()
    B._IMG_CACHE.clear(); B._MAT_CACHE.clear()
    W, D, H = 14.0, 12.0, 4.4
    t = 0.31
    xl, xr = -W / 2 + t, W / 2 - t
    yb = D - t
    yp = 2.6                      # partition between the entrance hall (office + buffet) and the classroom
    floor = mat("k_floor", img=image("k_floor", tex_mosaic()), rough=0.55)
    wall = mat("k_wall", img=image("k_wall", B.tex_plaster(256, '#EDE4C8', 22)), rough=0.85)
    dado = mat("k_dado", img=image("k_dado", B.tex_stone(256, '#BDB4A2', 23, 4, 3)), rough=0.5)
    ceil = mat("k_ceil", color=hexc('#F4F2EC'), rough=0.9)
    panel = mat("k_panel", color=hexc('#FFFFFF'), rough=0.3, emit=(hexc('#F4F8FF'), 4.0))
    top = mat("k_top", img=image("k_top", tex_wood(128, '#C98A4B', 261)), rough=0.45)
    frame_b = mat("k_frame_blue", color=hexc('#244C9A'), rough=0.4, metal=0.5)
    frame_g = mat("k_frame_green", color=hexc('#2E7D32'), rough=0.4, metal=0.5)
    board = mat("k_board", img=image("k_board", tex_chalkboard()), rough=0.6)
    bwood = mat("k_bwood", img=image("k_bwood", tex_wood(128, '#9A6A3A', 262)), rough=0.5)
    cab = mat("k_cab", img=image("k_cab", tex_wood(128, '#A0673A', 263)), rough=0.5)
    cork = mat("k_cork", img=image("k_cork", tex_cork()), rough=0.9)
    mapm = mat("k_map", img=image("k_map", tex_iranmap()), rough=0.6)
    glass = mat("k_glass", color=hexc('#DDEFF8'), rough=0.05, alpha=0.25, emit=(hexc('#EAF6FF'), 0.6))
    glass.use_backface_culling = False
    wframe = mat("k_wframe", color=hexc('#E8E8E4'), rough=0.4)
    curtain = mat("k_curtain", img=image("k_curtain", tex_curtain()), rough=0.9)
    curtain.use_backface_culling = False
    rad = mat("k_rad", color=hexc('#EDEDE8'), rough=0.4, metal=0.3)
    black = mat("k_black", color=hexc('#1C1C1E'), rough=0.5)
    clockf = mat("k_clockface", color=hexc('#FAFAFA'), rough=0.3)
    green = mat("k_green", color=hexc('#2E7D32'), rough=0.5)
    objs = []

    rm = MB("k12_room")
    rm.face([(xl, 0.05, 0.065), (xr, 0.05, 0.065), (xr, yb, 0.065), (xl, yb, 0.065)], floor, tile=1.6)
    rm.face([(xl, yb, H - 0.06), (xr, yb, H - 0.06), (xr, 0.05, H - 0.06), (xl, 0.05, H - 0.06)], ceil, tile=2.0)
    for (x, sgn) in ((xl, -1), (xr, 1)):
        pts = [(x, 0.05, 1.1), (x, yb, 1.1), (x, yb, H), (x, 0.05, H)]
        rm.face(pts if sgn > 0 else pts[::-1], wall, 1.6)
        pts = [(x, 0.05, 0.0), (x, yb, 0.0), (x, yb, 1.1), (x, 0.05, 1.1)]
        rm.face(pts if sgn > 0 else pts[::-1], dado, 1.2)
    rm.face([(xr, yb, 1.1), (xl, yb, 1.1), (xl, yb, H), (xr, yb, H)], wall, 1.6)
    rm.face([(xr, yb, 0.0), (xl, yb, 0.0), (xl, yb, 1.1), (xr, yb, 1.1)], dado, 1.2)
    # partition wall with a door gap (1.4 m) in the middle, facing the classroom
    for (a, b) in ((xl, -0.7), (0.7, xr)):
        rm.box(((a + b) / 2, yp, H / 2), (b - a, 0.2, H), wall, tile=1.6)
    rm.box((0, yp, 3.45), (1.4, 0.2, H - 2.9 + 0.0), wall, tile=1.6)
    for sx in (-0.74, 0.74):
        rm.box((sx, yp, 1.45), (0.08, 0.26, 2.9), bwood)
    rm.box((0, yp, 2.94), (1.56, 0.26, 0.08), bwood)
    for (px, py) in [(a, b) for a in (-3.6, 0.0, 3.6) for b in (3.5, 6.5, 9.5)]:
        rm.box((px, py, H - 0.07), (1.2, 0.3, 0.02), panel)
    objs.append(rm.obj())

    # front: chalk-green board in a wood frame, teacher desk and chair, clock, flag corner
    fr = MB("k12_front")
    by = yb - 0.03
    fr.box((0, by - 0.02, 1.95), (4.6, 0.05, 1.5), bwood)
    fr.face([(2.2, by - 0.05, 1.25), (-2.2, by - 0.05, 1.25), (-2.2, by - 0.05, 2.65), (2.2, by - 0.05, 2.65)], board,
            uvs=[(1, 0), (0, 0), (0, 1), (1, 1)])
    fr.box((0, by - 0.1, 1.2), (4.4, 0.12, 0.04), bwood)          # chalk ledge
    tx, ty, _ = G(1.8, 0, -10.6)
    fr.box((tx, ty, 0.74), (1.4, 0.7, 0.04), top)
    fr.box((tx, ty, 0.37), (1.36, 0.66, 0.7), cab, skip=('top',))
    fr.box((tx - 0.6, ty + 0.5, 0.45), (0.45, 0.45, 0.05), black)
    fr.box((tx - 0.6, ty + 0.72, 0.75), (0.45, 0.05, 0.6), black)
    for (dx, dy) in ((-0.2, -0.2), (0.2, -0.2), (-0.2, 0.2), (0.2, 0.2)):
        fr.box((tx - 0.6 + dx, ty + 0.5 + dy, 0.22), (0.03, 0.03, 0.44), black)
    cx_, cy_ = 0.0, by - 0.02
    pts = [(cx_ + 0.22 * math.cos(a), cy_ - 0.02, 3.25 + 0.22 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 25)[:-1]]
    fr.face(pts, clockf)
    fr.box((cx_, cy_ - 0.04, 3.32), (0.02, 0.01, 0.15), black)
    fr.box((cx_ + 0.05, cy_ - 0.04, 3.25), (0.1, 0.01, 0.02), black)
    # cork notice board + map of Iran on the right wall, cabinets
    fr.face([(xr - 0.02, 4.0, 1.3), (xr - 0.02, 5.6, 1.3), (xr - 0.02, 5.6, 2.4), (xr - 0.02, 4.0, 2.4)][::-1], cork,
            uvs=[(1, 0), (0, 0), (0, 1), (1, 1)])
    fr.face([(xr - 0.02, 7.0, 1.4), (xr - 0.02, 8.6, 1.4), (xr - 0.02, 8.6, 2.6), (xr - 0.02, 7.0, 2.6)][::-1], mapm,
            uvs=[(1, 0), (0, 0), (0, 1), (1, 1)])
    fr.box((xr - 0.3, 10.5, 1.0), (0.55, 1.6, 2.0), cab)
    fr.box((xr - 0.58, 10.1, 1.0), (0.01, 0.02, 0.3), black)
    fr.box((xr - 0.58, 10.9, 1.0), (0.01, 0.02, 0.3), black)
    fr.box((xr - 0.3, 2.6, 0.2), (0.35, 0.35, 0.4), green)     # bin
    objs.append(fr.obj())

    # left wall: three tall windows with radiators and curtains
    wn = MB("k12_windows")
    for wy in (3.6, 6.8, 10.0):
        wn.face([(xl + 0.02, wy - 0.9, 1.2), (xl + 0.02, wy + 0.9, 1.2), (xl + 0.02, wy + 0.9, 3.4), (xl + 0.02, wy - 0.9, 3.4)], glass)
        for z in (1.2, 2.3, 3.4):
            wn.box((xl + 0.04, wy, z), (0.06, 1.86, 0.06), wframe)
        for yy in (wy - 0.93, wy, wy + 0.93):
            wn.box((xl + 0.04, yy, 2.3), (0.06, 0.06, 2.26), wframe)
        wn.box((xl + 0.12, wy, 0.65), (0.1, 1.5, 0.55), rad)
        for k in range(12):
            wn.box((xl + 0.18, wy - 0.7 + k * 0.127, 0.65), (0.02, 0.06, 0.5), rad)
        for side in (-1, 1):
            y0 = wy + side * 0.95
            wn.face([(xl + 0.12, y0, 1.6), (xl + 0.12, y0 - side * 0.35, 1.6), (xl + 0.12, y0 - side * 0.35, 3.6), (xl + 0.12, y0, 3.6)], curtain)
        wn.box((xl + 0.14, wy, 3.62), (0.03, 2.2, 0.03), black)
    objs.append(wn.obj())

    # two-seat desks: wooden top + steel frame + attached bench (blue in the left/right columns, green in the middle)
    dk = MB("k12_desks")
    for ci, gx in enumerate(K12_COLS):
        fm = frame_g if ci == 1 else frame_b
        for gz in K12_ROWS:
            x, y, _ = G(gx, 0, gz)
            # Blender +y points at the board (Godot -z): the desk is in front of the pupil, the
            # bench behind the desk on the door side, so everyone faces the board.
            dk.box((x, y, 0.74), (1.2, 0.45, 0.03), top)
            dk.box((x, y - 0.02, 0.6), (1.16, 0.38, 0.01), fm)          # book shelf under the top
            dk.box((x, y + 0.21, 0.44), (1.16, 0.02, 0.6), fm, tile=1.0)  # modesty panel (board side)
            dk.box((x, y - 0.62, 0.43), (1.2, 0.34, 0.03), top)          # bench
            dk.box((x, y - 0.8, 0.68), (1.2, 0.02, 0.28), top)           # backrest
            for sx in (-0.56, 0.56):
                dk.box((x + sx, y, 0.37), (0.04, 0.04, 0.74), fm)
                dk.box((x + sx, y - 0.62, 0.21), (0.04, 0.04, 0.42), fm)
                dk.box((x + sx, y - 0.3, 0.04), (0.04, 0.9, 0.04), fm)    # floor runner joining desk + bench
                dk.box((x + sx, y - 0.8, 0.55), (0.03, 0.03, 0.3), fm)
    objs.append(dk.obj())
    export(os.path.join(OUT, "interior_k12.glb"), objs)

# ============================================================ school front (نمای مدرسه)
# References (2026-12-18; /workspace/work/ref/school_ext): Iranian school walls painted in the
# flag's green/white/red bands with the red emblem, barred windows (steel grilles), tricolour
# painted columns, flagpoles, a blue name board and a loudspeaker horn on the parapet, a low
# concrete assembly platform (سکوی صبحگاه).
def tex_flag(n=256):
    h = n // 2
    img = np.ones((h, n, 3)) * np.array(hexc('#FFFFFF'))
    img[: h // 3] = np.array(hexc('#239F40'))
    img[2 * h // 3:] = np.array(hexc('#DA0000'))
    y, x = np.mgrid[0:h, 0:n]
    cx, cy = n / 2, h / 2
    r = np.hypot((x - cx) / 1.0, (y - cy) * 1.0)
    emb = ((np.abs(x - cx) < 2.5) & (np.abs(y - cy) < 13)) | ((r > 9) & (r < 12) & (y > cy - 6))
    img[emb] = np.array(hexc('#DA0000'))
    for yy in (h // 3 - 3, 2 * h // 3 + 1):
        img[yy:yy + 2, ::6] = np.array(hexc('#FFFFFF'))
    return np.clip(img, 0, 1)

def tex_band_wall(n=512):
    """Tricolour painted school wall: green top, white middle with the emblem, red bottom."""
    img = np.ones((n, n, 3)) * np.array(hexc('#F4F2EE'))
    img[: n // 4] = np.array(hexc('#1F8F78'))
    img[n * 3 // 5:] = np.array(hexc('#D8344B'))
    y, x = np.mgrid[0:n, 0:n]
    cx, cy = n * 0.5, n * 0.42
    r = np.hypot(x - cx, y - cy)
    emb = ((np.abs(x - cx) < 3) & (np.abs(y - cy) < 26)) | ((r > 18) & (r < 23) & (y > cy - 10))
    img[emb] = np.array(hexc('#C8102E'))
    img *= (0.94 + 0.08 * fbm(n, n, 8, 3, 301))[..., None]
    return np.clip(img, 0, 1)

def build_school_front():
    reset()
    B._IMG_CACHE.clear(); B._MAT_CACHE.clear()
    W, gh, H = 14.0, 4.4, 8.0
    band = mat("sf_band", img=image("sf_band", tex_band_wall()), rough=0.8)
    grille = mat("sf_grille", color=hexc('#E8E8E8'), rough=0.4, metal=0.6)
    glass = mat("sf_glass", color=hexc('#9FB8C8'), rough=0.1, emit=(hexc('#CFE3F0'), 0.25))
    green = mat("sf_green", color=hexc('#1F8F78'), rough=0.5, metal=0.3)
    white = mat("sf_white", color=hexc('#F4F2EE'), rough=0.7)
    red = mat("sf_red", color=hexc('#D8344B'), rough=0.6)
    pole = mat("sf_pole", color=hexc('#D9D9D9'), rough=0.3, metal=0.8)
    flag = mat("sf_flag", img=image("sf_flag", tex_flag()), rough=0.8)
    flag.use_backface_culling = False
    conc = mat("sf_conc", img=image("sf_conc", B.tex_plaster(256, '#B9B5AC', 31)), rough=0.9)
    horn = mat("sf_horn", color=hexc('#DADAD6'), rough=0.5, metal=0.4)
    objs = []
    fm = MB("school_front")
    # painted band panels on both sides of the 2.4 m door, on the ground floor (front face y = -0.02)
    door = 2.4
    for sx in (-1, 1):
        a, b = sx * (door / 2 + 0.35), sx * (W / 2 - 0.05)
        x0, x1 = min(a, b), max(a, b)
        fm.face([(x0, -0.17, 0.0), (x1, -0.17, 0.0), (x1, -0.17, gh - 0.05), (x0, -0.17, gh - 0.05)], band,
                uvs=[(0, 0), ((x1 - x0) / 4.4, 0), ((x1 - x0) / 4.4, 1), (0, 1)])
        # two barred windows per side
        for k in range(2):
            wx = x0 + (x1 - x0) * (0.27 + 0.46 * k)
            fm.box((wx, -0.18, 2.35), (1.5, 0.02, 1.25), glass)
            fm.box((wx, -0.2, 1.7), (1.7, 0.08, 0.06), white)
            for gx in range(8):
                fm.box((wx - 0.7 + gx * 0.2, -0.24, 2.35), (0.025, 0.025, 1.3), grille)
            for gz in (1.75, 2.35, 2.95):
                fm.box((wx, -0.24, gz), (1.55, 0.03, 0.03), grille)
        # tricolour painted pilaster at the corner
        px = sx * (W / 2 - 0.2)
        for (z0, z1, m_) in ((0.0, 1.5, red), (1.5, 3.0, white), (3.0, gh, green)):
            fm.box((px, -0.25, (z0 + z1) / 2), (0.42, 0.18, z1 - z0), m_)
    # steel double door frame (green) and a canopy
    for sx in (-1, 1):
        fm.box((sx * (door / 2 + 0.05), -0.2, 1.5), (0.1, 0.1, 3.0), green)
    fm.box((0, -0.2, 3.02), (door + 0.2, 0.1, 0.1), green)
    fm.box((0, -0.9, 3.35), (door + 1.6, 1.5, 0.08), green)
    # upper floor: windows with grilles on the brick
    for k in range(4):
        wx = -4.8 + k * 3.2
        fm.box((wx, -0.17, 6.2), (1.6, 0.02, 1.3), glass)
        fm.box((wx, -0.2, 5.5), (1.8, 0.1, 0.06), white)
        for gx in range(8):
            fm.box((wx - 0.75 + gx * 0.214, -0.22, 6.2), (0.025, 0.025, 1.35), grille)
    # loudspeaker horn on the parapet
    fm.box((W / 2 - 1.2, -0.3, H + 0.45), (0.06, 0.06, 0.9), pole)
    fm.box((W / 2 - 1.2, -0.45, H + 0.85), (0.3, 0.35, 0.3), horn)
    # flagpole + flag on the pavement, low assembly platform
    fx, fy = -W / 2 + 1.0, -1.4
    fm.box((fx, fy, 0.15), (0.6, 0.6, 0.3), conc)
    fm.box((fx, fy, 3.5), (0.07, 0.07, 6.7), pole)
    fm.box((fx, fy, 6.88), (0.12, 0.12, 0.08), pole)
    # flag: slightly waved strip, 1.5 x 0.75
    segs = 10
    for i in range(segs):
        u0, u1 = i / segs, (i + 1) / segs
        x0, x1 = fx + 0.05 + u0 * 1.5, fx + 0.05 + u1 * 1.5
        y0, y1 = fy + 0.08 * math.sin(u0 * 6.0), fy + 0.08 * math.sin(u1 * 6.0)
        fm.face([(x0, y0, 5.95), (x1, y1, 5.95), (x1, y1, 6.7), (x0, y0, 6.7)], flag,
                uvs=[(u0, 0), (u1, 0), (u1, 1), (u0, 1)])
    fm.box((W / 2 - 2.6, -1.6, 0.18), (3.2, 1.6, 0.36), conc)            # سکوی صبحگاه
    fm.box((W / 2 - 2.6, -2.45, 0.05), (3.2, 0.1, 0.1), red)
    objs.append(fm.obj())
    export(os.path.join(OUT, "shopfront_k12.glb"), objs)

def build_chair():
    reset()
    B._IMG_CACHE.clear(); B._MAT_CACHE.clear()
    wood = mat("c_wood", img=image("c_wood", tex_wood(256, '#B07A3E', 61)), rough=0.45)
    ch = MB("chair")
    chair_geo(ch, wood, face=1)
    export(os.path.join(ITEMS, "chair.glb"), [ch.obj()])


# ============================================================ v0.7 shop fittings (books, flowers, gold)
# References (2026-12-18, /workspace/work/ref/bookshop, flowershop, goldshop):
#  bookshop  — Tehran bookshops (Bagh-e Ketab, Shahr-e Ketab, Nashr-e Cheshmeh, Sales, Ordibehesht):
#              floor-to-ceiling wooden bookcases, 6-7 shelves, warm LED strip under each shelf,
#              tightly packed coloured spines, a round/rectangular table of face-up stacked books.
#  flowershop — woven gold honeycomb-mesh buckets packed with bouquets (pink, white, yellow
#              narcissus), white buckets on a stepped steel stand, wooden floor.
#  goldshop  — glass vitrine on a teal/white plinth, stepped white display tiers, velvet neck
#              busts wearing gold chains, small ring boxes, gold trim on the case frame.
def tex_spines(w=1024, h=128, seed=301):
    rng = np.random.default_rng(seed)
    img = np.zeros((h, w, 3), np.float32)
    img[:] = hexc('#2A2018')
    pal = ['#8E2430', '#1F4E79', '#2E6B3A', '#C9A227', '#E8E2D0', '#5B2C6F', '#C0392B', '#16A085',
           '#F39C12', '#34495E', '#D7CCC8', '#7B241C', '#1ABC9C', '#283747', '#F5B7B1']
    x = 0
    while x < w:
        bw = int(rng.integers(10, 26))
        top = int(rng.integers(0, h // 5))
        c = np.array(hexc(pal[int(rng.integers(len(pal)))])) * rng.uniform(0.8, 1.1)
        img[top:, x:x + bw - 1] = np.clip(c, 0, 1)
        for yb in (int(h * 0.3), int(h * 0.75)):       # title bands
            if rng.random() < 0.7:
                img[yb:yb + 3, x + 2:x + bw - 3] = hexc('#E9D28A')
        img[top:, x + bw - 1:x + bw] = 0.08
        x += bw
    return img

def tex_bouquet(base='#E85A8A', leaf='#3E7B3A', n=256, seed=311):
    rng = np.random.default_rng(seed)
    img = np.zeros((n, n, 3), np.float32)
    img[:] = hexc(leaf)
    img *= (0.7 + 0.3 * fbm(n, n, 4, 3, seed))[..., None]
    yy, xx = np.mgrid[0:n, 0:n]
    for _ in range(90):
        cx, cy, r = rng.integers(0, n), rng.integers(0, n), rng.integers(6, 13)
        d = np.hypot(xx - cx, yy - cy)
        c = np.array(hexc(base)) * rng.uniform(0.85, 1.15)
        img[d < r] = np.clip(c, 0, 1)
        img[d < r * 0.3] = hexc('#F4D03F')
    return img

def tex_weave(n=128):
    img = np.zeros((n, n, 3), np.float32)
    img[:] = hexc('#B8893A')
    yy, xx = np.mgrid[0:n, 0:n]
    holes = ((xx + (yy // 8 % 2) * 4) % 8 < 4) & (yy % 8 < 5)
    img[holes] = hexc('#4A3418')
    return img

def build_shop_items():
    # ---- bookcase: 2.4 w x 0.42 d x 2.7 h, 6 shelves, LED strips
    reset(); B._IMG_CACHE.clear(); B._MAT_CACHE.clear()
    wood = mat("bk_wood", img=image("bk_wood", tex_wood(256, '#9C6B3C', 302)), rough=0.55)
    spines = mat("bk_spines", img=image("bk_spines", tex_spines()), rough=0.7)
    led = mat("bk_led", color=hexc('#FFE7B0'), rough=0.3, emit=(hexc('#FFD98A'), 3.0))
    page = mat("bk_page", color=hexc('#EFE8D6'), rough=0.9)
    bc = MB("bookcase")
    W, D, H, n = 2.4, 0.42, 2.7, 6
    bc.box((0, D / 2, H / 2), (W, 0.03, H), wood)                         # back
    for sx in (-1, 1):
        bc.box((sx * (W / 2 - 0.02), D / 2, H / 2), (0.04, D, H), wood)
    bc.box((0, D / 2, 0.06), (W, D, 0.12), wood)                           # plinth
    bc.box((0, D / 2, H - 0.03), (W + 0.06, D + 0.04, 0.06), wood)
    pitch = (H - 0.2) / n
    for k in range(n):
        z = 0.12 + k * pitch
        bc.box((0, D / 2, z), (W - 0.08, D, 0.03), wood)
        bc.box((0, 0.03, z + pitch - 0.035), (W - 0.12, 0.015, 0.012), led)   # strip under next shelf
        bh = pitch * 0.78
        x0, x1 = -W / 2 + 0.06, W / 2 - 0.06
        y0, y1 = 0.06, D - 0.04
        u0 = (k * 0.37) % 1.0
        L = (x1 - x0) / 1.2
        bc.face([(x0, y0, z + 0.015), (x1, y0, z + 0.015), (x1, y0, z + 0.015 + bh), (x0, y0, z + 0.015 + bh)], spines,
                uvs=[(u0, 0), (u0 + L, 0), (u0 + L, 1), (u0, 1)])
        bc.box(((x0 + x1) / 2, (y0 + y1) / 2, z + 0.015 + bh), (x1 - x0, y1 - y0, 0.004), page, skip=('bottom', 'front'))
        if k % 2 == 1:      # a face-out book on every other shelf (as in the refs)
            bc.box((x1 - 0.35, y0 - 0.02, z + 0.015 + bh * 0.5), (0.2, 0.02, bh * 0.95), spines, tile=0.3)
    export(os.path.join(ITEMS, "bookcase.glb"), [bc.obj()])

    # ---- book table: 1.6 x 0.9, stacks of face-up books
    reset(); B._IMG_CACHE.clear(); B._MAT_CACHE.clear()
    wood = mat("bt_wood", img=image("bt_wood", tex_wood(256, '#7A4A26', 303)), rough=0.5)
    spines = mat("bt_spines", img=image("bt_spines", tex_spines(seed=304)), rough=0.7)
    cov = [mat("bt_c%d" % i, color=hexc(c), rough=0.6) for i, c in enumerate(['#C0392B', '#1F4E79', '#F1C40F', '#2E6B3A', '#ECF0F1', '#8E44AD'])]
    bt = MB("book_table")
    bt.box((0, 0, 0.74), (1.6, 0.9, 0.06), wood)
    for sx in (-1, 1):
        for sy in (-1, 1):
            bt.box((sx * 0.7, sy * 0.36, 0.36), (0.06, 0.06, 0.72), wood)
    rng = np.random.default_rng(5)
    for i in range(4):
        for j in range(2):
            cx, cy = -0.56 + i * 0.37, -0.2 + j * 0.4
            hgt = 0.06 + 0.04 * int(rng.integers(1, 5))
            bt.box((cx, cy, 0.77 + hgt / 2), (0.24, 0.32, hgt), spines, tile=0.25, skip=('top', 'bottom'))
            bt.box((cx, cy, 0.77 + hgt + 0.002), (0.24, 0.32, 0.004), cov[(i * 2 + j) % len(cov)])
    export(os.path.join(ITEMS, "book_table.glb"), [bt.obj()])

    # ---- flower stand: 3 stepped tiers of woven-gold buckets with bouquets
    reset(); B._IMG_CACHE.clear(); B._MAT_CACHE.clear()
    steel = mat("fl_steel", color=hexc('#BFC4C8'), rough=0.3, metal=0.9)
    weave = mat("fl_weave", img=image("fl_weave", tex_weave()), rough=0.5, metal=0.6)
    bq = [mat("fl_b%d" % i, img=image("fl_b%d" % i, tex_bouquet(c, l, seed=320 + i)), rough=0.8)
          for i, (c, l) in enumerate([('#E85A8A', '#3E7B3A'), ('#F7F3E8', '#4F8A3C'), ('#F4D03F', '#5A8F3E'),
                                       ('#C0392B', '#2F6B2A'), ('#F5B7B1', '#6E9C55')])]
    fs = MB("flower_stand")
    for t in range(3):
        y, z = 0.15 + t * 0.38, 0.25 + t * 0.32
        fs.box((0, y, z), (1.8, 0.36, 0.03), steel)
        for sx in (-1, 1):
            fs.box((sx * 0.88, y, z / 2), (0.03, 0.03, z), steel)
        for k in range(4):
            x = -0.66 + k * 0.44
            c = (x, y, z + 0.015)
            fs.lathe([(0.0, 0.0), (0.12, 0.0), (0.15, 0.34), (0.0, 0.34)], weave, seg=14, c=c, urep=3, vscale=3)
            m = bq[(t * 4 + k) % len(bq)]
            fs.lathe([(0.15, 0.32), (0.21, 0.42), (0.2, 0.52), (0.13, 0.6), (0.0, 0.63)], m, seg=12, c=c, urep=2, vscale=2)
    export(os.path.join(ITEMS, "flower_stand.glb"), [fs.obj()])

    # ---- jewel case: glass vitrine on a teal plinth, white tiers, velvet busts with gold chains
    reset(); B._IMG_CACHE.clear(); B._MAT_CACHE.clear()
    teal = mat("jw_teal", color=hexc('#2F6F73'), rough=0.85)
    white = mat("jw_white", color=hexc('#F2EFE8'), rough=0.6)
    gold = mat("jw_gold", color=hexc('#E6B84A'), rough=0.2, metal=1.0, emit=(hexc('#C99A2E'), 0.25))
    glass = mat("jw_glass", color=hexc('#DCEFF2'), rough=0.05, alpha=0.18)
    lamp = mat("jw_lamp", color=hexc('#FFFFFF'), rough=0.2, emit=(hexc('#FFF4DC'), 4.0))
    jc = MB("jewel_case")
    W, D = 1.6, 0.6
    jc.box((0, 0, 0.45), (W, D, 0.9), teal)
    jc.box((0, 0, 0.92), (W + 0.02, D + 0.02, 0.04), gold)
    for t in range(3):                                         # stepped white tiers
        jc.box((0, 0.12 - t * 0.1 + 0.1, 0.96 + t * 0.06), (W - 0.1, 0.36 - t * 0.1, 0.06), white)
    for k in range(5):                                         # busts on the top tier
        x = -0.6 + k * 0.3
        c = (x, 0.2, 1.11)
        jc.lathe([(0.0, 0.0), (0.06, 0.0), (0.035, 0.08), (0.03, 0.18), (0.05, 0.2), (0.0, 0.22)], teal, seg=12, c=c)
        jc.lathe([(0.045, 0.085), (0.05, 0.095), (0.04, 0.12), (0.035, 0.13)], gold, seg=12, c=c)
    for k in range(8):                                          # ring boxes on the front tier
        x = -0.65 + k * 0.185
        jc.box((x, -0.12, 0.99), (0.08, 0.08, 0.05), teal)
        jc.lathe([(0.018, 0.0), (0.022, 0.006), (0.018, 0.012)], gold, seg=10, c=(x, -0.12, 1.015))
    jc.box((0, 0, 1.38), (W, D, 0.9 - 0.42), glass, skip=('bottom',))   # glass box 0.94..1.82
    for sx in (-1, 1):
        for sy in (-1, 1):
            jc.box((sx * W / 2, sy * D / 2, 1.38), (0.02, 0.02, 0.9 - 0.42), gold)
    jc.box((0, 0, 1.63), (W - 0.1, 0.05, 0.01), lamp)
    export(os.path.join(ITEMS, "jewel_case.glb"), [jc.obj()])

# ============================================================ gas station (جایگاه سوخت)
# References (2026-12-18, /workspace/work/ref/gasstation: INAB composite NIOPDC station facades,
# Badin-built stations): white composite canopy fascia with red bands and red angled end caps,
# columns clad red/white in bands, red dispensers on raised concrete islands with yellow crash
# bollards and red fire extinguishers, a low shop/office block behind with a white facade and a red
# stripe, concrete forecourt. Persian text is added in Godot (Label3D).
# Output: $TB_OUT/gas_station.glb. Street edge at Blender y = 0 (Godot z = 0), lot toward +Y.
def build_gas_station():
    reset(); B._IMG_CACHE.clear(); B._MAT_CACHE.clear()
    conc = mat("gs_conc", img=image("gs_conc", B.tex_plaster(256, '#A9A79F', 41)), rough=0.9)
    white = mat("gs_white", color=hexc('#F1F1EE'), rough=0.4, metal=0.1)
    red = mat("gs_red", color=hexc('#C8161D'), rough=0.35, metal=0.1)
    under = mat("gs_under", color=hexc('#E9E9E6'), rough=0.6)
    lamp = mat("gs_lamp", color=hexc('#FFFFFF'), rough=0.2, emit=(hexc('#F4FAFF'), 3.0))
    island = mat("gs_island", color=hexc('#D9D6CC'), rough=0.8)
    yellow = mat("gs_yellow", color=hexc('#F2B705'), rough=0.5)
    dark = mat("gs_dark", color=hexc('#202226'), rough=0.4)
    screen = mat("gs_screen", color=hexc('#0B1A10'), rough=0.2, emit=(hexc('#3CFF6A'), 1.2))
    glass = mat("gs_glass", color=hexc('#6E8C9C'), rough=0.05, metal=0.3)
    hose = mat("gs_hose", color=hexc('#111111'), rough=0.6)
    gs = MB("gas_station")
    # forecourt slab
    gs.box((0, 10, 0.05), (26, 20, 0.1), conc, tile=3.0)
    # canopy: 20 x 9, underside at 5.0, fascia 1.1 tall; angled red end caps
    cy, H, F = 7.0, 5.0, 1.1
    gs.box((0, cy, H + F / 2), (20, 9, F), white, skip=('bottom',))
    gs.face([(-10, cy - 4.5, H), (10, cy - 4.5, H), (10, cy + 4.5, H), (-10, cy + 4.5, H)][::-1], under)
    for yy in (cy - 4.5 - 0.01, cy + 4.5 + 0.01):          # red bands on both long fascias
        sgn = -1 if yy < cy else 1
        for z0, z1 in ((H + 0.12, H + 0.3), (H + F - 0.18, H + F - 0.06)):
            pts = [(-10, yy, z0), (10, yy, z0), (10, yy, z1), (-10, yy, z1)]
            gs.face(pts if sgn < 0 else pts[::-1], red)
    for sx in (-1, 1):                                     # angled end caps
        x0 = sx * 10
        gs.face([(x0, cy - 4.6, H - 0.1), (x0 + sx * 1.2, cy - 4.6, H + F + 0.25), (x0 + sx * 1.2, cy + 4.6, H + F + 0.25), (x0, cy + 4.6, H - 0.1)][::sx], red)
        gs.face([(x0, cy - 4.6, H - 0.1), (x0, cy - 4.6, H + F + 0.25), (x0 + sx * 1.2, cy - 4.6, H + F + 0.25)][::-sx], red)
        gs.face([(x0, cy + 4.6, H - 0.1), (x0, cy + 4.6, H + F + 0.25), (x0 + sx * 1.2, cy + 4.6, H + F + 0.25)][::sx], red)
        gs.box((x0 + sx * 0.6, cy, H + F + 0.25), (1.2, 9.2, 0.04), red)
    for k in range(4):                                     # downlights
        for j in range(2):
            gs.box((-7.5 + k * 5, cy - 2 + j * 4, H - 0.02), (1.2, 0.5, 0.04), lamp)
    # two pump islands with banded columns, dispensers, bollards, extinguishers
    for ix in (-5.0, 5.0):
        gs.box((ix, cy, 0.2), (1.4, 5.0, 0.2), island)
        gs.box((ix, cy, 0.1), (1.5, 5.1, 0.02), yellow)
        # column (rises through the island to the canopy), red/white bands
        for b in range(6):
            z0 = 0.3 + b * (H - 0.3) / 6
            gs.box((ix, cy, z0 + (H - 0.3) / 12), (0.6, 0.6, (H - 0.3) / 6), red if b % 2 == 0 else white)
        for dy in (-1.5, 1.5):                             # dispensers
            y = cy + dy
            gs.box((ix, y, 1.2), (0.9, 0.55, 1.8), red)
            gs.box((ix, y, 2.2), (0.95, 0.6, 0.2), white)
            for sx in (-1, 1):
                gs.box((ix + sx * 0.46, y, 1.55), (0.02, 0.36, 0.3), screen)
                gs.box((ix + sx * 0.46, y + 0.18, 0.95), (0.06, 0.08, 0.35), dark)   # nozzle holster
                gs.box((ix + sx * 0.5, y - 0.05, 0.8), (0.03, 0.03, 0.9), hose)
        for dy in (-2.4, 2.4):                             # crash bollards
            gs.lathe([(0.0, 0.0), (0.11, 0.0), (0.11, 0.9), (0.0, 0.95)], yellow, seg=10, c=(ix, cy + dy, 0.3))
        gs.lathe([(0.0, 0.0), (0.09, 0.0), (0.09, 0.45), (0.05, 0.55), (0.0, 0.55)], red, seg=10, c=(ix + 0.55, cy + 2.1, 0.3))
    # shop / office block behind: white composite, red stripe, glass front
    by0, by1, bh = 14.0, 19.5, 3.6
    gs.box((0, (by0 + by1) / 2, bh / 2), (14, by1 - by0, bh), white, skip=('front',))
    gs.face([(-7, by0, 0), (-1.6, by0, 0), (-1.6, by0, bh), (-7, by0, bh)], white)
    gs.face([(1.6, by0, 2.6), (7, by0, 2.6), (7, by0, bh), (1.6, by0, bh)], white)
    gs.face([(-1.6, by0, 2.6), (1.6, by0, 2.6), (1.6, by0, bh), (-1.6, by0, bh)], white)
    gs.face([(1.6, by0 + 0.02, 0.1), (7, by0 + 0.02, 0.1), (7, by0 + 0.02, 2.6), (1.6, by0 + 0.02, 2.6)], glass)
    gs.face([(-1.6, by0 + 0.05, 0.1), (1.6, by0 + 0.05, 0.1), (1.6, by0 + 0.05, 2.5), (-1.6, by0 + 0.05, 2.5)], glass)
    gs.box((0, by0 - 0.03, 3.0), (14.02, 0.06, 0.35), red)
    gs.box((0, by0 - 0.6, 2.75), (14.4, 1.2, 0.08), white)   # entrance canopy
    export(os.path.join(OUT, "gas_station.glb"), [gs.obj()])

# ============================================================ metro entrance (ورودی مترو)
# References (2026-12-19, /workspace/work/ref/metro: Tajrish and Navvab-Safavi entrances, Shahid
# Beheshti, Boostan-e Laleh, Mahdiyeh): a stone-clad kiosk with a deep stepped arch in red-brown
# stone rings over the stair mouth, the yellow square Tehran Metro logo top-right, the station name
# in Persian above the arch (added in Godot), grey granite paving, stainless handrails down the stairs.
# Output: $TB_OUT/metro_entrance.glb, 6 x 4.5 x 5 m, front (arch) at Blender y = 0, body toward +Y.
def build_metro_entrance():
    reset(); B._IMG_CACHE.clear(); B._MAT_CACHE.clear()
    stone = mat("me_stone", img=image("me_stone", B.tex_stone(256, '#B9AA95', 4, 2, 3)), rough=0.8)
    ring = [mat("me_r%d" % i, color=hexc(c), rough=0.6) for i, c in enumerate(['#8E4A33', '#A45A3E', '#B9694A'])]
    gran = mat("me_gran", img=image("me_gran", B.tex_stone(256, '#8E8C88', 3, 1, 5)), rough=0.5)
    dark = mat("me_dark", color=hexc('#0B0B0D'), rough=1.0)
    steel = mat("me_steel", color=hexc('#C9CDD1'), rough=0.25, metal=0.9)
    yel = mat("me_yel", color=hexc('#F2C230'), rough=0.4, emit=(hexc('#F2C230'), 0.6))
    blk = mat("me_blk", color=hexc('#111111'), rough=0.5)
    lamp = mat("me_lamp", color=hexc('#FFFFFF'), rough=0.2, emit=(hexc('#FFF2D6'), 2.5))
    me = MB("metro_entrance")
    W, D, H = 6.0, 4.5, 5.0
    ow, oh = 2.6, 3.0           # opening
    me.box((0, D / 2, H / 2), (W, D, H), stone, tile=1.5, skip=('front',))
    # front with the opening (pointed-ish round arch), as quads around it
    me.face([(-W / 2, 0, 0), (-ow / 2 - 0.9, 0, 0), (-ow / 2 - 0.9, 0, H), (-W / 2, 0, H)], stone, tile=1.5)
    me.face([(ow / 2 + 0.9, 0, 0), (W / 2, 0, 0), (W / 2, 0, H), (ow / 2 + 0.9, 0, H)], stone, tile=1.5)
    me.face([(-ow / 2 - 0.9, 0, oh + 0.9), (ow / 2 + 0.9, 0, oh + 0.9), (ow / 2 + 0.9, 0, H), (-ow / 2 - 0.9, 0, H)], stone, tile=1.5)
    # three stepped rings, each 0.3 deep, outer one flush with the facade
    for k in range(3):
        r_out = ow / 2 + 0.9 - k * 0.3
        r_in = r_out - 0.3
        y0, y1 = k * 0.3, (k + 1) * 0.3
        spring = oh + 0.9 - r_out
        seg = 14
        for i in range(seg):
            a0 = math.pi * i / seg; a1 = math.pi * (i + 1) / seg
            P = lambda r, a, y: (math.cos(a) * r, y, spring + math.sin(a) * r)
            me.face([P(r_out, a0, y0), P(r_out, a1, y0), P(r_in, a1, y0), P(r_in, a0, y0)][::-1], ring[k])
            me.face([P(r_in, a0, y0), P(r_in, a1, y0), P(r_in, a1, y1), P(r_in, a0, y1)], ring[k])
        for sx in (-1, 1):
            me.face([(sx * r_out, y0, 0), (sx * r_in, y0, 0), (sx * r_in, y0, spring), (sx * r_out, y0, spring)][::sx], ring[k])
            me.face([(sx * r_in, y0, 0), (sx * r_in, y1, 0), (sx * r_in, y1, spring), (sx * r_in, y0, spring)][::-sx], ring[k])
    # stairs going down into the dark
    sw = ow - 0.2
    for k in range(7):
        y = 0.9 + k * 0.35
        z = -k * 0.18
        me.box((0, y + 0.175, z + 0.05), (sw, 0.35, 0.1), gran, tile=0.8)
    me.box((0, D - 0.2, 1.0), (sw + 0.2, 0.1, 3.0), dark)                       # black depth
    me.face([(-sw / 2, 0.9, 3.2), (sw / 2, 0.9, 3.2), (sw / 2, D - 0.2, 3.2), (-sw / 2, D - 0.2, 3.2)][::-1], dark)
    for sx in (-1, 1):
        me.face([(sx * sw / 2, 0.9, -1.4), (sx * sw / 2, D - 0.2, -1.4), (sx * sw / 2, D - 0.2, 3.2), (sx * sw / 2, 0.9, 3.2)][::-sx], stone, tile=1.5)
        me.box((sx * (sw / 2 - 0.12), 2.0, 0.6), (0.05, 2.6, 0.05), steel)          # handrails
    me.box((0, 0.6, 0.03), (sw, 1.2, 0.06), gran, tile=0.8)                         # landing
    # yellow metro logo square, top right of the arch
    lx, lz = 1.95, 4.15
    me.box((lx, -0.03, lz), (0.75, 0.06, 0.75), yel)
    me.face([(lx - 0.25, -0.07, lz - 0.22), (lx + 0.25, -0.07, lz - 0.22), (lx + 0.25, -0.07, lz + 0.05), (lx - 0.25, -0.07, lz + 0.05)], blk)
    me.face([(lx - 0.25, -0.07, lz + 0.05), (lx + 0.05, -0.07, lz + 0.05), (lx - 0.05, -0.07, lz + 0.24), (lx - 0.25, -0.07, lz + 0.24)], blk)
    me.box((0, 1.5, 3.15), (1.6, 0.3, 0.04), lamp)
    me.box((0, D / 2, H + 0.08), (W + 0.2, D + 0.2, 0.16), stone, tile=1.5)
    export(os.path.join(OUT, "metro_entrance.glb"), [me.obj()])

# ============================================================ Yalda spread (سفرهٔ شب یلدا)
# References (2026-12-19, /workspace/work/ref/yalda: Digikala/Denzo Yalda table photos): a red
# termeh cloth with paisley, a halved watermelon cut into red wedges with green rind, split
# pomegranates and a bowl of arils, a bowl of mixed nuts, a Divan of Hafez, small candles in gold cups.
# Output: items/yalda_sofreh.glb sized for the 1.0 x 0.6 coffee table top (origin at table top).
def tex_termeh(n=256, seed=331):
    rng = np.random.default_rng(seed)
    img = np.zeros((n, n, 3), np.float32); img[:] = hexc('#8E1B22')
    yy, xx = np.mgrid[0:n, 0:n]
    for _ in range(26):
        cx, cy = rng.integers(0, n, 2); r = rng.integers(10, 20)
        d = np.hypot(xx - cx, (yy - cy) * 1.4)
        img[(d < r) & (d > r - 3)] = hexc('#D9A441')
        img[d < r * 0.35] = hexc('#1F4E5A')
    # (no border: the cloth tiles)
    return img

def tex_specks(base, speck, n=128, cnt=120, r=(1, 3), seed=341, bg_noise=0.15):
    rng = np.random.default_rng(seed)
    img = np.zeros((n, n, 3), np.float32); img[:] = hexc(base)
    img *= (1 - bg_noise + bg_noise * fbm(n, n, 4, 3, seed))[..., None]
    yy, xx = np.mgrid[0:n, 0:n]
    for _ in range(cnt):
        cx, cy = rng.integers(0, n, 2); rr = rng.integers(r[0], r[1] + 1)
        img[np.hypot(xx - cx, (yy - cy) * 1.6) < rr] = hexc(speck if isinstance(speck, str) else speck[int(rng.integers(len(speck)))])
    return img

def build_yalda():
    # v0.9 richer spread (refs above): termeh draped to the floor like a korsi quilt, carved watermelon
    # (flesh up, zigzag rim) on a brass platter + wedges, whole and split pomegranates + a bowl of arils,
    # persimmons and oranges, mixed nuts, a plate of ghotab, a tea tray with two estekans and a qandan,
    # an open Divan of Hafez, tall red candles in brass holders, a small vase of red flowers.
    reset(); B._IMG_CACHE.clear(); B._MAT_CACHE.clear()
    termeh = mat("y_termeh", img=image("y_termeh", tex_termeh()), rough=0.9)
    rind = mat("y_rind", img=image("y_rind", tex_specks('#2E6B2A', '#5E9B3E', cnt=60, r=(2, 5), seed=342)), rough=0.5)
    flesh = mat("y_flesh", img=image("y_flesh", tex_specks('#E0313B', '#1A1210', cnt=70, r=(1, 2), seed=343)), rough=0.5)
    white = mat("y_white", color=hexc('#F1EAD0'), rough=0.6)
    anar = mat("y_anar", color=hexc('#9E1B2A'), rough=0.4)
    arils = mat("y_arils", img=image("y_arils", tex_specks('#7A0C1C', ['#D3112E', '#E8334A', '#B00D24'], cnt=260, r=(2, 4), seed=344)), rough=0.2, emit=(hexc('#3A0008'), 0.25))
    brass = mat("y_brass", color=hexc('#C9A043'), rough=0.3, metal=0.9)
    nuts = mat("y_nuts", img=image("y_nuts", tex_specks('#9A6A3A', ['#C89B5E', '#6E4423', '#E2C48E', '#7CA04A'], cnt=220, r=(3, 6), seed=345)), rough=0.8)
    persim = mat("y_persim", color=hexc('#E9781F'), rough=0.45)
    orange = mat("y_orange", color=hexc('#F39A1E'), rough=0.6)
    leaf = mat("y_leaf", color=hexc('#3D6B2C'), rough=0.6)
    ghotab = mat("y_ghotab", color=hexc('#D9B27A'), rough=0.8)
    sugar = mat("y_sugar", color=hexc('#FFFFFF'), rough=0.9)
    glass = mat("y_glass", color=hexc('#E8F0F2'), rough=0.05, alpha=0.35)
    tea = mat("y_tea", color=hexc('#8A2E0B'), rough=0.1)
    book = mat("y_book", color=hexc('#5A2A1A'), rough=0.6)
    page = mat("y_page", color=hexc('#EFE6CF'), rough=0.9)
    flame = mat("y_flame", color=hexc('#FFC24A'), rough=0.2, emit=(hexc('#FF9A2A'), 5.0))
    redwax = mat("y_redwax", color=hexc('#B3121F'), rough=0.5)
    flower = mat("y_flower", color=hexc('#C8102E'), rough=0.7)
    y = MB("yalda_sofreh")
    W, D, T = 1.3, 0.9, 0.4               # cloth size and the table height it drapes down
    y.box((0, 0, 0.004), (W, D, 0.008), termeh, tile=0.6)
    for sy in (-1, 1):
        y.face([(-W / 2, sy * D / 2, 0.0), (W / 2, sy * D / 2, 0.0), (W / 2 + 0.02, sy * (D / 2 + 0.06), -T + 0.02), (-W / 2 - 0.02, sy * (D / 2 + 0.06), -T + 0.02)][::-sy], termeh, tile=0.6)
    for sx in (-1, 1):
        y.face([(sx * W / 2, -D / 2, 0.0), (sx * W / 2, D / 2, 0.0), (sx * (W / 2 + 0.06), D / 2 + 0.02, -T + 0.02), (sx * (W / 2 + 0.06), -D / 2 - 0.02, -T + 0.02)][::sx], termeh, tile=0.6)
    # brass platter + carved watermelon half, flesh up, zigzag rind rim
    cx, cy = -0.3, 0.12
    y.lathe([(0.0, 0.0), (0.2, 0.0), (0.22, 0.02), (0.0, 0.02)], brass, seg=24, c=(cx, cy, 0.008))
    R = 0.15
    y.lathe([(0.0, 0.0), (0.06, 0.005), (0.11, 0.03), (0.14, 0.07), (R, 0.11)], rind, seg=20, c=(cx, cy, 0.03))
    y.lathe([(R - 0.012, 0.11), (0.0, 0.112)], flesh, seg=20, c=(cx, cy, 0.03))
    for k in range(20):
        a0 = 2 * math.pi * k / 20; a1 = 2 * math.pi * (k + 1) / 20; am = (a0 + a1) / 2
        y.face([(cx + R * math.cos(a0), cy + R * math.sin(a0), 0.14), (cx + R * math.cos(a1), cy + R * math.sin(a1), 0.14),
                (cx + R * math.cos(am), cy + R * math.sin(am), 0.175)], rind)
        y.face([(cx + R * math.cos(am), cy + R * math.sin(am), 0.175), (cx + R * math.cos(a1), cy + R * math.sin(a1), 0.14),
                (cx + R * math.cos(a0), cy + R * math.sin(a0), 0.14)], rind)
    # wedges on a plate
    y.lathe([(0.0, 0.0), (0.13, 0.0), (0.14, 0.012), (0.0, 0.012)], white, seg=20, c=(-0.05, -0.22, 0.008))
    for k in range(4):
        a = -0.6 + k * 0.4
        ox, oy = -0.05 + 0.03 * math.cos(a), -0.22 + 0.03 * math.sin(a)
        dx, dy = math.cos(a), math.sin(a)
        px, py = -dy, dx
        Lw, Hw, Tw = 0.1, 0.07, 0.022
        p0 = (ox, oy, 0.022); p1 = (ox + dx * Lw, oy + dy * Lw, 0.022); p2 = (ox + dx * Lw / 2, oy + dy * Lw / 2, 0.022 + Hw)
        off = lambda p, s: (p[0] + px * s, p[1] + py * s, p[2])
        y.face([off(p0, -Tw / 2), off(p1, -Tw / 2), off(p2, -Tw / 2)], flesh)
        y.face([off(p2, Tw / 2), off(p1, Tw / 2), off(p0, Tw / 2)], flesh)
        y.face([off(p0, -Tw / 2), off(p0, Tw / 2), off(p1, Tw / 2), off(p1, -Tw / 2)], rind)
    # pomegranates (whole, split) + bowl of arils
    for (px_, py_) in ((0.22, 0.25), (0.31, 0.17)):
        y.lathe([(0.0, 0.0), (0.045, 0.006), (0.057, 0.04), (0.042, 0.08), (0.016, 0.09), (0.022, 0.108), (0.0, 0.1)], anar, seg=14, c=(px_, py_, 0.008))
    y.lathe([(0.0, 0.0), (0.05, 0.004), (0.058, 0.03), (0.05, 0.045)], anar, seg=14, c=(0.13, 0.3, 0.008))
    y.lathe([(0.05, 0.045), (0.0, 0.047)], arils, seg=14, c=(0.13, 0.3, 0.008))
    y.lathe([(0.0, 0.0), (0.035, 0.0), (0.035, 0.03), (0.1, 0.07), (0.0, 0.07)], brass, seg=18, c=(0.42, -0.2, 0.008))
    y.lathe([(0.095, 0.066), (0.06, 0.085), (0.0, 0.09)], arils, seg=18, c=(0.42, -0.2, 0.008), urep=3, vscale=3)
    # persimmons + oranges
    for k, (fx, fy) in enumerate(((0.03, 0.31), (0.09, 0.22), (-0.02, 0.23))):
        y.lathe([(0.0, 0.0), (0.04, 0.004), (0.048, 0.025), (0.04, 0.045), (0.0, 0.05)], persim, seg=12, c=(fx, fy, 0.008))
        y.box((fx, fy, 0.06), (0.03, 0.03, 0.008), leaf)
    for (fx, fy) in ((0.5, 0.3), (0.55, 0.2)):
        y.lathe([(0.0, 0.0), (0.03, 0.004), (0.042, 0.035), (0.03, 0.068), (0.0, 0.072)], orange, seg=12, c=(fx, fy, 0.008))
    # nuts bowl + ghotab plate
    y.lathe([(0.0, 0.0), (0.04, 0.0), (0.09, 0.055), (0.0, 0.055)], brass, seg=18, c=(0.17, -0.03, 0.008))
    y.lathe([(0.085, 0.05), (0.05, 0.075), (0.0, 0.08)], nuts, seg=18, c=(0.17, -0.03, 0.008), urep=3, vscale=3)
    y.lathe([(0.0, 0.0), (0.1, 0.0), (0.11, 0.01), (0.0, 0.01)], white, seg=18, c=(0.22, -0.26, 0.008))
    for k in range(7):
        a = k * 2 * math.pi / 7
        y.box((0.22 + 0.06 * math.cos(a), -0.26 + 0.06 * math.sin(a), 0.03), (0.035, 0.025, 0.022), ghotab)
    # tea tray: two estekans + qandan
    y.box((-0.47, -0.22, 0.012), (0.24, 0.16, 0.01), brass)
    for k in range(2):
        gx = -0.53 + k * 0.1
        y.lathe([(0.0, 0.0), (0.02, 0.0), (0.016, 0.03), (0.022, 0.065), (0.0, 0.065)], glass, seg=10, c=(gx, -0.23, 0.017))
        y.lathe([(0.0, 0.0), (0.017, 0.002), (0.014, 0.028), (0.0, 0.028)], tea, seg=10, c=(gx, -0.23, 0.02))
    y.lathe([(0.0, 0.0), (0.025, 0.0), (0.04, 0.04), (0.0, 0.04)], brass, seg=12, c=(-0.43, -0.17, 0.017))
    for k in range(4):
        y.box((-0.43 + (k % 2 - 0.5) * 0.02, -0.17 + (k // 2 - 0.5) * 0.02, 0.06), (0.016, 0.016, 0.016), sugar)
    # open Divan of Hafez
    for sx in (-1, 1):
        y.face([(-0.52 + sx * 0.0, 0.2, 0.02), (-0.52 + sx * 0.12, 0.2, 0.012), (-0.52 + sx * 0.12, 0.36, 0.012), (-0.52, 0.36, 0.02)][::sx], page)
    y.box((-0.52, 0.28, 0.006), (0.26, 0.18, 0.008), book)
    # tall red candles in brass holders + a vase of red flowers
    for (qx, qy) in ((-0.12, 0.32), (0.58, -0.02), (-0.6, 0.05)):
        y.lathe([(0.0, 0.0), (0.04, 0.0), (0.012, 0.03), (0.012, 0.09), (0.035, 0.1), (0.0, 0.1)], brass, seg=12, c=(qx, qy, 0.008))
        y.lathe([(0.0, 0.0), (0.015, 0.0), (0.015, 0.17), (0.0, 0.17)], redwax, seg=10, c=(qx, qy, 0.108))
        y.lathe([(0.0, 0.0), (0.008, 0.01), (0.0, 0.035)], flame, seg=8, c=(qx, qy, 0.28))
    y.lathe([(0.0, 0.0), (0.035, 0.0), (0.045, 0.06), (0.02, 0.13), (0.025, 0.16), (0.0, 0.16)], brass, seg=12, c=(0.46, 0.06, 0.008))
    for k in range(6):
        a = k * 2 * math.pi / 6
        fx, fy = 0.46 + 0.04 * math.cos(a), 0.06 + 0.04 * math.sin(a)
        y.lathe([(0.0, 0.0), (0.03, 0.01), (0.028, 0.035), (0.0, 0.045)], flower, seg=8, c=(fx, fy, 0.2 + 0.02 * (k % 2)))
    export(os.path.join(ITEMS, "yalda_sofreh.glb"), [y.obj()])

# ============================================================ school campus (حیاط و ساختمان مدرسه)
# References (2026-12-19): /workspace/work/ref/school_ext (tricolour-painted school walls with
# grilled windows, flagpole by the entrance, old brick dabirestan with loudspeaker and blue name
# board) and /workspace/work/ref/school_yard (3-storey yellow-brick school with big grilled windows,
# murals on the yard walls, white yard wall with a painted gate and a green name board on two posts,
# morning-assembly platform (سکوی صبحگاه) with a green canopy and lectern facing the students).
# Origin: gate centre on the avenue property line; plot x ±13.5, Blender +y into the plot (Godot -z).
# The middle of the ground floor (x ±7, y 22..34) is the playable classroom box built by city.gd.
def tex_mural(n=512, seed=351):
    rng = np.random.default_rng(seed)
    img = np.zeros((n, n, 3), np.float32)
    yy, xx = np.mgrid[0:n, 0:n] / n
    sky = np.stack([0.45 + 0.4 * yy, 0.7 + 0.2 * yy, 0.95 + 0 * yy], -1)
    img[:] = sky
    hills = 0.55 + 0.08 * np.sin(xx * 9 + 1.3) + 0.05 * np.sin(xx * 23)
    img[yy > hills] = hexc('#5C9E3E')
    img[(yy > hills) & (yy > hills + 0.18)] = hexc('#3F7D2E')
    for _ in range(6):                                  # clouds
        cx, cy = rng.random(), rng.random() * 0.35
        d = np.hypot((xx - cx) * 2.2, (yy - cy) * 4.0)
        img[d < 0.09] = hexc('#FFFFFF')
    band = (np.abs(yy - (0.42 + 0.06 * np.sin(xx * 6.3))) < 0.05)   # flag ribbon
    rib = yy - (0.42 + 0.06 * np.sin(xx * 6.3))
    img[band & (rib < -0.017)] = hexc('#239F40')
    img[band & (np.abs(rib) <= 0.017)] = hexc('#FFFFFF')
    img[band & (rib > 0.017)] = hexc('#DA0000')
    return img

def tex_flag(n=256):
    img = np.zeros((n, n, 3), np.float32)
    img[: n // 3] = hexc('#239F40'); img[n // 3: 2 * n // 3] = hexc('#FFFFFF'); img[2 * n // 3:] = hexc('#DA0000')
    yy, xx = np.mgrid[0:n, 0:n]
    d = np.hypot(xx - n / 2, yy - n / 2)
    img[(d < n * 0.08) & (d > n * 0.06) & (yy > n * 0.4)] = hexc('#DA0000')
    img[(np.abs(xx - n / 2) < n * 0.008) & (np.abs(yy - n / 2) < n * 0.09)] = hexc('#DA0000')
    return img

def build_school_campus():
    reset(); B._IMG_CACHE.clear(); B._MAT_CACHE.clear()
    ybrick = mat("sc_ybrick", img=image("sc_ybrick", B.tex_brick(512, '#D8B46E', '#EADCC0', 16, 8, 352)), rough=0.85)
    white = mat("sc_white", img=image("sc_white", B.tex_plaster(256, '#F1EEE6', 353)), rough=0.9)
    red = mat("sc_red", color=hexc('#C8283A'), rough=0.7)
    green = mat("sc_green", color=hexc('#1F8A4C'), rough=0.6)
    mural = mat("sc_mural", img=image("sc_mural", tex_mural()), rough=0.8)
    asph = mat("sc_asph", img=image("sc_asph", B.tex_stone(256, '#8A8780', 354, 8, 8)), rough=0.95)
    line = mat("sc_line", color=hexc('#F4F4F0'), rough=0.6)
    iron = mat("sc_iron", color=hexc('#2C3A40'), rough=0.4, metal=0.7)
    steel = mat("sc_steel", color=hexc('#C9CDD1'), rough=0.25, metal=0.9)
    glass = mat("sc_glass", color=hexc('#9DB8C8'), rough=0.05, metal=0.3)
    frame = mat("sc_frame", color=hexc('#EDEDED'), rough=0.5)
    concrete = mat("sc_conc", img=image("sc_conc", B.tex_plaster(256, '#BDB7AA', 355)), rough=0.9)
    flag = mat("sc_flag", img=image("sc_flag", tex_flag()), rough=0.8)
    canopy = mat("sc_canopy", color=hexc('#2E7D4F'), rough=0.6)
    wood = mat("sc_wood", color=hexc('#8A5A33'), rough=0.6)
    s = MB("school_campus")
    PX, Y0, Y1, Y2 = 13.5, 0.0, 22.0, 34.0        # plot half-width, front wall, building front, building back
    WH = 2.6                                      # yard wall height
    # ---------------- yard
    s.box((0, (Y0 + Y1) / 2, 0.02), (2 * PX - 0.3, Y1 - Y0 - 0.3, 0.04), asph, tile=4.0)
    cx, cy, cw, cd = 1.0, 10.5, 18.0, 10.0        # futsal court lines
    for (a, b, w_, d_) in ((cx, cy - cd / 2, cw, 0.08), (cx, cy + cd / 2, cw, 0.08), (cx - cw / 2, cy, 0.08, cd), (cx + cw / 2, cy, 0.08, cd), (cx, cy, 0.08, cd)):
        s.box((a, b, 0.043), (w_, d_, 0.006), line)
    ring = [(cx + 1.5 * math.cos(t_), cy + 1.5 * math.sin(t_)) for t_ in np.linspace(0, 2 * math.pi, 25)]
    for k in range(24):
        (xa, ya), (xb, yb) = ring[k], ring[k + 1]
        s.box(((xa + xb) / 2, (ya + yb) / 2, 0.043), (max(0.08, abs(xb - xa)), max(0.08, abs(yb - ya)), 0.006), line)
    for sx in (-1, 1):                            # futsal goals
        gx = cx + sx * cw / 2
        for gy in (-1.5, 1.5):
            s.box((gx, cy + gy, 1.0), (0.08, 0.08, 2.0), steel)
        s.box((gx, cy, 2.0), (0.08, 3.08, 0.08), steel)
        s.box((gx + sx * 0.6, cy, 1.0), (1.2, 3.0, 0.02), mat("sc_net", color=hexc('#EEEEEE'), rough=0.9, alpha=0.35), skip=('front', 'back', 'left', 'right'))
    # ---------------- yard walls (white, tricolour bands, mural panels), gate posts, name board
    def wall(x0, y0, x1, y1):
        L = math.hypot(x1 - x0, y1 - y0)
        c = ((x0 + x1) / 2, (y0 + y1) / 2)
        horiz = abs(y1 - y0) < 1e-6
        sz = (L, 0.3) if horiz else (0.3, L)
        s.box((c[0], c[1], WH / 2), (sz[0], sz[1], WH), white, tile=2.0)
        s.box((c[0], c[1], WH + 0.06), (sz[0] + 0.1, sz[1] + 0.1, 0.12), concrete, tile=2.0)
        for side in (-1, 1):                      # painted bands both faces
            off = 0.155 * side
            if horiz:
                s.face([(x0, c[1] + off, 0.0), (x1, c[1] + off, 0.0), (x1, c[1] + off, 0.35), (x0, c[1] + off, 0.35)][::(-1 if side < 0 else 1)], red)
            else:
                s.face([(c[0] + off, y0, 0.0), (c[0] + off, y1, 0.0), (c[0] + off, y1, 0.35), (c[0] + off, y0, 0.35)][::(1 if side < 0 else -1)], red)
    wall(-PX, Y0, -2.75, Y0); wall(2.75, Y0, PX, Y0)
    wall(-PX, Y0, -PX, Y1); wall(PX, Y0, PX, Y1)
    # mural panels on the inner face of the side walls and the street face of the front wall
    for (x0, x1) in ((-12.5, -4.0), (4.0, 12.5)):
        s.face([(x0, -0.16, 0.5), (x1, -0.16, 0.5), (x1, -0.16, 2.3), (x0, -0.16, 2.3)][::-1], mural, uvs=[(0, 0), (1, 0), (1, 1), (0, 1)][::-1])
    for sx in (-1, 1):
        x = sx * (PX - 0.16)
        pts = [(x, 2.0, 0.5), (x, 19.0, 0.5), (x, 19.0, 2.3), (x, 2.0, 2.3)]
        s.face(pts if sx > 0 else pts[::-1], mural, uvs=[(0, 0), (3, 0), (3, 1), (0, 1)] if sx > 0 else [(0, 0), (3, 0), (3, 1), (0, 1)][::-1])
    for sx in (-1, 1):
        s.box((sx * 3.05, 0.0, 1.6), (0.6, 0.6, 3.2), white, tile=2.0)
        s.box((sx * 3.05, 0.0, 3.25), (0.75, 0.75, 0.1), concrete)
        s.box((sx * 2.2, -0.05, 4.1), (0.1, 0.1, 2.2), iron)                    # sign posts
        # gate leaves swung open against the inside of the wall
        gx0 = sx * 2.75
        s.box((sx * 4.1, 0.35, 1.05), (2.7, 0.05, 1.9), iron)
        for k in range(10):
            s.box((sx * (2.85 + k * 0.27), 0.33, 1.05), (0.04, 0.06, 1.9), iron)
    s.box((0, -0.05, 4.6), (5.4, 0.12, 1.0), green)                               # name board (text in Godot)
    s.box((0, -0.05, 4.6), (5.6, 0.1, 1.15), steel)
    # ---------------- building: wings + two upper floors in yellow brick, grilled windows
    GH, FH, NF = 4.4, 3.4, 2
    HT = GH + NF * FH
    for sx in (-1, 1):                            # ground-floor wings (closed rooms)
        x0, x1 = sx * 7.0, sx * PX
        s.box(((x0 + x1) / 2, (Y1 + Y2) / 2, GH / 2), (abs(x1 - x0), Y2 - Y1, GH), ybrick, tile=2.5)
    s.box((0, (Y1 + Y2) / 2, GH + NF * FH / 2), (2 * PX, Y2 - Y1, NF * FH), ybrick, tile=2.5, skip=('bottom',))
    s.box((0, (Y1 + Y2) / 2, HT + 0.25), (2 * PX + 0.3, Y2 - Y1 + 0.3, 0.5), concrete, tile=2.0)
    # tricolour bands across the front (refs: painted school facades)
    s.box((0, Y1 - 0.03, 0.4), (2 * PX, 0.05, 0.8), red)
    s.box((0, Y1 - 0.03, GH - 0.35), (2 * PX, 0.05, 0.5), green)
    def window(x, y, z, w=2.2, h=1.7, facing=-1):
        s.box((x, y, z), (w, 0.06, h), frame)
        s.box((x, y + facing * 0.02, z), (w - 0.16, 0.06, h - 0.16), glass)
        s.box((x, y + facing * 0.08, z - h / 2 - 0.06), (w + 0.2, 0.16, 0.08), concrete)       # sill
        for k in range(int(w / 0.16)):                                                     # iron grille
            s.box((x - w / 2 + 0.1 + k * 0.16, y + facing * 0.12, z), (0.025, 0.025, h), iron)
        for zz in (z - h / 3, z + h / 3):
            s.box((x, y + facing * 0.12, zz), (w, 0.03, 0.03), iron)
    for f in range(NF):
        zc = GH + f * FH + 1.6
        for k in range(8):
            x = -PX + 1.7 + k * ((2 * PX - 3.4) / 7)
            window(x, Y1 - 0.04, zc)
            window(x, Y2 + 0.04, zc, facing=1)
        s.box((0, Y1 - 0.05, GH + f * FH + 0.05), (2 * PX, 0.1, 0.1), concrete)
    for sx in (-1, 1):                            # wing windows + doors on the ground floor
        window(sx * 10.3, Y1 - 0.04, 2.0, w=3.6)
        window(sx * 10.3, Y2 + 0.04, 2.0, w=3.6, facing=1)
    # side windows
    for f in range(NF + 1):
        for k in range(3):
            y = Y1 + 2.2 + k * 3.8
            zc = (2.0 if f == 0 else GH + (f - 1) * FH + 1.6)
            for sx in (-1, 1):
                X = sx * (PX + 0.04)
                s.box((X, y, zc), (0.06, 1.8, 1.5), frame)
                s.box((X + sx * 0.02, y, zc), (0.06, 1.64, 1.34), glass)
    # grilles over the classroom box's shop windows (glass at |x| 1.55..6.5, z 0.7..3.3)
    for sx in (-1, 1):
        for k in range(32):
            s.box((sx * (1.6 + k * 0.155), Y1 - 0.12, 2.0), (0.025, 0.025, 2.6), iron)
    # entrance canopy + loudspeakers + emblem panel
    s.box((0, Y1 - 0.9, 3.12), (3.6, 1.9, 0.12), concrete)
    for sx in (-1, 1):
        s.box((sx * 1.7, Y1 - 1.75, 1.53), (0.12, 0.12, 3.06), steel)
    for sx in (-1, 1):
        s.lathe([(0.0, 0.0), (0.06, 0.0), (0.22, 0.35), (0.0, 0.35)], frame, seg=12, c=(sx * 5.0, Y1 - 0.3, HT - 0.6))
    # ---------------- assembly platform (سکوی صبحگاه) with green canopy, lectern, flagpole
    PXc, PYc, PW, PD, PH = -7.0, 18.5, 6.0, 3.2, 0.5
    s.box((PXc, PYc, PH / 2), (PW, PD, PH), green, tile=1.0)
    s.box((PXc, PYc - PD / 2 - 0.3, 0.12), (2.4, 0.6, 0.24), concrete)                   # step
    s.box((PXc, PYc, PH + 0.01), (PW, PD, 0.02), mat("sc_tile", img=image("sc_tile", B.tex_stone(256, '#D9D4C8', 356, 6, 6)), rough=0.5), tile=0.8)
    for sx in (-1, 1):
        for sy in (-1, 1):
            s.box((PXc + sx * (PW / 2 - 0.15), PYc + sy * (PD / 2 - 0.15), PH + 1.4), (0.12, 0.12, 2.8), steel)
    s.box((PXc, PYc, PH + 2.85), (PW + 0.4, PD + 0.4, 0.1), canopy)
    s.box((PXc, PYc - PD / 2 - 0.1, PH + 2.6), (PW + 0.4, 0.06, 0.5), canopy)
    s.box((PXc, PYc - 0.3, PH + 0.6), (0.7, 0.45, 1.2), wood)                             # lectern
    s.box((PXc, PYc - 0.3, PH + 1.22), (0.8, 0.55, 0.05), wood)
    FXp, FYp = -11.0, 18.5
    s.box((FXp, FYp, 0.15), (1.2, 1.2, 0.3), concrete)
    s.lathe([(0.0, 0.0), (0.06, 0.0), (0.035, 8.0), (0.0, 8.05)], steel, seg=10, c=(FXp, FYp, 0.3))
    s.lathe([(0.0, 0.0), (0.08, 0.0), (0.08, 0.1), (0.0, 0.16)], mat("sc_gold", color=hexc('#D4AF37'), rough=0.3, metal=0.9), seg=10, c=(FXp, FYp, 8.32))
    for k in range(6):                            # waving flag strips
        x0_ = FXp + 0.05 + k * 0.32
        w0 = 0.12 * math.sin(k * 0.9); w1 = 0.12 * math.sin((k + 1) * 0.9)
        u0, u1 = k / 6, (k + 1) / 6
        s.face([(x0_, FYp + w0, 6.6), (x0_ + 0.32, FYp + w1, 6.6), (x0_ + 0.32, FYp + w1, 7.9), (x0_, FYp + w0, 7.9)], flag, uvs=[(u0, 1), (u1, 1), (u1, 0), (u0, 0)])
        s.face([(x0_, FYp + w0, 7.9), (x0_ + 0.32, FYp + w1, 7.9), (x0_ + 0.32, FYp + w1, 6.6), (x0_, FYp + w0, 6.6)], flag, uvs=[(u0, 0), (u1, 0), (u1, 1), (u0, 1)])
    # ---------------- drinking fountains (آبخوری) on the right wall + benches on the left
    s.box((PX - 0.65, 8.0, 0.45), (0.7, 4.0, 0.9), steel)
    s.box((PX - 0.6, 8.0, 0.92), (0.6, 3.9, 0.06), mat("sc_trough", color=hexc('#8FA5AE'), rough=0.2, metal=0.8))
    for k in range(6):
        s.box((PX - 0.35, 6.4 + k * 0.64, 1.15), (0.06, 0.06, 0.45), steel)
        s.box((PX - 0.45, 6.4 + k * 0.64, 1.35), (0.25, 0.05, 0.05), steel)
    for y in (5.0, 11.0):
        s.box((-PX + 0.6, y, 0.45), (0.45, 2.2, 0.06), wood)
        s.box((-PX + 0.35, y, 0.75), (0.06, 2.2, 0.5), wood)
        for yy_ in (-0.9, 0.9):
            s.box((-PX + 0.6, y + yy_, 0.22), (0.4, 0.06, 0.44), iron)
    export(os.path.join(OUT, "school_campus.glb"), [s.obj()])

if WHAT in ("all", "kababi"):
    build_kababi()
if WHAT in ("all", "supermarket"):
    build_supermarket()
if WHAT in ("all", "clothes"):
    build_clothes()
if WHAT in ("all", "phone"):
    build_phone()
if WHAT in ("all", "bakery"):
    build_bakery_items()
if WHAT in ("all", "bazaar"):
    build_bazaar()
if WHAT in ("all", "k12"):
    build_k12()
    build_school_front()
if WHAT in ("all", "shopitems"):
    build_shop_items()
if WHAT in ("all", "gas"):
    build_gas_station()
if WHAT in ("all", "campus"):
    build_school_campus()
if WHAT in ("all", "metro"):
    build_metro_entrance()
if WHAT in ("all", "yalda"):
    build_yalda()
if WHAT in ("all", "chair"):
    build_chair()
print("DONE interiors")
