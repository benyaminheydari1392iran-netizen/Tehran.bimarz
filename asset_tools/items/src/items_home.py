# Interactive kitchen & home props. Fronts face Blender -Y (Godot +Z). Doors pivot on hinge origins.
# Rotation notes (Godot): Blender Z rotation == Godot Y rotation (same sign). Blender X == Godot X.
from lib import *
import tex

def crumb(name, base, pores, edge=None):
    def f():
        h = w = 128; a = blank(h, w, hexc(base))
        n = np.random.default_rng(len(name)).random((h, w))
        p = fbm(h, w, 20, 2, len(name))
        a = mixc(a, hexc(pores), ((p > 0.6) | (n > 0.985)).astype(float) * 0.5)
        a[..., :3] *= (0.95 + 0.07 * fbm(h, w, 8, 2, 3))[..., None]
        if edge:
            yy, xx = np.mgrid[0:h, 0:w]
            d = np.minimum(np.minimum(xx, w - 1 - xx), np.minimum(yy, h - 1 - yy)) / (w / 2)
            a = mixc(a, hexc(edge), np.clip(1 - d * 3.2, 0, 1) * 0.9)
            a = mixc(a, hexc(edge), (fbm(h, w, 6, 3, 9) > 0.58).astype(float) * 0.35)
        return a
    return tex._c(name, f)

def matidx(bm, fn):
    for f in bm.faces: f.material_index = fn(f)
    return bm

def shell_box(W, D, H, t, mat_out, grp='body', z0=0.0, open_front=True, inner=None):
    """open-front carcass: back, sides, top, bottom"""
    add(bm_box(W, t, H), mat_out, grp, loc=(0, D / 2 - t / 2, z0 + H / 2))
    for s in (-1, 1):
        add(bm_box(t, D, H), mat_out, grp, loc=(s * (W / 2 - t / 2), 0, z0 + H / 2))
    add(bm_box(W, D, t), mat_out, grp, loc=(0, 0, z0 + H - t / 2))
    add(bm_box(W, D, t), mat_out, grp, loc=(0, 0, z0 + t / 2))
    if inner:
        add(bm_box(W - 2 * t - 0.002, 0.002, H - 2 * t), inner, grp, loc=(0, D / 2 - t - 0.001, z0 + H / 2))

def fridge():
    W, D, H = 0.7, 0.66, 1.8
    white = mat('fridge_enamel', '#e6e9ec', rough=0.25, metal=0.15)
    inner = mat('fridge_inner', '#f3f5f7', rough=0.5)
    glassm = mat('fridge_shelf_glass', '#cfe8f0', rough=0.05, alpha=0.45)
    trim = mat('fridge_trim', '#9aa3ad', rough=0.4)
    grip = mat('fridge_handle', '#b8bcc3', rough=0.25, metal=1.0)
    t = 0.04; zsplit = 1.22
    group('body'); group('shelves')
    shell_box(W, D, H, t, white, inner=inner)
    add(bm_box(W - 2 * t, D - t, t), inner, loc=(0, -t / 2, zsplit))
    for s in (-1, 1):
        add(bm_box(0.004, D - t - 0.01, H - 2 * t), inner, loc=(s * (W / 2 - t - 0.002), -t / 2, H / 2))
    add(bm_box(W - 2 * t - 0.01, 0.004, H - 2 * t), inner, loc=(0, D / 2 - t - 0.002, H / 2))
    add(bm_box(W - 0.004, D - 0.004, 0.05), mat('fridge_kick', '#3a3c40', 0.7), loc=(0, 0.0, 0.025))
    for z in (0.62, 0.9):
        add(bm_box(W - 2 * t - 0.01, D - t - 0.1, 0.008), glassm, 'shelves', loc=(0, 0.03, z))
        add(bm_box(W - 2 * t - 0.01, 0.012, 0.016), trim, 'shelves', loc=(0, -D / 2 + 0.08, z))
    add(bm_box(W - 2 * t - 0.01, D - t - 0.1, 0.008), glassm, 'shelves', loc=(0, 0.03, 1.55))
    add(bm_rbox(W - 2 * t - 0.03, D - t - 0.12, 0.22, 0.02, 2, 'y'), mat('crisper', '#d8eef5', rough=0.1, alpha=0.6), 'shelves', loc=(0, 0.03, 0.18))
    # doors (hinge on the right front edge)
    dT = 0.06; hx = W / 2; hy = -D / 2 - dT / 2
    for name, z0, z1 in (('door_top', zsplit + 0.004, H - 0.002), ('door_bottom', 0.052, zsplit - 0.004)):
        group(name, (hx, hy, z0))
        hh = z1 - z0
        add(bm_rbox(W, dT, hh, 0.012, 3, 'z', bevel2=0.006), white, name, loc=(0, hy, z0 + hh / 2))
        add(bm_box(W - 0.06, 0.012, hh - 0.08), inner, name, loc=(0, hy + dT / 2 + 0.006, z0 + hh / 2))
        nb = 1 if name == 'door_top' else 3
        for k in range(nb):
            bz = z0 + 0.12 + k * (hh - 0.2) / max(1, nb - 1 if nb > 1 else 1) if nb > 1 else z0 + hh * 0.45
            add(bm_box(W - 0.1, 0.07, 0.006), glassm, name, loc=(0, hy + dT / 2 + 0.045, bz))
            add(bm_box(W - 0.1, 0.006, 0.05), glassm, name, loc=(0, hy + dT / 2 + 0.08, bz + 0.025))
        hz0, hz1 = (z0 + 0.06, z0 + 0.36) if name == 'door_top' else (z1 - 0.5, z1 - 0.06)
        add(bm_tube([(-W / 2 + 0.05, hy - dT / 2, hz0), (-W / 2 + 0.05, hy - dT / 2 - 0.04, hz0 + 0.02), (-W / 2 + 0.05, hy - dT / 2 - 0.04, hz1 - 0.02), (-W / 2 + 0.05, hy - dT / 2, hz1)], 0.011, 8), grip, name)
    add(bm_rbox(0.12, 0.004, 0.07, 0.008, 2, 'y'), mat('fridge_display', '#0d1b22', rough=0.2, emit='#5ab0ff', estr=0.4), 'door_top', loc=(0.12, hy - dT / 2 - 0.002, zsplit + 0.3))
    empty('light', (0, 0.0, H - 0.08))
    ro = assemble('fridge')
    def pose(o):
        o['door_top'].rotation_euler = (0, 0, math.radians(75)); o['door_bottom'].rotation_euler = (0, 0, math.radians(110))
        bpy.context.view_layer.update()
    finish('fridge', 'home', ro, ['door_top', 'door_bottom', 'shelves', 'light'],
           notes="doors pivot on right-front hinge; open = Godot rotation_degrees.y +100 (closed 0). shelves separate node; 'light' empty for an OmniLight. Interior is hollow (place food on shelves at z 0.62/0.9/1.55 m)",
           view=(-30, 14), pose=pose)

