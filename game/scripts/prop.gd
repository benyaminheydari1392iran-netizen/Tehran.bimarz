class_name Prop
extends Node3D
## Interactive furniture / devices. Walk near one and a context button appears (no keyboard
## needed); every moving part is tweened. The look comes from res://assets/v3/items/<kind>.glb
## when present (see AssetHook for the node names), otherwise from the placeholder built here.
##
##   fridge   door_top door_bottom (hinge pivots)    toaster  lever slot_l slot_r
##   kettle   lid button                              tv       screen
##   console, sofa, bed, atm, gun_dealer, target, kiosk

signal used(prop, action)

var kind := ""
var radius := 1.7
var parts := {}             # name -> Node3D
var state := {}
var _glow: Node3D
var _steam: CPUParticles3D
var _screen_mat: StandardMaterial3D
var _tv_t := 0.0
var link: Prop = null       # console -> tv
var seat_pos := Vector3.ZERO   # local, for sofa/bed

static func create(p_kind: String, parent: Node3D, pos: Vector3, yaw := 0.0) -> Prop:
	var p := Prop.new()
	p.kind = p_kind
	p.name = "Prop_" + p_kind
	p.position = pos
	p.rotation.y = yaw
	p.set_meta("dynamic", true)     # never merged into static batches
	parent.add_child(p)
	p._build()
	return p

func _part(nm: String) -> Node3D:
	return parts.get(nm, null)

const GLB_IDS := {"console": "console_home"}
var glb := false

func _build() -> void:
	var g := AssetHook.instance("item", GLB_IDS.get(kind, kind)) if kind in ["fridge", "toaster", "kettle", "tv", "console", "sofa", "bed", "chair"] else null
	if g:
		glb = true
		var holder: Node3D = self
		if kind == "tv":
			# the GLB TV stands on a low wooden cabinet (the console sits on it too)
			Mat.box(self, Vector3(1.5, 0.5, 0.45), Vector3(0, 0.25, 0), Mat.tex("wood_floor", Color(0.5, 0.35, 0.22), 1.0), true)
			holder = Node3D.new()
			holder.position.y = 0.5
			add_child(holder)
		holder.add_child(g)
		for nm in ["door_top", "door_bottom", "lever", "lid", "button", "screen", "flap", "spout"]:
			var f := AssetHook.find(g, nm)
			if f:
				parts[nm] = f
		match kind:
			"toaster":
				# slot empties -> pivots that move a bread slice up and down (slice is thin along Z)
				for pair in [["slot_1", "slot_l"], ["slot_2", "slot_r"]]:
					var e := AssetHook.find(g, pair[0])
					var piv := Node3D.new()
					piv.name = pair[1]
					var ep: Vector3 = to_local(e.global_position) if e and e.is_inside_tree() else (e.position if e else Vector3.ZERO)
					piv.position = Vector3(ep.x, 0.07, ep.z)
					add_child(piv)
					var slice := Mat.box(piv, Vector3(0.1, 0.11, 0.016), Vector3(0, ep.y - 0.07 + 0.02, 0), Mat.col(Color(0.92, 0.82, 0.62), 0.9))
					slice.name = "slice"
					piv.visible = false
					parts[pair[1]] = piv
			"fridge":
				var stock := Node3D.new()
				stock.name = "stock"
				add_child(stock)
				parts["stock"] = stock
			"sofa":
				var s2 := AssetHook.find(g, "sit_2")
				seat_pos = Vector3(s2.position.x, 0, s2.position.z + 0.45) if s2 else Vector3(0, 0, 0.55)
			"bed":
				seat_pos = Vector3(0.95, 0, 0)
			"tv":
				var scr = parts.get("screen")
				if scr is MeshInstance3D:
					_screen_mat = StandardMaterial3D.new()
					_screen_mat.albedo_color = Color(0.02, 0.02, 0.03)
					_screen_mat.roughness = 0.1
					_screen_mat.emission_enabled = true
					_screen_mat.emission = Color(0, 0, 0)
					(scr as MeshInstance3D).material_override = _screen_mat
				var lab := Mat.label3d(self, "", Vector3(0, 0.5 + (scr.position.y if scr else 0.43), 0.06), 22, Color.WHITE, 0, 4)
				lab.name = "tv_text"
				parts["tv_text"] = lab
		if parts.has("lever"):
			state["lever_y"] = (parts["lever"] as Node3D).position.y
		if kind in ["fridge", "sofa", "bed", "tv", "console"]:
			Mat.add_box_collider(self, _collider_size(), Vector3(0, _collider_size().y / 2.0, 0))
		if kind == "chair":
			radius = 1.1
			seat_pos = Vector3(0, 0, 0.05)
		_after_build()
		if parts.has("lever"):
			state["lever_y"] = (parts["lever"] as Node3D).position.y
		if kind == "kettle" and parts.has("spout"):
			_steam.position = (parts["spout"] as Node3D).position + Vector3(0, 0.03, 0)
		return
	match kind:
		"fridge": _b_fridge()
		"toaster": _b_toaster()
		"kettle": _b_kettle()
		"tv": _b_tv()
		"console": _b_console()
		"sofa": _b_sofa()
		"bed": _b_bed()
		"atm": _b_atm()
		"gun_dealer": _b_gun_dealer()
		"target": _b_target()
		"kiosk": _b_kiosk()
		"chair": _b_chair()
		"barber_chair": _b_barber_chair()
		"clothes_rack": radius = 1.3
		"prayer": _b_prayer()
	_after_build()

