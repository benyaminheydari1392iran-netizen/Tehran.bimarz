extends Node
func _tris(m: Mesh) -> int:
	var t := 0
	if m == null: return 0
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s)
		var idx = a[Mesh.ARRAY_INDEX]
		if idx != null and idx.size() > 0: t += idx.size() / 3
		else: t += (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return t
func _ready() -> void:
	for i in 5: await get_tree().process_frame
	var city = get_parent().get_node("City")
	var rep := {}
	var stack: Array = [city]
	while stack.size() > 0:
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		var key := ""
		var t := 0
		var path := str(city.get_path_to(n))
		var top := path.split("/")[0]
		if n is MeshInstance3D:
			t = _tris((n as MeshInstance3D).mesh); key = "MI " + top.left(24) + " vr=" + str(int((n as MeshInstance3D).visibility_range_end))
		elif n is MultiMeshInstance3D:
			var mm := (n as MultiMeshInstance3D).multimesh
			t = _tris(mm.mesh) * mm.instance_count; key = "MM " + top.left(24) + " vr=" + str(int((n as MultiMeshInstance3D).visibility_range_end))
		if t > 0:
			rep[key] = rep.get(key, 0) + t
	var bym := {}
	stack = [city]
	while stack.size() > 0:
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is MeshInstance3D and (n as MeshInstance3D).mesh:
			var me := (n as MeshInstance3D).mesh
			var k2 := "%s | %s | %s" % [me.resource_path, n.name, str(me.get_aabb().size)]
			if not bym.has(k2): bym[k2] = [_tris(me), 0]
			bym[k2][1] += 1
	var k3 := bym.keys(); k3.sort_custom(func(a, b): return bym[a][0] * bym[a][1] > bym[b][0] * bym[b][1])
	for k in k3.slice(0, 25): print("M ", bym[k][0], " x", bym[k][1], "  ", k)
	var ks := rep.keys(); ks.sort_custom(func(a, b): return rep[a] > rep[b])
	for k in ks.slice(0, 30): print(rep[k], "  ", k)
	get_tree().quit()