def bread_mesh(raw=True, grp='body', loc=(0, 0, 0), rot=(0, 0, 0)):
    if raw:
        crumb('tx_crumb_raw3', '#fbe6b8', '#ecca8e')
        fm = mat('bread_raw', '#f1dfb8', rough=0.9, tex='tx_crumb_raw3')
        cm = mat('crust_raw', '#c88a45', rough=0.8)
    else:
        crumb('tx_crumb_toast2', '#d9a35a', '#b9803e', edge='#7a4219')
        fm = mat('bread_toasted', '#d39a4f', rough=0.85, tex='tx_crumb_toast2')
        cm = mat('crust_toasted', '#7a4219', rough=0.8)
    pts = [(-0.05, 0.0), (0.05, 0.0), (0.052, 0.085)]
    for i in range(13):
        a = math.radians(i * 15)
        pts.append((0.03 * math.cos(a) + (0.026 if i < 6 else -0.026 if i > 6 else 0), 0.09 + 0.03 * math.sin(a) * (1.0 if i != 6 else 0.75)))
    pts += [(-0.052, 0.085)]
    pts2 = [(-0.05, 0.0), (0.05, 0.0), (0.052, 0.085), (0.054, 0.1)]
    for i in range(1, 12):
        a = math.radians(i * 15)
        pts2.append((0.054 * math.cos(a), 0.1 + 0.022 * math.sin(a) + 0.006 * math.sin(a * 2) ** 2))
    pts2 += [(-0.054, 0.1), (-0.052, 0.085)]
    bm = bm_profile(pts2, 0.013, 0.002, plane='xz')
    uv_project(bm, 'y')
    matidx(bm, lambda f: 0 if abs(f.normal.y) > 0.7 else 1)
    return add(bm, [fm, cm], grp, loc=loc, rot=rot, uv='keep', name='bread')

def bread_slice():
    group('body'); bread_mesh(True)
    ro = assemble('bread_slice')
    finish('bread_slice', 'home', ro, [], notes="raw slice, origin at bottom centre; materials bread_raw/crust_raw. Swap to toast_slice.glb (or its materials bread_toasted/crust_toasted) when toasted", view=(-25, 15))

def toast_slice():
    group('body'); bread_mesh(False)
    ro = assemble('toast_slice')
    finish('toast_slice', 'home', ro, [], notes="toasted slice, same mesh as bread_slice; materials bread_toasted/crust_toasted", view=(-25, 15))

