extends Node3D
## Game orchestrator: world, day/night, interactions, shops, driving school,
## Snap job, sleeping/hospital, tutorial, autosave.

var env: Environment
var sun: DirectionalLight3D
var city: City
var npcs: NPCs
var jobs: Jobs
var player: Player
var hud: HUD
var cars: Array = []
var school_car: Car
var current_zone: Area3D = null
var current_building := ""
var map_markers := {}
var target_pos = null
var target_beam: MeshInstance3D
var target_mat: StandardMaterial3D
var transactions: Array = []
var snap_online := false
var snap_job := {}           # {stage, pickup, dest, passenger, fare}
var snap_job_text := ""
var snap_wait := 0.0
var pickup_points: Array = []
var exam := {}               # practical exam state
var quiz := {}
var _autosave_t := 0.0
var _env_t := 0.0
var _no_license_warned := false
var _cam_toggles := 0
var _is_night := false
var playing := false
var _dev_run := false
var sfx: Sfx
var low_gfx := false
var post_fx: ColorRect
var ambient_fx: Node3D
var sky_shader: ShaderMaterial
var sky_pano: PanoramaSkyMaterial
var _ultra_t := 0.0
var _golden := 0.0
var sleeping := false
# v3
var weapons: Weapons
var near_prop: Prop = null
var _ctx_sig := ""
var _car_anim := false
var _eating := false
var _arrest_cd := 0.0
var range_hits := 0

const SCHOOL_CP := [Vector3(-20, 0, -1.9), Vector3(-27.5, 0, -30), Vector3(-27.5, 0, -50), Vector3(0, 0, -57.5),
	Vector3(22, 0, -57.5), Vector3(27.5, 0, -30), Vector3(27.5, 0, -12), Vector3(12, 0, -1.9)]

const QUESTIONS := [
	{"q": "رنگ قرمز چراغ راهنمایی یعنی چه؟", "a": ["ایست کامل", "با احتیاط عبور کن", "سرعت را زیاد کن"]},
	{"q": "حداکثر سرعت مجاز در خیابان‌های شهری این محله چقدر است؟", "a": ["۶۰ کیلومتر بر ساعت", "۱۲۰ کیلومتر بر ساعت", "۹۰ کیلومتر بر ساعت"]},
	{"q": "قبل از تغییر مسیر باید چه کار کنی؟", "a": ["راهنما بزنی و آینه‌ها را نگاه کنی", "فقط بوق بزنی", "سرعت را زیاد کنی"]},
	{"q": "در محل خط‌کشی عابر پیاده، حق تقدم با کیست؟", "a": ["عابر پیاده", "خودروی سریع‌تر", "خودروی بزرگ‌تر"]},
	{"q": "بستن کمربند ایمنی برای چه کسانی لازم است؟", "a": ["همه سرنشینان", "فقط راننده", "فقط در جاده بین‌شهری"]},
	{"q": "تابلوی هشت‌ضلعی قرمز به چه معناست؟", "a": ["ایست", "ورود ممنوع", "پارک ممنوع"]},
	{"q": "استفاده از تلفن همراه هنگام رانندگی:", "a": ["ممنوع است", "فقط در ترافیک مجاز است", "آزاد است"]},
	{"q": "در میدان، حق تقدم با کدام خودرو است؟", "a": ["خودرویی که داخل میدان است", "خودرویی که وارد میدان می‌شود", "خودروی بزرگ‌تر"]},
	{"q": "فاصله مناسب با خودروی جلویی چقدر است؟", "a": ["حداقل دو ثانیه فاصله زمانی", "یک متر", "هرچه نزدیک‌تر بهتر"]},
	{"q": "چراغ زرد چشمک‌زن یعنی:", "a": ["با احتیاط عبور کن", "ایست کامل", "دور بزن"]},
]

## v0.4 shop audit: every item does something. Groceries, takeaway, medicine go into the bag;
## eat-in dishes are eaten at the counter; SIM top-up adds messages; the inn sells nights and a week.
const SHOP_ITEMS := {
	"supermarket": [
		{"id": "bread", "name": "نان سنگک", "price": 4000, "food": 20, "desc": "در کیف؛ توی یخچال خانه هم می‌شود گذاشت"},
		{"id": "water", "name": "آب معدنی", "price": 3000, "food": 2, "drink": 45},
		{"id": "milk", "name": "شیر", "price": 7000, "food": 12, "drink": 20},
		{"id": "juice", "name": "آب‌میوه", "price": 9000, "food": 6, "drink": 35},
		{"id": "cheese", "name": "پنیر و نان", "price": 12000, "food": 28},
		{"id": "apple", "name": "سیب", "price": 3000, "food": 10, "drink": 5},
		{"id": "beans", "name": "کنسرو لوبیا", "price": 15000, "food": 35},
		{"id": "chips", "name": "چیپس", "price": 7000, "food": 10},
		{"id": "puff", "name": "پفک", "price": 6000, "food": 8},
		{"id": "painkiller", "name": "قرص مسکن", "price": 4000, "desc": "+۱۵ سلامتی"},
	],
	"restaurant": [
		{"id": "koobideh", "name": "چلوکباب کوبیده", "price": 35000, "food": 75, "desc": "اینجا سر میز یا بیرون‌بر"},
		{"id": "joojeh", "name": "جوجه‌کباب", "price": 32000, "food": 70, "desc": "اینجا سر میز یا بیرون‌بر"},
		{"id": "ghormeh", "name": "قورمه‌سبزی", "price": 28000, "food": 65, "desc": "اینجا سر میز یا بیرون‌بر"},
		{"id": "chai", "name": "چای و قند", "price": 3000, "drink": 25, "energy": 10, "desc": "+انرژی؛ سر میز بنوش"},
		{"id": "falafel", "name": "ساندویچ فلافل (بیرون‌بر)", "price": 12000, "food": 35, "desc": "در کیف"},
		{"id": "doogh", "name": "دوغ (بیرون‌بر)", "price": 5000, "food": 6, "drink": 40, "desc": "در کیف"},
	],
	"clothes": [
		{"id": "s_red", "name": "تی‌شرت قرمز", "price": 25000, "shirt": "bf1f1f", "item": "tshirt"},
		{"id": "s_white", "name": "پیراهن سفید", "price": 40000, "shirt": "f2f2f2"},
		{"id": "s_black", "name": "هودی مشکی", "price": 60000, "shirt": "1a1a1a"},
		{"id": "s_green", "name": "تی‌شرت سبز", "price": 25000, "shirt": "338c4d"},
		{"id": "s_yellow", "name": "پیراهن خردلی", "price": 35000, "shirt": "d9a62e"},
		{"id": "p_jean", "name": "شلوار جین آبی", "price": 45000, "pants": "33528c"},
		{"id": "p_black", "name": "شلوار پارچه‌ای مشکی", "price": 38000, "pants": "141414"},
		{"id": "p_khaki", "name": "شلوار کرم", "price": 35000, "pants": "a08a60"},
	],
	"phone": [
		{"id": "smart", "name": "گوشی هوشمند گلکسی", "desc": "نقشهٔ کوچک روی صفحه فعال می‌شود", "price": 180000},
		{"id": "sim", "name": "شارژ سیم‌کارت", "desc": "+۳۰ پیامک برای مخاطب‌ها", "price": 5000},
		{"id": "sim_big", "name": "بستهٔ شارژ بزرگ", "desc": "+۱۵۰ پیامک (ارزان‌تر)", "price": 20000},
	],
	"hospital": [
		{"id": "heal", "name": "درمان کامل", "desc": "سلامتی به ۱۰۰ برمی‌گردد", "price": 8000},
		{"id": "medkit", "name": "جعبه کمک‌های اولیه", "desc": "در کیف؛ +۴۰ سلامتی هر جا لازم شد", "price": 15000},
		{"id": "painkiller", "name": "قرص مسکن", "desc": "در کیف؛ +۱۵ سلامتی", "price": 4000},
	],
	"hostel": [
		{"id": "bed", "name": "یک شب اقامت", "desc": "امشب اینجا می‌خوابی و صبح همین‌جا بیدار می‌شوی", "price": 12000},
		{"id": "week", "name": "اجارهٔ هفتگی", "desc": "۷ شب، با تخفیف؛ آشپزخانه و یخچال هم مال توست", "price": 70000},
	],
}

static var _booted := false
func _ready() -> void:
	if _booted:
		push_warning("Main._ready called twice; ignored")
		return
	_booted = true
	if Network.is_server_mode():
		# dedicated server: the Network autoload already listens; no city, HUD or graphics here
		print("[server] تهران بی‌مرز dedicated server, protocol ", Network.PROTOCOL)
		return
	var args := OS.get_cmdline_user_args()
	var auto := "smoke" in args or "shots" in args or "tris" in args or "aerial" in args
	_dev_run = auto
	_setup_input()
	if not auto:
		Graphics.boot_begin()
	Graphics.load_cfg()
	_setup_environment()
	hud = HUD.new()
	hud.main = self
	add_child(hud)
	if not auto:
		hud.show_splash()
		for i in 3:
			await get_tree().process_frame
	hud.set_splash_progress(3, "در حال بارگذاری فونت‌ها و نقشه…")
	if not auto:
		await get_tree().create_timer(0.4).timeout
	ModLoader.scan()          # v0.6: mods (a .pck may replace assets, so before the city is built)
	if not auto:
		await Preloader.run(get_tree(), func(d, n): hud.set_splash_progress(4.0 + 14.0 * d / max(n, 1), "بارگذاری مدل‌ها %s از %s…" % [GameState.fa_num(d), GameState.fa_num(n)]))
	city = City.new()
	city.name = "City"
	add_child(city)
	if auto:
		city.build()
	else:
		await city.build_async(func(i, n, nm): hud.set_splash_progress(18.0 + 37.0 * i / n, "ساخت شهر %s/%s: %s…" % [GameState.fa_num(i + 1), GameState.fa_num(n), nm]))
	hud.set_splash_progress(55, "آوردن مردم و ماشین‌ها…")
	if not auto:
		await get_tree().process_frame
	npcs = NPCs.new()
	add_child(npcs)
	jobs = Jobs.new()
	jobs.main = self
	jobs.setup_hiring()
	add_child(jobs)
	if Graphics.safe_mode:
		npcs.spawn(city, 7, 6)
	else:
		npcs.spawn(city, 14, 13)
	npcs.player_hit.connect(func(d): injure(d, "یک ماشین بهت زد!"))
	_spawn_cars()
	if not auto:
		hud.set_splash_progress(65, "یکی کردن مدل‌ها برای سرعت…")
		await get_tree().process_frame
	if auto:
		_merge_static(city)
	else:
		await _merge_static(city, func(d, n): hud.set_splash_progress(65.0 + 18.0 * d / max(n, 1), "یکی کردن مدل‌ها برای سرعت %s٪…" % GameState.fa_num(int(100.0 * d / max(n, 1)))))
	_optimize(city)
	_make_pickup_points()
	_make_target_beam()
	hud.set_splash_progress(85, "در حال آوردن مردم و ماشین‌ها…")
	map_markers = {
		"school": Vector3(0, 0, -12), "super": Vector3(-8, 0, 12), "phone": Vector3(10, 0, 12),
		"rest": Vector3(-70, 0, -12), "clothes": Vector3(-50, 0, -12), "hospital": Vector3(60, 0, 12),
		"hostel": Vector3(50, 0, -12), "bus": Vector3(-60, 0, 12),
		"k12": Vector3(110, 0, -12), "gas": Vector3(112, 0, 12),
	}
	# v0.8: every landmark the city actually built goes on the map
	for pk in [["mosque", "mosque_in"], ["bazaar", "bazaar_in"], ["park", "park"]]:
		if city.points.has(pk[1]):
			map_markers[pk[0]] = city.points[pk[1]]
	for mi in city.metro_points.size():
		map_markers["metro%d" % mi] = city.metro_points[mi].pos
	player = Player.new()
	player.name = "Player"
	add_child(player)
	player.injured.connect(func(d): injure(d, "از ارتفاع افتادی!"))
	weapons = Weapons.new()
	weapons.name = "Weapons"
	weapons.main = self
	add_child(weapons)
	npcs.arrest.connect(_on_arrest)
	for pr in city.props:
		pr.used.connect(_on_prop_used)
	player.teleport(city.points["bus"], city.points["bus_yaw"])
	ModLoader.ready(self)
	_online_hook()
	# v0.10 graphics: post pass, ambient particles, every switch from the graphics menu
	if not auto:
		sfx = Sfx.new()
		sfx.name = "Sfx"
		sfx.main = self
		add_child(sfx)
	post_fx = Graphics.make_post(self)
	ambient_fx = Graphics.ambient_particles(self)
	Graphics.apply(self)
	hud.minimap.main = self
	if auto:
		print("MAIN ready msec ", Time.get_ticks_msec())
		if "shots" in args:
			add_child(load("res://tools_dev/fps_probe.gd").new())
		if "aerial" in args:
			add_child(load("res://tools_dev/frame_probe.gd" if "frame" in args else ("res://tools_dev/aerial_probe.gd" if "probe" in args else "res://tools_dev/aerial.gd")).new())
			return
		if "tris" in args:
			add_child(load("res://tools_dev/tri_report.gd").new())
			return
		var t = load("res://scripts/smoke_test.gd").new()
		add_child(t)
		t.run(self, args)
		return
	# v0.11.4: warm up the renderer in small bites. The first frame of the whole city compiles every
	# shader variant at once and can stall a phone's GPU driver for a long time; growing the view
	# distance step by step spreads that work over many short frames.
	# warm up with the camera the menu will actually use (it sees the whole city from above)
	_start_menu_camera()
	var cam: Camera3D = menu_cam
	var full_far := cam.far
	var steps := [20.0, 35.0, 50.0, 70.0, 95.0, 125.0, 160.0, 200.0, 260.0, 340.0, 450.0, 600.0, 800.0, full_far]
	for i in steps.size():
		cam.far = min(steps[i], full_far)
		hud.set_splash_progress(86.0 + 13.0 * i / steps.size(), "آماده کردن گرافیک %s/%s…" % [GameState.fa_num(i + 1), GameState.fa_num(steps.size())])
		for k in 3:
			await get_tree().process_frame
	# v0.13: if the finished view still draws slower than ~3 frames a second, this phone cannot run
	# the current preset: step one preset down now (and for the next start) until it can
	for attempt in 3:
		var t0 := Time.get_ticks_msec()
		for k in 6:
			await get_tree().process_frame
		var per_frame := (Time.get_ticks_msec() - t0) / 6.0
		print("[boot] preset %d: %.0f ms per frame" % [Graphics.preset, per_frame])
		hud.set_splash_progress(99, "اندازه‌گیری سرعت: %d ms (%s)" % [int(per_frame), Graphics.PRESET_NAMES[Graphics.preset]])
		if per_frame < 330.0 or Graphics.preset == 0:
			break
		Graphics.set_preset(Graphics.preset - 1)
		Graphics.apply(self)
		hud.set_splash_progress(99, "سبک‌تر کردن گرافیک برای این گوشی…")
	hud.set_splash_progress(100, "در حال چیدن شهر…")
	await get_tree().create_timer(0.8).timeout
	hud.hide_splash()
	await hud.splash_done
	hud.open_main_menu(GameState.has_save(), _continue_game, _new_game)
	Graphics.boot_ok()
	if Graphics.safe_mode:
		hud.show_toast("بار قبل بازی روی بارگذاری گیر کرد؛ کیفیت گرافیک روی «کم» گذاشته شد.")
	player.pitch = -0.12

# ------------------------------------------------------------ menu camera (slow flyover behind the login card)
var menu_cam: Camera3D
var _menu_cam_t := 0.0

func _start_menu_camera() -> void:
	menu_cam = Camera3D.new()
	menu_cam.fov = 60
	menu_cam.far = 450.0 if Graphics.safe_mode else 1300.0
	add_child(menu_cam)
	menu_cam.current = true

func stop_menu_camera() -> void:
	if menu_cam:
		menu_cam.queue_free()
		menu_cam = null
		player.camera.current = true

func _update_menu_camera(delta: float) -> void:
	if menu_cam == null:
		return
	_menu_cam_t += delta * 0.05
	var c := Vector3(-20, 0, 0)
	var p := c + Vector3(cos(_menu_cam_t) * 95.0, 42.0, sin(_menu_cam_t) * 75.0)
	menu_cam.global_position = p
	menu_cam.look_at(c + Vector3(0, 4, 0))

