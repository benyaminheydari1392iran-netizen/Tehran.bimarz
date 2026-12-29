class_name Graphics
extends RefCounted
## v0.10 graphics settings: quality presets + one switch per effect, saved in user://graphics.cfg.
##
## Works on the Compatibility renderer every phone runs (GLES3). The «اولترا» preset also switches
## the renderer to Forward+ (Vulkan) through user://override.cfg (applied on the next launch); only
## there do screen-space reflections, SSAO, subsurface scattering on skin and volumetric fog exist.
## Godot 4.3 has no hardware ray tracing, so "Ray-Traced Reflections" = SSR + a reflection probe on
## Forward+, and sky reflections on Compatibility.

const CFG := "user://graphics.cfg"
const OVERRIDE := "user://override.cfg"
const PROBE := "user://ultra_probe.txt"
const BOOT := "user://boot_probe.txt"
static var safe_mode := false

## id, Persian title, hint, needs Forward+ for the full effect
const FEATURES := [
	["proc_tex", "بافت پروسیجرال", "لک و کثیفی طبیعی روی دیوار و زمین که تکرار نمی‌شود", false],
	["normal", "نرمال‌مپ", "برجستگی آجر، کاشی و آسفالت", false],
	["rough", "رافنس‌مپ", "براقی و زبری واقعی هر سطح", false],
	["ao", "سایهٔ محیطی (AO)", "تیرگی درز آجر و کنج‌ها؛ در اولترا SSAO هم", false],
	["sky", "آسمان فیزیکی", "رنگ آسمان واقعی با خورشید، ابر و ستاره", false],
	["soft_shadows", "سایهٔ نرم", "لبهٔ سایه‌ها نرم و طبیعی", false],
	["ssr", "بازتاب‌ها", "بازتاب روی شیشه، کف و ماشین؛ در اولترا بازتاب صفحه‌ای (SSR)", true],
	["sss", "پراکندگی زیرسطحی پوست", "پوست شخصیت‌ها زیر نور گرم‌تر و زنده‌تر (اولترا)", true],
	["particles", "ذرات", "دود اگزوز، برگ و گردوخاک", false],
	["volumetric", "نور حجمی", "مخروط نور زیر چراغ‌ها؛ در اولترا مه حجمی", false],
	["motion_blur", "موشن بلر", "تاری حرکت موقع چرخش و رانندگی سریع", false],
	["grading", "اصلاح رنگ", "رنگ سینمایی و رنگ‌بندی بر اساس ساعت روز", false],
	["aces", "تون‌مپ ACES فیلمیک", "نور و رنگ سینمایی", false],
	["clearcoat", "کلیرکت رنگ ماشین", "لایهٔ لاک براق روی بدنهٔ ماشین‌ها", false],
	["highpoly", "مدل پرجزئیات", "مدل‌ها همیشه با بیشترین جزئیات (بعد از اجرای دوباره کامل)", false],
]
const PRESETS := {
	0: [],
	1: ["normal", "aces", "sky", "grading", "particles", "clearcoat"],
	2: ["proc_tex", "normal", "rough", "ao", "sky", "soft_shadows", "ssr", "particles", "volumetric", "grading", "aces", "clearcoat", "motion_blur"],
	3: ["proc_tex", "normal", "rough", "ao", "sky", "soft_shadows", "ssr", "sss", "particles", "volumetric", "motion_blur", "grading", "aces", "clearcoat", "highpoly"],
}
const PRESET_NAMES := ["کم", "متوسط", "زیاد", "اولترا"]

static var preset := 2
static var flags := {}
static var _loaded := false
static var _detail_mask: NoiseTexture2D
static var _detail_albedo: NoiseTexture2D

static func load_cfg() -> void:
	if _loaded:
		return
	_loaded = true
	var c := ConfigFile.new()
	# settings saved before v0.12.1 (cfg version 1) start over on «اولترا»
	if c.load(CFG) == OK and int(c.get_value("gfx", "ver", 1)) >= 2:
		preset = int(c.get_value("gfx", "preset", 2))
		safe_mode = bool(c.get_value("gfx", "safe", false))
		for f in FEATURES:
			flags[f[0]] = bool(c.get_value("gfx", f[0], f[0] in PRESETS[preset]))
	else:
		# v0.12.1: every phone starts on «اولترا» (Forward+ from the next launch); if a start never
		# reaches the menu, boot_begin() steps down one preset per failed start
		preset = 3
		safe_mode = false
		_preset_flags(preset)
		save_cfg()
		_write_override(true)
	_check_ultra_probe()
	if OS.has_feature("mobile") and FileAccess.file_exists(OVERRIDE):
		var o := FileAccess.get_file_as_string(OVERRIDE)
		if "forward_plus" in o:
			_write_override(true)