def toaster():
    chrome = mat('toaster_chrome', '#d5d9de', rough=0.18, metal=1.0)
    red = mat('toaster_red', '#c9362d', rough=0.35)
    dark = mat('toaster_slot', '#121212', rough=0.9)
    blk = mat('toaster_black', '#1b1c1f', rough=0.5)
    L, Wd = 0.28, 0.17
    group('body'); group('lever', (L / 2 + 0.012, 0.0, 0.165))
    add(bm_rbox(L, Wd, 0.12, 0.03, 4, 'z', bevel2=0.01), red, loc=(0, 0, 0.065))
    zb, zt = 0.125, 0.2
    hgt = zt - zb
    for y0, y1 in ((-Wd / 2, -0.046), (-0.014, 0.014), (0.046, Wd / 2)):
        add(bm_rbox(L, y1 - y0, hgt, 0.012 if abs(y0) > 0.05 or abs(y1) > 0.05 else 0.003, 3, 'z'), red, loc=(0, (y0 + y1) / 2, zb + hgt / 2))
    for s in (-1, 1):
        add(bm_rbox(0.07, Wd, hgt, 0.02, 3, 'z'), red, loc=(s * (L / 2 - 0.035), 0, zb + hgt / 2))
    for y0, y1 in ((-Wd / 2 - 0.002, -0.046), (-0.014, 0.014), (0.046, Wd / 2 + 0.002)):
        add(bm_rbox(0.144, y1 - y0, 0.006, 0.002, 1, 'z'), chrome, loc=(0, (y0 + y1) / 2, zt + 0.002))
    for s_ in (-1, 1):
        add(bm_rbox(0.07, Wd + 0.004, 0.006, 0.02, 3, 'z'), chrome, loc=(s_ * (L / 2 - 0.035), 0, zt + 0.002))
    for y in (-0.03, 0.03):
        add(bm_box(0.14, 0.032, 0.002), dark, loc=(0, y, 0.106))
        for s in (-1, 1):
            add(bm_box(0.14, 0.001, hgt), mat('toaster_coil', '#6b3a22', 0.8, emit='#3a0a00', estr=0.3), loc=(0, y + s * 0.0155, zb + hgt / 2 - 0.006))
    add(bm_rbox(L + 0.006, Wd + 0.006, 0.012, 0.03, 4, 'z'), chrome, loc=(0, 0, 0.006))
    add(bm_box(0.004, 0.012, 0.1), dark, loc=(L / 2 + 0.001, 0, 0.13))
    add(bm_rbox(0.03, 0.036, 0.016, 0.006, 2, 'x'), blk, 'lever', loc=(L / 2 + 0.017, 0, 0.165))
    add(bm_cyl(0.016, 0.016, 0.012, 16, 'y'), chrome, loc=(0.09, -Wd / 2 - 0.006, 0.06))
    add(bm_box(0.003, 0.002, 0.012), blk, loc=(0.09, -Wd / 2 - 0.013, 0.066))
    for i in range(3):
        add(bm_cyl(0.005, 0.005, 0.006, 10, 'y'), blk, loc=(-0.08 + i * 0.022, -Wd / 2 - 0.003, 0.05))
    empty('slot_1', (0, -0.03, 0.108)); empty('slot_2', (0, 0.03, 0.108))
    ro = assemble('toaster')
    def pose(o):
        # show two slices popping
        pass
    finish('toaster', 'home', ro, ['lever', 'slot_1', 'slot_2'],
           notes="'lever' pivot at its UP position; push down = translate Godot Y -0.07. slot_1/slot_2 empties = where a bread slice origin goes (slice faces Godot Z, rotate 0). bread rests at slot z, pops +0.06",
           view=(-30, 25))

def kettle():
    steel = mat('kettle_steel', '#d0d4d9', rough=0.2, metal=1.0)
    blk = mat('kettle_black', '#1b1c1f', rough=0.5)
    group('body'); group('lid', (-0.045, 0, 0.215))
    prof = [(0.0, 0.012), (0.075, 0.012), (0.086, 0.03), (0.092, 0.1), (0.084, 0.17), (0.062, 0.205), (0.055, 0.212), (0.0, 0.212)]
    add(bm_lathe(prof, 24), steel, smooth=True, uv='cylz')
    add(bm_cyl(0.088, 0.088, 0.014, 24), blk, loc=(0, 0, 0.007))
    add(bm_lathe([(0.0, 0.0), (0.056, 0.0), (0.052, 0.008), (0.03, 0.016), (0.0, 0.018)], 20), steel, 'lid', loc=(0, 0, 0.212), smooth=True)
    add(bm_lathe([(0.0, 0.0), (0.012, 0.0), (0.014, 0.012), (0.009, 0.02), (0.0, 0.022)], 12), blk, 'lid', loc=(0, 0, 0.226), smooth=True)
    sp = [(0.08, 0, 0.09), (0.11, 0, 0.12), (0.135, 0, 0.165), (0.15, 0, 0.19)]
    add(bm_tube(sp, lambda i: 0.018 - i * 0.0035, 10), steel, smooth=True)
    hp = [(-0.06, 0, 0.19), (-0.11, 0, 0.2), (-0.14, 0, 0.17), (-0.14, 0, 0.08), (-0.115, 0, 0.05), (-0.085, 0, 0.045)]
    t = bm_tube(hp, 0.012, 8); bmesh.ops.scale(t, vec=(1, 1.4, 1), verts=t.verts)
    add(t, blk, smooth=True)
    add(bm_box(0.015, 0.01, 0.004), mat('kettle_led', '#ff6a3c', 0.3, emit='#ff3a1c', estr=1.0), loc=(-0.14, 0, 0.1))
    empty('spout', (0.152, 0, 0.192)); empty('grip', (-0.14, 0, 0.13))
    ro = assemble('kettle')
    finish('kettle', 'home', ro, ['lid', 'spout', 'grip'], grip=dict(grip_empty_godot=godot_vec((-0.14, 0, 0.13))),
           notes="'lid' hinge at back edge (rotate Godot Z). 'spout' empty for steam/pour particles", view=(-20, 18))