func _collider_size() -> Vector3:
	match kind:
		"console": return Vector3(0.35, 0.08, 0.25)
		"fridge": return Vector3(0.75, 1.8, 0.7)
		"sofa": return Vector3(2.0, 0.8, 0.85)
		"bed": return Vector3(1.6 if glb else 1.0, 0.55, 2.0)
		"tv": return Vector3(1.4, 0.6, 0.45)
		"atm": return Vector3(0.8, 1.7, 0.6)
	return Vector3(0.4, 0.4, 0.4)

func _after_build() -> void:
	match kind:
		"toaster":
			state = {"bread": 0, "phase": "empty", "t": 0.0}
			radius = 1.4
			_glow = Node3D.new()
			add_child(_glow)
			Mat.box(_glow, Vector3(0.2, 0.02, 0.1), Vector3(0, 0.16, 0), Mat.col(Color(1, 0.4, 0.05), 0.9, 0, Color(1, 0.35, 0.05), 3.0))
			_glow.visible = false
		"kettle":
			state = {"phase": "cold", "t": 0.0}
			radius = 1.4
			_steam = CPUParticles3D.new()
			_steam.amount = 14
			_steam.lifetime = 1.4
			_steam.emitting = false
			_steam.direction = Vector3(0, 1, 0)
			_steam.spread = 12.0
			_steam.initial_velocity_min = 0.25
			_steam.initial_velocity_max = 0.45
			_steam.gravity = Vector3(0, 0.15, 0)
			_steam.scale_amount_min = 0.5
			_steam.scale_amount_max = 1.2
			var sm := SphereMesh.new()
			sm.radius = 0.03
			sm.height = 0.06
			sm.radial_segments = 6
			sm.rings = 3
			_steam.mesh = sm
			_steam.material_override = Mat.col(Color(1, 1, 1, 0.35), 1.0)
			_steam.position = Vector3(0.09, 0.27, 0)
			add_child(_steam)
		"fridge":
			state = {"open": false}
			radius = 1.8
		"tv":
			state = {"on": false, "ch": 0}
			radius = 2.6
		"console":
			radius = 2.4
		"sofa":
			state = {"sitting": false}
			radius = 1.6
		"bed":
			radius = 1.8
		"gun_dealer":
			radius = 2.6
		"target":
			state = {"down": false}
			radius = 0.0       # not interactable, only shot at
		"atm":
			radius = 1.5
		"kiosk":
			radius = 2.4

# ------------------------------------------------------------------ placeholders
func _b_fridge() -> void:
	var white := Mat.col(Color(0.92, 0.93, 0.94), 0.3, 0.3)
	var inner := Mat.col(Color(0.97, 0.98, 1.0), 0.6, 0, Color(0.85, 0.92, 1.0), 0.4)
	# carcass: back, sides, top, bottom, divider (open front so the inside shows)
	Mat.box(self, Vector3(0.75, 1.8, 0.04), Vector3(0, 0.9, -0.33), white)
	for sx in [-1.0, 1.0]:
		Mat.box(self, Vector3(0.04, 1.8, 0.7), Vector3(sx * 0.355, 0.9, 0), white)
	Mat.box(self, Vector3(0.75, 0.04, 0.7), Vector3(0, 1.78, 0), white)
	Mat.box(self, Vector3(0.75, 0.08, 0.7), Vector3(0, 0.04, 0), white)
	Mat.box(self, Vector3(0.68, 0.04, 0.64), Vector3(0, 1.22, 0), white)
	Mat.box(self, Vector3(0.67, 1.1, 0.01), Vector3(0, 0.66, -0.3), inner)
	Mat.box(self, Vector3(0.67, 0.5, 0.01), Vector3(0, 1.48, -0.3), inner)
	for y in [0.45, 0.8]:
		Mat.box(self, Vector3(0.66, 0.015, 0.6), Vector3(0, y, 0), Mat.glass(Color(0.85, 0.92, 1.0, 0.5)))
	Mat.add_box_collider(self, Vector3(0.75, 1.8, 0.66), Vector3(0, 0.9, -0.02))
	var stock := Node3D.new()
	stock.name = "stock"
	add_child(stock)
	parts["stock"] = stock
	# doors: pivot on the right hinge (local +x edge), panel extends to -x
	for d in [["door_top", 1.22, 0.56], ["door_bottom", 0.06, 1.14]]:
		var piv := Node3D.new()
		piv.name = d[0]
		piv.position = Vector3(0.375, d[1], 0.36)
		add_child(piv)
		Mat.box(piv, Vector3(0.75, d[2], 0.05), Vector3(-0.375, d[2] / 2.0, 0.0), white)
		Mat.box(piv, Vector3(0.03, d[2] * 0.6, 0.04), Vector3(-0.68, d[2] / 2.0, 0.045), Mat.col(Color(0.6, 0.62, 0.65), 0.2, 0.9))
		parts[d[0]] = piv
	Mat.label3d(parts["door_top"], "یخچال", Vector3(-0.375, 0.42, 0.03), 14, Color(0.3, 0.3, 0.35), 0, 0)

