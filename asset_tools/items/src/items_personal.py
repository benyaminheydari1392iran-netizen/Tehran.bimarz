# Wallet, banknotes (invented 'Bimarz' toman-style design), bank card, keys, backpack.
from lib import *
import tex

NOTES = [(10000, '#7fae9a', '#1f5a4a'), (50000, '#d9a066', '#6a3412'), (100000, '#b49ac8', '#3f2a63')]

def note_mesh(value, col, col2, grp='body', loc=(0, 0, 0), rot=(0, 0, 0)):
    tex.banknote(value, col, col2)
    m = mat(f'note_{value}', col, rough=0.8, tex=f'tx_note_{value}')
    bm = bm_box(0.156, 0.072, 0.0003)
    uv_project(bm, 'z')
    return add(bm, m, grp, loc=loc, rot=rot, uv='keep', name='note')

def banknote(i):
    value, c1, c2 = NOTES[i]
    group('body')
    note_mesh(value, c1, c2)
    ro = assemble(f'banknote_{value}')
    finish(f'banknote_{value}', 'personal', ro, [], notes=f"invented 'Bimarz' {value:,} toman-style note, 156x72mm, both faces textured", view=(0, 62))

def banknote_fns():
    fs = []
    for i in range(3):
        def f(i=i): banknote(i)
        f.__name__ = f'banknote_{NOTES[i][0]}'; fs.append(f)
    return fs

def bank_card():
    tex.bankcard()
    m = mat('bank_card', '#dc4a3e', rough=0.35, tex='tx_card')
    group('body')
    bm = bm_profile(rrect_pts(0.0856, 0.054, 0.0032, 3), 0.0008, plane='xy')
    uv_project(bm, 'z')
    add(bm, m, uv='keep')
    ro = assemble('bank_card')
    finish('bank_card', 'personal', ro, [], notes="'Bimarz Bank' debit card (invented, 16-digit dummy number)", view=(0, 62))

def wallet():
    lea = mat('wallet_leather', '#6b3a22', rough=0.6, tex=tex.leather('tx_leather_brown', '#6e3c22'))
    inner = mat('wallet_inner', '#4a2716', rough=0.7, tex=tex.leather('tx_leather_dark', '#4b2817', seed=8))
    W, D, T = 0.11, 0.092, 0.006
    group('body'); group('flap', (0, 0, T))
    add(bm_rbox(W, D, T, 0.006, 3, 'z', bevel2=0.0015), lea, loc=(W / 2, 0, T / 2), uv='z')
    for i in range(3):
        add(bm_rbox(W - 0.014, 0.03, 0.0012, 0.003, 2, 'z'), inner, loc=(W / 2, -0.026 + i * 0.016, T + 0.0003 + i * 0.0003), uv='z')
    # card peeking from a slot
    tex.bankcard()
    add(bm_box(0.054, 0.03, 0.0008), mat('bank_card', '#dc4a3e', rough=0.35, tex='tx_card'), loc=(W / 2, 0.02, T + 0.0004), uv='z')
    # flap closed (lies on top), inside details on its underside
    add(bm_rbox(W, D, T, 0.006, 3, 'z', bevel2=0.0015), lea, 'flap', loc=(W / 2, 0, T + 0.0024 + T / 2), uv='z')
    add(bm_rbox(W - 0.016, D - 0.02, 0.0008, 0.004, 2, 'z'), inner, 'flap', loc=(W / 2, 0, T + 0.0022), uv='z')
    v, c1, c2 = NOTES[1]
    note_mesh(v, c1, c2, 'flap', loc=(W / 2 + 0.004, 0.0, T + 0.0018), rot=(0, 0, 0))
    add(bm_box(0.004, D - 0.004, 2 * T + 0.0024), lea, loc=(0.0, 0, T + 0.0012))
    ro = assemble('wallet')
    def pose(o):
        o['flap'].rotation_euler = (0, math.radians(-165), 0); bpy.context.view_layer.update()
    finish('wallet', 'personal', ro, ['flap'], notes="bifold, exported closed. 'flap' pivot on spine; open = rotation_degrees.z = +165 in Godot (= -165 about Blender Y). render shows it open",
           view=(10, 55), pose=pose)