def stove():
    W, D, H = 0.6, 0.6, 0.9
    body = mat('stove_white', '#eceef0', rough=0.35)
    top = mat('stove_top', '#1b1c1f', rough=0.25, metal=0.4)
    steel = mat('stove_steel', '#b8bcc3', rough=0.3, metal=1.0)
    blk = mat('stove_black', '#141518', rough=0.6)
    glassd = mat('oven_glass', '#1d2329', rough=0.05, metal=0.2)
    group('body'); group('oven_door', (0, -D / 2 - 0.012, 0.1))
    add(bm_box(W, D, H - 0.02), body, loc=(0, 0, (H - 0.02) / 2))
    add(bm_rbox(W + 0.004, D + 0.004, 0.02, 0.01, 2, 'z'), top, loc=(0, 0, H - 0.01))
    add(bm_box(W, 0.04, 0.1), body, loc=(0, D / 2 - 0.02, H + 0.05))
    k = 0
    for bx, by, r in ((-0.15, -0.13, 0.05), (0.15, -0.13, 0.038), (-0.15, 0.13, 0.04), (0.15, 0.13, 0.055)):
        k += 1
        add(bm_lathe([(0.0, 0.0), (r, 0.0), (r, 0.008), (r * 0.7, 0.014), (0.0, 0.016)], 16), steel, loc=(bx, by, H), smooth=True)
        add(bm_cyl(r * 0.55, r * 0.55, 0.006, 14), blk, loc=(bx, by, H + 0.018))
        for a in (0, 90):
            add(bm_box(0.22, 0.012, 0.012), blk, loc=(bx, by, H + 0.028), rot=(0, 0, a + 45))
        empty(f'burner_{k}', (bx, by, H + 0.03))
    add(bm_box(W - 0.01, 0.02, 0.085), mat('stove_panel', '#2a2c30', 0.4), loc=(0, -D / 2 - 0.006, H - 0.065))
    for i in range(4):
        x = -0.21 + i * 0.1
        n = f'knob_{i + 1}'
        group(n, (x, -D / 2 - 0.016, H - 0.065))
        add(bm_lathe([(0.0, 0.0), (0.02, 0.0), (0.021, 0.012), (0.017, 0.02), (0.0, 0.021)], 16, 'z'), steel, n, loc=(x, -D / 2 - 0.016, H - 0.065), rot=(90, 0, 0), smooth=True)
        add(bm_box(0.004, 0.004, 0.016), blk, n, loc=(x, -D / 2 - 0.038, H - 0.058))
    add(bm_rbox(0.07, 0.004, 0.03, 0.004, 2, 'y'), mat('stove_clock', '#08130d', 0.2, emit='#5aff8a', estr=0.5), loc=(0.22, -D / 2 - 0.017, H - 0.065))
    # oven door (hinge bottom front)
    dz0, dz1 = 0.1, H - 0.13
    add(bm_rbox(W - 0.02, 0.024, dz1 - dz0, 0.008, 2, 'y'), body, 'oven_door', loc=(0, -D / 2 - 0.012, (dz0 + dz1) / 2))
    add(bm_box(W - 0.14, 0.004, (dz1 - dz0) * 0.55), glassd, 'oven_door', loc=(0, -D / 2 - 0.025, (dz0 + dz1) / 2 + 0.02))
    add(bm_tube([(-0.22, -D / 2 - 0.024, dz1 - 0.04), (-0.22, -D / 2 - 0.06, dz1 - 0.045), (0.22, -D / 2 - 0.06, dz1 - 0.045), (0.22, -D / 2 - 0.024, dz1 - 0.04)], 0.009, 8), steel, 'oven_door')
    add(bm_box(W - 0.06, D - 0.1, 0.006), steel, loc=(0, 0.0, 0.35))
    add(bm_box(W - 0.02, 0.02, 0.09), blk, loc=(0, -D / 2 + 0.005, 0.045))
    ro = assemble('stove')
    def pose(o):
        o['oven_door'].rotation_euler = (math.radians(70), 0, 0); bpy.context.view_layer.update()
    finish('stove', 'home', ro, ['oven_door', 'knob_1', 'knob_2', 'knob_3', 'knob_4', 'burner_1', 'burner_2', 'burner_3', 'burner_4'],
           notes="'Arman' gas cooker. oven_door hinge at bottom: open = Godot rotation_degrees.x +85. knobs rotate about their local Godot Z (Blender -Y) axis. burner_N empties = flame + pot position",
           view=(-30, 22), pose=pose)