## Local AABB of everything visible under `root` (in root's space, before scaling).
static func node_aabb(root: Node3D) -> AABB:
	var out := AABB()
	var first := true
	var stack: Array = [[root, Transform3D()]]
	while not stack.is_empty():
		var e: Array = stack.pop_back()
		var nd: Node = e[0]
		var xf: Transform3D = e[1]
		for c in nd.get_children():
			if c is Node3D:
				var cx: Transform3D = xf * (c as Node3D).transform
				if c is MeshInstance3D and (c as MeshInstance3D).mesh:
					var bb: AABB = cx * (c as MeshInstance3D).mesh.get_aabb()
					out = bb if first else out.merge(bb)
					first = false
				stack.append([c, cx])
	return out

## v0.4: food is packed shelf by shelf with real item sizes (it used to be laid out on a fixed
## 9 cm grid, so bottles and bread intersected each other and the shelves).
## Each shelf: [floor y, free height, item ids]. Items are scaled down to fit the shelf height and
## placed left to right with a 2 cm gap, then in a second row behind; anything that still does not
## fit is skipped (the count stays in GameState.fridge, only the display is capped).
func refresh_fridge_stock() -> void:
	var st: Node3D = _part("stock")
	if st == null:
		return
	for c in st.get_children():
		c.queue_free()
	var x_min := -0.29 if glb else -0.31
	var x_max := 0.29 if glb else 0.31
	var z_front := 0.27 if glb else 0.27
	var z_back := -0.27 if glb else -0.29
	var shelves: Array
	if glb:
		shelves = [[0.30, 0.30, ["water", "milk", "juice"]], [0.63, 0.25, ["cheese", "apple"]], [0.91, 0.29, ["bread"]]]
	else:
		shelves = [[0.09, 0.34, ["water", "milk", "juice"]], [0.46, 0.32, ["cheese", "apple"]], [0.81, 0.39, ["bread"]]]
	for sh in shelves:
		var y0: float = sh[0]
		var hmax: float = sh[1] - 0.02
		var x := x_min
		var z_row := z_front
		var row_depth := 0.0
		for id in sh[2]:
			for i in min(int(GameState.fridge.get(id, 0)), 4):
				var it := Items.make(id)
				var bb := node_aabb(it)
				var sc := 1.0
				# lay long items (sangak, bread) along x; fit height and the shelf depth
				if bb.size.y > 0.001:
					sc = min(1.0, hmax / bb.size.y)
				if bb.size.z * sc > (z_front - z_back) * 0.9:
					sc = min(sc, (z_front - z_back) * 0.9 / bb.size.z)
				if bb.size.x * sc > (x_max - x_min):
					sc = min(sc, (x_max - x_min) / bb.size.x)
				var w := bb.size.x * sc
				var d := bb.size.z * sc
				if x + w > x_max:
					x = x_min
					z_row -= row_depth + 0.02
					row_depth = 0.0
				if z_row - d < z_back:
					it.free()
					break
				it.scale = Vector3.ONE * sc
				# put the AABB's min corner at (x, y0, z_row - d)
				it.position = Vector3(x - bb.position.x * sc, y0 - bb.position.y * sc, z_row - d - bb.position.z * sc)
				it.set_meta("packed_aabb", AABB(Vector3(x, y0, z_row - d), Vector3(w, bb.size.y * sc, d)))
				st.add_child(it)
				x += w + 0.02
				row_depth = max(row_depth, d)

func _b_toaster() -> void:
	var chrome := Mat.col(Color(0.78, 0.8, 0.82), 0.18, 0.95)
	Mat.box(self, Vector3(0.28, 0.17, 0.16), Vector3(0, 0.085, 0), chrome)
	Mat.box(self, Vector3(0.3, 0.02, 0.18), Vector3(0, 0.01, 0), Mat.col(Color(0.1, 0.1, 0.1), 0.5))
	for sx in [-0.05, 0.05]:
		Mat.box(self, Vector3(0.025, 0.005, 0.12), Vector3(sx, 0.171, 0), Mat.col(Color(0.05, 0.05, 0.05), 0.9))
	for nm in ["slot_l", "slot_r"]:
		var sl := Node3D.new()
		sl.name = nm
		sl.position = Vector3(-0.05 if nm == "slot_l" else 0.05, 0.06, 0)
		add_child(sl)
		var slice := Mat.box(sl, Vector3(0.018, 0.11, 0.1), Vector3(0, 0.05, 0), Mat.col(Color(0.92, 0.82, 0.62), 0.9))
		slice.name = "slice"
		sl.visible = false
		parts[nm] = sl
	var lev := Node3D.new()
	lev.name = "lever"
	lev.position = Vector3(0.15, 0.14, 0)
	add_child(lev)
	Mat.box(lev, Vector3(0.04, 0.02, 0.05), Vector3(0.015, 0, 0), Mat.col(Color(0.08, 0.08, 0.08), 0.4))
	parts["lever"] = lev
	Mat.box(self, Vector3(0.006, 0.12, 0.02), Vector3(0.142, 0.09, 0), Mat.col(Color(0.15, 0.15, 0.15), 0.6))

