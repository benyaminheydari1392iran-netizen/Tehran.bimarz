# Stylised game weapons. Blender axes: +Y = barrel forward (Godot -Z), +Z up, X = thickness.
from lib import *
import tex

GV = (80, 10)  # side view

def M():
    return dict(
        gun=mat('gunmetal', '#2e3136', rough=0.38, metal=0.85),
        blk=mat('polymer_black', '#1d1e21', rough=0.65, tex=tex.stipple('tx_stip_black', '#26272b', 0.25)),
        steel=mat('steel', '#a9afb6', rough=0.25, metal=1.0),
        dark=mat('bore_black', '#0b0b0c', rough=0.9),
        wood=mat('wood_gun', '#8a5a32', rough=0.55, tex=tex.wood('tx_wood_gun', '#8f5a2e', '#5a3417')),
        brass=mat('brass', '#c9a24a', rough=0.3, metal=1.0),
        tan=mat('polymer_tan', '#a38f6a', rough=0.7, tex=tex.stipple('tx_stip_tan', '#a8946c', 0.2)),
        orange=mat('bakelite', '#7a3b1c', rough=0.45),
        glass=mat('lens', '#2a6fb0', rough=0.05, metal=0.2, emit='#0b2a44', estr=0.6),
        rub=mat('rubber_grip', '#1e1f22', rough=0.85, tex=tex.rubber_rings('tx_rubber_rings')),
    )

def trig_guard(pts, r=0.003):
    return bm_tube(pts, r, rseg=6)

def gun_finish(fname, objs, anim, grip, muzzle, notes='', view=GV):
    empty('muzzle', muzzle); empty('grip', grip)
    ro = assemble(fname)
    finish(fname, 'weapons', ro, anim + ['muzzle', 'grip'], grip=dict(
        grip_empty_godot=godot_vec(grip), muzzle_empty_godot=godot_vec(muzzle),
        attach="parent item to hand bone and offset by -grip_empty (item local); barrel points Godot -Z"),
        notes=notes, view=view)

def pistol():
    m = M()
    group('body'); group('slide', (0, 0.075, 0.088)); group('mag', (0, -0.012, 0.0))
    add(bm_rbox(0.026, 0.19, 0.032, 0.005, 3, 'y'), m['gun'], 'slide', loc=(0, 0.075, 0.088))
    for i in range(6):
        add(bm_box(0.0275, 0.0025, 0.022), m['dark'], 'slide', loc=(0, -0.012 + i * 0.006, 0.09))
    add(bm_box(0.008, 0.012, 0.006), m['dark'], 'slide', loc=(0, -0.012, 0.106))
    add(bm_box(0.004, 0.006, 0.006), m['dark'], 'slide', loc=(0, 0.163, 0.106))
    add(bm_box(0.012, 0.03, 0.012), m['steel'], 'slide', loc=(0, 0.08, 0.098), name='port')
    add(bm_cyl(0.0068, 0.0068, 0.006, 12, 'y'), m['steel'], 'slide', loc=(0, 0.169, 0.088))
    add(bm_cyl(0.0042, 0.0042, 0.0062, 10, 'y'), m['dark'], 'slide', loc=(0, 0.1695, 0.088))
    frame = [(0.165, 0.072), (-0.025, 0.072), (-0.034, 0.064), (-0.022, 0.05), (-0.04, -0.03), (-0.036, -0.037),
             (-0.006, -0.036), (-0.002, -0.03), (0.018, 0.044), (0.03, 0.053), (0.06, 0.056), (0.165, 0.06)]
    add(bm_profile(frame, 0.024, 0.0025), m['blk'], uv='x')
    panel = [(-0.019, 0.04), (-0.033, -0.026), (-0.009, -0.027), (0.011, 0.036)]
    add(bm_profile(panel, 0.0268, 0.001), m['rub'], uv='x')
    add(trig_guard([(0, 0.052, 0.056), (0, 0.054, 0.038), (0, 0.046, 0.03), (0, 0.022, 0.03), (0, 0.016, 0.04)], 0.0032), m['blk'])
    add(bm_profile([(0.026, 0.055), (0.031, 0.054), (0.03, 0.042), (0.022, 0.035), (0.024, 0.043)], 0.006, 0.0008), m['steel'])
    # magazine (inside grip, base plate protrudes)
    add(bm_box(0.018, 0.028, 0.078), m['gun'], 'mag', loc=(0, -0.012, 0.0), rot=(-17, 0, 0))
    add(bm_rbox(0.025, 0.036, 0.008, 0.003, 2, 'z'), m['blk'], 'mag', loc=(0, -0.023, -0.039), rot=(-6, 0, 0))
    gun_finish('weapon_pistol', None, ['slide', 'mag'], (0, -0.016, 0.012), (0, 0.175, 0.088))