def microwave():
    W, D, H = 0.5, 0.38, 0.3
    body = mat('mw_body', '#2b2d31', rough=0.4, metal=0.3)
    inner = mat('mw_inner', '#c9cdd2', rough=0.5)
    glassd = mat('mw_glass', '#101418', rough=0.05, metal=0.1, alpha=0.8)
    cw = 0.12  # control panel width (right)
    group('body'); group('door', (-W / 2, -D / 2 - 0.012, 0))
    cav = W - cw
    add(bm_box(W, D, 0.02), body, loc=(0, 0, 0.01)); add(bm_box(W, D, 0.02), body, loc=(0, 0, H - 0.01))
    add(bm_box(0.02, D, H), body, loc=(-W / 2 + 0.01, 0, H / 2)); add(bm_box(W, 0.02, H), body, loc=(0, D / 2 - 0.01, H / 2))
    add(bm_box(cw, D, H), body, loc=(W / 2 - cw / 2, 0, H / 2))
    add(bm_box(0.004, D - 0.02, H - 0.04), inner, loc=(-W / 2 + 0.022, 0, H / 2))
    add(bm_box(cav - 0.04, 0.004, H - 0.04), inner, loc=(-W / 2 + cav / 2, D / 2 - 0.022, H / 2))
    add(bm_box(0.004, D - 0.02, H - 0.04), inner, loc=(-W / 2 + cav - 0.002, 0, H / 2))
    add(bm_box(cav - 0.04, D - 0.02, 0.004), inner, loc=(-W / 2 + cav / 2, 0, 0.022))
    add(bm_lathe([(0.0, 0.0), (0.13, 0.0), (0.14, 0.012), (0.0, 0.006)], 24), mat('mw_plate', '#e6f2f5', 0.05, alpha=0.7), loc=(-W / 2 + cav / 2, 0.01, 0.03), smooth=True)
    # control panel face
    add(bm_box(cw - 0.01, 0.004, H - 0.03), mat('mw_panel', '#1a1b1e', 0.3), loc=(W / 2 - cw / 2, -D / 2 - 0.002, H / 2))
    def disp():
        a = blank(32, 64, hexc('#07140a')); text(a, "12", 4, 6, 3, hexc('#5aff8a')); a[14:17, 32:35, :3] = hexc('#5aff8a'); a[20:23, 32:35, :3] = hexc('#5aff8a')
        text(a, "00", 37, 6, 3, hexc('#5aff8a')); return a
    tex._c('tx_mw_display', disp)
    dm = bm_box(0.08, 0.002, 0.03); uv_project(dm, 'y')
    add(dm, mat('mw_display', '#07140a', 0.2, tex='tx_mw_display', emit='tex'), loc=(W / 2 - cw / 2, -D / 2 - 0.005, H - 0.05), uv='keep')
    for r in range(3):
        for c in range(3):
            add(bm_rbox(0.022, 0.004, 0.016, 0.004, 2, 'y'), mat('mw_btn', '#9aa0a6', 0.4), loc=(W / 2 - cw / 2 - 0.03 + c * 0.03, -D / 2 - 0.005, H - 0.1 - r * 0.026))
    add(bm_cyl(0.02, 0.02, 0.014, 18, 'y'), mat('mw_knob', '#c9cdd3', 0.3, metal=1.0), loc=(W / 2 - cw / 2, -D / 2 - 0.009, 0.07))
    # door (hinge left)
    add(bm_rbox(cav, 0.024, H, 0.006, 2, 'y'), body, 'door', loc=(-W / 2 + cav / 2, -D / 2 - 0.012, H / 2))
    add(bm_box(cav - 0.09, 0.004, H - 0.08), glassd, 'door', loc=(-W / 2 + cav / 2 - 0.02, -D / 2 - 0.025, H / 2))
    add(bm_rbox(0.02, 0.03, H - 0.06, 0.006, 2, 'z'), mat('mw_handle', '#c9cdd3', 0.3, metal=1.0), 'door', loc=(-W / 2 + cav - 0.025, -D / 2 - 0.035, H / 2))
    empty('plate_center', (-W / 2 + cav / 2, 0.01, 0.045))
    ro = assemble('microwave')
    def pose(o):
        o['door'].rotation_euler = (0, 0, math.radians(-95)); bpy.context.view_layer.update()
    finish('microwave', 'home', ro, ['door', 'plate_center'], notes="'door' hinge on left: open = Godot rotation_degrees.y -100. hollow cavity, plate_center empty for food", view=(-30, 18), pose=pose)

def sink():
    W, D, H = 0.8, 0.6, 0.85
    cab = mat('cab_white', '#eef0f1', rough=0.4)
    top = mat('counter_stone', '#8f8a84', rough=0.35, tex=tex.stipple('tx_stone', '#918b85', 0.3))
    steel = mat('sink_steel', '#c5c9ce', rough=0.25, metal=1.0)
    grip = mat('cab_handle', '#9aa0a6', rough=0.3, metal=1.0)
    group('body'); group('tap_handle', (0.0, 0.22, H + 0.09))
    add(bm_box(W, D - 0.02, H - 0.12), cab, loc=(0, 0.01, 0.08 + (H - 0.12) / 2))
    for s in (-1, 1):
        add(bm_rbox(W / 2 - 0.006, 0.018, H - 0.16, 0.004, 2, 'y'), cab, loc=(s * W / 4, -D / 2 + 0.009, 0.1 + (H - 0.16) / 2))
        add(bm_box(0.012, 0.02, 0.12), grip, loc=(s * 0.04, -D / 2 - 0.008, H - 0.2))
    add(bm_box(W - 0.02, D - 0.08, 0.08), mat('kick', '#3a3c40', 0.7), loc=(0, 0.03, 0.04))
    # countertop with hole + basin
    bx0, bx1, by0, by1 = -0.25, 0.25, -0.2, 0.15
    tz = H - 0.02
    add(bm_box(W, by0 + D / 2, 0.04), top, loc=(0, (-D / 2 + by0) / 2, tz), uv='z')
    add(bm_box(W, D / 2 - by1, 0.04), top, loc=(0, (by1 + D / 2) / 2, tz), uv='z')
    for s, x0, x1 in ((-1, -W / 2, bx0), (1, bx1, W / 2)):
        add(bm_box(x1 - x0, by1 - by0, 0.04), top, loc=((x0 + x1) / 2, (by0 + by1) / 2, tz), uv='z')
    bd = 0.18
    add(bm_box(bx1 - bx0, by1 - by0, 0.006), steel, loc=(0, (by0 + by1) / 2, H - bd))
    add(bm_box(bx1 - bx0, 0.006, bd), steel, loc=(0, by0, H - bd / 2)); add(bm_box(bx1 - bx0, 0.006, bd), steel, loc=(0, by1, H - bd / 2))
    add(bm_box(0.006, by1 - by0, bd), steel, loc=(bx0, (by0 + by1) / 2, H - bd / 2)); add(bm_box(0.006, by1 - by0, bd), steel, loc=(bx1, (by0 + by1) / 2, H - bd / 2))
    add(bm_cyl(0.03, 0.03, 0.004, 16), mat('drain', '#6b7076', 0.4, metal=1.0), loc=(0, -0.025, H - bd + 0.004))
    # tap
    add(bm_cyl(0.025, 0.022, 0.03, 16), steel, loc=(0, 0.22, H + 0.015))
    sp = [(0, 0.22, H + 0.02), (0, 0.22, H + 0.22), (0, 0.2, H + 0.27), (0, 0.15, H + 0.29), (0, 0.1, H + 0.27), (0, 0.08, H + 0.22)]
    add(bm_tube(sp, 0.012, 10), steel, smooth=True)
    add(bm_cyl(0.016, 0.016, 0.03, 12), steel, 'tap_handle', loc=(0, 0.22, H + 0.1))
    add(bm_tube([(0, 0.22, H + 0.11), (0, 0.27, H + 0.13), (0, 0.32, H + 0.135)], 0.007, 6), steel, 'tap_handle')
    empty('water_spout', (0, 0.08, H + 0.2))
    ro = assemble('sink')
    finish('sink', 'home', ro, ['tap_handle', 'water_spout'], notes="kitchen sink cabinet. 'tap_handle' lever pivot (rotate Godot Y to open, X for flow); 'water_spout' empty for water particles", view=(-30, 30))