func _b_kettle() -> void:
	var steel := Mat.col(Color(0.75, 0.77, 0.8), 0.2, 0.9)
	Mat.cyl(self, 0.1, 0.1, 0.02, Vector3(0, 0.01, 0), Mat.col(Color(0.1, 0.1, 0.1), 0.5), 16)
	Mat.cyl(self, 0.075, 0.095, 0.2, Vector3(0, 0.12, 0), steel, 16)
	var lid := Node3D.new()
	lid.name = "lid"
	lid.position = Vector3(0, 0.22, 0)
	add_child(lid)
	Mat.cyl(lid, 0.05, 0.075, 0.03, Vector3(0, 0.015, 0), steel, 16)
	Mat.sphere(lid, 0.015, Vector3(0, 0.04, 0), Mat.col(Color(0.1, 0.1, 0.1), 0.4), Vector3.ONE, 8)
	parts["lid"] = lid
	var sp := Mat.cyl(self, 0.012, 0.022, 0.12, Vector3(0.1, 0.17, 0), steel, 8)
	sp.rotation.z = -0.9
	var h := Mat.box(self, Vector3(0.03, 0.14, 0.03), Vector3(-0.11, 0.14, 0), Mat.col(Color(0.1, 0.1, 0.1), 0.5))
	h.name = "handle"
	var bt := Mat.box(self, Vector3(0.025, 0.02, 0.025), Vector3(-0.115, 0.225, 0), Mat.col(Color(0.3, 0.05, 0.05), 0.4))
	bt.name = "button"
	parts["button"] = bt
	# samovar-style tea pot on top of the counter next to it
	Mat.cyl(self, 0.04, 0.06, 0.09, Vector3(-0.28, 0.045, 0), Mat.col(Color(0.9, 0.9, 0.95), 0.2), 12)
	Mat.label3d(self, "چای", Vector3(-0.28, 0.13, 0.065), 10, Color(0.4, 0.15, 0.05), 0, 0)

func _b_tv() -> void:
	var wood := Mat.tex("wood_floor", Color(0.5, 0.35, 0.22), 1.0)
	Mat.box(self, Vector3(1.5, 0.5, 0.45), Vector3(0, 0.25, 0), wood, true)
	Mat.box(self, Vector3(1.25, 0.72, 0.05), Vector3(0, 0.95, -0.05), Mat.col(Color(0.05, 0.05, 0.06), 0.3, 0.3))
	Mat.box(self, Vector3(0.3, 0.12, 0.2), Vector3(0, 0.56, -0.05), Mat.col(Color(0.05, 0.05, 0.06), 0.3, 0.3))
	_screen_mat = StandardMaterial3D.new()
	_screen_mat.albedo_color = Color(0.02, 0.02, 0.03)
	_screen_mat.roughness = 0.1
	_screen_mat.emission_enabled = true
	_screen_mat.emission = Color(0, 0, 0)
	var scr := Mat.box(self, Vector3(1.18, 0.66, 0.01), Vector3(0, 0.95, -0.02), _screen_mat)
	scr.name = "screen"
	parts["screen"] = scr
	var lab := Mat.label3d(self, "", Vector3(0, 0.95, -0.01), 22, Color.WHITE, 0, 4)
	lab.name = "tv_text"
	parts["tv_text"] = lab

func _b_console() -> void:
	Mat.box(self, Vector3(0.32, 0.06, 0.24), Vector3(0, 0.03, 0), Mat.col(Color(0.92, 0.92, 0.94), 0.3))
	Mat.box(self, Vector3(0.2, 0.005, 0.02), Vector3(0, 0.061, 0.11), Mat.col(Color(0.1, 0.4, 1.0), 0.3, 0, Color(0.2, 0.5, 1.0), 2.0))
	var pad := Mat.box(self, Vector3(0.14, 0.03, 0.08), Vector3(0.3, 0.015, 0.2), Mat.col(Color(0.1, 0.1, 0.12), 0.5))
	pad.rotation.y = 0.4
	Mat.label3d(self, "کنسول", Vector3(0, 0.08, 0.13), 10, Color(0.2, 0.2, 0.25), 0, 0)

func _b_sofa() -> void:
	var fabric := Mat.col(Color(0.45, 0.2, 0.15), 0.95)
	Mat.box(self, Vector3(2.0, 0.42, 0.85), Vector3(0, 0.21, 0), Mat.col(Color(0.3, 0.14, 0.1), 0.9))
	for i in 3:
		Mat.box(self, Vector3(0.62, 0.12, 0.7), Vector3(-0.64 + i * 0.64, 0.48, 0.05), fabric)
	Mat.box(self, Vector3(2.0, 0.5, 0.2), Vector3(0, 0.67, -0.33), fabric)
	for sx in [-1.0, 1.0]:
		Mat.box(self, Vector3(0.16, 0.25, 0.85), Vector3(sx * 0.95, 0.55, 0), fabric)
	Mat.box(self, Vector3(0.4, 0.3, 0.12), Vector3(-0.6, 0.66, -0.18), Mat.col(Color(0.85, 0.7, 0.3), 0.9))
	Mat.add_box_collider(self, Vector3(2.0, 0.8, 0.85), Vector3(0, 0.4, 0))
	seat_pos = Vector3(0, 0, 0.62)