def revolver():
    m = M()
    group('body'); group('mag', (0, 0.03, 0.084)); group('hammer', (0, -0.012, 0.1))
    add(bm_cyl(0.0095, 0.0095, 0.19, 14, 'y'), m['steel'], loc=(0, 0.155, 0.086))
    add(bm_cyl(0.0055, 0.0055, 0.002, 10, 'y'), m['dark'], loc=(0, 0.25, 0.086))
    add(bm_rbox(0.008, 0.19, 0.008, 0.003, 2, 'y'), m['steel'], loc=(0, 0.155, 0.095))
    add(bm_rbox(0.014, 0.1, 0.014, 0.005, 3, 'y'), m['gun'], loc=(0, 0.11, 0.075))
    add(bm_profile([(0.236, 0.099), (0.244, 0.099), (0.246, 0.108), (0.236, 0.108)], 0.004, 0.0005), m['steel'])
    frame = [(0.066, 0.098), (0.066, 0.063), (0.03, 0.054), (0.008, 0.05), (-0.032, 0.058), (-0.036, 0.075),
             (-0.026, 0.1), (-0.01, 0.112), (-0.004, 0.112), (-0.002, 0.06), (0.06, 0.062), (0.06, 0.098)]
    add(bm_profile(frame, 0.02, 0.002), m['gun'], uv='x')
    add(bm_box(0.016, 0.07, 0.008), m['gun'], loc=(0, 0.03, 0.112))
    grip = [(0.002, 0.056), (-0.004, 0.03), (-0.008, 0.0), (-0.012, -0.028), (-0.028, -0.046), (-0.054, -0.044),
            (-0.06, -0.026), (-0.05, 0.016), (-0.04, 0.048), (-0.034, 0.064)]
    add(bm_profile(grip, 0.03, 0.005, seg=2), m['wood'], uv='x')
    add(bm_cyl(0.0045, 0.0045, 0.032, 8, 'x'), m['brass'], loc=(0, -0.03, 0.0))
    # cylinder (mag)
    cyl = bm_lathe([(0.016, -0.025), (0.0225, -0.022), (0.0225, 0.022), (0.018, 0.025)], 18, 'y')
    add(cyl, m['steel'], 'mag', loc=(0, 0.03, 0.084), smooth=True)
    for i in range(6):
        a = math.radians(30 + 60 * i)
        x, z = 0.0132 * math.cos(a), 0.084 + 0.0132 * math.sin(a)
        add(bm_cyl(0.0046, 0.0046, 0.004, 8, 'y'), m['dark'], 'mag', loc=(x, 0.054, z))
        fx, fz = 0.0222 * math.cos(a + math.pi / 6), 0.084 + 0.0222 * math.sin(a + math.pi / 6)
        add(bm_box(0.004, 0.03, 0.004), m['gun'], 'mag', loc=(fx, 0.03, fz), rot=(0, -math.degrees(a + math.pi / 6), 0))
    add(bm_profile([(-0.006, 0.1), (-0.024, 0.124), (-0.032, 0.121), (-0.018, 0.098)], 0.007, 0.0012), m['gun'], 'hammer')
    add(trig_guard([(0, 0.03, 0.054), (0, 0.032, 0.036), (0, 0.022, 0.028), (0, 0.004, 0.03), (0, -0.002, 0.045)], 0.003), m['gun'])
    add(bm_profile([(0.012, 0.052), (0.017, 0.051), (0.015, 0.038), (0.008, 0.033), (0.01, 0.042)], 0.005, 0.0008), m['steel'])
    gun_finish('weapon_revolver', None, ['mag', 'hammer'], (0, -0.03, 0.01), (0, 0.252, 0.086),
               notes="'mag' = 6-round cylinder, pivot on its axis (spin on local Y / swing out)")

