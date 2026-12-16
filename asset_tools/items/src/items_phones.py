# Phones, tablet, laptop. Screens face Blender -Y (Godot +Z). 'screen' meshes use material 'screen'.
from lib import *
import tex

VARIANTS = {
    'flagship': [('graphite', '#2c3038'), ('sand', '#d8c6a5'), ('jade', '#3f6d5c')],
    'mid':      [('ocean', '#2d5fa8'), ('coral', '#e8735e'), ('white', '#e9e9ec')],
    'budget':   [('black', '#232427'), ('red', '#c23b33'), ('mint', '#8fd1b8')],
}
SPEC = {  # w, t, h, corner r, bezel, lenses
    'flagship': (0.0735, 0.0082, 0.158, 0.011, 0.0018, 3),
    'mid':      (0.0750, 0.0090, 0.162, 0.009, 0.0030, 2),
    'budget':   (0.0770, 0.0105, 0.165, 0.007, 0.0050, 1),
}
NAMES = {'flagship': 'Simorgh S9 Ultra', 'mid': 'Arya A5', 'budget': 'Kavir Go'}

def screen_mat():
    tex.screen_phone()
    return mat('screen', '#ffffff', rough=0.2, tex='tx_screen_phone', emit='tex', estr=1.0)

def phone(kind, vname, vcol):
    w, t, h, r, bz, nl = SPEC[kind]
    frame = mat(f'phone_frame_{kind}', {'flagship': '#b8bcc3', 'mid': '#8d9299', 'budget': '#3a3b3f'}[kind],
                rough=0.3 if kind != 'budget' else 0.6, metal=1.0 if kind != 'budget' else 0.0)
    case = mat(f'case_{vname}', vcol, rough=0.35 if kind == 'flagship' else 0.55, metal=0.0)
    glass = mat('glass_black', '#060708', rough=0.08)
    lensm = mat('cam_lens', '#0d1622', rough=0.05, metal=0.3)
    ringm = mat('cam_ring', '#c9cdd3', rough=0.25, metal=1.0)
    group('body'); group('screen', (0, -t / 2 - 0.0004, 0)); group('case', (0, t / 2, 0))
    add(bm_rbox(w, t * 0.92, h, r, 6, 'y', bevel2=t * 0.3), frame)
    add(bm_rrect_plane(w - 0.0012, h - 0.0012, r - 0.0006, 6, 'xz'), glass, loc=(0, -t / 2 - 0.0002, 0), uv='y')
    sw, sh = w - 2 * bz - 0.001, h - 2 * bz - 0.001 - (0.006 if kind == 'budget' else 0)
    sc = bm_rrect_plane(sw, sh, max(0.002, r - bz), 6, 'xz')
    add(sc, screen_mat(), 'screen', loc=(0, -t / 2 - 0.0004, (-0.003 if kind == 'budget' else 0)), uv='y')
    # front camera
    if kind == 'budget':
        add(bm_cyl(0.0022, 0.0022, 0.0004, 10, 'y'), glass, loc=(0.012, -t / 2 - 0.0006, h / 2 - 0.0045))
        add(bm_rbox(0.012, 0.0004, 0.0012, 0.0006, 2, 'y'), mat('speaker_grille', '#2a2b2e', 0.8), loc=(0, -t / 2 - 0.0006, h / 2 - 0.0045))
    else:
        add(bm_cyl(0.0017, 0.0017, 0.0004, 10, 'y'), glass, loc=(0, -t / 2 - 0.0007, h / 2 - bz - 0.006))
    # back panel = case colour
    add(bm_rbox(w - 0.0016, 0.0012, h - 0.0016, r - 0.0008, 6, 'y'), case, 'case', loc=(0, t / 2 - 0.0002, 0))
    # camera module
    if kind == 'flagship':
        add(bm_rbox(0.032, 0.0018, 0.036, 0.008, 5, 'y'), mat('cam_plate', '#16181c', rough=0.15, metal=0.4), 'case', loc=(-w / 2 + 0.021, t / 2 + 0.0012, h / 2 - 0.024))
        pos = [(-w / 2 + 0.013, h / 2 - 0.015), (-w / 2 + 0.013, h / 2 - 0.033), (-w / 2 + 0.029, h / 2 - 0.024)]
        rl = 0.0058
    elif kind == 'mid':
        pos = [(-w / 2 + 0.013, h / 2 - 0.013), (-w / 2 + 0.013, h / 2 - 0.029)]
        rl = 0.0052
    else:
        pos = [(-w / 2 + 0.012, h / 2 - 0.013)]
        rl = 0.0045
        add(bm_cyl(0.0022, 0.0022, 0.0006, 8, 'y'), mat('flash', '#fff3c4', 0.3, emit='#3a3320'), 'case', loc=(-w / 2 + 0.024, t / 2 + 0.0005, h / 2 - 0.013))
    for (x, z) in pos:
        add(bm_cyl(rl, rl, 0.0022, 16, 'y'), ringm, 'case', loc=(x, t / 2 + 0.0019, z))
        add(bm_cyl(rl * 0.72, rl * 0.72, 0.0006, 16, 'y'), lensm, 'case', loc=(x, t / 2 + 0.003, z))
    if kind != 'budget':
        add(bm_cyl(0.0018, 0.0018, 0.0006, 8, 'y'), mat('flash', '#fff3c4', 0.3, emit='#3a3320'), 'case', loc=(-w / 2 + 0.03 if kind == 'mid' else -w / 2 + 0.042, t / 2 + 0.0006, h / 2 - 0.013))
    # buttons
    add(bm_rbox(0.0012, 0.0028, 0.024, 0.0006, 2, 'x'), frame, loc=(w / 2 + 0.0003, 0, 0.03))
    add(bm_rbox(0.0012, 0.0028, 0.012, 0.0006, 2, 'x'), frame, loc=(w / 2 + 0.0003, 0, 0.006))
    fname = f'phone_{kind}' + ('' if vname == VARIANTS[kind][0][0] else f'_{vname}')
    empty('grip', (0, 0.002, -0.03))
    ro = assemble(fname)
    def pose(o):
        o['screen'].parent.rotation_euler = (0, 0, math.radians(-25))
        bpy.context.view_layer.update()
    finish(fname, 'phones', ro, ['screen', 'case', 'grip'],
           grip=dict(grip_empty_godot=godot_vec((0, 0.002, -0.03)), attach="screen faces Godot +Z; hold with -grip offset"),
           notes=f"'{NAMES[kind]}' (invented). case colour variant '{vname}' {vcol}; material 'case_{vname}' can be recoloured. 'screen' mesh UV 0..1 full screen (portrait 1:2.1), material 'screen' emissive",
           view=((-28, 10) if vname == VARIANTS[kind][0][0] else (205, 12)), extra=dict(case_variants=[v[0] for v in VARIANTS[kind]]))

