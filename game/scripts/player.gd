class_name Player
extends CharacterBody3D
## Player: walking, jumping, 1st/3rd-person camera, entering cars.

## v0.5: speeds matched to the animation clips (walk clip ~1.35 m/s, run clip ~4.3 m/s) so the
## feet no longer slide or cycle at double speed; the clips are scaled only a little around them.
const WALK := 2.0
const RUN := 5.8
const JUMP := 4.6
var gravity := 9.8

var model: Humanoid
var body_scale := 1.0           # v0.6: children are smaller (School age 6..18)
var cam_yaw_node: Node3D
var cam_pitch_node: Node3D
var spring: SpringArm3D
var camera: Camera3D
var first_person := false
var yaw := 0.0
var pitch := -0.25
var move_input := Vector2.ZERO      # from joystick (x right, y forward)
var run_held := false          # legacy (kept for saves/tests)
var sprint := false            # v0.4: run toggle from the touch button
var running_now := false
var _idle_t := 0.0
var vehicle: Car = null
var cam_moved_total := 0.0
var walked_total := 0.0
var frozen := false
var creation_view := false
var _last_floor_vel := 0.0
# v3: item in hand, sitting, aiming
var held_node: Node3D = null
var held_id := ""
var aiming := false
var sit_prop = null
var busy := false              # playing an eat / swing animation
var _recoil := 0.0
var _grip := Vector3.ZERO
signal entered_vehicle(car)
signal exited_vehicle(car)
signal injured(amount)

var _air_t := 0.0

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 | 4
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.33
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)
	model = Humanoid.new()
	add_child(model)
	model.apply_appearance(GameState.appearance)
	cam_yaw_node = Node3D.new()
	cam_yaw_node.top_level = true
	add_child(cam_yaw_node)
	cam_pitch_node = Node3D.new()
	cam_yaw_node.add_child(cam_pitch_node)
	spring = SpringArm3D.new()
	spring.spring_length = 3.6
	spring.margin = 0.2
	spring.collision_mask = 1
	var sh := SphereShape3D.new()
	sh.radius = 0.2
	spring.shape = sh
	cam_pitch_node.add_child(spring)
	camera = Camera3D.new()
	camera.fov = 70.0
	camera.near = 0.08
	camera.far = 1300.0
	spring.add_child(camera)
	camera.current = true
	floor_snap_length = 0.3
	floor_max_angle = deg_to_rad(50)

# ------------------------------------------------------------ hand items
## Puts a real 3D object in the right hand (raises the arm into the item's pose).
func hold(id: String) -> void:
	if held_id == id and held_node:
		return
	drop_held(false)
	if id == "":
		return
	held_id = id
	held_node = Items.make(id)
	held_node.top_level = true
	add_child(held_node)
	held_node.global_transform = Transform3D()
	var gp := AssetHook.find(held_node, "grip")
	_grip = held_node.to_local(gp.global_position) if gp else Vector3.ZERO
	model.set_arm_pose(str(Items.def(id).get("pose", "hold")), true, 0.3)
	_place_held()

func drop_held(animate := true) -> void:
	if held_node:
		held_node.queue_free()
	held_node = null
	held_id = ""
	aiming = false
	if model and model.arm:
		model.set_arm_pose("", false, 0.25 if animate else 0.01)

func _place_held() -> void:
	if held_node == null:
		return
	var h := model.get_hand()
	if h == null:
		held_node.global_position = global_position + Vector3(0, 1.0, 0)
		return
	var xf: Array = Items.hold_xform(held_id)
	var mb := model.global_transform.basis.orthonormalized()
	var b: Basis = mb * (xf[1] as Basis)
	if aiming and Items.is_gun(held_id):
		# point the barrel (-Z) exactly where the camera looks
		var fwd := -camera.global_transform.basis.z
		b = Basis.looking_at(fwd, Vector3.UP)
	b = b * Basis(Vector3.RIGHT, _recoil * 0.6)
	held_node.global_transform = Transform3D(b, h.global_position + mb * (xf[0] as Vector3)) * Transform3D(Basis(), -_grip)

func _process(_delta: float) -> void:
	_recoil = move_toward(_recoil, 0.0, _delta * 2.5)
	_place_held()

func kick(amount: float) -> void:
	_recoil = min(_recoil + amount, 0.5)
	pitch = clamp(pitch + amount * 0.25, -1.3, 0.9)

func set_aim(on: bool) -> void:
	aiming = on
	if model.arm:
		model.get_arm().pose = "aim" if on else str(Items.def(held_id).get("pose", "hold"))

