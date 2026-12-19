# Render a quick Cycles preview of a built GLB (CPU, low samples).
#   blender -b --factory-startup --python asset_tools/buildings/preview.py -- in.glb out.png [dist] [height] [azimuth_deg]
import bpy, sys, math
from mathutils import Vector
a = sys.argv[sys.argv.index("--") + 1:]
src, dst = a[0], a[1]
dist = float(a[2]) if len(a) > 2 else 0
hgt = float(a[3]) if len(a) > 3 else 0
az = math.radians(float(a[4]) if len(a) > 4 else 25)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
objs = [o for o in bpy.context.scene.objects if o.type == 'MESH']
mn = Vector((1e9, 1e9, 1e9)); mx = Vector((-1e9, -1e9, -1e9))
for o in objs:
    for v in o.bound_box:
        w = o.matrix_world @ Vector(v)
        mn = Vector(map(min, mn, w)); mx = Vector(map(max, mx, w))
c = (mn + mx) / 2
size = (mx - mn).length
d = dist or size * 1.1
h = hgt or size * 0.25
sc = bpy.context.scene
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
sc.collection.objects.link(cam)
# glTF front (+Z Godot) is -Y in Blender
cam.location = c + Vector((math.sin(az) * d, -math.cos(az) * d, h))
dirv = c - cam.location
cam.rotation_euler = dirv.to_track_quat('-Z', 'Y').to_euler()
cam.data.lens = 35
sc.camera = cam
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", 'SUN'))
sun.data.energy = 4.0
sun.rotation_euler = (math.radians(50), 0, math.radians(-35))
sc.collection.objects.link(sun)
w = bpy.data.worlds.new("w"); sc.world = w
w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.7, 0.9, 1)
w.node_tree.nodes["Background"].inputs[1].default_value = 0.8
# ground
bpy.ops.mesh.primitive_plane_add(size=200, location=(c.x, c.y, mn.z - 0.01))
g = bpy.context.object
gm = bpy.data.materials.new("g"); gm.use_nodes = True
gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.35, 0.33, 0.3, 1)
g.data.materials.append(gm)
sc.render.engine = 'CYCLES'
sc.cycles.samples = 12
sc.cycles.use_denoising = False
sc.cycles.device = 'CPU'
sc.render.resolution_x = 800
sc.render.resolution_y = 600
sc.render.filepath = dst
sc.view_settings.view_transform = 'Standard'
bpy.ops.render.render(write_still=True)
print("PREVIEW", dst)
