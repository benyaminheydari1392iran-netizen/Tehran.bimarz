class_name Dresser
extends Control
## Character creator + clothes shop, laid out like the browser version:
## a dark panel (header with logo, presets, tabs, options, big gold button) and a live 3D
## preview of the character on a red podium. Every item comes from Wardrobe.

signal finished(look: Dictionary, cost: int)
signal cancelled

var mode := "create"          # create | shop
var look := {}
var shop_name := ""
var player_name := ""
var hometown := "تهران"
var age := 19
var tab := ""
var slot_sel := {}            # slot -> selected item id (for colour rows)
var acc_sel := ""
var on_change: Callable

var panel: PanelContainer
var content: VBoxContainer
var tabs_row: HBoxContainer
var go_btn: Button
var name_card: Label
var name_edit: LineEdit
var preview_vp: SubViewport
var preview_box: SubViewportContainer
var preview_h: Humanoid
var preview_pivot: Node3D
var _drag_idx := -1
var options_scroll: ScrollContainer

const SLOT_KEYS := {"top": ["top", "shirt", "top_pat"], "jacket": ["jacket", "jacket_col", "jacket_pat"],
	"bottom": ["bottom", "pants", "bottom_pat"], "shoes": ["shoes", "shoes_col", ""], "headwear": ["headwear", "scarf_col", "scarf_pat"],
	"hat": ["hat", "hat_col", "hat_pat"]}
const OPTIONAL := ["jacket", "headwear", "hat"]
const PRESETS := [
	["امیرعلی", {"gender": "m", "skin": 1, "hair": "fade", "beard": "stubble", "top": "tshirt", "shirt": "3f6b4a", "bottom": "jeans", "pants": "2a3550", "shoes": "sneakers", "shoes_col": "eeeeee"}],
	["حسین", {"gender": "m", "skin": 2, "hair": "short", "beard": "full", "top": "shirt", "shirt": "f2f2f2", "jacket": "sport", "jacket_col": "2b2f3a", "bottom": "pants", "pants": "1a1a1e", "shoes": "formalshoes"}],
	["رضا", {"gender": "m", "skin": 3, "hair": "curly", "beard": "goatee", "top": "hoodie", "shirt": "1a1a1a", "bottom": "cargo", "pants": "6b5a44", "shoes": "hightops", "hat": "capback", "hat_col": "bf1f1f"}],
	["آرش", {"gender": "m", "skin": 0, "hair": "quiff", "beard": "", "top": "polo", "shirt": "2f4f7a", "jacket": "leather", "jacket_col": "1a1a1a", "bottom": "jeans", "pants": "3c4660", "shoes": "boots", "acc": ["sunglasses"]}],
	["زهرا", {"gender": "f", "skin": 1, "hair": "long", "headwear": "maghnae", "scarf_col": "15151a", "top": "longsleeve", "jacket": "manteau", "jacket_col": "2a3a5a", "bottom": "pants", "pants": "1a1a1e", "shoes": "sneakers", "shoes_col": "eeeeee"}],
	["مریم", {"gender": "f", "skin": 2, "hair": "bun", "headwear": "rousari", "scarf_col": "a0525a", "scarf_pat": "dots", "top": "shirt", "jacket": "manteau", "jacket_col": "c0a080", "bottom": "jeans", "pants": "2a3550", "shoes": "loafers"}],
	["نگار", {"gender": "f", "skin": 0, "hair": "ponytail", "headwear": "shawl", "scarf_col": "5a1e24", "top": "sweater", "shirt": "e8e0d0", "jacket": "coat", "jacket_col": "6b5040", "bottom": "jeans", "pants": "1a1a1e", "shoes": "boots"}],
	["فاطمه", {"gender": "f", "skin": 3, "hair": "long", "headwear": "chador", "scarf_col": "15151a", "top": "longsleeve", "bottom": "longskirt", "pants": "1a1a1e", "shoes": "formalshoes"}],
]
const TOWNS := ["تهران", "اصفهان", "تبریز", "مشهد", "شیراز", "اهواز", "رشت", "کرمانشاه"]

