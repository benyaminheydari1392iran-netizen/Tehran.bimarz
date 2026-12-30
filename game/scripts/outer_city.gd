class_name OuterCity
extends RefCounted
## v0.12: the rest of Tehran around the playable core (City keeps every shop, school and special
## building inside LIMX x LIMZ). Grows the map from 250 x 190 m to 730 x 550 m (about 8.5x):
## the core grid continues outward, two expressways (Hemmat to the north, Navvab-like to the south)
## and two 20 m boulevards cross it, and every new block is lined with apartment blocks.
##
## Cheap by design so phones keep up: each building is a handful of quads with a facade atlas
## (asset_tools/textures/make_outer_facades.py: 4 bays x 3 floors on the CC0 Poly Haven scans,
## plus a night-emission map), merged per 96 m tile into one mesh per style. ~20 triangles a
## building, one collision box each. North of the city the blocks are taller (north Tehran
## towers), south they are low brick houses.

const LX := 365.0
const LZ := 275.0
const CELL := 96.0
const CORE := Rect2(-125.5, -95.5, 251.0, 191.0)
## x-running roads [z, width] and z-running roads [x, width], core roads included (they continue)
const XR := [[-220.0, 24.0], [-160.0, 10.0], [-100.0, 10.0], [-60.0, 10.0], [0.0, 14.0], [60.0, 10.0],
	[100.0, 10.0], [160.0, 10.0], [220.0, 24.0]]
const ZR := [[-310.0, 10.0], [-250.0, 20.0], [-190.0, 10.0], [-130.0, 10.0], [-90.0, 10.0], [-30.0, 10.0],
	[30.0, 10.0], [90.0, 10.0], [130.0, 10.0], [190.0, 10.0], [250.0, 20.0], [310.0, 10.0]]
const STYLES := ["travertine", "brick", "plaster", "modern"]
const BAY_W := 12.8      # one atlas tile = 4 bays of 3.2 m
const FLOOR_H := 3.1
const TILE_H := 9.3      # 3 floors
const SHOP_H := 3.6

var city: City
var rng := RandomNumberGenerator.new()
var blocks: Array = []           # Rect2 of every outer block (for the map)
var emit_mats: Array = []        # facade materials whose night glow main.gd switches
var _st := {}                    # "cx|cz|style|kind" -> SurfaceTool
var _bodies := {}                # "cx|cz" -> StaticBody3D
var _mats := {}
var lod_begin := 0.0             # > 0: this instance holds far stand-ins (HLOD) for the core's detailed blocks

static func all_xroads() -> Array:
	return XR

static func all_zroads() -> Array:
	return ZR

func build(p_city: City) -> void:
	city = p_city
	rng.seed = 7351
	_materials()
	for r: Rect2 in _block_rects():
		if CORE.has_point(r.get_center()):
			continue
		blocks.append(r)
		_block(r)
	_core_edges()
	_road_ends()
	_markings()
	_streetside()
	_azadi(Vector3(-LX + 22.0, City.SLAB, 0.0))
	_commit()

# ------------------------------------------------------------------ layout
func _edges(lines: Array, lim: float) -> Array:
	var cuts := [-lim]
	for l in lines:
		cuts.append(l[0] - l[1] / 2.0)
		cuts.append(l[0] + l[1] / 2.0)
	cuts.append(lim)
	var out := []
	for i in range(0, cuts.size(), 2):
		if cuts[i + 1] - cuts[i] > 6.0:
			out.append([cuts[i], cuts[i + 1]])
	return out

func _block_rects() -> Array:
	var out := []
	for xs in _edges(ZR, LX):
		for zs in _edges(XR, LZ):
			out.append(Rect2(xs[0], zs[0], xs[1] - xs[0], zs[1] - zs[0]))
	return out

func _district_floors(z: float) -> int:
	var r := rng.randf()
	if z < -170.0:          # north: towers toward the mountains
		return rng.randi_range(14, 26) if r < 0.25 else rng.randi_range(7, 13)
	if z > 170.0:           # south: low brick houses
		return rng.randi_range(2, 4) if r < 0.8 else rng.randi_range(5, 6)
	return rng.randi_range(3, 5) if r < 0.35 else (rng.randi_range(6, 9) if r < 0.9 else rng.randi_range(10, 14))