static func save_cfg() -> void:
	var c := ConfigFile.new()
	c.set_value("gfx", "ver", 2)
	c.set_value("gfx", "safe", safe_mode)
	c.set_value("gfx", "preset", preset)
	for k in flags:
		c.set_value("gfx", k, flags[k])
	c.save(CFG)

static func _preset_flags(p: int) -> void:
	for f in FEATURES:
		flags[f[0]] = f[0] in PRESETS[p]

static func on(id: String) -> bool:
	load_cfg()
	return bool(flags.get(id, false))

static func vulkan() -> bool:
	return RenderingServer.get_rendering_device() != null

static func renderer_name() -> String:
	if not vulkan():
		return "GLES3"
	return "Vulkan " + str(ProjectSettings.get_setting_with_override("rendering/renderer/rendering_method"))

static func forward_plus() -> bool:
	return RenderingServer.get_rendering_device() != null and str(ProjectSettings.get_setting_with_override("rendering/renderer/rendering_method")) == "forward_plus"

static func set_flag(id: String, v: bool) -> void:
	flags[id] = v
	save_cfg()

## Returns true when the renderer must change (takes effect on the next launch).
static func set_preset(p: int) -> bool:
	preset = clampi(p, 0, 3)
	safe_mode = false      # choosing a preset by hand leaves safe mode
	_preset_flags(preset)
	save_cfg()
	var want_fp := preset == 3
	_write_override(want_fp)
	return want_fp != forward_plus()

static func _write_override(fp: bool) -> void:
	if not fp:
		if FileAccess.file_exists(OVERRIDE):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(OVERRIDE))
		return
	var f := FileAccess.open(OVERRIDE, FileAccess.WRITE)
	if f == null:
		return
	# v0.14: Forward+ is Godot's desktop renderer; on phones its frames get dropped and old frames are
	# shown again (loader and menu flicker in turns). Phones use Godot's Vulkan "mobile" renderer.
	var method := "mobile" if OS.has_feature("mobile") else "forward_plus"
	f.store_string("[rendering]\n\nrenderer/rendering_method=\"%s\"\nrenderer/rendering_method.mobile=\"%s\"\nrendering_device/driver.android=\"vulkan\"\nrendering_device/fallback_to_opengl3=true\n" % [method, method])
	var p := FileAccess.open(PROBE, FileAccess.WRITE)
	if p:
		p.store_string("0")

## If Forward+ failed to start twice in a row (crash before the probe was cleared), go back to
## Compatibility so the game can never get stuck in a crash loop on a weak phone.
static func _check_ultra_probe() -> void:
	if not FileAccess.file_exists(PROBE):
		return
	var f := FileAccess.open(PROBE, FileAccess.READ)
	var n := int(f.get_as_text()) if f else 0
	f = null
	if n >= 2:
		_write_override(false)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PROBE))
		preset = 2
		_preset_flags(2)
		save_cfg()
		return
	var w := FileAccess.open(PROBE, FileAccess.WRITE)
	if w:
		w.store_string(str(n + 1))

## Called once the game has run for a while: Forward+ works on this phone.
static func ultra_ok() -> void:
	if FileAccess.file_exists(PROBE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PROBE))

## v0.11.2 boot watchdog: written when the game starts, removed once the main menu is on screen.
## If it is still there at the next launch, the last start never got past the loading screen
## (a hang or a crash on this phone): drop to the «کم» preset and the Compatibility renderer.
static func boot_begin() -> void:
	load_cfg()
	if FileAccess.file_exists(BOOT):
		# the last start never reached the menu: one step lower, until it opens
		if preset > 0:
			preset -= 1
			_preset_flags(preset)
			if preset < 3:
				_write_override(false)
			save_cfg()
		else:
			enter_safe()
	var f := FileAccess.open(BOOT, FileAccess.WRITE)
	if f:
		f.store_string("1")