# ------------------------------------------------------------ sitting
func sit(prop, at: Vector3, face_yaw: float) -> void:
	sit_prop = prop
	frozen = true
	velocity = Vector3.ZERO
	global_position = at
	model.rotation.y = face_yaw
	model.sitting = true
	yaw = face_yaw + PI

func stand_up() -> void:
	if sit_prop == null:
		return
	var p = sit_prop
	sit_prop = null
	frozen = false
	model.sitting = false
	if p is Node3D and (p as Node3D).has_meta("stand_to"):
		# e.g. a school bench: step out sideways into the aisle instead of into the desk
		global_position = (p as Node3D).to_global(p.get_meta("stand_to")) + Vector3(0, 0.05, 0)
		return
	global_position += Vector3(sin(model.rotation.y), 0, cos(model.rotation.y)) * 0.5 + Vector3(0, 0.05, 0)

func toggle_camera() -> void:
	first_person = not first_person
	model.set_head_visible(not first_person or vehicle != null)

## v0.4: RUN toggle. Stays on while moving; turns itself off after 3 s standing still.
func set_sprint(on: bool) -> void:
	sprint = on
	_idle_t = 0.0

func add_look(d: Vector2) -> void:
	yaw -= d.x * 0.006
	pitch = clamp(pitch - d.y * 0.005, -1.3, 0.9)
	cam_moved_total += d.length()

func _physics_process(delta: float) -> void:
	if vehicle != null:
		global_position = vehicle.global_position + Vector3(0, 0.3, 0)
		velocity = Vector3.ZERO
		if vehicle.is_bike:
			model.global_transform = vehicle.global_transform * Transform3D(Basis(), Car.BIKE_SEAT)
			model.set_head_visible(not first_person)
		_update_vehicle_camera(delta)
		return
	if sit_prop != null:
		velocity = Vector3.ZERO
		_update_walk_camera(delta)
		return
	var inp := move_input
	var kb := Input.get_vector("move_left", "move_right", "move_back", "move_fwd")
	if kb.length() > 0.05:
		inp = kb
	if frozen or GameState.ui_blocking:
		inp = Vector2.ZERO
	var basis_yaw := Basis(Vector3.UP, yaw)
	var fwd := -basis_yaw.z
	var right := basis_yaw.x
	var dir := (fwd * inp.y + right * inp.x)
	var mag: float = min(dir.length(), 1.0)
	if dir.length() > 0.01:
		dir = dir.normalized()
	# v0.4: full joystick = walk; RUN button toggles sprint (keyboard: hold Shift).
	# Before this the joystick at full tilt already ran, so the RUN button seemed to do nothing.
	if mag < 0.1:
		_idle_t += delta
		if _idle_t > 3.0:
			sprint = false
	else:
		_idle_t = 0.0
	if GameState.energy < 3.0:
		sprint = false
	var running := (sprint or run_held or Input.is_action_pressed("run")) and mag > 0.1 and GameState.energy >= 3.0
	running_now = running
	var spd := (RUN * (1.12 if GameState.count("katani") > 0 else 1.0) if running else WALK) * mag
	var target := dir * spd
	var accel := 14.0 if is_on_floor() else 3.0
	velocity.x = move_toward(velocity.x, target.x, accel * delta * 6.0)
	velocity.z = move_toward(velocity.z, target.z, accel * delta * 6.0)
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		if _last_floor_vel < -13.0:
			injured.emit(int((-_last_floor_vel - 12.0) * 12.0))
		if Input.is_action_just_pressed("jump") and not frozen and not GameState.ui_blocking:
			velocity.y = JUMP
	_last_floor_vel = velocity.y
	move_and_slide()
	# step up kerbs / small ledges (sidewalks are 15 cm high)
	if is_on_wall() and mag > 0.1 and velocity.y <= 0.1:
		var up := Vector3(0, 0.32, 0)
		if not test_move(global_transform, up):
			var t2 := global_transform.translated(up)
			if not test_move(t2, dir * 0.35):
				global_position += up + dir * 0.12
	var hs := Vector2(velocity.x, velocity.z).length()
	walked_total += hs * delta
	model.walk_speed = hs
	_air_t = 0.0 if is_on_floor() else _air_t + delta
	model.airborne = _air_t > 0.28
	if first_person or aiming:
		model.rotation.y = lerp_angle(model.rotation.y, yaw + PI, 0.5 if aiming else 1.0)
	elif hs > 0.3:
		var target_rot := atan2(velocity.x, velocity.z)
		model.rotation.y = lerp_angle(model.rotation.y, target_rot, 12.0 * delta)
	_update_walk_camera(delta)
	if global_position.y < -20.0:
		global_position = Vector3(-60, 1, 16)