# ------------------------------------------------------------ setup
## Mobile perf: merge static props sharing a material into one mesh per 90 m cell
## (turns ~1500 draw calls into a few hundred).
func _merge_static(root_node: Node3D, progress := Callable()) -> void:
	var groups := {}
	var stack: Array = [[root_node, false]]
	while stack.size() > 0:
		var it: Array = stack.pop_back()
		var n: Node = it[0]
		if n is Humanoid or n.has_meta("dynamic"):
			continue
		var hl: bool = it[1] or n.has_meta("hlod")
		for ch in n.get_children():
			stack.append([ch, hl])
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh == null or mi.material_override == null or not mi.visible:
				continue
			var p := mi.global_position
			var cell := Vector2i(int(floor(p.x / 90.0)), int(floor(p.z / 90.0)))
			var key := "%d|%s|%d|%d" % [mi.material_override.get_instance_id(), str(cell), mi.cast_shadow, int(hl)]
			if not groups.has(key):
				groups[key] = []
			groups[key].append(mi)
	var merged := 0
	var gi := 0
	var t_frame := Time.get_ticks_msec()
	for key in groups:
		gi += 1
		# v0.11.4: yield every ~40 ms so the loading bar moves on slow phones
		if progress.is_valid() and Time.get_ticks_msec() - t_frame > 40:
			progress.call(gi, groups.size())
			await get_tree().process_frame
			t_frame = Time.get_ticks_msec()
		var list: Array = groups[key]
		if list.size() < 2:
			continue
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		# v0.12: vertices relative to the group's centre, so the merged mesh's origin sits in the
		# middle of its cell and its visibility range is measured from there
		var ctr := Vector3.ZERO
		for mi in list:
			ctr += mi.global_position
		ctr /= list.size()
		ctr.y = 0.0
		for mi in list:
			var gt: Transform3D = mi.global_transform
			gt.origin -= ctr
			st.append_from(mi.mesh, 0, gt)
		var nm := MeshInstance3D.new()
		nm.position = ctr
		nm.visibility_range_end = (City.HLOD_DIST + 10.0) if (key as String).ends_with("|1") else 340.0
		nm.visibility_range_end_margin = 20.0
		nm.mesh = st.commit()
		nm.material_override = list[0].material_override
		nm.cast_shadow = list[0].cast_shadow
		root_node.add_child(nm)
		for mi in list:
			mi.get_parent().remove_child(mi)
			mi.queue_free()
		merged += list.size()
	print("merged static meshes: ", merged, " into ", groups.size(), " groups")

## Mobile perf: cull small props by distance and fade out far lights.
func _optimize(root_node: Node) -> void:
	var stack: Array = [[root_node, false]]
	while stack.size() > 0:
		var it: Array = stack.pop_back()
		var n: Node = it[0]
		if n.has_meta("far"):
			continue
		var hl: bool = it[1] or n.has_meta("hlod")
		for ch in n.get_children():
			stack.append([ch, hl])
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.visibility_range_end > 0.0:
				continue
			var sz := mi.get_aabb().size * mi.global_transform.basis.get_scale()
			var longest: float = max(sz.x, max(sz.y, sz.z))
			# v0.12: the core's detailed buildings stop drawing past 340 m; the outer districts'
			# cheap blocks (outer_city.gd) carry the skyline from there
			if longest >= 6.0 and longest < 120.0:
				mi.visibility_range_end = (City.HLOD_DIST + 10.0) if hl else 340.0
				mi.visibility_range_end_margin = 20.0
				continue
			if longest < 0.6:
				mi.visibility_range_end = 28.0
			elif longest < 2.5:
				mi.visibility_range_end = 45.0
			elif longest < 6.0:
				mi.visibility_range_end = 90.0
			if longest < 1.0:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif n is Label3D:
			(n as Label3D).visibility_range_end = 55.0
		elif n is OmniLight3D:
			var l := n as OmniLight3D
			l.distance_fade_enabled = true
			l.distance_fade_begin = 35.0
			l.distance_fade_length = 10.0
		elif n is MultiMeshInstance3D:
			var mm := n as MultiMeshInstance3D
			if mm.visibility_range_end == 0.0 and mm.multimesh.instance_count < 400 and mm.get_aabb().size.length() < 30.0:
				mm.visibility_range_end = 45.0

func _key(action: String, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for k in keys:
		var e := InputEventKey.new()
		e.physical_keycode = k
		InputMap.action_add_event(action, e)

## v0.4: the first tutorial line used to say "W A S D" on phones too.
func _tut_move_text() -> String:
	if DisplayServer.is_touchscreen_available() or OS.has_feature("mobile"):
		return "آموزش ۱/۹: با جوی‌استیک سمت چپ راه برو؛ دکمهٔ «دویدن» را یک بار بزن تا بدوی"
	return "آموزش ۱/۹: با W A S D یا جوی‌استیک راه برو؛ Shift را نگه دار تا بدوی"

func _setup_input() -> void:
	_key("move_fwd", [KEY_W, KEY_UP])
	_key("move_back", [KEY_S, KEY_DOWN])
	_key("move_left", [KEY_A, KEY_LEFT])
	_key("move_right", [KEY_D, KEY_RIGHT])
	_key("jump", [KEY_SPACE])
	_key("handbrake", [KEY_SPACE])
	_key("interact", [KEY_E])
	_key("car", [KEY_F])
	_key("cam", [KEY_C])
	_key("run", [KEY_SHIFT])
	_key("run_toggle", [])
	_key("phone", [KEY_TAB, KEY_P])
	_key("fire", [KEY_J])
	_key("aim", [KEY_K])
	_key("reload", [KEY_R])
	_key("use", [KEY_G])
	_key("stow", [KEY_H])

func _setup_environment() -> void:
	env = Environment.new()
	var sky := Sky.new()
	var psm := PanoramaSkyMaterial.new()
	psm.panorama = load("res://assets/sky/sky.hdr")
	sky_pano = psm
	sky_shader = ShaderMaterial.new()
	sky_shader.shader = load("res://shaders/physical_sky.gdshader")
	sky.sky_material = sky_shader if Graphics.on("sky") else psm
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.tonemap_white = 6.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.78, 0.8, 0.82)
	env.fog_density = 0.0018
	env.fog_sky_affect = 0.25
	env.fog_sun_scatter = 0.15
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 1.1
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.08
	env.adjustment_contrast = 1.05
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	# v0.7: two cascades -> crisp shadows near the player and shadows out to 90 m
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1 = 0.18
	sun.directional_shadow_max_distance = 90.0
	sun.shadow_blur = 1.5
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.5
	sun.light_energy = 1.4
	add_child(sun)

func _spawn_cars() -> void:
	var defs := [
		["hatchback-sports", Vector3(12, 0.6, -5.6), -PI / 2, "ماشین آموزشی", true, "parandeh", "", Color("#E8E6E0")],
		["sedan", Vector3(-44, 0.6, 5.6), PI / 2, "پارس نو", false, "pars_no", "", Color("#2C6FB5")],
		["taxi", Vector3(-22, 0.6, 5.6), PI / 2, "تاکسی", false, "taxi", "taxi", Color(0, 0, 0, 0)],
		["suv", Vector3(38, 0.6, -5.6), -PI / 2, "لندر", false, "lander", "", Color(0, 0, 0, 0)],
		["sedan", Vector3(76, 0.6, -5.6), -PI / 2, "سامان", false, "saman", "", Color(0, 0, 0, 0)],
		["van", Vector3(-104, 0.6, 5.6), PI / 2, "ونتی", false, "vanti", "", Color(0, 0, 0, 0)],
		["ambulance", Vector3(76, 0.6, 5.6), PI / 2, "آمبولانس", false, "ambulance", "ambulance", Color(0, 0, 0, 0)],
		["sedan-sports", Vector3(-58, 0.6, -5.6), -PI / 2, "بیمر", false, "beemer", "", Color("#1E2A33")],
		["sedan-sports", Vector3(-84, 0.6, -5.6), -PI / 2, "پورچه", false, "porche", "", Color("#C21E1E")],
		["sedan", Vector3(24, 0.6, 5.6), PI / 2, "موتور ۱۲۵", false, "motor", "", Color(0, 0, 0, 0)],
	]
	for d in defs:
		var c := Car.new()
		c.setup(d[0], d[3], d[5], d[6], d[7])
		c.position = d[1]
		c.rotation.y = d[2]
		add_child(c)
		cars.append(c)
		c.crashed.connect(_on_car_crash.bind(c))
		if d[4]:
			school_car = c
			c.is_school_car = true
			var sign := Mat.box(c, Vector3(0.9, 0.3, 0.4), Vector3(0, 1.75, 0), Mat.col(Color(0.98, 0.8, 0.05), 0.5))
			sign.name = "SchoolSign"
			Mat.label3d(c, "آموزش رانندگی", Vector3(0, 1.75, 0.21), 22, Color(0.05, 0.05, 0.05), 0, 0)

func _make_pickup_points() -> void:
	for xr in City.XROADS:
		var x := -110.0
		while x <= 110.0:
			var ok := true
			for zr in City.ZROADS:
				if abs(x - zr[0]) < 12:
					ok = false
			if ok:
				pickup_points.append(Vector3(x, City.SLAB, xr[0] - (xr[1] / 2.0 + 1.2)))
				pickup_points.append(Vector3(x, City.SLAB, xr[0] + (xr[1] / 2.0 + 1.2)))
			x += 22.0
	for zr in City.ZROADS:
		var z := -80.0
		while z <= 80.0:
			var ok := true
			for xr in City.XROADS:
				if abs(z - xr[0]) < 12:
					ok = false
			if ok:
				pickup_points.append(Vector3(zr[0] - 6.2, City.SLAB, z))
				pickup_points.append(Vector3(zr[0] + 6.2, City.SLAB, z))
			z += 24.0

func _make_target_beam() -> void:
	target_beam = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.9
	cm.bottom_radius = 0.9
	cm.height = 40.0
	cm.radial_segments = 16
	cm.cap_top = false
	cm.cap_bottom = false
	target_beam.mesh = cm
	target_mat = StandardMaterial3D.new()
	target_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	target_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	target_mat.albedo_color = Color(0.2, 1.0, 0.4, 0.35)
	target_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	target_beam.material_override = target_mat
	target_beam.visible = false
	add_child(target_beam)

func set_target(p, color := Color(0.2, 1.0, 0.4)) -> void:
	target_pos = p
	if p == null:
		target_beam.visible = false
		return
	target_beam.visible = true
	target_beam.global_position = p + Vector3(0, 20, 0)
	target_mat.albedo_color = Color(color.r, color.g, color.b, 0.35)

# ------------------------------------------------------------ game flow
func _new_game() -> void:
	GameState.delete_save()
	GameState.reset_new_game()
	player.teleport(city.points["bus"], city.points["bus_yaw"])
	player.creation_view = true
	player.yaw = player.model.rotation.y
	player.pitch = -0.05
	hud.open_creation(func(): player.model.apply_appearance(GameState.appearance); player.apply_age(GameState.age), _begin_after_creation)

func _begin_after_creation() -> void:
	ModLoader.game_started()
	player.creation_view = false
	player.model.apply_appearance(GameState.appearance)
	player.apply_age(GameState.age)
	if School.is_student():
		_begin_student()
		return
	hud.do_fade(func():
		player.teleport(city.points["bus"], city.points["bus_yaw"])
		player.yaw = city.points["bus_yaw"] + PI
		GameState.minutes = 7 * 60.0
		GameState.tutorial_step = 1
		playing = true
		save_now(false)
		Network.update_profile(GameState.player_name, GameState.appearance)
	, "روز اول — ایستگاه اتوبوس\nبا ۵۰٬۰۰۰ تومان در جیب از خواب بیدار شدی...")
	get_tree().create_timer(4.0).timeout.connect(func(): hud.show_tip("به تهران بی‌مرز خوش آمدی، " + GameState.player_name + "!\nاین آموزش قدم‌به‌قدم سیستم‌های بازی را نشانت می‌دهد. هدف فعلی همیشه بالای صفحه نوشته شده."))

func _continue_game() -> void:
	GameState.load_game()
	city.refresh_home_rug()
	player.apply_age(GameState.age)
	player.creation_view = false
	player.model.apply_appearance(GameState.appearance)
	var p := GameState.last_pos
	if p == Vector3.ZERO or not GameState.has_last_pos:
		p = city.points["bus"]
	player.teleport(p + Vector3(0, 0.3, 0), 0.0)
	playing = true
	Network.update_profile(GameState.player_name, GameState.appearance)
	if GameState.tutorial_step <= 0:
		GameState.tutorial_step = 1
	hud.show_toast("بازی بارگذاری شد — روز " + GameState.fa_num(GameState.day))

func new_game_confirm() -> void:
	hud.toggle_phone()
	hud.confirm("همه پیشرفتت پاک شود و بازی از اول شروع شود؟", "بله، از اول", func():
		playing = false
		_new_game())

func toggle_gfx() -> void:
	hud.open_graphics()

## Called by Graphics.apply after the menu changed something.
func _gfx_applied() -> void:
	low_gfx = Graphics.preset == 0
	player.camera.far = 220.0 if low_gfx else 1300.0
	env.glow_enabled = not low_gfx
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if low_gfx else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 50.0 if low_gfx else 90.0
	env.sky.sky_material = sky_shader if Graphics.on("sky") else sky_pano
	if ambient_fx:
		for c in ambient_fx.get_children():
			c.emitting = Graphics.on("particles")
		ambient_fx.visible = Graphics.on("particles")
	for n in city.night_nodes:
		if n.has_meta("volumetric"):
			n.visible = _is_night and Graphics.on("volumetric")
	_env_t = 0.0

func _old_toggle_gfx() -> void:
	low_gfx = not low_gfx
	player.camera.far = 220.0 if low_gfx else 1300.0
	env.glow_enabled = not low_gfx
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if low_gfx else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 50.0 if low_gfx else 90.0
	_env_t = 0.0
	hud.show_toast("گرافیک: " + ("پایین (سریع‌تر)" if low_gfx else "بالا"))

func save_now(show := true) -> void:
	if player.vehicle:
		GameState.last_pos = player.vehicle.global_position + player.vehicle.global_transform.basis.x * 2.0
	else:
		GameState.last_pos = player.global_position
	GameState.has_last_pos = true
	var ok := GameState.save_game()
	if show:
		hud.show_toast("بازی ذخیره شد" if ok else "ذخیره ناموفق بود")

func log_tx(text: String) -> void:
	transactions.push_front("روز " + GameState.fa_num(GameState.day) + " " + GameState.clock_text() + " — " + text)

# ------------------------------------------------------------ per frame
func _process(delta: float) -> void:
	if player == null or hud == null:
		return
	_update_menu_camera(delta)
	_update_online(delta)
	_update_env(delta)
	_update_gfx(delta)
	_fuel_tick(delta)
	hud.refresh_status()
	_face_shopkeepers()
	if not playing:
		return
	if not sleeping:
		_advance_time(delta)
	_update_controls()
	_update_v3(delta)
	_update_zones()
	_update_tutorial()
	_update_exam(delta)
	_update_snap(delta)
	if jobs:
		jobs.tick(delta)
	_events_tick(delta)
	if target_pos != null:
		var d: float = player.global_position.distance_to(target_pos)
		target_beam.scale = Vector3.ONE * clamp(d / 40.0, 0.6, 3.0)
		target_beam.scale.y = 1.0
	_autosave_t += delta
	if _autosave_t > 60.0:
		_autosave_t = 0.0
		save_now(false)

## v0.8: skip game time (work shifts); hunger/thirst/energy and midnight roll over as usual.
func advance_minutes(m: float) -> void:
	_advance_time(m / maxf(0.01, GameState.time_scale))

