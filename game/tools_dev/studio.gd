extends SceneTree
## Studio renders of the modular characters for approval.
## xvfb-run godot --path . --script res://tools_dev/studio.gd -- <out_dir> <set>
var root3: Node3D
var cam: Camera3D

const MALE := [
	{"gender": "m", "skin": 1, "hair": "fade", "beard": "trimmed", "top": "tshirt", "shirt": "f2f2f2", "jacket": "denimjacket", "jacket_col": "3c4660",
		"bottom": "jeans", "pants": "1a1a1e", "shoes": "sneakers", "shoes_col": "eeeeee", "acc": ["watch"], "acc_col": {"watch": "c0c0c8"}},
	{"gender": "m", "skin": 2, "hair": "slick", "beard": "stubble", "top": "formal", "shirt": "c8d8ec", "jacket": "blazer", "jacket_col": "1e2a40",
		"bottom": "pants", "pants": "1e2a40", "shoes": "formalshoes", "acc": ["tie", "glasses"], "acc_col": {"tie": "5a1e24", "glasses": "1a1a1a"}},
	{"gender": "m", "skin": 3, "hair": "curly", "beard": "full", "top": "hoodie", "shirt": "3f6b4a", "bottom": "cargo", "pants": "6b5a44",
		"shoes": "hightops", "shoes_col": "1e1a18", "hat": "capback", "hat_col": "1a1a1a", "acc": ["backpack"], "acc_col": {"backpack": "2b2f3a"}},
	{"gender": "m", "skin": 0, "hair": "quiff", "beard": "", "top": "polo", "shirt": "7a2f2f", "top_pat": "solid", "jacket": "leather", "jacket_col": "1a1a1a",
		"bottom": "jeans", "pants": "3c4660", "shoes": "boots", "acc": ["sunglasses", "chain"], "acc_col": {"chain": "d4a640"}},
]
const FEMALE := [
	{"gender": "f", "skin": 1, "hair": "long", "headwear": "rousari", "scarf_col": "a0525a", "scarf_pat": "dots", "top": "shirt", "jacket": "manteau",
		"jacket_col": "2a3a5a", "bottom": "jeans", "pants": "1a1a1e", "shoes": "sneakers", "shoes_col": "eeeeee", "acc": ["watch"]},
	{"gender": "f", "skin": 2, "hair": "bun", "headwear": "chador", "scarf_col": "15151a", "bottom": "pants", "shoes": "formalshoes"},
	{"gender": "f", "skin": 0, "hair": "ponytail", "headwear": "shawl", "scarf_col": "5a1e24", "top": "sweater", "shirt": "e8e0d0", "jacket": "",
		"jacket_col": "6b5040", "jacket_pat": "solid", "bottom": "longskirt", "pants": "3a4a3a", "shoes": "boots", "acc": ["sunglasses"]},
	{"gender": "f", "skin": 3, "hair": "longcurly", "headwear": "maghnae", "scarf_col": "15151a", "top": "longsleeve", "shirt": "f2f2f2", "jacket": "labcoat",
		"jacket_col": "f4f4f4", "bottom": "pants", "pants": "2a3550", "shoes": "loafers", "acc": ["glasses"], "acc_col": {"glasses": "6b5040"}},
	{"gender": "f", "skin": 1, "hair": "long", "headwear": "", "top": "tshirt", "shirt": "d9a62e", "jacket": "puffer", "jacket_col": "1c1c22",
		"bottom": "skirt", "pants": "2a3550", "bottom_pat": "plaid", "shoes": "hightops", "shoes_col": "eeeeee", "acc": ["backpack"], "acc_col": {"backpack": "bf1f1f"}},
]

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "/tmp/studio"
	var which: String = args[1] if args.size() > 1 else "all"
	DirAccess.make_dir_recursive_absolute(out)
	root3 = Node3D.new()
	get_root().add_child(root3)
	_stage()
	await process_frame
	if which == "all" or which == "male":
		await _lineup(out + "/male_front.png", MALE, 0.0)
		await _lineup(out + "/male_three_quarter.png", MALE, -0.65)
		await _portraits(out + "/male_faces.png", MALE)
	if which == "all" or which == "female":
		await _lineup(out + "/female_front.png", FEMALE.slice(0, 4), 0.0)
		await _lineup(out + "/female_three_quarter.png", FEMALE.slice(0, 4), -0.65)
		await _portraits(out + "/female_faces.png", FEMALE.slice(0, 4))
	if which == "ff":
		await _portraits(out + "/female_faces.png", FEMALE.slice(0, 4))
	if which == "f34":
		await _lineup(out + "/female_three_quarter.png", FEMALE.slice(0, 4), -0.65)
	if which == "mf":
		await _lineup(out + "/male_front.png", MALE, 0.0)
	if which == "m34":
		await _lineup(out + "/male_three_quarter.png", MALE, -0.65)
	if which == "mfa":
		await _portraits(out + "/male_faces.png", MALE)
	if which == "ffr":
		await _lineup(out + "/female_front.png", FEMALE.slice(0, 4), 0.0)
	if which == "all" or which == "anim":
		await _anim(out + "/animations.png")
	if which == "all" or which == "wardrobe":
		await _wardrobe(out)
	quit()