def plate():
    group('body')
    add(bm_lathe([(0.0, 0.0), (0.06, 0.0), (0.065, 0.006), (0.085, 0.01), (0.13, 0.022), (0.132, 0.026), (0.128, 0.026), (0.08, 0.016), (0.0, 0.012)], 32),
        mat('plate_china', '#f4f2ee', rough=0.15), smooth=True)
    add(bm_torus(0.118, 0.0016, 32, 4), mat('plate_rim', '#2f6fa8', 0.2), loc=(0, 0, 0.0235), scale=(1, 1, 0.4))
    ro = assemble('plate')
    finish('plate', 'home', ro, [], notes="china plate d=26cm with blue rim. food sits at z 0.013", view=(-20, 35))

def glass_cup():
    group('body'); group('liquid')
    prof = [(0.0, 0.0), (0.032, 0.0), (0.038, 0.11), (0.0355, 0.11), (0.03, 0.006), (0.0, 0.006)]
    add(bm_lathe(prof, 20), mat('glass_clear', '#d8eef5', rough=0.03, alpha=0.35), smooth=True)
    add(bm_lathe([(0.0, 0.007), (0.0302, 0.007), (0.0345, 0.08), (0.0, 0.08)], 20), mat('water', '#9fd4f0', rough=0.05, alpha=0.5), 'liquid', smooth=True)
    ro = assemble('glass')
    finish('glass', 'home', ro, ['liquid'], notes="drinking glass. 'liquid' node: scale Godot Y to show fill level (origin at bottom)", view=(-20, 18))

def mug():
    group('body')
    m = mat('mug_ceramic', '#dc4a3e', rough=0.3)
    add(bm_lathe([(0.0, 0.0), (0.04, 0.0), (0.042, 0.004), (0.043, 0.095), (0.039, 0.095), (0.038, 0.012), (0.0, 0.012)], 24), m, smooth=True)
    add(bm_cyl(0.0385, 0.0385, 0.002, 20), mat('tea_dark', '#5a2a12', 0.1), loc=(0, 0, 0.08))
    add(bm_torus(0.026, 0.0065, 16, 8, arc=200, a0=-100), m, loc=(0.042, 0, 0.05), rot=(90, 0, 0), smooth=True)
    add(bm_lathe([(0.0436, 0.035), (0.0436, 0.06)], 24, capb=False, capt=False), mat('mug_band', '#fde9b5', 0.3), smooth=True)
    empty('grip', (0.07, 0, 0.05))
    ro = assemble('mug')
    finish('mug', 'home', ro, ['grip'], grip=dict(grip_empty_godot=godot_vec((0.07, 0, 0.05))), notes="ceramic mug with tea", view=(-20, 20))