func _advance_time(delta: float) -> void:
	var prev := GameState.minutes
	GameState.minutes += delta * GameState.time_scale
	if GameState.minutes >= 1440.0:
		GameState.minutes -= 1440.0
		GameState.day += 1
		hud.show_toast("نیمه‌شب شد — روز " + GameState.fa_num(GameState.day))
		_school_new_day()
		ModLoader.new_day(GameState.day)
	_school_tick(prev)
	GameState.hunger = max(0.0, GameState.hunger - delta * GameState.time_scale * 0.06)
	GameState.thirst = max(0.0, GameState.thirst - delta * GameState.time_scale * 0.085)
	GameState.energy = max(0.0, GameState.energy - delta * GameState.time_scale * (0.12 if player.running_now else 0.075))
	if GameState.thirst <= 0.0:
		GameState.health -= delta * 0.2
		if GameState.health <= 0.0:
			injure(1, "از تشنگی از حال رفتی!")
	if GameState.thirst < 30 and not GameState.tips_seen.has("thirst"):
		_tip_once("thirst", "تشنه‌ای! حلقهٔ آبی (آب بدن) دارد خالی می‌شود.\nاز سوپرمارکت آب یا آب‌میوه بخر، یا در کبابی دوغ بگیر.")
	if GameState.energy <= 0.0 and not sleeping:
		go_to_sleep(true)
		return
	if GameState.hunger <= 0.0:
		GameState.health -= delta * 0.25
		if GameState.health <= 0.0:
			injure(1, "از گرسنگی از حال رفتی!")
	if GameState.hunger < 35 and not GameState.tips_seen.has("hunger"):
		_tip_once("hunger", "گرسنه‌ای! نوار «سیری» دارد خالی می‌شود.\nاز «هایپرمارکت ستاره» یا «کبابی حاج‌علی» غذا بخر. اگر سیری صفر شود، سلامتی کم می‌شود.")
	var h := GameState.minutes / 60.0
	if prev < 20 * 60 and GameState.minutes >= 20 * 60:
		_tip_once("night", "شب شد. اگر جایی برای خواب نداشته باشی، ساعت ۲ بامداد از خستگی می‌خوابی و صبح دوباره در ایستگاه اتوبوس بیدار می‌شوی.\n«مسافرخانه آسایش» یک شب ۱۲٬۰۰۰ تومان است. روی نیمکت ایستگاه هم می‌شود خوابید.")
	if h >= 2.0 and h < 5.0 and not sleeping:
		go_to_sleep(true)

func _update_gfx(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var kmh := 0.0
	if player and player.vehicle:
		kmh = player.vehicle.linear_velocity.length() * 3.6
	var df: float = smoothstep(-0.14, 0.12, sin((GameState.minutes / 1440.0 - 0.25) * TAU))
	Graphics.update_post(post_fx, cam, delta, kmh, df, _golden)
	if city:
		city.set_daylight(df)
	if ambient_fx and cam:
		ambient_fx.global_position = cam.global_position
		var leaves := ambient_fx.get_node_or_null("Leaves") as CPUParticles3D
		var dust := ambient_fx.get_node_or_null("Dust") as CPUParticles3D
		var outside: bool = current_zone == null
		if leaves:
			leaves.emitting = Graphics.on("particles") and outside
		if dust:
			dust.emitting = Graphics.on("particles") and df > 0.5
	if Graphics.forward_plus() and _ultra_t < 20.0:
		_ultra_t += delta
		if _ultra_t >= 20.0:
			Graphics.ultra_ok()

func _update_env(delta: float) -> void:
	_env_t -= delta
	if _env_t > 0.0:
		return
	_env_t = 0.25
	var m := GameState.minutes
	var day_frac := m / 1440.0
	var elev := sin((day_frac - 0.25) * TAU)      # -1..1, 0 at 6:00 and 18:00
	var az := day_frac * TAU
	var df: float = smoothstep(-0.14, 0.12, elev)      # 0 night .. 1 day
	var night := df < 0.35
	if elev < 0.02:
		# moonlight
		sun.rotation = Vector3(deg_to_rad(-55), az + PI, 0)
		sun.light_energy = 0.28
		sun.light_color = Color(0.55, 0.65, 1.0)
		sun.shadow_enabled = false
	else:
		sun.rotation = Vector3(-asin(clamp(elev, 0.05, 1.0)) , az, 0)
		sun.light_energy = clamp(elev * 2.4, 0.2, 1.45)
		var warm: float = clamp(1.0 - elev * 2.5, 0.0, 1.0)
		sun.light_color = Color(1.0, 0.96, 0.9).lerp(Color(1.0, 0.55, 0.3), warm)
		sun.shadow_enabled = not low_gfx
	var sky_e: float = lerp(0.05, 1.0, df)
	_golden = clamp(1.0 - abs(elev - 0.12) / 0.2, 0.0, 1.0) * df
	var phys: bool = Graphics.on("sky") and sky_shader != null
	if phys:
		var sd := Vector3(sin(az) * cos(asin(elev)), elev, cos(az) * cos(asin(elev)))
		sky_shader.set_shader_parameter("sun_dir", sd)
		sky_shader.set_shader_parameter("day", df)
		env.background_energy_multiplier = 1.0
	else:
		env.background_energy_multiplier = sky_e
	if phys:
		env.background_mode = Environment.BG_SKY
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_energy = lerp(1.6, 0.85, df)
	elif df < 0.15:
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.02, 0.03, 0.07)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.3, 0.36, 0.55)
		env.ambient_light_energy = 0.55
	else:
		env.background_mode = Environment.BG_SKY
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_energy = lerp(0.6, 1.0, df)
	env.fog_light_color = Color(0.78, 0.8, 0.82).lerp(Color(0.04, 0.05, 0.09), 1.0 - df)
	if df < 0.9 and df > 0.15:
		env.fog_light_color = env.fog_light_color.lerp(Color(0.9, 0.55, 0.35), 0.35)
	if night != _is_night:
		_is_night = night
		for l in city.lamp_lights:
			l.light_energy = 2.2 if night else 0.0
		# v0.16.1: far districts glowed white on phones (every window at 1.3 + glow); now a dim warm glow,
		# and the HLOD stand-ins light up the same way
		for oc in [city.outer, city.hlod]:
			if oc:
				for em in oc.emit_mats:
					(em as StandardMaterial3D).emission_energy_multiplier = 0.32 if night else 0.0
		for n in city.night_nodes:
			if n.has_meta("lamp_heads"):
				var mat: StandardMaterial3D = n.material_override
				mat.emission_energy_multiplier = 4.0 if night else 0.2
			elif n.has_meta("volumetric"):
				n.visible = night and Graphics.on("volumetric")
			else:
				n.visible = night
		env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED if night else Environment.REFLECTION_SOURCE_SKY
	if player and player.vehicle:
		player.vehicle.set_headlights(night or elev < 0.15)

func _face_shopkeepers() -> void:
	if player == null:
		return
	var pp := player.global_position
	for k in city.shopkeepers:
		var kp: Vector3 = k.global_position
		if kp.distance_squared_to(pp) < 64.0:
			var d := pp - kp
			k.global_rotation.y = lerp_angle(k.global_rotation.y, atan2(d.x, d.z), 0.1)

func _update_controls() -> void:
	var joy := hud.joystick.value
	var in_car := player.vehicle != null
	player.move_input = joy
	if in_car:
		var car := player.vehicle
		var kb := Input.get_vector("move_left", "move_right", "move_back", "move_fwd")
		var v := joy if joy.length() > 0.05 else kb
		car.throttle = v.y if not GameState.ui_blocking else 0.0
		car.steer_in = v.x if not GameState.ui_blocking else 0.0
		car.handbrake = Input.is_action_pressed("handbrake")
	if Input.is_action_just_pressed("cam") and not GameState.ui_blocking:
		player.toggle_camera()
		_cam_toggles += 1
	if Input.is_action_just_pressed("phone") and hud.menu_panel == null and hud.quiz_panel == null and hud.creation_panel == null and hud.main_menu == null:
		hud.toggle_phone()
	# car button
	var near := _nearest_car()
	hud.set_button("jump", not in_car)
	hud.set_button("run", not in_car)
	# v0.5 fix: camera button and the bag/status icons were hidden once by a sheet and never came back
	hud.set_button("cam", true)
	hud.set_side_buttons(not in_car)
	if Input.is_action_just_pressed("run_toggle") and not in_car and not GameState.ui_blocking:
		player.set_sprint(not player.sprint)
		if player.sprint and GameState.energy < 3.0:
			player.set_sprint(false)
			hud.show_toast("خیلی خسته‌ای؛ نمی‌تونی بدوی.")
	hud.set_toggle("run", player.sprint or player.running_now)
	hud.set_button("handbrake", in_car)
	if in_car:
		hud.set_button("car", true, "پیاده شو")
	elif near != null:
		hud.set_button("car", true, "سوار " + near.display_name)
	else:
		hud.set_button("car", false)
	if Input.is_action_just_pressed("car") and not GameState.ui_blocking:
		if in_car:
			_exit_car()
		elif near != null:
			_enter_car(near)
	# interact button
	var label := ""
	if current_zone != null and current_zone.has_meta("shop") and not in_car:
		label = str(current_zone.get_meta("prompt"))
	hud.set_button("interact", label != "", label if label != "" else "تعامل")
	hud.set_icon("car", "exit" if in_car else "car")
	if label != "":
		var icons := {"supermarket": "cart", "clothes": "shirt", "restaurant": "eat", "phone": "phone",
			"hospital": "plus", "hostel": "bed", "hostel_bed": "bed", "bench": "bed", "school": "chat", "k12_desk": "person", "k12_office": "chat"}
		var skind := str(current_zone.get_meta("shop"))
		if skind.begins_with("s:"):
			hud.set_icon("interact", str(ShopCatalog.ICON.get(ShopCatalog.cat(skind.substr(2)), "hand")))
		else:
			hud.set_icon("interact", str(icons.get(skind, "hand")))
	if label != "" and Input.is_action_just_pressed("interact") and not GameState.ui_blocking:
		_interact(str(current_zone.get_meta("shop")))

func _nearest_car() -> Car:
	var best: Car = null
	var bd := 3.6
	for c in cars:
		if c.driver != null:
			continue
		var d: float = c.global_position.distance_to(player.global_position)
		if d < bd:
			bd = d
			best = c
	return best

func _enter_car(c: Car) -> void:
	if _car_anim or player.vehicle != null:
		return
	_car_anim = true
	stow_item(true)
	player.stand_up()
	player.frozen = true
	# walk up to the driver's door, swing it open, get in, pull it shut
	var dp: Vector3 = c.door_world_pos("door_l")
	dp.y = player.global_position.y
	var tw := create_tween()
	tw.tween_property(player, "global_position", dp, 0.25)
	await tw.finished
	var to_car := c.global_position - player.global_position
	player.model.rotation.y = atan2(to_car.x, to_car.z)
	var dt = c.swing_door("door_l", true, 0.32)
	if dt:
		await dt.finished
	player.frozen = false
	player.enter_vehicle(c)
	_car_anim = false
	c.swing_door("door_l", false, 0.3)
	if c.is_bike:
		_tip_once("bike", "سوار موتور شدی!\nجوی‌استیک: بالا = گاز، پایین = ترمز، چپ و راست = فرمان. «پیاده شو» سمت راست است.")
	else:
		_tip_once("car", "پشت فرمان نشستی!\nجوی‌استیک: بالا = گاز، پایین = ترمز/دنده‌عقب، چپ و راست = فرمان.\nدکمه «ترمزدستی» و «پیاده شو» سمت راست است. دکمه «دوربین» نمای داخل ماشین را نشان می‌دهد.")
	if not c.is_bike:
		_tip_once("car_door", "در ماشین را باز کردی و نشستی. برای پیاده شدن هم در باز می‌شود؛ مراقب ماشین‌های عبوری باش.")
	if not GameState.has_license and not c.is_school_car and not _no_license_warned:
		_no_license_warned = true
		hud.show_toast("هنوز گواهینامه نداری! فعلاً پلیسی نیست، ولی برای کار در اسنپ گواهینامه لازم است.")

func _exit_car() -> void:
	if _car_anim or player.vehicle == null:
		return
	var c := player.vehicle
	if c.speed_kmh() > 12.0:
		hud.show_toast("اول ماشین را نگه دار، بعد پیاده شو.")
		return
	_car_anim = true
	c.throttle = 0.0
	var dt = c.swing_door("door_l", true, 0.3)
	if dt:
		await dt.finished
	player.exit_vehicle()
	_car_anim = false
	get_tree().create_timer(0.35).timeout.connect(func(): if is_instance_valid(c) and c.driver == null: c.swing_door("door_l", false, 0.3))
	if not exam.is_empty() and exam.get("running", false):
		_exam_fail("از ماشین پیاده شدی.")
	if not snap_job.is_empty() and snap_job.stage == "ride":
		hud.show_toast("مسافر توی ماشین منتظر است! سوار شو و ببرش.")

func _on_car_crash(impact: float, c: Car) -> void:
	if player.vehicle != c:
		return
	if not exam.is_empty() and exam.get("running", false):
		exam.crashes += 1
		hud.show_toast("تصادف! (" + GameState.fa_num(exam.crashes) + " از ۳)")
		if exam.crashes >= 3:
			_exam_fail("بیش از حد تصادف کردی.")
	if impact > 14.0:
		injure(int((impact - 12.0) * 6.0), "تصادف شدید!")

func _update_zones() -> void:
	var found: Area3D = null
	var bfound := ""
	for a in city.interactables:
		if a.overlaps_body(player):
			if a.has_meta("shop"):
				found = a
			elif a.has_meta("building"):
				bfound = str(a.get_meta("building"))
	current_zone = found
	if bfound != current_building:
		current_building = bfound
		if bfound != "":
			_on_enter_building(bfound)

func _on_enter_building(b: String) -> void:
	var tips := {
		"supermarket": "این هایپرمارکت است. قفسه‌ها پر از جنس است.\nبرو جلوی صندوق (کنار فروشنده) و دکمه «خرید از سوپرمارکت» را بزن. خوراکی‌ها سیری را بالا می‌برند.",
		"clothes": "پوشاک آریا: پیراهن و شلوار بخر تا ظاهرت عوض شود. برو جلوی پیشخوان فروشنده.",
		"restaurant": "کبابی حاج‌علی: غذای گرم سیری را خیلی بالا می‌برد. جلوی ویترین کباب سفارش بده.",
		"phone": "موبایل پارسیان: با گوشی هوشمند، نقشه کوچک روی صفحه فعال می‌شود.",
		"school": "آموزشگاه رانندگی: ثبت‌نام کن، آزمون آیین‌نامه بده و بعد امتحان عملی در خیابان.",
		"hospital": "بیمارستان شهدا: اگر آسیب ببینی اینجا به هوش می‌آیی. در پذیرش می‌توانی درمان کامل بگیری.",
		"hostel": "مسافرخانه: با پرداخت کرایه یک شب، اینجا بخواب و صبح همین‌جا بیدار شو.",
		"mosque": "مسجد جامع: روی یکی از سجاده‌های جلوی محراب برو و «نماز خواندن» را بزن؛ آرامش و انرژی می‌گیری.",
		"bus": "",
		"bazaar": "بازار سرپوشیده: زیر طاق‌های آجری قدم بزن؛ از عطاری و آجیل‌فروشی جلوی حجره‌ها خرید کن.",
	}
	if ModLoader.extra_tips.has(b):
		tips[b] = ModLoader.extra_tips[b]
	if b.begins_with("s:"):
		var c := ShopCatalog.cat(b.substr(2))
		_tip_once("enter_cat_" + c, _small_title(b.substr(2)) + ": " + str(ShopCatalog.HINT.get(c, "")))
		return
	if tips.get(b, "") != "":
		_tip_once("enter_" + b, tips[b])

func _tip_once(key: String, text: String) -> void:
	if GameState.tips_seen.has(key):
		return
	GameState.tips_seen[key] = true
	hud.show_tip(text)

# ------------------------------------------------------------ interactions
func _interact(kind: String) -> void:
	if kind.begins_with("mod:"):
		var cb: Callable = mod_actions.get(kind, Callable())
		if cb.is_valid():
			cb.call()
		return
	if kind.begins_with("s:"):
		_interact_small(kind.substr(2))
		return
	if kind.begins_with("metro:"):
		_metro_menu(int(kind.substr(6)))
		return
	match kind:
		"clothes":
			hud.open_wardrobe("shop", "پوشاک آریا", _on_wardrobe_done)
		"supermarket", "restaurant", "phone", "hospital", "hostel":
			var titles := {"supermarket": "هایپرمارکت ستاره", "restaurant": "کبابی حاج‌علی", "clothes": "پوشاک آریا",
				"phone": "موبایل پارسیان", "hospital": "پذیرش بیمارستان", "hostel": "مسافرخانه آسایش"}
			var subs := {"supermarket": "فروشنده: «سلام، خوش اومدی! چی لازم داری؟»", "restaurant": "آشپز: «کباب تازه داریم، بفرما!»",
				"clothes": "فروشنده: «هر رنگی بخوای داریم.»", "phone": "فروشنده: «جدیدترین گوشی‌ها رسیده.»",
				"hospital": "پرستار: «حالت خوبه؟»", "hostel": "صاحب مسافرخانه: «تخت تمیز داریم.»"}
			hud.open_menu(titles[kind], subs[kind], SHOP_ITEMS[kind], _buy.bind(kind))
		"school":
			_school_menu()
		"k12_desk":
			_school_desk()
		"k12_office":
			_school_office()
		"k12_bufe":
			_interact_small("bufe")
		"homework":
			if not home_event.is_empty():
				_event_menu()
			else:
				_do_homework()
		"fuel":
			_refuel()
		"hostel_bed":
			if GameState.has_room(_night_id()):
				_ask_sleep("hostel")
			else:
				hud.show_toast("اول باید در پذیرش هزینه یک شب را بدهی.")
		"bench":
			_ask_sleep("bus")

