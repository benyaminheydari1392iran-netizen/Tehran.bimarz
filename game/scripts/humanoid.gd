class_name Humanoid
extends Node3D
## Skinned 3D human made in Blender (MPFB2 CC0 base body + Hark-made modular clothing,
## see assets/chars/README.txt). Origin at the feet, faces +Z. Every character in the game
## (player, shopkeepers, staff, police, passers-by) is one of these, so all can change clothes.
## Public API kept from v0.1: walk_speed, wave, sitting, apply_appearance(), set_head_visible(),
## skin_mat / hair_mat / shirt_mat / pants_mat / shoe_mat.

const SCENES := {"m": "res://assets/chars/char_male.glb", "f": "res://assets/chars/char_female.glb"}
static var _packed := {}
static var _tex := {}
static var _loops_set := {}

const SKIN_SEGS := ["b_head", "b_neck", "b_chest", "b_belly", "b_hips", "b_uarm", "b_farm", "b_hand", "b_thigh", "b_calf", "b_foot"]
const SHORT_SLEEVE := ["tshirt", "polo", "jersey"]
const OPEN_JACKETS := ["sport", "leather", "denimjacket", "blazer", "vest"]

## metres each clothing layer is inflated (see _ready); tuned on the 53-bone Blender rig at 1.0 scale
const LAYER_GROW := {"bottom": 0.003, "top": 0.006, "head": 0.009, "jacket": 0.013, "hat": 0.016, "shoes": 0.002, "beard": 0.002}
var skin_mat: StandardMaterial3D
var hair_mat: StandardMaterial3D
var shirt_mat: StandardMaterial3D
var pants_mat: StandardMaterial3D
var shoe_mat: StandardMaterial3D
var jacket_mat: StandardMaterial3D
var scarf_mat: StandardMaterial3D
var hat_mat: StandardMaterial3D
var eye_mat: StandardMaterial3D
var beard_mat: StandardMaterial3D
var acc_mats := {}

var walk_speed := 0.0    # m/s, drives animation
var wave := false
var sitting := false
var talking := false
var airborne := false     # v0.15: in the air for a while -> fall pose
var driving := false
var detail := true       # kept for API compatibility
var head: Node3D         # kept for API compatibility (the model root)
var gender := "m"
var look := {}

var _model: Node3D
var _anim: AnimationPlayer
var _meshes := {}        # mesh name -> MeshInstance3D
var _head_visible := true
var _cur_anim := ""
var _pending := {}
var arm: ArmPose             # right-arm pose layer (hold / phone / eat / aim / melee)
var hand_att: BoneAttachment3D
var skeleton: Skeleton3D
var knocked := false         # knocked down (weapons system, never gory: they fall and get up)

func _init() -> void:
	skin_mat = _m(Color(0.80, 0.62, 0.48), 0.62, "skin")
	skin_mat.vertex_color_use_as_albedo = true
	hair_mat = _m(Color(0.06, 0.05, 0.05), 0.78, "hair")
	hair_mat.uv1_scale = Vector3(3, 3, 1)
	shirt_mat = _m(Color(0.2, 0.35, 0.6), 0.9, "weave")
	pants_mat = _m(Color(0.15, 0.15, 0.2), 0.9, "denim")
	shoe_mat = _m(Color(0.08, 0.07, 0.07), 0.5, "leather")
	jacket_mat = _m(Color(0.1, 0.1, 0.12), 0.7, "leather")
	scarf_mat = _m(Color(0.1, 0.1, 0.12), 0.9, "weave")
	hat_mat = _m(Color(0.1, 0.1, 0.12), 0.9, "knit")
	beard_mat = _m(Color(0.1, 0.08, 0.07), 0.95, "hair")
	beard_mat.uv1_scale = Vector3(14, 14, 1)
	eye_mat = _m(Color.WHITE, 0.2, "")
	eye_mat.vertex_color_use_as_albedo = true
	for mm in [hair_mat, shirt_mat, pants_mat, jacket_mat, scarf_mat, hat_mat, shoe_mat]:
		mm.cull_mode = BaseMaterial3D.CULL_DISABLED
	# v0.4 clothing fit: every garment layer is pushed out along its normals a little more than the
	# layer under it (body < trousers < top < hijab < jacket/coat < hat), so skinned layers no longer
	# poke through each other when the character walks, sits or raises an arm.
	for pair in [[pants_mat, LAYER_GROW.bottom], [shirt_mat, LAYER_GROW.top], [scarf_mat, LAYER_GROW.head],
			[jacket_mat, LAYER_GROW.jacket], [hat_mat, LAYER_GROW.hat], [shoe_mat, LAYER_GROW.shoes], [beard_mat, LAYER_GROW.beard]]:
		var gm: StandardMaterial3D = pair[0]
		gm.grow = true
		gm.grow_amount = float(pair[1])

