import bpy, addon_utils
addon_utils.enable("bl_ext.user_default.mpfb", default_set=True)
from bl_ext.user_default.mpfb.services.humanservice import HumanService
h = HumanService.create_human()
print("VGS", [g.name for g in h.vertex_groups if not g.name.startswith("joint")])
print("MOD", [(m.type, getattr(m,'vertex_group',None), getattr(m,'invert_vertex_group',None)) for m in h.modifiers])
import collections
cnt=collections.Counter()
for v in h.data.vertices:
    for g in v.groups:
        n=h.vertex_groups[g.group].name
        if not n.startswith("joint"): cnt[n]+=1
print(cnt)
print("dims", h.dimensions, h.location)
