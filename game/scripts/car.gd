class_name Car
extends VehicleBody3D
## Drivable car built from a Kenney Car Kit model (CC0) on a VehicleBody3D.

const SCALE := 1.3
var model_name := "sedan"
var display_name := "ماشین"
var driver = null
var throttle := 0.0
var steer_in := 0.0
var handbrake := false
var max_engine := 3600.0
var max_steer := 0.55
var lights: Array = []
var last_speed := 0.0
var crash_count := 0
var is_school_car := false
var body_mesh: MeshInstance3D
var interior: Node3D
var doors := {}            # "door_l" / "door_r" -> pivot Node3D (GLB node or placeholder)
var door_placeholder := false
var door_anim_count := 0
var is_bike := false       # v0.5: a motorbike has no doors/cabin; the rider sits on top, visible
var steering_node: Node3D
var speed_label: Label3D
var v3_id := ""            # id of the Blender car (res://assets/v3/cars/<id>.glb) if one exists
var role := ""             # "", taxi, police, ambulance
var is_v3 := false
var paint_color := Color(0, 0, 0, 0)
var lightbar: Node3D
var _steer_base := Basis()
var fuel := 100.0           # v0.7: percent; refuel at the gas station (main._fuel_tick)
var _empty_warned := false
signal crashed(impact)

func setup(mname: String, dname := "ماشین", p_v3 := "", p_role := "", p_paint := Color(0, 0, 0, 0)) -> void:
	model_name = mname
	display_name = dname
	v3_id = p_v3
	role = p_role
	paint_color = p_paint

## Gives a Blender car its own body colour (material "paint").
static func recolor(root: Node, c: Color) -> void:
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i)
			if m is StandardMaterial3D and (m.resource_name == "paint" or m.resource_name.begins_with("paint")):
				var d := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
				d.albedo_color = c
				mi.set_surface_override_material(i, d)

