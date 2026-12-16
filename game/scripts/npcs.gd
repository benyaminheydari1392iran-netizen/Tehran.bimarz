class_name NPCs
extends Node3D
## Pedestrians on sidewalks, police officers, and AI traffic following lane loops.
## v3: drivers visible in every traffic car, police car + ambulance roles with flashing light
## bars, traffic lights obeyed, people react to gunshots (run away), knocked-down people get
## back up (never gory), police chase a wanted player.

var walkers: Array = []   # {h, loop, seg, t, speed, dir, pause, flee, knock}
var cars: Array = []      # {b, loop, seg, t, speed, cur, model, role, bar}
var police: Array = []    # {h, home, knock, chase}
var rng := RandomNumberGenerator.new()
## Traffic car types: [v3 id (GLB name in res://assets/v3/cars/), Kenney placeholder, role]
const CAR_TYPES := [
	["pars_no", "sedan", ""], ["taxi", "taxi", "taxi"], ["parandeh", "hatchback-sports", ""],
	["lander", "suv", ""], ["police", "police", "police"], ["saman", "sedan-sports", ""],
	["vanti", "van", ""], ["ambulance", "ambulance", "ambulance"], ["paykanak", "delivery", ""],
	["hodai", "suv-luxury", ""], ["donya", "sedan", ""], ["mersedeh", "sedan-sports", ""],
	["bus", "van", "bus"], ["taxi", "taxi", "taxi"], ["beemer", "sedan-sports", ""], ["motor", "sedan", "bike"],
]
const PAINTS := [Color("#DCDEE2"), Color("#2C6FB5"), Color("#B9C0C6"), Color("#E8E6E0"), Color("#1E2A33"), Color("#7A1E1E"), Color("#3D5A3A")]
const CAR_MODELS := ["sedan", "taxi", "suv", "hatchback-sports", "van", "police", "sedan-sports", "delivery"]
var hit_cooldown := 0.0
var city: City
var _bar_t := 0.0
signal player_hit(dmg)

var extras: Array = []
const STREET_JOBS := ["courier", "construction", "mechanic", "soldier", "bankclerk", "teacher", "security", "paramedic", "chef", "firefighter", "nurse"]

func _extra(look: Dictionary, pos: Vector3, yaw: float, mode: String) -> Humanoid:
	var h := Humanoid.new()
	add_child(h)
	h.apply_appearance(look)
	h.position = pos
	h.rotation.y = yaw
	match mode:
		"sit": h.sitting = true
		"talk": h.talking = true
		"wave": h.wave = true
	extras.append(h)
	return h

