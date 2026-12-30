extends SceneTree
func _init():
	for k in ["facade_romi_win", "facade_romi_balc", "facade_brick_win2", "facade_modern_win", "facade_modern_wide", "facade_romi_stair"]:
		var p := "res://assets/v3/buildings/%s.glb" % k
		if not ResourceLoader.exists(p):
			print("missing ", k); continue
		var inst: Node = (load(p) as PackedScene).instantiate()
		for c in inst.find_children("*", "MeshInstance3D", true, false):
			var m: Mesh = c.mesh
			print(k, " node xform ", c.transform.origin, " surfaces ", m.get_surface_count())
			for s in m.get_surface_count():
				var mat := m.surface_get_material(s)
				var arr := m.surface_get_arrays(s)
				var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var aabb := AABB(v[0], Vector3.ZERO)
				for q in v: aabb = aabb.expand(q)
				var tx = (mat as BaseMaterial3D).albedo_texture.resource_path.get_file() if mat is BaseMaterial3D and mat.albedo_texture else ""
				print("  s", s, " ", mat.resource_name if mat else "-", " ", tx, " verts ", v.size(), " aabb ", aabb)
	quit()