func _buy(it: Dictionary, kind: String) -> void:
	if kind == "restaurant" and str(it.id) in ["koobideh", "joojeh", "ghormeh", "chai"]:
		var it2 := it.duplicate()
		if it2.id == "chai":
			it2.id = "tea"
		it2["eatin"] = true
		_buy_small(it2, "kababi_main")
		return
	if kind == "phone" and it.id == "smart" and GameState.phone_model == "smart":
		hud.show_toast("این گوشی را داری!")
		return
	if not GameState.pay(int(it.price), it.name):
		return
	log_tx("خرید " + it.name + "  -" + GameState.fa_money(int(it.price)))
	var to_bag: bool = Items.is_consumable(str(it.id)) and (kind in ["supermarket", "hospital"] or str(it.get("desc", "")).contains("کیف"))
	if to_bag:
		# v3: groceries go into the bag; eat them later with the «خوردن» button
		GameState.give(str(it.id))
		hud.show_toast(it.name + " در کیفت گذاشته شد.")
		_tip_once("bag_food", "خریدهای سوپرمارکت توی کیفت می‌روند.\nکیف (پایین چپ) را باز کن، «در دست بگیر» را بزن و بعد دکمه «خوردن» یا «نوشیدن».\nنان را می‌توانی در توستر مسافرخانه هم برشته کنی.")
	else:
		if it.has("food") or it.has("drink"):
			_play_eat_anim()
		if it.has("food"):
			GameState.eat(float(it.food))
			hud.show_toast("نوش جان! " + it.name + " خوردی.")
		if it.has("drink"):
			GameState.thirst = clamp(GameState.thirst + float(it.drink), 0.0, 100.0)
			if not it.has("food"):
				hud.show_toast("نوش جان! " + it.name)
		if it.has("energy"):
			GameState.energy = clamp(GameState.energy + float(it.energy), 0.0, 100.0)
	if it.has("item"):
		GameState.own(it.item)
		GameState.appearance[Dresser.SLOT_KEYS[Wardrobe.item(it.item)[0]][0]] = it.item
	if it.has("shirt"):
		GameState.appearance.shirt = it.shirt
		player.model.apply_appearance(GameState.appearance)
		hud.show_toast("لباس جدید پوشیدی!")
	if it.has("pants"):
		GameState.appearance.pants = it.pants
		player.model.apply_appearance(GameState.appearance)
		hud.show_toast("شلوار جدید پوشیدی!")
	match it.id:
		"smart":
			GameState.phone_model = "smart"
			GameState.send_message("موبایل پارسیان", "گوشی جدیدت مبارک! نقشه کوچک گوشه صفحه فعال شد.")
		"sim", "sim_big":
			var add := 30 if it.id == "sim" else 150
			GameState.sim_credit += add
			GameState.send_message("همراه اول", "شارژ شد: " + GameState.fa_num(add) + " پیامک. موجودی: " + GameState.fa_num(GameState.sim_credit))
		"heal":
			GameState.health = 100.0
			hud.show_toast("درمان شدی. سلامتی کامل شد.")
		"bed":
			GameState.hostel_paid_day = _night_id()
			hud.show_toast("تخت امشب رزرو شد. از در «اتاق خواب» برو و «خوابیدن» را بزن.")
		"week":
			GameState.hostel_paid_until = _night_id() + 6
			GameState.hostel_paid_day = _night_id()
			hud.show_toast("۷ شب اجاره کردی. اتاق خواب و آشپزخانه تا یک هفته مال توست.")
	hud.close_menu()
	if kind != "hostel" and kind != "hospital":
		hud.open_menu(_shop_title(kind), "", SHOP_ITEMS[kind], _buy.bind(kind))
	save_now(false)

# ------------------------------------------------------------ v0.5 walk-in small shops
## v0.8: nearest walk-in shop of a category (map routing chips).
func nearest_shop(cat: String) -> Variant:
	var best = null
	var bd := INF
	for sh in city.small_shops:
		if str(sh.cat) != cat:
			continue
		var p: Vector3 = (sh.node as Node3D).global_position
		var d := p.distance_squared_to(player.global_position)
		if d < bd:
			bd = d
			best = p
	return best

func _small_title(sid: String) -> String:
	for sh in City.CHENAR_SHOPS:
		if sh[0] == sid:
			return str(sh[1])
	if City.BAZAAR_TITLES.has(sid):
		return "بازار: " + str(City.BAZAAR_TITLES[sid])
	if sid == "bufe":
		return "بوفهٔ مدرسه"
	if sid == "jaygah":
		return "فروشگاه جایگاه سوخت"
	return "کبابی حاج‌علی" if sid == "kababi_main" else ""

func _interact_small(sid: String) -> void:
	# v0.17: a shop with a hiring notice (or your own workplace) talks about the job first
	if jobs and jobs.shop_dialog(sid, _interact_small_open.bind(sid)):
		return
	_interact_small_open(sid)

func _interact_small_open(sid: String) -> void:
	var c := ShopCatalog.cat(sid)
	var title := _small_title(sid)
	match c:
		"clothes":
			hud.open_wardrobe("shop", title, _on_wardrobe_done)
		"bank":
			hud.open_atm()
		"barber":
			open_barber(null, title)
		_:
			hud.open_menu(title, "فروشنده: " + str(ShopCatalog.GREET.get(c if c != "" else "grocery", "")), _small_items(sid), _buy_small.bind(sid))

const NEWS := ["ترافیک امروز در بزرگراه همت سنگین است.", "بارش برف در ارتفاعات توچال؛ پیست دیزین باز شد.",
	"نرخ سکه در بازار امروز نوسان داشت.", "مترو تهران از امروز تا ساعت ۲۳ کار می‌کند.", "کنکور سراسری امسال در دو نوبت برگزار می‌شود.",
	"استقلال و پرسپولیس هفتهٔ بعد در آزادی بازی دارند.", "طرح ترافیک جدید از اول ماه اجرا می‌شود.", "نمایشگاه کتاب تهران در مصلی برپا شد."]

## v0.5 bazaar haggling: once per stall per game day; success knocks 10-25% off that stall's prices.
var haggle := {}      # sid -> {"day": int, "pct": int}

func _small_items(sid: String) -> Array:
	var its := ShopCatalog.items(sid)
	if sid == "tala":
		var rate := ShopCatalog.seke_price(GameState.day)
		var out_t := []
		for it in its:
			var d: Dictionary = it.duplicate()
			if str(d.id) == "seke":
				d.price = rate
				d.desc = "نرخ امروز — " + _seke_trend()
			out_t.append(d)
		var have := GameState.count("seke")
		if have > 0:
			out_t.append({"id": "_sell_seke", "name": "فروش ربع سکه (" + GameState.fa_num(have) + " عدد داری)", "price": 0,
				"desc": "طلافروش می‌خرد: " + GameState.fa_money(int(rate * 0.97)), "button": "بفروش", "color": "#B7791F"})
		return out_t
	if not sid in ShopCatalog.BAZAAR:
		return its
	var h: Dictionary = haggle.get(sid, {})
	var today: bool = int(h.get("day", -1)) == GameState.day
	var pct: int = int(h.get("pct", 0)) if today else 0
	var out := []
	if not today:
		out.append({"id": "_haggle", "name": "چانه زدن", "price": 0, "desc": "شاید فروشنده تخفیف بدهد (روزی یک بار)", "button": "چانه بزن", "color": "#2E7D32"})
	for it in its:
		var d: Dictionary = it.duplicate()
		if pct > 0:
			d.price = int(round(int(d.price) * (100 - pct) / 100.0 / 1000.0)) * 1000
			d.desc = "%d٪ تخفیف چانه — " % pct + str(d.get("desc", ""))
		out.append(d)
	return out

func _seke_trend() -> String:
	var d := ShopCatalog.seke_price(GameState.day) - ShopCatalog.seke_price(GameState.day - 1)
	if d > 0:
		return "گران‌تر از دیروز ▲"
	if d < 0:
		return "ارزان‌تر از دیروز ▼"
	return "مثل دیروز"

func _haggle(sid: String) -> void:
	var r := randf()
	var pct := 0
	var line := ""
	if r < 0.6:
		pct = [10, 15, 20, 25][randi() % 4]
		line = ["«باشه، به خاطر شما %d٪ کم می‌کنم.»", "«دشت اوله، %d٪ تخفیف!»", "«قدم‌تون رو چشم، %d٪ کمتر حساب می‌کنم.»"][randi() % 3] % pct
	else:
		line = ["«به جان شما همینه، از این ارزون‌تر نمی‌شه.»", "«خودم این‌قدر خریدم آقا!»"][randi() % 2]
	haggle[sid] = {"day": GameState.day, "pct": pct}
	hud.show_toast(line)
	hud.open_menu(_small_title(sid), "فروشنده: " + line, _small_items(sid), _buy_small.bind(sid))

## Buys from a small shop. Eat-in food asks: eat here (tray in hand, sit at a table) or takeaway (bag).
func _buy_small(it: Dictionary, sid: String) -> void:
	if str(it.id) == "_haggle":
		_haggle(sid)
		return
	if str(it.id) == "_sell_seke":
		if GameState.take("seke"):
			var got := int(ShopCatalog.seke_price(GameState.day) * 0.97)
			GameState.add_money(got, "فروش ربع سکه")
			log_tx("فروش ربع سکه  +" + GameState.fa_money(got))
			save_now(false)
		hud.open_menu(_small_title(sid), "", _small_items(sid), _buy_small.bind(sid))
		return
	var c := ShopCatalog.cat(sid)
	if c == "tech" or str(it.id) == "sim":
		_buy(it, "phone")
		return
	if not GameState.pay(int(it.price), it.name):
		return
	log_tx("خرید " + it.name + "  -" + GameState.fa_money(int(it.price)))
	var id := str(it.id)
	hud.close_menu()
	if it.get("eatin", false):
		hud.confirm(it.name + "\nاینجا می‌خوری یا می‌بری؟", "اینجا می‌خورم",
			func(): _serve_eat_in(id),
			"بیرون‌بر", func(): _serve_takeaway(id))
	else:
		GameState.give(id)
		if id == "carpet":
			city.refresh_home_rug()
			hud.show_toast("فرش دستباف خریدی؛ در هال خانه‌ات پهنش کردند.")
		elif id == "gol":
			city.refresh_home_rug()
			hud.show_toast("گل‌ها را در گلدان روی میز هال خانه‌ات گذاشتند.")
		elif id == "news":
			GameState.take("news")
			hud.show_toast("📰 " + NEWS[(GameState.day + randi()) % NEWS.size()])
		elif id == "katani":
			hud.show_toast("کفش کتانی پوشیدی؛ حالا سریع‌تر می‌دوی.")
		else:
			hud.show_toast(it.name + " در کیفت گذاشته شد.")
		hud.open_menu(_small_title(sid), "", _small_items(sid), _buy_small.bind(sid))
	save_now(false)

func _serve_eat_in(id: String) -> void:
	GameState.give(id)
	hold_item(id)
	GameState.eat_in = id
	hud.show_toast(Items.name_fa(id) + " دستت است. برو سر یکی از میزها بنشین.")
	_tip_once("eat_in", "غذا دستت است. نزدیک یک صندلی برو و «نشستن و خوردن» را بزن.\nنشسته خوردن سیری و انرژی بیشتری می‌دهد.")

func _serve_takeaway(id: String) -> void:
	GameState.give(id)
	hud.show_toast("بیرون‌بر: " + Items.name_fa(id) + " در کیفت گذاشته شد.")

## Sit on a café/restaurant chair and eat what is in hand; the dish is put on the table.
func eat_at_table(pr: Prop) -> void:
	var id := GameState.held
	if id == "" or _eating:
		return
	GameState.held = ""
	player.drop_held(false)
	var yaw: float = pr.global_rotation.y
	player.sit(pr, pr.to_global(pr.seat_pos) + Vector3(0, 0.05, 0), yaw)
	var dish := Items.make(id)
	dish.scale = Vector3.ONE * 1.3
	get_tree().current_scene.add_child(dish)
	dish.global_position = pr.to_global(Vector3(0, 0.8, 0.5))
	dish.global_rotation = Vector3(0, yaw + PI, 0)
	dish.name = "TableDish"
	_eating = true
	for i in 3:
		player.model.set_arm_pose("eat", true, 0.2)
		await get_tree().create_timer(0.8).timeout
		player.model.set_arm_pose("", false, 0.25)
		await get_tree().create_timer(0.4).timeout
	_eating = false
	if consume_item(id):
		GameState.eat(10.0)        # sitting down for a meal: a little extra
		GameState.energy = clamp(GameState.energy + 6.0, 0.0, 100.0)
		hud.show_toast("نوش جان! نشسته غذا خوردی: +سیری و +انرژی بیشتر.")
	GameState.eat_in = ""
	if is_instance_valid(dish):
		get_tree().create_timer(4.0).timeout.connect(func(): if is_instance_valid(dish): dish.queue_free())
	save_now(false)

## Barber: choose a haircut / beard style; the look changes at once.
func open_barber(pr = null, title := "آرایشگاه") -> void:
	if pr != null:
		var p: Prop = pr
		player.sit(p, p.to_global(p.seat_pos) + Vector3(0, 0.05, 0), p.global_rotation.y)
	var g := str(GameState.appearance.get("gender", "m"))
	hud.open_menu(title, "آرایشگر: " + str(ShopCatalog.GREET.barber), ShopCatalog.barber_items(g), _buy_haircut)

func _buy_haircut(it: Dictionary) -> void:
	var id := str(it.id)
	if not GameState.pay(int(it.price), it.name):
		return
	log_tx(it.name + "  -" + GameState.fa_money(int(it.price)))
	if id.begins_with("hair:"):
		GameState.appearance["hair"] = id.substr(5)
	elif id.begins_with("beard:"):
		GameState.appearance["beard"] = id.substr(6)
	player.model.apply_appearance(GameState.appearance)
	hud.close_menu()
	hud.show_toast("مبارک باشه! " + it.name)
	save_now(false)

## v0.5 clothes shop: take garments off a rail, try them on in the fitting room mirror, then pay.
func try_on_rack(slot: String) -> void:
	if city.points.has("fitting"):
		player.teleport(city.points["fitting"], city.points["fitting_yaw"])
	hud.open_wardrobe("shop", "اتاق پرو — پوشاک آریا", _on_wardrobe_done)
	var d = hud.menu_panel
	if d is Dresser:
		var ok_slot := false
		for t in d._tab_defs():
			if t[0] == slot:
				ok_slot = true
		d._select_tab(slot if ok_slot else "top")
	_tip_once("fitting", "از رگال برداشتی و رفتی اتاق پرو. لباس‌ها را امتحان کن؛ فقط چیزهایی که نداری پول دارند.")

## v0.5 mosque: kneel on a prayer rug facing the qibla; calm, a little energy and health back.
func pray(pr: Prop) -> void:
	if _eating:
		return
	stow_item(true)
	var yaw: float = pr.global_rotation.y
	player.sit(pr, pr.to_global(pr.seat_pos) + Vector3(0, -0.35, 0), yaw)
	_eating = true
	hud.show_toast("در حال نماز...")
	await get_tree().create_timer(4.0).timeout
	_eating = false
	GameState.energy = clamp(GameState.energy + 15.0, 0.0, 100.0)
	GameState.health = clamp(GameState.health + 5.0, 0.0, 100.0)
	GameState.minutes += 10
	player.stand_up()
	hud.show_toast("قبول باشه. آرامش گرفتی: +۱۵ انرژی، +۵ سلامتی.")

func _on_wardrobe_done(look: Dictionary, cost: int, d) -> void:
	if cost > 0:
		if not GameState.pay(cost, "خرید لباس"):
			return
		log_tx("پوشاک آریا  -" + GameState.fa_money(cost))
	for id in d.items_in(look):
		GameState.own(id)
	GameState.appearance = look
	player.model.apply_appearance(GameState.appearance)
	Network.update_profile(GameState.player_name, GameState.appearance)
	hud.close_menu()
	hud.show_toast("لباس جدید پوشیدی!" if cost > 0 else "لباس عوض شد.")
	save_now(false)