func _ready() -> void:
	mass = 1150.0
	collision_layer = 1 | 4
	collision_mask = 1 | 2 | 4
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, 0.25, 0)
	angular_damp = 0.8
	linear_damp = 0.05
	contact_monitor = true
	max_contacts_reported = 4
	can_sleep = true
	var model: Node3D = AssetHook.instance("car", v3_id) if v3_id != "" else null
	var sc := SCALE
	var wrap := Node3D.new()      # Blender cars face -Z; the car body drives toward +Z
	wrap.name = "Model"
	if model == null:
		var scn: PackedScene = load("res://assets/cars/%s.glb" % model_name)
		model = scn.instantiate()
	else:
		sc = 1.0      # Blender cars are made at real scale
		is_v3 = true
		wrap.rotation.y = PI
	model.scale = Vector3.ONE * sc
	wrap.add_child(model)
	add_child(wrap)
	var wx := wrap.transform
	var body_aabb := AABB()
	var wheels := {}
	var glb_interior: Node3D = null
	for c in model.get_children():
		if c is MeshInstance3D or c is Node3D:
			var cn := str(c.name)
			if cn.begins_with("wheel"):
				wheels[cn] = c
			elif cn == "body" and c is MeshInstance3D:
				body_aabb = c.get_aabb()
				body_aabb.position += c.position
				body_aabb = wx * AABB(body_aabb.position * sc, body_aabb.size * sc)
				body_mesh = c
			elif cn in ["door_l", "door_r", "door_rl", "door_rr"]:
				doors[cn] = c
			elif cn == "interior":
				glb_interior = c
			elif cn == "steering_wheel":
				steering_node = c
				_steer_base = c.basis
			elif cn == "lightbar":
				lightbar = c
	if body_aabb.size == Vector3.ZERO:
		body_aabb = AABB(Vector3(-0.75, 0.2, -1.6) * sc, Vector3(1.5, 1.1, 3.2) * sc)
	if is_v3:
		interior = glb_interior
		if paint_color != Color(0, 0, 0, 0):
			recolor(model, paint_color)
	else:
		body_aabb = AABB(body_aabb.position * sc, body_aabb.size * sc)
		_build_interior(AABB(body_aabb.position / sc, body_aabb.size / sc))
	# collision from the body bounds
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(body_aabb.size.x, body_aabb.size.y * 0.8, body_aabb.size.z)
	cs.shape = bs
	cs.position = (body_aabb.position + body_aabb.size * 0.5) + Vector3(0, 0.08, 0)
	add_child(cs)
	# v0.10 exhaust smoke (graphics switch «ذرات»)
	_exhaust = Graphics.exhaust(self, Vector3(body_aabb.position.x + body_aabb.size.x * 0.28, body_aabb.position.y + 0.12, body_aabb.position.z - 0.05))
	var bike := wheels.size() == 2
	is_bike = bike
	if bike:
		mass = 260.0
		max_engine = 1100.0
	# wheels: move each visual wheel under a VehicleWheel3D (a bike gets two outrigger wheels
	# per visual wheel so the VehicleBody stays upright; the visual sits between them)
	for wn in wheels:
		var wm: Node3D = wheels[wn]
		var wpos: Vector3 = wx * (wm.position * sc)
		var offs := [0.0] if not bike else [-0.28, 0.28]
		for oi in offs.size():
			var w := VehicleWheel3D.new()
			w.position = wpos + Vector3(offs[oi], 0.12, 0)
			w.wheel_radius = 0.3 * SCALE
			if sc == 1.0 and wm is MeshInstance3D:
				w.wheel_radius = max(0.2, (wm as MeshInstance3D).get_aabb().size.y * 0.5)
			w.wheel_rest_length = 0.22
			w.suspension_travel = 0.25
			w.suspension_stiffness = 45.0
			w.suspension_max_force = 60000.0
			w.damping_compression = 2.2
			w.damping_relaxation = 2.8
			w.wheel_friction_slip = 2.6
			w.wheel_roll_influence = 0.05 if bike else 0.15
			# after the wrap, the model's front wheels sit at +Z
			var front: bool = wn.contains("front") or wn.ends_with("_fl") or wn.ends_with("_fr")
			w.use_as_steering = front
			w.use_as_traction = not front
			add_child(w)
			if oi == 0:
				model.remove_child(wm)
				wm.transform = Transform3D(wx.basis, Vector3(-offs[0], 0, 0))
				wm.scale = Vector3.ONE * sc
				w.add_child(wm)
	if not bike:
		_setup_doors(body_aabb, 1.0)
	# headlights (spot lights, only on while driven at night)
	for sx in [-0.45, 0.45]:
		var sl := SpotLight3D.new()
		sl.position = Vector3(sx, 0.6, body_aabb.end.z)
		sl.rotation_degrees = Vector3(-8, 180, 0)
		sl.spot_range = 22.0
		sl.spot_angle = 32.0
		sl.light_energy = 3.0
		sl.light_color = Color(1, 0.95, 0.85)
		sl.visible = false
		add_child(sl)
		lights.append(sl)
	body_entered.connect(_on_body_entered)

## Openable doors. A Blender car brings door_l / door_r (pivot on the hinge); the Kenney
## placeholders get a door panel that only shows while it swings (the painted door stays on the body).
func _setup_doors(aabb: AABB, sc: float) -> void:
	if doors.size() > 0:
		return
	door_placeholder = true
	var half_w := (aabb.size.x * 0.5) * sc + 0.02
	var door_m := Mat.col(Color(0.82, 0.82, 0.84), 0.35, 0.4)
	for side in ["door_l", "door_r"]:
		var sx := 1.0 if side == "door_l" else -1.0     # car's left = +X (faces +Z)
		var piv := Node3D.new()
		piv.name = side
		piv.position = Vector3(sx * half_w, 0.0, 0.55)
		add_child(piv)
		Mat.box(piv, Vector3(0.05, 0.55, 1.0), Vector3(0, 0.62, -0.5), door_m)
		Mat.box(piv, Vector3(0.04, 0.38, 0.85), Vector3(0, 1.08, -0.5), Mat.glass(Color(0.2, 0.25, 0.3, 0.6)))
		Mat.box(piv, Vector3(0.06, 0.03, 0.16), Vector3(sx * 0.03, 0.78, -0.85), Mat.col(Color(0.2, 0.2, 0.22), 0.3, 0.8))
		piv.visible = false
		doors[side] = piv

## Swings a door open (true) or shut (false). Returns the tween.
func swing_door(side: String, open: bool, dur := 0.35) -> Tween:
	if is_bike:
		return null
	var d: Node3D = doors.get(side, null)
	if d == null:
		return null
	door_anim_count += 1
	var ang := deg_to_rad(65.0 if side in ["door_rl", "door_rr"] else 68.0) * (-1.0 if side in ["door_l", "door_rl"] else 1.0)
	if door_placeholder:
		d.visible = true
	var tw := create_tween()
	tw.tween_property(d, "rotation:y", ang if open else 0.0, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT if open else Tween.EASE_IN)
	if not open and door_placeholder:
		tw.tween_callback(func(): d.visible = false)
	return tw