func spawn(p_city: City, n_walk := 14, n_cars := 10) -> void:
	city = p_city
	rng.seed = 77
	var S := City.SLAB
	_extra(Humanoid.random_look(rng, 1.0), Vector3(-63.5, S, 8.45), 0.0, "sit")
	_extra(Humanoid.random_look(rng, 0.0), Vector3(-53.0, S, 8.45), 0.0, "sit")
	var cop := _extra(Wardrobe.role_look("police", rng), Vector3(-47.0, S, 14.2), -2.4, "talk")
	cop.set_meta("role", "police")
	police.append({"h": cop, "home": cop.position, "home_yaw": cop.rotation.y, "chase": false})
	var cop2 := _extra(Wardrobe.role_look("police", rng), Vector3(30.0 + 6.5, S, -40.0), PI / 2, "idle")
	cop2.set_meta("role", "police")
	police.append({"h": cop2, "home": cop2.position, "home_yaw": cop2.rotation.y, "chase": false})
	_extra(Wardrobe.role_look("shopkeeper", rng), Vector3(-45.5, S, 6.7), 0.0, "idle")
	# traffic officer on the corner of the main crossing, a security guard by the bank ATM
	var tr := _extra(Wardrobe.role_look("traffic", rng), Vector3(-26.0, S, 9.2), 0.6, "wave")
	tr.set_meta("role", "police")
	_extra(Wardrobe.role_look("security", rng), Vector3(-41.2, S, 10.6), PI, "idle")
	if city.points.has("hospital"):
		var hp: Vector3 = city.points["hospital"]
		_extra(Wardrobe.role_look("doctor", rng), hp + Vector3(2.2, -0.1, 1.0), PI, "talk")
	for i in n_walk:
		var loop: Array = city.sidewalk_loops[rng.randi() % city.sidewalk_loops.size()]
		var h := Humanoid.new()
		h.detail = false
		add_child(h)
		# every third pedestrian is on the way to / from work in a job uniform
		if i % 3 == 1:
			h.apply_appearance(Wardrobe.role_look(STREET_JOBS[(i / 3) % STREET_JOBS.size()], rng))
		else:
			h.apply_appearance(Humanoid.random_look(rng))
		var seg := rng.randi() % 4
		var dirn := 1 if rng.randf() < 0.5 else -1
		walkers.append({"h": h, "loop": loop, "seg": seg, "t": rng.randf(), "speed": rng.randf_range(1.1, 1.6), "dir": dirn, "pause": 0.0, "flee": 0.0})
	for i in n_cars:
		var loop: Array = city.traffic_loops[i % city.traffic_loops.size()]
		var ct: Array = CAR_TYPES[i % CAR_TYPES.size()]
		var body := AnimatableBody3D.new()
		body.sync_to_physics = false
		body.collision_layer = 1
		body.collision_mask = 0
		var m: Node3D = AssetHook.instance("car", ct[0])
		var v3 := m != null
		var body_len := 3.6
		var sw := Vector3(0.36, 0.91, 0.1)
		if v3:
			m.rotation.y = PI      # Blender cars face -Z, traffic drives toward +Z
			if ct[2] == "":
				Car.recolor(m, PAINTS[i % PAINTS.size()])
			var bm := m.get_node_or_null("body") as MeshInstance3D
			if bm:
				body_len = bm.get_aabb().size.z
			var swn := m.get_node_or_null("steering_wheel") as Node3D
			if swn:
				sw = Vector3(-swn.position.x, swn.position.y, -swn.position.z)
		if m == null:
			var scn: PackedScene = load("res://assets/cars/%s.glb" % ct[1])
			m = scn.instantiate()
			m.scale = Vector3.ONE * Car.SCALE
		body.add_child(m)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(1.9 if ct[2] != "bike" else 0.8, 1.3, body_len)
		cs.shape = bs
		cs.position.y = 0.85
		body.add_child(cs)
		add_child(body)
		# visible driver (sits on the left seat; cars drive on the right in Iran)
		var drv := Humanoid.new()
		drv.detail = false
		drv.driving = true
		drv.position = Vector3(sw.x, sw.y - 0.79, sw.z - 0.05) if v3 and ct[2] != "bike" else Vector3(0.36, 0.12, 0.05)
		if ct[2] == "bike":
			drv.position = Vector3(0, 0.3, -0.1)
		body.add_child(drv)
		var role: String = ct[2]
		var look: Dictionary
		match role:
			"police": look = Wardrobe.role_look("police", rng)
			"ambulance": look = Wardrobe.role_look("nurse", rng)
			"taxi", "bus": look = Wardrobe.role_look("driver", rng)
			_: look = Humanoid.random_look(rng, 0.3)
		drv.apply_appearance(look)
		drv.set_lod(70.0)
		var bar: Array = []
		if role == "police" or role == "ambulance":
			var lb: Node3D = m.get_node_or_null("lightbar") as Node3D if v3 else null
			bar = [lb] if lb else _light_bar(body, role)
		var seg := i % 4
		cars.append({"b": body, "loop": loop, "seg": seg, "t": float(i) / n_cars, "speed": rng.randf_range(8.0, 11.0), "cur": 0.0,
			"role": role, "bar": bar, "driver": drv, "model": ct[0]})

func _light_bar(body: Node3D, role: String) -> Array:
	var y := 2.05 if role == "ambulance" else 1.62
	var z := 0.6 if role == "ambulance" else -0.1
	var c1 := Color(0.1, 0.3, 1.0) if role == "police" else Color(1.0, 0.1, 0.1)
	var c2 := Color(1.0, 0.1, 0.1) if role == "police" else Color(1.0, 0.95, 0.9)
	var a := Mat.box(body, Vector3(0.45, 0.12, 0.22), Vector3(0.25, y, z), StandardMaterial3D.new())
	var b := Mat.box(body, Vector3(0.45, 0.12, 0.22), Vector3(-0.25, y, z), StandardMaterial3D.new())
	for pair in [[a, c1], [b, c2]]:
		var mat: StandardMaterial3D = pair[0].material_override
		mat.albedo_color = pair[1]
		mat.emission_enabled = true
		mat.emission = pair[1]
		mat.emission_energy_multiplier = 0.3
	return [a, b]

func _loop_pos(loop: Array, seg: int, t: float) -> Vector3:
	var a: Vector3 = loop[seg % loop.size()]
	var b: Vector3 = loop[(seg + 1) % loop.size()]
	return a.lerp(b, t)

# ------------------------------------------------------------------ reactions (weapons)
func all_people() -> Array:
	var out := []
	for w in walkers:
		out.append(w.h)
	for e in extras:
		out.append(e)
	return out

