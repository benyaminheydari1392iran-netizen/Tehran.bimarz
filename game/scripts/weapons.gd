class_name Weapons
extends Node
## Single-player weapons: equip from the bag, aim (over-the-shoulder zoom + crosshair), shoot
## (hitscan with spread, recoil kick, muzzle flash, impact puff), reload (magazine tween),
## melee swing. Game-like, never gory: people who are hit fall over and get back up later.
## Shots near people scare them and raise the police "wanted" stars.

const STATS := {
	"pistol":   {"mag": 12, "rate": 0.28, "spread": 0.012, "kick": 0.06, "range": 70.0, "auto": false, "pellets": 1},
	"revolver": {"mag": 6, "rate": 0.5, "spread": 0.008, "kick": 0.12, "range": 80.0, "auto": false, "pellets": 1},
	"smg":      {"mag": 30, "rate": 0.09, "spread": 0.035, "kick": 0.03, "range": 55.0, "auto": true, "pellets": 1},
	"rifle":    {"mag": 30, "rate": 0.12, "spread": 0.02, "kick": 0.045, "range": 110.0, "auto": true, "pellets": 1},
	"shotgun":  {"mag": 8, "rate": 0.8, "spread": 0.07, "kick": 0.16, "range": 30.0, "auto": false, "pellets": 6},
	"bat":      {"melee": true, "rate": 0.75, "range": 2.3},
	"knuckles": {"melee": true, "rate": 0.45, "range": 1.6},
}

var main
var cool := 0.0
var reloading := 0.0
var shots_fired := 0
var hits := 0
var target_hits := 0
var _flash: OmniLight3D
var _flash_mesh: MeshInstance3D
var _flash_t := 0.0
var _incident_t := 0.0     # seconds since last crime (wanted decays)
var _aim_auto_t := 0.0     # temporary aim pose when firing from the hip

func _ready() -> void:
	_flash = OmniLight3D.new()
	_flash.light_color = Color(1.0, 0.8, 0.4)
	_flash.omni_range = 5.0
	_flash.light_energy = 0.0
	_flash.top_level = true
	add_child(_flash)
	_flash_mesh = MeshInstance3D.new()
	var qm := SphereMesh.new()
	qm.radius = 0.07
	qm.height = 0.14
	qm.radial_segments = 8
	qm.rings = 4
	_flash_mesh.mesh = qm
	_flash_mesh.material_override = Mat.col(Color(1, 0.85, 0.4, 0.9), 1.0, 0, Color(1, 0.7, 0.2), 6.0)
	_flash_mesh.top_level = true
	_flash_mesh.visible = false
	add_child(_flash_mesh)

static func is_weapon(id: String) -> bool:
	return STATS.has(id)

static func is_melee(id: String) -> bool:
	return STATS.get(id, {}).get("melee", false)

func held() -> String:
	return GameState.held if is_weapon(GameState.held) else ""

func ammo_text() -> String:
	var w := held()
	if w == "" or is_melee(w):
		return ""
	return GameState.fa_num(int(GameState.mag.get(w, 0))) + " / " + GameState.fa_num(int(GameState.ammo.get(w, 0)))

func _process(delta: float) -> void:
	cool = max(0.0, cool - delta)
	_incident_t += delta
	if _flash_t > 0.0:
		_flash_t -= delta
		if _flash_t <= 0.0:
			_flash.light_energy = 0.0
			_flash_mesh.visible = false
	if reloading > 0.0:
		reloading -= delta
		if reloading <= 0.0:
			_finish_reload()
	if _aim_auto_t > 0.0:
		_aim_auto_t -= delta
		if _aim_auto_t <= 0.0 and main and not main.player.aiming and main.player.model.arm:
			main.player.model.get_arm().pose = "hold"
	if GameState.wanted > 0 and _incident_t > 45.0:
		_incident_t = 0.0
		GameState.wanted -= 1
		if main:
			main.hud.show_toast("پلیس کمتر دنبالت است. ستاره‌ها: " + GameState.fa_num(GameState.wanted))
	# automatic weapons keep firing while the button is held
	var w := held()
	if w != "" and STATS[w].get("auto", false) and Input.is_action_pressed("fire") and not GameState.ui_blocking:
		trigger()

func trigger() -> bool:
	var w := held()
	if w == "" or cool > 0.0 or reloading > 0.0 or main.player.vehicle != null:
		return false
	if is_melee(w):
		_swing(w)
		return true
	return _fire(w)