func setup(p_mode: String, start_look: Dictionary, p_name := "", p_shop := "") -> void:
	mode = p_mode
	look = Humanoid.normalize(start_look)
	player_name = p_name
	shop_name = p_shop
	hometown = GameState.hometown
	age = GameState.age

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color(0.11, 0.07, 0.06, 0.92) if mode == "create" else Color(0.08, 0.05, 0.05, 0.7)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_build_preview()
	_build_panel()
	get_viewport().size_changed.connect(_layout)
	_layout()
	_select_tab("identity" if mode == "create" else ("clothes" if mode == "closet" else "top"))
	_refresh_preview()

func _layout() -> void:
	var vs := get_viewport_rect().size
	var pw: float = clamp(vs.x * 0.56, 520.0, 900.0)
	# Anchored layout: the panel is pinned to the screen height (top + bottom anchors) so it can
	# never grow taller than the screen and hide the gold start button; the options scroll instead.
	panel.anchor_left = 0.0
	panel.anchor_right = 0.0
	panel.anchor_top = 0.0
	panel.anchor_bottom = 1.0
	panel.offset_left = 14
	panel.offset_right = 14 + pw
	panel.offset_top = 10
	panel.offset_bottom = -10
	panel.clip_contents = true
	preview_box.anchor_left = 0.0
	preview_box.anchor_right = 1.0
	preview_box.anchor_top = 0.0
	preview_box.anchor_bottom = 1.0
	preview_box.offset_left = pw + 24
	preview_box.offset_right = 0
	preview_box.offset_top = 0
	preview_box.offset_bottom = 0

# ---------------------------------------------------------------- preview
func _build_preview() -> void:
	preview_box = SubViewportContainer.new()
	preview_box.stretch = true
	preview_box.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(preview_box)
	preview_vp = SubViewport.new()
	preview_vp.own_world_3d = true
	preview_vp.transparent_bg = false
	preview_vp.msaa_3d = Viewport.MSAA_2X
	preview_box.add_child(preview_vp)
	var w := Node3D.new()
	preview_vp.add_child(w)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.33, 0.11, 0.09)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.85, 0.78, 0.74)
	e.ambient_light_energy = 0.32
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 0.82
	e.tonemap_white = 4.0
	we.environment = e
	w.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-30, 25, 0)
	key.light_energy = 0.8
	key.light_color = Color(1, 0.94, 0.86)
	key.shadow_enabled = true
	w.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-15, 200, 0)
	rim.light_energy = 0.38
	rim.light_color = Color(0.8, 0.85, 1.0)
	w.add_child(rim)
	var pod := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.85
	cm.bottom_radius = 0.9
	cm.height = 0.1
	cm.radial_segments = 48
	pod.mesh = cm
	pod.position.y = -0.05
	var pm := StandardMaterial3D.new()
	pm.albedo_color = UiKit.RED
	pm.albedo_color = UiKit.RED.darkened(0.25)
	pm.roughness = 0.85
	pod.material_override = pm
	w.add_child(pod)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.93
	tm.outer_radius = 0.98
	tm.rings = 48
	ring.mesh = tm
	var rm := StandardMaterial3D.new()
	rm.albedo_color = UiKit.CREAM
	rm.emission_enabled = true
	rm.emission = UiKit.CREAM
	rm.emission_energy_multiplier = 0.15
	ring.material_override = rm
	w.add_child(ring)
	preview_pivot = Node3D.new()
	w.add_child(preview_pivot)
	preview_h = Humanoid.new()
	preview_pivot.add_child(preview_h)
	preview_pivot.rotation.y = -0.35
	var cam := Camera3D.new()
	cam.fov = 34
	w.add_child(cam)
	cam.position = Vector3(0, 1.05, 4.4)
	cam.look_at_from_position(cam.position, Vector3(0, 0.88, 0))
	cam.current = true
	# overlay controls on the preview
	var ov := Control.new()
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_box.add_child(ov)
	var bar := UiKit.hrow(12)
	bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bar.position = Vector2(-150, -86)
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	ov.add_child(bar)
	bar.add_child(_icon_btn("rot_l", func(): preview_pivot.rotation.y -= 0.6))
	var rnd := UiKit.btn("تصادفی", _randomize, 22)
	rnd.custom_minimum_size = Vector2(130, 58)
	bar.add_child(rnd)
	bar.add_child(_icon_btn("rot_r", func(): preview_pivot.rotation.y += 0.6))
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiKit.sb(Color(0.12, 0.08, 0.07, 0.85), 22, 18, UiKit.LINE, 1))
	card.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	card.position = Vector2(-250, 16)
	card.custom_minimum_size = Vector2(230, 0)
	ov.add_child(card)
	name_card = UiKit.lbl("", 22, UiKit.CREAM, HORIZONTAL_ALIGNMENT_RIGHT, true)
	card.add_child(name_card)

