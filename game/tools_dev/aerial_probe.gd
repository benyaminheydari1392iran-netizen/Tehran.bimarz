extends Node
func _prims() -> int:
	for i in 6: await get_tree().process_frame
	return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
func _ready() -> void:
	for i in 10: await get_tree().process_frame
	var cam := Camera3D.new()
	cam.far = 1300
	get_parent().add_child(cam)
	cam.current = true
	cam.global_position = Vector3(-200, 2.0, 100)
	cam.look_at(Vector3(-200, 4.0, 40))
	var city: Node = get_parent().get_node("City")
	var base: int = await _prims()
	print("base ", base)
	var groups := {}
	for c in city.get_children():
		var k := str(c.name).get_slice("_", 0).left(12)
		if c is Node3D:
			if not groups.has(k): groups[k] = []
			groups[k].append(c)
	for k in groups:
		for c in groups[k]: c.visible = false
		var p: int = await _prims()
		for c in groups[k]: c.visible = true
		if base - p > 15000: print("group ", k, " n=", groups[k].size(), " saves ", base - p)
	for n in get_parent().get_children():
		if n is Node3D and n.name != "City":
			n.visible = false
			var p: int = await _prims()
			n.visible = true
			if base - p > 15000: print("main child ", n.name, " saves ", base - p)
	get_tree().quit()
