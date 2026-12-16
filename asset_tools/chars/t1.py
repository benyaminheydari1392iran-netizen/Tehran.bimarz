import sys, bpy, addon_utils
addon_utils.enable("bl_ext.user_default.mpfb", default_set=True)


from bl_ext.user_default.mpfb.services.humanservice import HumanService
from bl_ext.user_default.mpfb.entities.objectproperties import HumanObjectProperties
from bl_ext.user_default.mpfb.services.targetservice import TargetService
h = HumanService.create_human()
print("HUMAN", h.name, len(h.data.vertices), len(h.data.polygons))
HumanObjectProperties.set_value("gender", 1.0, entity_reference=h)
TargetService.reapply_macro_details(h)
rig = HumanService.add_builtin_rig(h, "game_engine")
print("RIG", rig.name, len(rig.data.bones), [b.name for b in rig.data.bones][:60])
print("VG", len(h.vertex_groups), "children", [c.name for c in h.children], [m.type for m in h.modifiers])
print("shapekeys", h.data.shape_keys and [k.name for k in h.data.shape_keys.key_blocks][:10])