func _b_bed() -> void:
	Mat.box(self, Vector3(1.0, 0.35, 2.0), Vector3(0, 0.18, 0), Mat.tex("wood_floor", Color(0.45, 0.3, 0.2), 1.0), true)
	Mat.box(self, Vector3(0.95, 0.15, 1.95), Vector3(0, 0.42, 0), Mat.col(Color(0.95, 0.95, 0.9), 0.9))
	Mat.box(self, Vector3(0.97, 0.06, 1.2), Vector3(0, 0.52, 0.35), Mat.col(Color(0.2, 0.35, 0.6), 0.95))
	Mat.box(self, Vector3(0.6, 0.12, 0.35), Vector3(0, 0.56, -0.75), Mat.col(Color(1, 1, 1), 0.9))
	Mat.box(self, Vector3(1.0, 0.7, 0.06), Vector3(0, 0.5, -1.0), Mat.tex("wood_floor", Color(0.45, 0.3, 0.2), 1.0))
	seat_pos = Vector3(0.75, 0, 0)

## v0.5: café/restaurant chair (faces +Z; the table is in front of it).
func _b_chair() -> void:
	radius = 1.1
	var wood := Mat.tex("wood_floor", Color(0.5, 0.32, 0.2), 1.0, 0.6)
	Mat.box(self, Vector3(0.45, 0.05, 0.45), Vector3(0, 0.46, 0), wood)
	for sx in [-0.19, 0.19]:
		for sz in [-0.19, 0.19]:
			Mat.box(self, Vector3(0.04, 0.46, 0.04), Vector3(sx, 0.23, sz), wood)
	Mat.box(self, Vector3(0.45, 0.45, 0.04), Vector3(0, 0.7, -0.21), wood)
	seat_pos = Vector3(0, 0, 0.05)

## v0.5: a prayer spot in the mosque: a single prayer rug with a mohr (clay tablet).
func _b_prayer() -> void:
	radius = 1.0
	Mat.box(self, Vector3(0.75, 0.015, 1.2), Vector3(0, 0.045, 0), Mat.col(Color(0.2, 0.3, 0.55), 0.95))
	Mat.box(self, Vector3(0.6, 0.016, 1.05), Vector3(0, 0.047, 0), Mat.col(Color(0.55, 0.12, 0.12), 0.95))
	Mat.cyl(self, 0.04, 0.04, 0.012, Vector3(0, 0.06, 0.45), Mat.col(Color(0.55, 0.45, 0.35), 0.9), 10)
	seat_pos = Vector3(0, 0, -0.2)

func _b_barber_chair() -> void:
	radius = 1.3
	var red := Mat.col(Color(0.55, 0.08, 0.08), 0.4, 0.1)
	var chrome := Mat.col(Color(0.8, 0.8, 0.82), 0.2, 0.9)
	Mat.cyl(self, 0.25, 0.3, 0.06, Vector3(0, 0.03, 0), chrome)
	Mat.cyl(self, 0.06, 0.06, 0.4, Vector3(0, 0.25, 0), chrome)
	Mat.box(self, Vector3(0.55, 0.12, 0.55), Vector3(0, 0.5, 0), red)
	Mat.box(self, Vector3(0.55, 0.65, 0.1), Vector3(0, 0.85, -0.25), red)
	for sx in [-1.0, 1.0]:
		Mat.box(self, Vector3(0.07, 0.06, 0.45), Vector3(sx * 0.3, 0.7, 0), chrome)
	Mat.box(self, Vector3(0.4, 0.04, 0.2), Vector3(0, 0.2, 0.35), chrome)
	Mat.add_box_collider(self, Vector3(0.6, 0.6, 0.6), Vector3(0, 0.3, 0))
	seat_pos = Vector3(0, 0.08, 0.05)

func _b_atm() -> void:
	Mat.box(self, Vector3(0.8, 1.7, 0.6), Vector3(0, 0.85, 0), Mat.col(Color(0.08, 0.25, 0.55), 0.4, 0.4), true)
	Mat.box(self, Vector3(0.5, 0.35, 0.02), Vector3(0, 1.25, 0.31), Mat.col(Color(0.1, 0.4, 0.3), 0.2, 0, Color(0.3, 1.0, 0.6), 1.2))
	Mat.box(self, Vector3(0.4, 0.15, 0.08), Vector3(0, 0.95, 0.32), Mat.col(Color(0.7, 0.72, 0.75), 0.3, 0.8))
	Mat.label3d(self, "عابربانک", Vector3(0, 1.56, 0.31), 20, Color.WHITE, 0, 4)