func open_closet() -> void:
	if player.vehicle != null:
		hud.show_toast("اول از ماشین پیاده شو.")
		return
	hud.open_wardrobe("closet", "کمد لباس", _on_wardrobe_done)

func _shop_title(kind: String) -> String:
	return {"supermarket": "هایپرمارکت ستاره", "restaurant": "کبابی حاج‌علی", "clothes": "پوشاک آریا",
		"phone": "موبایل پارسیان", "hospital": "پذیرش بیمارستان", "hostel": "مسافرخانه آسایش"}.get(kind, "")

func _night_id() -> int:
	return GameState.day if GameState.minutes >= 12 * 60 else GameState.day - 1

# ------------------------------------------------------------ sleeping / hospital
func _ask_sleep(where: String) -> void:
	var h := GameState.minutes / 60.0
	if h >= 7.0 and h < 19.0:
		hud.show_toast("الان روز است؛ بعد از ساعت ۱۹ می‌توانی بخوابی.")
		return
	hud.confirm("می‌خواهی تا صبح بخوابی؟", "بخواب", func(): go_to_sleep(false, where))

func go_to_sleep(forced: bool, where := "") -> void:
	if sleeping:
		return
	sleeping = true
	if where == "":
		where = "hostel" if GameState.has_room(_night_id()) else "bus"
	var msg := "از خستگی خوابت برد..." if forced else "خوابیدی..."
	hud.do_fade(func():
		if player.vehicle:
			player.exit_vehicle()
		if GameState.minutes >= 12 * 60:
			GameState.day += 1
		GameState.minutes = 7 * 60.0
		GameState.hunger = max(0.0, GameState.hunger - 15.0)
		GameState.thirst = max(0.0, GameState.thirst - 20.0)
		GameState.energy = 100.0 if where == "hostel" else 70.0
		if where == "hostel":
			player.teleport(city.points["hostel"], city.points["hostel_yaw"])
			GameState.health = min(100.0, GameState.health + 30.0)
		else:
			player.teleport(city.points["bus"], city.points["bus_yaw"])
			GameState.health = min(100.0, GameState.health + 5.0)
		sleeping = false
		save_now(false)
		if where == "bus":
			hud.show_toast("صبح شد. دوباره در ایستگاه اتوبوس بیدار شدی.")
			_tip_once("bus_wake", "چون جایی برای خواب نداشتی، در ایستگاه اتوبوس بیدار شدی. با پول بیشتر می‌توانی در مسافرخانه بخوابی.")
		else:
			hud.show_toast("صبح بخیر! در مسافرخانه بیدار شدی.")
	, msg + "\nصبح روز " + GameState.fa_num(GameState.day + (1 if GameState.minutes >= 720 else 0)))

func injure(dmg: int, reason: String) -> void:
	if not playing or sleeping:
		return
	GameState.health -= dmg
	hud.show_toast(reason + "  (-" + GameState.fa_num(dmg) + " سلامتی)")
	if GameState.health <= 0.0:
		_go_hospital()

func _go_hospital() -> void:
	sleeping = true
	if not exam.is_empty():
		_exam_fail("آسیب دیدی.")
	hud.do_fade(func():
		if player.vehicle:
			player.exit_vehicle()
		player.teleport(city.points["hospital"], city.points["hospital_yaw"])
		GameState.health = 60.0
		GameState.minutes = fmod(GameState.minutes + 120.0, 1440.0)
		var bill: int = min(10000, max(GameState.money, 0))
		if bill > 0:
			GameState.add_money(-bill, "هزینه بیمارستان")
			log_tx("بیمارستان  -" + GameState.fa_money(bill))
		sleeping = false
		_tip_once("hospital", "در بیمارستان به هوش آمدی. هزینه درمان از حسابت کم شد.\nمراقب ماشین‌ها باش و غذا بخور!")
	, "از هوش رفتی...\nبیمارستان شهدا")

# ------------------------------------------------------------ driving school
func _school_menu() -> void:
	if GameState.has_license:
		hud.confirm("مربی: «تو که گواهینامه‌ات را گرفته‌ای! برو با اسنپ کار کن.»", "باشه", func(): pass, "")
		return
	if not GameState.school_paid:
		hud.confirm("مربی: «سلام! ثبت‌نام دوره و آزمون‌ها ۳۰٬۰۰۰ تومان است.\nاول آیین‌نامه (کتبی)، بعد امتحان عملی در خیابان.»", "ثبت‌نام (۳۰٬۰۰۰)", func():
			if GameState.pay(30000, "ثبت‌نام آموزشگاه"):
				log_tx("آموزشگاه رانندگی  -" + GameState.fa_money(30000))
				GameState.school_paid = true
				_start_quiz())
		return
	if not GameState.theory_passed:
		hud.confirm("مربی: «آماده آزمون آیین‌نامه‌ای؟ ۵ سؤال؛ باید حداقل ۴ تا را درست جواب بدهی.»", "شروع آزمون", _start_quiz)
		return
	hud.confirm("مربی: «آیین‌نامه را قبول شدی. سوار ماشین آموزشی جلوی در شو تا امتحان عملی شروع شود.»", "باشه", func(): _prepare_practical(), "")

func _start_quiz() -> void:
	var pool := range(QUESTIONS.size())
	pool.shuffle()
	var qs := []
	for i in 5:
		var q: Dictionary = QUESTIONS[pool[i]]
		var order := [0, 1, 2]
		order.shuffle()
		var ans := []
		var correct := 0
		for j in 3:
			ans.append(q.a[order[j]])
			if order[j] == 0:
				correct = j
		qs.append({"q": q.q, "a": ans, "c": correct})
	quiz = {"qs": qs, "i": 0, "score": 0}
	if GameState.tutorial_step == 6:
		GameState.tutorial_step = 7
	_show_quiz_q()

func _show_quiz_q() -> void:
	hud.open_quiz(quiz.qs[quiz.i], quiz.i, quiz.qs.size(), _on_quiz_answer)

func _on_quiz_answer(i: int) -> void:
	var q: Dictionary = quiz.qs[quiz.i]
	if i == q.c:
		quiz.score += 1
		hud.show_toast("درست!")
	else:
		hud.show_toast("غلط! جواب درست: " + q.a[q.c])
	quiz.i += 1
	if quiz.i < quiz.qs.size():
		_show_quiz_q()
		return
	hud.close_quiz()
	if quiz.score >= 4:
		GameState.theory_passed = true
		hud.confirm("قبول شدی! (" + GameState.fa_num(quiz.score) + " از ۵)\nحالا امتحان عملی: سوار ماشین آموزشی جلوی آموزشگاه شو و از ستون‌های سبز رد شو.", "برویم", func(): _prepare_practical(), "")
	else:
		hud.confirm("رد شدی (" + GameState.fa_num(quiz.score) + " از ۵). دوباره با مربی صحبت کن تا آزمون تکرار شود (رایگان).", "باشه", func(): pass, "")
	save_now(false)

func _prepare_practical() -> void:
	if school_car.driver == null:
		school_car.global_transform = Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(12, 0.6, -5.6))
		school_car.linear_velocity = Vector3.ZERO
		school_car.angular_velocity = Vector3.ZERO
	exam = {"running": false, "cp": 0, "time": 0.0, "crashes": 0, "speeding": 0.0, "ready": true}
	set_target(school_car.global_position)
	GameState.tutorial_step = max(GameState.tutorial_step, 8)

func _update_exam(delta: float) -> void:
	if exam.is_empty():
		return
	if not exam.running:
		if player.vehicle == school_car:
			exam.running = true
			exam.cp = 0
			exam.time = 0.0
			exam.crashes = 0
			school_car.crash_count = 0
			set_target(SCHOOL_CP[0])
			hud.show_tip("امتحان عملی شروع شد!\nاز داخل ستون‌های سبز به ترتیب عبور کن. سمت راست خیابان برانید، سرعت حداکثر ۶۰ کیلومتر، کمتر از ۳ تصادف و زیر ۳ دقیقه.")
		else:
			hud.set_objective("سوار «ماشین آموزشی» (زرد روی سقف) جلوی آموزشگاه شو")
		return
	exam.time += delta
	var car := school_car
	if car.speed_kmh() > 62.0:
		exam.speeding += delta
		if exam.speeding > 6.0:
			_exam_fail("بیش از حد سرعت رفتی.")
			return
	var cp: Vector3 = SCHOOL_CP[exam.cp]
	var d := Vector2(car.global_position.x - cp.x, car.global_position.z - cp.z).length()
	hud.set_objective("امتحان عملی: ایست بازرسی " + GameState.fa_num(exam.cp + 1) + " از " + GameState.fa_num(SCHOOL_CP.size()) +
		"  —  " + GameState.fa_num(int(d)) + " متر  —  زمان " + GameState.fa_num(int(180 - exam.time)))
	if d < 6.0:
		exam.cp += 1
		if exam.cp >= SCHOOL_CP.size():
			_exam_pass()
			return
		set_target(SCHOOL_CP[exam.cp])
	if exam.time > 180.0:
		_exam_fail("وقت تمام شد.")

func _exam_pass() -> void:
	exam = {}
	set_target(null)
	GameState.has_license = true
	GameState.tutorial_step = 9
	hud.set_objective("")
	GameState.send_message("آموزشگاه ایمان", "تبریک! در امتحان عملی قبول شدی و گواهینامه پایه ۳ صادر شد.")
	hud.confirm("تبریک " + GameState.player_name + "! گواهینامه گرفتی 🎉\nحالا می‌توانی راننده اسنپ شوی: گوشی ← اسنپ ← آنلاین شو.", "عالی", func(): pass, "")
	save_now(false)

func _exam_fail(reason: String) -> void:
	if exam.is_empty():
		return
	exam = {}
	set_target(null)
	hud.set_objective("")
	hud.confirm("در امتحان عملی رد شدی: " + reason + "\nبا مربی صحبت کن تا دوباره امتحان بدهی (رایگان).", "باشه", func(): pass, "")

# ------------------------------------------------------------ Snap
func snap_toggle() -> void:
	if not GameState.has_license:
		return
	snap_online = not snap_online
	if not snap_online:
		_cancel_snap_job()
		snap_job_text = ""
		hud.set_objective("")
	else:
		snap_wait = 3.0
		snap_job_text = "دنبال مسافر می‌گردیم..."
		if player.vehicle == null:
			hud.show_toast("برای گرفتن مسافر باید سوار یک ماشین شوی.")

func _cancel_snap_job() -> void:
	if snap_job.has("passenger") and is_instance_valid(snap_job.passenger):
		snap_job.passenger.queue_free()
	snap_job = {}
	if exam.is_empty():
		set_target(null)

func _update_snap(delta: float) -> void:
	if not snap_online or not exam.is_empty():
		if GameState.tutorial_step == 9 and exam.is_empty():
			hud.set_objective("گوشی ← اسنپ ← آنلاین شو و یک مسافر جابه‌جا کن")
		return
	var car := player.vehicle
	if snap_job.is_empty():
		hud.set_objective("اسنپ: آنلاین — " + ("منتظر درخواست سفر..." if car else "سوار یک ماشین شو"))
		if car == null:
			return
		snap_wait -= delta
		if snap_wait <= 0.0:
			_new_snap_job()
		return
	var pp := car.global_position if car else player.global_position
	if snap_job.stage == "pickup":
		var d := pp.distance_to(snap_job.pickup)
		snap_job_text = "مسافر منتظر است: " + GameState.fa_num(int(d)) + " متر"
		hud.set_objective("اسنپ: برو سراغ مسافر (ستون سبز) — " + GameState.fa_num(int(d)) + " متر. کنارش توقف کن.")
		if car and d < 7.0 and car.speed_kmh() < 6.0:
			snap_job.passenger.visible = false
			snap_job.stage = "ride"
			set_target(snap_job.dest, Color(1.0, 0.85, 0.1))
			hud.show_toast("مسافر سوار شد: «سلام، لطفاً سریع‌تر برسونید!»")
	elif snap_job.stage == "ride":
		var d2 := pp.distance_to(snap_job.dest)
		snap_job_text = "مقصد: " + GameState.fa_num(int(d2)) + " متر — کرایه " + GameState.fa_money(snap_job.fare)
		hud.set_objective("اسنپ: مسافر را به مقصد ببر (ستون زرد) — " + GameState.fa_num(int(d2)) + " متر")
		if car and d2 < 7.0 and car.speed_kmh() < 6.0:
			var fare: int = snap_job.fare
			GameState.add_money(fare, "کرایه اسنپ")
			GameState.snap_rides += 1
			GameState.snap_earned += fare
			log_tx("کرایه اسنپ  +" + GameState.fa_money(fare))
			var pas: Humanoid = snap_job.passenger
			pas.global_position = snap_job.dest + Vector3(0, 0, 0)
			pas.visible = true
			get_tree().create_timer(6.0).timeout.connect(pas.queue_free)
			snap_job = {}
			set_target(null)
			snap_wait = 6.0
			snap_job_text = "سفر تمام شد! منتظر درخواست بعدی..."
			GameState.send_message("اسنپ", "سفر با موفقیت انجام شد. " + GameState.fa_money(fare) + " به حسابت واریز شد. امتیاز مسافر: ۵ ستاره")
			if GameState.tutorial_step == 9:
				GameState.tutorial_step = 10
				hud.set_objective("")
				hud.show_tip("آفرین! اولین سفر اسنپ را تمام کردی.\nحالا آزادی: پول جمع کن، غذا بخور، لباس بخر و شب‌ها جایی برای خواب پیدا کن.\n(بخش آنلاین و نقش‌های پلیس/قاچاقچی در نسخه‌های بعدی می‌آید.)")
			save_now(false)

func _new_snap_job() -> void:
	var car := player.vehicle
	var best := []
	for p in pickup_points:
		var d: float = p.distance_to(car.global_position)
		if d > 35.0 and d < 140.0:
			best.append(p)
	if best.is_empty():
		best = pickup_points
	var pick: Vector3 = best[randi() % best.size()]
	var dests := []
	for p in pickup_points:
		if p.distance_to(pick) > 90.0:
			dests.append(p)
	var dest: Vector3 = dests[randi() % dests.size()]
	var h := Humanoid.new()
	add_child(h)
	var prng := RandomNumberGenerator.new()
	prng.randomize()
	h.apply_appearance(Humanoid.random_look(prng))
	h.global_position = pick
	h.wave = true
	var fare := int(round((6000.0 + pick.distance_to(dest) * 90.0) / 1000.0)) * 1000
	snap_job = {"stage": "pickup", "pickup": pick, "dest": dest, "passenger": h, "fare": fare}
	set_target(pick)
	GameState.send_message("اسنپ", "درخواست سفر جدید! کرایه: " + GameState.fa_money(fare) + ". مسافر کنار ستون سبز منتظر است.")
	hud.show_toast("درخواست سفر جدید — کرایه " + GameState.fa_money(fare))

# ------------------------------------------------------------ tutorial
func on_phone_opened() -> void:
	pass

func on_messages_read() -> void:
	if GameState.tutorial_step == 4:
		GameState.tutorial_step = 5

func _update_tutorial() -> void:
	match GameState.tutorial_step:
		1:
			hud.set_objective(_tut_move_text())
			if player.walked_total > 4.0:
				GameState.tutorial_step = 2
		2:
			hud.set_objective("آموزش ۲/۹: انگشتت را روی سمت راست صفحه بکش تا دوربین بچرخد")
			if player.cam_moved_total > 250.0:
				GameState.tutorial_step = 3
		3:
			hud.set_objective("آموزش ۳/۹: دکمه «دوربین» را بزن تا بین اول‌شخص و سوم‌شخص عوض شود")
			if _cam_toggles > 0:
				GameState.tutorial_step = 4
				get_tree().create_timer(2.0).timeout.connect(func():
					GameState.send_message("بنیامین", "فکر کنم بهتره بری گواهینامه بگیری"))
		4:
			hud.set_objective("آموزش ۴/۹: یک پیام ناشناس داری! دکمه «گوشی» (بالا چپ) ← «پیام‌ها»")
		5:
			hud.set_objective("آموزش ۵/۹: برو «آموزشگاه رانندگی ایمان» (ستون سبز) — از در وارد شو")
			if target_pos == null:
				set_target(Vector3(0, 0, -12))
			if current_building == "school":
				GameState.tutorial_step = 6
				set_target(null)
		6:
			hud.set_objective("آموزش ۶/۹: جلوی پیشخوان مربی برو و دکمه «صحبت با مربی» را بزن")
		7:
			hud.set_objective("آموزش ۷/۹: آزمون آیین‌نامه را قبول شو (با مربی صحبت کن)")
		8:
			if exam.is_empty() and GameState.theory_passed and not GameState.has_license:
				hud.set_objective("آموزش ۸/۹: امتحان عملی — با مربی صحبت کن یا سوار ماشین آموزشی شو")
				if player.vehicle == school_car:
					_prepare_practical()

