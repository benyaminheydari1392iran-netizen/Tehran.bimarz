class_name City
extends Node3D
## Procedurally builds one Tehran neighbourhood: streets, sidewalks, generic
## apartment blocks, enterable shops (walk-in interiors, stocked shelves,
## shopkeepers), bus station, mosque, Alborz mountains and Milad tower.

const XROADS := [[-60.0, 10.0], [0.0, 14.0], [60.0, 10.0]]   # z, width
const ZROADS := [[-90.0, 10.0], [-30.0, 10.0], [30.0, 10.0], [90.0, 10.0]]  # x, width
const LIMX := 125.0
const LIMZ := 95.0
const SLAB := 0.15

var rng := RandomNumberGenerator.new()
var points := {}            # named spawn / target points
var interactables: Array = []
var lamp_lights: Array = []
var night_nodes: Array = []  # emissive things only visible at night
var reserved: Array = []     # Rect2 footprints (x,z) taken by special buildings
var parked_spots: Array = [] # [pos, yaw, model, label]
var sidewalk_loops: Array = []
var traffic_loops: Array = []
var shopkeepers: Array = []

# globally batched geometry
var win_t: Array = []
var win_lit_t: Array = []
var sill_t: Array = []
var balc_t: Array = []
var rail_t: Array = []
var ac_t: Array = []
var bin_t: Array = []
var ubox_t: Array = []
var manhole_t: Array = []
var _lamp_n := 0
var tank_t: Array = []
# v0.16 facade life: yellow gas risers + branches, grey downpipes, gas meters, entrance doors
var gas_t: Array = []
var gasb_t: Array = []
var down_t: Array = []
var meter_t: Array = []
var door_t: Array = []
var canopy_t: Array = []
var plate_t: Array = []
var trunk_t: Array = []
var leaf_t: Array = []
var leaf_c: Array = []
var lamp_pole_t: Array = []
var lamp_head_t: Array = []
var dash_t: Array = []
var yellow_t: Array = []
var zebra_t: Array = []
var sil_t: Array = []
var sil_c: Array = []
# v3 batches
var jub_w: Array = []        # water channel strips
var jub_e: Array = []        # channel kerbs
var frame_t: Array = []      # window frames
var band_t: Array = []
# v0.4 Blender facade bays (asset_tools/buildings/build_facades.py), tiled with MultiMesh
var bay_t := {"facade_romi_win": [], "facade_romi_balc": [], "facade_romi_crown": [], "facade_brick_win": []}       # facade bands between floors
var band_c: Array = []
var plant_t: Array = []      # balcony plants
var dish_t: Array = []       # satellite dishes
var light_lamps := {}        # "x_r" ... "z_g" -> Array of transforms
var light_mats := {}         # same keys -> StandardMaterial3D (shared, so all signals switch at once)
var xings: Array = []        # intersection centres (Vector3)
var home_rug: MeshInstance3D
var home_vase: Node3D
var home_hw_zone: Area3D
var yalda_node: Node3D     # model of the active event on the home table (e.g. Yalda spread)
var home_event_anchor: Node3D
var _lanterns: Node3D     # v0.8 Yalda spread on the home coffee table (visible on Yalda night)
var gas_zone := AABB()     # v0.7 forecourt under the canopy (world space): stop a car here to refuel
var school_sign: Label3D
var school_node: Node3D
var school_seat: Prop
var staff: Array = []
var teacher: Humanoid
var classmates: Array = []
var board_label: Label3D
var props: Array = []        # interactive Prop nodes (kitchen, tv, atm, gun dealer, targets...)
var light_t := 0.0
const LIGHT_CYCLE := 24.0

func build() -> void:
	for st in BUILD_STEPS:
		call(st)

## v0.11.2: same steps, one per frame, so the loading bar moves on slow phones instead of freezing.
const STEP_FA := {"_seed": "آماده‌سازی", "_reserve_specials": "نقشه", "_ground_and_blocks": "زمین و پیاده‌رو",
	"_road_markings": "خط‌کشی", "_specials": "مغازه‌ها و ساختمان‌های ویژه", "_generic_buildings": "آپارتمان‌ها",
	"_alley": "کوچه", "_park": "پارک", "_trees_and_lamps": "درخت و چراغ", "_jub": "جوی آب",
	"_street_furniture": "مبلمان شهری", "_street_detail": "جدول، تیر برق و سیم‌ها", "_traffic_lights": "چراغ راهنما", "_perimeter": "حاشیهٔ شهر", "_outer": "محله‌های اطراف و بزرگراه‌ها",
	"_landmarks": "البرز و میلاد", "_flush_batches": "پنجره‌ها و نماها", "_make_loops": "مسیرها"}

func build_async(progress: Callable) -> void:
	for i in BUILD_STEPS.size():
		progress.call(i, BUILD_STEPS.size(), STEP_FA.get(BUILD_STEPS[i], BUILD_STEPS[i]))
		await get_tree().process_frame
		call(BUILD_STEPS[i])
		await get_tree().process_frame

var outer: OuterCity
var hlod: OuterCity
const HLOD_DIST := 170.0
func _outer() -> void:
	outer = OuterCity.new()
	outer.build(self)
	if hlod:
		hlod.commit()

## Build in steps so the loader can animate between them.
const BUILD_STEPS := ["_seed", "_reserve_specials", "_ground_and_blocks", "_road_markings", "_specials",
	"_generic_buildings", "_alley", "_park", "_trees_and_lamps", "_jub", "_street_furniture", "_street_detail", "_traffic_lights",
	"_perimeter", "_outer", "_landmarks", "_flush_batches", "_make_loops"]

func _seed() -> void:
	rng.seed = 1404

# ---------------------------------------------------------------- layout
func _block_ranges() -> Array:
	var xs := [[-LIMX, -95.0], [-85.0, -35.0], [-25.0, 25.0], [35.0, 85.0], [95.0, LIMX]]
	var zs := [[-LIMZ, -65.0], [-55.0, -7.0], [7.0, 55.0], [65.0, LIMZ]]
	var out := []
	for xr in xs:
		for zr in zs:
			out.append(Rect2(xr[0], zr[0], xr[1] - xr[0], zr[1] - zr[0]))
	return out

func _reserve_specials() -> void:
	# x-center, width, depth, side (-1 north / +1 south)
	reserved.append(_foot(-70, 14, 14, -1))   # restaurant
	reserved.append(_foot(-50, 14, 14, -1))   # clothes
	reserved.append(_foot(0, 18, 14, -1))     # driving school
	reserved.append(_foot(50, 14, 12, -1))    # hostel
	reserved.append(Rect2(-81, 11, 42, 40))   # bus station plaza
	reserved.append(_foot(-8, 18, 16, 1))     # supermarket
	reserved.append(_foot(10, 10, 12, 1))     # phone shop
	reserved.append(_foot(60, 26, 16, 1))     # hospital
	reserved.append(Rect2(-9, -88, 18, 20))   # mosque
	reserved.append(Rect2(-60, -40, 25, 18))  # dead-end alley (gun seller) + its flanking buildings
	reserved.append(Rect2(35, 65, 50, 30))    # Laleh park
	reserved.append(Rect2(62, -57, 20, 35))   # covered bazaar (v0.5)
	reserved.append(Rect2(98, 7, 27, 21))     # gas station (v0.7)
	for me in METRO:                          # metro entrances (v0.8)
		reserved.append(Rect2(me[1] - 4.0, (11.0 if me[2] > 0 else -11.0 - 6.0), 8.0, 6.0))
	reserved.append(Rect2(96.0, -56.0, 29.0, 45.0))   # v0.9 school campus: yard + 3-storey building

func _foot(cx: float, w: float, d: float, side: int) -> Rect2:
	if side < 0:
		return Rect2(cx - w / 2.0, -11.0 - d, w, d)
	return Rect2(cx - w / 2.0, 11.0, w, d)

func _is_reserved(r: Rect2) -> bool:
	for rr in reserved:
		if rr.grow(0.5).intersects(r):
			return true
	return false

# ---------------------------------------------------------------- ground
func _ground_and_blocks() -> void:
	var asphalt := Mat.tex("asphalt_02", Color(0.62, 0.62, 0.64), 4.0, 0.9)
	var g := Mat.box(self, Vector3(OuterCity.LX * 2 + 80, 0.2, OuterCity.LZ * 2 + 80), Vector3(0, -0.1, 0), asphalt, true)
	g.name = "Ground"
	# far ground (no collision) to the horizon
	var far := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(3000, 3000)
	far.mesh = pm
	far.position.y = -0.25
	far.material_override = Mat.col(Color(0.42, 0.40, 0.36), 1.0)
	add_child(far)
	var paving := Mat.tex("rectangular_paving", Color(0.85, 0.82, 0.78), 2.5, 0.8)
	var curb := Mat.tex("concrete_floor_02", Color(0.86, 0.86, 0.84), 1.0, 0.85)
	for r: Rect2 in _block_ranges():
		var c := Vector3(r.position.x + r.size.x / 2.0, SLAB / 2.0, r.position.y + r.size.y / 2.0)
		Mat.box(self, Vector3(r.size.x, SLAB, r.size.y), c, paving, true)
		# curb stones
		Mat.box(self, Vector3(r.size.x, SLAB + 0.02, 0.3), Vector3(c.x, SLAB / 2 + 0.01, r.position.y + 0.15), curb)
		Mat.box(self, Vector3(r.size.x, SLAB + 0.02, 0.3), Vector3(c.x, SLAB / 2 + 0.01, r.end.y - 0.15), curb)
		Mat.box(self, Vector3(0.3, SLAB + 0.02, r.size.y), Vector3(r.position.x + 0.15, SLAB / 2 + 0.01, c.z), curb)
		Mat.box(self, Vector3(0.3, SLAB + 0.02, r.size.y), Vector3(r.end.x - 0.15, SLAB / 2 + 0.01, c.z), curb)

func _road_markings() -> void:
	# dashed centre lines on side roads; double yellow + lane dashes on the avenue
	for xr in XROADS:
		var z: float = xr[0]
		var w: float = xr[1]
		var x := -LIMX
		while x < LIMX:
			if not _in_intersection_x(x):
				if w > 12.0:
					yellow_t.append(Transform3D(Basis(), Vector3(x + 1.5, 0.012, z - 0.12)))
					yellow_t.append(Transform3D(Basis(), Vector3(x + 1.5, 0.012, z + 0.12)))
					if int((x + LIMX) / 3.0) % 3 == 0:
						dash_t.append(Transform3D(Basis(), Vector3(x + 1.5, 0.012, z - 3.5)))
						dash_t.append(Transform3D(Basis(), Vector3(x + 1.5, 0.012, z + 3.5)))
				else:
					dash_t.append(Transform3D(Basis(), Vector3(x + 1.5, 0.012, z)))
			x += 6.0 if w <= 12.0 else 3.0
	for zr in ZROADS:
		var xx: float = zr[0]
		var z2 := -LIMZ
		while z2 < LIMZ:
			if not _in_intersection_z(z2):
				dash_t.append(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(xx, 0.012, z2 + 1.5)))
			z2 += 6.0
	# zebra crossings around each intersection of the avenue
	for zr in ZROADS:
		var xx: float = zr[0]
		for side in [-1.0, 1.0]:
			for i in 7:
				var zz := -6.0 + i * 2.0
				zebra_t.append(Transform3D(Basis(), Vector3(xx + side * 7.0, 0.013, zz)))

func _in_intersection_x(x: float) -> bool:
	for zr in ZROADS:
		if abs(x + 1.5 - zr[0]) < 8.0:
			return true
	return false

func _in_intersection_z(z: float) -> bool:
	for xr in XROADS:
		if abs(z + 1.5 - xr[0]) < 9.0:
			return true
	return false

# ---------------------------------------------------------------- generic buildings
const FACADES := ["brick_4", "painted_plaster_wall", "concrete_tile_facade", "rectangular_facade_tiles", "grey_plaster"]
const TINTS := [Color(1, 1, 1), Color(0.95, 0.86, 0.74), Color(0.8, 0.76, 0.72)]
## Storefronts of the browser version's Chenar district (v3 w_city.js SHOP_TYPES): id, sign, sign colour, text colour.
const CHENAR_SHOPS := [
	["sangak", "نانوایی سنگکی", Color("#7a4b2a"), Color("#e9b872")],
	["barbari", "نانوایی بربری", Color("#8a5a2b"), Color("#f0c27b")],
	["ghannadi", "قنادی گلستان", Color("#b24a6b"), Color("#ffd1dc")],
	["bastani", "بستنی سنتی اکبرمشتی", Color("#2f8f83"), Color("#fff1b8")],
	["abmive", "آبمیوه‌فروشی طراوت", Color("#e07a1f"), Color("#fff0c2")],
	["kababi", "کبابی حاج‌علی", Color("#9c2f22"), Color("#ffd27a")],
	["jegaraki", "جگرکی شب‌های تهران", Color("#5b1f1f"), Color("#ff9d5c")],
	["falafel", "فلافل آبادان", Color("#3f6b2f"), Color("#ffe08a")],
	["pizza", "پیتزا ناپل", Color("#c0392b"), Color("#fff6d6")],
	["sandwich", "ساندویچی بندری", Color("#d35400"), Color("#fff2c9")],
	["super", "سوپرمارکت ستاره", Color("#1f5f9f"), Color("#ffffff")],
	["mive", "میوه و تره‌بار", Color("#2e7d32"), Color("#fffde7")],
	["ajil", "آجیل و خشکبار تواضع", Color("#8d5524"), Color("#ffe0b2")],
	["attari", "عطاری گل‌محمدی", Color("#556b2f"), Color("#f3eac2")],
	["ketab", "کتاب‌فروشی ققنوس", Color("#283e6b"), Color("#f5e6c8")],
	["tahrir", "لوازم‌التحریر رنگین‌کمان", Color("#6a3d9a"), Color("#fff3c4")],
	["gol", "گل‌فروشی یاس", Color("#c2185b"), Color("#fff0f5")],
	["mobile", "موبایل‌فروشی همراه", Color("#111827"), Color("#7dd3fc")],
	["varzeshi", "لوازم ورزشی قهرمان", Color("#0f766e"), Color("#fef3c7")],
	["pooshak", "پوشاک نگار", Color("#7c2d12"), Color("#ffedd5")],
	["kafsh", "کفش ملی", Color("#374151"), Color("#fde68a")],
	["eynak", "عینک‌فروشی بینا", Color("#1e3a8a"), Color("#e0f2fe")],
	["tala", "طلا و جواهر الماس", Color("#78350f"), Color("#fcd34d")],
	["toy", "اسباب‌بازی شهر کودک", Color("#db2777"), Color("#fef9c3")],
	["daru", "داروخانه شبانه‌روزی", Color("#15803d"), Color("#ffffff")],
	["barber", "آرایشگاه مردانه استاد", Color("#1d4ed8"), Color("#fee2e2")],
	["salon", "سالن زیبایی نیلوفر", Color("#9d174d"), Color("#fce7f3")],
	["chaikhane", "چای‌خانه سنتی", Color("#6b3e26"), Color("#f6d8a8")],
	["dizi", "دیزی‌سرای ممتاز", Color("#7f1d1d"), Color("#fde68a")],
	["halim", "حلیم و عدسی", Color("#92400e"), Color("#fef3c7")],
	["bank", "بانک ملی ایران", Color("#0b3d91"), Color("#f8fafc")],
	["kiosk", "روزنامه و مجله", Color("#334155"), Color("#f1f5f9")],
	["khiati", "خیاطی سوزن طلایی", Color("#4c1d95"), Color("#ede9fe")],
	["electric", "لوازم برقی روشنا", Color("#ca8a04"), Color("#1f2937")],
	["computer", "کامپیوتر و کنسول", Color("#0e7490"), Color("#cffafe")],
	["shirini", "شیرینی‌فروشی ناپلئونی", Color("#be123c"), Color("#ffe4e6")],
	["mahi", "ماهی‌فروشی جنوب", Color("#0369a1"), Color("#e0f2fe")],
	["ghassabi", "قصابی حلال", Color("#991b1b"), Color("#fee2e2")],
	["labaniat", "لبنیات محلی", Color("#a16207"), Color("#fefce8")],
	["tamirgah", "تعمیرگاه و لوازم یدکی", Color("#3f3f46"), Color("#fde047")],
	# v0.17 more trades
	["sabzi", "سبزی‌فروشی سبزینه", Color("#166534"), Color("#dcfce7")],
	["morgh", "مرغ و ماهی تازه", Color("#c2410c"), Color("#ffedd5")],
	["kalepaz", "کله‌پزی سحرخیزان", Color("#57534e"), Color("#fde68a")],
	["cafe", "کافه نارنج", Color("#1c1917"), Color("#fdba74")],
	["lavash", "نانوایی لواش", Color("#9a6b3f"), Color("#fff1d6")],
	["cafenet", "کافی‌نت آسمان", Color("#1e40af"), Color("#bfdbfe")],
	["akasi", "آتلیه عکاسی لبخند", Color("#334155"), Color("#fef9c3")],
	["khoshk", "خشکشویی سپید", Color("#0e7490"), Color("#ecfeff")],
	["saat", "ساعت‌فروشی زمان", Color("#44403c"), Color("#fcd34d")],
	["abzar", "ابزارفروشی آهن", Color("#b45309"), Color("#1c1917")],
	["rang", "رنگ و ابزار نقاشی", Color("#7e22ce"), Color("#fae8ff")],
	["amlak", "مشاور املاک خانه‌یاب", Color("#14532d"), Color("#fef08a")],
	["azhans", "آژانس تاکسی تلفنی", Color("#facc15"), Color("#1f2937")],
	["kif", "کیف و چمدان سفر", Color("#78350f"), Color("#fed7aa")],
	["khanegi", "لوازم خانگی پارس", Color("#1e3a8a"), Color("#e0e7ff")],
	["bime", "بیمه ایران — نمایندگی", Color("#0c4a6e"), Color("#e0f2fe")],
]
## v0.8 metro entrances: name, x, side (+1 south / -1 north). Fast travel between them.
const METRO := [["ترمینال غرب", -45.0, 1], ["بازار تهران", 40.0, -1], ["بوستان لاله", 20.0, 1]]
var metro_points := []     # [{name, pos (street-side exit), yaw}]
var _shop_i := 0
const SMALL_SHOPS := ["نانوایی سنگک", "آرایشگاه", "قنادی", "عطاری", "داروخانه", "میوه‌فروشی", "لوازم‌التحریر", "کافه", "بانک", "کفش", "ابزارفروشی", "آژانس املاک", "خشکشویی", "کتاب‌فروشی"]
const SIGN_COLS := [Color(0.1, 0.35, 0.6), Color(0.6, 0.1, 0.12), Color(0.08, 0.45, 0.25), Color(0.75, 0.55, 0.05), Color(0.35, 0.15, 0.45), Color(0.15, 0.15, 0.15)]

func _generic_buildings() -> void:
	for r: Rect2 in _block_ranges():
		var inner: Rect2 = (r as Rect2).grow(-4.0)
		if inner.size.x < 6 or inner.size.y < 6:
			continue
		var depth: float = min(12.0, inner.size.y / 2.0)
		var depth_x: float = min(12.0, inner.size.x / 2.0)
		# north edge faces -z (road at r.position.y) unless map boundary
		if r.position.y > -LIMZ + 1:
			_fill_edge(Vector2(inner.position.x, inner.position.y), Vector2(1, 0), inner.size.x, depth, PI)
		if r.end.y < LIMZ - 1:
			_fill_edge(Vector2(inner.end.x, inner.end.y), Vector2(-1, 0), inner.size.x, depth, 0.0)
		var zlen := inner.size.y - 2 * depth
		if zlen > 7:
			if r.position.x > -LIMX + 1:
				_fill_edge(Vector2(inner.position.x, inner.end.y - depth), Vector2(0, -1), zlen, depth_x, -PI / 2)
			if r.end.x < LIMX - 1:
				_fill_edge(Vector2(inner.end.x, inner.position.y + depth), Vector2(0, 1), zlen, depth_x, PI / 2)

## Places buildings along an edge. start = front-left corner, dir = along edge.
func _fill_edge(start: Vector2, dir: Vector2, length: float, depth: float, face_yaw: float) -> void:
	var t := 0.0
	while t < length - 5.5:
		var w := rng.randf_range(9.0, 16.0)
		if length - t - w < 6.0:
			w = length - t
		var c := start + dir * (t + w / 2.0)
		var face := Vector2(sin(face_yaw), cos(face_yaw))   # outward normal (x,z)
		var center_body := c - face * depth / 2.0
		var foot := Rect2(center_body.x - (abs(dir.x) * w + abs(dir.y) * depth) / 2.0,
				center_body.y - (abs(dir.y) * w + abs(dir.x) * depth) / 2.0,
				abs(dir.x) * w + abs(dir.y) * depth, abs(dir.y) * w + abs(dir.x) * depth)
		if not _is_reserved(foot):
			var r := rng.randf()
			var floors := rng.randi_range(2, 4) if r < 0.35 else (rng.randi_range(5, 7) if r < 0.85 else rng.randi_range(8, 11))
			_generic(Vector3(c.x, SLAB, c.y), face_yaw, w - 0.2, depth, floors)
		t += w

func _generic(pos: Vector3, yaw: float, w: float, d: float, floors: int) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation.y = yaw
	add_child(n)
	var fac: String = FACADES[rng.randi() % FACADES.size()]
	var tint: Color = TINTS[rng.randi() % TINTS.size()]
	# facade style, after real Tehran streets: travertine "romi" / 70s brick / plain plaster
	var style := ""
	var sr := rng.randf()
	if floors >= 2 and w >= 5.5 and _has_bays():
		# v0.11: every apartment block wears a Blender facade kit (romi / brick / modern)
		if sr < 0.3:
			style = "romi"
			fac = "painted_plaster_wall"
			tint = Color(0.95, 0.9, 0.8)
		elif sr < 0.6:
			style = "brick"
			fac = "brick_4"
			tint = Color(1.3, 1.08, 0.72)
		else:
			style = "modern"
			fac = "painted_plaster_wall"
			tint = [Color(0.62, 0.63, 0.65), Color(0.93, 0.92, 0.9), Color(0.5, 0.5, 0.52)][rng.randi() % 3]
	var h := 3.8 + floors * 3.1
	var mat := Mat.tex(fac, tint, 3.0, 0.9)
	# v0.12.1 HLOD: a cheap merged stand-in takes over past HLOD_DIST (main._optimize hides the detail)
	n.set_meta("hlod", true)
	if hlod == null:
		hlod = OuterCity.new()
		hlod.start_lod(self, HLOD_DIST)
	var lod_style: String = {"romi": "travertine", "brick": "brick", "modern": "modern"}.get(style, "plaster")
	hlod.building(pos + Basis(Vector3.UP, yaw) * Vector3(0, 0, -d / 2.0), yaw, w, d, int(round((h - 0.6) / OuterCity.FLOOR_H)), lod_style, false)
	# v0.5: pick the ground-floor shop first; walk-in categories (ShopCatalog) get a real interior
	var shop: Array = []
	if rng.randf() < 0.92:
		shop = CHENAR_SHOPS[_shop_i % CHENAR_SHOPS.size()]
		_shop_i += 1
	var walk_in: bool = shop.size() > 0 and ShopCatalog.enterable(str(shop[0])) and w >= 8.0 and d >= 8.0
	# v0.11 shape grammar (scripts/shape_grammar.gd) for plain blocks: bay pattern, stair core,
	# setback penthouse, pilotis parking, roof room
	var plan := {}
	if floors >= 2 and w >= 5.5:
		plan = ShapeGrammar.derive(rng, w, floors, shop.size() > 0)
	var h_full := h
	if plan.get("setback", false):
		h -= 3.1
	var body: MeshInstance3D
	if plan.get("ground", "") == "pilotis":
		var gp := 3.0
		body = Mat.box(n, Vector3(w, h - gp, d), Vector3(0, gp + (h - gp) / 2.0, -d / 2.0), mat, true)
		Mat.box(n, Vector3(w, gp, d - 4.0), Vector3(0, gp / 2.0, -4.0 - (d - 4.0) / 2.0), mat, true)
		Mat.box(n, Vector3(w - 0.2, 0.05, 4.0), Vector3(0, gp - 0.03, -2.0), Mat.col(Color(0.16, 0.16, 0.17), 0.9))
		Mat.box(n, Vector3(w - 0.4, 0.04, 3.9), Vector3(0, 0.03, -2.0), Mat.col(Color(0.32, 0.32, 0.33), 0.95))
		for cx in [-w / 2.0 + 0.25, 0.0, w / 2.0 - 0.25]:
			Mat.box(n, Vector3(0.4, gp, 0.4), Vector3(cx, gp / 2.0, -0.3), Mat.col(tint.darkened(0.2), 0.8), true)
		Mat.box(n, Vector3(min(w - 1.2, 4.0), 2.3, 0.08), Vector3(0, 1.15, -3.95), Mat.col(Color(0.62, 0.63, 0.66), 0.4, 0.6))
	elif walk_in:
		var gh0 := 3.8
		body = Mat.box(n, Vector3(w, h - gh0, d), Vector3(0, gh0 + (h - gh0) / 2.0, -d / 2.0), mat, true)
		_small_shop(n, shop, w, d, gh0, mat)
	else:
		body = Mat.box(n, Vector3(w, h, d), Vector3(0, h / 2.0, -d / 2.0), mat, true)
	body.visibility_range_end = 260.0
	# cornice + parapet
	var corn := Mat.col(tint.darkened(0.25), 0.8)
	Mat.box(n, Vector3(w + 0.3, 0.35, d + 0.3), Vector3(0, h + 0.17, -d / 2.0), corn)
	if plan.get("setback", false):
		# penthouse pulled back 3 m behind a terrace railing
		var pb := Mat.box(n, Vector3(w - 1.0, 3.1, d - 3.2), Vector3(0, h + 0.35 + 1.55, -3.2 - (d - 3.2) / 2.0), mat, true)
		pb.visibility_range_end = 260.0
		Mat.box(n, Vector3(w - 0.7, 0.3, d - 2.9), Vector3(0, h_full + 0.5, -3.2 - (d - 3.2) / 2.0), corn)
		Mat.box(n, Vector3(w, 1.0, 0.06), Vector3(0, h + 0.85, -0.05), Mat.col(Color(0.2, 0.22, 0.25), 0.4, 0.7) if plan.balcony_rail != "glass" else Mat.glass(Color(0.55, 0.7, 0.75, 0.45)))
		var gl0 := n.global_transform
		for i in plan.pattern.size():
			var px := ShapeGrammar.bay_x(plan, i)
			if absf(px) < (w - 1.0) / 2.0 - 0.6:
				win_t.append(gl0 * Transform3D(Basis().scaled(Vector3(1.2, 1, 1)), Vector3(px, h + 0.35 + 1.6, -3.18)))
				if rng.randf() < 0.35:
					win_lit_t.append(gl0 * Transform3D(Basis().scaled(Vector3(1.2, 1, 1)), Vector3(px, h + 0.35 + 1.6, -3.12)))
	Mat.box(n, Vector3(w + 0.2, 0.3, 0.4), Vector3(0, 3.75, 0.15), corn)
	# ground floor shop front
	var gl := n.global_transform
	if shop.size() > 0:
		n.set_meta("shop", str(shop[0]))
		n.set_meta("walk_in", walk_in)
		_shopfront(n, shop, w, walk_in)
	_facade_life(n, w, h, floors, shop.size() > 0 and walk_in)
	if style != "" and not plan.is_empty():
		_kit_facade(n, plan, style, h, d, tint)
		return
	if style != "":
		var bcols: int = max(1, int(round((w - 0.4) / 3.0)))
		var sx: float = (w - 0.4) / (bcols * 3.0)
		var balc_floor := rng.randi_range(0, 1)
		for f in floors:
			for cc in bcols:
				var x := -((bcols - 1) * 3.0 * sx) / 2.0 + cc * 3.0 * sx
				var bt := gl * Transform3D(Basis().scaled(Vector3(sx, 1, 1)), Vector3(x, 3.8 + f * 3.1, 0.21))
				if style == "brick":
					bay_t["facade_brick_win"].append(bt)
				elif (f + balc_floor) % 2 == 0 and cc % 2 == (bcols / 2) % 2:
					bay_t["facade_romi_balc"].append(bt)
				else:
					bay_t["facade_romi_win"].append(bt)
		if style == "romi":
			for cc in bcols:
				var x2 := -((bcols - 1) * 3.0 * sx) / 2.0 + cc * 3.0 * sx
				bay_t["facade_romi_crown"].append(gl * Transform3D(Basis().scaled(Vector3(sx, 1, 1)), Vector3(x2, h - 0.6, 0.21)))
		for i in rng.randi_range(1, 3):
			tank_t.append(gl * Transform3D(Basis(), Vector3(rng.randf_range(-w / 3, w / 3), h + 0.7, -rng.randf_range(2, d - 2))))
		return
	# facade bands between floors (brick / stone strips typical of Tehran apartments)
	if rng.randf() < 0.45:
		var bc: Color = tint.darkened(rng.randf_range(0.15, 0.35))
		for f in floors:
			band_t.append(gl * Transform3D(Basis().scaled(Vector3(w, 1, 1)), Vector3(0, 3.8 + f * 3.1, 0.06)))
			band_c.append(bc)
	# rooftop: satellite dishes + sometimes a billboard with a Persian ad
	for i in rng.randi_range(0, 2):
		dish_t.append(gl * Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, -0.7), Vector3(rng.randf_range(-w / 3, w / 3), h + 0.5, -rng.randf_range(1.5, d - 1.5))))
	if floors >= 6 and rng.randf() < 0.18:
		var ads := [["ایرانسل — همیشه همراه", Color("#FFC40C"), Color("#1a1a1a")], ["بستنی میهن", Color("#1f5f9f"), Color.WHITE],
			["چای گلستان", Color("#2e7d32"), Color("#fff3c4")], ["دیجی‌کالا", Color("#ef394e"), Color.WHITE], ["بانک ملت", Color("#b71c1c"), Color.WHITE]]
		var ad: Array = ads[rng.randi() % ads.size()]
		var bw: float = min(w - 1.0, 9.0)
		Mat.box(n, Vector3(0.15, 2.2, 0.15), Vector3(-bw / 3, h + 1.1, -1.5), Mat.col(Color(0.3, 0.3, 0.3), 0.5, 0.7))
		Mat.box(n, Vector3(0.15, 2.2, 0.15), Vector3(bw / 3, h + 1.1, -1.5), Mat.col(Color(0.3, 0.3, 0.3), 0.5, 0.7))
		Mat.box(n, Vector3(bw, 2.0, 0.2), Vector3(0, h + 2.6, -1.5), Mat.col(ad[1], 0.5, 0.0, ad[1], 0.35))
		var al := Mat.label3d(n, ad[0], Vector3(0, h + 2.6, -1.38), 110, ad[2], 0, 6)
		al.visibility_range_end = 220.0
	if not plan.is_empty():
		_grammar_facade(n, plan, h, d, tint)
		return
	# windows on upper floors
	var cols := int(floor((w - 1.0) / 3.0))
	var has_balc := rng.randf() < 0.45
	for f in floors:
		var y := 3.8 + f * 3.1 + 1.55
		for cc in cols:
			var x := -((cols - 1) * 3.0) / 2.0 + cc * 3.0
			var t := gl * Transform3D(Basis(), Vector3(x, y, 0.02))
			win_t.append(t)
			frame_t.append(gl * Transform3D(Basis(), Vector3(x, y, 0.035)))
			if rng.randf() < 0.35:
				win_lit_t.append(gl * Transform3D(Basis(), Vector3(x, y, 0.075)))
			sill_t.append(gl * Transform3D(Basis(), Vector3(x, y - 0.9, 0.08)))
			if has_balc and cc % 2 == 0:
				balc_t.append(gl * Transform3D(Basis(), Vector3(x + 0.0, y - 1.05, 0.55)))
				rail_t.append(gl * Transform3D(Basis(), Vector3(x, y - 0.55, 1.05)))
				if rng.randf() < 0.4:
					plant_t.append(gl * Transform3D(Basis(), Vector3(x + rng.randf_range(-0.8, 0.8), y - 0.75, 0.85)))
			elif rng.randf() < 0.12:
				ac_t.append(gl * Transform3D(Basis(), Vector3(x + 1.0, y - 0.6, 0.25)))
	# rooftop clutter
	for i in rng.randi_range(1, 3):
		tank_t.append(gl * Transform3D(Basis(), Vector3(rng.randf_range(-w / 3, w / 3), h + 0.7, -rng.randf_range(2, d - 2))))