def keys():
    steel = mat('key_steel', '#c5c9ce', rough=0.25, metal=1.0)
    brass = mat('key_brass', '#c9a24a', rough=0.3, metal=1.0)
    fob = mat('key_fob', '#1d1e22', rough=0.5)
    group('body')
    add(bm_torus(0.014, 0.0013, 24, 6), steel, rot=(90, 0, 0), loc=(0, 0, 0))
    def key(m_, xoff, rot_y, long_=0.05):
        head = rrect_pts(0.022, 0.022, 0.008, 3, cx=0, cy=0)
        b = bm_profile(head, 0.0022, 0.0004, plane='xz')
        add(b, m_, loc=(0, 0, 0), rot=(0, rot_y, 0), name='keyhead') if False else None
        return head
    # house key (brass) and flat key (steel)
    for m_, ang, L in ((brass, 18, 0.05), (steel, -22, 0.045)):
        pts = rrect_pts(0.024, 0.022, 0.008, 3, cx=0, cy=-0.024)
        h = bm_profile(pts, 0.0022, 0.0004, plane='xz')
        bmesh.ops.rotate(h, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(ang), 3, 'Y'), verts=h.verts)
        add(h, m_, loc=(0, 0, 0))
        add(bm_cyl(0.0032, 0.0032, 0.0026, 10, 'y'), mat('key_hole', '#3a3b3e', 0.5), loc=(0, 0, 0), rot=(0, 0, 0)) if False else None
        teeth = [(-0.004, -0.034), (0.004, -0.034), (0.004, -0.034 - L), (0.0, -0.038 - L), (-0.004, -0.034 - L + 0.004)]
        for k in range(5):
            z = -0.04 - k * (L - 0.01) / 5
            teeth.insert(-1, (-0.004 - (0.003 if k % 2 == 0 else 0.0015), z - 0.004))
            teeth.insert(-1, (-0.004, z - 0.008))
        teeth = [teeth[0], teeth[1], teeth[2], teeth[3]] + teeth[4:-1][::-1] + [teeth[-1]]
        tb = bm_profile([(-0.004, -0.034), (0.004, -0.034), (0.004, -0.034 - L), (0.0, -0.038 - L), (-0.004, -0.034 - L + 0.004)] +
                        sum([[(-0.0065 if k % 2 == 0 else -0.0055, -0.034 - L + 0.008 + k * (L - 0.012) / 4), (-0.004, -0.034 - L + 0.012 + k * (L - 0.012) / 4)] for k in range(5)], []),
                        0.0018, 0.0003, plane='xz')
        bmesh.ops.rotate(tb, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(ang), 3, 'Y'), verts=tb.verts)
        add(tb, m_)
        # hole ring highlight
        c = Vector((0, 0, -0.014)); c.rotate(Matrix.Rotation(math.radians(ang), 3, 'Y'))
    # car-style fob
    fb = bm_rbox(0.03, 0.012, 0.05, 0.012, 5, 'y', bevel2=0.002)
    bmesh.ops.rotate(fb, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(-60), 3, 'Y'), verts=fb.verts)
    add(fb, fob, loc=(-0.032, 0, -0.022))
    for k in range(2):
        p = Vector((0, -0.0065, 0.008 - k * 0.014)); p.rotate(Matrix.Rotation(math.radians(-60), 3, 'Y'))
        add(bm_cyl(0.004, 0.004, 0.002, 10, 'y'), mat('fob_btn', '#dc4a3e' if k == 0 else '#9aa0a6', 0.4), loc=Vector((-0.032, 0, -0.022)) + p)
    empty('grip', (0, 0, 0.0))
    ro = assemble('keys')
    finish('keys', 'personal', ro, ['grip'], grip=dict(grip_empty_godot=[0, 0, 0]), notes="key ring with house key, flat key and invented car fob; hang/hold from ring at origin", view=(-10, 12))