def shotgun():
    m = M()
    group('body'); group('pump', (0, 0.45, 0.066)); group('mag', (0, 0.52, 0.066))
    add(bm_cyl(0.0115, 0.0115, 0.78, 16, 'y'), m['gun'], loc=(0, 0.56, 0.092), smooth=True)
    add(bm_cyl(0.008, 0.008, 0.003, 12, 'y'), m['dark'], loc=(0, 0.95, 0.092))
    add(bm_rbox(0.006, 0.6, 0.006, 0.002, 2, 'y'), m['gun'], loc=(0, 0.62, 0.106))
    add(bm_sphere(0.003, 8, 6), m['brass'], loc=(0, 0.94, 0.11))
    add(bm_cyl(0.0105, 0.0105, 0.66, 14, 'y'), m['gun'], 'mag', loc=(0, 0.52, 0.066), smooth=True)
    add(bm_cyl(0.012, 0.012, 0.02, 14, 'y'), m['steel'], 'mag', loc=(0, 0.86, 0.066))
    fe = bm_rbox(0.046, 0.21, 0.04, 0.018, 4, 'y')
    add(fe, m['wood'], 'pump', loc=(0, 0.45, 0.066), uv='x')
    for i in range(7):
        add(bm_rbox(0.0475, 0.006, 0.03, 0.012, 3, 'y'), m['dark'], 'pump', loc=(0, 0.37 + i * 0.026, 0.066))
    add(bm_rbox(0.042, 0.21, 0.066, 0.008, 3, 'y'), m['gun'], loc=(0, 0.1, 0.082))
    add(bm_box(0.0425, 0.07, 0.018), m['dark'], loc=(0.001, 0.12, 0.09))
    stock = [(0.0, 0.106), (-0.05, 0.096), (-0.36, 0.088), (-0.36, -0.045), (-0.32, -0.048), (-0.13, 0.02),
             (-0.07, 0.024), (-0.03, 0.04), (0.0, 0.05)]
    add(bm_profile(stock, 0.038, 0.007, seg=2), m['wood'], uv='x')
    add(bm_profile([(-0.36, 0.09), (-0.376, 0.092), (-0.376, -0.048), (-0.36, -0.046)], 0.04, 0.004), m['rub'])
    add(trig_guard([(0, 0.085, 0.049), (0, 0.087, 0.028), (0, 0.07, 0.02), (0, 0.035, 0.022), (0, 0.03, 0.044)], 0.0038), m['gun'])
    add(bm_profile([(0.06, 0.048), (0.066, 0.047), (0.064, 0.032), (0.056, 0.027), (0.058, 0.036)], 0.006), m['steel'])
    gun_finish('weapon_shotgun', None, ['pump', 'mag'], (0, -0.06, 0.04), (0, 0.952, 0.092),
               notes="pump-action: animate 'pump' along local Z(godot)/Y(blender) -0.08m; 'mag' = under-barrel tube; support hand on 'pump'")