## Closest person whose body the ray passes through (before max_d). {h, point, dist}
func ray_hit(from: Vector3, dir: Vector3, max_d: float) -> Dictionary:
	var best := {}
	var bd := max_d
	for h in all_people():
		if not is_instance_valid(h) or not h.visible or h.knocked:
			continue
		var base: Vector3 = h.global_position
		var c := base + Vector3(0, 1.0, 0)
		var t := (c - from).dot(dir)
		if t < 0.5 or t > bd:
			continue
		var p := from + dir * t
		var dxz := Vector2(p.x - base.x, p.z - base.z).length()
		if dxz < 0.38 and p.y > base.y + 0.1 and p.y < base.y + 1.85:
			bd = t
			best = {"h": h, "point": p, "dist": t}
	return best

func nearest_in_front(pos: Vector3, fwd: Vector3, rng_m: float) -> Humanoid:
	var best: Humanoid = null
	var bd := rng_m
	for h in all_people():
		if not is_instance_valid(h) or h.knocked or not h.visible:
			continue
		var d: Vector3 = h.global_position - pos
		d.y = 0
		if d.length() < bd and d.normalized().dot(fwd) > 0.3:
			bd = d.length()
			best = h
	return best

func people_near(pos: Vector3, r: float) -> int:
	var n := 0
	for h in all_people():
		if is_instance_valid(h) and h.global_position.distance_to(pos) < r:
			n += 1
	return n