## v0.16.2: every shop trade gets its own storefront: frame material, sign type, awning, a blade
## sign, window dressing and things set out on the pavement (fruit crates, bread racks, chairs...).
const SHOPFRONT := {
	"sangak": ["tile", "tile_panel", "none", "bread"], "barbari": ["tile", "tile_panel", "none", "bread"],
	"ghannadi": ["wood", "letters", "round", "cakes"], "bastani": ["tile", "tile_panel", "stripe", "chairs"],
	"abmive": ["alu", "lightbox", "stripe", "fruit"], "kababi": ["tile", "board", "solid", "chairs"],
	"jegaraki": ["steel", "neon", "solid", "grill"], "falafel": ["steel", "lightbox", "stripe", "none"],
	"pizza": ["brick", "neon", "round", "none"], "sandwich": ["steel", "neon", "stripe", "none"],
	"super": ["alu", "lightbox", "none", "crates"], "mive": ["steel", "board", "stripe", "fruit"],
	"ajil": ["wood", "board", "solid", "sacks"], "attari": ["wood", "tile_panel", "solid", "sacks"],
	"ketab": ["wood", "letters", "solid", "books"], "tahrir": ["wood", "lightbox", "stripe", "none"],
	"gol": ["wood", "letters", "round", "flowers"], "mobile": ["alu", "lightbox", "none", "none"],
	"varzeshi": ["alu", "lightbox", "solid", "none"], "pooshak": ["marble", "letters", "none", "none"],
	"kafsh": ["marble", "letters", "solid", "none"], "eynak": ["alu", "letters", "none", "none"],
	"tala": ["marble", "letters", "none", "none"], "toy": ["alu", "lightbox", "stripe", "none"],
	"daru": ["alu", "lightbox", "none", "cross"], "barber": ["steel", "lightbox", "none", "pole"],
	"salon": ["marble", "letters", "round", "none"], "chaikhane": ["tile", "tile_panel", "solid", "chairs"],
	"dizi": ["tile", "tile_panel", "solid", "chairs"], "halim": ["tile", "board", "solid", "none"],
	"sabzi": ["steel", "board", "stripe", "fruit"], "morgh": ["tile", "lightbox", "none", "none"],
	"kalepaz": ["tile", "tile_panel", "solid", "chairs"], "cafe": ["brick", "letters", "round", "chairs"],
	"lavash": ["tile", "tile_panel", "none", "bread"], "cafenet": ["alu", "lightbox", "none", "none"],
	"akasi": ["marble", "letters", "none", "none"], "khoshk": ["alu", "lightbox", "stripe", "none"],
	"saat": ["marble", "letters", "none", "none"], "abzar": ["steel", "board", "solid", "crates"],
	"rang": ["steel", "lightbox", "solid", "crates"], "amlak": ["alu", "lightbox", "none", "none"],
	"azhans": ["steel", "lightbox", "none", "none"], "kif": ["wood", "letters", "solid", "none"],
	"khanegi": ["alu", "lightbox", "none", "none"], "bime": ["alu", "lightbox", "none", "none"],
	"shirini": ["marble", "letters", "round", "cakes"], "labaniat": ["tile", "board", "stripe", "crates"],
	"ghassabi": ["tile", "lightbox", "none", "none"], "mahi": ["tile", "lightbox", "stripe", "none"],
	"electric": ["steel", "lightbox", "none", "crates"], "computer": ["alu", "lightbox", "none", "none"],
	"khiati": ["wood", "letters", "solid", "none"], "tamirgah": ["steel", "board", "none", "crates"],
}

func _shopfront(n: Node3D, shop: Array, w: float, walk_in: bool) -> void:
	var sid: String = shop[0]
	var sc: Color = shop[2]
	var tc: Color = shop[3]
	var st: Array = SHOPFRONT.get(sid, ["steel", "lightbox", "solid", "none"])
	var sw: float = min(w - 1.0, 7.0)
	if not walk_in and w >= 9.0:
		sw = min(w - 3.2, 7.0)            # leave room for the residents' door
	var frame: Material
	match st[0]:
		"tile": frame = Mat.tex("blue_floor_tiles_01", Color(0.55, 0.85, 0.95), 1.2, 0.3)
		"wood": frame = Mat.tex("wood_floor", Color(0.55, 0.36, 0.22), 1.0, 0.55)
		"marble": frame = Mat.tex("marble_01", Color(0.95, 0.93, 0.9), 1.0, 0.2)
		"alu": frame = Mat.col(Color(0.78, 0.8, 0.82), 0.25, 0.85)
		"brick": frame = Mat.tex("brick_4", Color(1.1, 0.8, 0.6), 1.0, 0.85)
		_: frame = Mat.col(Color(0.2, 0.21, 0.23), 0.4, 0.7)
	# frame: two piers and a fascia around the opening
	for sx in [-1.0, 1.0]:
		Mat.box(n, Vector3(0.28, 3.75, 0.16), Vector3(sx * (sw / 2.0 + 0.14), 1.875, 0.08), frame)
	# sign
	var sy := 3.15
	match st[1]:
		"lightbox":
			Mat.box(n, Vector3(sw, 0.8, 0.28), Vector3(0, sy, 0.14), Mat.col(sc, 0.4, 0.0, sc.lightened(0.2), 0.9))
			Mat.box(n, Vector3(sw + 0.08, 0.06, 0.3), Vector3(0, sy + 0.42, 0.14), Mat.col(Color(0.85, 0.86, 0.88), 0.3, 0.8))
			Mat.box(n, Vector3(sw + 0.08, 0.06, 0.3), Vector3(0, sy - 0.42, 0.14), Mat.col(Color(0.85, 0.86, 0.88), 0.3, 0.8))
			Mat.label3d(n, shop[1], Vector3(0, sy, 0.285), 46, tc, 0, 6)
		"letters":
			Mat.box(n, Vector3(sw, 0.8, 0.12), Vector3(0, sy, 0.06), frame)
			var lb := Mat.label3d(n, shop[1], Vector3(0, sy, 0.2), 54, tc.lerp(Color(0.95, 0.8, 0.4), 0.5), 0, 10)
			lb.outline_modulate = sc.darkened(0.5)
		"neon":
			Mat.box(n, Vector3(sw, 0.8, 0.1), Vector3(0, sy, 0.05), Mat.col(Color(0.08, 0.08, 0.1), 0.5))
			var nl := Mat.label3d(n, shop[1], Vector3(0, sy, 0.12), 50, tc, 0, 14)
			nl.outline_modulate = Color(sc.r, sc.g, sc.b, 0.9)
			Mat.box(n, Vector3(sw - 0.3, 0.025, 0.03), Vector3(0, sy - 0.33, 0.12), Mat.col(sc, 0.3, 0.0, sc, 2.5))
		"tile_panel":
			Mat.box(n, Vector3(sw, 0.85, 0.14), Vector3(0, sy, 0.07), Mat.tex("blue_floor_tiles_01", Color(0.35, 0.6, 0.85), 0.8, 0.3))
			Mat.box(n, Vector3(sw - 0.3, 0.6, 0.02), Vector3(0, sy, 0.15), Mat.col(Color(0.06, 0.2, 0.45), 0.3))
			Mat.label3d(n, shop[1], Vector3(0, sy, 0.17), 46, Color(1, 0.97, 0.88), 0, 4)
		_:
			Mat.box(n, Vector3(sw, 0.8, 0.14), Vector3(0, sy, 0.07), Mat.tex("wood_floor", sc.lightened(0.3), 1.0, 0.6))
			Mat.box(n, Vector3(sw - 0.25, 0.6, 0.02), Vector3(0, sy, 0.15), Mat.col(sc, 0.6))
			Mat.label3d(n, shop[1], Vector3(0, sy, 0.17), 46, tc, 0, 4)
	# awning
	match st[2]:
		"stripe":
			var nst := int(max(4, round(sw / 0.5)))
			var stw := (sw - 0.2) / nst
			for i in nst:
				var aw := Mat.box(n, Vector3(stw, 0.04, 1.0), Vector3(-sw / 2.0 + 0.1 + stw * (i + 0.5), 2.55, 0.5), Mat.col(sc if i % 2 == 0 else Color(0.96, 0.95, 0.9), 0.8))
				aw.rotation.x = 0.35
		"round":
			for k in 5:
				var a := k * 0.28
				var seg := Mat.box(n, Vector3(sw - 0.2, 0.04, 0.3), Vector3(0, 2.4 + sin(a) * 0.45, 0.15 + (1.0 - cos(a)) * 0.0 + k * 0.17), Mat.col(sc.darkened(0.1), 0.8))
				seg.rotation.x = -0.9 + a * 1.2
		"solid":
			var aw2 := Mat.box(n, Vector3(sw - 0.2, 0.05, 0.95), Vector3(0, 2.6, 0.48), Mat.col(sc.darkened(0.15), 0.7))
			aw2.rotation.x = 0.3
			Mat.box(n, Vector3(sw - 0.2, 0.18, 0.03), Vector3(0, 2.38, 0.93), Mat.col(sc.darkened(0.15), 0.7))
	# blade sign sticking out from the right pier
	var bx := sw / 2.0 + 0.14
	var blade := Node3D.new()
	blade.position = Vector3(bx, 2.95, 0.55)
	blade.rotation.y = PI / 2
	n.add_child(blade)
	Mat.box(blade, Vector3(0.75, 0.5, 0.06), Vector3.ZERO, Mat.col(sc, 0.4, 0.0, sc, 0.5))
	Mat.box(n, Vector3(0.05, 0.05, 0.55), Vector3(bx, 3.22, 0.28), Mat.col(Color(0.2, 0.2, 0.2), 0.4, 0.8))
	var short: String = str(shop[1]).split(" ")[0]
	var bl := Mat.label3d(blade, short, Vector3(0, 0, 0.035), 30, tc, 0, 4)
	bl.visibility_range_end = 45.0
	var bl2 := Mat.label3d(blade, short, Vector3(0, 0, -0.035), 30, tc, PI, 4)
	bl2.visibility_range_end = 45.0
	# opening: walk-in shops build their own door + glazing (_small_shop)
	if walk_in:
		_shop_sidewalk(n, st[3], sw, sc)
		return
	# rolled-down shutter: most shops close at night (night_nodes show only after dark), a few stay
	# closed all day
	var night_open := ShopCatalog.cat(sid) in ["food", "cafe", "pharmacy"]
	if rng.randf() < (0.1 if night_open else 0.65):
		var sh := Node3D.new()
		sh.set_meta("dynamic", true)      # keep out of the static merge (it toggles at night)
		n.add_child(sh)
		Mat.box(sh, Vector3(sw - 0.1, 2.5, 0.04), Vector3(0, 1.3, 0.08), Mat.tex("concrete_floor_02", Color(0.55, 0.57, 0.6), 1.0, 0.5))
		for i in 12:
			Mat.box(sh, Vector3(sw - 0.1, 0.015, 0.05), Vector3(0, 0.15 + i * 0.2, 0.1), Mat.col(Color(0.4, 0.42, 0.45), 0.5, 0.6))
		if rng.randf() < 0.12:
			_shop_sidewalk(n, "none", sw, sc)
			return
		sh.visible = false
		night_nodes.append(sh)
	# glazing with a real shop interior behind it (interior mapping, shop mode)
	var g := Mat.box(n, Vector3(1, 1, 0.05), Vector3(0, 1.38, 0.03), _shop_room_mat(_shop_mode(sid)))
	g.scale = Vector3(sw - 0.1, 2.46, 1.0)
	g.set_meta("dynamic", true)           # interior mapping needs its own transform: never merged
	Mat.box(n, Vector3(sw - 0.1, 0.06, 0.08), Vector3(0, 2.63, 0.04), Mat.col(Color(0.2, 0.2, 0.22), 0.4, 0.7))
	Mat.box(n, Vector3(sw - 0.1, 0.18, 0.02), Vector3(0, 0.3, 0.065), Mat.col(sc, 0.6))
	Mat.box(n, Vector3(0.06, 2.5, 0.08), Vector3(sw * 0.18, 1.38, 0.04), Mat.col(Color(0.2, 0.2, 0.22), 0.4, 0.7))
	_shop_sidewalk(n, st[3], sw, sc)

var _shop_rm := {}
func _shop_room_mat(mode: int) -> ShaderMaterial:
	if not _shop_rm.has(mode):
		var m: ShaderMaterial
		if Graphics.safe_mode:
			m = ShaderMaterial.new()
			m.shader = load("res://shaders/interior.gdshader")
		else:
			m = _room_mat(Vector3(-0.5, -0.5, -4.5), Vector3(0.5, 0.62, 0.03))
		m.set_shader_parameter("mode", mode)
		m.set_shader_parameter("lit_chance", 0.9)
		_shop_rm[mode] = m
	return _shop_rm[mode]

## interior look behind a shop's glass, by trade
func _shop_mode(sid: String) -> int:
	match ShopCatalog.cat(sid):
		"food", "cafe", "bakery": return 2
		"clothes", "barber": return 3
		"tech", "jewel", "pharmacy", "bank", "flowers": return 4
		"books", "goods": return 5
	return 1

## things a shop sets out on the pavement, by trade
func _shop_sidewalk(n: Node3D, kind: String, sw: float, sc: Color) -> void:
	var z := 1.1
	match kind:
		"fruit":
			var fc := [Color(0.85, 0.15, 0.1), Color(0.95, 0.6, 0.1), Color(0.95, 0.85, 0.2), Color(0.35, 0.65, 0.2)]
			for i in 4:
				var x := -sw / 2.0 + 0.7 + i * 0.75
				var cr := Mat.box(n, Vector3(0.6, 0.3, 0.42), Vector3(x, 0.6, z), Mat.tex("wood_floor", Color(0.8, 0.65, 0.45), 1.0, 0.8))
				cr.rotation.x = -0.25
				Mat.box(n, Vector3(0.56, 0.12, 0.38), Vector3(x, 0.78, z - 0.02), Mat.col(fc[i], 0.6))
				Mat.box(n, Vector3(0.08, 0.6, 0.08), Vector3(x, 0.3, z), Mat.col(Color(0.3, 0.3, 0.3), 0.5, 0.6))
		"bread":
			# open wire rack with flatbreads cooling on it
			var steel := Mat.col(Color(0.6, 0.61, 0.63), 0.35, 0.85)
			var rx := -sw / 2.0 + 0.9
			for cx in [-0.55, 0.55]:
				for cz in [-0.17, 0.17]:
					Mat.box(n, Vector3(0.03, 1.1, 0.03), Vector3(rx + cx, 0.55, z - 0.3 + cz), steel)
			for k in 3:
				Mat.box(n, Vector3(1.12, 0.015, 0.36), Vector3(rx, 0.35 + k * 0.32, z - 0.3), steel)
				Mat.box(n, Vector3(0.95, 0.025, 0.3), Vector3(rx, 0.37 + k * 0.32, z - 0.3), Mat.col(Color(0.82, 0.58, 0.32), 0.9))
		"chairs":
			for i in 2:
				var x2 := sw / 2.0 - 0.9 - i * 1.4
				Mat.cyl(n, 0.32, 0.32, 0.03, Vector3(x2, 0.72, z), Mat.col(Color(0.92, 0.92, 0.9), 0.5), 14)
				Mat.cyl(n, 0.03, 0.05, 0.72, Vector3(x2, 0.36, z), Mat.col(Color(0.92, 0.92, 0.9), 0.5), 8)
				for sx in [-0.5, 0.5]:
					Mat.box(n, Vector3(0.38, 0.04, 0.38), Vector3(x2 + sx, 0.42, z), Mat.col(sc.lightened(0.2), 0.6))
					Mat.box(n, Vector3(0.38, 0.4, 0.04), Vector3(x2 + sx, 0.64, z + 0.19), Mat.col(sc.lightened(0.2), 0.6))
		"flowers":
			var cols := [Color(0.85, 0.1, 0.2), Color(0.98, 0.9, 0.3), Color(0.95, 0.5, 0.65), Color(0.98, 0.98, 0.95), Color(0.6, 0.3, 0.8)]
			for i in 5:
				var x3 := -sw / 2.0 + 0.6 + i * 0.55
				Mat.cyl(n, 0.16, 0.13, 0.35, Vector3(x3, 0.175, z), Mat.col(Color(0.3, 0.35, 0.4), 0.4, 0.6), 10)
				Mat.sphere(n, 0.22, Vector3(x3, 0.5, z), Mat.col(cols[i], 0.7), Vector3(1, 0.7, 1), 8)
		"crates":
			for i in 3:
				Mat.box(n, Vector3(0.5, 0.3, 0.35), Vector3(-sw / 2.0 + 0.5, 0.15 + i * 0.3, z), Mat.col([Color(0.2, 0.45, 0.8), Color(0.85, 0.2, 0.15), Color(0.2, 0.6, 0.3)][i], 0.6))
		"sacks":
			for i in 4:
				var x4 := -sw / 2.0 + 0.6 + i * 0.6
				Mat.cyl(n, 0.24, 0.22, 0.5, Vector3(x4, 0.25, z), Mat.col(Color(0.82, 0.72, 0.55), 0.95), 10)
				Mat.cyl(n, 0.21, 0.21, 0.04, Vector3(x4, 0.49, z), Mat.col([Color(0.6, 0.4, 0.2), Color(0.85, 0.65, 0.25), Color(0.75, 0.2, 0.1), Color(0.45, 0.55, 0.25)][i], 0.8), 10)
		"books":
			Mat.box(n, Vector3(1.4, 0.75, 0.5), Vector3(-sw / 2.0 + 1.0, 0.375, z), Mat.tex("wood_floor", Color(0.6, 0.42, 0.28), 1.0, 0.6))
			for i in 6:
				Mat.box(n, Vector3(0.2, 0.04, 0.28), Vector3(-sw / 2.0 + 0.45 + i * 0.22, 0.77, z), Mat.col([Color(0.7, 0.2, 0.15), Color(0.15, 0.35, 0.65), Color(0.9, 0.75, 0.3)][i % 3], 0.6))
		"grill":
			Mat.box(n, Vector3(1.0, 0.85, 0.45), Vector3(sw / 2.0 - 0.8, 0.425, z - 0.2), Mat.col(Color(0.25, 0.25, 0.27), 0.5, 0.7))
			Mat.box(n, Vector3(0.95, 0.04, 0.4), Vector3(sw / 2.0 - 0.8, 0.86, z - 0.2), Mat.col(Color(1.0, 0.35, 0.1), 0.6, 0.0, Color(1.0, 0.35, 0.05), 2.0))
		"cross":
			var cb := Node3D.new()
			cb.position = Vector3(-sw / 2.0 - 0.14, 3.0, 0.5)
			n.add_child(cb)
			var green := Mat.col(Color(0.1, 0.7, 0.3), 0.3, 0.0, Color(0.15, 1.0, 0.4), 1.8)
			Mat.box(cb, Vector3(0.12, 0.5, 0.5), Vector3.ZERO, green)
			Mat.box(cb, Vector3(0.12, 0.16, 0.5), Vector3.ZERO, green)
			Mat.box(cb, Vector3(0.12, 0.5, 0.16), Vector3.ZERO, green)
		"pole":
			var pl := Mat.cyl(n, 0.09, 0.09, 0.8, Vector3(-sw / 2.0 - 0.14, 2.2, 0.25), Mat.col(Color(0.9, 0.9, 0.92), 0.3), 12)
			Mat.cyl(n, 0.092, 0.092, 0.12, Vector3(-sw / 2.0 - 0.14, 2.35, 0.25), Mat.col(Color(0.85, 0.1, 0.1), 0.4), 12)
			Mat.cyl(n, 0.092, 0.092, 0.12, Vector3(-sw / 2.0 - 0.14, 2.05, 0.25), Mat.col(Color(0.1, 0.2, 0.8), 0.4), 12)
			pl.name = "barber_pole"
		"cakes":
			Mat.box(n, Vector3(1.1, 0.9, 0.5), Vector3(sw / 2.0 - 0.8, 0.45, z - 0.2), Mat.glass(Color(0.85, 0.9, 0.95, 0.35)))
			for i in 3:
				Mat.cyl(n, 0.12, 0.12, 0.12, Vector3(sw / 2.0 - 1.1 + i * 0.3, 0.6, z - 0.2), Mat.col([Color(0.95, 0.8, 0.85), Color(0.45, 0.25, 0.15), Color(0.98, 0.95, 0.85)][i], 0.6), 12)

## v0.16: what makes a Tehran apartment front look lived-in: the yellow gas riser climbing one edge
## with a branch into every floor and a meter box at the bottom, a grey rain downpipe on the other
## edge, and the residents' own door beside the shop (canopy, blue house-number plate, intercom).
func _facade_life(n: Node3D, w: float, h: float, floors: int, walk_in: bool) -> void:
	var gl := n.global_transform
	# v0.16.2: one riser per building, always on the same side (neighbours never double up), starting
	# above the shopfront so it never crosses a shop window
	var gx := w / 2.0 - 0.2
	var top := h - 0.4
	var y0 := 3.9
	gas_t.append(gl * Transform3D(Basis().scaled(Vector3(1, top - y0, 1)), Vector3(gx, y0 + (top - y0) / 2.0, 0.3)))
	for f in floors:
		var y := 3.8 + f * 3.1 + 0.35
		gasb_t.append(gl * Transform3D(Basis(Vector3.FORWARD, PI / 2).scaled(Vector3(0.6, 1, 1)), Vector3(gx - signf(gx) * 0.3, y, 0.32)))
	meter_t.append(gl * Transform3D(Basis(), Vector3(gx - 0.42, 4.35, 0.26)))
	down_t.append(gl * Transform3D(Basis().scaled(Vector3(1, h - y0, 1)), Vector3(-w / 2.0 + 0.12, y0 + (h - y0) / 2.0, 0.3)))
	# residents' entrance where the shop sign leaves room
	var sw: float = min(w - 1.0, 7.0)
	if not walk_in and w >= 9.0:
		sw = min(w - 3.2, 7.0)
	var room := (w - sw) / 2.0
	if room >= 1.5 and not walk_in:
		var dx := -(sw / 2.0 + 0.28 + (room - 0.28) / 2.0)
		door_t.append(gl * Transform3D(Basis(), Vector3(dx, 1.12, 0.06)))
		canopy_t.append(gl * Transform3D(Basis(), Vector3(dx, 2.42, 0.45)))
		plate_t.append(gl * Transform3D(Basis(), Vector3(dx + 0.62, 1.7, 0.08)))
		var lb := Mat.label3d(n, "پلاک %d" % (12 + rng.randi() % 180), Vector3(dx + 0.62, 1.7, 0.125), 14, Color.WHITE, 0, 0)
		lb.visibility_range_end = 25.0

## Shape-grammar terminals rendered with the Blender facade kit (asset_tools/buildings/build_facades.py):
## facade_<style>_<win|wide|balc|stair|crown>, one MultiMesh per module, scaled to the bay width.
func _kit_facade(n: Node3D, plan: Dictionary, style: String, h: float, d: float, tint: Color) -> void:
	var gl := n.global_transform
	var fl: int = plan.floors - (1 if plan.setback else 0)
	var sx: float = plan.bay_w / 3.0
	var names := {"W": "win2" if style == "brick" else "win", "D": "wide", "B": "balc", "S": "stair"}
	for f in fl:
		for i in plan.pattern.size():
			var k := "facade_%s_%s" % [style, names[plan.pattern[i]]]
			if not bay_t.has(k):
				bay_t[k] = []
			var x := ShapeGrammar.bay_x(plan, i)
			bay_t[k].append(gl * Transform3D(Basis().scaled(Vector3(sx, 1, 1)), Vector3(x, 3.8 + f * 3.1, 0.21)))
			# lit windows at night (behind the glass of window bays)
			if plan.pattern[i] != "S" and rng.randf() < 0.3:
				win_lit_t.append(gl * Transform3D(Basis().scaled(Vector3(sx * 0.9, 0.95, 1)), Vector3(x, 3.8 + f * 3.1 + 1.6, 0.05)))
			# v0.16.2: split-AC units under some windows, pots on balconies
			if plan.pattern[i] in ["W", "D"] and rng.randf() < 0.22:
				ac_t.append(gl * Transform3D(Basis(), Vector3(x + rng.randf_range(-0.3, 0.3), 3.8 + f * 3.1 + 0.45, 0.42)))
			elif plan.pattern[i] == "B" and rng.randf() < 0.55:
				plant_t.append(gl * Transform3D(Basis(), Vector3(x + rng.randf_range(-0.7, 0.7), 3.8 + f * 3.1 + 0.25, 0.55)))
	var ck := "facade_%s_crown" % style
	if not bay_t.has(ck):
		bay_t[ck] = []
	for i in plan.pattern.size():
		var x := ShapeGrammar.bay_x(plan, i)
		bay_t[ck].append(gl * Transform3D(Basis().scaled(Vector3(sx, 1, 1)), Vector3(x, h - (0.6 if style == "romi" else 0.1), 0.21)))
	var top := h + 0.35 + (3.1 if plan.setback else 0.0)
	if plan.crown == "roofroom":
		var sxr := ShapeGrammar.bay_x(plan, plan.stair)
		Mat.box(n, Vector3(min(plan.bay_w, 3.0), 2.5, 3.2), Vector3(sxr, top + 1.25, -d * 0.45), Mat.col(tint.darkened(0.1), 0.85), true)
	for i in rng.randi_range(1, 3):
		tank_t.append(gl * Transform3D(Basis(), Vector3(rng.randf_range(-plan.bay_w, plan.bay_w), top + 0.35, -rng.randf_range(d * 0.6, d - 1.5))))
	if rng.randf() < 0.7:
		dish_t.append(gl * Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, -0.7), Vector3(rng.randf_range(-plan.bay_w, plan.bay_w), top + 0.15, -rng.randf_range(d * 0.5, d - 1.5))))

## Terminals of the shape grammar: one bay pattern on every floor of the shaft, the stair core's
## half-storey windows, and the crown (roof room over the stair, tanks, dish).
func _grammar_facade(n: Node3D, plan: Dictionary, h: float, d: float, tint: Color) -> void:
	var gl := n.global_transform
	var fl: int = plan.floors - (1 if plan.setback else 0)
	var bw: float = plan.bay_w
	for f in fl:
		var y := 3.8 + f * 3.1 + 1.55
		for i in plan.pattern.size():
			var sym: String = plan.pattern[i]
			var x := ShapeGrammar.bay_x(plan, i)
			match sym:
				"S":
					var ys := y + 1.1
					if ys < h - 0.6:
						var ts := gl * Transform3D(Basis().scaled(Vector3(0.45, 0.45, 1)), Vector3(x, ys, 0.02))
						win_t.append(ts)
						if rng.randf() < 0.6:
							win_lit_t.append(gl * Transform3D(Basis().scaled(Vector3(0.45, 0.45, 1)), Vector3(x, ys, 0.075)))
					band_t.append(gl * Transform3D(Basis().scaled(Vector3(min(bw, 1.6), 1, 1)), Vector3(x, 3.8 + f * 3.1, 0.06)))
					band_c.append(tint.darkened(0.3))
				_:
					var sx := 1.55 if sym == "D" else 1.0
					var wt := Basis().scaled(Vector3(sx, 1, 1))
					win_t.append(gl * Transform3D(wt, Vector3(x, y, 0.02)))
					frame_t.append(gl * Transform3D(wt, Vector3(x, y, 0.035)))
					if rng.randf() < 0.35:
						win_lit_t.append(gl * Transform3D(wt, Vector3(x, y, 0.075)))
					sill_t.append(gl * Transform3D(wt, Vector3(x, y - 0.9, 0.08)))
					if sym == "B":
						balc_t.append(gl * Transform3D(Basis(), Vector3(x, y - 1.05, 0.55)))
						rail_t.append(gl * Transform3D(Basis(), Vector3(x, y - 0.55, 1.05)))
						if rng.randf() < 0.4:
							plant_t.append(gl * Transform3D(Basis(), Vector3(x + rng.randf_range(-0.8, 0.8), y - 0.75, 0.85)))
					elif rng.randf() < plan.ac_chance:
						ac_t.append(gl * Transform3D(Basis(), Vector3(x + 1.0, y - 0.6, 0.25)))
	# crown
	var top := h + 0.35
	if plan.setback:
		top += 3.1
	if plan.crown == "roofroom":
		var sxr := ShapeGrammar.bay_x(plan, plan.stair)
		Mat.box(n, Vector3(min(bw, 3.0), 2.5, 3.2), Vector3(sxr, top + 1.25, -d * 0.45), Mat.col(tint.darkened(0.1), 0.85), true)
		Mat.box(n, Vector3(0.9, 2.0, 0.05), Vector3(sxr, top + 1.0, -d * 0.45 + 1.62), Mat.col(Color(0.35, 0.36, 0.38), 0.4, 0.6))
	for i in rng.randi_range(1, 3):
		tank_t.append(gl * Transform3D(Basis(), Vector3(rng.randf_range(-bw, bw), top + 0.35, -rng.randf_range(d * 0.6, d - 1.5))))
	if rng.randf() < 0.7:
		dish_t.append(gl * Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, -0.7), Vector3(rng.randf_range(-bw, bw), top + 0.15, -rng.randf_range(d * 0.5, d - 1.5))))