func _icon_btn(icon: String, cb: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(58, 58)
	b.pressed.connect(cb)
	var ic := UiIcon.new(icon)
	ic.set_anchors_preset(Control.PRESET_FULL_RECT)
	b.add_child(ic)
	return b

func _gui_input(event: InputEvent) -> void:
	pass

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var r := Rect2(preview_box.global_position, preview_box.size)
	if event is InputEventScreenTouch:
		if event.pressed and r.has_point(event.position) and _drag_idx == -1:
			_drag_idx = event.index
		elif not event.pressed and event.index == _drag_idx:
			_drag_idx = -1
	elif event is InputEventScreenDrag and event.index == _drag_idx:
		preview_pivot.rotation.y += event.relative.x * 0.012

func _refresh_preview() -> void:
	look = Humanoid.normalize(look)
	preview_h.apply_appearance(look)
	var g := "پسر" if look.gender == "m" else "دختر"
	var nm := player_name if player_name != "" else "بی‌نام"
	if mode == "shop":
		name_card.text = shop_name + "\n" + "هزینه: " + GameState.fa_money(cost())
	else:
		var ag := (GameState.fa_num(age) + " ساله") if age <= 18 else "بزرگسال"
		name_card.text = nm + "\n" + g + " · " + ag + " · اهل " + hometown
	if on_change.is_valid():
		on_change.call(look)
	if go_btn:
		if mode == "shop":
			var c := cost()
			go_btn.text = ("خرید و پوشیدن — " + GameState.fa_money(c)) if c > 0 else "پوشیدن"
		elif mode == "closet":
			go_btn.text = "بپوش"
		else:
			go_btn.text = "شروع زندگی در تهران  ←"

# ---------------------------------------------------------------- panel
func _build_panel() -> void:
	panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiKit.sb(Color(0.15, 0.105, 0.09, 0.97), 28, 22, UiKit.LINE, 1))
	add_child(panel)
	var v := UiKit.vcol(12)
	panel.add_child(v)
	var head := UiKit.hrow(16)
	head.layout_direction = Control.LAYOUT_DIRECTION_RTL
	v.add_child(head)
	var logo := TextureRect.new()
	logo.texture = UiKit.logo_tex()
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var short_screen := get_viewport_rect().size.y < 800
	logo.custom_minimum_size = Vector2(90, 56) if short_screen else Vector2(110, 74)
	head.add_child(logo)
	var tv := UiKit.vcol(2)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(tv)
	tv.add_child(UiKit.lbl("ساخت شخصیت" if mode == "create" else shop_name, 30 if short_screen else 34, UiKit.CREAM, HORIZONTAL_ALIGNMENT_RIGHT, true))
	var sub := UiKit.lbl("هر جزئیاتی رو خودت انتخاب کن" if mode == "create" else "لباس‌ها را امتحان کن؛ فقط چیزهایی که نداری پول دارند.", 18 if short_screen else 20, UiKit.CREAM_DIM)
	sub.autowrap_mode = TextServer.AUTOWRAP_OFF
	sub.clip_text = true
	tv.add_child(sub)
	if mode == "create":
		var ps := ScrollContainer.new()
		ps.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		ps.custom_minimum_size = Vector2(0, 66)
		v.add_child(ps)
		var prow := UiKit.hrow(10)
		prow.layout_direction = Control.LAYOUT_DIRECTION_RTL
		ps.add_child(prow)
		for p in PRESETS:
			var b := UiKit.btn(p[0], func(): _apply_preset(p), 22, "chip")
			b.custom_minimum_size = Vector2(118, 56)
			prow.add_child(b)
	tabs_row = UiKit.hrow(8)
	tabs_row.layout_direction = Control.LAYOUT_DIRECTION_RTL
	v.add_child(tabs_row)
	var line := ColorRect.new()
	line.color = UiKit.LINE
	line.custom_minimum_size = Vector2(0, 2)
	v.add_child(line)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(0, 120)
	v.add_child(sc)
	options_scroll = sc
	var mc := MarginContainer.new()
	mc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mc.add_theme_constant_override("margin_left", 14)
	mc.add_theme_constant_override("margin_right", 6)
	sc.add_child(mc)
	content = UiKit.vcol(12)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.layout_direction = Control.LAYOUT_DIRECTION_RTL
	mc.add_child(content)
	var foot := UiKit.hrow(12)
	foot.layout_direction = Control.LAYOUT_DIRECTION_RTL
	v.add_child(foot)
	go_btn = UiKit.btn("", _done, 28, "gold")
	go_btn.name = "GoButton"
	go_btn.custom_minimum_size = Vector2(0, 64)
	go_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(go_btn)
	if mode != "create":
		var cb := UiKit.btn("بستن", func(): cancelled.emit(), 24, "outline")
		cb.custom_minimum_size = Vector2(150, 64)
		foot.add_child(cb)
	_build_tabs()