def make_phone_fns():
    fns = []
    for k in ('flagship', 'mid', 'budget'):
        for (vn, vc) in VARIANTS[k]:
            def f(k=k, vn=vn, vc=vc): phone(k, vn, vc)
            f.__name__ = f'phone_{k}_{vn}'
            fns.append(f)
    return fns

def tablet():
    w, t, h, r = 0.178, 0.0064, 0.25, 0.012
    frame = mat('tablet_frame', '#9ea3aa', rough=0.3, metal=1.0)
    glass = mat('glass_black', '#060708', rough=0.08)
    group('body'); group('screen', (0, -t / 2 - 0.0004, 0))
    add(bm_rbox(w, t, h, r, 6, 'y', bevel2=0.0018), frame)
    add(bm_rrect_plane(w - 0.0012, h - 0.0012, r - 0.0006, 6, 'xz'), glass, loc=(0, -t / 2 - 0.0002, 0), uv='y')
    tex.screen_phone('tx_screen_tablet', top='#1b5e7a', bot='#68d3a8')
    sm = mat('screen', '#ffffff', rough=0.2, tex='tx_screen_tablet', emit='tex')
    add(bm_rrect_plane(w - 0.016, h - 0.016, 0.006, 4, 'xz'), sm, 'screen', loc=(0, -t / 2 - 0.0004, 0), uv='y')
    add(bm_cyl(0.0018, 0.0018, 0.0004, 8, 'y'), glass, loc=(0, -t / 2 - 0.0006, h / 2 - 0.004))
    add(bm_rbox(0.022, 0.002, 0.022, 0.006, 4, 'y'), frame, loc=(-w / 2 + 0.018, t / 2 + 0.0008, h / 2 - 0.018))
    add(bm_cyl(0.005, 0.005, 0.002, 14, 'y'), mat('cam_lens', '#0d1622', rough=0.05, metal=0.3), loc=(-w / 2 + 0.018, t / 2 + 0.0018, h / 2 - 0.018))
    add(bm_rbox(0.0012, 0.003, 0.03, 0.0006, 2, 'x'), frame, loc=(w / 2 + 0.0003, 0, h / 2 - 0.04))
    empty('grip', (0, 0, 0))
    ro = assemble('tablet')
    finish('tablet', 'phones', ro, ['screen', 'grip'], grip=dict(grip_empty_godot=[0, 0, 0]),
           notes="'Simorgh Tab' (invented). screen uses material 'screen' (placeholder UI texture; Godot replaces albedo/emission)", view=(-25, 10))