func door_world_pos(side := "door_l") -> Vector3:
	var sx := 1.0 if side in ["door_l", "door_rl"] else -1.0
	if is_bike:
		return global_transform * Vector3(sx * 0.85, 0.0, 0.0)
	var d: Node3D = doors.get(side, null)
	if is_v3 and d:
		# outside the open door: a step out from the hinge and half a door back
		var lp: Vector3 = to_local(d.global_position)
		return global_transform * Vector3(lp.x + sx * 0.75, 0.0, lp.z - 0.45)
	return global_transform * Vector3(sx * 1.6, 0.0, 0.1)

## First-person driving: hide the exterior shell, show a full cabin (dash, gauges, wheel,
## seats, door cards, mirror).
func _build_interior(aabb: AABB) -> void:
	interior = Node3D.new()
	add_child(interior)
	var dash_m := Mat.col(Color(0.08, 0.08, 0.09), 0.6)
	var trim := Mat.col(Color(0.28, 0.26, 0.25), 0.8)
	var seat_m := Mat.col(Color(0.18, 0.16, 0.15), 0.95)
	Mat.box(interior, Vector3(1.7, 0.3, 0.5), Vector3(0, 0.98, 1.0), dash_m)
	Mat.box(interior, Vector3(1.6, 0.04, 0.45), Vector3(0, 1.14, 0.95), Mat.col(Color(0.15, 0.13, 0.12), 0.9))
	Mat.box(interior, Vector3(1.7, 0.05, 1.3), Vector3(0, 0.8, 1.75), Mat.col(Color(0.55, 0.1, 0.1), 0.3, 0.3))
	for sx in [-0.82, 0.82]:
		var pil := Mat.box(interior, Vector3(0.07, 0.85, 0.07), Vector3(sx, 1.42, 0.95), dash_m)
		pil.rotation.x = -0.55
		# door cards with armrest + handle
		Mat.box(interior, Vector3(0.05, 0.5, 1.4), Vector3(sx * 0.86, 0.8, 0.1), trim)
		Mat.box(interior, Vector3(0.1, 0.05, 0.4), Vector3(sx * 0.8, 0.88, 0.15), seat_m)
	Mat.box(interior, Vector3(1.7, 0.06, 1.0), Vector3(0, 1.78, 0.2), Mat.col(Color(0.75, 0.72, 0.68), 0.9))
	# seats
	for sx in [0.36, -0.36]:
		Mat.box(interior, Vector3(0.5, 0.14, 0.55), Vector3(sx, 0.55, -0.05), seat_m)
		var back := Mat.box(interior, Vector3(0.5, 0.65, 0.12), Vector3(sx, 0.92, -0.38), seat_m)
		back.rotation.x = 0.18
		Mat.box(interior, Vector3(0.26, 0.18, 0.1), Vector3(sx, 1.36, -0.46), seat_m)
	Mat.box(interior, Vector3(0.22, 0.3, 0.7), Vector3(0, 0.62, 0.35), trim)        # centre console
	Mat.cyl(interior, 0.025, 0.03, 0.18, Vector3(0, 0.84, 0.45), Mat.col(Color(0.1, 0.1, 0.1), 0.4))   # gear stick
	Mat.box(interior, Vector3(1.2, 0.5, 0.06), Vector3(0, 0.95, -1.0), seat_m)    # rear bench back
	# rear-view mirror
	Mat.box(interior, Vector3(0.26, 0.07, 0.02), Vector3(0, 1.62, 0.78), Mat.col(Color(0.7, 0.75, 0.8), 0.05, 1.0))
	# steering wheel (turns with the steering)
	steering_node = Node3D.new()
	steering_node.position = Vector3(0.36, 1.02, 0.68)
	steering_node.rotation = Vector3(-0.5, 0, 0)
	interior.add_child(steering_node)
	var tm := TorusMesh.new()
	tm.inner_radius = 0.12
	tm.outer_radius = 0.15
	tm.rings = 20
	tm.ring_segments = 8
	var wheel := MeshInstance3D.new()
	wheel.mesh = tm
	wheel.material_override = dash_m
	wheel.rotation = Vector3(PI / 2, 0, 0)
	steering_node.add_child(wheel)
	Mat.box(steering_node, Vector3(0.24, 0.025, 0.02), Vector3(0, 0, 0), dash_m)
	var col_m := Mat.cyl(interior, 0.03, 0.03, 0.4, Vector3(0.36, 1.0, 0.85), dash_m)
	col_m.rotation.x = PI / 2 - 0.5
	# gauges
	for gx in [0.24, 0.46]:
		var g := Mat.cyl(interior, 0.07, 0.07, 0.01, Vector3(gx, 1.12, 0.76), Mat.col(Color(0.05, 0.06, 0.08), 0.3, 0, Color(0.9, 0.5, 0.2), 0.25), 16)
		g.rotation.x = PI / 2 - 0.35
	speed_label = Mat.label3d(interior, "۰", Vector3(0.35, 1.13, 0.745), 12, Color(1, 0.75, 0.4), PI, 2)
	speed_label.rotation.x = 0.35
	speed_label.pixel_size = 0.004
	# radio display
	Mat.box(interior, Vector3(0.2, 0.08, 0.02), Vector3(-0.05, 1.14, 0.76), Mat.col(Color(0.1, 0.3, 0.2), 0.3, 0, Color(0.2, 1.0, 0.5), 1.0))
	interior.visible = false