func _tab_defs() -> Array:
	if mode == "create":
		return [["identity", "هویت"], ["body", "بدن"], ["hair", "مو"], ["clothes", "لباس"], ["acc", "اکسسوری"]]
	if mode == "closet":
		var tc := [["clothes", "لباس‌های من"], ["acc", "اکسسوری"]]
		return tc
	var t := [["top", "بالاتنه"], ["jacket", "کت و مانتو"], ["bottom", "شلوار و دامن"], ["shoes", "کفش"]]
	if look.get("gender", "m") == "f":
		t.append(["headwear", "حجاب"])
	t.append(["hat", "کلاه"])
	t.append(["acc", "اکسسوری"])
	return t

func _build_tabs() -> void:
	for c in tabs_row.get_children():
		c.queue_free()
	for t in _tab_defs():
		var on: bool = t[0] == tab
		var b := UiKit.btn(t[1], func(): _select_tab(t[0]), 22, "chip_on" if on else "chip")
		b.custom_minimum_size = Vector2(0, 54)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs_row.add_child(b)

func _select_tab(t: String) -> void:
	tab = t
	_build_tabs()
	for c in content.get_children():
		c.queue_free()
	match t:
		"identity": _tab_identity()
		"body": _tab_body()
		"hair": _tab_hair()
		"clothes": _tab_clothes()
		"acc": _tab_acc()
		_: _slot_section(t, false)
	_refresh_preview()

func _section(title: String) -> void:
	content.add_child(UiKit.lbl(title, 22, UiKit.CREAM, HORIZONTAL_ALIGNMENT_RIGHT, true))

func _chips(options: Array, current, cb: Callable, cols := 4, min_w := 120.0) -> void:
	var g := GridContainer.new()
	g.columns = cols
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	g.layout_direction = Control.LAYOUT_DIRECTION_RTL
	content.add_child(g)
	for o in options:
		var val = o[0]
		var b := UiKit.btn(o[1], func(): cb.call(val), 20, "chip_on" if val == current else "chip")
		b.custom_minimum_size = Vector2(min_w, 52)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		g.add_child(b)

func _swatch_row(cols: Array, current: String, cb: Callable) -> void:
	var g := GridContainer.new()
	g.columns = 10
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	g.layout_direction = Control.LAYOUT_DIRECTION_RTL
	content.add_child(g)
	for c in cols:
		var col: Color = c if c is Color else Color.html(str(c))
		var b := Button.new()
		b.custom_minimum_size = Vector2(48, 48)
		var sel: bool = (c is String and c == current)
		b.add_theme_stylebox_override("normal", UiKit.sb(col, 24, 0, UiKit.CREAM if sel else Color(0, 0, 0, 0.4), 3 if sel else 1))
		b.add_theme_stylebox_override("hover", UiKit.sb(col.lightened(0.1), 24, 0, UiKit.CREAM, 2))
		b.add_theme_stylebox_override("pressed", UiKit.sb(col.darkened(0.2), 24, 0, UiKit.CREAM, 3))
		b.pressed.connect(func(): cb.call(c))
		g.add_child(b)

