class_name Mat
## Material + mesh helpers (PBR, world-space triplanar so procedural boxes tile correctly).

static var _cache := {}
static var font_regular: FontFile
static var font_bold: FontFile

static func fonts() -> void:
	if font_regular == null:
		font_regular = load("res://assets/fonts/Vazirmatn-Regular.ttf")
		font_bold = load("res://assets/fonts/Vazirmatn-Bold.ttf")

static func tex(name: String, tint := Color.WHITE, tile := 2.0, rough := 0.85, normal_strength := 1.0) -> StandardMaterial3D:
	var key := "%s|%s|%s|%s" % [name, tint.to_html(), tile, rough]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/tex/%s_diff.jpg" % name)
	m.albedo_color = tint
	var nt = load("res://assets/tex/%s_nor_gl.jpg" % name)
	if nt:
		m.normal_enabled = true
		m.normal_texture = nt
		m.normal_scale = normal_strength
	m.roughness = rough
	# v0.10: roughness + AO maps (asset_tools/textures/make_pbr_maps.py), procedural grime; the
	# graphics menu switches each on/off (Graphics.dress_material)
	m.set_meta("tex", name)
	m.set_meta("nt", nt)
	m.set_meta("rt", load("res://assets/tex/%s_rough.jpg" % name) if ResourceLoader.exists("res://assets/tex/%s_rough.jpg" % name) else null)
	m.set_meta("at", load("res://assets/tex/%s_ao.jpg" % name) if ResourceLoader.exists("res://assets/tex/%s_ao.jpg" % name) else null)
	m.set_meta("grime", not name.begins_with("marble"))
	Graphics.dress_material(m)
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / tile
	m.uv1_triplanar_sharpness = 4.0
	_cache[key] = m
	return m

static func col(c: Color, rough := 0.7, metal := 0.0, emit := Color.BLACK, emit_e := 1.0) -> StandardMaterial3D:
	var key := "c|%s|%s|%s|%s|%s" % [c.to_html(), rough, metal, emit.to_html(), emit_e]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if emit != Color.BLACK:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = emit_e
	if c.a < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_cache[key] = m
	return m

static func glass(tint := Color(0.55, 0.7, 0.8, 0.35)) -> StandardMaterial3D:
	var key := "g|" + tint.to_html()
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.05
	m.metallic = 0.6
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cache[key] = m
	return m

## Box mesh instance (centered at pos), optional static collision.
static func box(parent: Node, size: Vector3, pos: Vector3, mat: Material, collide := false, rot_y := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation.y = rot_y
	parent.add_child(mi)
	if collide:
		add_box_collider(parent, size, pos, rot_y)
	return mi

static func add_box_collider(parent: Node, size: Vector3, pos: Vector3, rot_y := 0.0) -> StaticBody3D:
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	sb.add_child(cs)
	sb.position = pos
	sb.rotation.y = rot_y
	parent.add_child(sb)
	return sb

static func cyl(parent: Node, r_top: float, r_bot: float, h: float, pos: Vector3, mat: Material, segs := 12) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = Graphics.seg(segs)
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

static func sphere(parent: Node, r: float, pos: Vector3, mat: Material, scale := Vector3.ONE, segs := 16) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = Graphics.seg(segs)
	sm.rings = int(Graphics.seg(segs) / 2.0)
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	mi.scale = scale
	parent.add_child(mi)
	return mi

static func capsule(parent: Node, r: float, h: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = r
	cm.height = h
	cm.radial_segments = 12
	cm.rings = 4
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

## Persian 3D label (Label3D uses the advanced text server: shaping + RTL).
static func label3d(parent: Node, text: String, pos: Vector3, size := 64, color := Color.WHITE, rot_y := 0.0, outline := 8, bold := true) -> Label3D:
	fonts()
	var l := Label3D.new()
	l.text = text
	l.font = font_bold if bold else font_regular
	l.font_size = size
	l.pixel_size = 0.01
	l.modulate = color
	l.outline_size = outline
	l.outline_modulate = Color(0, 0, 0, 0.6)
	l.position = pos
	l.rotation.y = rot_y
	l.double_sided = false
	l.shaded = false
	l.text_direction = TextServer.DIRECTION_RTL
	parent.add_child(l)
	return l

## Batches many identical boxes (shelf goods, windows) into one draw call.
static func multibox(parent: Node, size: Vector3, transforms: Array, colors: Array, mat: StandardMaterial3D) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colors.size() > 0
	var bm := BoxMesh.new()
	bm.size = size
	mm.mesh = bm
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
		if mm.use_colors:
			mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var m := mat.duplicate() as StandardMaterial3D
	if mm.use_colors:
		m.vertex_color_use_as_albedo = true
	mmi.material_override = m
	parent.add_child(mmi)
	return mmi

static func multimesh(parent: Node, mesh: Mesh, transforms: Array, colors: Array, mat: StandardMaterial3D) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colors.size() > 0
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
		if mm.use_colors:
			mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var m := mat.duplicate() as StandardMaterial3D
	if mm.use_colors:
		m.vertex_color_use_as_albedo = true
	mmi.material_override = m
	parent.add_child(mmi)
	return mmi

## v0.11.2: spatially chunked MultiMesh. One global MultiMesh spanning the whole city can never be
## frustum-culled and its visibility range is measured to the city centre, so every window, bay and
## tree was drawn every frame (1.5M+ triangles: weak phones froze on the loading screen). Instances are
## bucketed into cell x cell metre tiles; each tile culls and fades out on its own.
static func multimesh_chunked(parent: Node, mesh: Mesh, transforms: Array, colors: Array, mat: Material,
		cell := 48.0, vis_end := 0.0, shadows := true, override := true) -> Node3D:
	var group := Node3D.new()
	parent.add_child(group)
	if transforms.is_empty():
		return group
	var buckets := {}
	for i in transforms.size():
		var o: Vector3 = (transforms[i] as Transform3D).origin
		var k := Vector2i(floori(o.x / cell), floori(o.z / cell))
		if not buckets.has(k):
			buckets[k] = []
		buckets[k].append(i)
	var use_c := colors.size() > 0
	var m: Material = null
	if override and mat != null:
		m = mat if mat is ShaderMaterial else mat.duplicate()
		if use_c and m is StandardMaterial3D:
			(m as StandardMaterial3D).vertex_color_use_as_albedo = true
	for k in buckets:
		var idx: Array = buckets[k]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = use_c
		mm.mesh = mesh
		mm.instance_count = idx.size()
		# local to the tile centre, so the visibility range is measured to this tile
		var c := Vector3((k.x + 0.5) * cell, 0.0, (k.y + 0.5) * cell)
		for j in idx.size():
			var t: Transform3D = transforms[idx[j]]
			t.origin -= c
			mm.set_instance_transform(j, t)
			if use_c:
				mm.set_instance_color(j, colors[idx[j]])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.position = c
		if m != null:
			mmi.material_override = m
		if vis_end > 0.0:
			mmi.visibility_range_end = vis_end
			mmi.visibility_range_end_margin = 10.0
		if not shadows:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		group.add_child(mmi)
	return group

static func multibox_chunked(parent: Node, size: Vector3, transforms: Array, colors: Array, mat: Material,
		cell := 48.0, vis_end := 0.0, shadows := true) -> Node3D:
	var bm := BoxMesh.new()
	bm.size = size
	return multimesh_chunked(parent, bm, transforms, colors, mat, cell, vis_end, shadows)