# ---------------------------------------------------------------- v0.5 walk-in small shops
var small_shops: Array = []      # [{"id", "cat", "title", "node"}] for the map + smoke test

## Hollow ground floor (3.8 m) of a generic building turned into a walk-in shop: glazed front with a
## door, themed interior walls/floor, counter + shopkeeper, and category dressing.
func _small_shop(n: Node3D, shop: Array, w: float, d: float, gh: float, ext: Material) -> void:
	var sid: String = shop[0]
	var cat := ShopCatalog.cat(sid)
	var accent: Color = shop[2]
	var depth: float = min(d - 0.4, 9.0)
	var t := 0.25
	var in_wall: Material
	var floor_m: Material
	match cat:
		"food", "cafe":
			in_wall = Mat.tex("brick_4", Color(1.0, 0.86, 0.74), 1.6)
			floor_m = Mat.tex("blue_floor_tiles_01", Color(0.9, 0.82, 0.72), 1.2, 0.4)
		"bakery":
			in_wall = Mat.tex("painted_plaster_wall", Color(1.0, 0.94, 0.84), 1.4, 0.9)
			floor_m = Mat.tex("concrete_floor_02", Color(0.85, 0.8, 0.72), 1.5, 0.6)
		"pharmacy", "bank", "tech", "jewel":
			in_wall = Mat.tex("painted_plaster_wall", Color(0.97, 0.98, 1.0), 1.4, 0.8)
			floor_m = Mat.tex("marble_01", Color(0.92, 0.93, 0.95), 1.6, 0.25)
		"barber", "clothes", "books", "flowers":
			in_wall = Mat.tex("painted_plaster_wall", Color(0.96, 0.9, 0.82), 1.4, 0.85)
			floor_m = Mat.tex("wood_floor", Color(0.82, 0.72, 0.6), 1.6, 0.5)
		_:
			in_wall = Mat.tex("painted_plaster_wall", Color(0.95, 0.95, 0.92), 1.4, 0.9)
			floor_m = Mat.tex("marble_01", Color(0.9, 0.9, 0.88), 1.6, 0.35)
	# shell
	Mat.box(n, Vector3(w - 0.1, 0.06, depth), Vector3(0, 0.03, -depth / 2.0), floor_m)
	Mat.box(n, Vector3(w - 0.1, 0.06, depth), Vector3(0, gh - 0.05, -depth / 2.0), Mat.col(Color(0.96, 0.96, 0.94), 0.9))
	# v0.8: crown moulding where walls meet the ceiling, and a skirting board
	var crown := Mat.col(Color(0.97, 0.96, 0.92), 0.6)
	var skirt := Mat.col(Color(0.22, 0.18, 0.15), 0.5)
	for sx in [-1.0, 1.0]:
		Mat.box(n, Vector3(0.1, 0.14, depth - 0.3), Vector3(sx * (w / 2.0 - t - 0.06), gh - 0.15, -depth / 2.0), crown)
		Mat.box(n, Vector3(0.03, 0.1, depth - 0.3), Vector3(sx * (w / 2.0 - t - 0.025), 0.11, -depth / 2.0), skirt)
	Mat.box(n, Vector3(w - 0.6, 0.14, 0.1), Vector3(0, gh - 0.15, -depth + t + 0.06), crown)
	for sx in [-1.0, 1.0]:
		Mat.box(n, Vector3(t, gh, depth), Vector3(sx * (w / 2.0 - t / 2.0), gh / 2.0, -depth / 2.0), ext, true)
		Mat.box(n, Vector3(0.02, gh - 0.1, depth - 0.3), Vector3(sx * (w / 2.0 - t - 0.011), gh / 2.0, -depth / 2.0), in_wall)
	Mat.box(n, Vector3(w, gh, t), Vector3(0, gh / 2.0, -depth + t / 2.0), ext, true)
	Mat.box(n, Vector3(w - 0.6, gh - 0.1, 0.02), Vector3(0, gh / 2.0, -depth + t + 0.011), in_wall)
	if d - depth > 0.3:
		Mat.box(n, Vector3(w, gh, d - depth), Vector3(0, gh / 2.0, -depth - (d - depth) / 2.0), ext, true)
	# front: door (1.7 m) in the middle, glazed bays either side, stall riser + lintel
	var door_w := 1.7
	var door_h := 2.6
	var seg := (w - door_w) / 2.0
	var frame := Mat.col(Color(0.18, 0.18, 0.2), 0.4, 0.6)
	for sx in [-1.0, 1.0]:
		var cx: float = sx * (door_w / 2.0 + seg / 2.0)
		Mat.box(n, Vector3(seg, 0.55, t), Vector3(cx, 0.275, -t / 2.0), ext, true)
		Mat.box(n, Vector3(seg - 0.2, door_h - 0.55, 0.04), Vector3(cx, 0.55 + (door_h - 0.55) / 2.0, -t / 2.0), Mat.glass(Color(0.75, 0.85, 0.9, 0.22)), true)
		Mat.box(n, Vector3(0.12, door_h, t + 0.04), Vector3(sx * (door_w / 2.0 + 0.06), door_h / 2.0, -t / 2.0), frame, true)
		Mat.box(n, Vector3(0.12, door_h, t + 0.04), Vector3(sx * (w / 2.0 - 0.06), door_h / 2.0, -t / 2.0), frame)
	Mat.box(n, Vector3(w, gh - door_h, t), Vector3(0, door_h + (gh - door_h) / 2.0, -t / 2.0), ext, true)
	Mat.box(n, Vector3(w - 0.2, 0.07, 0.06), Vector3(0, door_h, 0.0), frame)
	# open glass door leaf swung inward (reads as a real door from the street)
	var leaf := Node3D.new()
	leaf.position = Vector3(-door_w / 2.0 + 0.04, 0, -t / 2.0)
	leaf.rotation.y = -1.25
	n.add_child(leaf)
	Mat.box(leaf, Vector3(door_w - 0.12, door_h - 0.08, 0.04), Vector3((door_w - 0.12) / 2.0, door_h / 2.0, 0), Mat.glass(Color(0.75, 0.85, 0.9, 0.25)))
	Mat.box(leaf, Vector3(0.04, door_h - 0.08, 0.06), Vector3(door_w - 0.14, door_h / 2.0, 0), frame)
	Mat.box(leaf, Vector3(0.03, 0.3, 0.05), Vector3(door_w - 0.3, 1.05, 0.05), Mat.col(Color(0.8, 0.8, 0.82), 0.2, 0.9))
	# "باز است" plaque + doormat
	Mat.box(n, Vector3(0.5, 0.18, 0.02), Vector3(door_w / 2.0 + 0.5, 1.65, 0.01), Mat.col(Color(0.1, 0.5, 0.25), 0.5, 0, Color(0.2, 0.9, 0.4), 0.8))
	var open_l := Mat.label3d(n, "باز است", Vector3(door_w / 2.0 + 0.5, 1.65, 0.025), 28, Color.WHITE, 0, 2)
	open_l.pixel_size = 0.004
	# interior finish: accent wainscot, a framed picture, a plant by the door, pendant lamps
	var wains := Mat.col(accent.darkened(0.2), 0.6)
	var trim := Mat.col(Color(0.85, 0.75, 0.5), 0.4, 0.5)
	for sx in [-1.0, 1.0]:
		Mat.box(n, Vector3(0.03, 1.0, depth - 0.4), Vector3(sx * (w / 2.0 - t - 0.025), 0.5, -depth / 2.0), wains)
		Mat.box(n, Vector3(0.05, 0.05, depth - 0.4), Vector3(sx * (w / 2.0 - t - 0.03), 1.0, -depth / 2.0), trim)
	Mat.box(n, Vector3(w - 0.6, 1.0, 0.03), Vector3(0, 0.5, -depth + t + 0.025), wains)
	Mat.box(n, Vector3(w - 0.6, 0.05, 0.05), Vector3(0, 1.0, -depth + t + 0.03), trim)
	var pic := Node3D.new()
	pic.position = Vector3(w / 2.0 - t - 0.05, 1.9, -depth * 0.35)
	pic.rotation.y = -PI / 2
	n.add_child(pic)
	Mat.box(pic, Vector3(1.0, 0.7, 0.04), Vector3.ZERO, Mat.col(Color(0.35, 0.22, 0.1), 0.5))
	Mat.box(pic, Vector3(0.88, 0.58, 0.01), Vector3(0, 0, 0.025), Mat.col([Color(0.25, 0.45, 0.7), Color(0.75, 0.55, 0.3), Color(0.3, 0.55, 0.35)][rng.randi() % 3], 0.8))
	Mat.box(pic, Vector3(0.88, 0.2, 0.012), Vector3(0, -0.19, 0.026), Mat.col(Color(0.92, 0.85, 0.7), 0.8))
	Mat.cyl(n, 0.2, 0.15, 0.35, Vector3(-w / 2.0 + 0.6, 0.175, -0.7), Mat.col(Color(0.65, 0.35, 0.2), 0.7))
	Mat.sphere(n, 0.32, Vector3(-w / 2.0 + 0.6, 0.65, -0.7), Mat.col(Color(0.2, 0.5, 0.22), 0.9), Vector3(1, 1.3, 1), 8)
	for k in 2:
		var lz := -depth * (0.3 + k * 0.35)
		Mat.cyl(n, 0.01, 0.01, 0.6, Vector3(0, gh - 0.4, lz), Mat.col(Color(0.1, 0.1, 0.1), 0.5))
		Mat.cyl(n, 0.08, 0.22, 0.18, Vector3(0, gh - 0.78, lz), Mat.col(accent, 0.5, 0.2, Color(1, 0.85, 0.6), 0.6))
	Mat.box(n, Vector3(1.5, 0.02, 0.9), Vector3(0, 0.06, 0.55), Mat.col(Color(0.18, 0.13, 0.1), 1.0))
	# warm light inside (fades out with distance so the street does not pay for it)
	var ol := OmniLight3D.new()
	ol.position = Vector3(0, gh - 0.7, -depth / 2.0)
	ol.omni_range = max(w, depth) * 0.85
	ol.light_energy = 1.3
	ol.light_color = Color(1, 0.9, 0.75) if cat in ["food", "cafe", "bakery", "barber", "clothes"] else Color(0.95, 1.0, 1.0)
	ol.distance_fade_enabled = true
	ol.distance_fade_begin = 22.0
	ol.distance_fade_length = 8.0
	n.add_child(ol)
	Mat.box(n, Vector3(min(w - 2.0, 4.0), 0.04, 0.5), Vector3(0, gh - 0.1, -depth * 0.45), Mat.col(Color.WHITE, 0.5, 0, ol.light_color, 2.0))
	# interior zone (tips + the map) and the counter interaction
	var zone := Area3D.new()
	zone.collision_layer = 0
	zone.collision_mask = 2
	var zcs := CollisionShape3D.new()
	var zb := BoxShape3D.new()
	zb.size = Vector3(w - 0.8, 2.6, depth - 0.6)
	zcs.shape = zb
	zone.add_child(zcs)
	zone.position = Vector3(0, 1.3, -depth / 2.0)
	zone.set_meta("building", "s:" + sid)
	zone.set_meta("title", shop[1])
	n.add_child(zone)
	interactables.append(zone)
	var clen: float = clamp(w * 0.4, 2.0, 3.4)
	var cpos := Vector3(w / 2.0 - clen / 2.0 - 0.9, 0, -depth + 1.9)
	var cmat := Mat.col(accent.darkened(0.35), 0.5, 0.1)
	if cat in ["pharmacy", "bank", "tech"]:
		cmat = Mat.col(Color(0.95, 0.95, 0.96), 0.35, 0.1)
	_counter(n, cpos, clen, cmat, "s:" + sid, {}, str(ShopCatalog.PROMPT.get(cat, "خرید")))
	(shopkeepers.back() as Humanoid).set_lod(28.0)
	_small_interior(n, sid, cat, shop, w, depth, cpos, clen)
	_back_wall_display(n, cat, accent, w, depth)
	small_shops.append({"id": sid, "cat": cat, "title": shop[1], "node": n, "w": w, "depth": depth, "cpos": cpos})

func _small_interior(n: Node3D, sid: String, cat: String, shop: Array, w: float, depth: float, cpos: Vector3, clen: float) -> void:
	var accent: Color = shop[2]
	var wood := Mat.tex("wood_floor", Color(0.55, 0.36, 0.22), 1.0, 0.6)
	var left_x := -w / 2.0 + 0.35
	match cat:
		"food", "cafe":
			# two tables, two chairs each (chairs are sit props; eat-in trays are eaten here)
			var ntab: int = 2 if w >= 9.5 else 1
			for i in ntab:
				var tp := Vector3(-w / 2.0 + 1.6 + i * 2.6, 0, -depth / 2.0 + 0.6)
				if cat == "cafe" and sid == "chaikhane":
					# takht (carpeted daybed) of a traditional teahouse
					Mat.box(n, Vector3(1.6, 0.45, 1.1), tp + Vector3(0, 0.225, 0), wood, true)
					Mat.box(n, Vector3(1.55, 0.04, 1.05), tp + Vector3(0, 0.47, 0), Mat.col(Color(0.62, 0.12, 0.12), 0.95))
					var pt := Prop.create("chair", n, tp + Vector3(0, 0.0, 0.3), PI)
					for ch in pt.get_children():
						ch.queue_free()       # sit on the takht itself
					props.append(pt)
					continue
				Mat.box(n, Vector3(1.0, 0.04, 0.75), tp + Vector3(0, 0.75, 0), Mat.col(Color(0.95, 0.94, 0.9), 0.5))
				Mat.cyl(n, 0.05, 0.08, 0.73, tp + Vector3(0, 0.365, 0), Mat.col(Color(0.2, 0.2, 0.22), 0.4, 0.7))
				Mat.add_box_collider(n, Vector3(1.0, 0.78, 0.75), tp + Vector3(0, 0.39, 0))
				Mat.cyl(n, 0.03, 0.03, 0.12, tp + Vector3(0.3, 0.83, 0.1), Mat.col(Color(0.9, 0.2, 0.15), 0.5))   # sumac shaker
				props.append(Prop.create("chair", n, tp + Vector3(0, 0, 0.75), PI))
				props.append(Prop.create("chair", n, tp + Vector3(0, 0, -0.75), 0.0))
			# wall TV menu board (picture of the dishes + prices), above the counter
			_menu_tv(n, Vector3(cpos.x, 2.75, -depth + 0.3), ShopCatalog.items(sid), shop[1])
			if cat == "food":
				# grill with glowing coals and skewers behind the counter
				var gp := Vector3(cpos.x - clen / 2.0 + 0.6, 0, -depth + 0.65)
				Mat.box(n, Vector3(1.2, 0.9, 0.55), gp + Vector3(0, 0.45, 0), Mat.col(Color(0.15, 0.15, 0.15), 0.4, 0.7), true)
				Mat.box(n, Vector3(1.1, 0.04, 0.45), gp + Vector3(0, 0.92, 0), Mat.col(Color(0.9, 0.3, 0.05), 0.9, 0, Color(1.0, 0.35, 0.05), 2.5))
				for k in 5:
					Mat.box(n, Vector3(0.02, 0.03, 0.6), gp + Vector3(-0.4 + k * 0.2, 0.98, 0), Mat.col(Color(0.45, 0.22, 0.1), 0.8))
			else:
				# samovar on the counter
				Mat.cyl(n, 0.13, 0.16, 0.42, cpos + Vector3(-clen / 2.0 + 0.3, 1.31, 0), Mat.col(Color(0.8, 0.65, 0.3), 0.25, 0.9))
				Mat.cyl(n, 0.07, 0.05, 0.12, cpos + Vector3(-clen / 2.0 + 0.3, 1.58, 0), Mat.col(Color(0.95, 0.95, 0.95), 0.3))
		"bakery":
			# v0.5: sangak/barbari bakeries get the Blender oven (checker brick, dark arch, glowing
			# pebble bed, dough tub, peel, flour sacks) and the slanted steel cooling rack.
			var oven: Node3D = AssetHook.instance("item", "sangak_oven") if sid in ["sangak", "barbari"] else null
			if oven != null:
				oven.name = "SangakOven"
				oven.position = Vector3(-w / 2.0 + 2.55, 0, -depth + 1.85)
				n.add_child(oven)
				Mat.add_box_collider(n, Vector3(3.4, 2.1, 1.6), oven.position + Vector3(-0.3, 1.05, -0.65))
				var fire := OmniLight3D.new()
				fire.position = oven.position + Vector3(0, 1.1, 0.2)
				fire.light_color = Color(1.0, 0.55, 0.2)
				fire.light_energy = 1.6
				fire.omni_range = 3.5
				n.add_child(fire)
				var rack: Node3D = AssetHook.instance("item", "bread_rack")
				if rack != null:
					rack.name = "BreadRack"
					rack.position = Vector3(-w / 2.0 + 0.75, 0, -depth / 2.0 + 1.6)
					rack.rotation.y = -PI / 2
					n.add_child(rack)
					Mat.add_box_collider(n, Vector3(0.9, 1.2, 1.7), rack.position + Vector3(0.35, 0.6, 0))
				return
			# tanoor (oven mouth glowing) and bread racks
			var op := Vector3(cpos.x, 0, -depth + 0.55)
			Mat.box(n, Vector3(1.8, 1.6, 0.6), op + Vector3(0, 0.8, 0), Mat.tex("brick_4", Color(0.85, 0.6, 0.45), 1.0), true)
			Mat.box(n, Vector3(0.9, 0.45, 0.04), op + Vector3(0, 0.95, 0.31), Mat.col(Color(1, 0.45, 0.1), 0.9, 0, Color(1, 0.45, 0.08), 3.0))
			for i in 3:
				Mat.box(n, Vector3(1.6, 0.03, 0.45), Vector3(left_x + 0.25, 0.5 + i * 0.5, -depth / 2.0), wood, i == 0)
				for k in 4:
					var bb := Mat.box(n, Vector3(0.24, 0.025, 0.4), Vector3(left_x + 0.25, 0.53 + i * 0.5, -depth / 2.0 - 0.6 + k * 0.4), Mat.col(Color(0.78, 0.55, 0.3), 0.9))
					bb.rotation.z = 0.08
			if sid in ["ghannadi", "shirini"]:
				# glass pastry display in front of the counter
				Mat.box(n, Vector3(clen, 0.9, 0.5), cpos + Vector3(0, 0.45, 0.65), Mat.col(Color(0.95, 0.95, 0.95), 0.4), true)
				Mat.box(n, Vector3(clen, 0.35, 0.5), cpos + Vector3(0, 1.08, 0.65), Mat.glass(Color(0.85, 0.95, 1.0, 0.2)))
				for k in int(clen / 0.18):
					Mat.sphere(n, 0.05, cpos + Vector3(-clen / 2.0 + 0.1 + k * 0.18, 0.95, 0.65), Mat.col([Color(0.95, 0.85, 0.6), Color(0.6, 0.35, 0.2), Color(0.98, 0.7, 0.75)][k % 3], 0.6), Vector3(1, 0.6, 1), 8)
		"grocery", "pharmacy":
			var boxes := []
			var bc := []
			var bots := []
			var botc := []
			var pal := [accent, accent.lightened(0.4), Color(0.95, 0.95, 0.9), Color(0.9, 0.45, 0.1), Color(0.2, 0.55, 0.85)]
			if cat == "pharmacy":
				pal = [Color(0.95, 0.95, 0.97), Color(0.2, 0.6, 0.35), Color(0.3, 0.55, 0.85), Color(0.9, 0.3, 0.3)]
			_shelf(n, Vector3(left_x + 0.3, 0, -depth / 2.0), min(depth - 2.5, 4.0), 4, PI / 2, boxes, bc, bots, botc, pal, 0.45)
			_shelf(n, Vector3(cpos.x - 0.2, 0, -depth + 0.55), clen + 0.6, 4, 0.0, boxes, bc, bots, botc, pal, 0.45)
			_goods_batch(n, boxes, bc, bots, botc)
			if cat == "pharmacy":
				var cross := Mat.box(n, Vector3(0.8, 0.25, 0.08), Vector3(w / 2.0 - 0.7, 3.25, 0.3), Mat.col(Color(0.1, 0.7, 0.3), 0.4, 0, Color(0.1, 1.0, 0.4), 2.5))
				var cross2 := Mat.box(n, Vector3(0.25, 0.8, 0.08), Vector3(w / 2.0 - 0.7, 3.25, 0.3), Mat.col(Color(0.1, 0.7, 0.3), 0.4, 0, Color(0.1, 1.0, 0.4), 2.5))
				cross.name = "PharmacyCross"
				cross2.name = "PharmacyCross2"
			else:
				# fruit / produce crates at the window
				for k in 3:
					var cp := Vector3(-w / 2.0 + 1.2 + k * 0.8, 0, -0.9)
					Mat.box(n, Vector3(0.65, 0.35, 0.45), cp + Vector3(0, 0.45, 0), wood, k == 0)
					Mat.box(n, Vector3(0.6, 0.06, 0.4), cp + Vector3(0, 0.63, 0), Mat.col([Color(0.85, 0.15, 0.1), Color(0.95, 0.6, 0.1), Color(0.4, 0.7, 0.2)][k], 0.6))
		"barber":
			for i in 2:
				var bp := Vector3(left_x + 0.9, 0, -1.6 - i * 1.8)
				Mat.box(n, Vector3(0.04, 1.1, 0.9), Vector3(left_x + 0.02, 1.55, bp.z), Mat.col(Color(0.8, 0.9, 0.95), 0.05, 0.9))   # mirror
				Mat.box(n, Vector3(0.4, 0.06, 1.1), Vector3(left_x + 0.25, 0.9, bp.z), Mat.col(Color(0.95, 0.95, 0.95), 0.3))
				props.append(Prop.create("barber_chair", n, bp, -PI / 2))
			# barber pole outside
			var pole := Mat.cyl(n, 0.08, 0.08, 0.7, Vector3(w / 2.0 - 0.45, 2.3, 0.15), Mat.col(Color(0.95, 0.95, 0.95), 0.4, 0, Color(0.9, 0.2, 0.2), 0.6))
			pole.name = "BarberPole"
		"bank":
			# teller glass + an ATM inside + waiting seats
			Mat.box(n, Vector3(clen, 1.0, 0.03), cpos + Vector3(0, 1.6, 0.36), Mat.glass(Color(0.85, 0.95, 1.0, 0.25)))
			props.append(Prop.create("atm", n, Vector3(left_x + 0.35, 0, -depth + 1.2), PI / 2))
			for k in 3:
				props.append(Prop.create("chair", n, Vector3(left_x + 0.6, 0, -1.4 - k * 0.6), PI / 2))
			Mat.label3d(n, "نوبت: ۱۲۳", Vector3(cpos.x, 2.55, -depth + 0.3), 26, Color(1, 0.3, 0.2), 0, 2)
		"tech":
			for k in 2:
				var tp2 := Vector3(-w / 2.0 + 1.5 + k * 1.6, 0, -depth / 2.0 + 0.4)
				Mat.box(n, Vector3(1.2, 0.95, 0.6), tp2 + Vector3(0, 0.475, 0), Mat.col(Color(0.95, 0.95, 0.96), 0.3), true)
				for j in 4:
					Mat.box(n, Vector3(0.08, 0.15, 0.01), tp2 + Vector3(-0.45 + j * 0.3, 1.03, 0), Mat.col(Color(0.05, 0.05, 0.08), 0.2, 0, Color(0.3, 0.6, 1.0), 0.8))
			_menu_tv(n, Vector3(cpos.x, 2.75, -depth + 0.3), ShopCatalog.items(sid), shop[1])
		"clothes":
			# rails of hanging garments (pick, try on in the fitting booth, then pay)
			for r in 2:
				var rp := Vector3(left_x + 0.4, 0, -1.6 - r * 2.0)
				Mat.box(n, Vector3(0.04, 0.04, 1.6), rp + Vector3(0, 1.7, 0), Mat.col(Color(0.7, 0.7, 0.72), 0.2, 0.9))
				for k in 7:
					var gc: Color = [Color("#bf1f1f"), Color("#f2f2f2"), Color("#1a1a1a"), Color("#338c4d"), Color("#d9a62e"), Color("#33528c"), Color("#a08a60")][(k + r * 3) % 7]
					Mat.box(n, Vector3(0.36, 0.7, 0.05), rp + Vector3(0.05, 1.3, -0.7 + k * 0.22), Mat.col(gc, 0.85), false, PI / 2)
			# fitting booth with curtain
			var fb := Vector3(-w / 2.0 + 1.0, 0, -depth + 1.0)
			Mat.box(n, Vector3(1.2, 2.2, 0.05), fb + Vector3(0.6, 1.1, 0.6), Mat.col(Color(0.5, 0.1, 0.15), 0.95))
			Mat.label3d(n, "اتاق پرو", fb + Vector3(0.6, 2.35, 0.64), 22, Color(1, 0.9, 0.7), 0, 2)
		"books":
			# floor-to-ceiling bookcases down the left wall and behind, a table of new books in the middle
			var z := -2.6
			while z - 1.2 > -depth + 1.0:
				_fit(n, "bookcase", Vector3(-w / 2.0 + 0.25 + 0.44, 0, z), PI / 2, Vector3(2.4, 2.7, 0.44), Vector3(0, 1.35, -0.22))
				z -= 2.45
			if cpos.x - clen / 2.0 - 0.3 - (-w / 2.0 + 0.8) >= 2.4:
				_fit(n, "bookcase", Vector3(-w / 2.0 + 0.8 + 1.2 + 0.05, 0, -depth + 0.25 + 0.44), 0.0, Vector3(2.4, 2.7, 0.44), Vector3(0, 1.35, -0.22))
			_fit(n, "book_table", Vector3(-w / 2.0 + 2.1, 0, -depth / 2.0 + 0.3), PI / 2, Vector3(1.6, 0.85, 0.9), Vector3(0, 0.4, 0))
			if sid == "kiosk":
				# newspapers fanned on the counter
				for k in 4:
					Mat.box(n, Vector3(0.32, 0.01, 0.45), cpos + Vector3(-clen / 2.0 + 0.3 + k * 0.36, 1.06, 0.05), Mat.col([Color(0.95, 0.95, 0.92), Color(0.9, 0.88, 0.8)][k % 2], 0.9))
		"flowers":
			var z2 := -2.2
			while z2 - 0.9 > -depth + 1.0:
				_fit(n, "flower_stand", Vector3(-w / 2.0 + 0.3 + 1.15, 0, z2), PI / 2, Vector3(1.8, 1.6, 1.15), Vector3(0, 0.8, -0.55))
				z2 -= 2.0
			# bouquets in the window
			_fit(n, "flower_stand", Vector3(w / 2.0 - 1.3, 0, -0.35), PI, Vector3(1.8, 1.0, 1.15), Vector3(0, 0.5, -0.55))
		"jewel":
			var z3 := -2.0
			while z3 - 0.8 > -depth + 1.2:
				_fit(n, "jewel_case", Vector3(-w / 2.0 + 0.3 + 0.35, 0, z3), PI / 2, Vector3(1.6, 1.85, 0.62), Vector3(0, 0.92, 0))
				z3 -= 2.0
			# a small chandelier (the refs' classical gold shops)
			for k in 6:
				var a := TAU * k / 6.0
				Mat.sphere(n, 0.07, Vector3(-w / 4.0 + cos(a) * 0.35, 3.0, -depth / 2.0 + sin(a) * 0.35), Mat.col(Color(1, 0.95, 0.8), 0.1, 0, Color(1, 0.9, 0.6), 2.5), Vector3.ONE, 6)
		"goods":
			# a low display table of the trade's goods in the middle of the floor
			var dp := Vector3(-w / 2.0 + 2.0, 0, -depth / 2.0 + 0.2)
			Mat.box(n, Vector3(1.0, 0.7, 1.6), dp + Vector3(0, 0.35, 0), wood, true)
			var gpal := [accent, accent.lightened(0.4), Color(0.95, 0.95, 0.92), Color(0.9, 0.45, 0.1), Color(0.2, 0.55, 0.85)]
			for k in 6:
				var gp2 := dp + Vector3(-0.25 + (k % 2) * 0.5, 0.0, -0.55 + int(k / 2) * 0.55)
				if sid in ["varzeshi", "toy"] and k % 2 == 0:
					Mat.sphere(n, 0.11, gp2 + Vector3(0, 0.81, 0), Mat.col([Color.WHITE, Color(0.9, 0.2, 0.15), Color(0.95, 0.8, 0.1)][k % 3], 0.6), Vector3.ONE, 10)
				else:
					Mat.box(n, Vector3(0.32, 0.16, 0.22), gp2 + Vector3(0, 0.78, 0), Mat.col(gpal[k % gpal.size()], 0.6))

## v0.7: a Blender fitting (items/<id>.glb) with a box collider; front of the model faces +Z before rot.
func _fit(n: Node3D, id: String, pos: Vector3, rot: float, col: Vector3, col_off := Vector3.ZERO) -> Node3D:
	var g: Node3D = AssetHook.instance("item", id)
	if g == null:
		return null
	g.position = pos
	g.rotation.y = rot
	n.add_child(g)
	Mat.add_box_collider(n, col, pos + col_off.rotated(Vector3.UP, rot), rot)   # col/col_off in the model's frame
	return g