## Light build for phones that could not finish loading: «کم» preset, Compatibility renderer,
## no Blender facade kit / eroded Alborz / chenar leaf cards, fewer people and cars.
## Stays on until the player picks a preset in the graphics menu.
static func enter_safe() -> void:
	safe_mode = true
	_write_override(false)
	if FileAccess.file_exists(PROBE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PROBE))
	_loaded = true
	preset = 0
	_preset_flags(0)
	save_cfg()

static func boot_ok() -> void:
	if FileAccess.file_exists(BOOT):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(BOOT))

static func seg(n: int) -> int:
	return n * 2 if on("highpoly") else n

# ------------------------------------------------------------------ materials (Mat.tex)
static func procedural_masks() -> Array:
	if _detail_mask == null:
		var nz := FastNoiseLite.new()
		nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		nz.frequency = 0.012
		nz.fractal_octaves = 4
		_detail_mask = NoiseTexture2D.new()
		_detail_mask.width = 256
		_detail_mask.height = 256
		_detail_mask.seamless = true
		_detail_mask.noise = nz
		var gr := Gradient.new()
		gr.set_color(0, Color(0, 0, 0))
		gr.set_color(1, Color(1, 1, 1))
		gr.add_point(0.55, Color(0, 0, 0))
		_detail_mask.color_ramp = gr
		var nz2 := FastNoiseLite.new()
		nz2.frequency = 0.08
		_detail_albedo = NoiseTexture2D.new()
		_detail_albedo.width = 128
		_detail_albedo.height = 128
		_detail_albedo.seamless = true
		_detail_albedo.noise = nz2
		var g2 := Gradient.new()
		g2.set_color(0, Color(0.42, 0.38, 0.33))
		g2.set_color(1, Color(0.78, 0.74, 0.68))
		_detail_albedo.color_ramp = g2
	return [_detail_mask, _detail_albedo]

## Apply the texture-map switches to one Mat.tex material (it keeps its maps in metadata).
static func dress_material(m: StandardMaterial3D) -> void:
	var nt = m.get_meta("nt", null)
	m.normal_enabled = nt != null and on("normal")
	if m.normal_enabled:
		m.normal_texture = nt
	var rt = m.get_meta("rt", null)
	m.roughness_texture = rt if (rt != null and on("rough")) else null
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	var at = m.get_meta("at", null)
	m.ao_enabled = at != null and on("ao")
	if m.ao_enabled:
		m.ao_texture = at
		m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		m.ao_light_affect = 0.6
	m.detail_enabled = on("proc_tex") and m.get_meta("grime", true)
	if m.detail_enabled:
		var tx := procedural_masks()
		m.detail_mask = tx[0]
		m.detail_albedo = tx[1]
		m.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL

# ------------------------------------------------------------------ scene-wide apply
## Push every switch into the running game (main.gd calls this on start and from the menu).
static func apply(main: Node) -> void:
	load_cfg()
	var env: Environment = main.env
	var sun: DirectionalLight3D = main.sun
	var fp := forward_plus()
	# tone mapping
	env.tonemap_mode = Environment.TONE_MAPPER_ACES if on("aces") else Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05 if on("aces") else 1.0
	env.tonemap_white = 6.0
	# shadows
	var q := RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM if on("soft_shadows") else RenderingServer.SHADOW_QUALITY_HARD
	RenderingServer.directional_soft_shadow_filter_set_quality(q)
	RenderingServer.positional_soft_shadow_filter_set_quality(q)
	sun.shadow_blur = 2.5 if on("soft_shadows") else 1.0
	sun.light_angular_distance = 0.6 if (on("soft_shadows") and fp) else 0.0
	# Forward+ only effects
	env.ssr_enabled = fp and on("ssr")
	env.ssr_max_steps = 48
	env.ssr_fade_in = 0.2
	env.ssr_fade_out = 2.0
	env.ssao_enabled = fp and on("ao")
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.6
	env.volumetric_fog_enabled = fp and on("volumetric")
	env.volumetric_fog_density = 0.008
	env.volumetric_fog_albedo = Color(0.9, 0.9, 0.95)
	env.volumetric_fog_length = 80.0
	sun.light_volumetric_fog_energy = 1.4
	# high-poly: always the full-detail mesh LOD
	main.get_viewport().mesh_lod_threshold = 0.0 if on("highpoly") else (4.0 if preset == 0 else 1.0)
	# materials
	for m in Mat._cache.values():
		if m is StandardMaterial3D and m.has_meta("tex"):
			dress_material(m)
	# skin subsurface scattering + car clear coat
	for n in main.get_tree().root.find_children("*", "Node3D", true, false):
		if n is Humanoid and n.skin_mat:
			n.skin_mat.subsurf_scatter_enabled = fp and on("sss")
			n.skin_mat.subsurf_scatter_strength = 0.35
		elif n is Car:
			clearcoat(n)
	if main.has_method("_gfx_applied"):
		main._gfx_applied()