func _b_gun_dealer() -> void:
	# a shady stall: crates, a table with a cloth, a single bulb
	var crate := Mat.tex("wood_floor", Color(0.45, 0.35, 0.22), 1.0)
	Mat.box(self, Vector3(1.8, 0.85, 0.7), Vector3(0, 0.42, 0), crate, true)
	Mat.box(self, Vector3(1.85, 0.03, 0.75), Vector3(0, 0.86, 0), Mat.col(Color(0.15, 0.2, 0.12), 0.95))
	for i in 3:
		Mat.box(self, Vector3(0.7, 0.6, 0.6), Vector3(-1.4 + i * 0.1, 0.3 + i * 0.6, -0.9), crate, i == 0)
	var p := Items.make("pistol")
	p.position = Vector3(-0.4, 0.9, 0.0)
	p.rotation = Vector3(-PI / 2, 0.6, 0)
	add_child(p)
	var s := Items.make("smg")
	s.position = Vector3(0.35, 0.9, 0.05)
	s.rotation = Vector3(-PI / 2, -0.3, 0)
	add_child(s)
	var bulb := OmniLight3D.new()
	bulb.position = Vector3(0, 2.6, 0.3)
	bulb.omni_range = 6.0
	bulb.light_energy = 1.4
	bulb.light_color = Color(1.0, 0.75, 0.45)
	add_child(bulb)
	Mat.sphere(self, 0.06, Vector3(0, 2.6, 0.3), Mat.col(Color(1, 0.9, 0.6), 0.3, 0, Color(1, 0.8, 0.5), 4.0))
	var k := Humanoid.new()
	k.position = Vector3(0, 0, -0.75)
	add_child(k)
	var r := RandomNumberGenerator.new()
	r.seed = 9090
	var lk: Dictionary = Humanoid.random_look(r, 0.0)
	lk["jacket"] = "leather"
	lk["jacket_col"] = "1a1a1a"
	lk["hat"] = "beanie"
	lk["hat_col"] = "22252b"
	lk["acc"] = ["sunglasses", "chain"]
	lk["beard"] = "full"
	k.apply_appearance(lk)
	k.talking = true
	parts["keeper"] = k

func _b_target() -> void:
	var piv := Node3D.new()
	piv.name = "plate"
	add_child(piv)
	parts["plate"] = piv
	Mat.box(self, Vector3(0.1, 0.1, 0.1), Vector3(0, 0.05, 0), Mat.col(Color(0.3, 0.3, 0.3), 0.6, 0.6))
	Mat.box(piv, Vector3(0.05, 1.0, 0.05), Vector3(0, 0.5, 0), Mat.col(Color(0.3, 0.3, 0.3), 0.6, 0.6))
	var face := Mat.cyl(piv, 0.32, 0.32, 0.03, Vector3(0, 1.25, 0), Mat.col(Color(0.95, 0.95, 0.9), 0.8), 20)
	face.rotation.x = PI / 2
	var ring := Mat.cyl(piv, 0.22, 0.22, 0.035, Vector3(0, 1.25, 0), Mat.col(Color(0.85, 0.15, 0.1), 0.8), 20)
	ring.rotation.x = PI / 2
	var eye := Mat.cyl(piv, 0.09, 0.09, 0.04, Vector3(0, 1.25, 0), Mat.col(Color(0.95, 0.95, 0.9), 0.8), 16)
	eye.rotation.x = PI / 2
	var sb := StaticBody3D.new()
	sb.collision_layer = 8
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.66, 0.66, 0.1)
	cs.shape = bs
	cs.position = Vector3(0, 1.25, 0)
	sb.add_child(cs)
	sb.set_meta("target", self)
	piv.add_child(sb)

func _b_kiosk() -> void:
	var g := Mat.col(Color(0.15, 0.4, 0.22), 0.6)
	Mat.box(self, Vector3(2.2, 2.3, 1.6), Vector3(0, 1.15, 0), g, true)
	Mat.box(self, Vector3(2.4, 0.12, 1.9), Vector3(0, 2.36, 0.1), Mat.col(Color(0.1, 0.3, 0.15), 0.6))
	Mat.box(self, Vector3(1.6, 0.9, 0.04), Vector3(0, 1.5, 0.81), Mat.glass(Color(0.6, 0.75, 0.8, 0.4)))
	for i in 6:
		var mag := Mat.box(self, Vector3(0.22, 0.3, 0.01), Vector3(-0.6 + i * 0.24, 1.0, 0.82), Mat.col([Color(0.9, 0.2, 0.2), Color(0.2, 0.4, 0.9), Color(0.95, 0.8, 0.2), Color(0.95, 0.95, 0.95)][i % 4], 0.7))
		mag.rotation.x = -0.15
	Mat.label3d(self, "دکه روزنامه", Vector3(0, 2.05, 0.82), 30, Color(1, 0.95, 0.6), 0, 4)

# ------------------------------------------------------------------ interaction
## Context actions offered when the player is near: [[id, label], ...]; first = main button.
const FRIDGE_IDS := ["bread", "cheese", "water", "milk", "juice", "apple"]