func _district_style(z: float, floors: int) -> String:
	var r := rng.randf()
	if floors >= 12:
		return "modern" if r < 0.6 else "travertine"
	if z > 170.0:
		return "brick" if r < 0.6 else "plaster"
	if z < -170.0:
		return "travertine" if r < 0.5 else ("modern" if r < 0.75 else "plaster")
	return ["travertine", "brick", "plaster", "plaster", "modern"][rng.randi() % 5]

# ------------------------------------------------------------------ blocks
func _block(r: Rect2) -> void:
	var paving := Mat.tex("rectangular_paving", Color(0.85, 0.82, 0.78), 2.5, 0.8)
	var curb := Mat.tex("concrete_floor_02", Color(0.86, 0.86, 0.84), 1.0, 0.85)
	var c := Vector3(r.get_center().x, City.SLAB / 2.0, r.get_center().y)
	Mat.box(city, Vector3(r.size.x, City.SLAB, r.size.y), c, paving, true)
	for e in [[Vector3(r.size.x, 0.17, 0.3), Vector3(c.x, 0.085, r.position.y + 0.15)],
			[Vector3(r.size.x, 0.17, 0.3), Vector3(c.x, 0.085, r.end.y - 0.15)],
			[Vector3(0.3, 0.17, r.size.y), Vector3(r.position.x + 0.15, 0.085, c.z)],
			[Vector3(0.3, 0.17, r.size.y), Vector3(r.end.x - 0.15, 0.085, c.z)]]:
		Mat.box(city, e[0], e[1], curb)
	var inner := r.grow(-4.0)
	# one block in eleven is a neighbourhood park (lawn + plane trees)
	if rng.randf() < 0.09 and inner.size.x > 20 and inner.size.y > 20:
		var grass := Mat.col(Color(0.3, 0.46, 0.22), 0.95)
		Mat.box(city, Vector3(inner.size.x, 0.1, inner.size.y), Vector3(c.x, City.SLAB + 0.05, c.z), grass)
		var x := inner.position.x + 4.0
		while x < inner.end.x - 3.0:
			var z := inner.position.y + 4.0
			while z < inner.end.y - 3.0:
				if rng.randf() < 0.55:
					city._tree(Vector3(x + rng.randf_range(-1.5, 1.5), City.SLAB, z + rng.randf_range(-1.5, 1.5)))
				z += 9.0
			x += 9.0
		return
	var depth: float = min(14.0, inner.size.y / 2.0)
	var depth_x: float = min(14.0, inner.size.x / 2.0)
	_fill(Vector2(inner.position.x, inner.position.y), Vector2(1, 0), inner.size.x, depth, PI)
	_fill(Vector2(inner.end.x, inner.end.y), Vector2(-1, 0), inner.size.x, depth, 0.0)
	var zlen := inner.size.y - 2.0 * depth
	if zlen > 8.0:
		_fill(Vector2(inner.position.x, inner.end.y - depth), Vector2(0, -1), zlen, depth_x, -PI / 2)
		_fill(Vector2(inner.end.x, inner.position.y + depth), Vector2(0, 1), zlen, depth_x, PI / 2)

## start = front-left corner, dir = along the edge, face_yaw = which way the front looks
func _fill(start: Vector2, dir: Vector2, length: float, depth: float, face_yaw: float, check_reserved := false) -> void:
	var t := 0.0
	while t < length - 6.0:
		var w := rng.randf_range(10.0, 18.0)
		if length - t - w < 7.0:
			w = length - t
		var c := start + dir * (t + w / 2.0)
		var face := Vector2(sin(face_yaw), cos(face_yaw))
		var body := c - face * depth / 2.0
		var sx: float = abs(dir.x) * w + abs(dir.y) * depth
		var sz: float = abs(dir.y) * w + abs(dir.x) * depth
		var foot := Rect2(body.x - sx / 2.0, body.y - sz / 2.0, sx, sz)
		if not check_reserved or not city._is_reserved(foot):
			var floors := _district_floors(body.y)
			building(Vector3(body.x, City.SLAB, body.y), face_yaw, w - 0.3, depth, floors, _district_style(body.y, floors))
		t += w