def rifle_ak():
    m = M()
    group('body'); group('mag', (0, 0.125, 0.07)); group('bolt', (0.021, 0.2, 0.104))
    add(bm_rbox(0.034, 0.29, 0.052, 0.006, 3, 'y'), m['gun'], loc=(0, 0.115, 0.096))
    add(bm_rbox(0.032, 0.25, 0.016, 0.012, 4, 'y'), m['gun'], loc=(0, 0.09, 0.124))
    add(bm_cyl(0.0085, 0.0085, 0.42, 12, 'y'), m['gun'], loc=(0, 0.47, 0.1), smooth=True)
    add(bm_cyl(0.012, 0.012, 0.06, 12, 'y'), m['gun'], loc=(0, 0.69, 0.1))
    add(bm_cyl(0.0065, 0.0065, 0.062, 10, 'y'), m['dark'], loc=(0, 0.692, 0.1))
    add(bm_profile([(0.6, 0.09), (0.63, 0.09), (0.63, 0.14), (0.622, 0.14), (0.612, 0.106)], 0.016, 0.002), m['gun'])
    add(bm_box(0.026, 0.03, 0.035), m['gun'], loc=(0, 0.49, 0.112))
    add(bm_cyl(0.011, 0.011, 0.17, 12, 'y'), m['gun'], loc=(0, 0.4, 0.124), smooth=True)
    add(bm_rbox(0.036, 0.16, 0.026, 0.012, 4, 'y'), m['wood'], loc=(0, 0.355, 0.125), uv='x')
    add(bm_rbox(0.046, 0.2, 0.042, 0.014, 4, 'y'), m['wood'], loc=(0, 0.36, 0.09), uv='x')
    add(bm_box(0.03, 0.03, 0.022), m['gun'], loc=(0, 0.27, 0.123))
    add(bm_profile([(0.255, 0.134), (0.29, 0.13), (0.29, 0.136), (0.255, 0.14)], 0.02, 0.001), m['gun'])
    pg = [(0.052, 0.072), (0.016, 0.072), (-0.012, -0.028), (0.002, -0.036), (0.022, -0.032), (0.044, 0.024)]
    add(bm_profile(pg, 0.03, 0.005, seg=2), m['orange'], uv='x')
    add(trig_guard([(0, 0.105, 0.07), (0, 0.105, 0.05), (0, 0.09, 0.044), (0, 0.06, 0.046), (0, 0.054, 0.068)], 0.0035), m['gun'])
    add(bm_profile([(0.075, 0.07), (0.082, 0.069), (0.08, 0.054), (0.071, 0.049), (0.073, 0.058)], 0.006), m['steel'])
    stock = [(-0.028, 0.12), (-0.028, 0.078), (-0.08, 0.06), (-0.34, 0.002), (-0.34, 0.08), (-0.26, 0.094), (-0.08, 0.114)]
    add(bm_profile(stock, 0.036, 0.007, seg=2), m['wood'], uv='x')
    add(bm_profile([(-0.34, 0.082), (-0.352, 0.082), (-0.352, 0.0), (-0.34, 0.002)], 0.038, 0.003), m['gun'])
    add(bm_box(0.003, 0.09, 0.012), m['gun'], loc=(0.018, 0.08, 0.1))
    # charging handle
    add(bm_cyl(0.004, 0.004, 0.022, 8, 'x'), m['steel'], 'bolt', loc=(0.024, 0.2, 0.104))
    add(bm_sphere(0.0055, 8, 6), m['steel'], 'bolt', loc=(0.035, 0.2, 0.104))
    # curved magazine
    pts_f, pts_r = [], []
    for i in range(9):
        t = i / 8
        cy, cz = 0.128 + 0.085 * t ** 1.5, 0.074 - 0.2 * t
        hw = 0.024 - 0.002 * t
        pts_f.append((cy + hw, cz)); pts_r.append((cy - hw, cz))
    poly = pts_f + list(reversed(pts_r))
    add(bm_profile(poly, 0.024, 0.003), m['orange'], 'mag', uv='x')
    for i in range(3):
        t = 0.3 + i * 0.22
        cy, cz = 0.128 + 0.085 * t ** 1.5, 0.074 - 0.2 * t
        add(bm_box(0.0255, 0.03, 0.004), m['orange'], 'mag', loc=(0, cy, cz), rot=(-25 * t, 0, 0))
    gun_finish('weapon_rifle_ak', None, ['mag', 'bolt'], (0, 0.012, 0.02), (0, 0.722, 0.1),
               notes="AK-style invented rifle 'Sahand-47'. support hand near (godot) [0,0.09,-0.36]")

