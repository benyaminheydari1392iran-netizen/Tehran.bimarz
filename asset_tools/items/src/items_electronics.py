# Consoles & electronics (all brand names invented). Fronts / screens face Blender -Y.
from lib import *
import tex

def screen_game():
    def f():
        h, w = 128, 224; yy, xx = np.mgrid[0:h, 0:w]
        a = blank(h, w, hexc('#6fc3ff'))
        a = mixc(a, hexc('#bfe7ff'), (yy / h) * 0.6)
        for cx, cy in ((40, 25), (150, 18), (200, 35)):
            a = mixc(a, (1, 1, 1), (disk(h, w, cx, cy, 9) | disk(h, w, cx + 10, cy + 2, 7) | disk(h, w, cx - 9, cy + 3, 6)).astype(float))
        hill = yy > (88 + np.sin(xx / 20) * 10)
        a = mixc(a, hexc('#5bbd5a'), hill.astype(float))
        ground = yy > 104
        a = mixc(a, hexc('#c0743b'), ground.astype(float))
        a = mixc(a, hexc('#3f9a3f'), ((yy > 104) & (yy < 109)).astype(float))
        a = mixc(a, hexc('#8a4f26'), (ground & (((xx // 16) + (yy // 8)) % 2 == 0)).astype(float) * 0.4)
        for i in range(4):
            a = mixc(a, hexc('#c07a2c'), ((xx >= 90 + i * 14) & (xx < 102 + i * 14) & (yy >= 60) & (yy < 72)).astype(float))
            a = mixc(a, hexc('#ffd23e'), disk(h, w, 96 + i * 14, 50, 4).astype(float))
        a = mixc(a, hexc('#dc4a3e'), ((xx >= 44) & (xx < 56) & (yy >= 84) & (yy < 104)).astype(float))
        a = mixc(a, hexc('#fde9b5'), ((xx >= 46) & (xx < 54) & (yy >= 78) & (yy < 86)).astype(float))
        text(a, "120", 6, 4, 2, (1, 1, 1))
        return a
    return tex._c('tx_screen_game', f)

def console():
    white = mat('console_white', '#eceef0', rough=0.35)
    black = mat('console_black', '#141518', rough=0.25, metal=0.2)
    dark = mat('console_vent', '#0a0a0b', rough=0.8)
    light = mat('console_light', '#5ab0ff', rough=0.3, emit='#5ab0ff', estr=2.0)
    group('body'); group('light')
    add(bm_rbox(0.07, 0.25, 0.38, 0.01, 3, 'x'), black, loc=(0, 0, 0.205))
    shell = [(-0.125, 0.012), (0.112, 0.012), (0.126, 0.12), (0.128, 0.3), (0.118, 0.405), (-0.11, 0.398), (-0.132, 0.3), (-0.136, 0.12)]
    for s in (-1, 1):
        add(bm_profile(shell, 0.012, 0.005, seg=2), white, loc=(s * 0.041, 0, 0), uv='x')
    for i in range(10):
        add(bm_box(0.071, 0.004, 0.012), dark, loc=(0, -0.11 + i * 0.024, 0.398))
    add(bm_box(0.004, 0.003, 0.33), light, 'light', loc=(0.034, -0.1265, 0.21))
    add(bm_box(0.004, 0.003, 0.33), light, 'light', loc=(-0.034, -0.1265, 0.21))
    add(bm_box(0.05, 0.004, 0.003), dark, loc=(0, -0.127, 0.3))
    add(bm_rbox(0.012, 0.003, 0.006, 0.002, 2, 'y'), dark, loc=(0.012, -0.127, 0.06))
    add(bm_rbox(0.012, 0.003, 0.006, 0.002, 2, 'y'), dark, loc=(-0.012, -0.127, 0.06))
    add(bm_cyl(0.004, 0.004, 0.003, 10, 'y'), mat('console_btn', '#2b2d31', 0.4), loc=(0, -0.127, 0.34))
    add(bm_rbox(0.11, 0.16, 0.012, 0.03, 6, 'z'), black, loc=(0, 0, 0.006))
    empty('grip', (0, 0, 0.2))
    ro = assemble('console_home')
    finish('console_home', 'electronics', ro, ['light'], notes="'Nova Station 5' home console (invented). 'light' = emissive status strips (material console_light; toggle emission)", view=(-35, 14))

def controller():
    body = mat('pad_white', '#e9eaec', rough=0.45)
    dark = mat('pad_black', '#1d1e22', rough=0.5)
    btn = {c: mat(f'pad_btn_{c}', c, rough=0.3) for c in ('#3ccf6e', '#ff5a4e', '#2f8bff', '#ffb02e')}
    light = mat('pad_light', '#5ab0ff', rough=0.3, emit='#5ab0ff', estr=1.5)
    outline = [(-0.068, 0.042), (-0.035, 0.05), (0.035, 0.05), (0.068, 0.042), (0.08, 0.005), (0.077, -0.035), (0.066, -0.066),
               (0.05, -0.07), (0.036, -0.052), (0.026, -0.022), (-0.026, -0.022), (-0.036, -0.052), (-0.05, -0.07), (-0.066, -0.066),
               (-0.077, -0.035), (-0.08, 0.005)]
    group('body')
    add(bm_profile(outline, 0.026, 0.009, plane='xy', seg=2), body, uv='z', smooth=False)
    add(bm_rbox(0.064, 0.04, 0.004, 0.012, 4, 'z'), dark, loc=(0, 0.018, 0.0265))
    for name, x in (('stick_l', -0.024), ('stick_r', 0.024)):
        group(name, (x, -0.012, 0.027))
        add(bm_cyl(0.007, 0.006, 0.01, 12), dark, name, loc=(x, -0.012, 0.032))
        add(bm_lathe([(0.0, 0.0), (0.011, 0.0), (0.0115, 0.003), (0.009, 0.0045), (0.0, 0.004)], 14), dark, name, loc=(x, -0.012, 0.036), smooth=True)
    cx, cy = -0.052, 0.012
    add(bm_box(0.022, 0.007, 0.004), dark, loc=(cx, cy, 0.028)); add(bm_box(0.007, 0.022, 0.004), dark, loc=(cx, cy, 0.028))
    for (dx, dy), c in zip(((0, 0.01), (0.01, 0), (0, -0.01), (-0.01, 0)), btn.values()):
        add(bm_cyl(0.0042, 0.0042, 0.005, 10), c, loc=(0.052 + dx, 0.012 + dy, 0.028))
    add(bm_rbox(0.05, 0.026, 0.003, 0.004, 3, 'z'), mat('pad_touch', '#26282d', 0.25), loc=(0, 0.026, 0.0285))
    add(bm_box(0.04, 0.002, 0.004), light, loc=(0, 0.0505, 0.018))
    for name, x in (('trigger_l', -0.052), ('trigger_r', 0.052)):
        group(name, (x, 0.048, 0.016))
        add(bm_rbox(0.03, 0.012, 0.012, 0.004, 2, 'x'), dark, name, loc=(x, 0.05, 0.01), rot=(20, 0, 0))
        add(bm_rbox(0.03, 0.01, 0.006, 0.002, 2, 'x'), dark, loc=(x, 0.047, 0.024))
    add(bm_cyl(0.004, 0.004, 0.003, 10), mat('pad_home', '#2b2d31', 0.3), loc=(0, 0.004, 0.0275))
    empty('grip_l', (-0.06, -0.05, 0.012)); empty('grip_r', (0.06, -0.05, 0.012))
    ro = assemble('console_controller')
    finish('console_controller', 'electronics', ro, ['stick_l', 'stick_r', 'trigger_l', 'trigger_r', 'grip_l', 'grip_r'],
           grip=dict(grip_l_godot=godot_vec((-0.06, -0.05, 0.012)), grip_r_godot=godot_vec((0.06, -0.05, 0.012))),
           notes="'Nova Pad' controller. sticks pivot at base (tilt X/Z), triggers pivot at hinge (rotate X)", view=(-20, 50))

def handheld():
    body = mat('hh_body', '#2a2b2f', rough=0.5)
    jl = mat('hh_joy_left', '#e84a3c', rough=0.45); jr = mat('hh_joy_right', '#2f8bff', rough=0.45)
    dark = mat('hh_dark', '#141518', rough=0.5)
    glass = mat('glass_black', '#060708', rough=0.08)
    screen_game()
    sm = mat('screen', '#ffffff', rough=0.2, tex='tx_screen_game', emit='tex')
    W, T, H = 0.172, 0.014, 0.102
    group('body'); group('screen', (0, -T / 2 - 0.0008, 0))
    add(bm_rbox(W, T, H, 0.004, 2, 'y', bevel2=0.0015), body)
    add(bm_box(W - 0.004, 0.0004, H - 0.004), glass, loc=(0, -T / 2 - 0.0002, 0), uv='y')
    add(bm_rrect_plane(0.152, 0.086, 0.002, 2, 'xz'), sm, 'screen', loc=(0, -T / 2 - 0.0008, 0), uv='y')
    for name, s, m_ in (('joy_left', -1, jl), ('joy_right', 1, jr)):
        cx = s * (W / 2 + 0.018)
        group(name, (cx, 0, 0))
        r = 0.016
        if s > 0:
            pts = [(-0.018, 0.051), (-0.018, -0.051)] + [(0.018 - r + r * math.cos(math.radians(a)), -0.051 + r + r * math.sin(math.radians(a))) for a in range(270, 361, 15)] + \
                  [(0.018 - r + r * math.cos(math.radians(a)), 0.051 - r + r * math.sin(math.radians(a))) for a in range(0, 91, 15)]
        else:
            pts = [(0.018, 0.051)] + [(-0.018 + r - r * math.cos(math.radians(a)), 0.051 - r + r * math.sin(math.radians(a))) for a in range(90, -1, -15)] + \
                  [(-0.018 + r - r * math.cos(math.radians(a)), -0.051 + r - r * math.sin(math.radians(a))) for a in range(0, 91, 15)] + [(0.018, -0.051)]
        add(bm_profile(pts, T, 0.0025, plane='xz'), m_, name, loc=(cx, 0, 0))
        sz = 0.018 if s < 0 else -0.022
        add(bm_cyl(0.0065, 0.0065, 0.006, 12, 'y'), dark, name, loc=(cx, -T / 2 - 0.003, sz))
        add(bm_cyl(0.0085, 0.0085, 0.002, 12, 'y'), dark, name, loc=(cx, -T / 2 - 0.006, sz))
        bz = -0.022 if s < 0 else 0.018
        for dx, dz in ((0, 0.009), (0.009, 0), (0, -0.009), (-0.009, 0)):
            add(bm_cyl(0.0036, 0.0036, 0.003, 8, 'y'), dark, name, loc=(cx + dx, -T / 2 - 0.0015, bz + dz))
        add(bm_rbox(0.03, 0.01, 0.006, 0.003, 2, 'y'), dark, name, loc=(cx + s * 0.002, 0.001, H / 2 + 0.003))
    empty('grip_l', (-(W / 2 + 0.018), 0, -0.02)); empty('grip_r', ((W / 2 + 0.018), 0, -0.02))
    ro = assemble('console_handheld')
    finish('console_handheld', 'electronics', ro, ['screen', 'joy_left', 'joy_right', 'grip_l', 'grip_r'],
           grip=dict(grip_l_godot=godot_vec((-(W / 2 + 0.018), 0, -0.02)), grip_r_godot=godot_vec(((W / 2 + 0.018), 0, -0.02))),
           notes="'Jahesh' hybrid handheld (invented). joy_left/joy_right detach (translate along X); 'screen' material screen", view=(-18, 10))

def tv():
    frame = mat('tv_frame', '#1a1b1e', rough=0.4, metal=0.3)
    glass = mat('glass_black', '#060708', rough=0.08)
    tex.screen_wide()
    sm = mat('screen', '#ffffff', rough=0.15, tex='tx_screen_tv', emit='tex')
    W, H, T = 1.23, 0.71, 0.028
    z0 = 0.075 + H / 2
    group('body'); group('screen', (0, -T / 2 - 0.0012, z0))
    add(bm_rbox(W, T, H, 0.004, 2, 'y', bevel2=0.003), frame, loc=(0, 0, z0))
    add(bm_box(W - 0.006, 0.001, H - 0.006), glass, loc=(0, -T / 2 - 0.0002, z0), uv='y')
    add(bm_rrect_plane(W - 0.022, H - 0.022, 0.002, 1, 'xz'), sm, 'screen', loc=(0, -T / 2 - 0.0012, z0), uv='y')
    add(bm_rbox(0.8, 0.04, 0.4, 0.02, 3, 'y'), frame, loc=(0, T / 2 + 0.02, z0 - 0.06))
    add(bm_rbox(0.06, 0.004, 0.012, 0.004, 2, 'y'), mat('tv_logo', '#9aa0a6', 0.3, metal=1.0), loc=(0, -T / 2 - 0.001, 0.075 + 0.012))
    for s in (-1, 1):
        leg = [(-0.06, 0.0), (0.12, 0.0), (0.125, 0.008), (0.012, 0.012), (0.012, 0.11), (0.0, 0.11)]
        add(bm_profile(leg, 0.018, 0.003), frame, loc=(s * 0.5, 0, 0))
    ro = assemble('tv')
    finish('tv', 'electronics', ro, ['screen'], notes="55in 'Aria Vision' TV (invented). 'screen' UV 0..1 16:9, material screen (emissive). base at z=0", view=(-28, 10))

def speaker():
    wood = mat('spk_wood', '#6e4426', rough=0.5, tex=tex.wood('tx_wood_walnut', '#6b4224', '#3e2412', freq=9, seed=12))
    baffle = mat('spk_baffle', '#18191c', rough=0.7)
    cone = mat('spk_cone', '#2a2b2f', rough=0.8)
    metal = mat('spk_ring', '#a9afb6', rough=0.3, metal=1.0)
    group('body'); group('woofer_cone', (0, -0.112, 0.11))
    add(bm_rbox(0.18, 0.22, 0.3, 0.012, 3, 'y', bevel2=0.004), wood, loc=(0, 0, 0.15))
    add(bm_rbox(0.17, 0.004, 0.29, 0.01, 3, 'y'), baffle, loc=(0, -0.111, 0.15))
    add(bm_torus(0.058, 0.007, 20, 6), mat('spk_surround', '#111214', 0.85), loc=(0, -0.114, 0.11), rot=(90, 0, 0), smooth=True)
    add(bm_torus(0.068, 0.004, 20, 6), metal, loc=(0, -0.114, 0.11), rot=(90, 0, 0))
    add(bm_lathe([(0.052, 0.0), (0.03, -0.018), (0.012, -0.02), (0.0, -0.016)], 20, 'z'), cone, 'woofer_cone', loc=(0, -0.112, 0.11), rot=(90, 0, 0), smooth=True)
    add(bm_sphere(0.013, 12, 6), mat('spk_dome', '#3a3c41', 0.3, metal=0.5), loc=(0, -0.114, 0.24), smooth=True)
    add(bm_torus(0.02, 0.004, 16, 6), metal, loc=(0, -0.114, 0.24), rot=(90, 0, 0))
    add(bm_cyl(0.008, 0.008, 0.006, 10, 'y'), baffle, loc=(0.05, -0.113, 0.03))
    ro = assemble('speaker')
    finish('speaker', 'electronics', ro, ['woofer_cone'], notes="bookshelf speaker 'Tanin' (invented). pulse 'woofer_cone' scale/translate on beat", view=(-30, 14))

def headphones():
    shell = mat('hp_shell', '#2b2e35', rough=0.35, metal=0.2)
    pad = mat('hp_pad', '#141518', rough=0.9, tex=tex.leather('tx_leather_black', '#232428'))
    accent = mat('hp_accent', '#dc4a3e', rough=0.35)
    metal = mat('hp_metal', '#b8bcc3', rough=0.3, metal=1.0)
    group('body')
    R = 0.088
    path = [(R * math.cos(math.radians(a)), 0, 0.06 + R * math.sin(math.radians(a))) for a in range(0, 181, 10)]
    add(bm_tube(path, 0.0085, 8), shell, smooth=True)
    pth2 = [(0.92 * R * math.cos(math.radians(a)), 0, 0.06 + 0.92 * R * math.sin(math.radians(a))) for a in range(35, 146, 10)]
    add(bm_tube(pth2, 0.009, 8), pad, smooth=True)
    for s in (-1, 1):
        cx = s * 0.088
        add(bm_tube([(cx, -0.03, 0.06), (cx, -0.03, 0.03), (cx, -0.026, 0.01)], 0.003, 6), metal)
        add(bm_tube([(cx, 0.03, 0.06), (cx, 0.03, 0.03), (cx, 0.026, 0.01)], 0.003, 6), metal)
        add(bm_tube([(cx, -0.03, 0.06), (cx, 0.0, 0.07), (cx, 0.03, 0.06)], 0.003, 6), metal)
        cup = bm_lathe([(0.0, 0.0), (0.03, 0.0), (0.038, 0.006), (0.04, 0.018), (0.034, 0.026), (0.0, 0.028)], 18, 'x',
                       rfun=lambda r, h, t: r * (1.0 + 0.18 * math.sin(t) ** 2))
        if s < 0:
            bmesh.ops.scale(cup, vec=(-1, 1, 1), verts=cup.verts); bmesh.ops.recalc_face_normals(cup, faces=cup.faces)
        add(cup, shell, loc=(cx + (0.004 if s > 0 else -0.004), 0, -0.01), smooth=True)
        add(bm_torus(0.03, 0.009, 18, 8), pad, loc=(cx - s * 0.002, 0, -0.01), rot=(0, 90, 0), scale=(1, 1, 1.18), smooth=True)
        add(bm_torus(0.034, 0.002, 18, 4), accent, loc=(cx + s * 0.03, 0, -0.01), rot=(0, 90, 0), scale=(1, 1, 1.18))
    ro = assemble('headphones')
    finish('headphones', 'electronics', ro, [], notes="over-ear headphones 'Avaz' (invented). attach at head: origin centre between cups", view=(-30, 16))

ITEMS = [console, controller, handheld, tv, speaker, headphones]