## Adds one apartment block to its tile's merged meshes. pos = footprint centre on the ground.
func building(pos: Vector3, yaw: float, w: float, d: float, floors: int, style: String, collide := true) -> void:
	var h := floors * FLOOR_H + (0.6 if floors > 1 else 0.3)
	var b := Basis(Vector3.UP, yaw)
	var ax := b * Vector3(1, 0, 0)        # along the front
	var fz := b * Vector3(0, 0, 1)        # front normal
	var key := "%d|%d" % [floori(pos.x / CELL), floori(pos.z / CELL)]
	var shops := floors >= 2 and rng.randf() < 0.75
	var shop_v := rng.randi() % 2
	# four walls: front, right, back, left (each: centre offset, along axis, width, normal)
	var walls := [[fz * d / 2.0, ax, w, fz], [ax * w / 2.0, -fz, d, ax], [-fz * d / 2.0, -ax, w, -fz], [-ax * w / 2.0, fz, d, -ax]]
	for i in 4:
		var wl: Array = walls[i]
		var ctr: Vector3 = pos + wl[0]
		var along: Vector3 = wl[1]
		var ww: float = wl[2]
		var n: Vector3 = wl[3]
		var a := ctr - along * ww / 2.0
		var bb := ctr + along * ww / 2.0
		var u1 := ww / BAY_W
		var y0 := pos.y
		if shops and i == 0:
			_quad(key, "shop%d" % shop_v, a, bb, y0, y0 + SHOP_H, 0.0, u1, 1.0, 0.0, n)
			y0 += SHOP_H
		# upper floors: v measured down from the roof so whole floors line up under the cornice
		_quad(key, style, a, bb, y0, pos.y + h, 0.0, u1, (pos.y + h - y0) / TILE_H, 0.0, n)
	# roof
	var c1 := pos + ax * w / 2.0 + fz * d / 2.0 + Vector3(0, h, 0)
	var c2 := pos - ax * w / 2.0 + fz * d / 2.0 + Vector3(0, h, 0)
	var c3 := pos - ax * w / 2.0 - fz * d / 2.0 + Vector3(0, h, 0)
	var c4 := pos + ax * w / 2.0 - fz * d / 2.0 + Vector3(0, h, 0)
	var st := _surf(key, "roof")
	var tc := _tc(key)
	for v in [[c1, Vector2(0, 0)], [c3, Vector2(w / 4.0, d / 4.0)], [c2, Vector2(w / 4.0, 0)],
			[c1, Vector2(0, 0)], [c4, Vector2(0, d / 4.0)], [c3, Vector2(w / 4.0, d / 4.0)]]:
		st.set_normal(Vector3.UP)
		st.set_uv(v[1])
		st.add_vertex(v[0] - tc)
	# parapet + water tank on the roof, the way Tehran roofs look from the street
	if floors >= 3:
		_box(key, "roof", pos + Vector3(0, h + 0.35, 0) + fz * (d / 2.0 - 0.15), b, Vector3(w, 0.7, 0.3))
		_box(key, "roof", pos + Vector3(0, h + 0.35, 0) - fz * (d / 2.0 - 0.15), b, Vector3(w, 0.7, 0.3))
		if rng.randf() < 0.6:
			_box(key, "tank", pos + Vector3(rng.randf_range(-w / 3, w / 3), h + 0.75, 0), b, Vector3(1.1, 1.5, 1.1))
	if not collide:
		return
	# collision
	var body: StaticBody3D = _bodies.get(key)
	if body == null:
		body = StaticBody3D.new()
		body.name = "OuterBody_" + key.replace("|", "_")
		city.add_child(body)
		_bodies[key] = body
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(w, h, d)
	cs.shape = bs
	cs.transform = Transform3D(b, pos + Vector3(0, h / 2.0, 0))
	body.add_child(cs)