## Two lit wall shelves on the back wall, stocked for the shop's trade (fills the view from the door).
func _back_wall_display(n: Node3D, cat: String, accent: Color, w: float, depth: float) -> void:
	if cat in ["grocery", "pharmacy", "books", "flowers", "jewel"]:
		return      # these already have floor-standing fittings against the back wall
	if cat in ["food", "cafe", "bank", "tech"]:
		# posters / price boards instead of shelves
		for k in 2:
			var px: float = -w / 2.0 + 1.4 + k * 1.6
			Mat.box(n, Vector3(1.1, 0.8, 0.03), Vector3(px, 2.1, -depth + 0.29), Mat.col(Color(0.12, 0.1, 0.1), 0.5))
			Mat.box(n, Vector3(0.98, 0.68, 0.01), Vector3(px, 2.1, -depth + 0.31), Mat.col(accent.lightened(0.25 + k * 0.2), 0.6, 0, accent.lightened(0.3), 0.25))
		return
	var sx0: float = -w / 2.0 + 0.6
	if n.get_node_or_null("SangakOven") != null:
		sx0 = -w / 2.0 + 4.4       # keep the shelves clear of the oven
	var sx1: float = w / 2.0 - 0.6
	var board := Mat.col(Color(0.85, 0.78, 0.65) if cat != "pharmacy" else Color(0.96, 0.96, 0.97), 0.5)
	var items := []
	var cols := []
	for lv in 2:
		var y := 1.65 + lv * 0.55
		Mat.box(n, Vector3(sx1 - sx0, 0.04, 0.32), Vector3((sx0 + sx1) / 2.0, y, -depth + 0.42), board)
		Mat.box(n, Vector3(sx1 - sx0, 0.03, 0.02), Vector3((sx0 + sx1) / 2.0, y - 0.04, -depth + 0.27), Mat.col(Color(1, 0.95, 0.8), 0.3, 0, Color(1, 0.9, 0.7), 1.5))
		var x := sx0 + 0.15
		while x < sx1 - 0.15:
			var c: Color
			var sz := Vector3(0.12, 0.22, 0.16)
			match cat:
				"bakery":
					sz = Vector3(0.32, 0.03, 0.26)
					c = Color(0.78, 0.55, 0.3).lightened(rng.randf_range(-0.1, 0.1))
				"clothes":
					sz = Vector3(0.3, 0.18, 0.25)
					c = [Color("#bf1f1f"), Color("#f2f2f2"), Color("#1a1a1a"), Color("#33528c"), Color("#a08a60")][rng.randi() % 5]
				"barber":
					sz = Vector3(0.07, 0.2, 0.07)
					c = [Color(0.2, 0.5, 0.8), Color(0.9, 0.9, 0.95), Color(0.15, 0.15, 0.15), Color(0.85, 0.65, 0.2)][rng.randi() % 4]
				"pharmacy":
					sz = Vector3(0.12, 0.08, 0.16)
					c = [Color(0.95, 0.95, 0.97), Color(0.2, 0.6, 0.35), Color(0.3, 0.55, 0.85), Color(0.9, 0.3, 0.3)][rng.randi() % 4]
				_:
					c = [accent, accent.lightened(0.4), Color(0.95, 0.95, 0.9), Color(0.9, 0.45, 0.1), Color(0.2, 0.55, 0.85)][rng.randi() % 5]
			var t := Transform3D(Basis().scaled(sz / 0.2), Vector3(x, y + 0.02 + sz.y / 2.0, -depth + 0.42))
			items.append(n.global_transform * t)
			cols.append(c)
			x += sz.x + 0.05
	var bm := BoxMesh.new()
	bm.size = Vector3(0.2, 0.2, 0.2)
	Mat.multimesh(self, bm, items, cols, Mat.col(Color.WHITE, 0.6))

## A wall TV showing the menu: each dish with its price, the way Tehran fast-food shops do it.
func _menu_tv(n: Node3D, pos: Vector3, its: Array, title: String) -> void:
	var rows: int = min(its.size(), 5)
	var hgt := 0.45 + rows * 0.2
	Mat.box(n, Vector3(1.9, hgt + 0.1, 0.06), pos, Mat.col(Color(0.03, 0.03, 0.03), 0.3, 0.5))
	Mat.box(n, Vector3(1.8, hgt, 0.01), pos + Vector3(0, 0, 0.035), Mat.col(Color(0.05, 0.05, 0.08), 0.2, 0, Color(0.12, 0.1, 0.18), 1.0))
	var tl := Mat.label3d(n, title, pos + Vector3(0, hgt / 2.0 - 0.14, 0.045), 30, Color(1, 0.82, 0.3), 0, 0)
	tl.pixel_size = 0.006
	tl.name = "MenuTVTitle"
	Mat.box(n, Vector3(1.6, 0.012, 0.005), pos + Vector3(0, hgt / 2.0 - 0.27, 0.042), Mat.col(Color(1, 0.82, 0.3), 0.5, 0, Color(1, 0.8, 0.3), 1.0))
	var txt := ""
	for i in rows:
		txt += str(its[i].name) + "  ......  " + GameState.fa_num(int(its[i].price) / 1000) + " هزار\n"
	var ml := Mat.label3d(n, txt.strip_edges(), pos + Vector3(0, hgt / 2.0 - 0.32, 0.045), 24, Color(0.95, 0.95, 0.95), 0, 0)
	ml.pixel_size = 0.005
	ml.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	ml.line_spacing = 6.0

# ---------------------------------------------------------------- special buildings
func _specials() -> void:
	_shop("restaurant", -70, -1, 14, 14, 7.6)
	_shop("clothes", -50, -1, 14, 14, 10.0)
	_shop("school", 0, -1, 18, 14, 7.6)
	_shop("hostel", 50, -1, 14, 12, 10.0)
	_shop("supermarket", -8, 1, 18, 16, 5.2)
	_shop("phone", 10, 1, 10, 12, 10.0)
	_shop("hospital", 60, 1, 26, 16, 13.0)
	_shop("k12", 110, -1, 14, 12, 4.4)
	_school_campus()
	_bus_station()
	_mosque()
	_bazaar()
	_gas_station()
	_metro()

func _shop_root(cx: float, side: int) -> Node3D:
	var n := Node3D.new()
	if side < 0:
		n.position = Vector3(cx, SLAB, -11.0)
		n.rotation.y = 0.0
	else:
		n.position = Vector3(cx, SLAB, 11.0)
		n.rotation.y = PI
	add_child(n)
	return n

func _shop(kind: String, cx: float, side: int, W: float, D: float, H: float) -> void:
	var n := _shop_root(cx, side)
	n.name = "Shop_" + kind
	var wall_ext: Material
	var wall_in: Material
	var floor_m: Material
	var sign_bg := Color(0.1, 0.1, 0.1)
	var sign_fg := Color.WHITE
	var title := ""
	var light_col := Color(1, 0.95, 0.85)
	match kind:
		"supermarket":
			wall_ext = Mat.tex("painted_plaster_wall", Color(0.95, 0.97, 0.95), 3.0)
			wall_in = Mat.col(Color(0.93, 0.95, 0.93), 0.9)
			floor_m = Mat.tex("marble_01", Color(0.95, 0.95, 0.95), 2.0, 0.3)
			sign_bg = Color(0.05, 0.5, 0.25)
			title = "هایپرمارکت ستاره"
			light_col = Color(0.95, 1.0, 1.0)
		"clothes":
			wall_ext = Mat.tex("rectangular_facade_tiles", Color(0.45, 0.45, 0.5), 2.5)
			wall_in = Mat.col(Color(0.92, 0.88, 0.86), 0.9)
			floor_m = Mat.tex("wood_floor", Color(0.9, 0.85, 0.8), 2.0, 0.5)
			sign_bg = Color(0.06, 0.05, 0.06)
			sign_fg = Color(0.95, 0.78, 0.35)
			title = "پوشاک آریا"
			light_col = Color(1, 0.9, 0.8)
		"restaurant":
			wall_ext = Mat.tex("brick_4", Color(1.0, 0.85, 0.75), 2.5)
			wall_in = Mat.tex("brick_4", Color(0.95, 0.8, 0.7), 2.0)
			floor_m = Mat.tex("blue_floor_tiles_01", Color(0.9, 0.8, 0.7), 1.5, 0.4)
			sign_bg = Color(0.6, 0.06, 0.06)
			sign_fg = Color(1.0, 0.85, 0.2)
			title = "کبابی حاج‌علی"
			light_col = Color(1, 0.8, 0.55)
		"phone":
			wall_ext = Mat.tex("concrete_tile_facade", Color(0.75, 0.82, 0.95), 2.5)
			wall_in = Mat.col(Color(0.55, 0.6, 0.7), 0.6)
			floor_m = Mat.tex("marble_01", Color(0.35, 0.37, 0.42), 2.0, 0.2)
			sign_bg = Color(0.02, 0.08, 0.25)
			sign_fg = Color(0.35, 0.85, 1.0)
			title = "موبایل پارسیان"
			light_col = Color(0.85, 0.9, 1.0)
		"school":
			wall_ext = Mat.tex("painted_plaster_wall", Color(1.25, 1.1, 0.65), 3.0)
			wall_in = Mat.col(Color(0.95, 0.93, 0.85), 0.9)
			floor_m = Mat.tex("concrete_floor_02", Color(0.8, 0.8, 0.78), 2.0, 0.6)
			sign_bg = Color(0.98, 0.8, 0.05)
			sign_fg = Color(0.05, 0.05, 0.05)
			title = "آموزشگاه رانندگی ایمان"
		"k12":
			wall_ext = Mat.tex("brick_4", Color(1.15, 0.95, 0.68), 2.5)
			wall_in = Mat.col(Color(0.93, 0.9, 0.8), 0.9)
			floor_m = Mat.tex("concrete_floor_02", Color(0.75, 0.74, 0.72), 2.0, 0.6)
			sign_bg = Color(0.05, 0.3, 0.55)
			sign_fg = Color(1, 1, 1)
			title = "مدرسه"
			light_col = Color(0.97, 0.99, 1.0)
		"hospital":
			wall_ext = Mat.tex("marble_01", Color(0.97, 0.97, 0.98), 3.0, 0.4)
			wall_in = Mat.col(Color(0.88, 0.95, 0.92), 0.8)
			floor_m = Mat.tex("marble_01", Color(0.9, 0.93, 0.95), 2.0, 0.3)
			sign_bg = Color(0.05, 0.3, 0.6)
			title = "بیمارستان شهدا"
			light_col = Color(0.95, 1.0, 1.0)
		"hostel":
			wall_ext = Mat.tex("grey_plaster", Color(0.9, 0.8, 0.65), 3.0)
			wall_in = Mat.col(Color(0.85, 0.8, 0.7), 0.9)
			floor_m = Mat.tex("wood_floor", Color(0.75, 0.6, 0.5), 2.0, 0.6)
			sign_bg = Color(0.35, 0.2, 0.1)
			sign_fg = Color(1.0, 0.95, 0.85)
			title = "مسافرخانه آسایش"
			light_col = Color(1, 0.85, 0.65)
	var gh := 4.4    # ground floor height
	var t := 0.3
	# v0.5: interiors modelled in Blender from real reference photos (asset_tools/buildings/build_interiors.py)
	var interior := AssetHook.instance("building", "interior_" + {"restaurant": "kababi"}.get(kind, kind))
	# floor + ceiling
	Mat.box(n, Vector3(W, 0.06, D), Vector3(0, 0.03, -D / 2.0), floor_m)
	if interior == null:
		Mat.box(n, Vector3(W, 0.1, D), Vector3(0, gh - 0.05, -D / 2.0), Mat.col(Color(0.95, 0.95, 0.93), 0.9))
	# side + back walls (exterior skin + interior skin)
	for sx in [-1.0, 1.0]:
		Mat.box(n, Vector3(t, gh, D), Vector3(sx * (W / 2.0 - t / 2.0), gh / 2.0, -D / 2.0), wall_ext, true)
		if interior == null:
			Mat.box(n, Vector3(0.02, gh, D - 0.6), Vector3(sx * (W / 2.0 - t - 0.01), gh / 2.0, -D / 2.0), wall_in)
	Mat.box(n, Vector3(W, gh, t), Vector3(0, gh / 2.0, -D + t / 2.0), wall_ext, true)
	if interior == null:
		Mat.box(n, Vector3(W - 0.6, gh, 0.02), Vector3(0, gh / 2.0, -D + t + 0.01), wall_in)
	else:
		interior.name = "Interior"
		n.add_child(interior)
	# front wall with door gap (2.4 m) and shop windows
	var door_w := 2.4
	var door_h := 3.0
	var seg := (W - door_w) / 2.0
	for sx in [-1.0, 1.0]:
		var cxs: float = sx * (door_w / 2.0 + seg / 2.0)
		Mat.box(n, Vector3(seg, 0.7, t), Vector3(cxs, 0.35, -t / 2.0), wall_ext, true)
		Mat.box(n, Vector3(seg, gh - 3.3, t), Vector3(cxs, 3.3 + (gh - 3.3) / 2.0, -t / 2.0), wall_ext, true)
		Mat.box(n, Vector3(0.5, 2.6, t), Vector3(sx * (W / 2.0 - 0.25), 2.0, -t / 2.0), wall_ext, true)
		Mat.box(n, Vector3(0.35, 2.6, t), Vector3(sx * (door_w / 2.0 + 0.175), 2.0, -t / 2.0), wall_ext, true)
		# glass
		var gw := seg - 0.85
		Mat.box(n, Vector3(gw, 2.6, 0.05), Vector3(sx * (door_w / 2.0 + 0.35 + gw / 2.0), 2.0, -t / 2.0), Mat.glass(), true)
	Mat.box(n, Vector3(door_w, gh - door_h, t), Vector3(0, door_h + (gh - door_h) / 2.0, -t / 2.0), wall_ext, true)
	# v0.4: Blender storefront dressing (pilasters, glazing frames, shutter box, awning, lamps,
	# upper-floor windows + balconies). See asset_tools/buildings/build_buildings.py.
	var front: Node3D = null if kind == "k12" else AssetHook.instance("building", "shopfront_" + kind)
	if front:
		front.name = "Shopfront"
		n.add_child(front)
	# upper floors (solid volume) with windows
	if H > gh + 0.5:
		Mat.box(n, Vector3(W, H - gh, D), Vector3(0, gh + (H - gh) / 2.0, -D / 2.0), wall_ext, true)
		Mat.box(n, Vector3(W + 0.3, 0.35, D + 0.3), Vector3(0, H + 0.17, -D / 2.0), Mat.col(Color(0.3, 0.3, 0.3), 0.8))
		var gl := n.global_transform
		var floors := int((H - gh) / 3.0)
		var cols := int(floor((W - 1.0) / 3.0))
		for f in (0 if front else floors):
			for cc in cols:
				var x := -((cols - 1) * 3.0) / 2.0 + cc * 3.0
				var y := gh + 0.3 + f * 3.0 + 1.4
				win_t.append(gl * Transform3D(Basis(), Vector3(x, y, 0.02)))
				sill_t.append(gl * Transform3D(Basis(), Vector3(x, y - 0.9, 0.08)))
				if rng.randf() < 0.4:
					win_lit_t.append(gl * Transform3D(Basis(), Vector3(x, y, 0.075)))
	else:
		# flat roof slab
		Mat.box(n, Vector3(W + 0.2, 0.3, D + 0.2), Vector3(0, gh + 0.15, -D / 2.0), Mat.col(Color(0.5, 0.5, 0.5), 0.9), true)
	# sign board
	var sign := Mat.box(n, Vector3(W - 1.2, 0.95, 0.3), Vector3(0, 3.82, 0.18), Mat.col(sign_bg, 0.4, 0.1, sign_bg, 0.25))
	var lab := Mat.label3d(n, title, Vector3(0, 3.82, 0.34), 96 if W > 12 else 72, sign_fg)
	lab.outline_size = 4
	if kind == "k12":
		school_sign = lab
	# lighting
	var ol := OmniLight3D.new()
	ol.position = Vector3(0, gh - 0.6, -D / 2.0)
	ol.omni_range = max(W, D) * 0.95
	ol.light_energy = 1.6
	ol.light_color = light_col
	ol.omni_attenuation = 0.7
	n.add_child(ol)
	# ceiling light panels
	for i in (0 if n.get_node_or_null("Interior") else 3):
		Mat.box(n, Vector3(W * 0.5, 0.04, 0.6), Vector3(0, gh - 0.12, -D * (0.2 + i * 0.3)), Mat.col(Color(1, 1, 1), 0.5, 0, light_col, 2.0))
	# interior detection zone
	var zone := Area3D.new()
	zone.collision_layer = 0
	zone.collision_mask = 2
	var zcs := CollisionShape3D.new()
	var zb := BoxShape3D.new()
	zb.size = Vector3(W - 0.8, 3.0, D - 0.8)
	zcs.shape = zb
	zone.add_child(zcs)
	zone.position = Vector3(0, 1.5, -D / 2.0)
	zone.set_meta("building", kind)
	zone.set_meta("title", title)
	n.add_child(zone)
	interactables.append(zone)
	# entrance doormat + door frame accent
	Mat.box(n, Vector3(2.0, 0.02, 1.2), Vector3(0, 0.07, 0.6), Mat.col(Color(0.2, 0.15, 0.12), 1.0))
	# interiors
	match kind:
		"supermarket": _int_supermarket(n, W, D)
		"clothes": _int_clothes(n, W, D)
		"restaurant": _int_restaurant(n, W, D)
		"phone": _int_phone(n, W, D)
		"school": _int_school(n, W, D)
		"hospital": _int_hospital(n, W, D)
		"hostel": _int_hostel(n, W, D)
		"k12": _int_k12(n, W, D)

func _counter(n: Node3D, pos: Vector3, length: float, mat: Material, kind: String, keeper_look: Dictionary, prompt: String) -> void:
	Mat.box(n, Vector3(length, 1.05, 0.7), pos + Vector3(0, 0.525, 0), mat, true)
	Mat.box(n, Vector3(length + 0.1, 0.05, 0.8), pos + Vector3(0, 1.07, 0), Mat.col(Color(0.2, 0.2, 0.22), 0.3, 0.2))
	# cash register
	Mat.box(n, Vector3(0.4, 0.25, 0.35), pos + Vector3(length * 0.3, 1.22, 0), Mat.col(Color(0.15, 0.15, 0.15), 0.4))
	Mat.box(n, Vector3(0.3, 0.2, 0.03), pos + Vector3(length * 0.3, 1.42, -0.08), Mat.col(Color(0.1, 0.3, 0.2), 0.3, 0, Color(0.2, 0.9, 0.5), 1.0))
	# shopkeeper behind the counter, facing the door (+z local)
	var k := Humanoid.new()
	k.position = pos + Vector3(0, 0, -0.9)
	n.add_child(k)
	var roles := {"supermarket": "shopkeeper", "clothes": "shopkeeper", "restaurant": "cook", "phone": "clerk",
		"school": "instructor", "hospital": "nurse", "hostel": "shopkeeper", "k12_bufe": "shopkeeper"}
	var krng := RandomNumberGenerator.new()
	krng.seed = hash(kind) + 11
	var role: String = roles.get(kind, "shopkeeper")
	if kind.begins_with("s:"):
		role = str(ShopCatalog.ROLE.get(ShopCatalog.cat(kind.substr(2)), "shopkeeper"))
	k.apply_appearance(Wardrobe.role_look(role, krng))
	k.talking = true
	shopkeepers.append(k)
	# interaction zone in front of the counter
	var a := Area3D.new()
	a.collision_layer = 0
	a.collision_mask = 2
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(length + 1.0, 2.0, 2.2)
	cs.shape = bs
	a.add_child(cs)
	a.position = pos + Vector3(0, 1.0, 1.4)
	a.set_meta("shop", kind)
	a.set_meta("prompt", prompt)
	n.add_child(a)
	interactables.append(a)

func _look(skin: int, hair: int, shirt: Color, pants: Color, style := 0) -> Dictionary:
	return {"skin": skin, "hair_color": hair, "hair_style": style, "shirt": shirt.to_html(), "pants": pants.to_html()}

## Shelf with N levels; goods appended to the provided batch arrays (local→global).
func _shelf(n: Node3D, pos: Vector3, length: float, levels: int, rot: float, boxes: Array, box_c: Array, bottles: Array, bot_c: Array, palette: Array, depth := 0.5) -> void:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation.y = rot
	n.add_child(holder)
	var frame := Mat.col(Color(0.9, 0.9, 0.92), 0.45, 0.15)
	var hgt := 0.35 + levels * 0.42
	Mat.box(holder, Vector3(length, hgt, 0.04), Vector3(0, hgt / 2.0, -depth / 2.0), Mat.col(Color(0.82, 0.84, 0.86), 0.6, 0.0))
	for sx in [-1.0, 1.0]:
		Mat.box(holder, Vector3(0.04, hgt, depth), Vector3(sx * length / 2.0, hgt / 2.0, 0), frame)
	var sb := Mat.add_box_collider(holder, Vector3(length, hgt, depth), Vector3(0, hgt / 2.0, 0))
	sb.name = "ShelfCol"
	var gl := holder.global_transform
	for lv in levels:
		var y := 0.15 + lv * 0.42
		Mat.box(holder, Vector3(length, 0.03, depth), Vector3(0, y, 0), frame)
		var x := -length / 2.0 + 0.12
		var kind := rng.randi() % 2
		var pc: Color = palette[rng.randi() % palette.size()]
		while x < length / 2.0 - 0.12:
			for row in 2:
				var zz := 0.1 - row * 0.22
				if kind == 0:
					boxes.append(gl * Transform3D(Basis().scaled(Vector3(1, rng.randf_range(0.85, 1.15), 1)), Vector3(x, y + 0.16, zz)))
					box_c.append(pc.lightened(rng.randf_range(-0.1, 0.15)))
				else:
					bottles.append(gl * Transform3D(Basis(), Vector3(x, y + 0.14, zz)))
					bot_c.append(pc.lightened(rng.randf_range(-0.1, 0.2)))
			x += 0.17
			if rng.randf() < 0.12:
				pc = palette[rng.randi() % palette.size()]
				kind = rng.randi() % 2

func _goods_batch(n: Node3D, boxes: Array, box_c: Array, bottles: Array, bot_c: Array) -> void:
	var gm := Mat.col(Color.WHITE, 0.5)
	if boxes.size() > 0:
		var mb := BoxMesh.new()
		mb.size = Vector3(0.14, 0.3, 0.18)
		Mat.multimesh(self, mb, boxes, box_c, gm)
	if bottles.size() > 0:
		var cm := CylinderMesh.new()
		cm.top_radius = 0.035
		cm.bottom_radius = 0.06
		cm.height = 0.26
		cm.radial_segments = 8
		cm.rings = 1
		Mat.multimesh(self, cm, bottles, bot_c, gm)

func _int_supermarket(n: Node3D, W: float, D: float) -> void:
	if n.get_node_or_null("Interior") == null:
		_int_supermarket_old(n, W, D)
		return
	# v0.5: neighbourhood supermarket modelled in Blender from reference photos (green-edged
	# gondolas packed with goods, glass-door drink fridges, open dairy chiller, blue ice-cream
	# chest freezers, water pallet). Here: colliders, the till, signs, lights.
	for z in [-5.6, -8.6, -11.6]:
		Mat.add_box_collider(n, Vector3(9.6, 2.0, 1.0), Vector3(-0.5, 1.0, z))
	Mat.add_box_collider(n, Vector3(W - 3.6, 2.2, 0.6), Vector3(-1.15, 1.1, -D + 0.6))   # back gondola
	Mat.add_box_collider(n, Vector3(0.6, 2.2, D - 5.3), Vector3(-W / 2.0 + 0.6, 1.1, -(4.4 + D - 0.9) / 2.0))
	for fz in [-3.5, -5.7, -7.9, -10.1]:
		Mat.add_box_collider(n, Vector3(0.9, 2.2, 2.0), Vector3(W / 2.0 - 0.75, 1.1, fz))
	Mat.add_box_collider(n, Vector3(0.9, 2.1, D - 11.7), Vector3(W / 2.0 - 0.8, 1.05, -(11.3 + D - 0.7) / 2.0))
	for fx in [2.4, 4.6]:
		Mat.add_box_collider(n, Vector3(1.9, 0.9, 0.8), Vector3(fx, 0.45, -3.0))
	Mat.add_box_collider(n, Vector3(1.2, 1.2, 1.0), Vector3(-7.4, 0.6, -14.4))
	_counter(n, Vector3(-W / 2.0 + 2.2, 0, -2.6), 2.6, Mat.col(Color(0.1, 0.45, 0.25), 0.5), "supermarket",
		_look(1, 0, Color(0.1, 0.5, 0.25), Color(0.1, 0.1, 0.12)), "خرید از سوپرمارکت")
	Mat.label3d(n, "صندوق", Vector3(-W / 2.0 + 2.2, 3.2, -2.6), 56, Color(0.1, 0.4, 0.2), 0, 2)
	Mat.label3d(n, "نوشیدنی", Vector3(W / 2.0 - 0.33, 3.85, -6.8), 48, Color.WHITE, -PI / 2, 2)
	Mat.label3d(n, "لبنیات", Vector3(W / 2.0 - 0.33, 3.85, -13.3), 48, Color.WHITE, -PI / 2, 2)
	Mat.label3d(n, "شوینده و بهداشتی", Vector3(-2.0, 3.85, -D + 0.34), 48, Color.WHITE, 0, 2)
	Mat.label3d(n, "خوراکی و کنسرو", Vector3(-W / 2.0 + 0.33, 3.85, -9.5), 48, Color.WHITE, PI / 2, 2)
	for lp in [Vector3(-4, 3.6, -4), Vector3(3, 3.6, -4), Vector3(-4, 3.6, -11), Vector3(3, 3.6, -11)]:
		var ol := OmniLight3D.new()
		ol.position = lp
		ol.light_color = Color(0.95, 0.97, 1.0)
		ol.light_energy = 0.9
		ol.omni_range = 8.0
		n.add_child(ol)

func _int_supermarket_old(n: Node3D, W: float, D: float) -> void:
	var boxes := []
	var bc := []
	var bots := []
	var botc := []
	var pal := [Color(0.85, 0.15, 0.1), Color(0.95, 0.75, 0.1), Color(0.1, 0.45, 0.85), Color(0.2, 0.7, 0.3), Color(0.95, 0.95, 0.9), Color(0.6, 0.3, 0.1), Color(0.9, 0.45, 0.1)]
	# aisles (double sided, facing the entrance so stock is visible from the door)
	for i in 3:
		var z := -5.6 - i * 3.0
		_shelf(n, Vector3(-0.5, 0, z), 9.0, 4, 0.0, boxes, bc, bots, botc, pal)
		_shelf(n, Vector3(-0.5, 0, z - 0.55), 9.0, 4, PI, boxes, bc, bots, botc, pal)
	# wall shelf at back
	_shelf(n, Vector3(-1.5, 0, -D + 0.6), W - 6.0, 5, 0, boxes, bc, bots, botc, pal)
	# fridges along right wall — v0.4: real open display coolers (carcass + glass shelves + glass
	# door), bottles stand ON the shelves inside the cabinet instead of inside a solid box.
	var white := Mat.col(Color(0.9, 0.92, 0.95), 0.3, 0.5)
	var inner_m := Mat.col(Color(0.95, 0.97, 1.0), 0.5, 0.0, Color(0.75, 0.9, 1.0), 0.35)
	var shelf_m := Mat.col(Color(0.85, 0.9, 0.95), 0.25, 0.6)
	var drink_cols := [Color(0.9, 0.1, 0.1), Color(0.95, 0.95, 0.95), Color(0.1, 0.6, 0.2), Color(0.95, 0.6, 0.1)]
	for i in 4:
		var fz := -3.5 - i * 2.2
		var fx := W / 2.0 - 0.75
		Mat.box(n, Vector3(0.04, 2.2, 2.0), Vector3(fx + 0.43, 1.1, fz), white)                 # back
		for sz in [-1.0, 1.0]:
			Mat.box(n, Vector3(0.9, 2.2, 0.05), Vector3(fx, 1.1, fz + sz * 0.975), white)       # sides
		Mat.box(n, Vector3(0.9, 0.3, 2.0), Vector3(fx, 0.15, fz), white)                       # plinth
		Mat.box(n, Vector3(0.9, 0.25, 2.0), Vector3(fx, 2.075, fz), white)                     # canopy
		Mat.box(n, Vector3(0.04, 0.2, 1.9), Vector3(fx - 0.47, 2.06, fz), Mat.col(Color(0.05, 0.4, 0.7), 0.4, 0, Color(0.1, 0.5, 0.9), 0.6))
		Mat.box(n, Vector3(0.02, 1.65, 1.9), Vector3(fx + 0.4, 1.12, fz), inner_m)               # lit back panel
		Mat.add_box_collider(n, Vector3(0.9, 2.2, 2.0), Vector3(fx, 1.1, fz))
		for lv in 4:
			var sy := 0.3 + lv * 0.42
			Mat.box(n, Vector3(0.8, 0.02, 1.9), Vector3(fx + 0.02, sy, fz), shelf_m)
			# two rows of bottles, 7 across: radius 0.06 on 0.25 m centres -> no contact
			for row in 2:
				for k in 7:
					bots.append(n.global_transform * Transform3D(Basis(), Vector3(fx - 0.18 + row * 0.26, sy + 0.01 + 0.13, fz - 0.75 + k * 0.25)))
					botc.append(drink_cols[(lv + k) % 4])
		# glass door (slightly transparent so the stock is visible)
		Mat.box(n, Vector3(0.03, 1.75, 1.9), Vector3(fx - 0.455, 1.17, fz), Mat.glass(Color(0.85, 0.95, 1.0, 0.18)))
		Mat.box(n, Vector3(0.04, 0.5, 0.04), Vector3(fx - 0.49, 1.2, fz + 0.85), Mat.col(Color(0.7, 0.72, 0.75), 0.2, 0.9))
	_goods_batch(n, boxes, bc, bots, botc)
	_counter(n, Vector3(-W / 2.0 + 2.2, 0, -2.6), 2.6, Mat.col(Color(0.1, 0.45, 0.25), 0.5), "supermarket",
		_look(1, 0, Color(0.1, 0.5, 0.25), Color(0.1, 0.1, 0.12)), "خرید از سوپرمارکت")
	Mat.label3d(n, "صندوق", Vector3(-W / 2.0 + 2.2, 3.4, -2.6), 64, Color(0.1, 0.4, 0.2), 0, 2)
	# product sign hanging
	Mat.label3d(n, "لبنیات و نوشیدنی", Vector3(W / 2.0 - 1.2, 3.3, -7.0), 48, Color(0.05, 0.35, 0.6), -PI / 2, 2)
	# carts + water pallets outside
	for i in 3:
		Mat.box(n, Vector3(0.6, 0.5, 0.9), Vector3(-W / 2.0 + 1.2 + i * 0.7, 0.75, 1.6), Mat.col(Color(0.7, 0.7, 0.75), 0.3, 0.8))
	Mat.box(n, Vector3(1.2, 1.0, 1.0), Vector3(W / 2.0 - 1.5, 0.5, 1.4), Mat.col(Color(0.5, 0.75, 0.95, 0.8), 0.2), true)

