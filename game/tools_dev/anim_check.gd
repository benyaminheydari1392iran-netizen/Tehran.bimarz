extends SceneTree
func oldwalk(t):
	var ph = t * TAU
	var sw = sin(ph)
	var p = {}
	p["thigh_l"] = AnimLib.R("x", -24 * sw - 2)
	var kl = pow(max(0.0, sin(ph + 1.9)), 1.5)
	p["calf_l"] = AnimLib.R("x", 55 * kl + 4)
	p["upperarm_l"] = AnimLib.R("x", 18 * sw) * AnimLib.R("y", 40)
	p["_loc"] = {"pelvis": Vector3(0, 0, -0.025 * abs(cos(ph)))}
	return p
func _init():
	var sc: Node = (load("res://assets/chars/char_male.glb") as PackedScene).instantiate()
	var sk: Skeleton3D = sc.find_children("*", "Skeleton3D", true, false)[0]
	var ap: AnimationPlayer = sc.find_children("*", "AnimationPlayer", true, false)[0]
	var b = AnimLib.new()
	b.setup(sk, false)
	var a = b.build("w", 30, oldwalk, true)
	var o = ap.get_animation("walk")
	for nm in ["thigh_l", "calf_l", "upperarm_l"]:
		var ti = a.find_track(NodePath("Armature/Skeleton3D:" + nm), Animation.TYPE_ROTATION_3D)
		var to = o.find_track(NodePath("Armature/Skeleton3D:" + nm), Animation.TYPE_ROTATION_3D)
		for f in [0, 7]:
			print(nm, " f", f, " new ", a.rotation_track_interpolate(ti, f / 30.0), " old ", o.rotation_track_interpolate(to, f / 30.0))
	# full lib build timing
	var t0 = Time.get_ticks_usec()
	var b2 = AnimLib.new(); b2.setup(sk, false)
	for nm in b2.ACTIONS():
		b2.build(nm[0], nm[1], nm[2], nm[3])
	print("build all usec ", Time.get_ticks_usec() - t0)
	quit()