## Tile centre: vertices are stored relative to it so each tile's visibility range is measured
## from the tile itself, not from the world origin.
func _tc(key: String) -> Vector3:
	var p := key.split("|")
	return Vector3((int(p[0]) + 0.5) * CELL, 0.0, (int(p[1]) + 0.5) * CELL)

func _surf(key: String, kind: String) -> SurfaceTool:
	var k := key + "|" + kind
	if not _st.has(k):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_st[k] = st
	return _st[k]

func _quad(key: String, kind: String, a: Vector3, b: Vector3, y0: float, y1: float, u0: float, u1: float, v_bottom: float, v_top: float, n: Vector3) -> void:
	var st := _surf(key, kind)
	var tc := _tc(key)
	var p00 := Vector3(a.x, y0, a.z)
	var p10 := Vector3(b.x, y0, b.z)
	var p11 := Vector3(b.x, y1, b.z)
	var p01 := Vector3(a.x, y1, a.z)
	for v in [[p00, Vector2(u0, v_bottom)], [p11, Vector2(u1, v_top)], [p10, Vector2(u1, v_bottom)],
			[p00, Vector2(u0, v_bottom)], [p01, Vector2(u0, v_top)], [p11, Vector2(u1, v_top)]]:
		st.set_normal(n)
		st.set_uv(v[1])
		st.add_vertex(v[0] - tc)

func _box(key: String, kind: String, c: Vector3, b: Basis, s: Vector3) -> void:
	var st := _surf(key, kind)
	var tc := _tc(key)
	var hx := b * Vector3(s.x / 2.0, 0, 0)
	var hy := Vector3(0, s.y / 2.0, 0)
	var hz := b * Vector3(0, 0, s.z / 2.0)
	for f in [[hz, hx, hy], [-hz, -hx, hy], [hx, -hz, hy], [-hx, hz, hy], [hy, hx, -hz]]:
		var n: Vector3 = (f[0] as Vector3).normalized()
		var o: Vector3 = c + f[0]
		var p00: Vector3 = o - f[1] - f[2]
		var p10: Vector3 = o + f[1] - f[2]
		var p11: Vector3 = o + f[1] + f[2]
		var p01: Vector3 = o - f[1] + f[2]
		for v in [p00, p11, p10, p00, p01, p11]:
			st.set_normal(n)
			st.set_uv(Vector2(v.x + v.z, v.y) * 0.25)
			st.add_vertex(v - tc)

func _materials() -> void:
	for s in STYLES + ["shop0", "shop1"]:
		var base := "res://assets/tex/outer/%s.jpg" % (s if s.begins_with("shop") else s + "_up")
		var em := base.replace(".jpg", "_em.jpg")
		var m := StandardMaterial3D.new()
		m.albedo_texture = load(base)
		m.roughness = 0.8 if s != "modern" else 0.35
		m.metallic = 0.0 if s != "modern" else 0.3
		m.emission_enabled = true
		m.emission_texture = load(em)
		m.emission = Color(1.0, 0.78, 0.5)
		m.emission_energy_multiplier = 0.0
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_mats[s] = m
		emit_mats.append(m)
	_mats["roof"] = Mat.tex("concrete_floor_02", Color(0.72, 0.7, 0.68), 4.0, 0.95)
	_mats["tank"] = Mat.col(Color(0.78, 0.8, 0.82), 0.4, 0.6)