func _int_clothes(n: Node3D, W: float, D: float) -> void:
	var shirts := []
	var sc := []
	var pal := [Color(0.85, 0.1, 0.15), Color(0.1, 0.25, 0.6), Color(0.95, 0.95, 0.95), Color(0.1, 0.1, 0.1), Color(0.2, 0.55, 0.3), Color(0.9, 0.7, 0.2), Color(0.55, 0.35, 0.65), Color(0.6, 0.45, 0.3)]
	var rail_m := Mat.col(Color(0.8, 0.75, 0.6), 0.3, 0.9)
	# v0.5: with the Blender boutique (reference photos) the racks, garments, shelves, table and
	# curtains are in the GLB; gameplay (rack Props, tags, fitting point, till) stays here.
	var glb := n.get_node_or_null("Interior") != null
	for r in 3:
		var z := -3.5 - r * 3.0
		for sx in [-1.0, 1.0]:
			var cx: float = sx * (W / 4.0)
			if not glb:
				Mat.box(n, Vector3(3.0, 0.04, 0.04), Vector3(cx, 1.65, z), rail_m)
				Mat.box(n, Vector3(0.04, 1.65, 0.04), Vector3(cx - 1.5, 0.82, z), rail_m)
				Mat.box(n, Vector3(0.04, 1.65, 0.04), Vector3(cx + 1.5, 0.82, z), rail_m)
			Mat.add_box_collider(n, Vector3(3.0, 1.6, 0.6), Vector3(cx, 0.8, z))
			# v0.5: every rail holds one kind of garment; pick from it and try it on at the mirror
			var slots := [["top", "بالاتنه"], ["jacket", "کت و مانتو"], ["bottom", "شلوار و دامن"], ["shoes", "کفش"], ["hat", "کلاه"], ["headwear", "روسری و شال"]]
			var si: int = (r * 2 + int(sx > 0)) % slots.size()
			var rk := Prop.create("clothes_rack", n, Vector3(cx, 0, z + 0.75), 0.0)
			rk.state["slot"] = slots[si][0]
			rk.state["label"] = slots[si][1]
			props.append(rk)
			var tag := Mat.box(n, Vector3(1.1, 0.3, 0.03), Vector3(cx, 2.05, z), Mat.col(Color(0.1, 0.08, 0.08), 0.5))
			tag.name = "RackTag"
			Mat.label3d(n, slots[si][1], Vector3(cx, 2.05, z + 0.025), 26, Color(0.95, 0.8, 0.4), 0, 2)
			Mat.label3d(n, slots[si][1], Vector3(cx, 2.05, z - 0.025), 26, Color(0.95, 0.8, 0.4), PI, 2)
			for k in (0 if glb else 14):
				shirts.append(n.global_transform * Transform3D(Basis(Vector3.UP, PI / 2), Vector3(cx - 1.35 + k * 0.205, 1.25, z)))
				sc.append(pal[(k / 3 + r * 2 + int(sx + 1)) % pal.size()])
	if glb:
		Mat.add_box_collider(n, Vector3(2.4, 0.84, 1.2), Vector3(0, 0.42, -D + 2.0))
		Mat.add_box_collider(n, Vector3(0.75, 2.6, D - 5.0), Vector3(-W / 2.0 + 0.7, 1.3, -(1.6 + D - 3.9) / 2.0))
		Mat.add_box_collider(n, Vector3(0.75, 2.6, D - 5.8), Vector3(W / 2.0 - 0.7, 1.3, -(1.6 + D - 4.7) / 2.0))
		Mat.add_box_collider(n, Vector3(6.8, 2.5, 0.45), Vector3(-1.2, 1.25, -D + 0.53))
		for lp in [Vector3(-3.5, 3.4, -4), Vector3(3.5, 3.4, -4), Vector3(0, 3.4, -10)]:
			var ol := OmniLight3D.new()
			ol.position = lp
			ol.light_color = Color(1.0, 0.95, 0.86)
			ol.light_energy = 1.0
			ol.omni_range = 7.0
			n.add_child(ol)
	var sm := BoxMesh.new()
	sm.size = Vector3(0.55, 0.75, 0.05)
	Mat.multimesh(self, sm, shirts, sc, Mat.col(Color.WHITE, 0.95))
	# folded stacks on a table
	var folded := []
	var fc := []
	if not glb:
		Mat.box(n, Vector3(2.4, 0.8, 1.2), Vector3(0, 0.4, -D + 2.0), Mat.tex("wood_floor", Color(0.6, 0.45, 0.3), 1.0), true)
	for i in (0 if glb else 4):
		for j in 2:
			for s in 5:
				folded.append(n.global_transform * Transform3D(Basis(), Vector3(-0.85 + i * 0.57, 0.85 + s * 0.07, -D + 1.7 + j * 0.6)))
				fc.append(pal[(i + j * 3) % pal.size()].lightened(s * 0.03))
	var fm := BoxMesh.new()
	fm.size = Vector3(0.45, 0.065, 0.4)
	Mat.multimesh(self, fm, folded, fc, Mat.col(Color.WHITE, 0.95))
	# mannequins in the shop windows
	for sx in [-1.0, 1.0]:
		var mq := Humanoid.new()
		mq.position = Vector3(sx * (W / 2.0 - 2.5), 0.25, -0.9)
		n.add_child(mq)
		var mrng := RandomNumberGenerator.new()
		mrng.seed = 501 + int(sx)
		var ml: Dictionary = Humanoid.random_look(mrng, 1.0 if sx < 0 else 0.0)
		ml["skin"] = 0
		ml["hair"] = "bald"
		ml["beard"] = ""
		ml["acc"] = []
		if sx < 0:
			ml["headwear"] = "rousari"
			ml["jacket"] = "manteau"
		else:
			ml["jacket"] = "blazer"
			ml["top"] = "formal"
		mq.apply_appearance(ml)
		mq.skin_mat.albedo_color = Color(0.9, 0.9, 0.92)
		mq.skin_mat.vertex_color_use_as_albedo = false
		mq.set_process(false)
		Mat.cyl(n, 0.4, 0.4, 0.2, Vector3(sx * (W / 2.0 - 2.5), 0.15, -0.9), Mat.col(Color(0.2, 0.2, 0.2), 0.3))
	# fitting room: mirror inside a curtained booth
	Mat.box(n, Vector3(0.04, 2.2, 1.2), Vector3(W / 2.0 - 0.35, 1.4, -D + 2.0), Mat.col(Color(0.85, 0.9, 0.95), 0.02, 1.0))
	if not glb:
		Mat.box(n, Vector3(1.6, 2.4, 0.05), Vector3(W / 2.0 - 1.15, 1.2, -D + 2.85), Mat.col(Color(0.5, 0.1, 0.15), 0.95))
		Mat.box(n, Vector3(1.6, 2.4, 0.05), Vector3(W / 2.0 - 1.15, 1.2, -D + 1.15), Mat.col(Color(0.5, 0.1, 0.15), 0.95))
	Mat.label3d(n, "اتاق پرو", Vector3(W / 2.0 - 1.15, 2.55, -D + 2.9), 28, Color(1, 0.9, 0.7), 0, 2)
	points["fitting"] = n.to_global(Vector3(W / 2.0 - 1.3, 0.05, -D + 2.0))
	points["fitting_yaw"] = n.global_rotation.y - PI / 2
	_counter(n, Vector3(-W / 2.0 + 2.0, 0, -D + 2.0), 2.4, Mat.col(Color(0.12, 0.1, 0.1), 0.4), "clothes",
		_look(2, 1, Color(0.1, 0.1, 0.1), Color(0.3, 0.3, 0.32), 1), "خرید لباس")

## Table centres (x, z) shared with build_interiors.py TABLES.
const KABABI_TABLES := [Vector2(-4.6, -3.4), Vector2(-1.4, -3.4), Vector2(-4.6, -6.8), Vector2(-1.4, -6.8), Vector2(-4.6, -10.2), Vector2(-1.4, -10.2)]

func _int_restaurant(n: Node3D, W: float, D: float) -> void:
	if n.get_node_or_null("Interior") == null:
		_int_restaurant_old(n, W, D)
		return
	# v0.5: traditional chelo-kababi hall from reference photos (Blender): arches + brick pilasters,
	# chandeliers, clothed tables, skewer display, charcoal grill, drinks fridge. Here: colliders,
	# the sit-down chairs, the counter with the cook and the menu TV.
	for tp in KABABI_TABLES:
		var p := Vector3(tp.x, 0, tp.y)
		Mat.add_box_collider(n, Vector3(1.24, 0.8, 0.84), p + Vector3(0, 0.4, 0))
		props.append(Prop.create("chair", n, p + Vector3(0, 0, 0.8), PI))
		props.append(Prop.create("chair", n, p + Vector3(0, 0, -0.8), 0.0))
	Mat.add_box_collider(n, Vector3(0.86, 1.5, 2.6), Vector3(3.2, 0.75, -7.0))      # skewer display
	Mat.add_box_collider(n, Vector3(1.6, 0.95, 0.6), Vector3(5.6, 0.47, -13.05))     # grill
	Mat.add_box_collider(n, Vector3(0.9, 2.0, 0.7), Vector3(-6.0, 1.0, -13.2))       # drinks fridge
	var cpos := Vector3(3.4, 0, -11.4)
	_counter(n, cpos, 3.0, Mat.tex("marble_01", Color(0.92, 0.9, 0.86), 1.0, 0.2), "restaurant",
		_look(1, 3, Color(0.95, 0.95, 0.95), Color(0.2, 0.2, 0.2), 0), "سفارش غذا")
	_menu_tv(n, Vector3(1.2, 2.75, -D + 0.36), SHOP_MENU_RESTAURANT, "کبابی حاج‌علی")
	var gl := OmniLight3D.new()
	gl.position = Vector3(5.6, 1.4, -12.6)
	gl.light_color = Color(1.0, 0.5, 0.2)
	gl.light_energy = 0.8
	gl.omni_range = 3.0
	n.add_child(gl)

const SHOP_MENU_RESTAURANT := [{"name": "چلوکباب کوبیده", "price": 35000}, {"name": "جوجه‌کباب", "price": 32000},
	{"name": "قورمه‌سبزی", "price": 28000}, {"name": "ساندویچ فلافل", "price": 12000}, {"name": "دوغ", "price": 5000}]

func _int_restaurant_old(n: Node3D, W: float, D: float) -> void:
	var wood := Mat.tex("wood_floor", Color(0.55, 0.35, 0.2), 1.0, 0.6)
	var cloth := Mat.col(Color(0.85, 0.2, 0.15), 0.9)
	for i in 2:
		for j in 2:
			var p := Vector3(-W / 2.0 + 3.0 + i * 3.4, 0, -3.0 - j * 3.2)
			Mat.box(n, Vector3(1.4, 0.05, 0.9), p + Vector3(0, 0.76, 0), cloth)
			Mat.box(n, Vector3(0.1, 0.74, 0.1), p + Vector3(0, 0.37, 0), wood)
			Mat.add_box_collider(n, Vector3(1.4, 0.8, 0.9), p + Vector3(0, 0.4, 0))
			# v0.5: real chairs: sit down with a tray to eat here
			props.append(Prop.create("chair", n, p + Vector3(0, 0, 0.8), PI))
			props.append(Prop.create("chair", n, p + Vector3(0, 0, -0.8), 0.0))
			# plates with rice + kebab
			Mat.cyl(n, 0.14, 0.12, 0.02, p + Vector3(0.3, 0.8, 0), Mat.col(Color(0.95, 0.95, 0.95), 0.3))
			Mat.sphere(n, 0.09, p + Vector3(0.3, 0.82, 0), Mat.col(Color(0.98, 0.95, 0.85), 0.8), Vector3(1, 0.45, 1), 10)
			Mat.box(n, Vector3(0.2, 0.025, 0.03), p + Vector3(0.3, 0.85, 0.07), Mat.col(Color(0.45, 0.22, 0.1), 0.8))
	# display counter with skewers + grill
	var cpos := Vector3(W / 2.0 - 3.0, 0, -D + 2.2)
	_counter(n, cpos, 3.6, Mat.tex("marble_01", Color(0.9, 0.9, 0.9), 1.0, 0.2), "restaurant",
		_look(1, 3, Color(0.95, 0.95, 0.95), Color(0.2, 0.2, 0.2), 0), "سفارش غذا")
	Mat.box(n, Vector3(1.6, 0.9, 0.7), Vector3(W / 2.0 - 1.2, 0.45, -D + 0.9), Mat.col(Color(0.15, 0.15, 0.15), 0.4, 0.7), true)
	Mat.box(n, Vector3(1.5, 0.05, 0.6), Vector3(W / 2.0 - 1.2, 0.92, -D + 0.9), Mat.col(Color(0.9, 0.3, 0.05), 0.9, 0, Color(1.0, 0.35, 0.05), 3.0))
	for k in 6:
		Mat.box(n, Vector3(0.025, 0.04, 0.75), Vector3(W / 2.0 - 1.8 + k * 0.22, 1.0, -D + 0.9), Mat.col(Color(0.4, 0.2, 0.08), 0.8))
	# menu board
	Mat.box(n, Vector3(3.2, 1.4, 0.05), Vector3(0, 2.7, -D + 0.35), Mat.col(Color(0.08, 0.08, 0.08), 0.6))
	Mat.label3d(n, "منو\nکوبیده ۳۵ — جوجه ۳۲\nقورمه‌سبزی ۲۸ — فلافل ۱۲", Vector3(0, 2.7, -D + 0.39), 40, Color(1, 0.9, 0.5), 0, 0)
	# awning over the door outside
	if n.get_node_or_null("Shopfront") == null:
		var aw := Mat.box(n, Vector3(W - 1.0, 0.1, 1.6), Vector3(0, 3.25, 0.75), Mat.col(Color(0.7, 0.08, 0.08), 0.8))
		aw.rotation.x = 0.25
	# outdoor tables
	for sx in [-1.0, 1.0]:
		Mat.cyl(n, 0.45, 0.45, 0.04, Vector3(sx * 4.5, 0.75, 2.2), wood)
		Mat.cyl(n, 0.05, 0.05, 0.72, Vector3(sx * 4.5, 0.38, 2.2), Mat.col(Color(0.2, 0.2, 0.2), 0.5, 0.5))

func _int_phone(n: Node3D, W: float, D: float) -> void:
	if n.get_node_or_null("Interior") == null:
		_int_phone_old(n, W, D)
		return
	# v0.5: mobile shop modelled in Blender from reference photos (lit veneer cabinets of boxed
	# phones, glass showcases, accessory slatwall, plant wall, wooden slats behind the till).
	for i in 2:
		Mat.add_box_collider(n, Vector3(2.6, 1.0, 0.8), Vector3(-W / 2.0 + 2.6 + i * 4.5, 0.5, -4.0))
	Mat.add_box_collider(n, Vector3(0.45, 2.7, 5.8), Vector3(-W / 2.0 + 0.55, 1.35, -4.1))
	Mat.add_box_collider(n, Vector3(0.25, 2.7, 5.4), Vector3(W / 2.0 - 0.45, 1.35, -3.9))
	Mat.label3d(n, "گوشی هوشمند", Vector3(-W / 2.0 + 0.62, 2.95, -4.2), 40, Color(1.0, 0.85, 0.55), PI / 2, 2)
	Mat.label3d(n, "لوازم جانبی", Vector3(W / 2.0 - 0.36, 2.85, -3.9), 36, Color.WHITE, -PI / 2, 2)
	for lp in [Vector3(0, 3.5, -3), Vector3(0, 3.5, -8.5)]:
		var ol := OmniLight3D.new()
		ol.position = lp
		ol.light_color = Color(1.0, 0.93, 0.82)
		ol.light_energy = 1.0
		ol.omni_range = 7.0
		n.add_child(ol)
	_counter(n, Vector3(0, 0, -D + 2.0), 2.6, Mat.col(Color(0.72, 0.53, 0.31), 0.5), "phone",
		_look(0, 1, Color(0.1, 0.2, 0.5), Color(0.1, 0.1, 0.1)), "خرید گوشی و لوازم")

func _int_phone_old(n: Node3D, W: float, D: float) -> void:
	var phones := []
	var pc := []
	for i in 2:
		var p := Vector3(-W / 2.0 + 2.6 + i * 4.5, 0, -4.0)
		Mat.box(n, Vector3(2.6, 0.9, 0.8), p + Vector3(0, 0.45, 0), Mat.col(Color(0.9, 0.9, 0.92), 0.2, 0.5), true)
		Mat.box(n, Vector3(2.6, 0.04, 0.8), p + Vector3(0, 0.93, 0), Mat.glass(Color(0.7, 0.85, 1.0, 0.4)))
		for k in 7:
			phones.append(n.global_transform * Transform3D(Basis(Vector3.RIGHT, -PI / 2.3), Vector3(p.x - 1.05 + k * 0.35, 1.02, p.z)))
			pc.append(Color(0.1, 0.1, 0.12))
	# wall shelf of boxed phones
	var boxes := []
	var bc := []
	for lv in 4:
		Mat.box(n, Vector3(W - 2.0, 0.03, 0.35), Vector3(0, 0.9 + lv * 0.45, -D + 0.5), Mat.col(Color(0.9, 0.9, 0.9), 0.3, 0.3))
		for k in 22:
			boxes.append(n.global_transform * Transform3D(Basis(), Vector3(-W / 2.0 + 1.3 + k * 0.35, 1.0 + lv * 0.45, -D + 0.5)))
			bc.append([Color(0.95, 0.95, 0.97), Color(0.1, 0.1, 0.1), Color(0.1, 0.3, 0.8)][(k + lv) % 3])
	var bm := BoxMesh.new()
	bm.size = Vector3(0.18, 0.16, 0.28)
	Mat.multimesh(self, bm, boxes, bc, Mat.col(Color.WHITE, 0.4))
	var pm := BoxMesh.new()
	pm.size = Vector3(0.14, 0.27, 0.015)
	Mat.multimesh(self, pm, phones, pc, Mat.col(Color.WHITE, 0.2, 0.3))
	var scr := []
	for t in phones:
		scr.append(t * Transform3D(Basis(), Vector3(0, 0, 0.009)))
	var sm := BoxMesh.new()
	sm.size = Vector3(0.125, 0.25, 0.002)
	Mat.multimesh(self, sm, scr, [], Mat.col(Color(0.1, 0.3, 0.6), 0.1, 0, Color(0.3, 0.6, 1.0), 1.5))
	# glowing ad posters
	Mat.box(n, Vector3(0.05, 1.8, 1.2), Vector3(-W / 2.0 + 0.35, 2.3, -6.0), Mat.col(Color(0.9, 0.2, 0.5), 0.3, 0, Color(0.9, 0.2, 0.5), 1.2))
	Mat.label3d(n, "گلکسی جدید", Vector3(-W / 2.0 + 0.39, 2.3, -6.0), 40, Color.WHITE, PI / 2, 2)
	Mat.box(n, Vector3(0.05, 1.8, 1.2), Vector3(W / 2.0 - 0.35, 2.3, -6.0), Mat.col(Color(0.1, 0.6, 0.9), 0.3, 0, Color(0.1, 0.6, 0.9), 1.2))
	Mat.label3d(n, "گوشی هوشمند", Vector3(W / 2.0 - 0.39, 2.3, -6.0), 40, Color.WHITE, -PI / 2, 2)
	_counter(n, Vector3(0, 0, -D + 2.0), 2.6, Mat.col(Color(0.05, 0.1, 0.3), 0.3, 0.3), "phone",
		_look(0, 1, Color(0.1, 0.2, 0.5), Color(0.1, 0.1, 0.1)), "خرید گوشی و لوازم")

func _int_school(n: Node3D, W: float, D: float) -> void:
	var wood := Mat.tex("wood_floor", Color(0.7, 0.55, 0.4), 1.0)
	for r in 2:
		for c in 3:
			var p := Vector3(-3.5 + c * 2.4, 0, -4.5 - r * 2.2)
			Mat.box(n, Vector3(1.6, 0.05, 0.6), p + Vector3(0, 0.75, 0), wood)
			Mat.box(n, Vector3(1.5, 0.72, 0.05), p + Vector3(0, 0.37, -0.27), Mat.col(Color(0.3, 0.3, 0.32), 0.5, 0.5))
			Mat.add_box_collider(n, Vector3(1.6, 0.8, 0.6), p + Vector3(0, 0.4, 0))
			Mat.box(n, Vector3(0.45, 0.45, 0.45), p + Vector3(0, 0.23, 0.6), Mat.col(Color(0.15, 0.3, 0.6), 0.6))
	# whiteboard
	Mat.box(n, Vector3(4.0, 1.6, 0.05), Vector3(-1.0, 2.0, -D + 0.35), Mat.col(Color(0.97, 0.97, 0.97), 0.2))
	Mat.label3d(n, "آیین‌نامه راهنمایی و رانندگی", Vector3(-1.0, 2.5, -D + 0.39), 44, Color(0.1, 0.2, 0.7), 0, 0)
	# traffic sign posters
	var sgn := [[Color(0.85, 0.1, 0.1), "ایست"], [Color(0.1, 0.3, 0.8), "۶۰"], [Color(0.95, 0.75, 0.1), "احتیاط"]]
	for i in 3:
		var sp := Vector3(-W / 2.0 + 0.36, 2.2, -4.0 - i * 2.5)
		var disc := Mat.cyl(n, 0.45, 0.45, 0.04, sp, Mat.col(sgn[i][0], 0.5))
		disc.rotation.z = PI / 2
		Mat.label3d(n, sgn[i][1], sp + Vector3(0.03, 0, 0), 40, Color.WHITE, PI / 2, 2)
	_counter(n, Vector3(W / 2.0 - 3.0, 0, -D + 2.2), 3.0, Mat.col(Color(0.95, 0.75, 0.1), 0.5), "school",
		_look(2, 3, Color(0.85, 0.85, 0.8), Color(0.2, 0.2, 0.25), 0), "صحبت با مربی")
	# cones outside
	for i in 4:
		Mat.cyl(n, 0.03, 0.18, 0.5, Vector3(-W / 2.0 + 1.5 + i * 1.0, 0.25, 1.8), Mat.col(Color(1.0, 0.45, 0.05), 0.6))

func _int_hospital(n: Node3D, W: float, D: float) -> void:
	var sheet := Mat.col(Color(0.95, 0.97, 1.0), 0.9)
	var frame := Mat.col(Color(0.7, 0.72, 0.75), 0.3, 0.8)
	for i in 4:
		var p := Vector3(-W / 2.0 + 3.0 + i * 2.6, 0, -D + 2.2)
		Mat.box(n, Vector3(1.0, 0.5, 2.0), p + Vector3(0, 0.45, 0), frame, true)
		Mat.box(n, Vector3(0.95, 0.15, 1.95), p + Vector3(0, 0.75, 0), sheet)
		Mat.box(n, Vector3(0.6, 0.12, 0.35), p + Vector3(0, 0.88, -0.7), sheet)
		Mat.box(n, Vector3(0.05, 1.8, 2.2), p + Vector3(1.25, 1.2, 0), Mat.col(Color(0.55, 0.8, 0.75, 0.85), 0.8))
	# waiting chairs
	for i in 6:
		Mat.box(n, Vector3(0.5, 0.45, 0.5), Vector3(-W / 2.0 + 2.0 + i * 0.6, 0.23, -3.0), Mat.col(Color(0.2, 0.45, 0.7), 0.6), true)
	# red cross on facade (above door, outside)
	var cross_m := Mat.col(Color(0.9, 0.05, 0.05), 0.4, 0, Color(1, 0.1, 0.1), 2.0)
	Mat.box(n, Vector3(1.6, 0.5, 0.15), Vector3(-W / 2.0 + 2.0, 7.0, 0.1), cross_m)
	Mat.box(n, Vector3(0.5, 1.6, 0.15), Vector3(-W / 2.0 + 2.0, 7.0, 0.1), cross_m)
	_counter(n, Vector3(W / 2.0 - 4.0, 0, -4.0), 3.2, Mat.col(Color(0.95, 0.95, 0.97), 0.3), "hospital",
		_look(0, 1, Color(0.4, 0.75, 0.7), Color(0.4, 0.75, 0.7), 1), "پذیرش بیمارستان")
	points["hospital"] = n.global_transform * Vector3(0, 0.1, -6.0)
	points["hospital_yaw"] = n.global_rotation.y

## v0.4 interior rules for the inn / home: three zones separated by partition walls with doorways
## (reception at the entrance, kitchen + living room on the left, bedroom on the right), every
## piece of furniture against a wall or centred in its zone, 0.9 m+ walkways, TV facing the sofa,
## fridge next to the worktop, beds with headboards on the back wall and nightstands between them.
func _int_hostel(n: Node3D, W: float, D: float) -> void:
	var t := 0.3
	var xl := -W / 2.0 + t      # inner faces of the outer walls
	var xr := W / 2.0 - t
	var zb := -D + t
	var zp := -3.8              # partition between reception and the rooms
	var part_m := Mat.col(Color(0.93, 0.89, 0.8), 0.9)
	var trim_m := Mat.tex("wood_floor", Color(0.45, 0.3, 0.2), 1.0)
	var ph := 4.3
	# partition across the room with two 1.4 m doorways (x = -3.4 kitchen side, x = +3.4 bedroom side)
	var doors := [-3.4, 3.4]
	var cuts := [xl, doors[0] - 0.7, doors[0] + 0.7, doors[1] - 0.7, doors[1] + 0.7, xr]
	for k in [0, 2, 4]:
		var a: float = cuts[k]
		var b: float = cuts[k + 1]
		Mat.box(n, Vector3(b - a, ph, 0.14), Vector3((a + b) / 2.0, ph / 2.0, zp), part_m, true)
		Mat.box(n, Vector3(b - a, 0.1, 0.16), Vector3((a + b) / 2.0, 0.05, zp), trim_m)
	for dx in doors:
		Mat.box(n, Vector3(1.4, ph - 2.3, 0.14), Vector3(dx, 2.3 + (ph - 2.3) / 2.0, zp), part_m)
		for sx in [-1.0, 1.0]:
			Mat.box(n, Vector3(0.08, 2.3, 0.2), Vector3(dx + sx * 0.74, 1.15, zp), trim_m)
		Mat.box(n, Vector3(1.56, 0.08, 0.2), Vector3(dx, 2.34, zp), trim_m)
	# wall between kitchen/living and bedroom (x = 0) with no opening: rooms are entered from reception
	Mat.box(n, Vector3(0.14, ph, zp - zb), Vector3(0, ph / 2.0, (zp + zb) / 2.0), part_m, true)
	Mat.label3d(n, "آشپزخانه و نشیمن", Vector3(doors[0], 2.6, zp + 0.09), 30, Color(0.3, 0.2, 0.12), 0, 0)
	Mat.label3d(n, "اتاق خواب", Vector3(doors[1], 2.6, zp + 0.09), 30, Color(0.3, 0.2, 0.12), 0, 0)
	# ---------- reception: counter on the right, a bench + plant on the left
	_counter(n, Vector3(W / 2.0 - 2.5, 0, -2.4), 2.2, trim_m, "hostel",
		_look(3, 3, Color(0.4, 0.35, 0.3), Color(0.2, 0.2, 0.2), 2), "رزرو تخت")
	Mat.box(n, Vector3(1.8, 0.45, 0.5), Vector3(xl + 1.5, 0.23, zp + 0.45), trim_m, true)
	Mat.cyl(n, 0.22, 0.18, 0.45, Vector3(xl + 0.35, 0.23, -1.0), Mat.col(Color(0.55, 0.3, 0.2), 0.8))
	Mat.sphere(n, 0.4, Vector3(xl + 0.35, 0.85, -1.0), Mat.col(Color(0.2, 0.5, 0.25), 0.9), Vector3(1, 1.2, 1), 10)
	# ---------- kitchen (left wall, nearest the door) + dining + living (back)
	_hostel_home(n, W, D)
	# ---------- bedroom (right half): interactive double bed + 2 singles, headboards on the back wall
	var cols := [Color(0.6, 0.15, 0.15), Color(0.15, 0.3, 0.55), Color(0.3, 0.45, 0.2)]
	props.append(Prop.create("bed", n, Vector3(1.4, 0.0, zb + 1.05), 0.0))
	for i in 2:
		var p := Vector3(3.6 + i * 1.75, 0, zb + 1.1)
		Mat.box(n, Vector3(1.0, 0.35, 2.0), p + Vector3(0, 0.22, 0), trim_m, true)
		Mat.box(n, Vector3(0.95, 0.15, 1.95), p + Vector3(0, 0.47, 0), Mat.col(Color(0.95, 0.95, 0.9), 0.9))
		Mat.box(n, Vector3(0.97, 0.08, 1.25), p + Vector3(0, 0.56, 0.32), Mat.col(cols[i + 1], 0.95))
		Mat.box(n, Vector3(0.6, 0.12, 0.32), p + Vector3(0, 0.6, -0.72), Mat.col(Color(1, 1, 1), 0.9))
		Mat.box(n, Vector3(1.0, 0.9, 0.06), p + Vector3(0, 0.45, -1.02), trim_m)       # headboard
	# nightstands with lamps between the beds
	for nx in [2.62, 4.47]:
		Mat.box(n, Vector3(0.45, 0.5, 0.4), Vector3(nx, 0.25, zb + 0.25), trim_m, true)
		Mat.cyl(n, 0.12, 0.16, 0.25, Vector3(nx, 0.66, zb + 0.25), Mat.col(Color(1, 0.92, 0.75), 0.6, 0, Color(1, 0.85, 0.6), 0.8))
	# wardrobe on the right wall, rug in the walkway
	Mat.box(n, Vector3(0.6, 2.1, 1.6), Vector3(xr - 0.32, 1.05, zp - 1.4), trim_m, true)
	Mat.box(n, Vector3(0.02, 1.9, 0.02), Vector3(xr - 0.63, 1.05, zp - 1.4), Mat.col(Color(0.2, 0.15, 0.1), 0.5))
	Mat.box(n, Vector3(2.6, 0.02, 1.6), Vector3(3.4, 0.08, zb + 3.2), Mat.col(Color(0.55, 0.1, 0.12), 0.95))
	Mat.box(n, Vector3(2.2, 0.022, 1.2), Vector3(3.4, 0.085, zb + 3.2), Mat.col(Color(0.15, 0.15, 0.35), 0.95))
	var bed := Area3D.new()
	bed.collision_layer = 0
	bed.collision_mask = 2
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(xr - 0.3, 2.0, 3.2)
	cs.shape = bs
	bed.add_child(cs)
	bed.position = Vector3(xr / 2.0 + 0.1, 1.0, zb + 2.9)
	bed.set_meta("shop", "hostel_bed")
	bed.set_meta("prompt", "خوابیدن")
	n.add_child(bed)
	interactables.append(bed)
	points["hostel"] = n.global_transform * Vector3(1.4, 0.2, zb + 2.6)
	points["hostel_yaw"] = n.global_rotation.y