func _fire(w: String) -> bool:
	var st: Dictionary = STATS[w]
	if int(GameState.mag.get(w, 0)) <= 0:
		cool = 0.3
		if int(GameState.ammo.get(w, 0)) > 0:
			main.hud.show_toast("خشاب خالی شد — دکمه «خشاب» را بزن.")
		else:
			main.hud.show_toast("فشنگ نداری! از فروشندهٔ کوچه بن‌بست بخر.")
		return false
	GameState.mag[w] = int(GameState.mag[w]) - 1
	cool = st.rate
	shots_fired += 1
	var p: Player = main.player
	if not p.aiming and p.model.arm:
		p.model.get_arm().pose = "aim"
		_aim_auto_t = 0.6
	var cam := p.camera
	var from := cam.global_position
	var space := p.get_world_3d().direct_space_state
	var hit_any := false
	for i in int(st.get("pellets", 1)):
		var dir: Vector3 = (-cam.global_transform.basis.z + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * st.spread).normalized()
		var maxd: float = st.range
		var q := PhysicsRayQueryParameters3D.create(from + dir * 0.5, from + dir * maxd, 1 | 4 | 8)
		q.exclude = [p.get_rid()]
		var res := space.intersect_ray(q)
		var wall_d := maxd
		if res:
			wall_d = from.distance_to(res.position)
		var nh: Dictionary = main.npcs.ray_hit(from, dir, wall_d)
		if not nh.is_empty():
			hits += 1
			hit_any = true
			main.npcs.knock(nh.h, dir)
			_impact(nh.point, Color(0.9, 0.9, 0.85))
			_crime(2 if nh.h.get_meta("role", "") == "police" else 1)
		elif res:
			var col = res.collider
			if col and col.has_meta("target"):
				var t: Prop = col.get_meta("target")
				t.hit_target()
				target_hits += 1
				hit_any = true
				if main.has_method("on_target_hit"):
					main.on_target_hit()
			_impact(res.position, Color(0.75, 0.72, 0.65))
	# muzzle flash + recoil
	var mz := AssetHook.find(p.held_node, "muzzle")
	var mp: Vector3 = mz.global_position if mz else p.held_node.global_position
	_flash.global_position = mp
	_flash.light_energy = 3.0
	_flash_mesh.global_position = mp
	_flash_mesh.scale = Vector3.ONE * randf_range(0.8, 1.4)
	_flash_mesh.visible = true
	_flash_t = 0.05
	p.kick(st.kick)
	# noise: people nearby run, police notice
	main.npcs.scare(p.global_position, 28.0)
	if main.npcs.people_near(p.global_position, 30.0) > 0 and main.current_building != "alley":
		_crime(1 if not hit_any else 0)
	return true

func _swing(w: String) -> void:
	var st: Dictionary = STATS[w]
	cool = st.rate
	var p: Player = main.player
	var arm := p.model.get_arm()
	if arm:
		arm.pose = "melee_a"
		arm.pose_b = "melee_b"
		arm.mix = 0.0
		var tw := create_tween()
		tw.tween_property(arm, "influence", 1.0, 0.08)
		tw.tween_property(arm, "mix", 1.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(func(): _melee_hit(st.range))
		tw.tween_property(arm, "mix", 0.0, 0.25)
		tw.tween_callback(func(): arm.pose = "hold"; arm.pose_b = "")
	else:
		_melee_hit(st.range)

func _melee_hit(rng: float) -> void:
	var p: Player = main.player
	var fwd := Vector3(sin(p.model.rotation.y), 0, cos(p.model.rotation.y))
	var h: Humanoid = main.npcs.nearest_in_front(p.global_position, fwd, rng)
	if h:
		hits += 1
		main.npcs.knock(h, fwd)
		_crime(2 if h.get_meta("role", "") == "police" else 1)

func reload() -> void:
	var w := held()
	if w == "" or is_melee(w) or reloading > 0.0:
		return
	var st: Dictionary = STATS[w]
	var need: int = int(st.mag) - int(GameState.mag.get(w, 0))
	if need <= 0:
		main.hud.show_toast("خشاب پر است.")
		return
	if int(GameState.ammo.get(w, 0)) <= 0:
		main.hud.show_toast("فشنگ یدکی نداری.")
		return
	reloading = 1.1
	var mg := AssetHook.find(main.player.held_node, "mag")
	if mg:
		var y0 := mg.position.y
		var tw := create_tween()
		tw.tween_property(mg, "position:y", y0 - 0.12, 0.3).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(mg, "scale", Vector3.ONE * 0.01, 0.05)
		tw.tween_interval(0.3)
		tw.tween_property(mg, "scale", Vector3.ONE, 0.05)
		tw.tween_property(mg, "position:y", y0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _finish_reload() -> void:
	var w := held()
	if w == "":
		return
	var need: int = int(STATS[w].mag) - int(GameState.mag.get(w, 0))
	var take: int = min(need, int(GameState.ammo.get(w, 0)))
	GameState.mag[w] = int(GameState.mag.get(w, 0)) + take
	GameState.ammo[w] = int(GameState.ammo.get(w, 0)) - take

func _impact(pos: Vector3, c: Color) -> void:
	var puff := CPUParticles3D.new()
	puff.one_shot = true
	puff.amount = 8
	puff.lifetime = 0.45
	puff.explosiveness = 1.0
	puff.spread = 180.0
	puff.initial_velocity_min = 0.6
	puff.initial_velocity_max = 1.6
	puff.gravity = Vector3(0, -2.0, 0)
	puff.scale_amount_min = 0.4
	puff.scale_amount_max = 1.0
	var sm := SphereMesh.new()
	sm.radius = 0.03
	sm.height = 0.06
	sm.radial_segments = 6
	sm.rings = 3
	puff.mesh = sm
	puff.material_override = Mat.col(c, 1.0)
	puff.top_level = true
	add_child(puff)
	puff.global_position = pos
	puff.emitting = true
	get_tree().create_timer(1.0).timeout.connect(puff.queue_free)

func _crime(stars: int) -> void:
	if stars <= 0:
		return
	_incident_t = 0.0
	var before := GameState.wanted
	GameState.wanted = clampi(GameState.wanted + stars, 0, 3)
	if GameState.wanted > before:
		main.on_wanted_changed(before)