func _commit() -> void:
	var meshes := {}      # tile key -> ArrayMesh with one surface per kind
	var kinds := {}
	for k in _st:
		var parts: PackedStringArray = (k as String).split("|")
		var tile := parts[0] + "|" + parts[1]
		var kind := parts[2]
		var st: SurfaceTool = _st[k]
		st.index()
		var am: ArrayMesh = meshes.get(tile)
		if am == null:
			am = ArrayMesh.new()
			meshes[tile] = am
			kinds[tile] = []
		st.set_material(_mats[kind])
		st.commit(am)
	for tile in meshes:
		var mi := MeshInstance3D.new()
		mi.name = "Outer_" + (tile as String).replace("|", "_")
		mi.mesh = meshes[tile]
		mi.position = _tc(tile)
		mi.set_meta("dynamic", true)        # keep it out of main._merge_static (already merged)
		mi.set_meta("far", true)
		mi.visibility_range_end = 900.0
		if lod_begin > 0.0:
			mi.name = "HLOD_" + (tile as String).replace("|", "_")
			mi.visibility_range_begin = lod_begin
			mi.visibility_range_begin_margin = 10.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		city.add_child(mi)
	_st.clear()

## v0.12.1 HLOD: set up an instance that only collects stand-ins (call building(..., false), then commit()).
func start_lod(p_city: City, begin: float) -> void:
	city = p_city
	lod_begin = begin
	rng.seed = 99
	_materials()

func commit() -> void:
	_commit()

# ------------------------------------------------------------------ core blocks' outer faces
## The core's edge blocks used to back onto the map wall; now a road runs there, so line those
## edges with buildings too (skipping anything a special building reserved).
func _core_edges() -> void:
	for r: Rect2 in city._block_ranges():
		var inner := r.grow(-4.0)
		var depth: float = min(12.0, inner.size.y / 2.0)
		var depth_x: float = min(12.0, inner.size.x / 2.0)
		if r.position.y <= -City.LIMZ + 1:
			_fill(Vector2(inner.position.x, inner.position.y), Vector2(1, 0), inner.size.x, depth, PI, true)
		if r.end.y >= City.LIMZ - 1:
			_fill(Vector2(inner.end.x, inner.end.y), Vector2(-1, 0), inner.size.x, depth, 0.0, true)
		var zlen := inner.size.y - 2 * depth
		if zlen > 7:
			if r.position.x <= -City.LIMX + 1:
				_fill(Vector2(inner.position.x, inner.end.y - depth), Vector2(0, -1), zlen, depth_x, -PI / 2, true)
			if r.end.x >= City.LIMX - 1:
				_fill(Vector2(inner.end.x, inner.position.y + depth), Vector2(0, 1), zlen, depth_x, PI / 2, true)

## Tall blocks close every road where it meets the edge of the map.
func _road_ends() -> void:
	for xr in XR:
		for sgn in [-1.0, 1.0]:
			var f := _district_floors(xr[0]) + 3
			building(Vector3(sgn * (LX + 5.0), City.SLAB, xr[0]), -PI / 2 * sgn, xr[1] + 8.0, 10.0, f, _district_style(xr[0], f))
	for zr in ZR:
		for sgn in [-1.0, 1.0]:
			var f := _district_floors(sgn * LZ) + 3
			building(Vector3(zr[0], City.SLAB, sgn * (LZ + 5.0)), 0.0 if sgn < 0 else PI, zr[1] + 8.0, 10.0, f, _district_style(sgn * LZ, f))

# ------------------------------------------------------------------ roads
func _in_core_x(x: float) -> bool:
	return x > -City.LIMX and x < City.LIMX

func _in_core_z(z: float) -> bool:
	return z > -City.LIMZ and z < City.LIMZ

func _is_core_xroad(z: float) -> bool:
	for c in City.XROADS:
		if abs(c[0] - z) < 0.1:
			return true
	return false

func _is_core_zroad(x: float) -> bool:
	for c in City.ZROADS:
		if abs(c[0] - x) < 0.1:
			return true
	return false

func _near_zroad(x: float, pad: float) -> bool:
	for zr in ZR:
		if abs(x - zr[0]) < zr[1] / 2.0 + pad:
			return true
	return false

func _near_xroad(z: float, pad: float) -> bool:
	for xr in XR:
		if abs(z - xr[0]) < xr[1] / 2.0 + pad:
			return true
	return false