func _tab_identity() -> void:
	_section("نام شخصیت")
	name_edit = LineEdit.new()
	name_edit.placeholder_text = "مثلاً علی"
	name_edit.text = player_name
	name_edit.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	name_edit.text_direction = Control.TEXT_DIRECTION_RTL
	name_edit.custom_minimum_size = Vector2(0, 62)
	name_edit.add_theme_font_size_override("font_size", 26)
	name_edit.text_changed.connect(func(t): player_name = t.strip_edges(); _refresh_preview())
	content.add_child(name_edit)
	_section("جنسیت")
	_chips([["m", "پسر"], ["f", "دختر"]], look.gender, func(g): _set_gender(g), 2)
	_section("اهل کجا؟")
	var opts := []
	for t in TOWNS:
		opts.append([t, t])
	_chips(opts, hometown, func(t): hometown = t; _select_tab("identity"), 4)
	if mode == "create":
		# v0.6: school age (6-18) starts you in the matching grade; 19 = adult life as before
		_section("سن")
		var ages := []
		for a in range(6, 19):
			ages.append([a, GameState.fa_num(a) + " ساله"])
		ages.append([19, "بزرگسال"])
		_chips(ages, age, func(a): age = int(a); _select_tab("identity"), 5, 96.0)
		if age <= 18:
			var gl := UiKit.lbl("پایهٔ " + School.GRADE_FA[School.grade_for_age(age)] + " — " + School.level_fa(School.grade_for_age(age)), 20, UiKit.GOLD, HORIZONTAL_ALIGNMENT_RIGHT, true)
			content.add_child(gl)

func _set_gender(g: String) -> void:
	if g == look.gender:
		return
	var keep := {"skin": look.skin, "hair_color": look.hair_color, "gender": g}
	if g == "f":
		keep.merge({"hair": "long", "headwear": "rousari", "scarf_col": "6b2a3a", "top": "shirt", "jacket": "manteau", "jacket_col": "2a3a5a",
			"bottom": "jeans", "pants": "1a1a1e", "shoes": "sneakers"})
	else:
		keep.merge({"hair": "short", "top": "tshirt", "bottom": "jeans", "shoes": "sneakers"})
	look = Humanoid.normalize(keep)
	_build_tabs()
	_select_tab(tab)

func _tab_body() -> void:
	_section("رنگ پوست")
	var cols := []
	for c in GameState.SKINS:
		cols.append(c)
	_swatch_row(cols, "", func(c): look.skin = GameState.SKINS.find(c); _refresh_preview())
	content.add_child(UiKit.lbl("پوست‌های طبیعی ایرانی؛ از روشن تا گندمی و تیره.", 18, UiKit.CREAM_DIM))

func _tab_hair() -> void:
	_section("مدل مو")
	var opts := []
	for h in Wardrobe.items_for("hair", look.gender):
		opts.append([h, Wardrobe.name_fa(h)])
	_chips(opts, look.hair, func(h): look.hair = h; _select_tab("hair"), 4)
	_section("رنگ مو")
	var cols := []
	for c in GameState.HAIR_COLORS:
		cols.append(c)
	_swatch_row(cols, "", func(c): look.hair_color = GameState.HAIR_COLORS.find(c); _refresh_preview())
	if look.gender == "m":
		_section("ریش و سبیل")
		var bo := []
		for b in Wardrobe.BEARD_ORDER:
			bo.append([b, "بدون ریش" if b == "" else Wardrobe.name_fa(b)])
		_chips(bo, look.beard, func(b): look.beard = b; _select_tab("hair"), 4)

func _tab_clothes() -> void:
	for s in ["top", "jacket", "bottom", "shoes", "headwear", "hat"]:
		if s == "headwear" and look.gender != "f":
			continue
		_slot_section(s, true)

func _item_label(id: String) -> String:
	if id == "":
		return "هیچ"
	var nm := Wardrobe.name_fa(id)
	if mode == "shop":
		if id in GameState.owned:
			return nm + "\nداری"
		return nm + "\n" + GameState.fa_num(Wardrobe.price(id) / 1000) + " هزار"
	return nm

