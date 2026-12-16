extends SceneTree
# xvfb-run godot --path . --script res://tools_dev/preview.gd -- <out.png> <anim> <cam>
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "/tmp/prev.png"
	var anim: String = args[1] if args.size() > 1 else "idle"
	var cam_mode: String = args[2] if args.size() > 2 else "full"
	var root3 := Node3D.new()
	get_root().add_child(root3)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	var e: Environment = env.environment
	var sky := Sky.new()
	var pm2 := PanoramaSkyMaterial.new()
	pm2.panorama = load("res://assets/sky/sky.hdr")
	sky.sky_material = pm2
	e.sky = sky
	e.background_mode = Environment.BG_SKY
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.9
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 0.8
	root3.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 35, 0)
	sun.light_energy = 1.25
	sun.light_color = Color(1.0, 0.96, 0.9)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 20
	root3.add_child(sun)
	var floor := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(20, 20); floor.mesh = pm
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.42, 0.42, 0.44); fm.roughness = 0.9; floor.material_override = fm
	root3.add_child(floor)
	var looks := [
		{"gender": "m", "skin": 1, "hair_style": 0, "beard": 1, "top": "tshirt", "shirt": "3f6b4a", "bottom": "jeans", "pants": "2a3550", "shoes": "sneakers"},
		{"gender": "m", "skin": 3, "hair_style": 3, "beard": 4, "top": "shirt", "shirt": "f2f2f2", "jacket": "jacket", "bottom": "pants", "pants": "1a1a1e", "shoes": "formal", "hat": ""},
		{"gender": "m", "skin": 2, "hair_style": 2, "beard": 2, "top": "hoodie", "shirt": "7a2f2f", "bottom": "jeans", "pants": "3c4660", "shoes": "boots", "hat": "cap"},
		{"gender": "f", "skin": 0, "hair_style": 0, "headwear": "rousari", "scarf_col": "a0525a", "top": "shirt", "jacket": "manteau", "jacket_col": "2a3a5a", "bottom": "jeans", "pants": "1a1a1e", "shoes": "sneakers"},
		{"gender": "f", "skin": 1, "hair_style": 0, "headwear": "chador", "bottom": "pants", "shoes": "formal"},
		{"gender": "f", "skin": 2, "hair_style": 0, "headwear": "", "top": "sweater", "shirt": "c9b48a", "bottom": "jeans", "pants": "3c4660", "shoes": "boots"},
		{"gender": "f", "skin": 4, "hair_style": 1, "headwear": "maghnae", "scarf_col": "15151a", "top": "tshirt", "jacket": "puffer", "jacket_col": "6b5040", "bottom": "pants", "shoes": "sneakers"},
		{"gender": "m", "skin": 0, "hair_style": 1, "beard": 0, "top": "sweater", "shirt": "2f4f7a", "jacket": "puffer", "bottom": "pants", "pants": "6b5a44", "shoes": "sneakers", "hat": "beanie"},
	]
	var hs := []
	for i in looks.size():
		var h := Humanoid.new()
		root3.add_child(h)
		h.apply_appearance(looks[i])
		h.position = Vector3((i - 3.5) * 0.9, 0, 0)
		if anim == "walk": h.walk_speed = 1.4
		elif anim == "run": h.walk_speed = 5.0
		elif anim == "sit": h.sitting = true
		elif anim == "talk": h.talking = true
		elif anim == "wave": h.wave = true
		elif anim == "drive": h.driving = true
		hs.append(h)
	var cam := Camera3D.new()
	root3.add_child(cam)
	await process_frame
	if cam_mode == "full":
		cam.fov = 50; cam.position = Vector3(0, 1.0, 4.4); cam.look_at(Vector3(0, 0.9, 0))
	elif cam_mode == "side":
		for h in hs: h.rotation.y = PI / 2
		cam.fov = 50; cam.position = Vector3(0, 1.0, 4.4); cam.look_at(Vector3(0, 0.9, 0))
	elif cam_mode == "faces":
		cam.fov = 34
		cam.position = Vector3(0, 1.62, 3.2); cam.look_at(Vector3(0, 1.55, 0))
	elif cam_mode.begins_with("face"):
		var i := int(cam_mode.substr(4))
		cam.fov = 22
		cam.position = Vector3((i - 3.5) * 0.9 + 0.35, 1.62, 1.1); cam.look_at(Vector3((i - 3.5) * 0.9, 1.58, 0))
	elif cam_mode == "back":
		for h in hs: h.rotation.y = PI
		cam.fov = 50; cam.position = Vector3(0, 1.0, 4.4); cam.look_at(Vector3(0, 0.9, 0))
	cam.current = true
	for i in 40:
		await process_frame
	var tris := []
	for h in hs: tris.append(h.visible_triangles())
	print("TRIS ", tris)
	var img := get_root().get_texture().get_image()
	img.save_png(out)
	quit()