func _bus_station() -> void:
	var n := Node3D.new()
	n.position = Vector3(-60, SLAB, 11.0)
	n.rotation.y = PI     # faces the avenue (-z)
	add_child(n)
	n.name = "BusStation"
	var steel := Mat.col(Color(0.55, 0.58, 0.6), 0.3, 0.8)
	# canopy
	for i in 5:
		Mat.cyl(n, 0.12, 0.12, 3.6, Vector3(-10 + i * 5.0, 1.8, -1.0), steel)
		Mat.add_box_collider(n, Vector3(0.25, 3.6, 0.25), Vector3(-10 + i * 5.0, 1.8, -1.0))
	var roof := Mat.box(n, Vector3(24, 0.2, 5.0), Vector3(0, 3.7, -1.5), Mat.col(Color(0.1, 0.45, 0.35), 0.5, 0.3), true)
	roof.rotation.x = -0.06
	Mat.box(n, Vector3(24, 2.6, 0.06), Vector3(0, 1.6, -3.9), Mat.glass(Color(0.6, 0.75, 0.8, 0.3)), true)
	# benches
	for i in 4:
		var bp := Vector3(-8.5 + i * 5.0, 0, -2.6)
		Mat.box(n, Vector3(2.4, 0.08, 0.5), bp + Vector3(0, 0.48, 0), Mat.tex("wood_floor", Color(0.6, 0.4, 0.25), 1.0))
		Mat.box(n, Vector3(2.4, 0.5, 0.06), bp + Vector3(0, 0.8, -0.25), Mat.tex("wood_floor", Color(0.6, 0.4, 0.25), 1.0))
		Mat.box(n, Vector3(0.08, 0.46, 0.4), bp + Vector3(-1.1, 0.23, 0), steel)
		Mat.box(n, Vector3(0.08, 0.46, 0.4), bp + Vector3(1.1, 0.23, 0), steel)
	# signs
	Mat.box(n, Vector3(8.0, 1.0, 0.15), Vector3(0, 4.3, -0.5), Mat.col(Color(0.05, 0.3, 0.55), 0.4))
	Mat.label3d(n, "ایستگاه اتوبوس میدان انقلاب", Vector3(0, 4.3, -0.41), 72, Color.WHITE)
	Mat.box(n, Vector3(9.0, 1.3, 0.2), Vector3(0, 5.55, -0.5), Mat.col(Color("#DC4A3E"), 0.5, 0.0, Color("#DC4A3E"), 0.2))
	Mat.label3d(n, "محلهٔ چنار · تهران بی‌مرز", Vector3(0, 5.55, -0.38), 80, Color("#FDE9B5"))
	Mat.box(n, Vector3(1.2, 1.8, 0.08), Vector3(11.0, 1.6, -1.2), Mat.col(Color(0.95, 0.95, 0.9), 0.5, 0, Color(1, 1, 0.9), 0.4))
	Mat.label3d(n, "خط ۱ — آزادی\nخط ۲ — تجریش\nخط ۳ — راه‌آهن", Vector3(11.0, 1.7, -1.15), 28, Color(0.1, 0.1, 0.3), 0, 0, false)
	# kiosk
	Mat.box(n, Vector3(2.5, 2.4, 2.0), Vector3(14.5, 1.2, -6.0), Mat.col(Color(0.15, 0.4, 0.2), 0.6), true)
	Mat.label3d(n, "دکه روزنامه", Vector3(14.5, 2.0, -4.99), 40, Color(1, 0.95, 0.6))
	# plaza planters + grass
	Mat.box(n, Vector3(30, 0.04, 22), Vector3(0, 0.02, -18.0), Mat.col(Color(0.25, 0.45, 0.18), 1.0))
	# parked city bus at the kerb
	_static_bus(Vector3(-62, 0, 5.6), PI / 2 * -1)
	points["bus"] = n.global_transform * Vector3(-2.5, 0.2, -2.0)
	points["bus_yaw"] = n.global_rotation.y
	var bench := Area3D.new()
	bench.collision_layer = 0
	bench.collision_mask = 2
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(20, 2.5, 3.0)
	cs.shape = bs
	bench.add_child(cs)
	bench.position = Vector3(0, 1.2, -2.2)
	bench.set_meta("shop", "bench")
	bench.set_meta("prompt", "خوابیدن روی نیمکت")
	n.add_child(bench)
	interactables.append(bench)
	var zone := Area3D.new()
	zone.collision_layer = 0
	zone.collision_mask = 2
	var zc := CollisionShape3D.new()
	var zb := BoxShape3D.new()
	zb.size = Vector3(26, 4, 8)
	zc.shape = zb
	zone.add_child(zc)
	zone.position = Vector3(0, 2, -2)
	zone.set_meta("building", "bus")
	zone.set_meta("title", "ایستگاه اتوبوس")
	n.add_child(zone)
	interactables.append(zone)

func _static_bus(pos: Vector3, yaw: float) -> void:
	var b := Node3D.new()
	b.position = pos
	b.rotation.y = yaw
	add_child(b)
	var paint := Mat.col(Color(0.1, 0.55, 0.3), 0.35, 0.3)
	Mat.box(b, Vector3(2.5, 2.6, 11.5), Vector3(0, 1.75, 0), paint, true)
	Mat.box(b, Vector3(2.52, 0.9, 10.5), Vector3(0, 2.25, 0.2), Mat.glass(Color(0.15, 0.2, 0.25, 0.9)))
	Mat.box(b, Vector3(2.3, 1.2, 0.05), Vector3(0, 2.2, 5.76), Mat.glass(Color(0.15, 0.2, 0.25, 0.9)))
	Mat.box(b, Vector3(2.54, 0.3, 11.52), Vector3(0, 0.6, 0), Mat.col(Color(0.95, 0.95, 0.95), 0.4))
	Mat.label3d(b, "شرکت واحد", Vector3(1.28, 1.2, 0), 64, Color.WHITE, PI / 2)
	var tire := Mat.col(Color(0.06, 0.06, 0.06), 0.8)
	for zz in [-3.8, 3.8]:
		for sx in [-1.0, 1.0]:
			var w := Mat.cyl(b, 0.5, 0.5, 0.35, Vector3(sx * 1.1, 0.5, zz), tire)
			w.rotation.z = PI / 2

## v0.5: covered bazaar (Blender build_bazaar, from Tehran Grand Bazaar photos). Portal faces the
## street at z = -60; the 32 m vaulted corridor runs south. Two of the spice shops are real stalls.
const BAZAAR_TITLES := {"attari": "عطاری", "farsh": "فرش‌فروشی", "mesgari": "مسگری", "parche": "پارچه‌فروشی",
	"chini": "چینی‌فروشی", "ajil": "آجیل و خشکبار", "gaz": "گز و سوهان"}

# ---------------------------------------------------------------- v0.6 school (کلاس درس)
## Desk grid shared with asset_tools/buildings/build_interiors.py (K12_COLS / K12_ROWS).
const K12_COLS := [-4.3, 0.0, 4.3]
const K12_ROWS := [-4.6, -6.0, -7.4, -8.8]
## The player's seat: middle column, second row, right-hand place on the bench.
const K12_SEAT := Vector3(0.3, 0.0, -6.0 + 0.6)     # floor point under the seat (sit anim puts the hips on the bench)

func _int_k12(n: Node3D, W: float, D: float) -> void:
	school_node = n
	var has_glb := n.get_node_or_null("Interior") != null
	if not has_glb:
		_int_school(n, W, D)
		return
	# partition between the entrance vestibule and the classroom (door gap 1.4 m)
	for seg in [[-W / 2.0 + 0.3, -0.7], [0.7, W / 2.0 - 0.3]]:
		var a: float = seg[0]
		var b: float = seg[1]
		Mat.add_box_collider(n, Vector3(b - a, 4.4, 0.25), Vector3((a + b) / 2.0, 2.2, -2.6))
	# desks + benches
	for gx in K12_COLS:
		for gz in K12_ROWS:
			Mat.add_box_collider(n, Vector3(1.2, 0.8, 0.45), Vector3(gx, 0.4, gz))
			Mat.add_box_collider(n, Vector3(1.2, 0.45, 0.34), Vector3(gx, 0.22, gz + 0.62))
	# teacher's desk + cabinet
	Mat.add_box_collider(n, Vector3(1.4, 0.8, 0.7), Vector3(1.8, 0.4, -10.6))
	Mat.add_box_collider(n, Vector3(0.6, 2.0, 1.6), Vector3(W / 2.0 - 0.6, 1.0, -10.5))
	# what the teacher writes on the board
	board_label = Mat.label3d(n, "", Vector3(0, 2.05, -D + 0.42), 40, Color(0.95, 0.97, 0.92), 0, 0)
	board_label.width = 900.0
	board_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# teacher at the board
	teacher = Humanoid.new()
	teacher.position = Vector3(-1.0, 0, -10.7)
	n.add_child(teacher)
	teacher.set_lod(30.0)
	# your seat
	var a := Area3D.new()
	a.collision_layer = 0
	a.collision_mask = 2
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.2, 2.0, 1.4)
	cs.shape = bs
	a.add_child(cs)
	a.position = Vector3(K12_SEAT.x, 1.0, K12_SEAT.z + 0.5)
	school_seat = Prop.new()          # invisible sit target for the player's bench seat
	school_seat.kind = "school_bench"
	school_seat.radius = 0.0
	school_seat.position = K12_SEAT
	school_seat.set_meta("stand_to", Vector3(1.35, 0, 0))     # the aisle between the middle and right columns
	n.add_child(school_seat)
	a.set_meta("shop", "k12_desk")
	a.set_meta("prompt", "نشستن سر کلاس")
	n.add_child(a)
	interactables.append(a)
	# the principal's office counter in the vestibule (report card, books, register)
	var off := Area3D.new()
	off.collision_layer = 0
	off.collision_mask = 2
	var cs2 := CollisionShape3D.new()
	var bs2 := BoxShape3D.new()
	bs2.size = Vector3(3.6, 2.0, 2.0)
	cs2.shape = bs2
	off.add_child(cs2)
	off.position = Vector3(3.6, 1.0, -1.2)
	off.set_meta("shop", "k12_office")
	off.set_meta("prompt", "دفتر مدرسه")
	n.add_child(off)
	interactables.append(off)
	Mat.label3d(n, "کلاس", Vector3(0, 3.2, -2.46), 40, Color(0.2, 0.2, 0.25), 0, 0)
	# school office desk (معاون) on the right of the hall, buffet counter on the left
	var desk_m := Mat.col(Color(0.55, 0.38, 0.22), 0.6)
	Mat.box(n, Vector3(1.6, 0.76, 0.7), Vector3(3.6, 0.38, -2.0), desk_m, true)
	Mat.label3d(n, "دفتر مدرسه", Vector3(3.6, 2.6, -2.46), 36, Color(0.15, 0.3, 0.55), 0, 0)
	var dep := Humanoid.new()
	dep.position = Vector3(3.6, 0, -2.35)
	n.add_child(dep)
	dep.set_lod(25.0)
	staff.append(dep)
	_counter(n, Vector3(-4.3, 0, -1.25), 2.6, Mat.col(Color(0.85, 0.85, 0.82), 0.5), "k12_bufe", {}, "بوفهٔ مدرسه")
	Mat.label3d(n, "بوفه", Vector3(-4.3, 2.6, -2.46), 40, Color(0.7, 0.15, 0.15), 0, 0)
	refresh_school()

## Sign, teacher and classmates follow the player's gender and grade (schools are single-sex).
func refresh_school() -> void:
	if school_node == null:
		return
	var g := str(GameState.appearance.get("gender", "m"))
	var grade := GameState.grade if School.is_student() else 7
	if school_sign:
		school_sign.text = School.school_name(grade, g)
	if school_gate_sign:
		school_gate_sign.text = School.school_name(grade, g)
	if teacher:
		var trng := RandomNumberGenerator.new()
		trng.seed = 7700 + grade
		var tl := Humanoid.random_look(trng, 1.0 if g == "f" else 0.0)
		if g == "f":
			tl.merge({"headwear": "maghnae", "scarf_col": "15151a", "jacket": "manteau", "jacket_col": "2a2a35", "bottom": "pants", "pants": "1a1a1e", "shoes": "formalshoes"}, true)
		else:
			tl.merge({"top": "formal", "shirt": "dfe6ee", "jacket": "", "bottom": "pants", "pants": "2a2e38", "shoes": "formalshoes", "acc": ["glasses"]}, true)
		teacher.apply_appearance(tl)
		for st in staff:
			var dl := tl.duplicate()
			dl["acc"] = []
			(st as Humanoid).apply_appearance(dl)
	for c in classmates:
		(c as Node).queue_free()
	classmates.clear()
	var age := GameState.age if School.is_student() else 13
	var sc := lerpf(0.68, 1.0, clampf((age - 6) / 12.0, 0.0, 1.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242 + grade
	var seats := []
	for gx in K12_COLS:
		for gz in K12_ROWS:
			for sx in [-0.3, 0.3]:
				seats.append(Vector3(gx + sx, 0.0, gz + 0.6))
	var k := 0
	for p in seats:
		if (p as Vector3).distance_to(K12_SEAT) < 0.1:
			continue
		k += 1
		if k % 2 == 0:          # about half the class is seated (keeps it light on phones)
			continue
		var h := Humanoid.new()
		h.position = p
		h.rotation.y = PI
		h.scale = Vector3.ONE * sc
		school_node.add_child(h)
		h.apply_appearance(student_look(g, grade, rng))
		h.sitting = true
		h.set_lod(22.0)
		classmates.append(h)

## Iranian school uniforms: boys grey shirt + dark trousers; girls مقنعه + مانتو (white مقنعه
## and maroon مانتو in primary school, dark navy for secondary), as in the reference photos.
static func student_look(g: String, grade: int, rng: RandomNumberGenerator) -> Dictionary:
	var o: Dictionary = Humanoid.random_look(rng, 1.0 if g == "f" else 0.0)
	if g == "f":
		var prim := grade <= 6
		o.merge({"headwear": "maghnae", "scarf_col": "f4f4f4" if prim else "1c2238", "jacket": "manteau",
			"jacket_col": "6b2030" if prim else "232a3d", "bottom": "pants", "pants": "1a1a1e", "shoes": "sneakers", "acc": []}, true)
	else:
		o.merge({"top": "shirt", "shirt": ["6a6e74", "7a7f86", "5c6168"][rng.randi() % 3], "jacket": "", "bottom": "pants",
			"pants": "2a2e38", "shoes": "sneakers", "beard": "", "acc": []}, true)
	return o

func set_board(text: String) -> void:
	if board_label:
		board_label.text = text

## v0.9: an event's model on the home coffee table ("" removes it) and the table's prompt.
func set_event_home(model_id: String, prompt: String) -> void:
	if yalda_node != null:
		yalda_node.queue_free()
		yalda_node = null
	if model_id != "" and home_event_anchor != null:
		yalda_node = AssetHook.instance("item", model_id)
		if yalda_node != null:
			yalda_node.name = "EventModel"
			home_event_anchor.add_child(yalda_node)
	refresh_home_rug()
	if home_hw_zone != null:
		home_hw_zone.set_meta("prompt", prompt if model_id != "" and prompt != "" else "انجام تکلیف")

func set_yalda(on: bool) -> void:
	set_event_home("yalda_sofreh" if on else "", "شب یلدا" if on else "")

## v0.9 event decor: strings of coloured lights across the avenue between the lamp posts (null = off).
func set_lanterns(col) -> void:
	if col == null:
		if _lanterns != null:
			_lanterns.visible = false
		return
	if _lanterns == null:
		_lanterns = Node3D.new()
		_lanterns.name = "EventLanterns"
		add_child(_lanterns)
		var xforms := []
		var cols := []
		var x := -114.0
		while x < 114.0:
			var near := false
			for zr in ZROADS:
				if abs(x - zr[0]) < 9.0:
					near = true
			if not near:
				for k in 23:
					var t := float(k) / 22.0
					var z: float = lerp(-8.1, 8.1, t)
					var y: float = 6.2 - 1.1 * 4.0 * t * (1.0 - t)
					xforms.append(Transform3D(Basis(), Vector3(x, SLAB + y, z)))
			x += 12.0
		var sm := SphereMesh.new()
		sm.radius = 0.17
		sm.height = 0.34
		sm.radial_segments = 8
		sm.rings = 4
		var lm := StandardMaterial3D.new()
		lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		lm.emission_enabled = true
		var mmi := Mat.multimesh(_lanterns, sm, xforms, [], lm)
		_lantern_mat = mmi.material_override as StandardMaterial3D
	_lantern_mat.albedo_color = col
	_lantern_mat.emission = col
	_lantern_mat.emission_energy_multiplier = 3.0
	_lanterns.visible = true

var _lantern_mat: StandardMaterial3D

func refresh_home_rug() -> void:
	if home_rug != null:
		home_rug.visible = int(GameState.inventory.get("carpet", 0)) > 0
	# v0.7: flowers from the flower shop stand in a vase on the coffee table
	if home_vase != null:
		home_vase.visible = int(GameState.inventory.get("gol", 0)) > 0 and not (yalda_node != null and yalda_node.visible)

## v0.7 gas station (Blender, from NIOPDC station photos): forecourt on the main street, canopy over
## two pump islands, a shop behind. Stop a car under the canopy to refuel (main._fuel_tick).
func _gas_station() -> void:
	var g := AssetHook.instance("building", "gas_station")
	if g == null:
		return
	var n := Node3D.new()
	n.name = "GasStation"
	n.position = Vector3(112.0, SLAB, 7.2)
	n.rotation.y = PI
	add_child(n)
	n.add_child(g)
	for ix in [-5.0, 5.0]:
		Mat.add_box_collider(n, Vector3(1.5, 2.4, 5.0), Vector3(ix, 1.2, -7.0))
	Mat.add_box_collider(n, Vector3(14.0, 3.6, 5.5), Vector3(0, 1.8, -16.75))
	Mat.add_box_collider(n, Vector3(1.2, 0.1, 9.2), Vector3(-10.6, 5.7, -7.0))
	var txt := "شرکت ملی پخش فرآورده‌های نفتی ایران"
	Mat.label3d(n, txt, Vector3(0, 5.55, -2.47), 64, Color(0.1, 0.2, 0.55), 0, 4)
	Mat.label3d(n, "جایگاه سوخت ۲۱۴  •  بنزین", Vector3(0, 5.55, -11.53), 64, Color(0.1, 0.2, 0.55), PI, 4)
	Mat.label3d(n, "فروشگاه جایگاه", Vector3(0, 3.0, -13.95), 48, Color.WHITE, 0, 2)
	for ix in [-5.0, 5.0]:
		for dz in [-1.5, 1.5]:
			Mat.label3d(n, "بنزین", Vector3(ix, 2.45, -7.0 + dz), 28, Color(1, 0.95, 0.9), PI / 2 if ix > 0 else -PI / 2, 2)
	var ol := OmniLight3D.new()
	ol.position = Vector3(0, 4.6, -7.0)
	ol.omni_range = 14.0
	ol.light_energy = 1.2
	ol.light_color = Color(0.95, 0.98, 1.0)
	ol.distance_fade_enabled = true
	ol.distance_fade_begin = 50.0
	ol.distance_fade_length = 10.0
	n.add_child(ol)
	gas_zone = AABB(n.global_position + Vector3(-10.0, -1.0, 2.5), Vector3(20.0, 4.0, 9.0))
	# station shop: snacks and drinks for the road
	var zone := Area3D.new()
	zone.collision_layer = 0
	zone.collision_mask = 2
	var zcs := CollisionShape3D.new()
	var zb := BoxShape3D.new()
	zb.size = Vector3(4.0, 2.4, 2.5)
	zcs.shape = zb
	zone.add_child(zcs)
	zone.position = Vector3(0, 1.2, -12.8)
	zone.set_meta("shop", "s:jaygah")
	zone.set_meta("prompt", "فروشگاه جایگاه")
	n.add_child(zone)
	interactables.append(zone)
	var pz := Area3D.new()
	pz.collision_layer = 0
	pz.collision_mask = 2
	var pcs := CollisionShape3D.new()
	var pbs := BoxShape3D.new()
	pbs.size = Vector3(16.0, 2.4, 7.0)
	pcs.shape = pbs
	pz.add_child(pcs)
	pz.position = Vector3(0, 1.2, -7.0)
	pz.set_meta("shop", "fuel")
	pz.set_meta("prompt", "سوخت‌گیری")
	n.add_child(pz)
	interactables.append(pz)

## v0.9 school campus (asset_tools build_interiors.py `-- campus`): walled yard with gate, futsal
## court, assembly platform + flagpole, drinking fountains, benches and a 3-storey brick building whose
## ground-floor middle is the playable classroom (Shop_k12, moved back to the building line).
const CAMPUS := Vector3(110.0, 0.0, -11.2)
var school_gate_sign: Label3D

func _school_campus() -> void:
	var sh: Node3D = get_node_or_null("Shop_k12")
	if sh != null:
		sh.position.z = CAMPUS.z - 22.0
	var n := Node3D.new()
	n.name = "SchoolCampus"
	n.position = Vector3(CAMPUS.x, SLAB, CAMPUS.z)
	add_child(n)
	var g := AssetHook.instance("building", "school_campus")
	if g != null:
		n.add_child(g)
	else:
		Mat.box(n, Vector3(27.0, 0.02, 22.0), Vector3(0, 0.01, -11.0), Mat.col(Color(0.45, 0.45, 0.44), 0.95))
	# colliders (campus frame: x right, -z into the plot)
	var C := func(sz: Vector3, c: Vector3) -> void: Mat.add_box_collider(n, sz, c)
	C.call(Vector3(10.75, 2.7, 0.3), Vector3(-8.125, 1.35, 0.0))
	C.call(Vector3(10.75, 2.7, 0.3), Vector3(8.125, 1.35, 0.0))
	for sx in [-1.0, 1.0]:
		C.call(Vector3(0.3, 2.7, 22.0), Vector3(sx * 13.5, 1.35, -11.0))
		C.call(Vector3(0.6, 3.2, 0.6), Vector3(sx * 3.05, 1.6, 0.0))
		C.call(Vector3(6.5, 4.4, 12.0), Vector3(sx * 10.25, 2.2, -28.0))          # closed ground-floor wings
		C.call(Vector3(0.12, 3.4, 0.12), Vector3(sx * 1.7, 1.7, -20.25))         # canopy posts
		C.call(Vector3(0.1, 2.0, 0.1), Vector3(sx * 9.0 + 1.0, 1.0, -9.0))       # goal posts
		C.call(Vector3(0.1, 2.0, 0.1), Vector3(sx * 9.0 + 1.0, 1.0, -12.0))
	C.call(Vector3(6.0, 0.5, 3.2), Vector3(-7.0, 0.25, -18.5))                    # assembly platform
	C.call(Vector3(2.4, 0.24, 0.6), Vector3(-7.0, 0.12, -16.6))                    # its step
	C.call(Vector3(1.2, 0.3, 1.2), Vector3(-11.0, 0.15, -18.5))                    # flagpole base
	C.call(Vector3(0.7, 0.95, 4.0), Vector3(12.85, 0.47, -8.0))                    # drinking fountains
	for z in [-5.0, -11.0]:
		C.call(Vector3(0.5, 0.5, 2.2), Vector3(-12.9, 0.25, z))                     # benches
	# trees in the yard corners
	for p in [Vector3(-12.0, 0, -2.0), Vector3(12.0, 0, -2.0), Vector3(-12.2, 0, -15.0), Vector3(12.2, 0, -15.5)]:
		_tree(n.to_global(p))
	# name board over the gate, lamp over the yard
	school_gate_sign = Mat.label3d(n, "مدرسه", Vector3(0, 4.6, 0.14), 64, Color(1, 1, 1), 0, 4)
	school_gate_sign.rotation.y = 0.0
	var ol := OmniLight3D.new()
	ol.position = Vector3(0, 6.0, -10.0)
	ol.omni_range = 16.0
	ol.light_energy = 0.8
	ol.light_color = Color(1, 0.95, 0.85)
	n.add_child(ol)
	points["k12_yard"] = n.to_global(Vector3(0, 0, -10.0))

func _metro() -> void:
	for i in METRO.size():
		var me: Array = METRO[i]
		var g := AssetHook.instance("building", "metro_entrance")
		var n := Node3D.new()
		n.name = "Metro_%d" % i
		n.position = Vector3(me[1], SLAB, 11.2 if me[2] > 0 else -11.2)
		n.rotation.y = PI if me[2] > 0 else 0.0
		add_child(n)
		if g != null:
			n.add_child(g)
		for sx in [-1.0, 1.0]:
			Mat.add_box_collider(n, Vector3(1.7, 5.0, 4.5), Vector3(sx * 2.15, 2.5, -2.25))
		Mat.add_box_collider(n, Vector3(2.6, 0.6, 3.6), Vector3(0, 0.3, -2.5))     # stair well: can't walk down into the void
		Mat.label3d(n, "مترو  " + str(me[0]), Vector3(-0.3, 4.15, 0.08), 56, Color(0.98, 0.95, 0.88), 0, 3)
		var ol := OmniLight3D.new()
		ol.position = Vector3(0, 3.0, -0.8)
		ol.light_color = Color(1, 0.92, 0.8)
		ol.light_energy = 0.9
		ol.omni_range = 5.0
		n.add_child(ol)
		var zone := Area3D.new()
		zone.collision_layer = 0
		zone.collision_mask = 2
		var zcs := CollisionShape3D.new()
		var zb := BoxShape3D.new()
		zb.size = Vector3(3.0, 2.4, 2.0)
		zcs.shape = zb
		zone.add_child(zcs)
		zone.position = Vector3(0, 1.2, 0.2)
		zone.set_meta("shop", "metro:%d" % i)
		zone.set_meta("prompt", "سوار مترو شو")
		n.add_child(zone)
		interactables.append(zone)
		metro_points.append({"name": me[0], "pos": n.to_global(Vector3(0, 0.2, 2.2)), "yaw": n.global_rotation.y + PI})

func _bazaar() -> void:
	var g := AssetHook.instance("building", "bazaar")
	if g == null:
		return
	var n := Node3D.new()
	n.name = "Bazaar"
	n.position = Vector3(72.0, SLAB, -55.0)
	n.rotation.y = PI
	add_child(n)
	n.add_child(g)
	var L := 32.0
	for sx in [-1.0, 1.0]:
		Mat.add_box_collider(n, Vector3(5.8, 10.5, 0.6), Vector3(sx * 6.0, 5.25, 0.3))          # portal sides
		Mat.add_box_collider(n, Vector3(0.6, 6.0, L), Vector3(sx * 6.3, 3.0, -L / 2.0))         # outer walls
		for b in 8:
			Mat.add_box_collider(n, Vector3(0.5, 5.2, 0.8), Vector3(sx * 3.0, 2.6, -(b * 4.0 + 0.4)))   # piers
			Mat.add_box_collider(n, Vector3(3.0, 0.3, 3.2), Vector3(sx * 4.5, 0.15, -(b * 4.0 + 2.4)))  # shop platforms
	Mat.add_box_collider(n, Vector3(6.0, 6.0, 0.4), Vector3(0, 3.0, -L - 0.2))
	Mat.add_box_collider(n, Vector3(13.0, 0.4, L), Vector3(0, 8.9, -L / 2.0))                   # roof
	Mat.label3d(n, "بازار", Vector3(0, 9.6, 0.1), 160, Color(0.98, 0.93, 0.78), PI, 4)
	Mat.label3d(n, "بازار", Vector3(0, 9.6, -0.1), 160, Color(0.98, 0.93, 0.78), 0, 4)
	# warm light down the corridor (the skylights and lanterns are emissive in the GLB)
	for k in 3:
		var ol := OmniLight3D.new()
		ol.position = Vector3(0, 4.0, -5.0 - k * 11.0)
		ol.light_color = Color(1.0, 0.85, 0.62)
		ol.light_energy = 1.4
		ol.omni_range = 10.0
		ol.distance_fade_enabled = true
		ol.distance_fade_begin = 40.0
		ol.distance_fade_length = 10.0
		n.add_child(ol)
	# bazaar stalls with a shopkeeper at the front of the hojreh (trade matches the goods modelled
	# in build_bazaar: left side bays 0-4 spice/carpet/copper/fabric/china; right side bays 2, 5)
	for st in [["attari", -1.0, 0], ["farsh", -1.0, 1], ["mesgari", -1.0, 2], ["parche", -1.0, 3], ["chini", -1.0, 4],
			["ajil", 1.0, 2], ["gaz", 1.0, 5]]:
		var c := Node3D.new()
		var sx: float = st[1]
		c.position = Vector3(sx * 3.45, 0.3, -(int(st[2]) * 4.0 + 2.4))
		c.rotation.y = -sx * PI / 2.0
		n.add_child(c)
		var sid: String = st[0]
		_counter(c, Vector3.ZERO, 1.8, Mat.tex("wood_floor", Color(0.5, 0.33, 0.2), 1.0, 0.6), "s:" + sid, {},
			str(ShopCatalog.PROMPT.get(ShopCatalog.cat(sid), "خرید")))
		(shopkeepers.back() as Humanoid).set_lod(24.0)
		Mat.label3d(c, BAZAAR_TITLES[sid], Vector3(0, 3.25, 0.4), 30, Color(1.0, 0.9, 0.6), 0, 3)
	var zone := Area3D.new()
	zone.collision_layer = 0
	zone.collision_mask = 2
	var zcs := CollisionShape3D.new()
	var zb := BoxShape3D.new()
	zb.size = Vector3(6.0, 4.0, L)
	zcs.shape = zb
	zone.add_child(zcs)
	zone.position = Vector3(0, 2.0, -L / 2.0)
	zone.set_meta("building", "bazaar")
	zone.set_meta("title", "بازار")
	n.add_child(zone)
	interactables.append(zone)
	points["bazaar_in"] = n.to_global(Vector3(0, 0.05, -3.0))

func _mosque() -> void:
	var n := Node3D.new()
	n.name = "Mosque"
	n.position = Vector3(0, SLAB, -69.0)
	add_child(n)
	# v0.4: real Persian mosque from Blender (pishtaq + muqarnas, tiled dome on a windowed drum,
	# two minarets with balconies, blind arcades). Old box version stays as the fallback.
	var g := AssetHook.instance("building", "mosque")
	if g:
		n.add_child(g)
		# v0.5: walk-in mosque. Colliders leave the iwan recess, the door (2.4 x 3.3 m) and the
		# prayer hall (15 x 15 m inside) open; see build_mosque() in asset_tools/buildings.
		for sx in [-1.0, 1.0]:
			Mat.add_box_collider(n, Vector3(2.2, 13.5, 2.0), Vector3(sx * 3.9, 6.75, -1.0))          # portal piers
			Mat.add_box_collider(n, Vector3(1.6, 13.5, 0.8), Vector3(sx * 2.0, 6.75, -2.1))          # inner wall beside the door
			Mat.add_box_collider(n, Vector3(6.8, 8.0, 0.5), Vector3(sx * 4.6, 4.0, -2.25))           # hall front wall
			Mat.add_box_collider(n, Vector3(0.5, 8.0, 16.0), Vector3(sx * 7.75, 4.0, -10.0))         # side walls
			Mat.add_box_collider(n, Vector3(2.1, 19, 2.1), Vector3(sx * 5.95, 9.5, -1.0))            # minarets
			for cz in [-7.2, -12.8]:
				Mat.add_box_collider(n, Vector3(0.7, 7.5, 0.7), Vector3(sx * 3.6, 3.75, cz))         # columns
		Mat.add_box_collider(n, Vector3(2.6, 10.2, 0.9), Vector3(0, 8.4, -2.1))                     # above the door
		Mat.add_box_collider(n, Vector3(16.0, 8.0, 0.5), Vector3(0, 4.0, -17.75))                   # qibla wall
		Mat.add_box_collider(n, Vector3(1.0, 2.0, 2.3), Vector3(2.3, 1.0, -16.3))                   # minbar
		Mat.add_box_collider(n, Vector3(16.0, 0.4, 16.0), Vector3(0, 8.0, -10.0))                   # roof
		mosque_doors = [AssetHook.find(g, "door_l"), AssetHook.find(g, "door_r")]
		mosque_root = n
		# chandelier under the dome + warm light
		var chand := Mat.cyl(n, 1.3, 1.3, 0.12, Vector3(0, 5.6, -11.0), Mat.col(Color(0.85, 0.65, 0.3), 0.3, 0.9, Color(1, 0.85, 0.55), 1.2), 24)
		chand.name = "Chandelier"
		Mat.cyl(n, 0.02, 0.02, 1.8, Vector3(0, 6.6, -11.0), Mat.col(Color(0.3, 0.25, 0.2), 0.5, 0.8))
		for k in 12:
			var a := k * TAU / 12.0
			Mat.sphere(n, 0.09, Vector3(cos(a) * 1.3, 5.45, -11.0 + sin(a) * 1.3), Mat.col(Color.WHITE, 0.3, 0, Color(1, 0.9, 0.7), 3.0), Vector3.ONE, 8)
		var ml := OmniLight3D.new()
		ml.position = Vector3(0, 5.0, -10.5)
		ml.omni_range = 12.0
		ml.light_energy = 1.6
		ml.light_color = Color(1, 0.88, 0.7)
		ml.distance_fade_enabled = true
		ml.distance_fade_begin = 35.0
		ml.distance_fade_length = 10.0
		n.add_child(ml)
		# shoe rack by the door (Iranian mosques: shoes off at the entrance)
		var rack := Mat.box(n, Vector3(1.6, 0.9, 0.35), Vector3(-2.6, 0.45, -3.0), Mat.tex("wood_floor", Color(0.55, 0.36, 0.22), 1.0), true)
		rack.name = "ShoeRack"
		# prayer spots facing the qibla wall (-z), a row in front of the mihrab
		for k in 5:
			props.append(Prop.create("prayer", n, Vector3(-3.0 + k * 1.5, 0.0, -14.6), PI))
		var mz := Area3D.new()
		mz.collision_layer = 0
		mz.collision_mask = 2
		var mcs := CollisionShape3D.new()
		var mb := BoxShape3D.new()
		mb.size = Vector3(14.5, 3.0, 14.5)
		mcs.shape = mb
		mz.add_child(mcs)
		mz.position = Vector3(0, 1.5, -10.0)
		mz.set_meta("building", "mosque")
		mz.set_meta("title", "مسجد جامع")
		n.add_child(mz)
		interactables.append(mz)
		points["mosque_in"] = n.to_global(Vector3(0, 0.05, -5.0))
		Mat.label3d(n, "مسجد جامع", Vector3(0, 12.8, 0.14), 64, Color(1, 0.93, 0.7))
		return
	var stone := Mat.tex("grey_plaster", Color(0.92, 0.85, 0.72), 3.0)
	var tile := Mat.tex("blue_floor_tiles_01", Color(0.35, 0.8, 0.85), 1.2, 0.3)
	Mat.box(n, Vector3(16, 8, 18), Vector3(0, 4, -9), stone, true)
	Mat.box(n, Vector3(7, 11, 1.2), Vector3(0, 5.5, 0.2), tile, true)
	Mat.cyl(n, 5.0, 5.0, 2.5, Vector3(0, 9.2, -10), stone, 24)
	Mat.sphere(n, 5.2, Vector3(0, 10.4, -10), tile, Vector3(1, 1.15, 1), 28)
	for sx in [-1.0, 1.0]:
		Mat.cyl(n, 0.8, 0.9, 22, Vector3(sx * 4.6, 11, 0.2), tile, 16)
	Mat.label3d(n, "مسجد جامع", Vector3(0, 9.6, 0.82), 72, Color(1, 0.95, 0.8))

# ---------------------------------------------------------------- trees & lamps
func _trees_and_lamps() -> void:
	# along the avenue and side roads, on the sidewalk 1.3 m from the kerb
	for side in [-1.0, 1.0]:
		var x := -118.0
		var idx := 0
		while x < 118.0:
			var near_x := false
			for zr in ZROADS:
				if abs(x - zr[0]) < 9.0:
					near_x = true
			# v0.8: keep the sidewalk clear in front of the school sign, the gas station forecourt and metro mouths
			if side < 0 and x > 101.0 and x < 119.0:
				near_x = true
			if side > 0 and x > 97.0:
				near_x = true
			for me in METRO:
				if int(me[2]) == int(side) and abs(x - float(me[1])) < 5.0:
					near_x = true
			if not near_x:
				var z: float = side * 8.3
				if idx % 2 == 0:
					_lamp(Vector3(x, SLAB, z), Vector3(0, 0, -side), true)
				else:
					_tree(Vector3(x, SLAB, z))
				idx += 1
			x += 12.0
	for zr in ZROADS:
		for side in [-1.0, 1.0]:
			var z2 := -88.0
			var j := 0
			while z2 < 88.0:
				var near := false
				for xr in XROADS:
					if abs(z2 - xr[0]) < 10.0:
						near = true
				if not near:
					var p := Vector3(zr[0] + side * 6.3, SLAB, z2)
					if j % 3 == 0:
						_lamp(p, Vector3(-side, 0, 0), false)
					else:
						_tree(p)
					j += 1
				z2 += 12.0

var tree_t := [[], []]     # v0.11 Blender chenar trees (asset_tools/trees/build_trees.py), two variants

func _tree(p: Vector3) -> void:
	var s := rng.randf_range(0.85, 1.25)
	tree_t[rng.randi() % 2].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), p))
	trunk_t.append(Transform3D(Basis().scaled(Vector3(s, s, s)), p + Vector3(0, 1.6 * s, 0)))
	for i in 4:
		var off := Vector3(rng.randf_range(-0.9, 0.9), 3.6 + rng.randf_range(0, 1.4), rng.randf_range(-0.9, 0.9)) * s
		var ls := rng.randf_range(1.2, 1.7) * s
		leaf_t.append(Transform3D(Basis().scaled(Vector3(ls, ls * 0.85, ls)), p + off))
		leaf_c.append(Color(0.22, 0.38, 0.14).lerp(Color(0.35, 0.5, 0.18), rng.randf()))
	Mat.add_box_collider(self, Vector3(0.35, 3.0, 0.35), p + Vector3(0, 1.5, 0))