def smg():
    m = M()
    group('body'); group('mag', (0, 0.1, 0.06))
    add(bm_rbox(0.038, 0.26, 0.052, 0.016, 4, 'y'), m['gun'], loc=(0, 0.07, 0.09))
    add(bm_box(0.039, 0.05, 0.014), m['dark'], loc=(0.001, 0.1, 0.1))
    add(bm_cyl(0.0145, 0.0145, 0.08, 14, 'y'), m['blk'], loc=(0, 0.24, 0.09))
    for i in range(4):
        for s in (-1, 1):
            add(bm_cyl(0.0035, 0.0035, 0.004, 6, 'x'), m['dark'], loc=(s * 0.0135, 0.215 + i * 0.016, 0.09))
    add(bm_cyl(0.008, 0.008, 0.03, 10, 'y'), m['gun'], loc=(0, 0.29, 0.09))
    add(bm_cyl(0.0045, 0.0045, 0.031, 8, 'y'), m['dark'], loc=(0, 0.2905, 0.09))
    add(bm_profile([(0.255, 0.105), (0.27, 0.105), (0.268, 0.13), (0.258, 0.13)], 0.005, 0.001), m['gun'])
    add(bm_torus(0.007, 0.0025, 10, 6), m['gun'], loc=(0, -0.04, 0.128), rot=(90, 0, 0))
    add(bm_box(0.006, 0.006, 0.014), m['gun'], loc=(0, -0.04, 0.118))
    pg = [(0.03, 0.066), (-0.002, 0.066), (-0.026, -0.03), (-0.01, -0.038), (0.008, -0.034), (0.024, 0.02)]
    add(bm_profile(pg, 0.03, 0.005, seg=2), m['blk'], uv='x')
    add(trig_guard([(0, 0.085, 0.064), (0, 0.086, 0.044), (0, 0.072, 0.037), (0, 0.04, 0.038), (0, 0.033, 0.062)], 0.0035), m['blk'])
    add(bm_profile([(0.055, 0.064), (0.061, 0.063), (0.059, 0.049), (0.051, 0.044), (0.053, 0.053)], 0.006), m['steel'])
    for s in (-1, 1):
        add(bm_tube([(s * 0.012, -0.055, 0.1), (s * 0.012, -0.2, 0.1), (s * 0.012, -0.215, 0.085), (s * 0.012, -0.215, 0.05)], 0.0045, 6), m['gun'])
    add(bm_rbox(0.034, 0.014, 0.06, 0.005, 2, 'y'), m['rub'], loc=(0, -0.22, 0.075))
    add(bm_box(0.026, 0.03, 0.17), m['gun'], 'mag', loc=(0, 0.1, -0.02), rot=(6, 0, 0))
    add(bm_rbox(0.03, 0.036, 0.01, 0.003, 2, 'z'), m['blk'], 'mag', loc=(0, 0.109, -0.104), rot=(6, 0, 0))
    gun_finish('weapon_smg', None, ['mag'], (0, -0.008, 0.018), (0, 0.306, 0.09),
               notes="invented compact SMG 'Zanbur'. support hand on 'mag' well")

