"""v0.11 painted skin + face texture for the game characters (no MPFB needed).
Imports game/assets/chars/char_<g>.glb, bakes an object-space POSITION map of the skin meshes
(b_*) into their MakeHuman UV layout with Cycles, then (bake_skin_paint.py) paints the face from
it: eye sockets and lash line, brows' shadow, nose and nostril shading, lips, cheek warmth, ear
and jaw shading, nails, knuckles, subtle pores - all placed from the 3D landmarks of the head.
Run: blender -b --factory-startup --python bake_skin.py -- male|female"""
import bpy, sys, os
import numpy as np
G = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "male"
HERE = os.path.dirname(os.path.abspath(__file__))
GLB = os.path.join(HERE, "../../game/assets/chars/char_%s.glb" % G)
N = 1024
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=GLB)
skin = [o for o in bpy.data.objects if o.type == 'MESH' and o.name.startswith("b_")]
eyes = bpy.data.objects.get("eyes")
for o in bpy.data.objects:
    if o.type == 'MESH':
        for m in list(o.modifiers):
            o.modifiers.remove(m)
        o.parent = None if o.parent and o.parent.type == 'ARMATURE' else o.parent
# landmarks (world space, rest pose)
ev = np.array([eyes.matrix_world @ v.co for v in eyes.data.vertices]) if eyes else None
head = [o for o in skin if o.name == "b_head"][0]
hv = np.array([head.matrix_world @ v.co for v in head.data.vertices])
np.save("/tmp/skin_%s_land.npy" % G, {"eyes": ev, "head": hv}, allow_pickle=True)
img = bpy.data.images.new("pos", N, N, float_buffer=True)
mat = bpy.data.materials.new("bakepos"); mat.use_nodes = True
nt = mat.node_tree
for n in list(nt.nodes):
    nt.nodes.remove(n)
geo = nt.nodes.new("ShaderNodeNewGeometry")
em = nt.nodes.new("ShaderNodeEmission")
out = nt.nodes.new("ShaderNodeOutputMaterial")
tex = nt.nodes.new("ShaderNodeTexImage"); tex.image = img
nt.links.new(geo.outputs["Position"], em.inputs["Color"])
nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
nt.nodes.active = tex
bpy.ops.object.select_all(action='DESELECT')
for o in skin:
    o.data.materials.clear()
    o.data.materials.append(mat)
    o.select_set(True)
bpy.context.view_layer.objects.active = skin[0]
sc = bpy.context.scene
sc.render.engine = 'CYCLES'
sc.cycles.device = 'CPU'
sc.cycles.samples = 1
sc.render.bake.margin = 6
bpy.ops.object.bake(type='EMIT')
a = np.array(img.pixels[:], dtype=np.float32).reshape(N, N, 4)[::-1]
np.save("/tmp/skin_%s_pos.npy" % G, a)
# a mask of which texel belongs to which part
print("BAKED", G, float(a[..., 3].mean()))
