extends Node
## dev: aerial screenshots of the whole city (-- aerial), saved to $SHOT_DIR
func _ready() -> void:
	var dir := OS.get_environment("SHOT_DIR")
	if dir == "": dir = "/tmp"
	for i in 10: await get_tree().process_frame
	var cam := Camera3D.new()
	cam.far = 2000
	get_parent().add_child(cam)
	cam.current = true
	var views := [["a7_core_street", Vector3(-30, 1.7, 11.5), Vector3(10, 1.2, 11.0)],
		["a8_core_side", Vector3(0, 1.7, -40), Vector3(0, 1.0, -70)],
		["a1_overview", Vector3(0, 420, 420), Vector3(0, 0, -40)],
		["a2_north", Vector3(-60, 60, -110), Vector3(-60, 20, -230)],
		["a3_street", Vector3(-200, 2.0, 100), Vector3(-200, 4.0, 40)],
		["a4_azadi", Vector3(-280, 8, 0), Vector3(-345, 20, 0)],
		["a5_highway", Vector3(40, 6, 214), Vector3(150, 4, 220)],
		["a6_south", Vector3(150, 30, 190), Vector3(220, 0, 250)]]
	for v in views:
		cam.global_position = v[1]
		cam.look_at(v[2])
		for i in 20: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(dir + "/" + v[0] + ".png")
		print("aerial ", v[0], " prims=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	get_tree().quit()