static func clearcoat(car: Node) -> void:
	if DisplayServer.get_name() == "headless":
		return          # the dummy renderer keeps no mesh surfaces
	for n in car.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for i in mi.get_surface_override_material_count():
			var m := mi.get_surface_override_material(i)
			if m == null:
				m = mi.mesh.surface_get_material(i)
			if m is StandardMaterial3D and m.resource_name.begins_with("paint"):
				var d := m as StandardMaterial3D
				if mi.get_surface_override_material(i) == null:
					d = d.duplicate()
					mi.set_surface_override_material(i, d)
				d.clearcoat_enabled = on("clearcoat")
				d.clearcoat = 1.0
				d.clearcoat_roughness = 0.08
				d.metallic = max(d.metallic, 0.35) if on("clearcoat") else d.metallic
				d.roughness = 0.32 if on("clearcoat") else d.roughness

# ------------------------------------------------------------------ particles
static func exhaust(parent: Node3D, pos: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Exhaust"
	p.position = pos
	p.amount = 18
	p.lifetime = 1.4
	p.emitting = false
	p.local_coords = false
	p.direction = Vector3(0, 0.3, -1)
	p.spread = 18.0
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.2
	p.gravity = Vector3(0, 0.35, 0)
	p.scale_amount_min = 0.12
	p.scale_amount_max = 0.22
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.5))
	sc.add_point(Vector2(1, 2.4))
	p.scale_amount_curve = sc
	var g := Gradient.new()
	g.set_color(0, Color(0.55, 0.55, 0.56, 0.38))
	g.set_color(1, Color(0.7, 0.7, 0.72, 0.0))
	p.color_ramp = g
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _soft_dot()
	q.material = m
	p.mesh = q
	parent.add_child(p)
	return p

static var _dot: GradientTexture2D
static func _soft_dot() -> GradientTexture2D:
	if _dot == null:
		_dot = GradientTexture2D.new()
		_dot.fill = GradientTexture2D.FILL_RADIAL
		_dot.fill_from = Vector2(0.5, 0.5)
		_dot.fill_to = Vector2(1.0, 0.5)
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		_dot.gradient = g
		_dot.width = 64
		_dot.height = 64
	return _dot

## Falling leaves + dust motes in a box around the camera (moves with the player).
static func ambient_particles(parent: Node3D) -> Node3D:
	var root := Node3D.new()
	root.name = "AmbientParticles"
	parent.add_child(root)
	var leaves := CPUParticles3D.new()
	leaves.name = "Leaves"
	leaves.amount = 40
	leaves.lifetime = 9.0
	leaves.preprocess = 9.0
	leaves.local_coords = false
	leaves.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	leaves.emission_box_extents = Vector3(22, 1, 22)
	leaves.position = Vector3(0, 9, 0)
	leaves.direction = Vector3(1, -0.3, 0.4)
	leaves.spread = 40.0
	leaves.initial_velocity_min = 0.4
	leaves.initial_velocity_max = 1.1
	leaves.gravity = Vector3(0.35, -0.75, 0.15)
	leaves.angular_velocity_min = -160.0
	leaves.angular_velocity_max = 160.0
	leaves.scale_amount_min = 0.7
	leaves.scale_amount_max = 1.3
	var lg := Gradient.new()
	lg.set_color(0, Color(0.85, 0.5, 0.15))
	lg.set_color(1, Color(0.6, 0.42, 0.12))
	leaves.color_ramp = lg
	leaves.color_initial_ramp = lg
	var lq := QuadMesh.new()
	lq.size = Vector2(0.13, 0.09)
	var lm := StandardMaterial3D.new()
	lm.cull_mode = BaseMaterial3D.CULL_DISABLED
	lm.vertex_color_use_as_albedo = true
	lm.roughness = 0.8
	lq.material = lm
	leaves.mesh = lq
	root.add_child(leaves)
	var dust := CPUParticles3D.new()
	dust.name = "Dust"
	dust.amount = 60
	dust.lifetime = 6.0
	dust.preprocess = 6.0
	dust.local_coords = false
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(9, 2.5, 9)
	dust.position = Vector3(0, 2.0, 0)
	dust.gravity = Vector3(0.05, 0.02, 0)
	dust.initial_velocity_min = 0.02
	dust.initial_velocity_max = 0.12
	dust.spread = 180.0
	dust.scale_amount_min = 0.02
	dust.scale_amount_max = 0.05
	var dg := Gradient.new()
	dg.set_color(0, Color(1, 0.95, 0.85, 0.0))
	dg.add_point(0.5, Color(1, 0.95, 0.85, 0.55))
	dg.set_color(dg.get_point_count() - 1, Color(1, 0.95, 0.85, 0.0))
	dust.color_ramp = dg
	var dq := QuadMesh.new()
	dq.size = Vector2(1, 1)
	var dm := StandardMaterial3D.new()
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	dm.vertex_color_use_as_albedo = true
	dm.albedo_texture = _soft_dot()
	dq.material = dm
	dust.mesh = dq
	root.add_child(dust)
	return root