## Knocked over (falls back, lies a few seconds, gets up). No blood, no death.
func knock(h: Humanoid, from_dir: Vector3) -> void:
	if h.knocked:
		return
	h.knocked = true
	h.walk_speed = 0.0
	h.talking = false
	var face := Vector3(sin(h.global_rotation.y), 0, cos(h.global_rotation.y))
	var back := face.dot(from_dir) > 0.0   # hit from behind -> falls forward
	var tw := h.create_tween()
	tw.tween_property(h, "rotation:x", (1.45 if back else -1.45), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_interval(6.0)
	tw.tween_property(h, "rotation:x", 0.0, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		h.knocked = false
		for w in walkers:
			if w.h == h:
				w.flee = 10.0)
	for w in walkers:
		if w.h == h:
			w.pause = 7.0

func scare(pos: Vector3, r: float) -> void:
	for w in walkers:
		var h: Humanoid = w.h
		if h.global_position.distance_to(pos) < r:
			w.flee = 8.0
			w.pause = 0.0
			# run away from the noise
			var a: Vector3 = w.loop[w.seg]
			var b: Vector3 = w.loop[(w.seg + 1) % 4]
			if w.dir < 0:
				var tmp := a
				a = b
				b = tmp
			if (b - a).dot(pos - h.global_position) > 0.0:
				w.dir = -w.dir
				w.t = 1.0 - w.t

## A wanted player gets officers walking to them; within reach they arrest.
func dispatch_police(target: Vector3, count: int) -> void:
	var active := 0
	for p in police:
		if p.chase:
			active += 1
	for p in police:
		if active >= count:
			break
		if not p.chase:
			p.chase = true
			active += 1
	while active < count:
		var ang := rng.randf() * TAU
		var pos := target + Vector3(cos(ang), 0, sin(ang)) * 22.0
		pos.y = City.SLAB
		pos.x = clamp(pos.x, -120.0, 120.0)
		pos.z = clamp(pos.z, -90.0, 90.0)
		var h := _extra(Wardrobe.role_look("police", rng), pos, 0.0, "idle")
		h.set_meta("role", "police")
		police.append({"h": h, "home": pos, "home_yaw": 0.0, "chase": true, "spawned": true})
		active += 1

func call_off_police() -> void:
	for p in police:
		p.chase = false

# ------------------------------------------------------------------ per frame
func _process(delta: float) -> void:
	hit_cooldown = max(0.0, hit_cooldown - delta)
	for w in walkers:
		var h: Humanoid = w.h
		if h.knocked:
			continue
		if w.pause > 0.0:
			w.pause -= delta
			h.walk_speed = 0.0
			continue
		w.flee = max(0.0, w.flee - delta)
		var spd: float = w.speed * (3.0 if w.flee > 0.0 else 1.0)
		var loop: Array = w.loop
		var a: Vector3 = loop[w.seg]
		var b: Vector3 = loop[(w.seg + 1) % 4]
		if w.dir < 0:
			a = loop[(w.seg + 1) % 4]
			b = loop[w.seg]
		var seg_len: float = max(a.distance_to(b), 0.1)
		w.t += spd * delta / seg_len
		if w.t >= 1.0:
			w.t = 0.0
			w.seg = (w.seg + (1 if w.dir > 0 else 3)) % 4
			if rng.randf() < 0.3 and w.flee <= 0.0:
				w.pause = rng.randf_range(1.0, 4.0)
		var p: Vector3 = a.lerp(b, w.t)
		h.position = p
		var d := b - a
		h.rotation.y = atan2(d.x, d.z)
		h.walk_speed = spd
	_update_police(delta)
	# light bars
	_bar_t += delta
	var on := int(_bar_t * 4.0) % 2 == 0
	for c in cars:
		if c.bar.size() == 1:
			c.bar[0].visible = on or int(_bar_t * 8.0) % 3 == 0
		elif c.bar.size() == 2:
			(c.bar[0].material_override as StandardMaterial3D).emission_energy_multiplier = 4.0 if on else 0.2
			(c.bar[1].material_override as StandardMaterial3D).emission_energy_multiplier = 0.2 if on else 4.0

var chase_target = null     # Vector3 or null (set by main while wanted)
signal arrest

func _update_police(delta: float) -> void:
	for p in police:
		var h: Humanoid = p.h
		if not is_instance_valid(h) or h.knocked:
			continue
		var goal: Vector3 = p.home
		if p.chase and chase_target != null:
			goal = chase_target
		var d: Vector3 = goal - h.position
		d.y = 0
		var dist := d.length()
		if p.chase and chase_target != null and dist < 1.6:
			h.walk_speed = 0.0
			arrest.emit()
			continue
		if dist > 0.4:
			var sp := 4.2 if (p.chase and chase_target != null) else 1.4
			h.position += d.normalized() * min(sp * delta, dist)
			h.rotation.y = lerp_angle(h.rotation.y, atan2(d.x, d.z), 0.2)
			h.walk_speed = sp
			h.talking = false
		else:
			h.walk_speed = 0.0
			if p.get("spawned", false) and not p.chase:
				h.visible = false

func _physics_process(delta: float) -> void:
	var space := get_world_3d().direct_space_state
	for c in cars:
		var body: AnimatableBody3D = c.b
		var loop: Array = c.loop
		var a: Vector3 = loop[c.seg]
		var b: Vector3 = loop[(c.seg + 1) % 4]
		var seg_len: float = max(a.distance_to(b), 0.1)
		var fwd := (b - a).normalized()
		# obstacle check ahead
		var from := body.global_position + Vector3(0, 0.9, 0) + fwd * 2.2
		var q := PhysicsRayQueryParameters3D.create(from, from + fwd * 9.0, 2 | 4 | 1)
		q.exclude = [body.get_rid()]
		var hit := space.intersect_ray(q)
		var target_speed: float = c.speed
		if hit and hit.collider != null:
			var col = hit.collider
			if col is CharacterBody3D or col is VehicleBody3D or col is AnimatableBody3D:
				target_speed = 0.0
		# traffic lights: stop before an intersection whose light is red for this direction
		if city and not city.light_green_for(body.global_position, fwd):
			target_speed = 0.0
		# slow before corners
		var remaining: float = (1.0 - c.t) * seg_len
		if remaining < 10.0:
			target_speed = min(target_speed, 4.5)
		c.cur = move_toward(c.cur, target_speed, (6.0 if target_speed > c.cur else 14.0) * delta)
		c.t += c.cur * delta / seg_len
		if c.t >= 1.0:
			c.t = 0.0
			c.seg = (c.seg + 1) % 4
			a = loop[c.seg]
			b = loop[(c.seg + 1) % 4]
			fwd = (b - a).normalized()
		var p: Vector3 = a.lerp(b, c.t)
		var yaw := atan2(fwd.x, fwd.z)
		var cur_yaw := body.global_rotation.y
		body.global_transform = Transform3D(Basis(Vector3.UP, lerp_angle(cur_yaw, yaw, min(1.0, 5.0 * delta))), p)
		# a moving car that touches the player on foot injures them
		if c.cur > 5.0 and hit_cooldown <= 0.0:
			var pq := PhysicsShapeQueryParameters3D.new()
			var bs := BoxShape3D.new()
			bs.size = Vector3(2.0, 1.4, 1.0)
			pq.shape = bs
			pq.transform = Transform3D(body.global_transform.basis, body.global_position + Vector3(0, 0.9, 0) + fwd * 2.0)
			pq.collision_mask = 2
			var res := space.intersect_shape(pq, 1)
			if res.size() > 0:
				hit_cooldown = 3.0
				player_hit.emit(int(c.cur * 6.0))