func _lamp(p: Vector3, toward: Vector3, light: bool) -> void:
	lamp_pole_t.append(Transform3D(Basis(), p + Vector3(0, 3.5, 0)))
	var b := Basis(Vector3.UP, atan2(toward.x, toward.z))
	# v0.13: something on every stretch of kerb (a bin by every 2nd lamp, an electric cabinet by
	# every 5th, a manhole cover in the road by every 3rd)
	_lamp_n += 1
	var along := Vector3(toward.z, 0, -toward.x)
	if _lamp_n % 2 == 0:
		var bp := p + along * 1.6 - toward * 0.3
		bin_t.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(bp.x, p.y, bp.z)))
	if _lamp_n % 5 == 0:
		var up := p - along * 2.2 - toward * 1.4
		ubox_t.append(Transform3D(b.rotated(Vector3.UP, PI), Vector3(up.x, p.y, up.z)))
		Mat.add_box_collider(self, Vector3(0.6, 1.2, 0.5), Vector3(up.x, p.y + 0.6, up.z))
	if _lamp_n % 3 == 0:
		var mp := p + toward * 3.2 + along * 4.0
		manhole_t.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(mp.x, 0.005, mp.z)))
	lamp_head_t.append(Transform3D(b, p + Vector3(0, 7.0, 0) + toward * 0.9))
	Mat.add_box_collider(self, Vector3(0.25, 7.0, 0.25), p + Vector3(0, 3.5, 0))
	if light:
		var l := OmniLight3D.new()
		l.position = p + Vector3(0, 6.6, 0) + toward * 1.2
		l.omni_range = 16.0
		l.light_energy = 0.0
		l.light_color = Color(1.0, 0.82, 0.55)
		add_child(l)
		lamp_lights.append(l)

# ---------------------------------------------------------------- perimeter / landmarks
func _perimeter() -> void:
	# v0.12: invisible walls at the edge of the whole city (the core no longer has walls; its roads
	# run on into the outer districts, see outer_city.gd)
	var LX := OuterCity.LX + 12.0
	var LZ := OuterCity.LZ + 12.0
	Mat.add_box_collider(self, Vector3(2, 60, LZ * 2 + 4), Vector3(LX + 1, 30, 0))
	Mat.add_box_collider(self, Vector3(2, 60, LZ * 2 + 4), Vector3(-LX - 1, 30, 0))
	Mat.add_box_collider(self, Vector3(LX * 2 + 4, 60, 2), Vector3(0, 30, LZ + 1))
	Mat.add_box_collider(self, Vector3(LX * 2 + 4, 60, 2), Vector3(0, 30, -LZ - 1))
	# distant skyline silhouettes (one draw call)
	for i in 260:
		var ang := rng.randf() * TAU
		var dist := rng.randf_range(470.0, 900.0)
		var p := Vector3(cos(ang) * dist, 0, sin(ang) * dist)
		if p.z < -280.0:
			continue
		var h := rng.randf_range(8.0, 45.0)
		var w := rng.randf_range(10.0, 26.0)
		sil_t.append(Transform3D(Basis(Vector3.UP, rng.randf() * PI).scaled(Vector3(w, h, w * rng.randf_range(0.6, 1.2))), p + Vector3(0, h / 2.0, 0)))
		sil_c.append(Color(0.62, 0.6, 0.58).lerp(Color(0.8, 0.76, 0.7), rng.randf()))

func _landmarks() -> void:
	# Alborz mountains to the north. v0.11: eroded heightfield (asset_tools/terrain/build_alborz.py:
	# ridged noise + hydraulic droplet erosion, vertex colours by slope/height); cones as fallback
	var alb: Node3D = null if Graphics.safe_mode else AssetHook.instance("building", "alborz")
	if alb != null:
		alb.position = Vector3(0, -6.0, -650.0)     # v0.12: pushed north behind the bigger city
		alb.set_meta("far", true)
		add_child(alb)
		for mi in alb.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rock := Mat.col(Color(0.45, 0.4, 0.36), 1.0)
	var snow := Mat.col(Color(0.95, 0.96, 1.0), 0.8)
	for i in (0 if alb != null else 14):
		var x := -900.0 + i * 135.0 + rng.randf_range(-40, 40)
		var h := rng.randf_range(260.0, 520.0)
		var r := rng.randf_range(260.0, 380.0)
		var z := -1100.0 + rng.randf_range(-120, 80)
		var m := Mat.cyl(self, 0.0, r, h, Vector3(x, h / 2.0 - 5.0, z), rock, 7)
		m.rotation.y = rng.randf() * TAU
		var sh := h * 0.28
		var cap := Mat.cyl(self, 0.0, r * 0.28 * 1.02, sh, Vector3(x, h - sh / 2.0 - 5.0 + 0.5, z), snow, 7)
		cap.rotation.y = m.rotation.y
	# Milad tower (north-west)
	var c := Mat.col(Color(0.75, 0.76, 0.78), 0.5, 0.3)
	var mp := Vector3(-470, 0, -150)
	var milad := Node3D.new()
	milad.name = "Milad"
	milad.set_meta("far", true)
	add_child(milad)
	Mat.cyl(milad, 4.0, 9.0, 300, mp + Vector3(0, 150, 0), c, 12)
	Mat.cyl(milad, 22.0, 18.0, 30, mp + Vector3(0, 255, 0), Mat.col(Color(0.35, 0.4, 0.5), 0.3, 0.6), 16)
	Mat.sphere(milad, 23.0, mp + Vector3(0, 268, 0), c, Vector3(1, 0.4, 1), 16)
	Mat.cyl(milad, 0.5, 2.5, 110, mp + Vector3(0, 335, 0), c, 8)

# ---------------------------------------------------------------- v3: dead-end alley (gun seller)
## A narrow dead-end alley off Chenar street (x = -30). The browser version's tip says the gun
## seller hides here. Range targets at the end let the player practise without hurting anyone.
func _alley() -> void:
	# flanking buildings on the street (fill the gap the reservation left)
	_generic(Vector3(-39.0, SLAB, -36.5), PI / 2, 4.8, 12.0, 4)
	_generic(Vector3(-39.0, SLAB, -26.5), PI / 2, 6.8, 12.0, 6)
	var wall := Mat.tex("grey_plaster", Color(0.78, 0.74, 0.68), 3.0)
	var brick := Mat.tex("brick_4", Color(0.85, 0.72, 0.62), 2.5)
	# side walls beyond the flankers + end wall
	Mat.box(self, Vector3(7.5, 7.0, 0.4), Vector3(-54.75, 3.5 + SLAB, -34.2), brick, true)
	Mat.box(self, Vector3(7.5, 7.0, 0.4), Vector3(-54.75, 3.5 + SLAB, -29.8), brick, true)
	Mat.box(self, Vector3(0.4, 7.0, 4.8), Vector3(-58.7, 3.5 + SLAB, -32.0), wall, true)
	# alley floor: cracked concrete + a puddle
	Mat.box(self, Vector3(19.5, 0.02, 4.0), Vector3(-48.6, SLAB + 0.01, -32.0), Mat.tex("concrete_floor_02", Color(0.6, 0.6, 0.6), 2.0, 0.9))
	Mat.box(self, Vector3(1.6, 0.012, 1.0), Vector3(-47.0, SLAB + 0.025, -31.4), Mat.col(Color(0.15, 0.18, 0.22, 0.85), 0.05, 0.4))
	# dumpster, crates, broken cooler
	Mat.box(self, Vector3(1.8, 1.2, 1.0), Vector3(-44.0, SLAB + 0.6, -33.3), Mat.col(Color(0.15, 0.35, 0.2), 0.7, 0.4), true)
	Mat.box(self, Vector3(1.9, 0.08, 1.1), Vector3(-44.0, SLAB + 1.24, -33.3), Mat.col(Color(0.1, 0.25, 0.15), 0.7, 0.4))
	Mat.box(self, Vector3(0.7, 0.7, 0.7), Vector3(-50.5, SLAB + 0.35, -33.5), Mat.tex("wood_floor", Color(0.5, 0.38, 0.25), 1.0), true)
	Mat.box(self, Vector3(1.0, 1.1, 0.6), Vector3(-41.2, SLAB + 0.55, -30.5), Mat.col(Color(0.75, 0.75, 0.72), 0.6, 0.3), true)
	# graffiti + "dead end" sign
	Mat.label3d(self, "بن‌بست", Vector3(-38.2, 2.6 + SLAB, -29.65), 40, Color.WHITE, PI / 2, 4)
	Mat.box(self, Vector3(0.05, 0.5, 0.7), Vector3(-38.25, 2.6 + SLAB, -29.65), Mat.col(Color(0.1, 0.3, 0.7), 0.4))
	Mat.label3d(self, "عشق یعنی تهران", Vector3(-53.0, 2.4 + SLAB, -34.0 + 0.21), 70, Color(0.9, 0.3, 0.6), 0, 0)
	Mat.label3d(self, "کوچه ۱۴", Vector3(-55.0, 3.4 + SLAB, -29.8 - 0.21), 56, Color(0.95, 0.85, 0.3), PI, 0)
	# one weak lamp
	var l := OmniLight3D.new()
	l.position = Vector3(-49.0, 4.5 + SLAB, -32.0)
	l.omni_range = 9.0
	l.light_energy = 0.0
	l.light_color = Color(1.0, 0.7, 0.4)
	add_child(l)
	lamp_lights.append(l)
	# gun seller stall (south wall) + practice targets at the end wall
	props.append(Prop.create("gun_dealer", self, Vector3(-48.5, SLAB, -30.9), PI))
	for i in 3:
		props.append(Prop.create("target", self, Vector3(-58.0, SLAB, -33.2 + i * 1.2), PI / 2))
	props.append(Prop.create("atm", self, Vector3(-38.4, SLAB, -24.0), PI / 2))
	points["alley"] = Vector3(-40.0, SLAB, -32.0)
	points["gun_dealer"] = Vector3(-48.5, SLAB, -32.2)
	var zone := Area3D.new()
	zone.collision_layer = 0
	zone.collision_mask = 2
	var zc := CollisionShape3D.new()
	var zb := BoxShape3D.new()
	zb.size = Vector3(19.0, 4.0, 3.6)
	zc.shape = zb
	zone.add_child(zc)
	zone.position = Vector3(-48.6, 2.0, -32.0)
	zone.set_meta("building", "alley")
	zone.set_meta("title", "کوچه بن‌بست")
	add_child(zone)
	interactables.append(zone)

# ---------------------------------------------------------------- v3: Laleh park
func _park() -> void:
	var r := Rect2(35, 65, 50, 30)
	var c := Vector3(r.position.x + r.size.x / 2.0, SLAB, r.position.y + r.size.y / 2.0)
	Mat.box(self, Vector3(r.size.x - 2.0, 0.05, r.size.y - 2.0), c + Vector3(0, 0.025, 0), Mat.col(Color(0.27, 0.48, 0.2), 1.0))
	var path := Mat.tex("rectangular_paving", Color(0.9, 0.82, 0.7), 2.0, 0.8)
	Mat.box(self, Vector3(r.size.x - 2.0, 0.06, 3.0), c + Vector3(0, 0.03, 0), path)
	Mat.box(self, Vector3(3.0, 0.06, r.size.y - 2.0), c + Vector3(0, 0.03, 0), path)
	# fountain (pool + jets)
	Mat.cyl(self, 4.0, 4.2, 0.6, c + Vector3(0, 0.3, 0), Mat.tex("marble_01", Color(0.9, 0.9, 0.88), 2.0, 0.4), 28)
	Mat.cyl(self, 3.7, 3.7, 0.05, c + Vector3(0, 0.58, 0), Mat.col(Color(0.2, 0.5, 0.65, 0.85), 0.05, 0.3), 28)
	Mat.cyl(self, 0.4, 0.6, 1.6, c + Vector3(0, 0.8, 0), Mat.tex("blue_floor_tiles_01", Color(0.35, 0.8, 0.85), 1.0, 0.3), 12)
	Mat.add_box_collider(self, Vector3(8.0, 0.6, 8.0), c + Vector3(0, 0.3, 0))
	var jets := CPUParticles3D.new()
	jets.amount = 40
	jets.lifetime = 1.1
	jets.direction = Vector3(0, 1, 0)
	jets.spread = 18.0
	jets.initial_velocity_min = 3.0
	jets.initial_velocity_max = 3.8
	var dm := SphereMesh.new()
	dm.radius = 0.05
	dm.height = 0.1
	dm.radial_segments = 6
	dm.rings = 3
	jets.mesh = dm
	jets.material_override = Mat.col(Color(0.8, 0.92, 1.0, 0.6), 0.1)
	jets.position = c + Vector3(0, 1.6, 0)
	jets.set_meta("dynamic", true)
	add_child(jets)
	# trees, benches, low fence, gate sign
	for i in 28:
		var tp := Vector3(rng.randf_range(r.position.x + 3, r.end.x - 3), SLAB, rng.randf_range(r.position.y + 3, r.end.y - 3))
		if abs(tp.x - c.x) < 3.5 or abs(tp.z - c.z) < 3.5 or tp.distance_to(c) < 6.5:
			continue
		_tree(tp)
	var wood := Mat.tex("wood_floor", Color(0.6, 0.4, 0.25), 1.0)
	for b in [[-9, -2.4, 0.0], [9, -2.4, 0.0], [-9, 2.4, PI], [9, 2.4, PI], [-2.4, 8, PI / 2], [2.4, -8, -PI / 2]]:
		var bn := Node3D.new()
		bn.position = c + Vector3(b[0], 0, b[1])
		bn.rotation.y = b[2]
		add_child(bn)
		Mat.box(bn, Vector3(2.0, 0.08, 0.5), Vector3(0, 0.48, 0), wood)
		Mat.box(bn, Vector3(2.0, 0.45, 0.06), Vector3(0, 0.78, -0.24), wood)
		Mat.box(bn, Vector3(0.08, 0.46, 0.45), Vector3(-0.9, 0.23, 0), Mat.col(Color(0.2, 0.2, 0.2), 0.5, 0.7))
		Mat.box(bn, Vector3(0.08, 0.46, 0.45), Vector3(0.9, 0.23, 0), Mat.col(Color(0.2, 0.2, 0.2), 0.5, 0.7))
	var fence := Mat.col(Color(0.15, 0.3, 0.2), 0.5, 0.6)
	var fl: float = r.size.x / 2.0 - 4.0
	for sx in [-1.0, 1.0]:
		Mat.box(self, Vector3(fl, 0.8, 0.08), Vector3(c.x + sx * (3.0 + fl / 2.0), SLAB + 0.4, r.position.y + 1.0), fence)
	Mat.label3d(self, "بوستان لاله", Vector3(c.x, SLAB + 3.0, r.position.y + 0.8), 90, Color("#FDE9B5"), PI, 6)
	Mat.box(self, Vector3(5.0, 1.2, 0.2), Vector3(c.x, SLAB + 3.0, r.position.y + 0.95), Mat.col(Color(0.15, 0.4, 0.25), 0.6))
	for sx in [-2.6, 2.6]:
		Mat.box(self, Vector3(0.3, 3.6, 0.3), Vector3(c.x + sx, SLAB + 1.8, r.position.y + 0.95), Mat.col(Color(0.85, 0.82, 0.75), 0.7), true)
	# swings
	var steel := Mat.col(Color(0.8, 0.3, 0.15), 0.5, 0.6)
	var sp := c + Vector3(15, 0, 8)
	for sx in [-1.6, 1.6]:
		Mat.box(self, Vector3(0.1, 2.4, 0.1), sp + Vector3(sx, 1.2, 0), steel)
	Mat.box(self, Vector3(3.3, 0.1, 0.1), sp + Vector3(0, 2.4, 0), steel)
	for sx in [-0.7, 0.7]:
		Mat.box(self, Vector3(0.5, 0.05, 0.25), sp + Vector3(sx, 0.55, 0), Mat.col(Color(0.2, 0.3, 0.7), 0.5))
	points["park"] = c + Vector3(0, 0, -9)

# ---------------------------------------------------------------- v3: jub (water channels) along the streets
func _jub() -> void:
	# avenue: both sides, 0.75 m from the kerb, broken at the side-street mouths
	for xr in XROADS:
		var z0: float = xr[0]
		var half: float = xr[1] / 2.0
		for side in [-1.0, 1.0]:
			var z: float = z0 + side * (half + 0.75)
			var x := -LIMX + 1.0
			while x < LIMX - 1.0:
				var near := false
				for zr in ZROADS:
					if abs(x + 1.5 - zr[0]) < zr[1] / 2.0 + 1.6:
						near = true
				if not near:
					_jub_seg(Vector3(x + 1.5, SLAB, z), true)
				x += 3.0
	for zr in ZROADS:
		var x0: float = zr[0]
		var halfx: float = zr[1] / 2.0
		for side in [-1.0, 1.0]:
			var xx: float = x0 + side * (halfx + 0.75)
			var zz := -LIMZ + 1.0
			while zz < LIMZ - 1.0:
				var near2 := false
				for xr in XROADS:
					if abs(zz + 1.5 - xr[0]) < xr[1] / 2.0 + 1.6:
						near2 = true
				if not near2:
					_jub_seg(Vector3(xx, SLAB, zz + 1.5), false)
				zz += 3.0

func _jub_seg(p: Vector3, along_x: bool) -> void:
	var b := Basis() if along_x else Basis(Vector3.UP, PI / 2)
	jub_w.append(Transform3D(b, p + Vector3(0, 0.004, 0)))
	jub_e.append(Transform3D(b, p + b * Vector3(0, 0.04, 0.33)))
	jub_e.append(Transform3D(b, p + b * Vector3(0, 0.04, -0.33)))

# ---------------------------------------------------------------- v3: kiosks, ATMs, street-name plates, bus stop poles
const STREET_X := {-90.0: "خیابان فلسطین", -30.0: "خیابان چنار", 30.0: "خیابان بهار", 90.0: "خیابان سهروردی"}
const STREET_Z := {-60.0: "کوچه یاس", 0.0: "خیابان ولیعصر", 60.0: "کوچه نسترن"}

func _street_furniture() -> void:
	props.append(Prop.create("kiosk", self, Vector3(20.0, SLAB, 9.25), PI))
	props.append(Prop.create("kiosk", self, Vector3(-16.0, SLAB, -9.25), 0.0))
	props.append(Prop.create("atm", self, Vector3(-40.0, SLAB, 10.0), PI))
	props.append(Prop.create("atm", self, Vector3(16.0, SLAB, -9.8), 0.0))
	# v0.4 pacing: something usable roughly every 50-60 m, not just around the centre
	for d in [["kiosk", Vector3(-62.0, SLAB, -51.7), PI], ["atm", Vector3(62.0, SLAB, -51.7), PI],
			["kiosk", Vector3(62.0, SLAB, 51.7), 0.0], ["atm", Vector3(-62.0, SLAB, 51.7), 0.0],
			["kiosk", Vector3(78.0, SLAB, -9.25), 0.0], ["atm", Vector3(-84.0, SLAB, 10.0), PI]]:
		var spot: Vector3 = d[1]
		if not _is_reserved(Rect2(spot.x - 1.5, spot.z - 1.5, 3.0, 3.0)):
			props.append(Prop.create(d[0], self, spot, d[2]))
	var plate := Mat.col(Color(0.06, 0.25, 0.6), 0.4, 0.1)
	var pole := Mat.col(Color(0.35, 0.36, 0.38), 0.4, 0.7)
	for zr in ZROADS:
		for xr in XROADS:
			var cx: float = zr[0] + zr[1] / 2.0 + 1.2
			var cz: float = xr[0] + xr[1] / 2.0 + 1.2
			var pp := Vector3(cx, SLAB, cz)
			Mat.box(self, Vector3(0.08, 3.0, 0.08), pp + Vector3(0, 1.5, 0), pole)
			# plate along x names the z-road, plate along z names the x-road
			Mat.box(self, Vector3(1.9, 0.42, 0.04), pp + Vector3(-0.95, 2.85, 0), plate)
			Mat.label3d(self, STREET_Z.get(xr[0], "خیابان"), pp + Vector3(-0.95, 2.85, 0.025), 26, Color.WHITE, 0, 0)
			Mat.label3d(self, STREET_Z.get(xr[0], "خیابان"), pp + Vector3(-0.95, 2.85, -0.025), 26, Color.WHITE, PI, 0)
			Mat.box(self, Vector3(0.04, 0.42, 1.9), pp + Vector3(0, 2.4, -0.95), plate)
			Mat.label3d(self, STREET_X.get(zr[0], "خیابان"), pp + Vector3(0.025, 2.4, -0.95), 26, Color.WHITE, PI / 2, 0)
			Mat.label3d(self, STREET_X.get(zr[0], "خیابان"), pp + Vector3(-0.025, 2.4, -0.95), 26, Color.WHITE, -PI / 2, 0)

