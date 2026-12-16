# ---- hair styles (same set for both bodies; the game offers all of them to everyone)
def front_of(a):
    return max(0.0, math.cos(a - FWD))           # 1 at the face, 0 at the sides/back
def top_of(t):
    return max(0.0, 1 - t * 1.6)                 # 1 at the crown

def tail_mesh(name, top, bottom, r_top, r_bot, segs=8, rings=8, wobble=0.0, braid=False):
    """hanging tube (ponytail/braid) from top point to bottom point, weighted head->neck->spine."""
    v, f, w = [], [], []
    axis = (bottom - top)
    for r in range(rings + 1):
        t = r / rings
        c = top + axis * t + Vector((0, 0.035 * math.sin(t * math.pi), 0))
        rad = r_top + (r_bot - r_top) * t
        if braid:
            rad *= 0.8 + 0.25 * abs(math.sin(t * rings * 1.6))
        for sgi in range(segs):
            a = sgi * math.tau / segs
            v.append(c + Vector((math.cos(a) * rad, math.sin(a) * rad * 0.8, 0)))
            w.append(hair_w(c) if c.z < LIP.z else {"head": 1.0})
    for r in range(rings):
        for sgi in range(segs):
            a0 = r * segs + sgi; b0 = r * segs + (sgi + 1) % segs
            f.append((a0, b0, b0 + segs, a0 + segs))
    tip = len(v); v.append(bottom + Vector((0, 0.03, -0.02))); w.append(w[-1])
    f += [((rings) * segs + sgi, (rings) * segs + (sgi + 1) % segs, tip) for sgi in range(segs)]
    return build_mesh(name, v, f, w, "hair")

BACKTOP = Vector((0, HBACK + 0.01, HTOP - 0.06))
H = {}
H["buzz"] = cap_gen("hair_buzz", zb_profile(E.z + 0.052, E.z + 0.012, LIP.z + 0.005), 0.004)
H["short"] = cap_gen("hair_short", zb_profile(E.z + 0.05, E.z + 0.008, LIP.z - 0.005), 0.012)
H["fade"] = cap_gen("hair_fade", zb_profile(E.z + 0.05, E.z + 0.01, LIP.z + 0.0), 0.004,
                    off_fn=lambda a, t: 0.016 * max(0, 1 - t * 2.2) + 0.006 * front_of(a) * max(0, 1 - t * 2.5))
H["quiff"] = cap_gen("hair_quiff", zb_profile(E.z + 0.05, E.z + 0.01, LIP.z), 0.008,
                     off_fn=lambda a, t: 0.03 * front_of(a) ** 2 * max(0, 1 - abs(t - 0.45) * 2.4) + 0.008 * top_of(t))
H["slick"] = cap_gen("hair_slick", zb_profile(E.z + 0.056, E.z + 0.008, LIP.z - 0.02), 0.009,
                     off_fn=lambda a, t: 0.006 * (1 - front_of(a)) * t)
H["spiky"] = cap_gen("hair_spiky", zb_profile(E.z + 0.05, E.z + 0.01, LIP.z), 0.012, ncol=36, nrow=12,
                     off_fn=lambda a, t: 0.022 * top_of(t) * max(0, math.sin(a * 11) * math.sin(t * 40)))
H["medium"] = cap_gen("hair_medium", zb_profile(E.z + 0.04, E.z - 0.012, LIP.z - 0.03), 0.02, mono_z=LIP.z)
H["curly"] = cap_gen("hair_curly", zb_profile(E.z + 0.045, E.z + 0.0, LIP.z - 0.01), 0.026, noise=0.008, ncol=32, nrow=12)
H["afro"] = cap_gen("hair_afro", zb_profile(E.z + 0.045, E.z - 0.01, LIP.z - 0.02), 0.05, noise=0.012, ncol=32, nrow=12,
                    off_fn=lambda a, t: 0.015 * top_of(t))
H["mullet"] = cap_gen("hair_mullet", zb_profile(E.z + 0.048, E.z + 0.004, NECK_Z - 0.02), 0.013, mono_z=LIP.z, wbones_fn=hair_w)
H["bob"] = cap_gen("hair_bob", zb_profile(E.z + 0.04, CHIN + 0.005, CHIN - 0.01), 0.02, ncol=30, nrow=13, mono_z=LIP.z + 0.01, flare=0.001)
H["long"] = cap_gen("hair_long", zb_profile(E.z + 0.045, CHIN - 0.01, SHOULDER_Z - 0.13), 0.019,
                    ncol=30, nrow=16, mono_z=LIP.z, flare=0.002, wbones_fn=hair_w)
H["longcurly"] = cap_gen("hair_longcurly", zb_profile(E.z + 0.045, CHIN - 0.03, SHOULDER_Z - 0.16), 0.026,
                         ncol=32, nrow=16, mono_z=LIP.z, flare=0.003, noise=0.01, wbones_fn=hair_w)
tight = lambda nm: cap_gen(nm, zb_profile(E.z + 0.048, E.z + 0.004, LIP.z - 0.005), 0.009)
pt = tight("hair_ponytail")
merge_into(pt, tail_mesh("ptail", BACKTOP + Vector((0, 0.02, -0.01)), Vector((0, HBACK + 0.06, SHOULDER_Z - 0.06)), 0.03, 0.012, wobble=0.0))
H["ponytail"] = pt
bd = tight("hair_braid")
merge_into(bd, tail_mesh("braid", Vector((0, HBACK + 0.005, LIP.z)), Vector((0, HBACK + 0.05, SHOULDER_Z - 0.2)), 0.026, 0.014, rings=12, braid=True))
H["braid"] = bd
bun_base = tight("hair_bun")
bm = bmesh.new()
bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=8, radius=0.05)
for vv in bm.verts:
    vv.co.y *= 0.8
    vv.co += Vector((0, HBACK + 0.03, HTOP - 0.05))
m = bpy.data.meshes.new("bun"); bm.to_mesh(m); bm.free()
bun = bpy.data.objects.new("bun", m); bpy.context.collection.objects.link(bun)
g = bun.vertex_groups.new(name="head"); g.add(list(range(len(m.vertices))), 1.0, "REPLACE")
bun.data.uv_layers.new(name="UVMap")
merge_into(bun_base, bun)
H["bun"] = bun_base
for k_, ob_ in H.items():
    pieces["hair_" + k_] = ob_
