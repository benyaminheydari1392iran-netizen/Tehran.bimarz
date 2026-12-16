import bpy, addon_utils
addon_utils.enable("bl_ext.user_default.mpfb", default_set=True)
from bl_ext.user_default.mpfb.services.humanservice import HumanService
h = HumanService.create_human()
rig = HumanService.add_builtin_rig(h, "game_engine")
bones=set(b.name for b in rig.data.bones)
gi={g.index:g.name for g in h.vertex_groups}
for grp in ['helper-tights','helper-skirt','helper-hair','helper-l-eye','body']:
    tot=0; w=0
    for v in h.data.vertices:
        names=[gi[g.group] for g in v.groups]
        if grp in names:
            tot+=1
            if any(n in bones for n in names): w+=1
    print("W", grp, tot, w)
for b in rig.data.bones:
    if b.name in ('pelvis','spine_01','spine_03','neck_01','head','thigh_l','calf_l','foot_l','upperarm_l','lowerarm_l','hand_l','clavicle_l','ball_l'):
        print("B", b.name, tuple(round(x,3) for x in b.head_local), tuple(round(x,3) for x in b.tail_local), b.parent and b.parent.name)
print("RIGOBJ", rig.location, rig.rotation_euler, rig.scale, h.parent and h.parent.name)