def bed():
    wood = mat('bed_wood', '#8a5a32', rough=0.5, tex=tex.wood('tx_wood_oak', '#a87a4c', '#7a5230', freq=10, seed=21))
    sheet = mat('bed_sheet', '#f1efe9', rough=0.9, tex=tex.fabric('tx_fabric_white', '#f0eee8', seed=11))
    blanket = mat('bed_blanket', '#3f6d8a', rough=0.9, tex=tex.fabric('tx_fabric_blanket', '#3f6d8a', seed=12, stripe='#fde9b5'))
    pil = mat('bed_pillow', '#fbfaf7', rough=0.9, tex=tex.fabric('tx_fabric_white', '#f0eee8', seed=11))
    W, L = 1.6, 2.0
    group('body')
    add(bm_rbox(W + 0.08, L + 0.06, 0.22, 0.02, 2, 'z'), wood, loc=(0, 0, 0.24), uv='box')
    for sx in (-1, 1):
        for sy in (-1, 1):
            add(bm_box(0.07, 0.07, 0.13), wood, loc=(sx * (W / 2 - 0.0), sy * (L / 2 - 0.0), 0.065))
    add(bm_rbox(W + 0.12, 0.07, 1.0, 0.03, 3, 'y', bevel2=0.01), wood, loc=(0, L / 2 + 0.06, 0.5))
    add(bm_rbox(W - 0.02, 0.04, 0.5, 0.05, 4, 'y'), mat('bed_headpad', '#c9b89a', 0.9, tex=tex.fabric('tx_fabric_beige', '#c9b89a', seed=14)), loc=(0, L / 2 + 0.01, 0.7), smooth=True)
    add(bm_rbox(W, L, 0.22, 0.06, 4, 'z', bevel2=0.03), sheet, loc=(0, 0, 0.46), smooth=True)
    bl = bm_rbox(W + 0.06, 1.4, 0.05, 0.04, 3, 'z', bevel2=0.02)
    add(bl, blanket, loc=(0, -L / 2 + 0.68, 0.585), smooth=True, uv='z')
    for s in (-1, 1):
        add(bm_rbox(W + 0.07, 0.06, 0.25, 0.02, 2, 'y'), blanket, loc=(s * 0.0, -L / 2 - 0.0, 0.47), smooth=True) if s > 0 else None
    for s in (-1, 1):
        p = bm_rbox(0.62, 0.4, 0.15, 0.07, 4, 'z', bevel2=0.05)
        add(p, pil, loc=(s * 0.38, L / 2 - 0.28, 0.63), rot=(-12, 0, 0), smooth=True)
    empty('sleep_pos', (0.0, 0.1, 0.6))
    ro = assemble('bed')
    finish('bed', 'home', ro, ['sleep_pos'], notes="double bed 160x200, headboard at Godot -Z. 'sleep_pos' empty = character lying pivot", view=(-35, 30))

def sofa():
    fab = mat('sofa_fabric', '#b9643f', rough=0.95, tex=tex.fabric('tx_fabric_terracotta', '#b8633e', seed=15))
    fab2 = mat('sofa_cushion', '#c46c45', rough=0.95, tex=tex.fabric('tx_fabric_terracotta2', '#c56e47', seed=16))
    legm = mat('sofa_leg', '#3e2a1c', rough=0.5)
    W, D = 2.0, 0.9
    group('body')
    add(bm_rbox(W, D, 0.22, 0.04, 3, 'z', bevel2=0.02), fab, loc=(0, 0, 0.23), smooth=True)
    add(bm_rbox(W, 0.2, 0.5, 0.05, 3, 'z', bevel2=0.03), fab, loc=(0, D / 2 - 0.1, 0.55), smooth=True)
    for s in (-1, 1):
        add(bm_rbox(0.18, D, 0.38, 0.06, 4, 'y', bevel2=0.03), fab, loc=(s * (W / 2 - 0.09), 0, 0.45), smooth=True)
    cw = (W - 0.36) / 3
    for i in range(3):
        x = -W / 2 + 0.18 + cw / 2 + i * cw
        add(bm_rbox(cw - 0.01, D - 0.24, 0.13, 0.05, 4, 'z', bevel2=0.04), fab2, loc=(x, -0.08, 0.405), smooth=True)
        add(bm_rbox(cw - 0.02, 0.16, 0.42, 0.06, 4, 'z', bevel2=0.05), fab2, loc=(x, D / 2 - 0.27, 0.66), rot=(-10, 0, 0), smooth=True)
        empty(f'sit_{i + 1}', (x, -0.05, 0.47))
    for sx in (-1, 1):
        for sy in (-1, 1):
            add(bm_cyl(0.025, 0.018, 0.12, 8), legm, loc=(sx * (W / 2 - 0.08), sy * (D / 2 - 0.08), 0.06))
    ro = assemble('sofa')
    finish('sofa', 'home', ro, ['sit_1', 'sit_2', 'sit_3'], notes="3-seat sofa, back at Godot -Z. sit_N empties = hip position of a sitting character facing Godot +Z", view=(-30, 18))

def wardrobe():
    W, D, H = 1.0, 0.58, 2.0
    wood = mat('wardrobe_wood', '#c9a77c', rough=0.5, tex=tex.wood('tx_wood_light', '#cfae84', '#a8845a', freq=7, seed=31))
    inner = mat('wardrobe_inner', '#e9e2d6', rough=0.6)
    grip = mat('wardrobe_handle', '#2b2d31', rough=0.3, metal=1.0)
    t = 0.022
    group('body')
    shell_box(W, D, H, t, wood, inner=inner)
    add(bm_box(W - 2 * t, D - t - 0.02, t), wood, loc=(0, 0, H - 0.35))
    add(bm_box(W - 2 * t, D - t - 0.02, t), wood, loc=(0, 0, 0.3))
    add(bm_cyl(0.012, 0.012, W - 2 * t, 10, 'x'), mat('rail', '#c5c9ce', 0.25, metal=1.0), loc=(0, 0.0, H - 0.43))
    empty('hang_rail', (0, 0.0, H - 0.43))
    for name, hx, s in (('door_left', -W / 2, 1), ('door_right', W / 2, -1)):
        group(name, (hx, -D / 2 - 0.011, 0))
        add(bm_rbox(W / 2 - 0.004, 0.02, H - 0.01, 0.004, 2, 'y'), wood, name, loc=(hx + s * (W / 4 - 0.002 + 0.0), -D / 2 - 0.011, H / 2), uv='y')
        add(bm_box(W / 2 - 0.08, 0.004, H - 0.2), mat('wardrobe_panel', '#b8956a', 0.5, tex='tx_wood_light'), name, loc=(hx + s * W / 4, -D / 2 - 0.022, H / 2), uv='y')
        add(bm_rbox(0.016, 0.03, 0.3, 0.006, 2, 'z'), grip, name, loc=(hx + s * (W / 2 - 0.05), -D / 2 - 0.04, H * 0.5))
    ro = assemble('wardrobe')
    def pose(o):
        o['door_left'].rotation_euler = (0, 0, math.radians(-100)); o['door_right'].rotation_euler = (0, 0, math.radians(70)); bpy.context.view_layer.update()
    finish('wardrobe', 'home', ro, ['door_left', 'door_right', 'hang_rail'],
           notes="2-door wardrobe. door_left open = Godot rotation_degrees.y -100, door_right = +100. 'hang_rail' empty for clothes",
           view=(-25, 12), pose=pose)