# ------------------------------------------------------------------ volumetric light cones
static func light_cones(parent: Node3D, heads: Array) -> MultiMeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = 0.25
	cm.bottom_radius = 2.8
	cm.height = 6.6
	cm.radial_segments = 16
	cm.rings = 1
	cm.cap_top = false
	cm.cap_bottom = false
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/light_cone.gdshader")
	cm.material = sm
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = cm
	mm.instance_count = heads.size()
	for i in heads.size():
		var t: Transform3D = heads[i]
		var tip: Vector3 = t.origin + t.basis.z * 0.5
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(tip.x, tip.y - 3.4, tip.z)))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "LightCones"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = 120.0
	mmi.set_meta("volumetric", true)
	mmi.visible = false
	parent.add_child(mmi)
	return mmi

# ------------------------------------------------------------------ post pass
static func make_post(parent: Node) -> ColorRect:
	var cl := CanvasLayer.new()
	cl.name = "PostFX"
	cl.layer = 5
	parent.add_child(cl)
	var r := ColorRect.new()
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/post.gdshader")
	r.material = sm
	cl.add_child(r)
	return r

## Per-frame: motion blur vector from the camera's turn and speed, grading tint from daylight.
static var _last_basis := Basis()
static var _have_basis := false
static func update_post(r: ColorRect, cam: Camera3D, delta: float, speed_kmh: float, df: float, golden: float) -> void:
	if r == null:
		return
	var mb := on("motion_blur")
	var gr := on("grading")
	r.visible = mb or gr
	if not r.visible or cam == null:
		return
	var sm: ShaderMaterial = r.material
	var bdir := Vector2.ZERO
	var zoom := 0.0
	if mb and delta > 0.0:
		var b := cam.global_transform.basis
		if _have_basis:
			var fw := -b.z
			var pf := -_last_basis.z
			var yaw := atan2(fw.cross(pf).y, fw.dot(pf))
			var pitch := asin(clamp(fw.y, -1.0, 1.0)) - asin(clamp(pf.y, -1.0, 1.0))
			var fovr := deg_to_rad(cam.fov)
			bdir = Vector2(yaw, pitch) / fovr * 0.9
			if bdir.length() < 0.004:
				bdir = Vector2.ZERO
			bdir = bdir.limit_length(0.05)
		_last_basis = b
		_have_basis = true
		zoom = clamp((speed_kmh - 50.0) / 900.0, 0.0, 0.07)
	sm.set_shader_parameter("blur_dir", bdir)
	sm.set_shader_parameter("zoom_blur", zoom)
	sm.set_shader_parameter("grading", gr)
	if gr:
		# warm in the golden hours, cool and slightly desaturated at night, crisp at noon
		var warm := Vector3(1.06, 0.98, 0.88)
		var cool := Vector3(0.86, 0.92, 1.08)
		var t := Vector3.ONE.lerp(warm, golden).lerp(cool, clamp(1.0 - df * 1.6, 0.0, 1.0))
		sm.set_shader_parameter("tint", t)
		sm.set_shader_parameter("saturation", lerp(0.92, 1.1, df))
		sm.set_shader_parameter("contrast", 1.06)
		sm.set_shader_parameter("lift", Vector3(0.012, 0.012, 0.022))
		sm.set_shader_parameter("vignette", 0.26)
