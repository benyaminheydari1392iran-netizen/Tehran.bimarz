# Poly Haven (CC0) prop -> game GLB: keep chosen objects, join, decimate to a triangle budget, fit to
# real-world dims, downscale textures. Usage:
#   blender -b --python polyhaven_prop.py -- <src.gltf> <dst.glb> <tex_px> <max_tris> "<python filter on o>" <dx,dy,dz> <center|ground>
import bpy, sys, os
src, dst, size, target, keep, dims, mode = sys.argv[-7], sys.argv[-6], int(sys.argv[-5]), int(sys.argv[-4]), sys.argv[-3], sys.argv[-2], sys.argv[-1]
from mathutils import Vector
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
meshes = [o for o in bpy.context.scene.objects if o.type == 'MESH']
sel = [o for o in meshes if eval(keep)]
for o in meshes:
    if o not in sel: bpy.data.objects.remove(o, do_unlink=True)
bpy.ops.object.select_all(action='DESELECT')
for o in sel: o.select_set(True)
bpy.context.view_layer.objects.active = sel[0]
for o in sel:  # apply parent transforms
    pass
bpy.ops.object.parent_clear(type='CLEAR_KEEP_TRANSFORM')
bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
if len(sel) > 1: bpy.ops.object.join()
o = bpy.context.view_layer.objects.active
o.data.calc_loop_triangles(); t0 = len(o.data.loop_triangles)
if t0 > target:
    m = o.modifiers.new("d", 'DECIMATE'); m.ratio = target / t0
    bpy.ops.object.modifier_apply(modifier="d")
o.data.calc_loop_triangles()
o.name = os.path.basename(dst)[:-4]
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
dx, dy, dz = [float(x) for x in dims.split(",")]
vs = [v.co.copy() for v in o.data.vertices]
mn = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
mx = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
sz = mx - mn
k = min(dx / sz.x, dy / sz.y, dz / sz.z)
c = (mn + mx) / 2
if mode == "ground": c.z = mn.z
for v in o.data.vertices:
    v.co = (v.co - c) * k
for e in [x for x in bpy.data.objects if x.type == 'EMPTY']: bpy.data.objects.remove(e, do_unlink=True)
for img in bpy.data.images:
    if img.size[0] > size: img.scale(size, size)
    img.pack()
print("TRIS", o.name, t0, "->", len(o.data.loop_triangles), [m.name for m in o.data.materials])
bpy.ops.export_scene.gltf(filepath=dst, export_format='GLB', export_image_format='JPEG', export_jpeg_quality=85)