# ============================================================ v3: hands, props, weapons, police
const PROP_TIPS := {
	"fridge": "یخچال! دکمه «باز کردن یخچال» را بزن تا در باز شود. هر خوراکی را برداری، توی دستت می‌آید.\nنان را بردار و ببر سمت توستر کنار یخچال.",
	"toaster": "توستر: نان را داخلش بگذار (تا ۲ تکه)، اهرم را پایین بزن و چند ثانیه صبر کن تا نان تست بپرد بیرون.",
	"kettle": "کتری برقی: روشنش کن، وقتی جوش آمد یک لیوان چای بریز. چای انرژی‌ات را بالا می‌برد.",
	"tv": "تلویزیون: روشنش کن و با «کانال بعدی» شبکه عوض کن.",
	"console": "کنسول بازی! بزن «بازی با کنسول» تا مینی‌بازی شروع شود. رکوردت ذخیره می‌شود.",
	"sofa": "مبل: بنشین و استراحت کن. نشستن کمی انرژی برمی‌گرداند. برای بلند شدن دکمه «بلند شو».",
	"bed": "تخت مسافرخانه: اگر هزینه امشب را داده باشی، شب‌ها اینجا بخواب تا صبح همین‌جا بیدار شوی.",
	"atm": "عابربانک: پول حسابت (کارت) را نقد کن. فروشنده‌های دکه و کوچه فقط پول نقد می‌گیرند.",
	"gun_dealer": "این فروشنده سلاح غیرقانونی می‌فروشد و فقط پول نقد می‌گیرد.\nسیبل‌های ته کوچه برای تمرین تیراندازی است. شلیک کنار مردم = ستاره پلیس!",
	"kiosk": "دکه روزنامه‌فروشی: خوراکی و نوشیدنی ارزان، فقط با پول نقد.",
}

func _update_v3(delta: float) -> void:
	_arrest_cd = max(0.0, _arrest_cd - delta)
	var in_car := player.vehicle != null
	# police follow a wanted player
	if GameState.wanted > 0:
		npcs.chase_target = player.global_position
	elif npcs.chase_target != null:
		npcs.chase_target = null
		npcs.call_off_police()
	# keep the 3D item in the hand in sync with the state
	if not in_car and GameState.held != player.held_id:
		if GameState.held == "":
			player.drop_held()
		else:
			player.hold(GameState.held)
	var h := GameState.held
	var gun := Items.is_gun(h) and not in_car
	var weap := Weapons.is_weapon(h) and not in_car
	hud.set_button("fire", weap, "ضربه" if Weapons.is_melee(h) else "شلیک")
	hud.set_button("aim", gun, "نشانه" if not player.aiming else "رها")
	hud.set_button("reload", gun, "خشاب")
	var use_lbl := ""
	if not in_car and h != "":
		match str(Items.def(h).get("kind", "")):
			"food": use_lbl = "خوردن"
			"drink": use_lbl = "نوشیدن"
			"med": use_lbl = "مصرف"
			"phone": use_lbl = "گوشی"
			"wallet": use_lbl = "کیف پول"
	hud.set_button("use", use_lbl != "", use_lbl)
	var use_icons := {"خوردن": "eat", "نوشیدن": "drop", "مصرف": "plus", "گوشی": "phone", "کیف پول": "cash"}
	hud.set_icon("use", str(use_icons.get(use_lbl, "eat")))
	hud.set_button("stow", h != "" and not in_car, "در کیف")
	hud.update_combat(weapons.ammo_text() if gun else "", gun or (weap and player.aiming))
	if not GameState.ui_blocking and not sleeping:
		if Input.is_action_just_pressed("fire") and weap:
			weapons.trigger()
		if Input.is_action_just_pressed("aim") and gun:
			player.set_aim(not player.aiming)
			_tip_once("aim", "حالت نشانه‌گیری: دوربین نزدیک می‌شود و تیر دقیقاً وسط علامت + می‌خورد. با کشیدن انگشت روی صفحه نشانه بگیر.")
		if Input.is_action_just_pressed("reload") and gun:
			weapons.reload()
		if Input.is_action_just_pressed("use") and use_lbl != "":
			use_held()
		if Input.is_action_just_pressed("stow") and h != "":
			stow_item()
	# nearest interactive prop -> context buttons (touch only, no keyboard needed)
	var acts: Array = []
	var np: Prop = null
	if player.sit_prop != null:
		acts = [["stand", "بلند شو"]]
		np = player.sit_prop
	elif not in_car and not _car_anim:
		np = _nearest_prop()
		if np:
			acts = np.actions(self)
	near_prop = np
	var sig := (str(np.get_instance_id()) if np else "") + str(acts)
	if sig != _ctx_sig:
		_ctx_sig = sig
		hud.set_context(acts, _on_ctx_action)
		if np and PROP_TIPS.has(np.kind):
			_tip_once("prop_" + np.kind, PROP_TIPS[np.kind])
	if player.sit_prop != null:
		GameState.energy = min(100.0, GameState.energy + delta * 0.15)

func _nearest_prop() -> Prop:
	var best: Prop = null
	var bd := 99.0
	for pr in city.props:
		if not is_instance_valid(pr) or pr.radius <= 0.0:
			continue
		var d: float = pr.global_position.distance_to(player.global_position)
		if d < pr.radius and d < bd and abs(pr.global_position.y - player.global_position.y) < 2.2:
			bd = d
			best = pr
	return best

func _on_ctx_action(aid: String) -> void:
	if aid == "stand":
		player.stand_up()
	elif near_prop:
		do_prop_action(near_prop, aid)
	_ctx_sig = ""

func do_prop_action(pr: Prop, aid: String) -> void:
	match aid:
		"wait":
			hud.show_toast("کمی صبر کن...")
		"hint":
			hud.show_toast("اول از یخچال یا سوپرمارکت نان بردار.")
		_:
			pr.do_action(aid, self)
	_ctx_sig = ""

func _on_prop_used(pr: Prop, aid: String) -> void:
	match aid:
		"popped":
			hud.show_toast("دینگ! نان تست آماده است.")
			_tip_once("toast_ready", "نان تست پرید بیرون. دکمه «برداشتن نان تست» را بزن.")
		"boiled":
			hud.show_toast("آب جوش آمد! حالا چای بریز.")
		"insert":
			_tip_once("toaster_press", "نان داخل توستر است. حالا «پایین زدن اهرم» را بزن.")
	_ctx_sig = ""

# ------------------------------------------------------------ hands
func hold_item(id: String) -> void:
	if player.vehicle != null or id == "":
		return
	if GameState.count(id) <= 0:
		hud.show_toast(Items.name_fa(id) + " نداری.")
		return
	if player.aiming:
		player.set_aim(false)
	GameState.held = id
	player.hold(id)
	var k := str(Items.def(id).get("kind", ""))
	match k:
		"food", "drink":
			_tip_once("hold_food", "یک خوراکی در دستت است. دکمه «" + ("نوشیدن" if k == "drink" else "خوردن") + "» را بزن، یا «در کیف» تا بعداً بخوری.")
		"weapon":
			if Items.is_gun(id):
				if not GameState.mag.has(id):
					GameState.mag[id] = 0
				_tip_once("hold_gun", "سلاح در دستت است. «شلیک» تیر می‌زند، «نشانه» دقیق نشانه می‌گیرد و «خشاب» پر می‌کند.\nفشنگ‌ها پایین صفحه نشان داده می‌شود. شلیک نزدیک مردم = ستاره پلیس.")
			else:
				_tip_once("hold_melee", "دکمه «ضربه» را بزن. زدن مردم یا پلیس جرم است.")
		"phone":
			_tip_once("hold_phone", "گوشی در دستت است. دکمه «گوشی» اپ‌ها را باز می‌کند: اسنپ، کیف پول، نقشه، دوربین و مخاطب‌ها.")
		"wallet":
			_tip_once("hold_wallet", "کیف پولت: پول نقد و کارت بانکی را نشان می‌دهد.")

func stow_item(silent := false) -> void:
	if GameState.held == "":
		return
	var id := GameState.held
	GameState.held = ""
	player.drop_held()
	if not silent:
		hud.show_toast(Items.name_fa(id) + " را در کیف گذاشتی.")

func use_held() -> void:
	var id := GameState.held
	match str(Items.def(id).get("kind", "")):
		"food", "drink", "med":
			if _eating:
				return
			_eating = true
			_play_eat_anim()
			await get_tree().create_timer(1.0).timeout
			_eating = false
			consume_item(id)
		"phone":
			hud.toggle_phone()
		"wallet":
			hud.open_wallet()
		"weapon":
			weapons.trigger()

## Applies an item's food / drink / energy and removes one from the bag.
func consume_item(id: String) -> bool:
	if not Items.is_consumable(id) or not GameState.take(id):
		return false
	var d := Items.def(id)
	GameState.eat(float(d.get("food", 0)))
	GameState.thirst = clamp(GameState.thirst + float(d.get("drink", 0)), 0.0, 100.0)
	GameState.energy = clamp(GameState.energy + float(d.get("energy", 0)), 0.0, 100.0)
	if d.get("kind", "") == "med":
		GameState.health = clamp(GameState.health + float(d.get("heal", 0)), 0.0, 100.0)
		hud.show_toast(Items.name_fa(id) + " — سلامتی: " + GameState.fa_num(int(GameState.health)))
	else:
		hud.show_toast("نوش جان! " + Items.name_fa(id))
	if GameState.held == id and GameState.count(id) <= 0:
		stow_item(true)
	return true

func _play_eat_anim() -> void:
	if player.vehicle != null or player.model == null:
		return
	var back := str(Items.def(GameState.held).get("pose", "hold")) if GameState.held != "" else ""
	player.model.set_arm_pose("eat", true, 0.2)
	await get_tree().create_timer(0.9).timeout
	if GameState.held != "" and back != "":
		player.model.set_arm_pose(back, true, 0.25)
	else:
		player.model.set_arm_pose("", false, 0.25)

# ------------------------------------------------------------ sitting / bed / console
func sit_on(pr: Prop) -> void:
	stow_item(true)
	var yaw: float = pr.global_rotation.y + (PI / 2.0 if pr.kind == "bed" else 0.0)
	var at: Vector3 = pr.to_global(pr.seat_pos)
	player.sit(pr, at + Vector3(0, 0.05, 0), yaw)
	hud.show_toast("نشستی. برای بلند شدن «بلند شو» را بزن.")

func sleep_in_bed(_pr: Prop) -> void:
	if GameState.has_room(_night_id()):
		_ask_sleep("hostel")
	else:
		hud.show_toast("این تخت مال مسافرخانه است؛ اول در پذیرش هزینه یک شب را بده.")

func open_console_game(_pr) -> void:
	_tip_once("console_game", "مینی‌بازی «شکار ستاره»: ۲۰ ثانیه وقت داری روی هر ستاره‌ای که ظاهر می‌شود بزنی.")
	hud.open_console_game(on_console_score)

func on_console_score(score: int) -> void:
	GameState.energy = max(0.0, GameState.energy - 2.0)
	if score > GameState.console_best:
		GameState.console_best = score
		hud.show_toast("رکورد جدید کنسول: " + GameState.fa_num(score))
	else:
		hud.show_toast("امتیاز: " + GameState.fa_num(score) + " — رکورد: " + GameState.fa_num(GameState.console_best))

# ------------------------------------------------------------ cash: ATM, gun seller, kiosk
func open_atm() -> void:
	hud.open_atm()

func atm_withdraw(v: int) -> bool:
	if not GameState.pay(v, "برداشت از عابربانک"):
		return false
	GameState.cash += v
	log_tx("برداشت نقدی  -" + GameState.fa_money(v))
	hud.show_toast(GameState.fa_money(v) + " نقد گرفتی. نقد در کیف: " + GameState.fa_money(GameState.cash))
	return true

func atm_deposit() -> bool:
	if GameState.cash <= 0:
		hud.show_toast("پول نقدی نداری.")
		return false
	var v := GameState.cash
	GameState.cash = 0
	GameState.add_money(v, "واریز به حساب")
	log_tx("واریز نقدی  +" + GameState.fa_money(v))
	return true

const GUN_SHOP := ["pistol", "revolver", "smg", "shotgun", "rifle", "bat", "knuckles",
	"ammo_pistol", "ammo_revolver", "ammo_smg", "ammo_shotgun", "ammo_rifle"]
const KIOSK := ["water", "juice", "doogh", "puff", "chips", "apple", "falafel"]

func _shop_list(ids: Array) -> Array:
	var out := []
	for id in ids:
		var d := Items.def(id)
		if d.is_empty():
			continue
		var it := {"id": id, "name": d.name, "price": int(d.price), "button": "خرید نقدی"}
		if d.kind == "weapon" and Items.is_gun(id):
			it["desc"] = "خشاب " + GameState.fa_num(int(Weapons.STATS[id].mag)) + " تیر" + ("  (داری)" if GameState.count(id) > 0 else "")
		elif d.kind == "weapon":
			it["desc"] = "سلاح سرد" + ("  (داری)" if GameState.count(id) > 0 else "")
		out.append(it)
	return out

func open_gun_shop() -> void:
	if GameState.wanted > 0:
		hud.show_toast("فروشنده: «پلیس دنبالته! برو، بعداً بیا.»")
		return
	hud.open_menu("فروشندهٔ کوچه", "«هیس... فقط نقد. نقد توی کیفت: " + GameState.fa_money(GameState.cash) + "»", _shop_list(GUN_SHOP), _buy_gun)

func _buy_gun(it: Dictionary) -> void:
	var id: String = it.id
	var d := Items.def(id)
	if d.kind == "weapon" and GameState.count(id) > 0:
		hud.show_toast("این سلاح را داری.")
		return
	if d.kind == "ammo" and GameState.count(str(d.ammo_for)) <= 0:
		hud.show_toast("اول سلاحش را بخر.")
		return
	if not GameState.pay_cash(int(d.price), d.name):
		return
	if d.kind == "ammo":
		var w := str(d.ammo_for)
		GameState.ammo[w] = int(GameState.ammo.get(w, 0)) + int(d.amount)
		hud.show_toast(d.name + " خریدی.")
	else:
		GameState.give(id)
		if Items.is_gun(id):
			GameState.mag[id] = int(Weapons.STATS[id].mag)
		hold_item(id)
		hud.show_toast(d.name + " خریدی — توی دستت است.")
	hud.close_menu()
	open_gun_shop()

func open_kiosk() -> void:
	hud.open_menu("دکه روزنامه", "«بفرما! فقط نقد.» نقد: " + GameState.fa_money(GameState.cash), _shop_list(KIOSK), _buy_kiosk)

func _buy_kiosk(it: Dictionary) -> void:
	if not GameState.pay_cash(int(it.price), it.name):
		return
	GameState.give(str(it.id))
	hud.show_toast(it.name + " در کیفت گذاشته شد.")
	hud.close_menu()
	open_kiosk()

# ------------------------------------------------------------ crime & police
func on_target_hit() -> void:
	range_hits += 1
	if range_hits == 1:
		_tip_once("target", "زدی! سیبل می‌افتد و دوباره بلند می‌شود. تیراندازی به سیبل جرم نیست.")
	if range_hits % 5 == 0:
		hud.show_toast("تیرانداز خوبی شدی! " + GameState.fa_num(range_hits) + " سیبل زدی.")

func on_wanted_changed(before: int) -> void:
	npcs.dispatch_police(player.global_position, GameState.wanted)
	hud.show_toast("پلیس دنبالت است! ستاره‌ها: " + GameState.fa_num(GameState.wanted))
	if before == 0:
		_tip_once("wanted", "ستاره پلیس گرفتی! مأموران به سمتت می‌آیند و اگر به تو برسند دستگیر می‌شوی.\nفرار کن و دور بمان؛ ستاره‌ها با گذشت زمان کم می‌شوند.")