func _slot_section(slot: String, compact: bool) -> void:
	var keys: Array = SLOT_KEYS[slot]
	_section(Wardrobe.SLOT_FA[slot])
	var opts := []
	if slot in OPTIONAL:
		opts.append(["", "هیچ"])
	for id in Wardrobe.items_for(slot, look.gender):
		if mode == "create" and slot != "headwear" and Wardrobe.price(id) > 150000:
			continue   # luxury pieces are found in shops
		if mode == "closet" and not id in GameState.owned:
			continue
		opts.append([id, _item_label(id)])
	var cur: String = look.get(keys[0], "")
	var g := GridContainer.new()
	g.columns = 4 if compact else 3
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	g.layout_direction = Control.LAYOUT_DIRECTION_RTL
	content.add_child(g)
	for o in opts:
		var id: String = o[0]
		var b := UiKit.btn(o[1], func(): _pick(slot, id), 19, "chip_on" if id == cur else "chip")
		b.custom_minimum_size = Vector2(110, 64 if mode == "shop" else 52)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		g.add_child(b)
	if cur != "":
		var cols := Wardrobe.colors(cur)
		if cols.size() > 0:
			_swatch_row(cols, str(look.get(keys[1], "")), func(c): look[keys[1]] = c; _select_tab(tab))
		var pats := Wardrobe.patterns(cur)
		if keys[2] != "" and pats.size() > 1:
			var po := []
			for p in pats:
				po.append([p, Wardrobe.PATTERNS[p][0]])
			_chips(po, look.get(keys[2], "solid"), func(p): look[keys[2]] = p; _select_tab(tab), 6, 90)
	var sep := ColorRect.new()
	sep.color = UiKit.LINE
	sep.custom_minimum_size = Vector2(0, 1)
	content.add_child(sep)

func _pick(slot: String, id: String) -> void:
	var keys: Array = SLOT_KEYS[slot]
	look[keys[0]] = id
	if id != "":
		var cols := Wardrobe.colors(id)
		if cols.size() > 0 and not (str(look.get(keys[1], "")) in cols):
			look[keys[1]] = cols[0]
		if keys[2] != "":
			look[keys[2]] = "solid"
	if slot == "headwear" and id == "chador":
		look.scarf_col = "15151a"
	_select_tab(tab)

func _tab_acc() -> void:
	_section("اکسسوری (چندتا با هم)")
	var acc: Array = look.get("acc", [])
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	g.layout_direction = Control.LAYOUT_DIRECTION_RTL
	content.add_child(g)
	for id in Wardrobe.items_for("acc", look.gender):
		if mode == "closet" and not id in GameState.owned:
			continue
		var on: bool = id in acc
		var b := UiKit.btn(_item_label(id), func(): _toggle_acc(id), 19, "chip_on" if on else "chip")
		b.custom_minimum_size = Vector2(110, 64 if mode == "shop" else 52)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		g.add_child(b)
	if acc_sel != "" and acc_sel in acc:
		_section("رنگ " + Wardrobe.name_fa(acc_sel))
		_swatch_row(Wardrobe.colors(acc_sel), str(look.acc_col.get(acc_sel, "")), func(c): look.acc_col[acc_sel] = c; _select_tab("acc"))

func _toggle_acc(id: String) -> void:
	var acc: Array = look.get("acc", [])
	if id in acc:
		acc.erase(id)
		acc_sel = ""
	else:
		if id == "glasses": acc.erase("sunglasses")
		if id == "sunglasses": acc.erase("glasses")
		acc.append(id)
		acc_sel = id
	look.acc = acc
	_select_tab("acc")

func _apply_preset(p: Array) -> void:
	player_name = p[0]
	look = Humanoid.normalize(p[1])
	if name_edit and is_instance_valid(name_edit):
		name_edit.text = player_name
	_build_tabs()
	_select_tab(tab)

func _randomize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var o := Humanoid.random_look(rng, 1.0 if look.gender == "f" else 0.0)
	if mode == "shop":
		for k in ["gender", "skin", "hair", "hair_color", "beard"]:
			o[k] = look.get(k)
	look = Humanoid.normalize(o)
	_select_tab(tab)

# ---------------------------------------------------------------- results
func items_in(o: Dictionary) -> Array:
	var out := []
	for s in SLOT_KEYS:
		var id: String = o.get(SLOT_KEYS[s][0], "")
		if id != "":
			out.append(id)
	for a in o.get("acc", []):
		out.append(a)
	return out

func cost() -> int:
	if mode != "shop":
		return 0
	var c := 0
	for id in items_in(look):
		if not id in GameState.owned:
			c += Wardrobe.price(id)
	return c

func _done() -> void:
	finished.emit(Humanoid.normalize(look), cost())