func actions(main) -> Array:
	match kind:
		"fridge":
			if not state.open:
				return [["open", "باز کردن یخچال"]]
			var a := []
			for id in ["bread", "cheese", "water", "milk", "juice", "apple"]:
				if GameState.fridge.get(id, 0) > 0:
					a.append(["take_" + id, "برداشتن " + Items.name_fa(id)])
			var can_store := false
			for id in FRIDGE_IDS:
				if GameState.count(id) > 0:
					can_store = true
			if can_store:
				a.append(["store", "گذاشتن خریدها در یخچال"])
			a.append(["close", "بستن در یخچال"])
			return a
		"toaster":
			match state.phase:
				"empty", "loaded":
					var a2 := []
					if state.bread < 2 and (GameState.count("bread") > 0 or GameState.held == "bread"):
						a2.append(["insert", "گذاشتن نان در توستر"])
					if state.bread > 0:
						a2.append(["press", "پایین زدن اهرم توستر"])
					if a2.is_empty():
						a2.append(["hint", "توستر (اول از یخچال نان بردار)"])
					return a2
				"toasting":
					return [["wait", "در حال برشته شدن..."]]
				"done":
					return [["take", "برداشتن نان تست"]]
		"kettle":
			match state.phase:
				"cold": return [["boil", "روشن کردن کتری"]]
				"boiling": return [["wait", "آب دارد جوش می‌آید..."]]
				"ready": return [["pour", "ریختن یک لیوان چای"]]
		"tv":
			return [["tv", "خاموش کردن تلویزیون" if state.on else "روشن کردن تلویزیون"]] + ([["channel", "کانال بعدی"]] if state.on else [])
		"console":
			return [["play", "بازی با کنسول"]]
		"sofa":
			return [["sit", "نشستن روی مبل"]]
		"bed":
			return [["sleep", "خوابیدن روی تخت"], ["sit", "نشستن لب تخت"]]
		"atm":
			return [["atm", "عابربانک: برداشت پول نقد"]]
		"gun_dealer":
			return [["guns", "حرف زدن با فروشنده"]]
		"kiosk":
			return [["kiosk", "خرید از دکه"]]
		"chair":
			if GameState.held != "" and Items.def(GameState.held).has("dish"):
				return [["eat_here", "نشستن و خوردن " + Items.name_fa(GameState.held)], ["sit", "فقط نشستن"]]
			if GameState.held != "" and Items.is_consumable(GameState.held) and str(Items.def(GameState.held).get("kind", "")) != "med":
				return [["eat_here", "نشستن و خوردن " + Items.name_fa(GameState.held)], ["sit", "فقط نشستن"]]
			return [["sit", "نشستن"]]
		"barber_chair":
			return [["barber", "نشستن روی صندلی آرایشگاه"]]
		"prayer":
			return [["pray", "نماز خواندن"]]
		"clothes_rack":
			return [["rack", "برداشتن از رگال «" + str(state.get("label", "")) + "» و پرو"]]
	return []

func do_action(id: String, main) -> void:
	match kind:
		"fridge":
			if id == "open":
				_set_fridge(true)
			elif id == "close":
				_set_fridge(false)
			elif id == "store":
				var n := 0
				for fid in FRIDGE_IDS:
					while GameState.count(fid) > 0:
						if GameState.held == fid and GameState.count(fid) == 1:
							main.stow_item(true)
						GameState.take(fid)
						GameState.fridge[fid] = int(GameState.fridge.get(fid, 0)) + 1
						n += 1
				refresh_fridge_stock()
				main.hud.show_toast(GameState.fa_num(n) + " قلم در یخچال گذاشتی.")
			elif id.begins_with("take_"):
				var it := id.substr(5)
				if GameState.fridge.get(it, 0) > 0:
					GameState.fridge[it] -= 1
					GameState.give(it)
					refresh_fridge_stock()
					main.hold_item(it)
					main.hud.show_toast(Items.name_fa(it) + " برداشتی — توی دستت است.")
		"toaster":
			if id == "insert":
				if GameState.held == "bread":
					main.stow_item(true)
				if GameState.take("bread"):
					state.bread += 1
					var sl: Node3D = _part("slot_l" if state.bread == 1 else "slot_r")
					if sl:
						sl.visible = true
						sl.position.y = 0.12
						var tw := create_tween()
						tw.tween_property(sl, "position:y", 0.07, 0.25).set_trans(Tween.TRANS_QUAD)
					state.phase = "loaded"
			elif id == "press":
				_toaster_press()
			elif id == "take":
				for nm in ["slot_l", "slot_r"]:
					var s: Node3D = _part(nm)
					if s:
						s.visible = false
				GameState.give("toast", state.bread)
				main.hold_item("toast")
				main.hud.show_toast("نان تست داغ و برشته! دکمه «خوردن» را بزن.")
				state.bread = 0
				state.phase = "empty"
		"kettle":
			if id == "boil":
				state.phase = "boiling"
				state.t = 4.0
				_steam.emitting = true
				var b: Node3D = _part("button")
				if b is MeshInstance3D:
					(b as MeshInstance3D).material_override = Mat.col(Color(1, 0.2, 0.1), 0.3, 0, Color(1, 0.2, 0.1), 3.0)
				var lid: Node3D = _part("lid")
				if lid:
					var tw2 := create_tween().set_loops(8)
					tw2.tween_property(lid, "position:y", lid.position.y + 0.006, 0.12)
					tw2.tween_property(lid, "position:y", lid.position.y, 0.12)
			elif id == "pour":
				state.phase = "cold"
				_steam.emitting = false
				GameState.give("tea")
				main.hold_item("tea")
				main.hud.show_toast("یک چای داغ ریختی! دکمه «نوشیدن» را بزن.")
		"tv":
			if id == "tv":
				set_tv(not state.on)
			else:
				state.ch = (state.ch + 1) % 4
		"console":
			if link:
				link.set_tv(true)
			main.open_console_game(self)
		"chair":
			if id == "eat_here":
				main.eat_at_table(self)
			else:
				main.sit_on(self)
		"barber_chair":
			main.open_barber(self)
		"clothes_rack":
			main.try_on_rack(str(state.get("slot", "top")))
		"prayer":
			main.pray(self)
		"sofa", "bed":
			if id == "sit":
				main.sit_on(self)
			elif id == "sleep":
				main.sleep_in_bed(self)
		"atm":
			main.open_atm()
		"gun_dealer":
			main.open_gun_shop()
		"kiosk":
			main.open_kiosk()
	used.emit(self, id)