func _markings() -> void:
	var barrier_t := []
	var guard_t := []
	for xr in XR:
		var z: float = xr[0]
		var w: float = xr[1]
		var x := -LX
		while x < LX:
			var skip := _near_zroad(x + 1.5, 3.0) or (_in_core_x(x + 1.5) and _in_core_z(z) and _is_core_xroad(z))
			if not skip:
				if w >= 20.0:
					barrier_t.append(Transform3D(Basis(), Vector3(x + 1.5, 0.45, z)))
					city.dash_t.append(Transform3D(Basis(), Vector3(x + 1.5, 0.012, z - w / 4.0)))
					city.dash_t.append(Transform3D(Basis(), Vector3(x + 1.5, 0.012, z + w / 4.0)))
					guard_t.append(Transform3D(Basis(), Vector3(x + 1.5, 0.6, z - w / 2.0 + 0.4)))
					guard_t.append(Transform3D(Basis(), Vector3(x + 1.5, 0.6, z + w / 2.0 - 0.4)))
				elif w > 12.0:
					city.yellow_t.append(Transform3D(Basis(), Vector3(x + 1.5, 0.012, z - 0.12)))
					city.yellow_t.append(Transform3D(Basis(), Vector3(x + 1.5, 0.012, z + 0.12)))
				elif int((x + LX) / 3.0) % 2 == 0:
					city.dash_t.append(Transform3D(Basis(), Vector3(x + 1.5, 0.012, z)))
			x += 3.0
	var rot := Basis(Vector3.UP, PI / 2)
	for zr in ZR:
		var xx: float = zr[0]
		var w2: float = zr[1]
		var z2 := -LZ
		while z2 < LZ:
			var skip := _near_xroad(z2 + 1.5, 3.0) or (_in_core_z(z2 + 1.5) and _in_core_x(xx) and _is_core_zroad(xx))
			if not skip:
				if w2 >= 20.0:
					barrier_t.append(Transform3D(rot, Vector3(xx, 0.45, z2 + 1.5)))
					city.dash_t.append(Transform3D(rot, Vector3(xx - w2 / 4.0, 0.012, z2 + 1.5)))
					city.dash_t.append(Transform3D(rot, Vector3(xx + w2 / 4.0, 0.012, z2 + 1.5)))
				elif int((z2 + LZ) / 3.0) % 2 == 0:
					city.dash_t.append(Transform3D(rot, Vector3(xx, 0.012, z2 + 1.5)))
			z2 += 3.0
	# New Jersey barriers down the expressway / boulevard medians, steel guard rails on the expressways
	var conc := Mat.col(Color(0.78, 0.77, 0.74), 0.9)
	Mat.multibox_chunked(city, Vector3(3.0, 0.9, 0.6), barrier_t, [], conc, 96.0, 260.0, false)
	Mat.multibox_chunked(city, Vector3(3.0, 0.35, 0.12), guard_t, [], Mat.col(Color(0.7, 0.72, 0.74), 0.35, 0.8), 96.0, 200.0, false)
	# barrier collision: one long box per median segment between intersections
	for xr in XR:
		if xr[1] >= 20.0:
			_median_colliders(xr[0], true)
	for zr in ZR:
		if zr[1] >= 20.0:
			_median_colliders(zr[0], false)

func _median_colliders(c: float, along_x: bool) -> void:
	var lines: Array = ZR if along_x else XR
	var lim := LX if along_x else LZ
	var cuts := [-lim]
	for l in lines:
		cuts.append(l[0] - l[1] / 2.0 - 3.0)
		cuts.append(l[0] + l[1] / 2.0 + 3.0)
	cuts.append(lim)
	for i in range(0, cuts.size(), 2):
		var a: float = cuts[i]
		var b: float = cuts[i + 1]
		if b - a < 2.0:
			continue
		var mid := (a + b) / 2.0
		if along_x:
			Mat.add_box_collider(city, Vector3(b - a, 0.9, 0.6), Vector3(mid, 0.45, c))
		else:
			Mat.add_box_collider(city, Vector3(0.6, 0.9, b - a), Vector3(c, 0.45, mid))