func _on_arrest() -> void:
	if _arrest_cd > 0.0 or GameState.wanted <= 0 or sleeping:
		return
	_arrest_cd = 12.0
	sleeping = true
	var fine: int = min(30000 * GameState.wanted, max(GameState.money, 0))
	var lost := ""
	for id in GameState.inventory.keys():
		if Items.def(id).get("kind", "") == "weapon":
			lost = Items.name_fa(id) if lost == "" else lost + "، " + Items.name_fa(id)
			GameState.inventory.erase(id)
	if Weapons.is_weapon(GameState.held):
		stow_item(true)
	GameState.wanted = 0
	npcs.chase_target = null
	npcs.call_off_police()
	hud.do_fade(func():
		if player.vehicle:
			player.exit_vehicle()
		player.teleport(city.points["bus"], city.points["bus_yaw"])
		if fine > 0:
			GameState.add_money(-fine, "جریمه پلیس")
			log_tx("جریمه پلیس  -" + GameState.fa_money(fine))
		GameState.minutes = fmod(GameState.minutes + 180.0, 1440.0)
		sleeping = false
		GameState.send_message("پلیس راهور و امنیت", "پرونده شما بسته شد. جریمه: " + GameState.fa_money(fine) + (("\nضبط شد: " + lost) if lost != "" else ""))
		_tip_once("arrested", "دستگیر شدی! جریمه از حسابت کم شد و سلاح‌ها ضبط شد. بعد از چند ساعت آزادت کردند.")
	, "دستگیر شدی...\nکلانتری محله")

# ------------------------------------------------------------ phone camera
func take_photo() -> String:
	await RenderingServer.frame_post_draw
	var tex := get_viewport().get_texture()
	var img: Image = tex.get_image() if tex else null
	if img == null or img.is_empty():
		return ""
	DirAccess.make_dir_recursive_absolute("user://photos")
	img.resize(int(img.get_width() / 3.0), int(img.get_height() / 3.0))
	GameState.photos += 1
	var p := "user://photos/photo_%d.png" % GameState.photos
	img.save_png(p)
	_tip_once("photo", "عکس گرفتی! همه عکس‌ها در «گالری» گوشی هستند.")
	return p


# ============================================================ v3: experimental online (Network autoload)
## Other players: peer id -> Humanoid with a name label. Only position, rotation, animation
## state and outfit are synced; money, items, jobs and everything else stay local.
var remote := {}

func _online_hook() -> void:
	Network.player_joined.connect(_on_remote_joined)
	Network.player_left.connect(_on_remote_left)
	Network.snapshot_received.connect(_on_snapshot)
	Network.status_changed.connect(func(t): if hud: hud.on_online_status(t))
	Network.chat_received.connect(func(fn, tx): if hud: hud.show_toast("💬 " + str(fn) + ": " + str(tx)))

func _on_remote_joined(id: int, pname: String, look: Dictionary) -> void:
	var h: Humanoid = remote.get(id, null)
	if h == null:
		h = Humanoid.new()
		h.name = "Remote_%d" % id
		add_child(h)
		var lbl := Label3D.new()
		lbl.name = "NameLabel"
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.position = Vector3(0, 2.15, 0)
		lbl.font_size = 44
		lbl.outline_size = 10
		lbl.modulate = Color(1, 0.95, 0.65)
		lbl.no_depth_test = true
		lbl.fixed_size = false
		h.add_child(lbl)
		remote[id] = h
		h.position = city.points["bus"] if city else Vector3.ZERO
	h.apply_appearance(Humanoid.normalize(look))
	(h.get_node("NameLabel") as Label3D).text = pname
	h.set_meta("pname", pname)

func _on_remote_left(id: int) -> void:
	if remote.has(id):
		hud.show_toast(str(remote[id].get_meta("pname", "بازیکن")) + " از شهر رفت")
		remote[id].queue_free()
		remote.erase(id)

func _on_snapshot(states: Dictionary) -> void:
	for id in states:
		var h: Humanoid = remote.get(id, null)
		if h == null:
			continue
		var st: Array = states[id]
		h.set_meta("target", st[0])
		h.set_meta("tyaw", float(st[1]))
		h.walk_speed = float(st[2])
		var fl: int = int(st[3]) if st.size() > 3 else 0
		h.sitting = fl & Network.FLAG_SIT != 0
		h.driving = fl & Network.FLAG_DRIVE != 0
		h.visible = fl & Network.FLAG_HIDDEN == 0

func _update_online(delta: float) -> void:
	if not Network.is_active():
		return
	for id in remote:
		var h: Humanoid = remote[id]
		if h.has_meta("target"):
			var t: Vector3 = h.get_meta("target")
			h.position = t if h.position.distance_to(t) > 12.0 else h.position.lerp(t, min(1.0, 10.0 * delta))
			h.rotation.y = lerp_angle(h.rotation.y, float(h.get_meta("tyaw")), min(1.0, 10.0 * delta))
	if player:
		var fl := 0
		if player.sit_prop != null: fl |= Network.FLAG_SIT
		if player.vehicle != null: fl |= Network.FLAG_DRIVE
		if not playing: fl |= Network.FLAG_HIDDEN
		Network.set_local_state(player.global_position, player.model.global_rotation.y, player.model.walk_speed, fl)

# ============================================================ v0.6 school life (School, Textbooks)
var lesson := {}
var mod_actions := {}        # "mod:<id>" -> Callable (ModAPI.add_interaction)
var mod_api: ModAPI

func _begin_student() -> void:
	GameState.money = 20000
	GameState.sleep_spot = "hostel"
	GameState.hostel_paid_until = 999999          # you live with your family (the inn room stands in for home)
	GameState.school_year_start = 1
	GameState.tutorial_step = 0
	city.refresh_school()
	hud.do_fade(func():
		var n: Node3D = city.school_node
		player.teleport(n.to_global(Vector3(0, 0.3, 3.0)), n.global_rotation.y)
		player.yaw = n.global_rotation.y
		GameState.minutes = 7 * 60.0
		playing = true
		save_now(false)
		Network.update_profile(GameState.player_name, GameState.appearance)
	, "اول مهر — " + School.school_name(GameState.grade, str(GameState.appearance.gender)) + "\n" + School.grade_title())
	get_tree().create_timer(4.0).timeout.connect(func(): hud.show_tip("سال تحصیلی شروع شد، " + GameState.player_name + "!\n" +
		"شنبه تا چهارشنبه ساعت ۷:۳۰ صف صبحگاه است و سه زنگ درس داری (۸:۰۰، ۹:۴۵، ۱۱:۳۰).\n" +
		"اول به «دفتر مدرسه» برو و کتاب‌هایت را بگیر، بعد سر کلاس روی نیمکتت بنشین.\nغیبت و دیر رسیدن در کارنامه‌ات ثبت می‌شود."))

func _school_title() -> String:
	return School.school_name(GameState.grade, str(GameState.appearance.gender))

func _school_desk() -> void:
	if not School.is_student():
		hud.show_toast("این کلاس مال دانش‌آموزهاست. (سن ۶ تا ۱۸ — در ساخت شخصیت انتخاب می‌شود)")
		return
	var n: Node3D = city.school_node
	if player.sit_prop == null:
		player.sit(city.school_seat, n.to_global(City.K12_SEAT), n.global_rotation.y + PI)
	var k := School.day_kind()
	match k:
		"off":
			hud.show_toast("امروز " + School.WEEKDAYS[School.weekday()] + " است؛ مدرسه تعطیل است.")
			return
		"report":
			hud.show_toast("امروز روز کارنامه است. برو «دفتر مدرسه».")
			return
	if k == "class":
		var p := School.period_now()
		if p < 0:
			var np := School.next_period()
			if np < 0:
				hud.show_toast("کلاس‌های امروز تمام شد. فردا ساعت ۷:۳۰ صف صبحگاه.")
				return
			hud.confirm("هنوز زنگ نخورده.\n" + School.period_label(np) + ": " + str(School.SUBJECT_FA.get(School.subject_at(np), "")),
				"منتظر زنگ بمان", func():
					GameState.minutes = float(School.PERIODS[np][0])
					_school_desk(), "بلند شو", func(): player.stand_up())
			return
		var key := "%d:%d" % [GameState.day, p]
		if GameState.attended.has(key):
			hud.show_toast("این زنگ را گذراندی.")
			return
		_start_lesson(p)
	else:
		var left := []
		for sub in School.exam_subjects():
			if not GameState.attended.has("%d:e:%s" % [GameState.day, sub]):
				left.append(sub)
		if left.is_empty():
			hud.show_toast("امتحان‌های امروز را دادی. برو خانه درس بخوان!")
			return
		if GameState.minutes < 8 * 60:
			GameState.minutes = 8 * 60.0
		_start_exam(str(left[0]), k)

func _start_lesson(p: int) -> void:
	var sub := School.subject_at(p)
	var bk := ""
	for b in School.books():
		if str(b.s) == sub:
			bk = str(b.t)
			break
	var line := School.lesson_line(sub, GameState.grade)
	city.set_board(str(School.SUBJECT_FA.get(sub, sub)) + "\n" + line)
	if city.teacher:
		city.teacher.talking = true
	var late: bool = GameState.minutes > float(School.PERIODS[p][0]) + 10.0
	var hw_note := ""
	if GameState.homework.has(sub) and int(GameState.homework[sub]) < GameState.day:
		GameState.homework.erase(sub)
		School.add_mark(sub, "cont", 8.0)
		hw_note = "\n\nمعلم: «تکلیفت کو؟» (بدون تکلیف — نمرهٔ ۸ ثبت شد)"
	lesson = {"p": p, "s": sub, "kind": "cont", "late": late}
	var t := School.period_label(p) + " — " + str(School.SUBJECT_FA.get(sub, sub))
	if bk != "":
		t += "\nکتاب: " + bk
	t += "\n\nمعلم: «" + line + "»"
	if late:
		t += "\n\n(دیر رسیدی! از نمرهٔ این جلسه کم می‌شود.)"
	t += hw_note
	hud.confirm(t, "گوش دادن و پرسش کلاسی", func(): _run_quiz(3), "بعداً", func(): pass)

func _start_exam(sub: String, k: String) -> void:
	var names := {"exam1": "امتحان نوبت اول (دی)", "exam2": "امتحان نوبت دوم (خرداد)", "retake": "امتحان تجدیدی (شهریور)"}
	city.set_board("امتحان " + str(School.SUBJECT_FA.get(sub, sub)) + "\nسکوت را رعایت کنید")
	lesson = {"p": -1, "s": sub, "kind": k}
	hud.confirm(str(names.get(k, "امتحان")) + "\nدرس: " + str(School.SUBJECT_FA.get(sub, sub)) + "\nپنج سؤال، هر کدام ۴ نمره.", "شروع امتحان",
		func(): _run_quiz(5), "بعداً", func(): pass)