def backpack():
    fab = mat('bag_fabric', '#2f4f6b', rough=0.85, tex=tex.fabric('tx_fabric_navy', '#30506d'))
    acc = mat('bag_accent', '#dc4a3e', rough=0.7, tex=tex.fabric('tx_fabric_red', '#d24a3e', seed=6))
    strap = mat('bag_strap', '#1d1f23', rough=0.8, tex=tex.fabric('tx_fabric_black', '#202227', seed=7))
    zip_ = mat('bag_zip', '#c9cdd3', rough=0.3, metal=1.0)
    W, D, H = 0.3, 0.15, 0.42
    group('body'); group('pocket', (0, -D / 2 - 0.02, 0.07))
    add(bm_rbox(W, D, H, 0.07, 5, 'y', bevel2=0.025), fab, loc=(0, 0, H / 2 + 0.01), smooth=True)
    add(bm_rbox(0.24, 0.05, 0.19, 0.045, 4, 'y', bevel2=0.015), acc, 'pocket', loc=(0, -D / 2 - 0.012, 0.12), smooth=True)
    zp = [(0.11 * math.cos(math.radians(a)), -D / 2 - 0.038, 0.12 + 0.085 * math.sin(math.radians(a))) for a in range(0, 181, 15)]
    add(bm_tube(zp, 0.003, 4), strap, 'pocket')
    add(bm_rbox(0.012, 0.006, 0.03, 0.003, 2, 'y'), zip_, 'pocket', loc=(0.11, -D / 2 - 0.042, 0.11))
    zp2 = [(0.135 * math.cos(math.radians(a)), -0.02 * math.sin(math.radians(a)) - 0.0, 0.215 + 0.21 * math.sin(math.radians(a))) for a in range(10, 171, 10)]
    zp2 = [(x, -D / 2 + 0.006 + (0.0 if abs(x) < 0.12 else 0.0), z) for (x, y, z) in zp2]
    add(bm_tube([(x, -D / 2 - 0.001 + (1 - (z - 0.215) / 0.21) * 0.0, z) for x, y, z in zp2], 0.0028, 4), strap)
    add(bm_tube([(-0.04, 0.0, H + 0.005), (-0.03, 0.0, H + 0.04), (0.03, 0.0, H + 0.04), (0.04, 0.0, H + 0.005)], 0.008, 6), strap)
    for s in (-1, 1):
        path = [(s * 0.07, D / 2 - 0.01, H - 0.02), (s * 0.075, D / 2 + 0.03, H - 0.06), (s * 0.085, D / 2 + 0.045, H * 0.5),
                (s * 0.1, D / 2 + 0.03, 0.12), (s * 0.11, D / 2, 0.05)]
        t = bm_tube(path, 0.016, 6)
        bmesh.ops.scale(t, vec=(1.6, 0.45, 1), verts=t.verts, space=Matrix.Translation((-s * 0.085, -D / 2 - 0.03, -0.2)))
        add(t, strap, smooth=True)
    add(bm_rbox(0.2, 0.012, 0.28, 0.05, 4, 'y'), strap, loc=(0, D / 2 + 0.002, 0.24))
    empty('back_attach', (0, D / 2 + 0.03, 0.3))
    empty('hand_grip', (0, 0.0, H + 0.04))
    ro = assemble('backpack')
    finish('backpack', 'personal', ro, ['pocket', 'back_attach', 'hand_grip'], grip=dict(hand_grip_godot=godot_vec((0, 0, H + 0.04)), back_attach_godot=godot_vec((0, D / 2 + 0.03, 0.3))),
           notes="straps on +Y Blender (= Godot -Z) side -> wearer's back faces item -Z. 'pocket' separate (open by scaling/rotating)", view=(-35, 14))

ITEMS = banknote_fns() + [bank_card, wallet, keys, backpack]