## Plane trees and street lamps along every new sidewalk (lamps without real lights: cheap).
func _streetside() -> void:
	for xr in XR:
		var z: float = xr[0]
		for side in [-1.0, 1.0]:
			var zz: float = z + side * (xr[1] / 2.0 + 1.6)
			var x := -LX + 6.0
			var i := 0
			while x < LX - 6.0:
				var azadi_sq: bool = abs(z) < 0.1 and x < -LX + 50.0
				if not azadi_sq and not _near_zroad(x, 4.0) and not (_in_core_x(x) and abs(zz) < City.LIMZ + 1.0):
					if i % 2 == 0:
						city._lamp(Vector3(x, City.SLAB, zz), Vector3(0, 0, -side), false)
					else:
						city._tree(Vector3(x, City.SLAB, zz))
					i += 1
				x += 16.0
	for zr in ZR:
		var xx: float = zr[0]
		for side in [-1.0, 1.0]:
			var px: float = xx + side * (zr[1] / 2.0 + 1.6)
			var z2 := -LZ + 6.0
			var j := 0
			while z2 < LZ - 6.0:
				if not _near_xroad(z2, 4.0) and not (_in_core_z(z2) and abs(px) < City.LIMX + 1.0):
					if j % 2 == 0:
						city._lamp(Vector3(px, City.SLAB, z2), Vector3(-side, 0, 0), false)
					else:
						city._tree(Vector3(px, City.SLAB, z2))
					j += 1
				z2 += 16.0

# ------------------------------------------------------------------ Azadi tower
## Borj-e Azadi at the west end of the avenue (after the 1971 monument: four splayed piers,
## a pointed arch, the ribbed upper body and the small dome). Travertine-white marble.
func _azadi(p: Vector3) -> void:
	var n := Node3D.new()
	n.name = "Azadi"
	n.set_meta("far", true)
	n.set_meta("dynamic", true)
	n.position = p
	n.rotation.y = PI / 2        # arch opens along the avenue (x axis)
	city.add_child(n)
	var stone := Mat.tex("marble_01", Color(0.96, 0.94, 0.9), 3.0, 0.6)
	var plaza := Mat.tex("rectangular_paving", Color(0.9, 0.88, 0.84), 3.0, 0.8)
	Mat.box(n, Vector3(30, 0.04, 46), Vector3(0, 0.03, 0), plaza)
	# four piers leaning in
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var pier := Mat.box(n, Vector3(4.0, 24.0, 7.0), Vector3(sx * 9.0, 12.0, sz * 6.0), stone, true)
			pier.rotation.z = sx * deg_to_rad(9.0)
	# arch soffit: pointed arch from stacked rotated slabs
	for i in 8:
		var a := deg_to_rad(10.0 + i * 9.0)
		for sx in [-1.0, 1.0]:
			var s := Mat.box(n, Vector3(2.2, 1.0, 19.0), Vector3(sx * (8.0 - 7.0 * sin(a)), 20.0 + 7.0 * (1.0 - cos(a)) + i * 0.6, 0), stone)
			s.rotation.z = -sx * a
	# main body and ribbed upper tower
	Mat.box(n, Vector3(23.0, 9.0, 19.0), Vector3(0, 29.5, 0), stone, true)
	Mat.box(n, Vector3(17.0, 5.0, 14.0), Vector3(0, 36.5, 0), stone)
	Mat.box(n, Vector3(11.0, 6.0, 10.0), Vector3(0, 41.5, 0), stone)
	for i in 6:
		Mat.box(n, Vector3(0.5, 9.0, 0.6), Vector3(-5.5 + i * 2.2, 33.0, 9.6), Mat.col(Color(0.86, 0.84, 0.8), 0.6))
	Mat.sphere(n, 3.6, Vector3(0, 45.6, 0), Mat.col(Color(0.32, 0.55, 0.72), 0.3, 0.2), Vector3(1, 0.8, 1), 14)
	Mat.cyl(n, 0.12, 0.25, 3.0, Vector3(0, 49.5, 0), stone, 6)
	city.points["azadi"] = p + Vector3(16.0, 0, 0)