static func tex(name: String) -> Texture2D:
	if name == "":
		return null
	if not _tex.has(name):
		_tex[name] = load("res://assets/chars/tex/%s.png" % name)
	return _tex[name]

func _m(c: Color, r: float, t: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = r
	if t != "":
		m.albedo_texture = tex(t)
		m.uv1_scale = Vector3(6, 6, 1) if t != "skin" else Vector3(2, 2, 1)
		# v0.11 cloth folds: tileable fold/crease normal map per fabric (asset_tools/textures/make_fold_normals.py)
		var fold: String = FOLDS.get(t, "")
		if fold != "" and Graphics.on("normal"):
			m.normal_enabled = true
			m.normal_texture = tex(fold)
			m.normal_scale = 0.8
	return m

const FOLDS := {"weave": "fold_cotton", "jersey": "fold_cotton", "check": "fold_cotton", "plaid": "fold_cotton",
	"stripes": "fold_cotton", "dots": "fold_cotton", "track": "fold_cotton", "camo": "fold_cotton",
	"denim": "fold_denim", "leather": "fold_leather", "quilt": "fold_leather", "knit": "fold_knit"}

func _ready() -> void:
	if _model == null:
		_build(gender)
	if not _pending.is_empty():
		var p := _pending
		_pending = {}
		apply_appearance(p)

func _build(g: String) -> void:
	# v0.11 painted face + skin in the MakeHuman UV layout (asset_tools/chars/bake_skin*.py)
	var sf = tex("skin_face_" + ("f" if g == "f" else "m"))
	if sf:
		skin_mat.albedo_texture = sf
		skin_mat.uv1_scale = Vector3.ONE
	if _model:
		_model.queue_free()
		_model = null
	_meshes.clear()
	gender = g
	var path: String = SCENES.get(g, SCENES["m"])
	if not _packed.has(path):
		_packed[path] = load(path)
	_model = (_packed[path] as PackedScene).instantiate()
	add_child(_model)
	head = _model
	var stack: Array = [_model]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			_meshes[str(n.name)] = n
			n.visible = false
		elif n is AnimationPlayer:
			_anim = n
		elif n is Skeleton3D:
			skeleton = n
		stack.append_array(n.get_children())
	arm = null
	hand_att = null
	if _lod > 0.0:
		for nm2 in _meshes:
			(_meshes[nm2] as MeshInstance3D).visibility_range_end = _lod
	if _anim:
		# v0.15: ultra animation set built in code (foot roll, hip sway, breathing, finger curl)
		AnimLib.install(_anim, skeleton, path, g == "f")
		for a in _anim.get_animation_list():
			var key := path + ":" + a
			if not _loops_set.has(key):
				_anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
				_loops_set[key] = true
		_cur_anim = ""
		_play("idle", 0.0)
	for nm in _meshes:
		var mi: MeshInstance3D = _meshes[nm]
		var s: String = nm
		if s.begins_with("b_"):
			mi.material_override = skin_mat
		elif s == "eyes":
			mi.material_override = eye_mat
		elif s.begins_with("beard_"):
			mi.material_override = beard_mat
		elif s == "brows" or s.begins_with("hair_"):
			mi.material_override = hair_mat
		elif s.begins_with("top_"):
			mi.material_override = shirt_mat
		elif s.begins_with("jacket_"):
			mi.material_override = jacket_mat
		elif s.begins_with("bottom_"):
			mi.material_override = pants_mat
		elif s.begins_with("shoes_"):
			mi.material_override = shoe_mat
		elif s.begins_with("head_"):
			mi.material_override = scarf_mat
		elif s.begins_with("hat_"):
			mi.material_override = hat_mat

## Distance culling for background characters (traffic drivers): meshes vanish beyond `d` m.
var _lod := 0.0
func set_lod(d: float) -> void:
	_lod = d
	for nm in _meshes:
		(_meshes[nm] as MeshInstance3D).visibility_range_end = d

## Right-hand attachment point (created on demand, follows the animated + posed hand).
func get_hand() -> BoneAttachment3D:
	if hand_att == null and skeleton:
		hand_att = BoneAttachment3D.new()
		hand_att.bone_name = "hand_r"
		skeleton.add_child(hand_att)
	return hand_att

## Right-arm pose layer. Tween `arm.influence` 0..1 for smooth transitions.
func get_arm() -> ArmPose:
	if arm == null and skeleton:
		arm = ArmPose.new()
		arm.body = self
		skeleton.add_child(arm)
	return arm

func set_arm_pose(p: String, on := true, dur := 0.25) -> void:
	var a := get_arm()
	if a == null:
		return
	if on:
		a.pose = p
		a.pose_b = ""
	var tw := create_tween()
	tw.tween_property(a, "influence", 1.0 if on else 0.0, dur).set_trans(Tween.TRANS_SINE)

## Fills defaults and converts v0.1 appearance dictionaries.
static func normalize(a: Dictionary) -> Dictionary:
	var o := a.duplicate(true)
	var g: String = str(o.get("gender", "m"))
	if g != "f":
		g = "m"
	o["gender"] = g
	o["skin"] = clampi(int(o.get("skin", 1)), 0, GameState.SKINS.size() - 1)
	o["hair_color"] = clampi(int(o.get("hair_color", 0)), 0, GameState.HAIR_COLORS.size() - 1)
	# hair: v0.1 used ints in hair_style
	var hair = o.get("hair", null)
	if hair == null:
		var hs = o.get("hair_style", 0)
		if typeof(hs) == TYPE_STRING:
			hair = hs
		else:
			hair = Wardrobe.OLD_HAIR[clampi(int(hs), 0, Wardrobe.OLD_HAIR.size() - 1)] if g == "m" else ["long", "bun", "medium", "short", "curly"][clampi(int(hs), 0, 4)]
	if not Wardrobe.ITEMS.has(str(hair)):
		hair = "short" if g == "m" else "long"
	o["hair"] = str(hair)
	var bd = o.get("beard", "")
	if typeof(bd) != TYPE_STRING:
		bd = Wardrobe.OLD_BEARD[clampi(int(bd), 0, Wardrobe.OLD_BEARD.size() - 1)]
	if g == "f" or (bd != "" and not Wardrobe.ITEMS.has(bd)):
		bd = ""
	o["beard"] = bd
	var renames := {"jacket": "sport", "formal_shoes": "formalshoes"}
	var defaults := {"top": "tshirt", "jacket": "", "bottom": "jeans", "shoes": "sneakers", "headwear": "", "hat": ""}
	for k in defaults:
		var v: String = str(o.get(k, defaults[k]))
		if k == "jacket" and v == "jacket": v = "sport"
		if k == "shoes" and v == "formal": v = "formalshoes"
		if v != "" and (not Wardrobe.ITEMS.has(v) or Wardrobe.item(v)[0] != k or not Wardrobe.fits(v, g)):
			v = defaults[k]
		o[k] = v
	if g == "m":
		o["headwear"] = ""
		# no long robe-like coats on male bodies (labcoat stays allowed only for doctor/nurse roles)
		var jr: String = str(o.get("role", ""))
		if Wardrobe.is_long(str(o.jacket)) and not (str(o.jacket) == "labcoat" and jr in ["doctor", "nurse"]) and not (jr != "" and jr in Wardrobe.jobs_of(str(o.jacket))):
			o["jacket"] = ""
	if str(o.headwear) == "chador":
		o["jacket"] = ""      # the chador already covers the body; never stack a manteau under it
	var acc: Array = []
	for x in o.get("acc", []):
		if Wardrobe.ITEMS.has(str(x)) and Wardrobe.item(str(x))[0] == "acc":
			acc.append(str(x))
	o["acc"] = acc
	if not o.has("acc_col") or typeof(o.acc_col) != TYPE_DICTIONARY: o["acc_col"] = {}
	if not o.has("shirt"): o["shirt"] = "335599"
	if not o.has("pants"): o["pants"] = "2a3550"
	if not o.has("shoes_col"): o["shoes_col"] = "eeeeee" if o.shoes in ["sneakers", "hightops"] else "1e1a18"
	if not o.has("jacket_col"): o["jacket_col"] = "1c1c22"
	if not o.has("scarf_col"): o["scarf_col"] = "15151a" if o.headwear == "chador" else "6b2a3a"
	if not o.has("hat_col"): o["hat_col"] = "22252b"
	for k in ["top_pat", "jacket_pat", "bottom_pat", "scarf_pat", "hat_pat"]:
		if not o.has(k): o[k] = "solid"
	return o

func apply_appearance(a: Dictionary) -> void:
	var o := normalize(a)
	look = o
	if not is_inside_tree() and _model == null:
		_pending = o
		gender = o.gender
		_apply_colors(o)
		return
	if _model == null or o.gender != gender:
		_build(o.gender)
	_apply_colors(o)
	_apply_visibility(o)

func _apply_colors(o: Dictionary) -> void:
	skin_mat.albedo_color = GameState.SKINS[o.skin]
	hair_mat.albedo_color = GameState.HAIR_COLORS[o.hair_color]
	var hc: Color = GameState.HAIR_COLORS[o.hair_color]
	beard_mat.albedo_color = hc.lerp(GameState.SKINS[o.skin], 0.12) if o.beard != "stubble" else hc.lerp(GameState.SKINS[o.skin], 0.55)
	shirt_mat.albedo_color = Color.html(str(o.shirt))
	shirt_mat.albedo_texture = tex(Wardrobe.tex_for(o.top, o.top_pat))
	pants_mat.albedo_color = Color.html(str(o.pants))
	pants_mat.albedo_texture = tex(Wardrobe.tex_for(o.bottom, o.bottom_pat))
	shoe_mat.albedo_color = Color.html(str(o.shoes_col))
	shoe_mat.albedo_texture = tex(Wardrobe.tex_for(o.shoes, "solid"))
	jacket_mat.albedo_color = Color.html(str(o.jacket_col))
	if o.jacket != "":
		jacket_mat.albedo_texture = tex(Wardrobe.tex_for(o.jacket, o.jacket_pat))
		jacket_mat.roughness = 0.42 if o.jacket == "leather" else 0.85
	scarf_mat.albedo_color = Color.html(str(o.scarf_col))
	if o.headwear != "":
		scarf_mat.albedo_texture = tex(Wardrobe.tex_for(o.headwear, o.scarf_pat))
	hat_mat.albedo_color = Color.html(str(o.hat_col))
	if o.hat != "":
		hat_mat.albedo_texture = tex(Wardrobe.tex_for(o.hat, o.hat_pat))
	for id in o.acc:
		if not acc_mats.has(id):
			var m := _m(Color.WHITE, 0.5, Wardrobe.item(id)[3])
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			if id == "chain" or id == "watch":
				m.metallic = 0.85
				m.roughness = 0.3
			if id == "sunglasses":
				m.metallic = 0.4
				m.roughness = 0.15
			acc_mats[id] = m
		var cols: Array = Wardrobe.colors(id)
		var c: String = str(o.acc_col.get(id, cols[0] if cols.size() > 0 else "1a1a1a"))
		(acc_mats[id] as StandardMaterial3D).albedo_color = Color.html(c)

func _mesh_of(id: String) -> String:
	var it: Array = Wardrobe.item(id)
	return it[1] if not it.is_empty() else ""

func _apply_visibility(o: Dictionary) -> void:
	var show := {}
	for s in SKIN_SEGS:
		show[s] = true
	show["eyes"] = true
	show["brows"] = true
	var hide := func(arr: Array) -> void:
		for s in arr:
			show[s] = false
	var hw: String = o.headwear
	if hw == "" and o.hair != "bald":
		show[_mesh_of(o.hair)] = true
	if o.beard != "":
		show[_mesh_of(o.beard)] = true
		show["b_head"] = true
	if hw == "chador":
		show["head_chador"] = true
		hide.call(["b_neck", "b_chest", "b_belly", "b_hips", "b_uarm", "b_farm", "b_hand", "b_thigh", "b_calf"])
	else:
		if hw != "":
			show[_mesh_of(hw)] = true
			hide.call(["b_neck"])
		var top: String = o.top
		show[_mesh_of(top)] = true
		var tm := Wardrobe.meta(top)
		if top == "tank":
			hide.call(["b_belly"])
		else:
			hide.call(["b_chest", "b_belly", "b_uarm"])
			var ss = tm.get("short_sleeve", false)
			if not top in SHORT_SLEEVE and not ((ss is bool and ss) or (ss is String and ss == o.gender)):
				hide.call(["b_farm"])
			for sk in tm.get("show_skin_" + str(o.gender), []) + tm.get("show_skin", []):
				show[sk] = true
		if tm.get("covers_head", false):
			show[_mesh_of(o.hair)] = false
		var jk: String = o.jacket
		if jk != "":
			show[_mesh_of(jk)] = true
			if jk != "vest":
				if not jk in OPEN_JACKETS and not Wardrobe.meta(jk).get("open_front", false):
					show[_mesh_of(top)] = false
				hide.call(["b_chest", "b_belly", "b_uarm", "b_farm"])
		var bt: String = o.bottom
		show[_mesh_of(bt)] = true
		match bt:
			"shorts": hide.call(["b_hips", "b_thigh"])
			"skirt": hide.call(["b_hips"])
			_: hide.call(["b_hips", "b_thigh", "b_calf"])
	show[_mesh_of(o.shoes)] = true
	if not o.shoes in ["sandals", "slippers"]:
		hide.call(["b_foot"])
	var hmeta := Wardrobe.meta(str(o.hat)) if o.hat != "" else {}
	if o.hat != "" and (hw == "" or (hw != "chador" and hmeta.get("over_hijab", false))):
		show[_mesh_of(o.hat)] = true
		var hh = hmeta.get("hides_hair", false)
		if (o.hat in ["beanie", "bucket", "fedora"] or (hh is String and hh == "bulky")) and o.hair in ["afro", "curly", "spiky", "quiff", "longcurly", "bun", "medium"]:
			show[_mesh_of(o.hair)] = false
		elif hh is bool and hh:
			show[_mesh_of(o.hair)] = false
	for id in o.acc:
		if id == "tie" and (hw == "chador" or not o.top in ["formal", "shirt"]):
			continue
		if hw == "chador" and id in ["chain", "watch", "gloves"]:
			continue
		var need: String = str(Wardrobe.meta(id).get("needs", ""))
		if need != "" and not (need in o.acc or _mesh_of(str(o.jacket)) == need):
			continue
		var mn := _mesh_of(id)
		show[mn] = true
		if id == "gloves":
			hide.call(["b_hand"])
	for nm in _meshes:
		var mi: MeshInstance3D = _meshes[nm]
		var v: bool = show.get(nm, false)
		if not _head_visible and _is_head_piece(nm):
			v = false
		mi.visible = v
		if nm.begins_with("acc_"):
			for id in o.acc:
				if _mesh_of(id) == nm:
					mi.material_override = acc_mats.get(id)

func _is_head_piece(nm: String) -> bool:
	return nm == "b_head" or nm == "eyes" or nm == "brows" or nm.begins_with("hair_") or nm.begins_with("beard_") \
		or nm.begins_with("hat_") or nm in ["head_rousari", "head_maghnae", "head_shawl", "acc_glasses", "acc_sunglasses", "acc_mask"]

func set_head_visible(v: bool) -> void:
	_head_visible = v
	if not look.is_empty() and _model:
		_apply_visibility(look)

func visible_triangles() -> int:
	var t := 0
	for nm in _meshes:
		var mi: MeshInstance3D = _meshes[nm]
		if mi.visible and mi.mesh:
			for s in mi.mesh.get_surface_count():
				var arr := mi.mesh.surface_get_arrays(s)
				var idx = arr[Mesh.ARRAY_INDEX]
				t += (idx.size() / 3) if idx != null else (arr[Mesh.ARRAY_VERTEX].size() / 3)
	return t

func _play(a: String, blend := 0.2) -> void:
	if _anim == null or a == _cur_anim:
		return
	if not _anim.has_animation(a):
		return
	_cur_anim = a
	_anim.play(a, blend)

func _process(_delta: float) -> void:
	if _anim == null:
		return
	if driving:
		_play("drive")
		_anim.speed_scale = 1.0
	elif sitting:
		_play("sit")
		_anim.speed_scale = 1.0
	elif airborne:
		_play("fall", 0.25)
		_anim.speed_scale = 1.0
	elif walk_speed > 3.0:
		_play("run", 0.2)
		_anim.speed_scale = clamp(walk_speed / 4.6, 0.8, 1.4)
	elif walk_speed > 0.25:
		_play("walk", 0.2)
		_anim.speed_scale = clamp(walk_speed / 1.4, 0.6, 1.5)
	elif wave:
		_play("wave")
		_anim.speed_scale = 1.0
	elif talking:
		_play("talk")
		_anim.speed_scale = 1.0
	else:
		_play("idle", 0.25)
		_anim.speed_scale = 1.0

# ------------------------------------------------------------ random looks
static func _pick(rng: RandomNumberGenerator, arr: Array):
	return arr[rng.randi() % arr.size()]

static func _rand_piece(rng: RandomNumberGenerator, o: Dictionary, slot: String, id: String, col_key: String, pat_key: String) -> void:
	o[slot] = id
	if id == "":
		return
	var cols := Wardrobe.colors(id)
	if cols.size() > 0:
		o[col_key] = _pick(rng, cols)
	if pat_key != "":
		var pats := Wardrobe.patterns(id)
		o[pat_key] = "solid" if rng.randf() < 0.65 else _pick(rng, pats)

static func random_look(rng: RandomNumberGenerator, female_chance := 0.45) -> Dictionary:
	var f := rng.randf() < female_chance
	var g := "f" if f else "m"
	var o := {"gender": g, "skin": rng.randi() % GameState.SKINS.size(),
		"hair_color": [0, 0, 0, 1, 1, 2, 3][rng.randi() % 7], "acc": [], "acc_col": {}}
	o["hair"] = _pick(rng, ["short", "short", "fade", "buzz", "slick", "quiff", "medium", "curly", "spiky", "mullet", "bald"] if not f
		else ["long", "bun", "ponytail", "braid", "bob", "longcurly", "medium"])
	_rand_piece(rng, o, "top", _pick(rng, ["tshirt", "tshirt", "polo", "shirt", "longsleeve", "sweater", "hoodie", "formal", "jersey", "tank"]), "shirt", "top_pat")
	_rand_piece(rng, o, "bottom", _pick(rng, ["jeans", "jeans", "pants", "cargo", "track"] if not f else ["jeans", "pants", "longskirt", "jeans", "track"]), "pants", "bottom_pat")
	_rand_piece(rng, o, "shoes", _pick(rng, ["sneakers", "sneakers", "hightops", "boots", "formalshoes", "loafers", "sandals"] if not f
		else ["sneakers", "sneakers", "boots", "heels", "loafers", "hightops"]), "shoes_col", "")
	if f:
		var r := rng.randf()
		_rand_piece(rng, o, "headwear", "chador" if r < 0.18 else ("maghnae" if r < 0.35 else ("shawl" if r < 0.6 else "rousari")), "scarf_col", "scarf_pat")
		if o.headwear == "chador":
			o["scarf_col"] = "15151a"
		_rand_piece(rng, o, "jacket", "manteau" if rng.randf() < 0.7 else _pick(rng, ["", "puffer", "coat", "denimjacket", "bomber"]), "jacket_col", "jacket_pat")
	else:
		o["beard"] = _pick(rng, ["", "", "stubble", "stubble", "mustache", "goatee", "trimmed", "full", "chinstrap", "longbeard"])
		_rand_piece(rng, o, "jacket", _pick(rng, ["", "", "", "sport", "leather", "bomber", "puffer", "denimjacket", "vest", "blazer"]), "jacket_col", "jacket_pat")
		_rand_piece(rng, o, "hat", _pick(rng, ["", "", "", "", "cap", "capback", "beanie", "fedora", "bucket"]), "hat_col", "hat_pat")
	for acc in ["glasses", "sunglasses", "watch", "backpack", "chain", "mask"]:
		if rng.randf() < 0.12:
			if acc == "sunglasses" and "glasses" in o.acc:
				continue
			o.acc.append(acc)
			o.acc_col[acc] = _pick(rng, Wardrobe.colors(acc))
	return o