def sniper():
    m = M()
    group('body'); group('mag', (0, 0.08, 0.05)); group('bolt', (0, 0.01, 0.1))
    stock = [(0.46, 0.094), (0.46, 0.074), (0.14, 0.058), (0.07, 0.052), (0.05, 0.02), (0.035, -0.035), (0.005, -0.04),
             (0.008, 0.03), (-0.05, 0.048), (-0.34, 0.02), (-0.4, 0.004), (-0.43, 0.004), (-0.43, 0.13), (-0.36, 0.134),
             (-0.14, 0.128), (-0.07, 0.096), (0.0, 0.09)]
    add(bm_profile(stock, 0.046, 0.009, seg=2), m['tan'], uv='x')
    add(bm_profile([(-0.43, 0.13), (-0.444, 0.13), (-0.444, 0.004), (-0.43, 0.004)], 0.048, 0.004), m['rub'])
    add(bm_cyl(0.018, 0.018, 0.22, 16, 'y'), m['gun'], loc=(0, 0.07, 0.102), smooth=True)
    add(bm_cyl(0.012, 0.0085, 0.82, 16, 'y'), m['gun'], loc=(0, 0.59, 0.102), smooth=True)
    add(bm_cyl(0.0135, 0.0135, 0.06, 12, 'y'), m['gun'], loc=(0, 1.02, 0.102))
    for i in range(3):
        add(bm_box(0.028, 0.007, 0.006), m['dark'], loc=(0, 1.0 + i * 0.015, 0.102))
    add(bm_cyl(0.005, 0.005, 0.061, 8, 'y'), m['dark'], loc=(0, 1.021, 0.102))
    # bolt
    add(bm_cyl(0.008, 0.008, 0.05, 10, 'y'), m['steel'], 'bolt', loc=(0, -0.045, 0.102))
    add(bm_tube([(0.012, 0.0, 0.104), (0.036, -0.01, 0.094), (0.05, -0.016, 0.082)], 0.0035, 6), m['steel'], 'bolt')
    add(bm_sphere(0.008, 10, 8), m['blk'], 'bolt', loc=(0.052, -0.017, 0.08))
    # scope
    sp = [(0.0, 0.0), (0.02, 0.0), (0.026, 0.008), (0.026, 0.05), (0.014, 0.085), (0.0135, 0.2), (0.022, 0.235), (0.028, 0.27), (0.028, 0.3), (0.0, 0.3)]
    add(bm_lathe(sp, 18, 'y'), m['blk'], loc=(0, -0.06, 0.163), smooth=True)
    add(bm_cyl(0.022, 0.022, 0.002, 16, 'y'), m['glass'], loc=(0, 0.2405, 0.163))
    add(bm_cyl(0.017, 0.017, 0.002, 16, 'y'), m['glass'], loc=(0, -0.0605, 0.163))
    add(bm_cyl(0.008, 0.008, 0.022, 10), m['blk'], loc=(0, 0.06, 0.185))
    add(bm_cyl(0.008, 0.008, 0.022, 10, 'x'), m['blk'], loc=(0.021, 0.06, 0.163))
    for y in (0.0, 0.13):
        add(bm_torus(0.0155, 0.003, 14, 6), m['gun'], loc=(0, y, 0.163), rot=(90, 0, 0))
        add(bm_box(0.012, 0.014, 0.04), m['gun'], loc=(0, y, 0.133))
    # bipod
    for s in (-1, 1):
        add(bm_tube([(s * 0.01, 0.42, 0.065), (s * 0.05, 0.45, -0.06), (s * 0.06, 0.455, -0.11)], 0.005, 6), m['blk'])
        add(bm_sphere(0.008, 8, 6), m['rub'], loc=(s * 0.06, 0.455, -0.115))
    add(bm_box(0.03, 0.03, 0.02), m['gun'], loc=(0, 0.42, 0.066))
    add(bm_rbox(0.03, 0.08, 0.04, 0.004, 2, 'y'), m['gun'], 'mag', loc=(0, 0.08, 0.045))
    add(trig_guard([(0, 0.06, 0.054), (0, 0.06, 0.032), (0, 0.048, 0.025), (0, 0.022, 0.026), (0, 0.02, 0.05)], 0.0035), m['gun'])
    add(bm_profile([(0.038, 0.052), (0.044, 0.051), (0.042, 0.036), (0.034, 0.031), (0.036, 0.04)], 0.006), m['steel'])
    empty('scope_eye', (0, -0.1, 0.163))
    gun_finish('weapon_sniper', None, ['mag', 'bolt', 'scope_eye'], (0, 0.018, 0.005), (0, 1.052, 0.102),
               notes="bolt-action 'Damavand-338' (invented). 'scope_eye' empty = first-person scope camera position")