func _set_fridge(open: bool) -> void:
	state.open = open
	if open:
		refresh_fridge_stock()
	for nm in ["door_top", "door_bottom"]:
		var d: Node3D = _part(nm)
		if d:
			var tw := create_tween()
			tw.tween_property(d, "rotation:y", deg_to_rad(105.0) if open else 0.0, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _toaster_press() -> void:
	state.phase = "toasting"
	state.t = 5.0
	var lev: Node3D = _part("lever")
	if lev:
		var tw := create_tween()
		tw.tween_property(lev, "position:y", float(state.get("lever_y", 0.14)) - 0.07, 0.25).set_trans(Tween.TRANS_QUAD)
	for nm in ["slot_l", "slot_r"]:
		var s: Node3D = _part(nm)
		if s and s.visible:
			var t2 := create_tween()
			t2.tween_property(s, "position:y", 0.02, 0.25)
	if _glow:
		_glow.visible = true

func _toaster_pop() -> void:
	state.phase = "done"
	if _glow:
		_glow.visible = false
	var lev: Node3D = _part("lever")
	if lev:
		var tw := create_tween()
		tw.tween_property(lev, "position:y", float(state.get("lever_y", 0.14)), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for nm in ["slot_l", "slot_r"]:
		var s: Node3D = _part(nm)
		if s and s.visible:
			var sl = s.get_node_or_null("slice")
			if sl is MeshInstance3D:
				(sl as MeshInstance3D).material_override = Mat.col(Color(0.7, 0.42, 0.16), 0.85)
			var t2 := create_tween()
			t2.tween_property(s, "position:y", 0.16, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			t2.tween_property(s, "position:y", 0.1, 0.3).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	used.emit(self, "popped")

func set_tv(on: bool) -> void:
	state.on = on
	_tv_t = 0.0
	if _screen_mat:
		_screen_mat.emission = Color(0.2, 0.3, 0.5) if on else Color(0, 0, 0)
		_screen_mat.emission_energy_multiplier = 1.2
	var l = parts.get("tv_text")
	if l:
		(l as Label3D).text = "" if not on else "شبکه ۳"

const CHANNELS := [["شبکه ۳ — فوتبال", Color(0.15, 0.55, 0.2)], ["شبکه نسیم — طنز", Color(0.7, 0.45, 0.1)],
	["شبکه خبر", Color(0.1, 0.2, 0.55)], ["شبکه پویا — کارتون", Color(0.6, 0.2, 0.55)]]

func _process(delta: float) -> void:
	match kind:
		"toaster":
			if state.phase == "toasting":
				state.t -= delta
				if _glow:
					_glow.scale.y = 1.0 + sin(Time.get_ticks_msec() * 0.02) * 0.2
				if state.t <= 0.0:
					_toaster_pop()
		"kettle":
			if state.phase == "boiling":
				state.t -= delta
				if state.t <= 0.0:
					state.phase = "ready"
					var b: Node3D = _part("button")
					if b is MeshInstance3D:
						(b as MeshInstance3D).material_override = Mat.col(Color(0.3, 0.05, 0.05), 0.4)
					used.emit(self, "boiled")
		"tv":
			if state.on and _screen_mat:
				_tv_t += delta
				var ch: Array = CHANNELS[state.ch]
				var c: Color = ch[1]
				var flick := 0.85 + 0.15 * sin(_tv_t * 7.0) * sin(_tv_t * 2.3)
				_screen_mat.emission = c * flick
				var l = parts.get("tv_text")
				if l:
					(l as Label3D).text = ch[0]
		"target":
			pass

## Shooting-range target: knocked flat when hit, pops back up.
func hit_target() -> void:
	if kind != "target" or state.down:
		return
	state.down = true
	var p: Node3D = _part("plate")
	var tw := create_tween()
	tw.tween_property(p, "rotation:x", -PI / 2, 0.18).set_trans(Tween.TRANS_QUAD)
	tw.tween_interval(2.5)
	tw.tween_property(p, "rotation:x", 0.0, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func(): state.down = false)