def laptop():
    W, D, H = 0.32, 0.22, 0.016
    alu = mat('laptop_alu', '#c3c7cc', rough=0.35, metal=1.0, tex=tex.brushed('tx_brushed_alu', '#c9cdd2'))
    kb = mat('laptop_keys', '#b9bec4', rough=0.6, tex=tex.keyboard())
    glass = mat('glass_black', '#060708', rough=0.08)
    hinge = (0, D / 2 - 0.004, H)
    group('body'); group('lid', hinge); group('screen', (0, 0, H + 0.0016), parent='lid')
    add(bm_rbox(W, D, H, 0.01, 4, 'z', bevel2=0.003), alu)
    k = bm_box(W - 0.02, D - 0.03, 0.0006)
    add(k, kb, loc=(0, -0.008, H + 0.0001), uv='z')
    add(bm_box(0.06, 0.006, 0.002), mat('laptop_dark', '#2a2c30', 0.7), loc=(0, -D / 2 + 0.0005, H * 0.4))
    # lid built closed (lying on base, screen facing down); hinge opens about X
    add(bm_rbox(W, D - 0.004, 0.0065, 0.01, 4, 'z', bevel2=0.002), alu, 'lid', loc=(0, -0.002, H + 0.0034 + 0.0016))
    add(bm_box(W - 0.006, D - 0.01, 0.0004), glass, 'lid', loc=(0, -0.002, H + 0.0016 + 0.0001))
    tex.laptop_screen()
    sm = mat('screen', '#ffffff', rough=0.2, tex='tx_screen_laptop', emit='tex')
    sc = bm_box(W - 0.022, D - 0.034, 0.0002)
    bmesh.ops.delete(sc, geom=[f for f in sc.faces if f.normal.z > -0.5], context='FACES')
    uv_project(sc, 'z')
    uvl = sc.loops.layers.uv.active
    for f in sc.faces:
        for l in f.loops: l[uvl].uv = (l[uvl].uv[0], 1 - l[uvl].uv[1])
    # flip u because face looks down: when opened toward viewer, x stays right
    add(sc, sm, 'screen', loc=(0, 0.002, H + 0.0016 - 0.0003), uv='keep')
    # logo on lid back
    add(bm_cyl(0.012, 0.012, 0.0004, 16), mat('logo_cream', '#fde9b5', 0.3, metal=0.5), 'lid', loc=(0, -0.002, H + 0.0016 + 0.0068))
    empty('grip', (0, -0.08, 0.0))
    ro = assemble('laptop')
    root, objs = ro
    set_rot(objs, 'lid', (-108, 0, 0))   # exported OPEN; rotation.x = 0 closes it
    finish('laptop', 'phones', ro, ['lid', 'screen'], grip=dict(grip_empty_godot=godot_vec((0, -0.08, 0))),
           notes="'Pardis Book 14' (invented). 'lid' pivot = hinge; exported open at -108deg about Blender X (Godot X). rotation 0 = closed. 'screen' child of lid, material 'screen' (16:10)",
           view=(25, 28))

ITEMS = make_phone_fns() + [tablet, laptop]