def washer():
    W, D, H = 0.6, 0.58, 0.85
    body = mat('washer_white', '#f2f3f4', rough=0.35)
    blk = mat('washer_black', '#1b1c1f', rough=0.4)
    chrome = mat('washer_chrome', '#c5c9ce', rough=0.25, metal=1.0)
    glassd = mat('washer_glass', '#8fb4c9', rough=0.03, metal=0.1, alpha=0.55)
    drum = mat('washer_drum', '#9aa0a6', rough=0.35, metal=1.0, tex=tex.stipple('tx_drum', '#a2a8ae', 0.5, 32, 32, seed=40))
    cz = 0.4; r = 0.17
    group('body'); group('door', (-r - 0.02, -D / 2 - 0.02, cz)); group('drawer', (-0.18, -D / 2, H - 0.07)); group('knob', (0.12, -D / 2 - 0.012, H - 0.07))
    add(bm_rbox(W, D, H, 0.02, 3, 'z', bevel2=0.01), body, loc=(0, 0, H / 2))
    add(bm_lathe([(r + 0.02, 0.0), (r - 0.0, -0.02), (r - 0.01, -0.24), (0.0, -0.25)], 24, 'z'), drum, loc=(0, -D / 2 + 0.002, cz), rot=(90, 0, 0), smooth=True)
    add(bm_torus(r + 0.028, 0.012, 28, 6), mat('washer_seal', '#3a3c40', 0.8), loc=(0, -D / 2 - 0.004, cz), rot=(90, 0, 0), smooth=True)
    add(bm_box(W - 0.02, 0.004, 0.12), mat('washer_panel', '#e2e4e6', 0.4), loc=(0, -D / 2 - 0.002, H - 0.07))
    add(bm_rbox(0.15, 0.03, 0.08, 0.008, 2, 'y'), body, 'drawer', loc=(-0.18, -D / 2 - 0.004, H - 0.07))
    add(bm_box(0.06, 0.004, 0.01), blk, 'drawer', loc=(-0.18, -D / 2 - 0.02, H - 0.05))
    add(bm_lathe([(0.0, 0.0), (0.03, 0.0), (0.031, 0.015), (0.026, 0.024), (0.0, 0.025)], 20), chrome, 'knob', loc=(0.12, -D / 2 - 0.002, H - 0.07), rot=(90, 0, 0), smooth=True)
    add(bm_box(0.004, 0.004, 0.02), blk, 'knob', loc=(0.12, -D / 2 - 0.028, H - 0.06))
    add(bm_rbox(0.07, 0.004, 0.03, 0.004, 2, 'y'), mat('washer_lcd', '#0b1a22', 0.2, emit='#5ab0ff', estr=0.5), loc=(0.0, -D / 2 - 0.005, H - 0.07))
    # door
    add(bm_torus(r + 0.01, 0.026, 28, 8), chrome, 'door', loc=(0, -D / 2 - 0.03, cz), rot=(90, 0, 0), scale=(1, 1, 1), smooth=True)
    add(bm_lathe([(0.0, 0.0), (r - 0.005, 0.0), (r - 0.02, 0.035), (0.0, 0.045)], 24), glassd, 'door', loc=(0, -D / 2 - 0.03, cz), rot=(-90, 0, 0), smooth=True)
    add(bm_rbox(0.03, 0.03, 0.07, 0.008, 2, 'z'), blk, 'door', loc=(r + 0.03, -D / 2 - 0.045, cz))
    add(bm_box(W - 0.02, 0.004, 0.06), mat('washer_kick', '#d7d9db', 0.4), loc=(0, -D / 2 - 0.001, 0.04))
    empty('drum_center', (0, -0.1, cz))
    ro = assemble('washing_machine')
    def pose(o):
        o['door'].rotation_euler = (0, 0, math.radians(-110)); bpy.context.view_layer.update()
    finish('washing_machine', 'home', ro, ['door', 'drawer', 'knob', 'drum_center'],
           notes="front loader. 'door' hinge left: open = Godot rotation_degrees.y -110. 'drawer' slides Godot +Z 0.12. 'knob' rotates Godot Z",
           view=(-30, 15), pose=pose)

ITEMS = [fridge, toaster, bread_slice, toast_slice, kettle, stove, microwave, sink, plate, glass_cup, mug, bed, sofa, wardrobe, washer]