func set_interior_view(on: bool) -> void:
	if is_v3 or is_bike:
		return      # the Blender cabin is real: seen through the windows from the driver's seat
	if body_mesh:
		body_mesh.visible = not on
	for d in doors.values():
		if not door_placeholder:
			d.visible = not on
	if interior:
		interior.visible = on

func wheels_count() -> int:
	var n := 0
	for c in get_children():
		if c is VehicleWheel3D:
			n += 1
	return 2 if is_bike else n

func set_headlights(on: bool) -> void:
	for l in lights:
		l.visible = on

func speed_kmh() -> float:
	return linear_velocity.length() * 3.6

var _exhaust: CPUParticles3D

func _physics_process(delta: float) -> void:
	var fwd_speed := linear_velocity.dot(global_transform.basis.z)
	if _exhaust:
		_exhaust.emitting = (driver != null or absf(fwd_speed) > 1.0) and Graphics.on("particles")
	if driver != null:
		fuel = maxf(0.0, fuel - absf(fwd_speed) * delta * (0.004 if is_bike else 0.007))
		var t := throttle if fuel > 0.0 else minf(throttle, 0.0)
		if fuel <= 0.0 and not _empty_warned:
			_empty_warned = true
			GameState.toast.emit("بنزین تمام شد! ماشین را تا پمپ بنزین (انتهای شرقی خیابان) هل بده یا پیاده برو.")
		elif fuel > 0.0:
			_empty_warned = false
		# reverse when braking at (almost) standstill
		if t < 0.0 and fwd_speed > 1.0:
			engine_force = 0.0
			brake = 25.0 * -t
		else:
			brake = 0.0
			var ef := max_engine * t
			if fwd_speed > 22.0 and t > 0.0:
				ef *= 0.3
			if t < 0.0:
				ef *= 0.55
			engine_force = ef
		if handbrake:
			brake = 40.0
		var steer_lim: float = lerp(max_steer, 0.18, clamp(abs(fwd_speed) / 25.0, 0.0, 1.0))
		steering = move_toward(steering, -steer_in * steer_lim, 2.5 * delta)
	else:
		engine_force = 0.0
		steering = move_toward(steering, 0.0, delta)
		brake = 8.0
	if steering_node and is_v3:
		steering_node.basis = _steer_base * Basis(Vector3.UP, steering * (1.0 if wheels_count() == 2 else 2.2))
	elif steering_node and interior.visible:
		steering_node.rotation.z = -steering * 2.2
		if speed_label:
			speed_label.text = GameState.fa_num(int(speed_kmh()))
	var sp := linear_velocity.length()
	if last_speed - sp > 7.0:
		crash_count += 1
		crashed.emit(last_speed - sp)
	last_speed = sp
	# keep it on its wheels
	if global_transform.basis.y.y < 0.3 and sp < 2.0 and driver != null:
		var b := Basis(Vector3.UP, global_rotation.y)
		global_transform = Transform3D(b, global_position + Vector3(0, 1.0, 0))
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO

func _on_body_entered(_b: Node) -> void:
	pass

## Where a rider sits on a motorbike, in the bike's local space (rider's feet origin).
const BIKE_SEAT := Vector3(0.0, 0.3, -0.12)