func _stage() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var pm := ProceduralSkyMaterial.new()
	pm.sky_top_color = Color(0.36, 0.42, 0.52)
	pm.sky_horizon_color = Color(0.72, 0.66, 0.6)
	pm.ground_horizon_color = Color(0.5, 0.45, 0.42)
	pm.ground_bottom_color = Color(0.25, 0.22, 0.2)
	sky.sky_material = pm
	e.sky = sky
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.2, 0.17, 0.16)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 0.95
	e.glow_enabled = false
	env.environment = e
	root3.add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-32, 28, 0)
	key.light_energy = 1.1
	key.light_color = Color(1.0, 0.94, 0.86)
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 15
	root3.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20, 200, 0)
	rim.light_energy = 0.8
	rim.light_color = Color(0.75, 0.82, 1.0)
	root3.add_child(rim)
	var fill := OmniLight3D.new()
	fill.position = Vector3(-3, 1.8, 4)
	fill.omni_range = 14
	fill.light_energy = 0.35
	fill.light_color = Color(1.0, 0.85, 0.8)
	root3.add_child(fill)
	# cyclorama floor in the logo cream, red back wall
	var fl := MeshInstance3D.new()
	var plm := PlaneMesh.new(); plm.size = Vector2(30, 30)
	fl.mesh = plm
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.55, 0.5, 0.43); fm.roughness = 1.0; fm.metallic_specular = 0.05
	fl.material_override = fm
	root3.add_child(fl)
	var wall := MeshInstance3D.new()
	var wm := PlaneMesh.new(); wm.size = Vector2(30, 12); wm.orientation = PlaneMesh.FACE_Z
	wall.mesh = wm
	wall.position = Vector3(0, 6, -3.2)
	var wmat := StandardMaterial3D.new(); wmat.albedo_color = Color(0.30, 0.11, 0.10); wmat.roughness = 0.95
	wall.material_override = wmat
	root3.add_child(wall)
	cam = Camera3D.new()
	root3.add_child(cam)
	cam.current = true

var _chars: Array = []
func _clear() -> void:
	for h in _chars:
		h.queue_free()
	_chars.clear()

func _spawn(looks: Array, yaw: float, spacing := 1.0) -> void:
	_clear()
	for i in looks.size():
		var h := Humanoid.new()
		root3.add_child(h)
		h.apply_appearance(looks[i])
		h.position = Vector3((i - (looks.size() - 1) / 2.0) * spacing, 0, 0)
		h.rotation.y = yaw
		_chars.append(h)

func _shot(path: String) -> void:
	for i in 30:
		await process_frame
	var tris := []
	for h in _chars:
		tris.append(h.visible_triangles())
	print("SHOT ", path, " tris=", tris)
	get_root().get_texture().get_image().save_png(path)

func _lineup(path: String, looks: Array, yaw: float) -> void:
	_spawn(looks, yaw, 0.95)
	cam.fov = 38
	cam.position = Vector3(0, 1.05, 5.0)
	cam.look_at(Vector3(0, 0.92, 0))
	await _shot(path)

func _portraits(path: String, looks: Array) -> void:
	_spawn(looks, -0.3, 0.42)
	cam.fov = 26
	cam.position = Vector3(0, 1.5, 2.6)
	cam.look_at(Vector3(0, 1.45, 0))
	await _shot(path)

func _anim(path: String) -> void:
	var looks := [MALE[0], FEMALE[0], MALE[2], FEMALE[2], MALE[1], FEMALE[4]]
	_spawn(looks, PI / 2 - 0.25, 0.95)
	var modes := ["walk", "run", "talk", "wave", "sit", "idle"]
	for i in _chars.size():
		var h: Humanoid = _chars[i]
		match modes[i]:
			"walk": h.walk_speed = 1.4
			"run": h.walk_speed = 5.0
			"talk": h.talking = true
			"wave": h.wave = true; h.rotation.y = -0.2
			"sit": h.sitting = true; h.rotation.y = -0.3
	cam.fov = 40
	cam.position = Vector3(0, 1.1, 5.4)
	cam.look_at(Vector3(0, 0.85, 0))
	for i in 20:
		await process_frame
	await _shot(path)

func _wardrobe(out: String) -> void:
	# grids showing many items on the male and female bodies
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for g in ["m", "f"]:
		var looks := []
		for i in 8:
			var o := Humanoid.random_look(rng, 1.0 if g == "f" else 0.0)
			looks.append(o)
		_spawn(looks, -0.35, 0.8)
		cam.fov = 44
		cam.position = Vector3(0, 1.1, 5.6)
		cam.look_at(Vector3(0, 0.9, 0))
		await _shot(out + "/wardrobe_random_%s.png" % g)
