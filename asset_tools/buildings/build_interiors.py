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

def build_chair():
    reset()
    B._IMG_CACHE.clear(); B._MAT_CACHE.clear()
    wood = mat("c_wood", img=image("c_wood", tex_wood(256, '#B07A3E', 61)), rough=0.45)
    ch = MB("chair")
    chair_geo(ch, wood, face=1)
    export(os.path.join(ITEMS, "chair.glb"), [ch.obj()])

if WHAT in ("all", "kababi"):
    build_kababi()
if WHAT in ("all", "chair"):
    build_chair()
print("DONE interiors")