func _run_quiz(n: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	lesson["qs"] = School.questions(str(lesson.s), GameState.grade, n, rng)
	lesson["i"] = 0
	lesson["score"] = 0
	_show_school_q()

func _show_school_q() -> void:
	var title: String = {"cont": "پرسش کلاسی ", "hw": "تکلیف ", "konkur": "کنکور سراسری — "}.get(str(lesson.kind), "امتحان ") + str(School.SUBJECT_FA.get(str(lesson.s), ""))
	hud.open_quiz(lesson.qs[lesson.i], lesson.i, lesson.qs.size(), _on_school_answer, title)

func _on_school_answer(i: int) -> void:
	var q: Dictionary = lesson.qs[lesson.i]
	if i == int(q.c):
		lesson.score += 1
		hud.show_toast("آفرین، درست است!")
	else:
		hud.show_toast("نه — جواب درست: " + str(q.a[q.c]))
	lesson.i += 1
	if lesson.i < lesson.qs.size():
		_show_school_q()
		return
	hud.close_quiz()
	_finish_school_quiz()

func _finish_school_quiz() -> void:
	var n: int = lesson.qs.size()
	var mark: float = 20.0 * float(lesson.score) / float(n)
	# v0.7: study aids from the bookshop / stationery shop
	if str(lesson.kind) == "hw" and GameState.count("daftar") > 0:
		mark = minf(20.0, mark + 2.0)
	elif str(lesson.kind) != "hw" and GameState.count("kotob") > 0:
		mark = minf(20.0, mark + 1.5)
	if lesson.get("late", false):
		mark = maxf(0.0, mark - 2.0)
	var sub := str(lesson.s)
	var kind := str(lesson.kind)
	if kind != "konkur":
		School.add_mark(sub, "cont" if kind == "hw" else kind, mark)
	var nm := str(School.SUBJECT_FA.get(sub, sub))
	var shown := School.descriptive(mark) if GameState.grade <= 6 else (GameState.fa_num(snappedf(mark, 0.25)) + " از ۲۰")
	if kind == "hw":
		GameState.homework.erase(sub)
		GameState.minutes += 40.0
		GameState.energy = maxf(0.0, GameState.energy - 3.0)
		hud.confirm("تکلیف " + nm + " نوشته شد. نمره: " + shown + "\nفردا معلم دفترت را می‌بیند.", "باشه", func(): pass, "")
		save_now(false)
		return
	if kind == "konkur":
		_konkur_result(int(lesson.score), n)
		return
	if kind == "cont":
		GameState.homework[sub] = GameState.day
		GameState.attended["%d:%d" % [GameState.day, int(lesson.p)]] = true
		GameState.minutes = maxf(GameState.minutes, float(School.PERIODS[int(lesson.p)][1]))
		GameState.energy = maxf(0.0, GameState.energy - 4.0)
		hud.confirm("نمرهٔ پرسش کلاسی " + nm + ": " + shown + "\nتکلیف شب: تمرین‌های این درس (در خانه، کنار میز هال).\nزنگ تفریح! از بوفهٔ مدرسه خوراکی بخر یا برای زنگ بعد سر جایت بمان.", "باشه", func(): pass, "")
	else:
		GameState.attended["%d:e:%s" % [GameState.day, sub]] = true
		GameState.minutes += 45.0
		if kind == "retake":
			GameState.retake.erase(sub)
		hud.confirm("نمرهٔ امتحان " + nm + ": " + shown, "باشه", func():
			if kind == "retake" and GameState.retake.is_empty():
				_after_retake(), "")
	if city.teacher:
		city.teacher.talking = false
	city.set_board("")
	save_now(false)

## Called when the game clock passes a period end: missed classes count as absences.
func _school_tick(prev: float) -> void:
	if not School.is_student() or not playing:
		return
	var k := School.day_kind()
	if k == "class":
		for p in School.PERIODS.size():
			var e: int = School.PERIODS[p][1]
			if prev < e and GameState.minutes >= e and not GameState.attended.has("%d:%d" % [GameState.day, p]):
				GameState.absences += 1
				GameState.attended["%d:%d" % [GameState.day, p]] = true
				GameState.send_message("دفتر مدرسه", "غیبت در " + School.period_label(p) + " (" + str(School.SUBJECT_FA.get(School.subject_at(p), "")) +
					"). جمع غیبت‌ها: " + School.absences_fa())
	elif k == "exam1" or k == "exam2":
		var cut := 13 * 60
		if prev < cut and GameState.minutes >= cut:
			for sub in School.exam_subjects():
				if not GameState.attended.has("%d:e:%s" % [GameState.day, sub]):
					GameState.attended["%d:e:%s" % [GameState.day, sub]] = true
					School.add_mark(sub, k, 0.0)
					GameState.send_message("دفتر مدرسه", "در امتحان " + str(School.SUBJECT_FA.get(sub, "")) + " غایب بودی؛ نمره صفر ثبت شد.")
	if prev < School.ASSEMBLY and GameState.minutes >= School.ASSEMBLY and k != "off":
		hud.show_toast("ساعت ۷:۳۰ — صف صبحگاه مدرسه!")

## New game day: if the school year ended without collecting the report card, settle it.
func _school_new_day() -> void:
	if not School.is_student():
		return
	if GameState.day - GameState.school_year_start >= School.YEAR_DAYS:
		var r := School.report()
		var line := School.new_year((r.failed as Array).is_empty())
		GameState.send_message("دفتر مدرسه", "سال تحصیلی تمام شد. " + line)
		_after_promotion()

func _school_office() -> void:
	if not School.is_student():
		if GameState.age < 6:
			return
		var its := [{"id": "konkur", "name": "کنکور سراسری", "price": 0, "button": "شرکت",
			"desc": ("بهترین رتبه‌ات: " + GameState.fa_num(GameState.konkur_rank) + " — " + GameState.university) if GameState.konkur_rank > 0 else "ده سؤال از درس‌های پایهٔ دوازدهم؛ رتبه و قبولی دانشگاه"}]
		hud.open_menu(_school_title() + " — دفتر", "مدیر: «" + ("دیپلمت مبارک! " if GameState.graduated else "") + "کنکور سراسری را اینجا برگزار می‌کنیم.»", its, func(_it):
			hud.close_menu()
			_start_konkur())
		return
	var items := [
		{"id": "books", "name": "کتاب‌های درسی", "desc": School.grade_title() + " — " + GameState.fa_num(School.books().size()) + " کتاب", "price": 0, "button": "دیدن"},
		{"id": "today", "name": "برنامهٔ امروز", "desc": School.date_fa() + " — " + School.day_kind_fa(School.day_kind()), "price": 0, "button": "دیدن"},
		{"id": "card", "name": "کارنامه", "desc": ("امروز روز کارنامه است!" if School.day_kind() == "report" else "نمره‌های تا امروز"), "price": 0, "button": "دیدن"},
	]
	hud.open_menu(_school_title() + " — دفتر", "معاون: «سلام " + GameState.player_name + "! غیبت‌ها: " + School.absences_fa() + "»", items, _office_pick)

func _office_pick(it: Dictionary) -> void:
	match str(it.id):
		"books":
			_open_books()
		"today":
			hud.close_menu()
			var t := School.date_fa() + "\n" + School.day_kind_fa(School.day_kind()) + "\n"
			if School.day_kind() == "class":
				for p in 3:
					t += "\n" + School.period_label(p) + ": " + str(School.SUBJECT_FA.get(School.subject_at(p), ""))
			elif School.day_kind() in ["exam1", "exam2", "retake"]:
				for sub in School.exam_subjects():
					t += "\nامتحان " + str(School.SUBJECT_FA.get(sub, sub)) + " (از ساعت ۸)"
			hud.confirm(t, "باشه", func(): pass, "")
		"card":
			hud.close_menu()
			_show_report()

func _open_books() -> void:
	if not GameState.books_given:
		GameState.books_given = true
		hud.show_toast("بستهٔ کتاب‌های " + School.grade_title() + " را گرفتی!")
	var items := []
	for b in School.books():
		items.append({"id": "book", "name": str(b.t), "desc": ("کد کتاب " + School.fa_digits(str(b.code)) if str(b.code) != "" else "فهرست کتاب‌های پایه") + " — نسخهٔ رسمی (PDF)",
			"price": 0, "button": "باز کردن", "url": str(b.url)})
	hud.open_menu("کتاب‌های درسی " + School.grade_title(), "سال تحصیلی " + Textbooks.YEAR + " — از پایگاه رسمی کتاب‌های درسی (chap.sch.ir)", items,
		func(it: Dictionary): OS.shell_open(str(it.url)))

func _show_report() -> void:
	var r := School.report()
	var t := "کارنامهٔ " + School.grade_title() + "\n"
	for row in r.rows:
		var m: float = row.mark
		t += "\n" + str(row.name) + ": " + (School.descriptive(m) if GameState.grade <= 6 else GameState.fa_num(m))
	if GameState.grade > 6:
		t += "\n\nمعدل: " + GameState.fa_num(r.avg)
	t += "\nغیبت: " + School.absences_fa()
	if School.day_kind() != "report":
		hud.confirm(t + "\n\n(کارنامهٔ پایانی روز چهارشنبهٔ هفتهٔ پنجم داده می‌شود.)", "باشه", func(): pass, "")
		return
	var failed: Array = r.failed
	if failed.is_empty():
		t += "\n\nقبول شدی!" + (" 🌟 تشویقی گرفتی!" if r.honor else "")
		hud.confirm(t, "رفتن به پایهٔ بعد", func():
			var line := School.new_year(true)
			hud.show_toast(line)
			_after_promotion(), "")
	elif GameState.grade <= 6:
		hud.confirm(t + "\n\nمتأسفانه امسال باید تکرار شود.", "باشه", func():
			hud.show_toast(School.new_year(false))
			_after_promotion(), "")
	else:
		GameState.retake = failed.duplicate()
		var names := []
		for f in failed:
			names.append(str(School.SUBJECT_FA.get(f, f)))
		hud.confirm(t + "\n\nتجدیدی: " + "، ".join(names) + "\nجمعه (امتحان شهریور) دوباره امتحان بده.", "باشه", func(): pass, "")
	save_now(false)

func _after_retake() -> void:
	var still := []
	for s in School.subjects():
		if School.final_mark(s) < 10.0:
			still.append(s)
	var line := School.new_year(still.is_empty())
	hud.confirm("نتیجهٔ شهریور: " + line, "باشه", func(): _after_promotion(), "")

## After a new school year: grow up, new classmates, choose a track after grade 9.
func _after_promotion() -> void:
	player.apply_age(GameState.age)
	city.refresh_school()
	if GameState.grade >= 10 and GameState.track == "" and not GameState.graduated:
		var items := []
		for k in ["riazi", "tajrobi", "ensani"]:
			items.append({"id": k, "name": "رشتهٔ " + str(School.TRACK_FA[k]), "price": 0, "button": "انتخاب",
				"desc": {"riazi": "ریاضی، فیزیک، شیمی — مهندسی", "tajrobi": "زیست، شیمی، فیزیک — پزشکی", "ensani": "ادبیات، تاریخ، جامعه‌شناسی، فلسفه"}[k]})
		hud.open_menu("هدایت تحصیلی", "مشاور: «برای پایهٔ دهم رشته‌ات را انتخاب کن.»", items, func(it: Dictionary):
			GameState.track = str(it.id)
			hud.close_menu()
			hud.show_toast("رشتهٔ " + str(School.TRACK_FA[GameState.track]) + " — " + School.grade_title())
			save_now(false))
	save_now(false)

## v0.6: downloads a mod zip and installs it under user://mods (Mods menu).
func install_mod_url(url: String) -> void:
	if not (url.begins_with("http://") or url.begins_with("https://")) or not url.to_lower().contains(".zip"):
		hud.show_toast("لینک باید به یک فایل zip باشد.")
		return
	var req := HTTPRequest.new()
	add_child(req)
	var tmp := "user://mods/_download.zip"
	DirAccess.make_dir_recursive_absolute("user://mods")
	req.download_file = tmp
	req.request_completed.connect(func(result: int, code: int, _h, _b):
		req.queue_free()
		if result != HTTPRequest.RESULT_SUCCESS or code >= 400:
			hud.show_toast("دانلود نشد (کد " + str(code) + ")")
			return
		var err := ModLoader.install_zip(tmp)
		DirAccess.remove_absolute(tmp)
		if err != "":
			hud.show_toast("نصب نشد: " + err)
		else:
			hud.show_toast("ماد نصب شد! بازی را دوباره اجرا کن تا فعال شود."))
	hud.show_toast("در حال دانلود ماد…")
	if req.request(url) != OK:
		req.queue_free()
		hud.show_toast("دانلود شروع نشد.")

# ------------------------------------------------------------ v0.6 homework + konkur
# ------------------------------------------------------------ v0.8 metro
const METRO_FARE := 5000

func _metro_menu(from: int) -> void:
	var items := []
	for i in city.metro_points.size():
		if i == from:
			continue
		var mp: Dictionary = city.metro_points[i]
		var d: float = (mp.pos as Vector3).distance_to(city.metro_points[from].pos)
		items.append({"id": str(i), "name": "ایستگاه " + str(mp.name), "price": METRO_FARE,
			"desc": GameState.fa_num(int(3 + d / 60.0)) + " دقیقه با قطار", "button": "سوار شو"})
	hud.open_menu("مترو تهران — ایستگاه " + str(city.metro_points[from].name), "بلیت تک‌سفره: " + GameState.fa_money(METRO_FARE), items, _metro_ride.bind(from))

func _metro_ride(it: Dictionary, from: int) -> void:
	if not GameState.pay(METRO_FARE, "بلیت مترو"):
		return
	hud.close_menu()
	var to: Dictionary = city.metro_points[int(it.id)]
	var mins := 3.0 + (to.pos as Vector3).distance_to(city.metro_points[from].pos) / 60.0
	advance_minutes(mins)
	player.teleport(to.pos, to.yaw)
	hud.show_toast("🚇 با مترو رسیدی به ایستگاه " + str(to.name) + ".")
	save_now(false)

# ------------------------------------------------------------ v0.9 events (mods: "events", see GameEvents)
var _ev_t := 0.0
var _ev_on := {}          # event id -> true while active (for the once-a-night toast/message)
var home_event: Dictionary = {}   # the active event that decorates the home table

func is_yalda() -> bool:
	return not GameEvents.by_id("yalda").is_empty() and GameEvents.is_active(GameEvents.by_id("yalda"))

func _events_tick(delta: float) -> void:
	_ev_t -= delta
	if _ev_t > 0.0 or city == null:
		return
	_ev_t = 3.0
	var act := GameEvents.active()
	var ids := {}
	var home := {}
	var lantern = null
	for e in act:
		ids[str(e.id)] = true
		if home.is_empty() and str(e.get("home_model", "")) != "":
			home = e
		if lantern == null and e.get("decor", {}).has("lanterns"):
			lantern = Color(str(e.decor.lanterns))
		if not _ev_on.has(str(e.id)):
			if str(e.get("toast", "")) != "":
				hud.show_toast(str(e.toast))
			var msg = e.get("message", [])
			if typeof(msg) == TYPE_ARRAY and msg.size() == 2:
				GameState.send_message(str(msg[0]), str(msg[1]))
	_ev_on = ids
	if str(home.get("id", "")) != str(home_event.get("id", "")):
		home_event = home
		city.set_event_home(str(home.get("home_model", "")), str(home.get("menu", {}).get("prompt", "")))
	city.set_lanterns(lantern)

func _event_menu() -> void:
	var e := home_event
	var items := GameEvents.menu_items(e)
	if School.is_student() and not GameState.homework.is_empty():
		items.append({"id": "_hw", "name": "انجام تکلیف", "price": 0, "desc": "تکلیف شب", "button": "بنویس"})
	var mn: Dictionary = e.get("menu", {})
	hud.open_menu(str(mn.get("title", e.get("name", ""))), str(mn.get("subtitle", "")), items, _event_pick)

func _event_pick(it: Dictionary) -> void:
	if str(it.id) == "_hw":
		hud.close_menu()
		_do_homework()
		return
	var r := GameEvents.run_action(home_event, str(it.id))
	if r.has("text"):
		hud.close_menu()
		hud.confirm(str(r.text_title) + "\n\n" + str(r.text), str(r.ok), func(): pass, "")
		if bool(r.get("share", false)) and Network.is_active():
			Network.send_chat("«" + str(r.text_title) + "» گرفت:  " + str(r.text).replace("\n", " / "))
	else:
		if str(r.get("toast", "")) != "":
			hud.show_toast(str(r.toast))
		hud.open_menu(str(home_event.get("menu", {}).get("title", "")), str(home_event.get("menu", {}).get("subtitle", "")), GameEvents.menu_items(home_event), _event_pick)
	save_now(false)

## v0.7 gas station: 900 toman per percent of the tank.
const FUEL_PRICE := 900
var _fuel_asked := 0.0

func _refuel() -> void:
	var car = GameState.in_vehicle
	if car == null:
		hud.show_toast("با ماشین یا موتور زیر سایبان کنار پمپ بایست تا بنزین بزنی.")
		return
	var need: int = int(ceil(100.0 - float(car.fuel)))
	if need <= 2:
		hud.show_toast("باک پر است.")
		return
	var cost := need * FUEL_PRICE
	hud.confirm("سوخت‌گیری " + str(car.display_name) + "\n" + GameState.fa_num(need) + "٪ بنزین — " + GameState.fa_money(cost), "بزن، پر کن",
		_do_refuel.bind(car, cost), "نه", func(): pass)

func _do_refuel(car, cost: int) -> void:
	if GameState.pay(cost, "بنزین"):
		car.fuel = 100.0
		log_tx("بنزین  -" + GameState.fa_money(cost))
		hud.show_toast("باک پر شد. ⛽")

## Stopping a car under the canopy offers a refuel (once per stop).
func _fuel_tick(delta: float) -> void:
	_fuel_asked = maxf(0.0, _fuel_asked - delta)
	var car = GameState.in_vehicle
	if car == null or city == null or city.gas_zone.size == Vector3.ZERO:
		return
	if city.gas_zone.has_point(car.global_position) and car.speed_kmh() < 2.0 and float(car.fuel) < 97.0 and _fuel_asked <= 0.0 and not GameState.ui_blocking:
		_fuel_asked = 30.0
		_refuel()

func _do_homework() -> void:
	if not School.is_student():
		hud.show_toast("کنار میز هال: جای درس خواندن بچه‌های مدرسه‌ای.")
		return
	if GameState.homework.is_empty():
		hud.show_toast("امروز تکلیفی نداری. آفرین!")
		return
	var sub := str(GameState.homework.keys()[0])
	lesson = {"p": -1, "s": sub, "kind": "hw"}
	hud.confirm("تکلیف " + str(School.SUBJECT_FA.get(sub, sub)) + "\n" + School.lesson_line(sub, GameState.grade), "نوشتن تکلیف",
		func(): _run_quiz(3), "بعداً", func(): pass)

func _start_konkur() -> void:
	if GameState.track == "":
		var items := []
		for k in ["riazi", "tajrobi", "ensani"]:
			items.append({"id": k, "name": "گروه " + str(School.TRACK_FA[k]), "price": 0, "button": "انتخاب", "desc": ""})
		hud.open_menu("کنکور سراسری", "در کدام گروه آزمایشی شرکت می‌کنی؟", items, func(it: Dictionary):
			GameState.track = str(it.id)
			hud.close_menu()
			_start_konkur())
		return
	var subs: Array = {"riazi": ["math", "science", "farsi", "dini", "arabi", "english"], "tajrobi": ["science", "math", "farsi", "dini", "arabi", "english"],
		"ensani": ["farsi", "social", "arabi", "dini", "english", "math"]}[GameState.track]
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var qs := []
	for i in 10:
		var sub: String = subs[i % subs.size()]
		qs.append_array(School.questions(sub, 12, 1, rng))
	lesson = {"p": -1, "s": "", "kind": "konkur", "qs": qs, "i": 0, "score": 0}
	hud.confirm("کنکور سراسری — گروه " + str(School.TRACK_FA[GameState.track]) + "\nده سؤال از درس‌های اختصاصی و عمومی. موفق باشی!", "شروع",
		func(): _show_school_q(), "بعداً", func(): pass)

## Rank from the share of right answers; university and field from the rank and the track.
func _konkur_result(score: int, n: int) -> void:
	var pct := float(score) / float(n)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var rank := int(clampf(pow(1.0 - pct, 2.2) * 420000.0 + rng.randf_range(20.0, 900.0), 1.0, 500000.0))
	var fields: Array = {"riazi": ["مهندسی کامپیوتر", "مهندسی برق", "مهندسی مکانیک", "مهندسی عمران"],
		"tajrobi": ["پزشکی", "دندان‌پزشکی", "داروسازی", "پرستاری"], "ensani": ["حقوق", "روان‌شناسی", "علوم سیاسی", "ادبیات فارسی"]}[GameState.track]
	var uni := ""
	var fi := 0
	if rank < 1500:
		uni = {"riazi": "دانشگاه صنعتی شریف", "tajrobi": "دانشگاه علوم پزشکی تهران", "ensani": "دانشگاه تهران"}[GameState.track]
	elif rank < 8000:
		uni = "دانشگاه تهران"
		fi = 1
	elif rank < 30000:
		uni = "دانشگاه کاشان"
		fi = 2
	elif rank < 120000:
		uni = "دانشگاه آزاد اسلامی"
		fi = 3
	var line := ""
	if uni == "":
		line = "رتبه‌ات " + GameState.fa_num(rank) + " شد؛ امسال قبول نشدی. سال بعد دوباره امتحان بده!"
	else:
		line = "رتبه‌ات " + GameState.fa_num(rank) + " شد!\nقبولی: " + str(fields[fi]) + " — " + uni
	if uni != "" and (GameState.konkur_rank == 0 or rank < GameState.konkur_rank):
		GameState.konkur_rank = rank
		GameState.university = str(fields[fi]) + " — " + uni
		GameState.send_message("سازمان سنجش", "نتیجهٔ کنکور: رتبهٔ " + GameState.fa_num(rank) + "، " + GameState.university)
	hud.confirm("کنکور: " + GameState.fa_num(score) + " از " + GameState.fa_num(n) + " درست\n" + line, "باشه", func(): pass, "")
	save_now(false)

