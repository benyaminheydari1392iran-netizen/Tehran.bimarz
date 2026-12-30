extends SceneTree
# xvfb-run godot --rendering-driver opengl3 -s tools_dev/anim_shots.gd -- <out_dir>
var out := "/tmp/anim"
func _init():
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: out = a[0]
	DirAccess.make_dir_recursive_absolute(out)
	call_deferred("_go")
func _go():
	var w := Node3D.new(); root.add_child(w)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.75, 0.8, 0.85)
	env.environment.ambient_light_color = Color(0.6, 0.6, 0.65); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	w.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-40, 30, 0); w.add_child(sun)
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(20, 20); fl.mesh = pm; w.add_child(fl)
	var cam := Camera3D.new(); w.add_child(cam)
	var hs := []
	for i in 2:
		var h = load("res://scripts/humanoid.gd").new()
		h.gender = "m" if i == 0 else "f"
		w.add_child(h)
		var rng := RandomNumberGenerator.new(); rng.seed = 5 + i
		var lk: Dictionary = load("res://scripts/humanoid.gd").random_look(rng, 0.0 if i == 0 else 1.0)
		h.apply_appearance(lk)
		h.position = Vector3(-0.6 + 1.2 * i, 0, 0)
		h.rotation.y = PI / 2
		hs.append(h)
	cam.position = Vector3(0, 0.95, 2.9); cam.fov = 50; cam.look_at(Vector3(0, 0.9, 0))
	for st in [["idle", 0.0], ["walk", 1.6], ["run", 5.5], ["fall", 0.0], ["talk", 0.0], ["sit", 0.0]]:
		for h in hs:
			h.walk_speed = st[1]; h.airborne = st[0] == "fall"; h.talking = st[0] == "talk"; h.sitting = st[0] == "sit"
		for k in 4:
			await process_frame
		for h in hs:
			h._anim.play(h._anim.current_animation, 0.0)
		var n := 6 if st[0] in ["walk", "run"] else 2
		for f in n:
			var L: float = hs[0]._anim.current_animation_length
			for h in hs:
				h._anim.seek(L * f / n, true)
			await process_frame
			await process_frame
			root.get_viewport().get_texture().get_image().save_png("%s/%s_%d.png" % [out, st[0], f])
	quit()