# ---------------------------------------------------------------- v0.15: street detail
## Tehran kerbs painted yellow and black, concrete power poles with sagging wires and transformers,
## steel bollards on every corner. All batched (chunked MultiMeshes) so they cost a few draw calls.
func _street_detail() -> void:
	# 1) painted kerbs: 1 m stripes on top of every kerb stone
	var kt := []
	var kc := []
	var yel := Color(0.93, 0.74, 0.12)
	var blk := Color(0.09, 0.09, 0.09)
	for r: Rect2 in _block_ranges():
		for e in [[r.position, Vector2(1, 0), r.size.x], [Vector2(r.position.x, r.end.y), Vector2(1, 0), r.size.x],
				[r.position, Vector2(0, 1), r.size.y], [Vector2(r.end.x, r.position.y), Vector2(0, 1), r.size.y]]:
			var start: Vector2 = e[0]
			var dir: Vector2 = e[1]
			var n := int(floor(float(e[2])))
			var inward := Vector2(0.15, 0.0) if dir.y != 0.0 else Vector2(0.0, 0.15)
			if start.x > r.position.x + 1.0 or start.y > r.position.y + 1.0:
				inward = -inward
			for i in n:
				var c2 := start + dir * (i + 0.5) + inward
				var b := Basis() if dir.x != 0.0 else Basis(Vector3.UP, PI / 2)
				kt.append(Transform3D(b, Vector3(c2.x, SLAB + 0.027, c2.y)))
				kc.append(yel if i % 2 == 0 else blk)
	Mat.multibox_chunked(self, Vector3(0.98, 0.012, 0.31), kt, kc, Mat.col(Color.WHITE, 0.75), 48.0, 140.0, false)
	# 2) power poles every ~36 m on the building side of the avenue and the side streets, wired up
	var lines := []      # each: Array of pole tops in order
	for side in [-1.0, 1.0]:
		var run := []
		var x := -112.0
		while x < 118.0:
			var skip := false
			for zr in ZROADS:
				if abs(x - zr[0]) < 9.0:
					skip = true
			if side > 0 and x > 97.0:
				skip = true
			if not skip:
				run.append(Vector3(x, SLAB, side * 8.65))
			elif run.size() > 0:
				lines.append(run)
				run = []
			x += 36.0 if not skip else 6.0
		if run.size() > 0:
			lines.append(run)
	for zr in ZROADS:
		var side2 := 1.0 if int(zr[0]) % 60 == 0 else -1.0
		var run2 := []
		var z := -84.0
		while z < 86.0:
			var near := false
			for xr in XROADS:
				if abs(z - xr[0]) < 10.0:
					near = true
			if not near:
				run2.append(Vector3(zr[0] + side2 * 6.9, SLAB, z))
			elif run2.size() > 0:
				lines.append(run2)
				run2 = []
			z += 30.0 if not near else 5.0
		if run2.size() > 0:
			lines.append(run2)
	var pole_t := []
	var arm_t := []
	var drum_t := []
	var wire_t := []
	var bolt_t := []
	var pn := 0
	const PH := 8.6
	for ln: Array in lines:
		for i in ln.size():
			var p: Vector3 = ln[i]
			if _is_reserved(Rect2(p.x - 0.4, p.z - 0.4, 0.8, 0.8)):
				continue
			var along := Vector3(1, 0, 0)
			if ln.size() > 1:
				along = ((ln[min(i + 1, ln.size() - 1)] as Vector3) - (ln[max(i - 1, 0)] as Vector3)).normalized()
			var ab := Basis(Vector3.UP, atan2(along.x, along.z) + PI / 2)
			pole_t.append(Transform3D(Basis(), p + Vector3(0, PH / 2.0, 0)))
			arm_t.append(Transform3D(ab, p + Vector3(0, PH - 0.35, 0)))
			Mat.add_box_collider(self, Vector3(0.3, PH, 0.3), p + Vector3(0, PH / 2.0, 0))
			pn += 1
			if pn % 3 == 1:
				drum_t.append(Transform3D(Basis(), p + Vector3(0, PH - 2.2, 0) + ab.z * 0.0 + ab.x * 0.0 + Vector3(0.0, 0, 0) + (Vector3(-along.z, 0, along.x) * 0.38)))
			# three wires to the next pole, sagging 0.5 m
			if i + 1 < ln.size():
				var q: Vector3 = ln[i + 1]
				var perp := Vector3(-along.z, 0, along.x)
				for wi in 3:
					var off := perp * (float(wi) - 1.0) * 0.55 + Vector3(0, PH - 0.28, 0)
					var a3 := p + off
					var b3 := q + off
					var segs := 8
					var prev := a3
					for sgi in range(1, segs + 1):
						var tt := float(sgi) / segs
						var cur := a3.lerp(b3, tt) - Vector3(0, 0.55 * 4.0 * tt * (1.0 - tt), 0)
						var d := cur - prev
						var len := d.length()
						var bb := Basis.looking_at(d / len, Vector3.UP) * Basis.from_scale(Vector3(1, 1, len))
						wire_t.append(Transform3D(bb, (prev + cur) / 2.0))
						prev = cur
	var pm := CylinderMesh.new()
	pm.top_radius = 0.09
	pm.bottom_radius = 0.16
	pm.height = PH
	pm.radial_segments = 10
	Mat.multimesh_chunked(self, pm, pole_t, [], Mat.tex("concrete_floor_02", Color(0.78, 0.77, 0.74), 1.0, 0.9), 48.0, 220.0)
	Mat.multibox_chunked(self, Vector3(1.6, 0.1, 0.1), arm_t, [], Mat.col(Color(0.3, 0.3, 0.32), 0.5, 0.6), 48.0, 160.0)
	var dm := CylinderMesh.new()
	dm.top_radius = 0.28
	dm.bottom_radius = 0.28
	dm.height = 0.8
	dm.radial_segments = 12
	Mat.multimesh_chunked(self, dm, drum_t, [], Mat.col(Color(0.45, 0.48, 0.46), 0.45, 0.6), 48.0, 160.0)
	Mat.multibox_chunked(self, Vector3(0.022, 0.022, 1.0), wire_t, [], Mat.col(Color(0.05, 0.05, 0.05), 0.6), 48.0, 180.0, false)
	# 3) bollards on every block corner, 3 along each edge
	for r: Rect2 in _block_ranges():
		for cn in [[r.position, 1.0, 1.0], [Vector2(r.end.x, r.position.y), -1.0, 1.0], [Vector2(r.position.x, r.end.y), 1.0, -1.0], [r.end, -1.0, -1.0]]:
			var c0: Vector2 = cn[0]
			for k in range(1, 4):
				for pt in [c0 + Vector2(cn[1] * (0.45 + k * 1.3), cn[2] * 0.5), c0 + Vector2(cn[1] * 0.5, cn[2] * (0.45 + k * 1.3))]:
					if not _is_reserved(Rect2(pt.x - 0.2, pt.y - 0.2, 0.4, 0.4)):
						bolt_t.append(Transform3D(Basis(), Vector3(pt.x, SLAB + 0.45, pt.y)))
	var bm2 := CylinderMesh.new()
	bm2.top_radius = 0.065
	bm2.bottom_radius = 0.075
	bm2.height = 0.9
	bm2.radial_segments = 10
	Mat.multimesh_chunked(self, bm2, bolt_t, [], Mat.col(Color(0.18, 0.19, 0.2), 0.35, 0.8), 48.0, 90.0)
	print("[city] street detail: kerb stripes %d, poles %d, wire segs %d, bollards %d" % [kt.size(), pole_t.size(), wire_t.size(), bolt_t.size()])

# ---------------------------------------------------------------- v3: traffic lights (one shared phase)
func _traffic_lights() -> void:
	for zr in ZROADS:
		for xr in XROADS:
			xings.append(Vector3(zr[0], 0, xr[0]))
	for k in ["x_r", "x_y", "x_g", "z_r", "z_y", "z_g"]:
		light_lamps[k] = []
		var col: Color = {"r": Color(1, 0.12, 0.08), "y": Color(1, 0.75, 0.1), "g": Color(0.15, 1, 0.35)}[k.substr(2, 1)]
		var m := StandardMaterial3D.new()
		m.albedo_color = col.darkened(0.6)
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = 0.1
		light_mats[k] = m
	var pole := Mat.col(Color(0.2, 0.21, 0.22), 0.4, 0.7)
	var housing := Mat.col(Color(0.08, 0.08, 0.08), 0.5, 0.3)
	for xi in xings:
		var hw := 0.0
		var hz := 0.0
		for zr in ZROADS:
			if abs(zr[0] - xi.x) < 0.1:
				hw = zr[1] / 2.0
		for xr in XROADS:
			if abs(xr[0] - xi.z) < 0.1:
				hz = xr[1] / 2.0
		# two poles on opposite corners, each with a head for each axis
		for corner in [Vector3(-1, 0, -1), Vector3(1, 0, 1)]:
			var pp := Vector3(xi.x + corner.x * (hw + 1.0), SLAB, xi.z + corner.z * (hz + 1.0))
			Mat.box(self, Vector3(0.14, 3.6, 0.14), pp + Vector3(0, 1.8, 0), pole)
			Mat.add_box_collider(self, Vector3(0.2, 3.6, 0.2), pp + Vector3(0, 1.8, 0))
			# head facing traffic that moves along x (seen from -corner.x side)
			var hx := pp + Vector3(0, 3.0, 0)
			Mat.box(self, Vector3(0.22, 0.75, 0.3), hx, housing)
			for i in 3:
				var key: String = "x_" + ["r", "y", "g"][i]
				light_lamps[key].append(Transform3D(Basis(), hx + Vector3(-corner.x * 0.12, 0.24 - i * 0.24, 0)))
			var hz3 := pp + Vector3(0, 2.1, 0)
			Mat.box(self, Vector3(0.3, 0.75, 0.22), hz3, housing)
			for i in 3:
				var key2: String = "z_" + ["r", "y", "g"][i]
				light_lamps[key2].append(Transform3D(Basis(), hz3 + Vector3(0, 0.24 - i * 0.24, -corner.z * 0.12)))
		# zebra crossings on the side streets too
		if hz < 6.0:
			for side in [-1.0, 1.0]:
				for i in 5:
					zebra_t.append(Transform3D(Basis(), Vector3(xi.x + side * (hw + 2.2), 0.013, xi.z - 4.0 + i * 2.0)))

var mosque_doors: Array = []
var mosque_root: Node3D
var mosque_open := 0.0

func _process(delta: float) -> void:
	light_t = fmod(light_t + delta, LIGHT_CYCLE)
	# mosque doors swing open when someone walks up to the portal, and close behind them
	if mosque_root and mosque_doors.size() == 2 and mosque_doors[0] != null:
		var cam := get_viewport().get_camera_3d()
		var want := 0.0
		if cam:
			var lp := mosque_root.to_local(cam.global_position)
			if abs(lp.x) < 6.0 and lp.z < 9.0 and lp.z > -18.0:
				want = 1.0
		mosque_open = move_toward(mosque_open, want, delta * 1.2)
		var e := ease(mosque_open, -2.0)
		(mosque_doors[0] as Node3D).rotation.y = 1.4 * e
		(mosque_doors[1] as Node3D).rotation.y = -1.4 * e
	if light_mats.is_empty():
		return
	var ph := light_state()
	for ax in ["x", "z"]:
		var st: String = ph[ax]
		for c in ["r", "y", "g"]:
			(light_mats[ax + "_" + c] as StandardMaterial3D).emission_energy_multiplier = 3.0 if st == c else 0.08

## {"x": "g"|"y"|"r", "z": ...} for the shared signal phase.
func light_state() -> Dictionary:
	var t := light_t
	if t < 10.0:
		return {"x": "g", "z": "r"}
	if t < 12.0:
		return {"x": "y", "z": "r"}
	if t < 22.0:
		return {"x": "r", "z": "g"}
	return {"x": "r", "z": "y"}

## AI traffic asks: may I keep going toward the next intersection?
func light_green_for(pos: Vector3, fwd: Vector3) -> bool:
	var ax := "x" if abs(fwd.x) > abs(fwd.z) else "z"
	if light_state()[ax] == "g":
		return true
	for xi in xings:
		var d: Vector3 = xi - pos
		d.y = 0
		var along := d.dot(fwd)
		if along > 7.0 and along < 15.0 and (d - fwd * along).length() < 9.0:
			return false
	return true

# ---------------------------------------------------------------- v3: hostel kitchen + lounge
func _hostel_home(n: Node3D, W: float, D: float) -> void:
	var xl := -W / 2.0 + 0.3
	var zb := -D + 0.3
	var top := Mat.tex("marble_01", Color(0.85, 0.85, 0.82), 1.0, 0.3)
	var cab := Mat.col(Color(0.92, 0.9, 0.85), 0.6)
	var wood := Mat.tex("wood_floor", Color(0.4, 0.28, 0.18), 1.0)
	# kitchen run on the left wall: fridge first (by the doorway), then a 2.4 m worktop
	var fr := Prop.create("fridge", n, Vector3(xl + 0.4, 0.0, -4.6), PI / 2)
	props.append(fr)
	var wz := -6.55
	Mat.box(n, Vector3(0.62, 0.88, 2.4), Vector3(xl + 0.33, 0.44, wz), cab, true)
	Mat.box(n, Vector3(0.66, 0.05, 2.44), Vector3(xl + 0.35, 0.905, wz), top)
	for k in 4:
		Mat.box(n, Vector3(0.02, 0.7, 0.56), Vector3(xl + 0.645, 0.45, wz - 0.9 + k * 0.6), Mat.col(Color(0.85, 0.83, 0.78), 0.5))
	Mat.box(n, Vector3(0.02, 0.7, 2.4), Vector3(xl + 0.01, 1.3, wz), Mat.tex("blue_floor_tiles_01", Color(0.9, 0.95, 1.0), 0.5, 0.3))
	Mat.box(n, Vector3(0.35, 0.7, 2.4), Vector3(xl + 0.18, 1.95, wz), cab, true)       # wall cabinets
	Mat.box(n, Vector3(0.4, 0.02, 0.5), Vector3(xl + 0.35, 0.935, wz + 0.55), Mat.col(Color(0.75, 0.77, 0.8), 0.2, 0.9))  # sink
	props.append(Prop.create("toaster", n, Vector3(xl + 0.38, 0.93, wz - 0.35), PI / 2))
	props.append(Prop.create("kettle", n, Vector3(xl + 0.38, 0.93, wz - 0.95), PI / 2))
	Mat.label3d(n, "آشپزخانه", Vector3(xl + 0.03, 2.55, wz + 1.6), 30, Color(0.25, 0.2, 0.15), PI / 2, 0)
	# dining table for two, in the middle of the kitchen area
	var tp := Vector3(-2.6, 0, -6.0)
	Mat.box(n, Vector3(1.2, 0.05, 0.8), tp + Vector3(0, 0.76, 0), wood, false)
	Mat.box(n, Vector3(0.08, 0.74, 0.08), tp + Vector3(0, 0.37, 0), wood)
	Mat.add_box_collider(n, Vector3(1.2, 0.8, 0.8), tp + Vector3(0, 0.4, 0))
	for sx in [-1.0, 1.0]:
		Mat.box(n, Vector3(0.42, 0.05, 0.42), tp + Vector3(0, 0.46, sx * 0.68), wood)
		Mat.box(n, Vector3(0.42, 0.5, 0.05), tp + Vector3(0, 0.72, sx * 0.88), wood)
	# living room at the back: TV on the back wall facing the sofa, coffee table between, rug under
	var tv := Prop.create("tv", n, Vector3(-3.3, 0.0, zb + 0.35), 0.0)
	props.append(tv)
	var con := Prop.create("console", n, Vector3(-2.75, 0.5, zb + 0.3), 0.0)
	con.link = tv
	props.append(con)
	props.append(Prop.create("sofa", n, Vector3(-3.3, 0.0, zb + 3.4), PI))
	Mat.box(n, Vector3(1.0, 0.4, 0.6), Vector3(-3.3, 0.2, zb + 2.0), wood, true)
	Mat.box(n, Vector3(3.4, 0.02, 2.4), Vector3(-3.3, 0.08, zb + 2.0), Mat.col(Color(0.55, 0.1, 0.12), 0.95))
	Mat.box(n, Vector3(3.0, 0.022, 2.0), Vector3(-3.3, 0.085, zb + 2.0), Mat.col(Color(0.12, 0.2, 0.38), 0.95))
	# v0.5: the hand-woven carpet bought in the bazaar is laid here (hidden until bought)
	var rug_m := StandardMaterial3D.new()
	var rug_t = load("res://assets/v3/buildings/bazaar_bz_carpet.png")
	if rug_t:
		rug_m.albedo_texture = rug_t
	rug_m.roughness = 0.95
	home_rug = Mat.box(n, Vector3(3.2, 0.02, 2.2), Vector3(-3.3, 0.1, zb + 2.0), rug_m)
	# v0.6: homework at the coffee table (only students see a use for it)
	var hw := Area3D.new()
	hw.collision_layer = 0
	hw.collision_mask = 2
	var hcs := CollisionShape3D.new()
	var hbs := BoxShape3D.new()
	hbs.size = Vector3(2.6, 2.0, 2.6)
	hcs.shape = hbs
	hw.add_child(hcs)
	hw.position = Vector3(-3.3, 1.0, zb + 2.0)
	hw.set_meta("shop", "homework")
	hw.set_meta("prompt", "انجام تکلیف")
	home_hw_zone = hw
	n.add_child(hw)
	interactables.append(hw)
	home_rug.name = "HomeRug"
	home_vase = Node3D.new()
	home_vase.name = "HomeVase"
	home_vase.position = Vector3(-3.3, 0.4, zb + 2.0)
	n.add_child(home_vase)
	Mat.cyl(home_vase, 0.07, 0.09, 0.22, Vector3(0, 0.11, 0), Mat.col(Color(0.15, 0.35, 0.55), 0.2, 0.3))
	Mat.sphere(home_vase, 0.17, Vector3(0, 0.33, 0), Mat.col(Color(0.9, 0.3, 0.45), 0.8), Vector3(1, 0.8, 1), 8)
	for k in 5:
		var a := TAU * k / 5.0
		Mat.sphere(home_vase, 0.06, Vector3(cos(a) * 0.12, 0.42, sin(a) * 0.12), Mat.col(Color(0.98, 0.85, 0.3), 0.7), Vector3.ONE, 6)
	refresh_home_rug()
	home_event_anchor = Node3D.new()
	home_event_anchor.name = "HomeEventAnchor"
	home_event_anchor.position = Vector3(-3.3, 0.4, zb + 2.0)
	n.add_child(home_event_anchor)
	# floor lamp + shelf
	Mat.cyl(n, 0.02, 0.02, 1.6, Vector3(xl + 0.4, 0.8, zb + 0.4), Mat.col(Color(0.2, 0.2, 0.2), 0.4, 0.7))
	Mat.cyl(n, 0.15, 0.25, 0.3, Vector3(xl + 0.4, 1.65, zb + 0.4), Mat.col(Color(1, 0.92, 0.75), 0.6, 0, Color(1, 0.85, 0.6), 1.0))
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(-3.3, 2.8, zb + 2.5)
	lamp.omni_range = 5.0
	lamp.light_energy = 0.8
	lamp.light_color = Color(1, 0.85, 0.65)
	n.add_child(lamp)

# ---------------------------------------------------------------- batches
var _bays_ok := -1
func _has_bays() -> bool:
	if _bays_ok < 0:
		Graphics.load_cfg()
		_bays_ok = 0 if Graphics.safe_mode else 1 if ResourceLoader.exists("res://assets/v3/buildings/facade_romi_win.glb") else 0
	return _bays_ok == 1

## One MultiMesh per bay GLB; keeps the GLB's own materials (no override).
## v0.16 interior mapping (shaders/interior.gdshader): rooms behind every window
var room_mats: Array = []
func _room_mat(mn: Vector3, mx: Vector3) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/interior.gdshader")
	m.set_shader_parameter("room_min", mn)
	m.set_shader_parameter("room_max", mx)
	room_mats.append(m)
	return m

var _last_day := -1.0
func set_daylight(df: float) -> void:
	if absf(df - _last_day) < 0.01:
		return
	_last_day = df
	for m in room_mats:
		(m as ShaderMaterial).set_shader_parameter("daylight", df)

func _flush_bays() -> void:
	var kit_room: ShaderMaterial = null if Graphics.safe_mode else _room_mat(Vector3(-1.5, 0.05, -3.8), Vector3(1.5, 3.0, -0.12))
	for k in bay_t:
		var arr: Array = bay_t[k]
		if arr.is_empty():
			continue
		var ps := load("res://assets/v3/buildings/%s.glb" % k) as PackedScene
		if ps == null:
			continue
		var inst := ps.instantiate()
		var mesh: Mesh = null
		for c in inst.find_children("*", "MeshInstance3D", true, false):
			mesh = (c as MeshInstance3D).mesh
			break
		inst.free()
		if mesh == null:
			continue
		if kit_room != null:
			mesh = mesh.duplicate()
			for si in mesh.get_surface_count():
				var sm := mesh.surface_get_material(si)
				if sm != null and sm.resource_name == "glass":
					mesh.surface_set_material(si, kit_room)
		# v0.16.2: not every window has a grille or a curtain: split the module into variants
		var variants := [mesh]
		var skip_sets := [["iron"], ["iron", "curt"]]
		var has_opt := false
		for si in mesh.get_surface_count():
			var smat := mesh.surface_get_material(si)
			if smat != null and smat.resource_name in ["iron", "curt"]:
				has_opt = true
		if has_opt:
			for sk in skip_sets:
				var vm := ArrayMesh.new()
				for si in mesh.get_surface_count():
					var smat2 := mesh.surface_get_material(si)
					if smat2 != null and smat2.resource_name in sk:
						continue
					vm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mesh.surface_get_arrays(si))
					vm.surface_set_material(vm.get_surface_count() - 1, smat2)
				variants.append(vm)
		var parts := []
		for vi in variants.size():
			parts.append([])
		for t in arr:
			var o: Vector3 = (t as Transform3D).origin
			var hv := fposmod(sin(o.x * 12.9898 + o.y * 78.233 + o.z * 37.719) * 43758.5453, 1.0)
			var vi2 := 0
			if variants.size() > 1:
				vi2 = 0 if hv < 0.3 else (1 if hv < 0.75 else 2)
			parts[vi2].append(t)
		# the building body already casts the shadow; skipping bay shadows halves their cost
		for vi in variants.size():
			var g := Mat.multimesh_chunked(self, variants[vi], parts[vi], [], null, 48.0, 150.0, false, false)
			g.name = "Bays_%s_%d" % [k, vi]

func _mm_from_glb(glb: String, arr: Array, shadows: bool, vis_end: float) -> void:
	if arr.is_empty():
		return
	var ps := load("res://assets/v3/buildings/%s.glb" % glb) as PackedScene
	if ps == null:
		return
	var inst := ps.instantiate()
	var mesh: Mesh = null
	for c in inst.find_children("*", "MeshInstance3D", true, false):
		mesh = (c as MeshInstance3D).mesh
		break
	inst.free()
	if mesh == null:
		return
	var g := Mat.multimesh_chunked(self, mesh, arr, [], null, 48.0, vis_end, shadows, false)
	g.name = "MM_" + glb

func _flush_batches() -> void:
	_flush_bays()
	var glass: Material = Mat.col(Color(0.12, 0.16, 0.2), 0.08, 0.7)
	if not Graphics.safe_mode:
		glass = _room_mat(Vector3(-1.5, -1.5, -3.5), Vector3(1.5, 1.45, 0.04))
		win_lit_t.clear()     # rooms light themselves at night
	Mat.multibox_chunked(self, Vector3(1.4, 1.7, 0.08), win_t, [], glass, 48.0, 170.0, false)
	var lit := Mat.multibox_chunked(self, Vector3(1.3, 1.6, 0.02), win_lit_t, [], Mat.col(Color(1, 0.85, 0.55), 0.8, 0, Color(1, 0.78, 0.45), 1.6), 48.0, 400.0, false)
	night_nodes.append(lit)
	Mat.multibox_chunked(self, Vector3(1.7, 0.12, 0.25), sill_t, [], Mat.col(Color(0.82, 0.8, 0.76), 0.8), 48.0, 120.0, false)
	Mat.multibox_chunked(self, Vector3(2.4, 0.18, 1.1), balc_t, [], Mat.col(Color(0.78, 0.76, 0.72), 0.8), 48.0, 160.0)
	Mat.multibox_chunked(self, Vector3(2.4, 0.9, 0.05), rail_t, [], Mat.col(Color(0.2, 0.22, 0.25), 0.4, 0.7), 48.0, 120.0, false)
	# v0.13: scanned Poly Haven air-conditioner (CC0, decimated in Blender) instead of a plain box
	if ResourceLoader.exists("res://assets/v3/buildings/ac_unit.glb"):
		_mm_from_glb("ac_unit", ac_t, false, 110.0)
	else:
		Mat.multibox_chunked(self, Vector3(0.8, 0.55, 0.4), ac_t, [], Mat.col(Color(0.9, 0.9, 0.88), 0.5, 0.2), 48.0, 110.0, false)
	# v0.13 street furniture (realism #53): bins, electric cabinets, manhole covers along every street
	_mm_from_glb("trash_can", bin_t, true, 90.0)
	_mm_from_glb("utility_box", ubox_t, true, 100.0)
	_mm_from_glb("manhole", manhole_t, false, 70.0)
	# v0.16 facade life
	var pipe := CylinderMesh.new()
	pipe.top_radius = 0.035
	pipe.bottom_radius = 0.035
	pipe.height = 1.0
	pipe.radial_segments = 6
	var yellow := Mat.col(Color(0.95, 0.75, 0.08), 0.45, 0.2)
	Mat.multimesh_chunked(self, pipe, gas_t, [], yellow, 48.0, 110.0, false)
	Mat.multimesh_chunked(self, pipe, gasb_t, [], yellow, 48.0, 80.0, false)
	var dpipe := CylinderMesh.new()
	dpipe.top_radius = 0.05
	dpipe.bottom_radius = 0.05
	dpipe.height = 1.0
	dpipe.radial_segments = 6
	Mat.multimesh_chunked(self, dpipe, down_t, [], Mat.col(Color(0.55, 0.56, 0.58), 0.5, 0.5), 48.0, 110.0, false)
	Mat.multibox_chunked(self, Vector3(0.5, 0.65, 0.22), meter_t, [], Mat.col(Color(0.82, 0.82, 0.8), 0.4, 0.5), 48.0, 70.0, false)
	Mat.multibox_chunked(self, Vector3(1.15, 2.25, 0.1), door_t, [], Mat.tex("wood_floor", Color(0.6, 0.42, 0.3), 1.0, 0.6), 48.0, 90.0, false)
	Mat.multibox_chunked(self, Vector3(1.7, 0.1, 0.9), canopy_t, [], Mat.col(Color(0.3, 0.32, 0.34), 0.35, 0.7), 48.0, 90.0)
	Mat.multibox_chunked(self, Vector3(0.36, 0.16, 0.03), plate_t, [], Mat.col(Color(0.08, 0.25, 0.62), 0.4, 0.1), 48.0, 40.0, false)
	var tank := CylinderMesh.new()
	tank.top_radius = 0.55
	tank.bottom_radius = 0.55
	tank.height = 1.4
	tank.radial_segments = 10
	Mat.multimesh_chunked(self, tank, tank_t, [], Mat.col(Color(0.75, 0.78, 0.8), 0.4, 0.6), 48.0, 150.0, false)
	var chenar := not Graphics.safe_mode and ResourceLoader.exists("res://assets/v3/buildings/tree_chenar.glb")
	if chenar:
		for vi in 2:
			_mm_from_glb(["tree_chenar", "tree_chenar_b"][vi], tree_t[vi], true, 120.0)
		trunk_t.clear()
		leaf_t.clear()
		leaf_c.clear()
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.12
	trunk.bottom_radius = 0.2
	trunk.height = 3.2
	trunk.radial_segments = 7
	Mat.multimesh_chunked(self, trunk, trunk_t, [], Mat.col(Color(0.35, 0.27, 0.2), 0.95), 48.0, 170.0)
	var leaf := SphereMesh.new()
	leaf.radius = 1.0
	leaf.height = 2.0
	leaf.radial_segments = 8
	leaf.rings = 5
	Mat.multimesh_chunked(self, leaf, leaf_t, leaf_c, Mat.col(Color.WHITE, 0.9), 48.0, 170.0)
	var pole := CylinderMesh.new()
	pole.top_radius = 0.07
	pole.bottom_radius = 0.12
	pole.height = 7.0
	pole.radial_segments = 8
	Mat.multimesh_chunked(self, pole, lamp_pole_t, [], Mat.col(Color(0.25, 0.27, 0.28), 0.4, 0.7), 48.0, 220.0)
	var lamp_heads := Mat.multibox(self, Vector3(0.35, 0.15, 1.9), lamp_head_t, [], Mat.col(Color(0.9, 0.85, 0.7), 0.4, 0, Color(1, 0.85, 0.6), 0.2))
	lamp_heads.set_meta("lamp_heads", true)
	night_nodes.append(lamp_heads)
	night_nodes.append(Graphics.light_cones(self, lamp_head_t))     # v0.10 volumetric light
	Mat.multibox_chunked(self, Vector3(3.0, 0.02, 0.15), dash_t, [], Mat.col(Color(0.92, 0.92, 0.9), 0.7), 64.0, 200.0, false)
	Mat.multibox(self, Vector3(3.0, 0.02, 0.12), yellow_t, [], Mat.col(Color(0.95, 0.75, 0.1), 0.7))
	Mat.multibox(self, Vector3(4.0, 0.02, 1.0), zebra_t, [], Mat.col(Color(0.92, 0.92, 0.9), 0.7))
	var sil := BoxMesh.new()
	sil.size = Vector3.ONE
	Mat.multimesh(self, sil, sil_t, sil_c, Mat.col(Color.WHITE, 1.0))
	# v3 batches
	Mat.multibox(self, Vector3(3.0, 0.02, 0.5), jub_w, [], Mat.col(Color(0.16, 0.24, 0.27), 0.05, 0.3))
	Mat.multibox(self, Vector3(3.0, 0.1, 0.14), jub_e, [], Mat.col(Color(0.62, 0.6, 0.57), 0.9))
	Mat.multibox_chunked(self, Vector3(1.6, 1.9, 0.04), frame_t, [], Mat.col(Color(0.92, 0.9, 0.86), 0.7), 48.0, 120.0, false)
	if band_t.size() > 0:
		Mat.multibox_chunked(self, Vector3(1.0, 0.28, 0.16), band_t, band_c, Mat.col(Color.WHITE, 0.85), 48.0, 150.0, false)
	Mat.multibox_chunked(self, Vector3(0.35, 0.4, 0.3), plant_t, [], Mat.col(Color(0.22, 0.45, 0.18), 0.9), 48.0, 90.0, false)
	var dish := CylinderMesh.new()
	dish.top_radius = 0.45
	dish.bottom_radius = 0.05
	dish.height = 0.2
	dish.radial_segments = 10
	Mat.multimesh_chunked(self, dish, dish_t, [], Mat.col(Color(0.88, 0.88, 0.86), 0.4, 0.3), 48.0, 110.0, false)
	var lamp_m := SphereMesh.new()
	lamp_m.radius = 0.09
	lamp_m.height = 0.18
	lamp_m.radial_segments = 8
	lamp_m.rings = 4
	for k in light_lamps:
		if light_lamps[k].size() > 0:
			var mmi := Mat.multimesh(self, lamp_m, light_lamps[k], [], light_mats[k])
			mmi.material_override = light_mats[k]

func _make_loops() -> void:
	# sidewalk loops (pedestrians): rectangle 2 m inside each block edge
	for r: Rect2 in _block_ranges():
		var inner: Rect2 = r.grow(-2.0)
		if r.position.x <= -LIMX + 1 or r.end.x >= LIMX - 1 or r.position.y <= -LIMZ + 1 or r.end.y >= LIMZ - 1:
			continue
		sidewalk_loops.append([
			Vector3(inner.position.x, SLAB, inner.position.y), Vector3(inner.end.x, SLAB, inner.position.y),
			Vector3(inner.end.x, SLAB, inner.end.y), Vector3(inner.position.x, SLAB, inner.end.y)])
	# traffic loops (right-hand traffic, right turns around block groups)
	traffic_loops.append(_loop(-90, 30, 0, 60))
	traffic_loops.append(_loop(-30, 90, -60, 0))
	traffic_loops.append(_loop(-90, 90, -60, 60))
	# v0.12 outer districts: two big loops on the new roads
	traffic_loops.append(_loop(-190, 190, -160, 160))
	traffic_loops.append(_loop(-310, 130, -100, 220))

func _off(road_z: float) -> float:
	return 1.9 if abs(road_z) < 0.1 else 2.5

## Lanes on the side of each road nearest the enclosed block(s).
func _loop(xl: float, xr: float, zt: float, zb: float) -> Array:
	return [
		Vector3(xl + 2.5, 0, zt + _off(zt)), Vector3(xr - 2.5, 0, zt + _off(zt)),
		Vector3(xr - 2.5, 0, zb - _off(zb)), Vector3(xl + 2.5, 0, zb - _off(zb))]