def knife():
    m = M()
    group('body')
    blade = [(0.0, 0.002), (0.0, 0.03), (0.12, 0.03), (0.15, 0.026), (0.175, 0.016), (0.19, 0.006), (0.172, 0.0015),
             (0.14, -0.002), (0.03, -0.002), (0.01, 0.0)]
    add(bm_profile(blade, 0.0032, 0.0009), m['steel'], uv='x')
    add(bm_box(0.0034, 0.09, 0.003), m['gun'], loc=(0, 0.07, 0.022))
    add(bm_rbox(0.017, 0.009, 0.052, 0.003, 2, 'y'), m['gun'], loc=(0, -0.004, 0.013))
    h = bm_lathe([(0.0, 0.0), (0.011, 0.002), (0.0135, 0.02), (0.0125, 0.05), (0.0135, 0.08), (0.012, 0.1), (0.0, 0.102)], 12, 'y',
                 rfun=lambda r, hh, t: r * (1.0 if abs(math.sin(t)) > 0.7 else 0.82))
    add(h, m['rub'], loc=(0, -0.11, 0.013), scale=None, smooth=True, uv='cyly')
    add(bm_cyl(0.012, 0.009, 0.01, 12, 'y'), m['gun'], loc=(0, -0.114, 0.013))
    gun_finish('weapon_knife', None, [], (0, -0.06, 0.013), (0, 0.19, 0.006),
               notes="melee: no 'mag'. 'muzzle' empty = blade tip / hit point")

def bat():
    m = M()
    group('body')
    w = mat('wood_bat', '#c99a60', rough=0.45, tex=tex.wood('tx_wood_bat', '#d2a467', '#a8763e', freq=6, seed=9))
    prof = [(0.0, 0.0), (0.02, 0.0), (0.022, 0.006), (0.013, 0.014), (0.0125, 0.25), (0.016, 0.4), (0.028, 0.58), (0.033, 0.72),
            (0.033, 0.8), (0.029, 0.83), (0.0, 0.836)]
    add(bm_lathe(prof, 16, 'y'), w, smooth=True, uv='cyly')
    add(bm_lathe([(0.0138, 0.016), (0.0138, 0.23)], 16, 'y', capb=False, capt=False), m['rub'], smooth=True, uv='cyly')
    add(bm_lathe([(0.0336, 0.6), (0.0336, 0.64)], 16, 'y', capb=False, capt=False), mat('bat_stripe', '#dc4a3e', 0.5), smooth=True)
    gun_finish('weapon_bat', None, [], (0, 0.1, 0.0), (0, 0.78, 0.0), notes="melee: no 'mag'. 'muzzle' = sweet-spot hit point")

def knuckles():
    m = M()
    group('body')
    for i in range(4):
        x = -0.036 + i * 0.024
        add(bm_torus(0.0118, 0.0045, 16, 8), m['brass'], loc=(x, 0, 0.024), rot=(90, 0, 0), smooth=True)
    bar = [(-0.05, 0.012), (0.05, 0.012), (0.046, -0.006), (0.022, -0.026), (-0.022, -0.026), (-0.046, -0.006)]
    add(bm_profile(bar, 0.009, 0.0025, plane='xz'), m['brass'], smooth=False)
    gun_finish('weapon_knuckles', None, [], (0, 0, 0.022), (0, 0.02, 0.03), notes="melee, worn on fingers; grip empty = ring centre line", view=(20, 18))

ITEMS = [pistol, revolver, shotgun, rifle_ak, smg, sniper, knife, bat, knuckles]