## v0.6: height grows with age: ~1.15 m at 6, adult size at 18.
func apply_age(age: int) -> void:
	body_scale = 1.0 if age > 18 else lerpf(0.68, 1.0, clampf((age - 6) / 12.0, 0.0, 1.0))
	model.scale = Vector3.ONE * body_scale

func _update_walk_camera(_delta: float) -> void:
	var head_h := (1.62 if not first_person else 1.68) * body_scale
	cam_yaw_node.global_position = global_position + Vector3(0, head_h, 0)
	cam_yaw_node.rotation = Vector3(0, yaw, 0)
	cam_pitch_node.rotation = Vector3(pitch, 0, 0)
	if creation_view:
		spring.spring_length = 2.4
		spring.position = Vector3(0.75, -0.4, 0)
		camera.position = Vector3.ZERO
		return
	if first_person:
		spring.spring_length = 0.0
		spring.position = Vector3(0, 0, -0.12)
		model.set_head_visible(false)
		camera.fov = lerp(camera.fov, 50.0 if aiming else 70.0, 0.25)
	elif aiming:
		spring.spring_length = lerp(spring.spring_length, 1.5, 0.3)
		spring.position = Vector3(0.6, 0.05, 0)
		camera.fov = lerp(camera.fov, 50.0, 0.25)
		model.set_head_visible(true)
	else:
		camera.fov = lerp(camera.fov, 70.0, 0.25)
		spring.spring_length = 3.4
		spring.position = Vector3(0.45, 0.1, 0)
		model.set_head_visible(true)

func _update_vehicle_camera(delta: float) -> void:
	var car := vehicle
	var car_yaw := car.global_rotation.y
	car.set_interior_view(first_person)
	if first_person:
		var seat := car.global_transform * (Vector3(0.0, 1.5, 0.05) if car.is_bike else Vector3(0.32, 1.28, 0.05))
		cam_yaw_node.global_position = seat
		cam_yaw_node.rotation = Vector3(0, car_yaw + PI + clamp(yaw, -1.5, 1.5), 0)
		cam_pitch_node.rotation = Vector3(clamp(pitch, -0.6, 0.4) * 0.5, 0, 0)
		spring.spring_length = 0.0
		spring.position = Vector3.ZERO
		yaw = lerp(yaw, 0.0, 1.5 * delta)
	else:
		cam_yaw_node.global_position = car.global_position + Vector3(0, 1.6, 0)
		var desired := car_yaw + PI + yaw
		cam_yaw_node.rotation.y = lerp_angle(cam_yaw_node.rotation.y, desired, 4.0 * delta)
		cam_pitch_node.rotation = Vector3(-0.22 + pitch * 0.3, 0, 0)
		spring.spring_length = 6.5
		spring.position = Vector3.ZERO
		if car.speed_kmh() > 8.0:
			yaw = lerp(yaw, 0.0, 1.2 * delta)

func enter_vehicle(car: Car) -> void:
	if car.driver != null:
		return
	vehicle = car
	car.driver = self
	stand_up()
	drop_held(false)
	# v0.5: on a motorbike the rider stays visible, seated astride; a car hides him in the cabin
	model.visible = car.is_bike
	model.driving = car.is_bike
	for c in get_children():
		if c is CollisionShape3D:
			c.disabled = true
	yaw = 0.0
	pitch = -0.1
	spring.add_excluded_object(car.get_rid())
	GameState.in_vehicle = car
	entered_vehicle.emit(car)

func exit_vehicle() -> void:
	if vehicle == null:
		return
	var car := vehicle
	car.driver = null
	car.throttle = 0.0
	car.steer_in = 0.0
	car.set_headlights(false)
	car.set_interior_view(false)
	spring.remove_excluded_object(car.get_rid())
	vehicle = null
	GameState.in_vehicle = null
	# step out on the driver's (left) side, fall back to the other side
	var side := car.global_transform.basis.x.normalized()
	var p := car.global_position + side * (0.9 if car.is_bike else 1.8) + Vector3(0, 0.3, 0)
	global_position = p
	velocity = Vector3.ZERO
	for c in get_children():
		if c is CollisionShape3D:
			c.disabled = false
	model.visible = true
	model.driving = false
	model.position = Vector3.ZERO
	model.rotation = Vector3(0, car.global_rotation.y, 0)
	yaw = car.global_rotation.y + PI
	exited_vehicle.emit(car)

func teleport(p: Vector3, face_yaw := 0.0) -> void:
	if vehicle:
		exit_vehicle()
	if sit_prop != null:
		sit_prop = null
		frozen = false
		model.sitting = false
	global_position = p
	velocity = Vector3.ZERO
	yaw = face_yaw + PI
	model.rotation.y = face_yaw
