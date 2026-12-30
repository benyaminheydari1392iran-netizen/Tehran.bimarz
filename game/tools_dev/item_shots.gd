extends Node3D
func _ready():
	call_deferred("_go")
func _go():
	var w := Node3D.new(); add_child(w)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.8, 0.82, 0.85)
	env.environment.ambient_light_color = Color(0.7, 0.7, 0.72); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	w.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, 30, 0); w.add_child(sun)
	var ids := ["toop", "aroosak", "mashin", "powerbank", "lamp", "saffron", "carpet", "copper", "china", "fabric", "kotob", "divan", "daftar", "jamedadi", "gol", "seke", "eynak", "katani", "medkit", "painkiller", "shirini", "ajil", "gaz", "sohan", "khorma", "nabat", "anar", "kaik", "beans", "puff"]
	for i in ids.size():
		var it: Node3D = Items.make(ids[i])
		w.add_child(it)
		it.position = Vector3((i % 6) * 0.35 - 0.9, 0, (i / 6) * 0.35 - 0.7)
	var cam := Camera3D.new(); w.add_child(cam)
	cam.position = Vector3(0, 1.3, 1.1); cam.look_at(Vector3(0, 0, -0.05))
	for k in 6: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/items.png")
	get_tree().quit()
