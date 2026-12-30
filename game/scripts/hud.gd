class_name HUD
extends CanvasLayer
## All 2D UI, styled after the browser version (v3): red splash, medium login card over the
## city, character creator, HUD (profile chip, need rings, bag/status above the joystick,
## phone/map/menu buttons), status + jobs sheets, shop sheets, clothes shop. Persian RTL.

var main   # Main (duck-typed to avoid cyclic class refs)
var theme_res: Theme
var root: Control
var joystick: Joystick
var status_lbl: Label          # kept: money text in the profile chip
var clock_lbl: Label
var hunger_bar: ProgressBar    # kept for compatibility (hidden)
var health_bar: ProgressBar
var objective_panel: PanelContainer
var objective_lbl: Label
var toast_box: VBoxContainer
var speed_lbl: Label
var buttons := {}        # name -> TouchScreenButton
var button_labels := {}  # name -> Label
var phone_btn: Control
var phone_panel: PanelContainer
var phone_content: VBoxContainer
var phone_title: Label
var menu_panel: Control
var quiz_panel: PanelContainer
var creation_panel: Control
var main_menu: Control
var fade: ColorRect
var minimap: Control
var mapview: Control
var look_touches := {}
var notif_lbl: Label
var tip_panel: PanelContainer
var tip_lbl: Label
var _tip_queue: Array = []
var splash: Control
var splash_bar: ProgressBar

# new HUD parts
var chip: PanelContainer
var chip_name: Label
var avatar_lbl: Label
var rings := {}
var top_btns := {}
var clock_chip: PanelContainer
var clock_icon: UiIcon
var side_btns := {}
var hud_nodes: Array = []

const C_BG := Color(0.165, 0.122, 0.106, 0.9)
const C_ACC := UiKit.CREAM

func _ready() -> void:
	layer = 10
	theme_res = UiKit.make_theme()
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = theme_res
	add_child(root)
	joystick = Joystick.new()
	joystick.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(joystick)
	_build_status()
	_build_objective()
	_build_toasts()
	_build_buttons()
	_build_v3()
	_build_phone()
	_build_minimap()
	fade = ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fade)
	get_viewport().size_changed.connect(_layout)
	_layout()
	GameState.toast.connect(show_toast)
	GameState.message_received.connect(_on_message)

# ------------------------------------------------------------ helpers (kept names)
func _sb(c: Color, r := 18, pad := 14) -> StyleBoxFlat:
	return UiKit.sb(c, r, pad)

func _lbl(text: String, size := 24, color := UiKit.CREAM, align := HORIZONTAL_ALIGNMENT_RIGHT) -> Label:
	return UiKit.lbl(text, size, color, align)

func _btn(text: String, cb: Callable, size := 24, kind := "dark") -> Button:
	return UiKit.btn(text, cb, size, kind)

func _ring_tex(r: int, fill: Color, ring: Color) -> ImageTexture:
	var img := Image.create(r * 2, r * 2, false, Image.FORMAT_RGBA8)
	for y in r * 2:
		for x in r * 2:
			var d := Vector2(x - r + 0.5, y - r + 0.5).length()
			var a: float = clamp(r - d, 0.0, 1.0)
			var c := fill
			if d > r - 4.0:
				c = ring
			img.set_pixel(x, y, Color(c.r, c.g, c.b, c.a * a))
	return ImageTexture.create_from_image(img)

func _icon_button(icon: String, cb: Callable, label := "", sz := Vector2(66, 66)) -> Control:
	var b := Button.new()
	b.custom_minimum_size = sz
	b.size = sz
	b.add_theme_stylebox_override("normal", UiKit.sb(Color(0.14, 0.1, 0.09, 0.82), 20, 0, UiKit.LINE, 1))
	b.add_theme_stylebox_override("hover", UiKit.sb(Color(0.2, 0.15, 0.13, 0.9), 20, 0, UiKit.LINE, 1))
	b.add_theme_stylebox_override("pressed", UiKit.sb(UiKit.RED, 20, 0))
	b.pressed.connect(cb)
	var ic := UiIcon.new(icon, UiKit.CREAM)
	ic.position = Vector2(0, 0 if label == "" else -8)
	ic.size = sz
	b.add_child(ic)
	b.set_meta("icon", ic)
	if label != "":
		var l := UiKit.lbl(label, 15, UiKit.CREAM, HORIZONTAL_ALIGNMENT_CENTER, true)
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.position = Vector2(0, sz.y - 26)
		l.size = Vector2(sz.x, 22)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(l)
	return b

# ------------------------------------------------------------ splash (red loader)
signal splash_done

func show_splash() -> void:
	var l := Loader.new()
	l.name = "Loader"
	splash = l
	root.add_child(l)

func set_splash_progress(v: float, text := "") -> void:
	if splash is Loader:
		(splash as Loader).set_progress(v, text)

## Starts the city reveal (the 3D flyover must already be running) and emits splash_done.
func hide_splash() -> void:
	if splash == null:
		splash_done.emit.call_deferred()
		return
	var s := splash as Loader
	s.finished.connect(func():
		splash = null
		splash_done.emit())
	s.reveal()

# ------------------------------------------------------------ HUD: profile chip + rings + top buttons
func _build_status() -> void:
	var p := PanelContainer.new()
	p.name = "Status"
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# v0.4: dark glass profile card with a red avatar ring and a gold money line
	var csb := UiKit.sb(Color(0.12, 0.085, 0.075, 0.86), 40, 10, Color(0.86, 0.29, 0.24, 0.85), 2)
	csb.shadow_color = Color(0, 0, 0, 0.35)
	csb.shadow_size = 6
	csb.shadow_offset = Vector2(0, 3)
	p.add_theme_stylebox_override("panel", csb)
	root.add_child(p)
	chip = p
	var h := UiKit.hrow(10)
	h.layout_direction = Control.LAYOUT_DIRECTION_RTL
	p.add_child(h)
	var av := PanelContainer.new()
	av.custom_minimum_size = Vector2(58, 58)
	av.add_theme_stylebox_override("panel", UiKit.grad_sb(UiKit.RED, UiKit.RED_D, 29, 0))
	h.add_child(av)
	avatar_lbl = UiKit.lbl("؟", 28, UiKit.CREAM, HORIZONTAL_ALIGNMENT_CENTER, true)
	avatar_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	avatar_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	av.add_child(avatar_lbl)
	var v := UiKit.vcol(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	chip_name = UiKit.lbl("", 22, UiKit.CREAM, HORIZONTAL_ALIGNMENT_RIGHT, true)
	chip_name.autowrap_mode = TextServer.AUTOWRAP_OFF
	chip_name.clip_text = true
	v.add_child(chip_name)
	var mrow := UiKit.hrow(6)
	mrow.layout_direction = Control.LAYOUT_DIRECTION_RTL
	v.add_child(mrow)
	var mic := UiIcon.new("cash", UiKit.GOLD)
	mic.custom_minimum_size = Vector2(24, 24)
	mrow.add_child(mic)
	status_lbl = UiKit.lbl("", 18, UiKit.GOLD, HORIZONTAL_ALIGNMENT_RIGHT, true)
	status_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mrow.add_child(status_lbl)
	# need rings
	var defs := [["health", "heart", UiKit.RED], ["hunger", "bread", UiKit.ORANGE], ["thirst", "drop", UiKit.BLUE], ["energy", "bolt", UiKit.YELLOW]]
	for d in defs:
		var r := UiIcon.new(d[1], d[2])
		r.ring_color = d[2]
		r.ring_value = 100.0
		r.size = Vector2(58, 58)
		root.add_child(r)
		rings[d[0]] = r
	# compatibility bars (not shown)
	hunger_bar = ProgressBar.new()
	health_bar = ProgressBar.new()
	# top-left: menu, map, phone + clock chip
	top_btns["menu"] = _icon_button("menu", open_game_menu)
	top_btns["map"] = _icon_button("map", open_map)
	phone_btn = _icon_button("phone", toggle_phone)
	top_btns["phone"] = phone_btn
	for k in top_btns:
		root.add_child(top_btns[k])
	clock_chip = PanelContainer.new()
	clock_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clock_chip.add_theme_stylebox_override("panel", UiKit.sb(Color(0.14, 0.1, 0.09, 0.82), 20, 12, UiKit.LINE, 1))
	root.add_child(clock_chip)
	var ch := UiKit.hrow(6)
	ch.layout_direction = Control.LAYOUT_DIRECTION_RTL
	clock_chip.add_child(ch)
	clock_icon = UiIcon.new("sun")
	clock_icon.custom_minimum_size = Vector2(28, 28)
	ch.add_child(clock_icon)
	clock_lbl = UiKit.lbl("", 22, UiKit.CREAM, HORIZONTAL_ALIGNMENT_RIGHT, true)
	clock_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	ch.add_child(clock_lbl)
	# bag + status above the joystick
	# v0.4 (GTA-SA-style): bag + status live in the top-left row, icon only
	side_btns["bag"] = _icon_button("bag", open_bag)
	side_btns["status"] = _icon_button("person", open_status)
	for k in side_btns:
		root.add_child(side_btns[k])
	speed_lbl = UiKit.lbl("", 34, UiKit.CREAM, HORIZONTAL_ALIGNMENT_CENTER, true)
	speed_lbl.name = "Speed"
	speed_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	speed_lbl.add_theme_constant_override("outline_size", 6)
	root.add_child(speed_lbl)

func _build_objective() -> void:
	objective_panel = PanelContainer.new()
	objective_panel.name = "Objective"
	objective_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	objective_panel.add_theme_stylebox_override("panel", UiKit.sb(Color(0.12, 0.08, 0.07, 0.82), 26, 16, UiKit.LINE, 1))
	root.add_child(objective_panel)
	var h := UiKit.hrow(8)
	h.layout_direction = Control.LAYOUT_DIRECTION_RTL
	objective_panel.add_child(h)
	var st := UiIcon.new("star")
	st.custom_minimum_size = Vector2(30, 30)
	st.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(st)
	objective_lbl = UiKit.lbl("", 19, UiKit.CREAM, HORIZONTAL_ALIGNMENT_RIGHT, true)
	objective_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(objective_lbl)
	objective_panel.visible = false
	tip_panel = PanelContainer.new()
	tip_panel.add_theme_stylebox_override("panel", UiKit.sb(Color(0.99, 0.93, 0.78, 0.98), 26, 22, UiKit.RED, 3))
	root.add_child(tip_panel)
	var tv := UiKit.vcol(12)
	tip_panel.add_child(tv)
	var tt := UiKit.lbl("راهنما", 20, UiKit.RED, HORIZONTAL_ALIGNMENT_RIGHT, true)
	tv.add_child(tt)
	tip_lbl = UiKit.lbl("", 22, Color(0.18, 0.11, 0.09))
	tip_lbl.custom_minimum_size = Vector2(540, 0)
	tv.add_child(tip_lbl)
	var ok := UiKit.btn("فهمیدم", _next_tip, 22, "red")
	ok.custom_minimum_size = Vector2(0, 56)
	tv.add_child(ok)
	tip_panel.visible = false
	notif_lbl = UiKit.lbl("", 20, UiKit.CREAM, HORIZONTAL_ALIGNMENT_CENTER, true)
	notif_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	notif_lbl.add_theme_constant_override("outline_size", 6)
	root.add_child(notif_lbl)

func _build_toasts() -> void:
	toast_box = VBoxContainer.new()
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_box.add_theme_constant_override("separation", 6)
	root.add_child(toast_box)

func show_toast(text: String) -> void:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", UiKit.sb(Color(0.12, 0.08, 0.07, 0.88), 24, 18, UiKit.LINE, 1))
	var l := UiKit.lbl(text, 20, UiKit.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	p.add_child(l)
	toast_box.add_child(p)
	while toast_box.get_child_count() > 3:
		var old := toast_box.get_child(0)
		toast_box.remove_child(old)
		old.queue_free()
	var tw := create_tween()
	tw.tween_interval(3.0)
	tw.tween_property(p, "modulate:a", 0.0, 0.6)
	tw.tween_callback(p.queue_free)

func set_objective(text: String) -> void:
	objective_panel.visible = text != ""
	objective_lbl.text = text

func show_tip(text: String) -> void:
	_tip_queue.append(text)
	if not tip_panel.visible:
		_next_tip()

func _next_tip() -> void:
	if _tip_queue.is_empty():
		tip_panel.visible = false
		return
	tip_lbl.text = _tip_queue.pop_front()
	tip_panel.visible = true

# ------------------------------------------------------------ touch action buttons (right side)
## v0.4 design: each action is a glossy round button with a vector icon and a caption pill
## under it (no more plain text in a ring). Toggle buttons (RUN) light up gold when active.
const BTN_DEFS := [
	# id, caption, icon, radius, accent
	["jump", "پرش", "jump", 42, "dark"],
	["interact", "تعامل", "hand", 52, "red"],
	["car", "سوار شو", "car", 46, "green"],
	["cam", "دوربین", "camera", 28, "dark"],
	["run", "دویدن", "run", 62, "dark"],
	["handbrake", "ترمزدستی", "brake", 62, "red"],
	["fire", "شلیک", "fire", 56, "red"],
	["aim", "نشانه", "aim", 40, "dark"],
	["reload", "خشاب", "reload", 32, "dark"],
	["use", "خوردن", "eat", 38, "gold"],
	["stow", "در کیف", "bag", 30, "dark"],
]
const CAPTIONED := ["interact", "car", "use", "stow"]
var button_icons := {}
var button_caps := {}
var _btn_tex_cache := {}
var toggles := {}

static func accent_col(kind: String) -> Array:
	match kind:
		"red": return [Color("#E4574A"), Color("#A92E25")]
		"green": return [Color("#46B477"), Color("#23744A")]
		"gold": return [Color("#F3BC52"), Color("#C9801F")]
		"active": return [Color("#F7C95C"), Color("#D98B2B")]
	return [Color(0.25, 0.19, 0.17, 0.9), Color(0.1, 0.075, 0.065, 0.9)]

## Glossy circular button texture: soft shadow, vertical gradient, inner highlight, rim.
func _btn_tex(r: int, kind: String, pressed := false) -> ImageTexture:
	var key := "%d_%s_%s" % [r, kind, pressed]
	if _btn_tex_cache.has(key):
		return _btn_tex_cache[key]
	var cols := accent_col(kind)
	var top: Color = cols[0]
	var bot: Color = cols[1]
	if pressed:
		top = top.lightened(0.15)
		bot = bot.lightened(0.1)
	var pad := 6
	var R := r + pad
	var img := Image.create(R * 2, R * 2, false, Image.FORMAT_RGBA8)
	for y in R * 2:
		for x in R * 2:
			var p := Vector2(x - R + 0.5, y - R + 0.5)
			var d := p.length()
			var out := Color(0, 0, 0, 0)
			# drop shadow (offset down 3px)
			var ds := (p - Vector2(0, 3)).length()
			var sh: float = clamp((r + 5 - ds) / 7.0, 0.0, 1.0) * 0.35
			out = Color(0, 0, 0, sh)
			if d <= r:
				var t: float = clamp((p.y + r) / (2.0 * r), 0.0, 1.0)
				var c := top.lerp(bot, t)
				# top gloss
				var g: float = clamp(1.0 - (p - Vector2(0, -r * 0.55)).length() / (r * 0.75), 0.0, 1.0)
				c = c.lerp(Color(1, 1, 1, c.a), g * 0.18)
				# rim
				if d > r - 3.0:
					var rim := Color(1, 0.93, 0.75, 0.75) if kind != "dark" else Color(0.99, 0.91, 0.71, 0.4)
					if kind == "active":
						rim = Color(1, 0.98, 0.85, 1)
					c = c.lerp(rim, 0.8)
				var a: float = clamp(r - d + 0.5, 0.0, 1.0)
				out = Color(c.r, c.g, c.b, max(c.a * a, sh * (1.0 - a)))
				if a < 1.0:
					out = Color(c.r, c.g, c.b, c.a * a + sh * (1.0 - a))
			img.set_pixel(x, y, out)
	var tex := ImageTexture.create_from_image(img)
	_btn_tex_cache[key] = tex
	return tex

func _build_buttons() -> void:
	for d in BTN_DEFS:
		var r: int = d[3]
		var b := TouchScreenButton.new()
		b.texture_normal = _btn_tex(r, d[4])
		b.texture_pressed = _btn_tex(r, d[4], true)
		b.action = "run_toggle" if d[0] == "run" else d[0]
		b.passby_press = false
		var shape := CircleShape2D.new()
		shape.radius = r + 6     # a little bigger than the art: easier to hit with a thumb
		b.shape = shape
		b.shape_centered = true
		root.add_child(b)
		var ic := UiIcon.new(d[2], UiKit.CREAM if d[4] != "gold" else Color("#2a1f1b"))
		var isz: float = r * 1.25
		ic.size = Vector2(isz, isz)
		ic.position = Vector2(6 + r - isz / 2.0, 6 + r - isz / 2.0)
		b.add_child(ic)
		var cap := UiKit.lbl(d[1], 15, UiKit.CREAM, HORIZONTAL_ALIGNMENT_CENTER, true)
		cap.autowrap_mode = TextServer.AUTOWRAP_OFF
		cap.add_theme_stylebox_override("normal", UiKit.sb(Color(0.08, 0.06, 0.05, 0.72), 11, 9))
		cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cap.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.5))
		cap.add_theme_constant_override("outline_size", 2)
		b.add_child(cap)
		b.set_meta("r", r)
		b.set_meta("kind", d[4])
		buttons[d[0]] = b
		button_labels[d[0]] = cap
		button_icons[d[0]] = ic
		button_caps[d[0]] = cap
		# GTA-style: icon only; just the contextual buttons keep a label pill
		cap.visible = d[0] in CAPTIONED
		b.modulate = Color(1, 1, 1, 0.86)
		_place_caption(d[0])

func _place_caption(name: String) -> void:
	var cap: Label = button_caps[name]
	var r: int = buttons[name].get_meta("r")
	cap.reset_size()
	var w: float = max(cap.get_minimum_size().x, 40.0)
	cap.size = Vector2(w, 26)
	cap.position = Vector2(6 + r - w / 2.0, 6 + r * 2 - 4)

## Lights a toggle button (gold) — used by RUN so the player sees sprint is on.
func set_toggle(name: String, on: bool) -> void:
	if toggles.get(name, false) == on or not buttons.has(name):
		return
	toggles[name] = on
	var b: TouchScreenButton = buttons[name]
	var r: int = b.get_meta("r")
	b.texture_normal = _btn_tex(r, "active" if on else str(b.get_meta("kind")))
	var ic: UiIcon = button_icons[name]
	ic.color = Color("#2a1f1b") if on else UiKit.CREAM
	ic.queue_redraw()

func set_icon(name: String, icon_name: String) -> void:
	var ic: UiIcon = button_icons.get(name)
	if ic and ic.icon != icon_name:
		ic.icon = icon_name
		ic.queue_redraw()

func set_button(name: String, visible_: bool, text := "") -> void:
	var b: TouchScreenButton = buttons[name]
	b.visible = visible_ and not GameState.ui_blocking and not phone_panel.visible
	if text != "":
		var l: Label = button_labels[name]
		if l.text != text:
			l.text = text
			_place_caption(name)

## Per-frame: bag + status icons (top-left) follow the same rules as the touch buttons.
func set_side_buttons(on: bool) -> void:
	var v: bool = on and not GameState.ui_blocking and not phone_panel.visible and main_menu == null and creation_panel == null and splash == null
	for c in side_btns.values():
		if c.visible != v:
			c.visible = v

func _layout() -> void:
	var vs := get_viewport().get_visible_rect().size
	chip.position = Vector2(vs.x - 316, 12)
	chip.size = Vector2(302, 78)
	var i := 0
	for k in ["health", "hunger", "thirst", "energy"]:
		var r: UiIcon = rings[k]
		r.position = Vector2(vs.x - 64 - i * 58, 98)
		r.size = Vector2(50, 50)
		i += 1
	top_btns["menu"].position = Vector2(14, 14)
	top_btns["map"].position = Vector2(88, 14)
	top_btns["phone"].position = Vector2(162, 14)
	side_btns["bag"].position = Vector2(236, 14)
	side_btns["status"].position = Vector2(310, 14)
	# clock sits under the profile card, left of the need rings (time lives top-right, like GTA)
	clock_chip.position = Vector2(vs.x - 72 - 3 * 58 - 118, 98)
	clock_chip.size = Vector2(108, 52)
	speed_lbl.position = Vector2(vs.x / 2 - 140, vs.y - 74)
	speed_lbl.size = Vector2(280, 50)
	# objective sits between the clock chip and the profile card (they overlapped before v0.4)
	var ol: float = 310.0 + 66.0 + 12.0
	var orr: float = vs.x - 316 - 12.0
	objective_panel.position = Vector2(ol, 14)
	objective_panel.size = Vector2(max(300.0, orr - ol), 0)
	tip_panel.position = Vector2(vs.x / 2 - 300, vs.y * 0.2)
	tip_panel.size = Vector2(600, 0)
	notif_lbl.position = Vector2(vs.x / 2 - 320, 84)
	notif_lbl.size = Vector2(640, 40)
	toast_box.position = Vector2(vs.x / 2 - 280, vs.y * 0.6)
	toast_box.size = Vector2(560, 0)
	# v0.4: GTA-SA-mobile style — everything on an arc around the right thumb,
	# the big primary (run / fire / handbrake) in the corner, context actions above it.
	var place := {
		"run": Vector2(vs.x - 104, vs.y - 104),
		"handbrake": Vector2(vs.x - 104, vs.y - 104),
		"jump": Vector2(vs.x - 236, vs.y - 74),
		"interact": Vector2(vs.x - 236, vs.y - 214),
		"car": Vector2(vs.x - 96, vs.y - 252),
		"cam": Vector2(vs.x - 52, vs.y - 362),
		"fire": Vector2(vs.x - 236, vs.y - 214),
		"aim": Vector2(vs.x - 356, vs.y - 120),
		"reload": Vector2(vs.x - 340, vs.y - 260),
		"use": Vector2(vs.x - 380, vs.y - 60),
		"stow": Vector2(vs.x - 460, vs.y - 50),
	}
	_layout_v3(vs)
	for k in buttons:
		var b: TouchScreenButton = buttons[k]
		var r: int = b.get_meta("r")
		b.position = place[k] - Vector2(r + 6, r + 6)
	if phone_panel:
		phone_panel.position = Vector2(vs.x - 450, 24)
		phone_panel.size = Vector2(420, vs.y - 48)
	if minimap:
		minimap.position = Vector2(14, 92)

func _point_on_button(p: Vector2) -> bool:
	for k in buttons:
		var b: TouchScreenButton = buttons[k]
		if not b.visible:
			continue
		var r: int = b.get_meta("r")
		if p.distance_to(b.position + Vector2(r + 6, r + 6)) < r + 10:
			return true
	for c in top_btns.values() + side_btns.values():
		if c.visible and Rect2(c.position, c.size).has_point(p):
			return true
	if ctx_box and ctx_box.visible and ctx_box.get_child_count() > 0 and Rect2(ctx_box.position, ctx_box.size).has_point(p):
		return true
	return false

func _input(event: InputEvent) -> void:
	if main == null or main.player == null:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			var blocked: bool = GameState.ui_blocking or joystick.owns(event.index) or _point_on_button(event.position)
			if phone_panel.visible and Rect2(phone_panel.position, phone_panel.size).has_point(event.position):
				blocked = true
			if tip_panel.visible and Rect2(tip_panel.position, tip_panel.size).has_point(event.position):
				blocked = true
			if not blocked:
				look_touches[event.index] = true
		else:
			look_touches.erase(event.index)
	elif event is InputEventScreenDrag:
		if look_touches.has(event.index) and not GameState.ui_blocking:
			main.player.add_look(event.relative)

# ------------------------------------------------------------ per-frame
func refresh_status() -> void:
	var in_menus := main_menu != null or creation_panel != null or splash != null
	joystick.visible = not GameState.ui_blocking and not in_menus
	var show_hud := not in_menus and not phone_panel.visible
	chip.visible = show_hud
	for r in rings.values():
		r.visible = show_hud
	for c in top_btns.values():
		c.visible = not in_menus
	clock_chip.visible = show_hud
	for c in side_btns.values():
		c.visible = show_hud and not GameState.ui_blocking and GameState.in_vehicle == null
	objective_panel.visible = objective_lbl.text != "" and not in_menus
	if GameState.ui_blocking or phone_panel.visible or in_menus:
		for k in buttons:
			buttons[k].visible = false
	_refresh_v3(show_hud)
	chip_name.text = GameState.player_name if GameState.player_name != "" else "مسافر"
	avatar_lbl.text = chip_name.text.substr(0, 1)
	status_lbl.text = GameState.fa_money(GameState.money)
	var hr := int(GameState.minutes / 60.0) % 24
	clock_icon.icon = "sun" if hr >= 6 and hr < 19 else "moon"
	clock_icon.queue_redraw()
	clock_lbl.text = GameState.clock_text()
	clock_chip.tooltip_text = "روز " + GameState.fa_num(GameState.day)
	rings["health"].set_ring(GameState.health)
	rings["hunger"].set_ring(GameState.hunger)
	rings["thirst"].set_ring(GameState.thirst)
	rings["energy"].set_ring(GameState.energy)
	hunger_bar.value = GameState.hunger
	health_bar.value = GameState.health
	var unread := GameState.unread_count()
	(phone_btn.get_meta("icon") as UiIcon).set_badge(unread)
	if GameState.in_vehicle != null:
		var fu := int(GameState.in_vehicle.get("fuel")) if GameState.in_vehicle.get("fuel") != null else 100
		speed_lbl.text = GameState.fa_num(int(GameState.in_vehicle.speed_kmh())) + " کیلومتر   ⛽ " + GameState.fa_num(fu) + "٪"
	else:
		speed_lbl.text = ""
	if minimap:
		minimap.visible = GameState.phone_model == "smart" and not GameState.ui_blocking and not in_menus
		minimap.queue_redraw()

func _on_message(m: Dictionary) -> void:
	notif_lbl.text = "پیام جدید از " + str(m.from) + " — دکمه گوشی را بزن"
	var tw := create_tween()
	notif_lbl.modulate.a = 1.0
	tw.tween_interval(5.0)
	tw.tween_property(notif_lbl, "modulate:a", 0.0, 1.0)
	if phone_panel.visible and phone_title.text == "پیام‌ها":
		_app_messages()

# ------------------------------------------------------------ phone
func _build_phone() -> void:
	phone_panel = PanelContainer.new()
	phone_panel.add_theme_stylebox_override("panel", UiKit.sb(Color(0.08, 0.06, 0.05, 0.98), 40, 22, Color(0.99, 0.91, 0.71, 0.3), 3))
	root.add_child(phone_panel)
	var v := UiKit.vcol(10)
	phone_panel.add_child(v)
	var top := UiKit.hrow(8)
	top.layout_direction = Control.LAYOUT_DIRECTION_RTL
	v.add_child(top)
	phone_title = UiKit.lbl("", 26, UiKit.CREAM, HORIZONTAL_ALIGNMENT_RIGHT, true)
	phone_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(phone_title)
	top.add_child(UiKit.btn("خانه", _phone_home, 20, "chip"))
	top.add_child(UiKit.btn("بستن", toggle_phone, 20, "red"))
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	phone_content = UiKit.vcol(10)
	phone_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(phone_content)
	phone_panel.visible = false

func toggle_phone() -> void:
	if GameState.ui_blocking and not phone_panel.visible:
		return
	phone_panel.visible = not phone_panel.visible
	if phone_panel.visible:
		_phone_home()
		if main:
			main.on_phone_opened()

func _clear_phone(title: String) -> void:
	phone_title.text = title
	for c in phone_content.get_children():
		c.queue_free()

func _phone_home() -> void:
	_clear_phone("گوشی " + ("هوشمند" if GameState.phone_model == "smart" else "ساده"))
	phone_content.add_child(UiKit.lbl(GameState.clock_text(), 54, UiKit.CREAM, HORIZONTAL_ALIGNMENT_CENTER, true))
	phone_content.add_child(UiKit.lbl("روز " + GameState.fa_num(GameState.day) + " · محلهٔ چنار", 20, UiKit.CREAM_DIM, HORIZONTAL_ALIGNMENT_CENTER))
	# v0.4: real app icons (squircle tile + vector glyph + name), 3 per row, unread badge on Messages
	var g := GridContainer.new()
	g.columns = 3
	g.layout_direction = Control.LAYOUT_DIRECTION_RTL
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 14)
	g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	phone_content.add_child(g)
	var apps := [
		["پیام‌ها", _app_messages, Color("#2E9D5B"), "chat", GameState.unread_count()],
		["اسنپ", _app_snap, Color("#13B26B"), "car", 0],
		["کاریابی", _app_jobs, Color("#B7791F"), "job", 0],
		["بانک", _app_bank, Color("#2F5FB3"), "cash", 0],
		["نقشه", _app_map, Color("#D07B22"), "map", 0],
		["دوربین", _app_camera, Color("#3A3A44"), "camera", 0],
		["گالری", _app_gallery, Color("#A8367F"), "star", 0],
		["مخاطب‌ها", _app_contacts, Color("#1F7F92"), "person", 0],
		["تنظیمات", _app_settings, Color("#5B524D"), "gear", 0],
	]
	for a in apps:
		var cell := UiKit.vcol(4)
		cell.custom_minimum_size = Vector2(110, 0)
		g.add_child(cell)
		var b := Button.new()
		b.custom_minimum_size = Vector2(84, 84)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var top_c: Color = a[2]
		b.add_theme_stylebox_override("normal", UiKit.grad_sb(top_c.lightened(0.12), top_c.darkened(0.18), 24, 0))
		b.add_theme_stylebox_override("hover", UiKit.grad_sb(top_c.lightened(0.2), top_c.darkened(0.1), 24, 0))
		b.add_theme_stylebox_override("pressed", UiKit.sb(top_c.darkened(0.25), 24, 0))
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		b.pressed.connect(a[1])
		var ic := UiIcon.new(a[3], Color.WHITE)
		ic.set_anchors_preset(Control.PRESET_FULL_RECT)
		ic.badge = int(a[4])
		b.add_child(ic)
		cell.add_child(b)
		cell.add_child(UiKit.lbl(a[0], 17, UiKit.CREAM, HORIZONTAL_ALIGNMENT_CENTER, true))

## Empty-state block used by phone apps: big tinted icon, title, hint, optional action.
func _empty_state(icon: String, col: Color, title: String, hint: String, action := "", cb = null) -> Control:
	var v := UiKit.vcol(10)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.custom_minimum_size = Vector2(0, 300)
	var ic := UiIcon.new(icon, Color.WHITE)
	ic.bg = col
	ic.bg_radius = 36
	ic.custom_minimum_size = Vector2(96, 96)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ic)
	v.add_child(UiKit.lbl(title, 24, UiKit.CREAM, HORIZONTAL_ALIGNMENT_CENTER, true))
	v.add_child(UiKit.lbl(hint, 18, UiKit.CREAM_DIM, HORIZONTAL_ALIGNMENT_CENTER))
	if action != "" and cb != null:
		var b := UiKit.btn(action, cb, 21, "gold")
		b.custom_minimum_size = Vector2(0, 58)
		v.add_child(b)
	return v

func _app_messages() -> void:
	_clear_phone("پیام‌ها")
	if GameState.messages.is_empty():
		phone_content.add_child(_empty_state("chat", Color("#3FA66B"), "پیامی نداری", "پیام‌های دوستان و کارفرماها اینجا می‌آید."))
	for m in GameState.messages:
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", UiKit.sb(Color(0.2, 0.15, 0.13, 1), 20, 14))
		var v := UiKit.vcol(4)
		p.add_child(v)
		v.add_child(UiKit.lbl(str(m.from) + "   " + str(m.time), 18, UiKit.GOLD, HORIZONTAL_ALIGNMENT_RIGHT, true))
		var t := UiKit.lbl(str(m.text), 22)
		t.custom_minimum_size = Vector2(330, 0)
		v.add_child(t)
		phone_content.add_child(p)
		m.read = true
	if main:
		main.on_messages_read()

func _app_snap() -> void:
	_clear_phone("اسنپ — راننده")
	if not GameState.has_license:
		phone_content.add_child(_empty_state("car", Color("#2FB36B"), "اول گواهینامه بگیر",
			"برای کار با اسنپ گواهینامهٔ پایه ۳ لازم است. آموزشگاه ایمان شمال خیابان ولیعصر است.",
			"مسیریابی به آموزشگاه", func():
				if main:
					main.set_target(main.map_markers["school"])
				toggle_phone()
				show_toast("مسیر آموزشگاه روی نقشه سبز شد")))
		return
	var online: bool = main.snap_online if main else false
	phone_content.add_child(UiKit.lbl("وضعیت: " + ("آنلاین — منتظر مسافر" if online else "آفلاین"), 24, UiKit.GREEN if online else UiKit.CREAM_DIM, HORIZONTAL_ALIGNMENT_RIGHT, true))
	if main and main.snap_job_text != "":
		phone_content.add_child(UiKit.lbl(main.snap_job_text, 22, UiKit.GOLD))
	phone_content.add_child(UiKit.btn("آفلاین شو" if online else "آنلاین شو", func(): main.snap_toggle(); _app_snap(), 24, "red"))
	phone_content.add_child(UiKit.lbl("سفرها: " + GameState.fa_num(GameState.snap_rides) + "   درآمد: " + GameState.fa_money(GameState.snap_earned), 20))
	phone_content.add_child(UiKit.lbl("راهنما: سوار یک ماشین شو، آنلاین شو، برو سراغ مسافر (ستون سبز)، کنارش توقف کن تا سوار شود، بعد ببرش به مقصد (ستون زرد).", 18, UiKit.CREAM_DIM))

## v0.17 jobs app «کاریابی»: your steady job (rank, wage, shift, warnings), the city's hiring notices
## (you apply in person at the shop), and freelance work (courier, day shifts, Snapp).
func _job_card(title: String, body: String, accent := Color(1, 1, 1, 0.12)) -> VBoxContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiKit.sb(Color(1, 1, 1, 0.06), 18, 14, accent, 1))
	phone_content.add_child(card)
	var v := UiKit.vcol(6)
	card.add_child(v)
	v.add_child(UiKit.lbl(title, 24, UiKit.CREAM, HORIZONTAL_ALIGNMENT_RIGHT, true))
	if body != "":
		v.add_child(UiKit.lbl(body, 17, UiKit.CREAM_DIM))
	return v

func _go_workplace() -> void:
	var wp = main.jobs.workplace_pos()
	if wp != null:
		main.set_target(wp, Color(0.3, 0.7, 1.0))
	toggle_phone()

func _app_jobs() -> void:
	_clear_phone("کاریابی")
	if main == null:
		return
	var J: Jobs = main.jobs
	if J.active():
		phone_content.add_child(UiKit.lbl("الان: " + J.status_text(), 22, UiKit.GOLD))
		phone_content.add_child(UiKit.btn("لغو کار فعلی", func(): J.cancel(); _app_jobs(), 20, "red"))
	# my job
	phone_content.add_child(UiKit.lbl("شغل من", 22, UiKit.GOLD))
	if J.employed():
		var emp: Dictionary = GameState.employment
		var c := J.career()
		var r := int(emp.get("rank", 0))
		var nxt := ("امتیاز کار " + GameState.fa_num(int(emp.xp)) + " از " + GameState.fa_num(Jobs.RANK_XP[r + 1]) + " تا «" + str(c.ranks[r + 1]) + "»") if r < 3 else "بالاترین رتبه"
		var body := str(emp.title) + "\n" + J.shift_text(c) + " — روزی " + GameState.fa_money(J.wage()) + "\n" + nxt
		body += "\nشیفت‌ها: " + GameState.fa_num(int(emp.shifts)) + "   درآمد: " + GameState.fa_money(int(emp.earned))
		body += "\nاخطار دیرکرد: " + GameState.fa_num(int(emp.late)) + " از " + GameState.fa_num(Jobs.MAX_LATE)
		if int(emp.done_day) == GameState.day:
			body += "\nاولین شیفتت از فردا است." if int(emp.shifts) == 0 else "\nشیفت امروز تمام است."
		var v := _job_card(str(c.title) + " · " + J.rank_name(), body, UiKit.GOLD)
		var h := UiKit.hrow(10)
		v.add_child(h)
		h.add_child(UiKit.btn("مسیر محل کار", _go_workplace, 20, "gold"))
		h.add_child(UiKit.btn("استعفا", func(): confirm("از «" + str(emp.title) + "» استعفا می‌دهی؟", "استعفا", func(): J.quit_job(); _app_jobs()), 20, "outline"))
	else:
		phone_content.add_child(UiKit.lbl("هنوز کار ثابت نداری. مغازه‌هایی که کاغذ «به یک نفر نیرو نیازمندیم» پشت شیشه دارند استخدام می‌کنند؛ برو داخل و با فروشنده حرف بزن.", 17, UiKit.CREAM_DIM))
	# hiring notices
	phone_content.add_child(UiKit.lbl("آگهی‌های استخدام", 22, UiKit.GOLD))
	var pp: Vector3 = main.player.global_position
	var list: Array = J.hiring.duplicate()
	list.sort_custom(func(a, b): return (a.node as Node3D).global_position.distance_to(pp) < (b.node as Node3D).global_position.distance_to(pp))
	if list.is_empty():
		phone_content.add_child(UiKit.lbl("فعلاً آگهی تازه‌ای نیست.", 17, UiKit.CREAM_DIM))
	for e in list.slice(0, 8):
		var c2: Dictionary = Jobs.CAREERS[Jobs.career_for(str(e.id))]
		var dist := int((e.node as Node3D).global_position.distance_to(pp))
		var req := J.requirement_problem(c2)
		var v2 := _job_card(str(c2.title), str(e.title) + " · " + GameState.fa_num(dist) + " متر\n" + J.shift_text(c2) + " — روزی " + GameState.fa_money(int(c2.pay)) + ("\n⚠ " + req if req != "" else ""))
		var en: Node3D = e.node
		v2.add_child(UiKit.btn("مسیریابی تا مغازه", func(): main.set_target(en.global_transform * Vector3(0, 0.2, 2.0), Color(0.3, 0.7, 1.0)); toggle_phone(), 20, "gold"))
	# freelance
	phone_content.add_child(UiKit.lbl("کار آزاد و روزمزد", 22, UiKit.GOLD))
	phone_content.add_child(UiKit.lbl("کارهای انجام‌شده: " + GameState.fa_num(GameState.jobs_done), 18, UiKit.CREAM_DIM))
	var rows := [
		["پیک غذا", "سفارش را از یک رستوران بگیر و سر وقت به مشتری برسان (پیاده، موتور یا ماشین). زود برسی انعام هم می‌گیری.", func(): main.jobs.start_courier(); toggle_phone()],
		["روزمزد نانوایی", "۲ ساعت کار، ۷۰ هزار تومان + یک نان سنگک.", func(): main.jobs.start_shift("bakery"); toggle_phone()],
		["روزمزد سوپرمارکت", "۳ ساعت کار، ۹۵ هزار تومان.", func(): main.jobs.start_shift("super"); toggle_phone()],
		["رانندهٔ اسنپ", "با ماشین مسافر جابه‌جا کن (گواهینامه لازم است).", _app_snap],
	]
	for r2 in rows:
		var v3 := _job_card(r2[0], r2[1])
		var b := UiKit.btn("شروع", r2[2], 20, "gold")
		b.custom_minimum_size = Vector2(0, 50)
		v3.add_child(b)

func _app_bank() -> void:
	_clear_phone("بانک ملی · کیف پول")
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiKit.grad_sb(Color("#2346A8"), Color("#122663"), 24, 18))
	phone_content.add_child(card)
	var cv := UiKit.vcol(2)
	card.add_child(cv)
	cv.add_child(UiKit.lbl("موجودی کارت", 18, Color(0.85, 0.9, 1.0)))
	var amt := UiKit.lbl(GameState.fa_money(GameState.money), 34, UiKit.GOLD, HORIZONTAL_ALIGNMENT_RIGHT, true)
	amt.autowrap_mode = TextServer.AUTOWRAP_OFF
	cv.add_child(amt)
	var pan := UiKit.lbl("۶۰۳۷ ۹۹۷۱ •••• ۱۳۹۲", 18, Color(0.85, 0.9, 1.0), HORIZONTAL_ALIGNMENT_LEFT)
	pan.text_direction = Control.TEXT_DIRECTION_LTR   # card numbers read left-to-right even in Persian
	cv.add_child(pan)
	phone_content.add_child(_row("نقد در کیف", GameState.fa_money(GameState.cash)))
	phone_content.add_child(_row("درآمد اسنپ", GameState.fa_money(GameState.snap_earned)))
	phone_content.add_child(UiKit.lbl("دکه‌ها و فروشندهٔ کوچه فقط نقد می‌گیرند؛ نقد را از عابربانک بگیر.", 16, UiKit.CREAM_DIM))
	phone_content.add_child(UiKit.lbl("تراکنش‌ها", 20, UiKit.CREAM, HORIZONTAL_ALIGNMENT_RIGHT, true))
	if main == null or main.transactions.is_empty():
		phone_content.add_child(UiKit.lbl("هنوز تراکنشی نداری.", 17, UiKit.CREAM_DIM))
	elif main:
		for t in main.transactions.slice(0, 12):
			var tp := PanelContainer.new()
			tp.add_theme_stylebox_override("panel", UiKit.sb(Color(0.2, 0.15, 0.13, 0.9), 14, 10))
			tp.add_child(UiKit.lbl(t, 17, UiKit.CREAM))
			phone_content.add_child(tp)

func _app_map() -> void:
	_clear_phone("نقشه محله")
	mapview = MapView.new()
	mapview.main = main
	mapview.custom_minimum_size = Vector2(360, 300)
	phone_content.add_child(mapview)
	phone_content.add_child(UiKit.lbl("زرد: تو  |  آبی: مغازه‌ها  |  سبز: هدف", 17, UiKit.CREAM_DIM, HORIZONTAL_ALIGNMENT_CENTER))

func _app_settings() -> void:
	_clear_phone("تنظیمات")
	_settings_into(phone_content)

func _settings_into(box: VBoxContainer) -> void:
	box.add_child(_menu_row("star", Color("#3FA66B"), "ذخیره بازی", "پیشرفتت روی گوشی ذخیره می‌شود", func(): main.save_now()))
	box.add_child(_menu_row("camera", Color("#5B6EE1"), "دوربین", "اول‌شخص یا سوم‌شخص", func(): main.player.toggle_camera()))
	box.add_child(_menu_row("gear", Color("#6B7280"), "گرافیک", "کیفیت: " + Graphics.PRESET_NAMES[Graphics.preset] + " — بافت، سایه، نور، بازتاب، رنگ", func(): open_graphics()))
	box.add_child(_menu_row("chat", Color("#E9A93A"), "آنلاین (آزمایشی)", "با دوستانت در یک شهر بازی کن", open_online))
	box.add_child(_menu_row("dice", Color("#8E5BD6"), "مادها", "افزونه‌های ساخت بازیکن‌ها — " + ModLoader.summary(), open_mods))
	box.add_child(_menu_row("close", Color("#D9483B"), "بازی جدید", "ذخیرهٔ فعلی پاک می‌شود", func(): main.new_game_confirm()))

## A tappable settings/menu row: coloured icon tile, title + hint, chevron (RTL).
# ------------------------------------------------------------ v0.6 mods
const MODDING_DOC := "https://github.com/benyaminheydari1392iran-netizen/Tehran.bimarz/blob/main/docs/MODDING.md"
var _mod_url: LineEdit

## v0.10 graphics sheet: four presets + a switch per effect (Graphics.FEATURES).
func open_graphics() -> void:
	var body := _open_sheet("گرافیک", "menu")
	var fp := Graphics.forward_plus()
	body.add_child(UiKit.lbl("موتور رندر فعلی: " + ("Forward+ (Vulkan) — همهٔ افکت‌ها" if fp else "سازگار (GLES3) — برای همهٔ گوشی‌ها") , 18, UiKit.CREAM_DIM, HORIZONTAL_ALIGNMENT_RIGHT, true))
	var row := UiKit.hrow(8)
	row.layout_direction = Control.LAYOUT_DIRECTION_RTL
	body.add_child(row)
	for i in 4:
		var pi := i
		var b := UiKit.btn(Graphics.PRESET_NAMES[i], func():
			var restart := Graphics.set_preset(pi)
			Graphics.apply(main)
			if restart:
				show_toast("برای " + ("روشن" if pi == 3 else "خاموش") + " شدن موتور Forward+ بازی را ببند و دوباره باز کن.")
			else:
				show_toast("گرافیک: " + Graphics.PRESET_NAMES[pi])
			open_graphics(), 20, "chip_on" if Graphics.preset == i else "chip")
		b.custom_minimum_size = Vector2(0, 56)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	body.add_child(UiKit.lbl("«اولترا» موتور Forward+ را روشن می‌کند (بازتاب صفحه‌ای SSR، SSAO، پوست زیرسطحی، مه حجمی). گوشی باید Vulkan داشته باشد؛ اگر دو بار اجرا نشد، بازی خودش به حالت قبلی برمی‌گردد.", 17, UiKit.CREAM_DIM, HORIZONTAL_ALIGNMENT_RIGHT, true))
	for f in Graphics.FEATURES:
		var id: String = f[0]
		var on := Graphics.on(id)
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UiKit.sb(Color(0.2, 0.15, 0.13, 0.92), 18, 12, UiKit.LINE, 1))
		body.add_child(card)
		var h := UiKit.hrow(10)
		h.layout_direction = Control.LAYOUT_DIRECTION_RTL
		card.add_child(h)
		var v := UiKit.vcol(2)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		var title: String = f[1] + ("  ✦ اولترا" if f[3] and not fp else "")
		v.add_child(UiKit.lbl(title, 21, UiKit.GOLD if on else UiKit.CREAM, HORIZONTAL_ALIGNMENT_RIGHT, true))
		v.add_child(UiKit.lbl(f[2], 16, UiKit.CREAM_DIM, HORIZONTAL_ALIGNMENT_RIGHT, true))
		var t := UiKit.btn("روشن" if on else "خاموش", func():
			Graphics.set_flag(id, not on)
			Graphics.apply(main)
			open_graphics(), 18, "chip_on" if on else "chip")
		t.name = "gfx_" + id
		t.custom_minimum_size = Vector2(110, 50)
		t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(t)

func open_mods() -> void:
	var body := _open_sheet("مادها", "menu")
	body.add_child(UiKit.lbl("ماد یعنی افزونه‌ای که بازیکن‌ها می‌سازند: کالا و مغازه، سؤال درسی، ساختمان و مدل، یا اسکریپت کامل. تغییرِ فعال/غیرفعال بعد از اجرای دوبارهٔ بازی اعمال می‌شود.", 19, UiKit.CREAM_DIM, HORIZONTAL_ALIGNMENT_RIGHT, true))
	if ModLoader.mods.is_empty():
		body.add_child(UiKit.lbl("هنوز ماد نصب نیست.", 22, UiKit.CREAM, HORIZONTAL_ALIGNMENT_RIGHT, true))
	for m in ModLoader.mods:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UiKit.sb(Color(0.2, 0.15, 0.13, 0.92), 18, 14, UiKit.LINE, 1))
		body.add_child(card)
		var v := UiKit.vcol(6)
		card.add_child(v)
		var title := str(m.name) + ("  v" + str(m.version) if str(m.get("version", "")) != "" else "")
		v.add_child(UiKit.lbl(title, 23, UiKit.GOLD, HORIZONTAL_ALIGNMENT_RIGHT, true))
		var meta := ("سازنده: " + str(m.author) + " · " if str(m.get("author", "")) != "" else "") + ("همراه بازی" if m.builtin else "نصب‌شده")
		v.add_child(UiKit.lbl(meta, 17, UiKit.CREAM_DIM, HORIZONTAL_ALIGNMENT_RIGHT, true))
		if str(m.get("description", "")) != "":
			v.add_child(UiKit.lbl(str(m.description), 18, UiKit.CREAM, HORIZONTAL_ALIGNMENT_RIGHT, true))
		for e in m.errors:
			v.add_child(UiKit.lbl("⚠ " + str(e), 17, UiKit.RED, HORIZONTAL_ALIGNMENT_RIGHT, true))
		var id := str(m.id)
		var on: bool = m.enabled
		var b := UiKit.btn("فعال ✓" if on else "غیرفعال", func():
			ModLoader.set_enabled(id, not on)
			show_toast("بعد از اجرای دوبارهٔ بازی اعمال می‌شود.")
			open_mods(), 20, "chip_on" if on else "chip")
		b.custom_minimum_size = Vector2(160, 52)
		v.add_child(b)
	body.add_child(UiKit.lbl("نصب ماد از لینک (فایل zip):", 21, UiKit.CREAM, HORIZONTAL_ALIGNMENT_RIGHT, true))
	_mod_url = LineEdit.new()
	_mod_url.placeholder_text = "https://…/my_mod.zip"
	_mod_url.text_direction = Control.TEXT_DIRECTION_LTR
	_mod_url.custom_minimum_size = Vector2(0, 60)
	body.add_child(_mod_url)
	body.add_child(UiKit.btn("دانلود و نصب", func(): main.install_mod_url(_mod_url.text.strip_edges()), 22, "red"))
	body.add_child(UiKit.btn("راهنمای ساخت ماد", func(): OS.shell_open(MODDING_DOC), 20, "outline"))
	if not OS.has_feature("mobile"):
		body.add_child(UiKit.btn("باز کردن پوشهٔ مادها", func(): OS.shell_open(ProjectSettings.globalize_path(ModLoader.USER_DIR)), 20, "outline"))

func _menu_row(icon: String, col: Color, title: String, hint: String, cb: Callable) -> Control:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 76)
	b.add_theme_stylebox_override("normal", UiKit.sb(Color(0.2, 0.15, 0.13, 0.92), 22, 12, UiKit.LINE, 1))
	b.add_theme_stylebox_override("hover", UiKit.sb(Color(0.26, 0.2, 0.17, 0.95), 22, 12, UiKit.LINE, 1))
	b.add_theme_stylebox_override("pressed", UiKit.sb(col.darkened(0.3), 22, 12, col, 1))
	b.pressed.connect(cb)
	var h := UiKit.hrow(14)
	h.layout_direction = Control.LAYOUT_DIRECTION_RTL
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 14
	h.offset_right = -14
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var ic := UiIcon.new(icon, Color.WHITE)
	ic.bg = col
	ic.bg_radius = 14
	ic.custom_minimum_size = Vector2(52, 52)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(ic)
	var v := UiKit.vcol(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	var t := UiKit.lbl(title, 21, UiKit.CREAM, HORIZONTAL_ALIGNMENT_LEFT, true)
	t.autowrap_mode = TextServer.AUTOWRAP_OFF
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(t)
	var hl := UiKit.lbl(hint, 16, UiKit.CREAM_DIM, HORIZONTAL_ALIGNMENT_LEFT)
	hl.autowrap_mode = TextServer.AUTOWRAP_OFF
	hl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(hl)
	var chev := UiKit.lbl("‹", 30, UiKit.CREAM_DIM, HORIZONTAL_ALIGNMENT_CENTER, true)
	chev.autowrap_mode = TextServer.AUTOWRAP_OFF
	chev.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(chev)
	return b

func _net_status(t: String) -> void:
	show_toast(t)

# ------------------------------------------------------------ minimap
func _build_minimap() -> void:
	minimap = MapView.new()
	minimap.main = main
	minimap.size = Vector2(230, 170)
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	minimap.zoom_follow = true
	root.add_child(minimap)
	minimap.visible = false

# ------------------------------------------------------------ sheets (status, jobs, bag, map, menu)
var _sheet_body: VBoxContainer

func _open_sheet(title: String, icon := "") -> VBoxContainer:
	close_menu()
	if phone_panel.visible:
		phone_panel.visible = false
	GameState.ui_blocking = true
	var holder := Control.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(holder)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.add_child(dim)
	var vs := get_viewport().get_visible_rect().size
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiKit.sb(Color(0.15, 0.105, 0.09, 0.98), 32, 22, UiKit.LINE, 1))
	var w: float = min(880.0, vs.x - 60)
	p.position = Vector2(vs.x / 2 - w / 2, 26)
	p.size = Vector2(w, vs.y - 40)
	holder.add_child(p)
	menu_panel = holder
	var v := UiKit.vcol(12)
	p.add_child(v)
	var handle := ColorRect.new()
	handle.color = Color(0.99, 0.91, 0.71, 0.25)
	handle.custom_minimum_size = Vector2(80, 5)
	handle.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(handle)
	var head := UiKit.hrow(12)
	head.layout_direction = Control.LAYOUT_DIRECTION_RTL
	v.add_child(head)
	if icon != "":
		var ic := UiIcon.new(icon, UiKit.GOLD)
		ic.custom_minimum_size = Vector2(40, 40)
		head.add_child(ic)
	var t := UiKit.lbl(title, 32, UiKit.CREAM, HORIZONTAL_ALIGNMENT_RIGHT, true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var x := Button.new()
	x.custom_minimum_size = Vector2(64, 58)
	x.pressed.connect(close_menu)
	var xi := UiIcon.new("close")
	xi.set_anchors_preset(Control.PRESET_FULL_RECT)
	x.add_child(xi)
	head.add_child(x)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var mc := MarginContainer.new()
	mc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mc.add_theme_constant_override("margin_left", 14)
	sc.add_child(mc)
	_sheet_body = UiKit.vcol(10)
	_sheet_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sheet_body.layout_direction = Control.LAYOUT_DIRECTION_RTL
	mc.add_child(_sheet_body)
	return _sheet_body

func _row(label: String, value: String, hot := false, cb = null) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiKit.sb(Color(0.4, 0.12, 0.1, 0.55) if hot else Color(0.2, 0.15, 0.13, 0.9), 22, 18,
		Color(0.86, 0.29, 0.24, 0.7) if hot else UiKit.LINE, 1))
	var h := UiKit.hrow(10)
	h.layout_direction = Control.LAYOUT_DIRECTION_RTL
	p.add_child(h)
	var a := UiKit.lbl(label, 21, UiKit.CREAM_DIM, HORIZONTAL_ALIGNMENT_LEFT, false)
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(a)
	var b := UiKit.lbl(value, 22, UiKit.CREAM, HORIZONTAL_ALIGNMENT_RIGHT, true)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(b)
	if cb != null:
		var bt := UiKit.btn("‹", cb, 24, "chip")
		bt.custom_minimum_size = Vector2(56, 44)
		h.add_child(bt)
	return p

func open_status(tab := "info") -> void:
	var body := _open_sheet("وضعیت شخصیت", "person")
	var tabs := UiKit.hrow(8)
	body.add_child(tabs)
	for t in [["info", "مشخصات"], ["skills", "مهارت‌ها"], ["life", "زندگی"]]:
		var b := UiKit.btn(t[1], func(): open_status(t[0]), 22, "chip_on" if t[0] == tab else "chip")
		b.custom_minimum_size = Vector2(0, 54)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.add_child(b)
	var a: Dictionary = Humanoid.normalize(GameState.appearance)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiKit.grad_sb(UiKit.RED, UiKit.RED_D, 28, 22))
	body.add_child(card)
	var cv := UiKit.vcol(4)
	card.add_child(cv)
	cv.add_child(UiKit.lbl(GameState.player_name if GameState.player_name != "" else "مسافر", 34, UiKit.CREAM, HORIZONTAL_ALIGNMENT_RIGHT, true))
	cv.add_child(UiKit.lbl(("پسر" if a.gender == "m" else "دختر") + " · ۱۸ ساله · اهل " + GameState.hometown, 20, Color(1, 0.92, 0.82)))
	var chips := UiKit.hrow(8)
	cv.add_child(chips)
	for c in [("گواهینامه دارد" if GameState.has_license else "بدون گواهینامه"), ("گوشی هوشمند" if GameState.phone_model == "smart" else "گوشی ساده")]:
		var pc := PanelContainer.new()
		pc.add_theme_stylebox_override("panel", UiKit.sb(Color(1, 1, 1, 0.16), 20, 12))
		var cl := UiKit.lbl(c, 17, UiKit.CREAM, HORIZONTAL_ALIGNMENT_CENTER, true)
		cl.autowrap_mode = TextServer.AUTOWRAP_OFF
		pc.add_child(cl)
		chips.add_child(pc)
	match tab:
		"info":
			body.add_child(_row("موجودی کارت", GameState.fa_money(GameState.money)))
			body.add_child(_row("پول نقد", GameState.fa_money(GameState.cash)))
			var job := "راننده اسنپ" if GameState.has_license else "بیکار"
			body.add_child(_row("شغل", job + " — انتخاب شغل", true, func(): open_jobs()))
			body.add_child(_row("سفرهای اسنپ", GameState.fa_num(GameState.snap_rides)))
			body.add_child(_row("روز زندگی", GameState.fa_num(GameState.day)))
			body.add_child(_row("محل خواب امشب", "مسافرخانه" if GameState.has_room(main._night_id() if main else -9) else "نیمکت ایستگاه"))
			body.add_child(_row("محل زندگی", "محلهٔ چنار، تهران"))
		"skills":
			body.add_child(_row("آیین‌نامه رانندگی", "قبول" if GameState.theory_passed else "هنوز نه"))
			body.add_child(_row("گواهینامه پایه ۳", "دارد" if GameState.has_license else "ندارد"))
			body.add_child(_row("رانندگی اسنپ", GameState.fa_num(GameState.snap_rides) + " سفر"))
			body.add_child(UiKit.lbl("مهارت‌های بیشتر (آشپزی، فنی، بازار) در نسخه‌های بعدی می‌آیند.", 18, UiKit.CREAM_DIM))
		"life":
			for s in [["سلامتی", GameState.health], ["سیری", GameState.hunger], ["تشنگی (آب بدن)", GameState.thirst], ["انرژی", GameState.energy]]:
				body.add_child(_row(s[0], GameState.fa_num(int(s[1])) + " از ۱۰۰"))
			body.add_child(UiKit.lbl("غذا سیری می‌دهد، آب و دوغ تشنگی را رفع می‌کند و خواب انرژی را برمی‌گرداند.", 18, UiKit.CREAM_DIM))

func open_jobs() -> void:
	var body := _open_sheet("شغل‌ها و کاریابی", "job")
	body.add_child(UiKit.lbl("یک شغل انتخاب کن، شرطش را ببین و یاد بگیر. فعلاً اسنپ فعال است؛ بقیه در راه‌اند.", 20, UiKit.CREAM_DIM))
	var g := GridContainer.new()
	g.columns = 2
	g.layout_direction = Control.LAYOUT_DIRECTION_RTL
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 12)
	body.add_child(g)
	var jobs := [
		["راننده اسنپ", "درآمد هر سفر ۱۰ تا ۲۰ هزار تومان", "car", "ready" if GameState.has_license else "license"],
		["پیک موتوری", "بزودی — نیاز به گواهینامه موتور", "bag", "soon"],
		["صندوقدار سوپرمارکت", "بزودی — شیفت روزانه", "job", "soon"],
		["آشپز کبابی", "بزودی — مهارت آشپزی", "bread", "soon"],
		["مکانیک", "بزودی — مدرک فنی‌وحرفه‌ای", "job", "soon"],
		["پیک قاچاق (بین بازیکنان)", "بخش آنلاین — هنوز فعال نیست", "drop", "online"],
	]
	for j in jobs:
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", UiKit.sb(Color(0.2, 0.15, 0.13, 0.95), 26, 18, UiKit.LINE, 1))
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(p)
		var v := UiKit.vcol(6)
		p.add_child(v)
		var ic := UiIcon.new(j[2], UiKit.GOLD)
		ic.custom_minimum_size = Vector2(46, 46)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_END
		v.add_child(ic)
		v.add_child(UiKit.lbl(j[0], 24, UiKit.CREAM, HORIZONTAL_ALIGNMENT_RIGHT, true))
		v.add_child(UiKit.lbl(j[1], 18, UiKit.CREAM_DIM))
		match j[3]:
			"ready":
				v.add_child(UiKit.btn("آنلاین شو در اسنپ" if not (main and main.snap_online) else "آنلاین هستی", _job_snap, 20, "red"))
			"license":
				v.add_child(UiKit.btn("قفل: اول گواهینامه — برو آموزشگاه", _job_school, 18, "chip"))
			_:
				var lk := PanelContainer.new()
				lk.add_theme_stylebox_override("panel", UiKit.sb(Color(0, 0, 0, 0.25), 18, 12))
				lk.add_child(UiKit.lbl("قفل", 17, UiKit.CREAM_DIM, HORIZONTAL_ALIGNMENT_CENTER, true))
				v.add_child(lk)

func _job_snap() -> void:
	close_menu()
	if main and not main.snap_online:
		main.snap_toggle()

func _job_school() -> void:
	close_menu()
	if main:
		main.set_target(main.map_markers["school"])
		show_toast("ستون سبز: آموزشگاه رانندگی")

func _open_closet() -> void:
	close_menu()
	if main:
		main.open_closet()

func open_bag() -> void:
	var body := _open_sheet("کیف", "bag")
	# v0.4: four stat cards (icon tile + label + value) instead of plain text rows
	var vs := get_viewport().get_visible_rect().size
	var cw: float = (min(880.0, vs.x - 60) - 44.0 - 28.0 - 16.0 - 12.0) / 2.0
	var sg := GridContainer.new()
	sg.columns = 2
	sg.layout_direction = Control.LAYOUT_DIRECTION_RTL
	sg.add_theme_constant_override("h_separation", 12)
	sg.add_theme_constant_override("v_separation", 12)
	body.add_child(sg)
	var stats := [["cash", Color("#2F5FB3"), "کارت بانکی", GameState.fa_money(GameState.money)],
		["cash", Color("#2E9D5B"), "پول نقد", GameState.fa_money(GameState.cash)],
		["phone", Color("#5B6EE1"), "گوشی", "هوشمند" if GameState.phone_model == "smart" else "ساده"],
		["car", Color("#D07B22"), "گواهینامه", "دارد" if GameState.has_license else "ندارد"]]
	for st in stats:
		var c := PanelContainer.new()
		c.add_theme_stylebox_override("panel", UiKit.sb(Color(0.21, 0.16, 0.135, 0.97), 20, 12, UiKit.LINE, 1))
		c.custom_minimum_size = Vector2(cw, 78)
		sg.add_child(c)
		var hr := UiKit.hrow(10)
		hr.layout_direction = Control.LAYOUT_DIRECTION_RTL
		c.add_child(hr)
		var t := UiIcon.new(st[0], Color.WHITE)
		t.bg = st[1]
		t.bg_radius = 14
		t.custom_minimum_size = Vector2(52, 52)
		t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hr.add_child(t)
		var vc := UiKit.vcol(0)
		hr.add_child(vc)
		var l1 := UiKit.lbl(st[2], 16, UiKit.CREAM_DIM)
		l1.custom_minimum_size = Vector2(cw - 100, 0)
		vc.add_child(l1)
		var l2 := UiKit.lbl(st[3], 21, UiKit.CREAM, HORIZONTAL_ALIGNMENT_RIGHT, true)
		l2.custom_minimum_size = Vector2(cw - 100, 0)
		vc.add_child(l2)
	body.add_child(UiKit.lbl("وسایل توی کیف", 22, UiKit.CREAM, HORIZONTAL_ALIGNMENT_RIGHT, true))
	_bag_items_into(body)
	body.add_child(UiKit.lbl("لباس‌هایی که داری", 22, UiKit.CREAM, HORIZONTAL_ALIGNMENT_RIGHT, true))
	var names := []
	for id in GameState.owned:
		names.append(Wardrobe.name_fa(id))
	body.add_child(UiKit.lbl("، ".join(names) if names.size() > 0 else "هنوز هیچ", 19, UiKit.CREAM_DIM))
	var b := UiKit.btn("کمد لباس — عوض کردن لباس", _open_closet, 22, "gold")
	b.custom_minimum_size = Vector2(0, 62)
	body.add_child(b)

func open_map() -> void:
	var body := _open_sheet("نقشهٔ محلهٔ چنار", "map")
	var mv := MapView.new()
	mv.main = main
	mv.custom_minimum_size = Vector2(0, get_viewport().get_visible_rect().size.y - 300)
	mv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(mv)
	# tap a place to route there (green ring on the map + target beam in the world)
	body.add_child(UiKit.lbl("مسیریابی: روی یک مکان بزن", 18, UiKit.CREAM_DIM))
	var fl := HFlowContainer.new()
	fl.layout_direction = Control.LAYOUT_DIRECTION_RTL
	fl.add_theme_constant_override("h_separation", 8)
	fl.add_theme_constant_override("v_separation", 8)
	body.add_child(fl)
	for k in main.map_markers:
		var d: Array = MapView.MARK.get(k, [k, "star", UiKit.LINE])
		var chipb := Button.new()
		chipb.text = "  " + d[0]
		chipb.add_theme_font_override("font", Mat.font_bold)
		chipb.add_theme_font_size_override("font_size", 18)
		chipb.add_theme_stylebox_override("normal", UiKit.sb((d[2] as Color).darkened(0.35), 24, 14, (d[2] as Color), 1))
		chipb.add_theme_stylebox_override("hover", UiKit.sb((d[2] as Color).darkened(0.2), 24, 14, (d[2] as Color), 1))
		chipb.add_theme_stylebox_override("pressed", UiKit.sb((d[2] as Color), 24, 14))
		chipb.custom_minimum_size = Vector2(0, 50)
		var key: String = k
		chipb.pressed.connect(func():
			main.set_target(main.map_markers[key])
			close_menu()
			show_toast("مسیر " + d[0] + " روی نقشه سبز شد"))
		fl.add_child(chipb)
	# v0.8: route to the nearest shop of a kind (the dots on the map)
	body.add_child(UiKit.lbl("نزدیک‌ترین مغازه", 18, UiKit.CREAM_DIM))
	var fl2 := HFlowContainer.new()
	fl2.layout_direction = Control.LAYOUT_DIRECTION_RTL
	fl2.add_theme_constant_override("h_separation", 8)
	fl2.add_theme_constant_override("v_separation", 8)
	body.add_child(fl2)
	var have := {}
	for sh in main.city.small_shops:
		have[str(sh.cat)] = true
	for ck in MapView.CAT_MARK:
		if not have.has(ck):
			continue
		var cm: Array = MapView.CAT_MARK[ck]
		var cb := Button.new()
		cb.text = "● " + cm[0]
		cb.add_theme_font_override("font", Mat.font_bold)
		cb.add_theme_font_size_override("font_size", 16)
		cb.add_theme_color_override("font_color", Color(1, 0.96, 0.88))
		cb.add_theme_stylebox_override("normal", UiKit.sb((cm[1] as Color).darkened(0.45), 20, 12, (cm[1] as Color), 1))
		cb.add_theme_stylebox_override("hover", UiKit.sb((cm[1] as Color).darkened(0.25), 20, 12, (cm[1] as Color), 1))
		cb.add_theme_stylebox_override("pressed", UiKit.sb((cm[1] as Color), 20, 12))
		cb.custom_minimum_size = Vector2(0, 44)
		var ckey: String = ck
		var cname: String = cm[0]
		cb.pressed.connect(func():
			var tp = main.nearest_shop(ckey)
			if tp == null:
				return
			main.set_target(tp)
			close_menu()
			show_toast("مسیر نزدیک‌ترین " + cname + " روی نقشه سبز شد"))
		fl2.add_child(cb)

func open_game_menu() -> void:
	if GameState.ui_blocking and menu_panel == null:
		return
	var body := _open_sheet("منو", "menu")
	_settings_into(body)
	body.add_child(_menu_row("dice", Color("#3a2f2a"), "کنسول توسعه‌دهنده", "نیاز به رمز دارد", _console_pin))

var _pin_edit: LineEdit
func _console_pin() -> void:
	var body := _open_sheet("کنسول", "menu")
	body.add_child(UiKit.lbl("رمز کنسول را وارد کن:", 22))
	_pin_edit = LineEdit.new()
	_pin_edit.secret = true
	_pin_edit.text_direction = Control.TEXT_DIRECTION_LTR
	_pin_edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	_pin_edit.custom_minimum_size = Vector2(0, 60)
	body.add_child(_pin_edit)
	body.add_child(UiKit.btn("ورود", _check_pin, 22, "red"))

func _check_pin() -> void:
	if _pin_edit.text.strip_edges() == "1234":
		_console()
	else:
		show_toast("رمز اشتباه است")

func _give_all_clothes() -> void:
	for id in Wardrobe.ITEMS:
		GameState.own(id)
	show_toast("همه لباس‌ها به کمدت اضافه شد")

func _console() -> void:
	var body := _open_sheet("کنسول توسعه‌دهنده", "menu")
	var cmds := [
		["+۱۰۰٬۰۰۰ تومان", func(): GameState.add_money(100000, "کنسول")],
		["گواهینامه بده", func(): GameState.theory_passed = true; GameState.has_license = true; show_toast("گواهینامه صادر شد")],
		["سلامتی و نیازها کامل", func(): GameState.health = 100; GameState.hunger = 100; GameState.thirst = 100; GameState.energy = 100],
		["گوشی هوشمند", func(): GameState.phone_model = "smart"],
		["۳ ساعت جلو", func(): GameState.minutes = fmod(GameState.minutes + 180.0, 1440.0)],
		["برو آموزشگاه", func(): close_menu(); main.player.teleport(main.map_markers["school"] + Vector3(0, 0.3, 6), PI)],
		["برو ایستگاه", func(): close_menu(); main.player.teleport(main.city.points["bus"], main.city.points["bus_yaw"])],
		["همه لباس‌ها را بده", _give_all_clothes],
	]
	var g := GridContainer.new()
	g.columns = 2
	g.layout_direction = Control.LAYOUT_DIRECTION_RTL
	body.add_child(g)
	for c in cmds:
		var b := UiKit.btn(c[0], c[1], 20)
		b.custom_minimum_size = Vector2(300, 60)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(b)

# ------------------------------------------------------------ generic menu (shops)
## v0.4 shop sheet: wallet chip, shopkeeper line in a speech bubble, products as a 2-column grid of
## cards (icon tile, name, short description, gold price pill, big buy button), RTL throughout.
static func item_icon(id: String) -> Array:
	var food := ["bread", "cheese", "beans", "puff", "chips", "apple", "falafel", "koobideh", "joojeh", "ghormeh"]
	var drink := ["water", "milk", "juice", "doogh", "chai", "tea"]
	if id in food: return ["bread" if id in ["bread", "cheese", "beans", "puff", "chips", "apple"] else "eat", Color("#D98B2B")]
	if id in drink: return ["drop", Color("#3B8FD9")]
	if id in ["heal", "medkit", "painkiller"]: return ["plus", Color("#DC4A3E")]
	if id in ["smart", "sim", "sim_big"]: return ["phone" if id == "smart" else "chat", Color("#5B6EE1")]
	if id in ["bed", "week"]: return ["bed", Color("#8A5A3C")]
	if id.begins_with("ammo"): return ["reload", Color("#6B6B6B")]
	if Items.def(id).get("kind", "") == "weapon": return ["aim", Color("#4A4A4A")]
	if id.begins_with("s_") or id.begins_with("p_"): return ["shirt", Color("#3FA66B")]
	return ["bag", Color("#E9A93A")]

func open_menu(title: String, subtitle: String, items: Array, on_buy: Callable) -> void:
	var body := _open_sheet(title, "cart")
	var vs := get_viewport().get_visible_rect().size
	var sheet_w: float = min(880.0, vs.x - 60) - 44.0 - 28.0 - 16.0     # panel padding + margins + scrollbar
	var two_cols: bool = sheet_w > 700.0
	var card_w: float = (sheet_w - 12.0) / 2.0 if two_cols else sheet_w
	var top := UiKit.hrow(10)
	top.layout_direction = Control.LAYOUT_DIRECTION_RTL
	body.add_child(top)
	if subtitle != "":
		var bub := PanelContainer.new()
		bub.add_theme_stylebox_override("panel", UiKit.sb(Color(0.24, 0.18, 0.15, 1), 18, 14, UiKit.LINE, 1))
		bub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sl := UiKit.lbl(subtitle, 19, UiKit.CREAM_DIM)
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sl.custom_minimum_size = Vector2(sheet_w - 300.0, 0)
		bub.add_child(sl)
		top.add_child(bub)
	else:
		var sp := Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(sp)
	var wal := PanelContainer.new()
	wal.add_theme_stylebox_override("panel", UiKit.sb(Color(0.1, 0.075, 0.065, 1), 22, 14, UiKit.GOLD.darkened(0.3), 2))
	var wr := UiKit.hrow(6)
	wr.layout_direction = Control.LAYOUT_DIRECTION_RTL
	var wic := UiIcon.new("cash", UiKit.GOLD)
	wic.custom_minimum_size = Vector2(30, 30)
	wr.add_child(wic)
	var cash_only: bool = items.size() > 0 and str(items[0].get("button", "")) == "خرید نقدی"
	var wl := UiKit.lbl(GameState.fa_money(GameState.cash if cash_only else GameState.money), 20, UiKit.GOLD, HORIZONTAL_ALIGNMENT_RIGHT, true)
	wl.autowrap_mode = TextServer.AUTOWRAP_OFF
	wr.add_child(wl)
	wal.add_child(wr)
	wal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(wal)
	var grid := GridContainer.new()
	grid.columns = 2 if two_cols else 1
	grid.layout_direction = Control.LAYOUT_DIRECTION_RTL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(grid)
	for it in items:
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", UiKit.sb(Color(0.21, 0.16, 0.135, 0.97), 22, 14, UiKit.LINE, 1))
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p.custom_minimum_size = Vector2(card_w, 118)     # explicit width: autowrap labels need it
		grid.add_child(p)
		var row := UiKit.hrow(12)
		row.layout_direction = Control.LAYOUT_DIRECTION_RTL
		p.add_child(row)
		var ii := item_icon(str(it.get("id", "")))
		var tile := UiIcon.new(ii[0], Color.WHITE)
		tile.bg = (ii[1] as Color)
		tile.bg_radius = 18
		tile.custom_minimum_size = Vector2(72, 72)
		tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if it.has("color"):
			tile.bg = Color.html(it.color)
		row.add_child(tile)
		var col := UiKit.vcol(4)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(col)
		var txt_w: float = card_w - 72.0 - 12.0 - 28.0
		var nl := UiKit.lbl(it.name, 21, UiKit.CREAM, HORIZONTAL_ALIGNMENT_RIGHT, true)
		nl.custom_minimum_size = Vector2(txt_w, 0)
		col.add_child(nl)
		if it.has("desc"):
			var dl := UiKit.lbl(it.desc, 16, UiKit.CREAM_DIM)
			dl.custom_minimum_size = Vector2(txt_w, 0)
			col.add_child(dl)
		var brow := UiKit.hrow(8)
		brow.layout_direction = Control.LAYOUT_DIRECTION_RTL
		col.add_child(brow)
		if int(it.price) > 0:
			var pp := PanelContainer.new()
			pp.add_theme_stylebox_override("panel", UiKit.sb(Color(0.95, 0.72, 0.25, 0.16), 14, 10, UiKit.GOLD.darkened(0.2), 1))
			var pl := UiKit.lbl(GameState.fa_money(int(it.price)), 17, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER, true)
			pl.autowrap_mode = TextServer.AUTOWRAP_OFF
			pp.add_child(pl)
			pp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			brow.add_child(pp)
		var spc := Control.new()
		spc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		brow.add_child(spc)
		var b := UiKit.btn(it.get("button", "خرید"), func(): on_buy.call(it), 19, "red")
		b.custom_minimum_size = Vector2(104, 50)
		brow.add_child(b)

func close_menu() -> void:
	if menu_panel:
		menu_panel.queue_free()
		menu_panel = null
	GameState.ui_blocking = quiz_panel != null or creation_panel != null or main_menu != null

# ------------------------------------------------------------ quiz
func open_quiz(q: Dictionary, idx: int, total: int, on_answer: Callable, title := "آزمون آیین‌نامه") -> void:
	close_quiz()
	GameState.ui_blocking = true
	quiz_panel = PanelContainer.new()
	root.add_child(quiz_panel)
	var vs := get_viewport().get_visible_rect().size
	quiz_panel.position = Vector2(vs.x / 2 - 390, 50)
	quiz_panel.size = Vector2(780, 0)
	var v := UiKit.vcol(12)
	quiz_panel.add_child(v)
	v.add_child(UiKit.lbl(title + " — سؤال " + GameState.fa_num(idx + 1) + " از " + GameState.fa_num(total), 22, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER, true))
	v.add_child(UiKit.lbl(q.q, 28, UiKit.CREAM, HORIZONTAL_ALIGNMENT_RIGHT, true))
	for i in q.a.size():
		var b := UiKit.btn(q.a[i], func(): on_answer.call(i), 24)
		b.custom_minimum_size = Vector2(0, 62)
		v.add_child(b)

func close_quiz() -> void:
	if quiz_panel:
		quiz_panel.queue_free()
		quiz_panel = null
	GameState.ui_blocking = menu_panel != null or creation_panel != null or main_menu != null

# ------------------------------------------------------------ dialogs
func confirm(text: String, yes_text: String, on_yes: Callable, no_text := "نه", on_no := Callable()) -> void:
	close_menu()
	GameState.ui_blocking = true
	var holder := Control.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(holder)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.4)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.add_child(dim)
	menu_panel = holder
	var p := PanelContainer.new()
	holder.add_child(p)
	var vs := get_viewport().get_visible_rect().size
	p.position = Vector2(vs.x / 2 - 320, vs.y * 0.22)
	p.size = Vector2(640, 0)
	var v := UiKit.vcol(16)
	p.add_child(v)
	v.add_child(UiKit.lbl(text, 26, UiKit.CREAM, HORIZONTAL_ALIGNMENT_CENTER, true))
	var h := UiKit.hrow(16)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.layout_direction = Control.LAYOUT_DIRECTION_RTL
	v.add_child(h)
	var by := UiKit.btn(yes_text, func(): close_menu(); on_yes.call(), 26, "red")
	by.custom_minimum_size = Vector2(220, 64)
	h.add_child(by)
	if no_text != "":
		var bn := UiKit.btn(no_text, func(): close_menu(); if on_no.is_valid(): on_no.call(), 26, "outline")
		bn.custom_minimum_size = Vector2(160, 64)
		h.add_child(bn)

# ------------------------------------------------------------ login card (main menu) over the city
var _auth_mode := "login"
var _auth_err: Label
var _auth_user: LineEdit
var _auth_pw: LineEdit
var _auth_pw2: LineEdit
var _auth_cbs := []

func open_main_menu(has_save: bool, on_continue: Callable, on_new: Callable) -> void:
	GameState.ui_blocking = true
	_auth_cbs = [on_continue, on_new]
	if main_menu:
		main_menu.queue_free()
	main_menu = Control.new()
	main_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(main_menu)
	var bg := ColorRect.new()
	bg.color = Color(0.1, 0.05, 0.04, 0.35)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	main_menu.add_child(bg)
	var vs := get_viewport().get_visible_rect().size
	var logo := TextureRect.new()
	logo.texture = UiKit.logo_tex()
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.size = Vector2(vs.x * 0.36, vs.y * 0.5)
	logo.position = Vector2(vs.x * 0.06, vs.y * 0.14)
	main_menu.add_child(logo)
	var tag := UiKit.lbl("یک شهر · هزار زندگی", 28, UiKit.CREAM, HORIZONTAL_ALIGNMENT_CENTER, true)
	tag.add_theme_color_override("font_outline_color", Color(0.3, 0.08, 0.06, 0.9))
	tag.add_theme_constant_override("outline_size", 8)
	tag.position = Vector2(logo.position.x, logo.position.y + logo.size.y)
	tag.size = Vector2(logo.size.x, 40)
	main_menu.add_child(tag)
	var ver := UiKit.lbl("نسخه ۰٫۳ — تک‌نفره + آنلاین آزمایشی", 18, UiKit.CREAM_DIM, HORIZONTAL_ALIGNMENT_CENTER)
	ver.position = Vector2(logo.position.x, tag.position.y + 40)
	ver.size = Vector2(logo.size.x, 30)
	main_menu.add_child(ver)
	_build_auth_card(has_save)

func _build_auth_card(has_save: bool) -> void:
	var old := main_menu.get_node_or_null("Card")
	if old:
		old.queue_free()
	var vs := get_viewport().get_visible_rect().size
	var card := PanelContainer.new()
	card.name = "Card"
	card.add_theme_stylebox_override("panel", UiKit.sb(Color(0.17, 0.125, 0.11, 0.9), 30, 26, Color(0.99, 0.91, 0.71, 0.16), 1))
	var w: float = min(520.0, vs.x * 0.44)
	card.position = Vector2(vs.x - w - vs.x * 0.06, 24)
	card.size = Vector2(w, vs.y - 48)
	main_menu.add_child(card)
	var v := UiKit.vcol(10)
	card.add_child(v)
	v.add_child(UiKit.lbl("ورود به شهر", 32, UiKit.CREAM, HORIZONTAL_ALIGNMENT_RIGHT, true))
	v.add_child(UiKit.lbl("حساب بساز یا وارد شو؛ همه‌چیز روی همین گوشی ذخیره می‌شه.", 18, UiKit.CREAM_DIM))
	var seg := PanelContainer.new()
	seg.add_theme_stylebox_override("panel", UiKit.sb(Color(0.24, 0.19, 0.17, 0.95), 22, 6))
	v.add_child(seg)
	var sh := UiKit.hrow(6)
	sh.layout_direction = Control.LAYOUT_DIRECTION_RTL
	seg.add_child(sh)
	for m in [["login", "ورود"], ["register", "ثبت‌نام"]]:
		var b := UiKit.btn(m[1], func(): _auth_mode = m[0]; _build_auth_card(has_save), 22, "chip_on" if _auth_mode == m[0] else "outline")
		b.custom_minimum_size = Vector2(0, 52)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if _auth_mode != m[0]:
			b.add_theme_stylebox_override("normal", UiKit.sb(Color(0, 0, 0, 0), 18, 12))
		sh.add_child(b)
	_auth_user = _field(v, "نام کاربری", false)
	_auth_pw = _field(v, "رمز عبور", true)
	_auth_pw2 = null
	if _auth_mode == "register":
		_auth_pw2 = _field(v, "تکرار رمز عبور", true)
	_auth_err = UiKit.lbl("", 17, Color(1, 0.6, 0.5))
	v.add_child(_auth_err)
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sp)
	var go := UiKit.btn("ساخت حساب و ادامه" if _auth_mode == "register" else "ورود و ادامه", _auth_submit, 24, "red")
	go.custom_minimum_size = Vector2(0, 62)
	v.add_child(go)
	var guest_txt := "ادامه به‌عنوان مهمان" if has_save else "بازی به‌عنوان مهمان"
	var gb := UiKit.btn(guest_txt, _auth_guest, 22, "outline")
	gb.custom_minimum_size = Vector2(0, 56)
	v.add_child(gb)
	var ob := UiKit.btn("آنلاین (آزمایشی)" + ("  ● وصل" if Network.is_active() else ""), open_online, 20, "chip")
	ob.custom_minimum_size = Vector2(0, 50)
	v.add_child(ob)

func _field(v: VBoxContainer, label: String, secret: bool) -> LineEdit:
	v.add_child(UiKit.lbl(label, 18, UiKit.CREAM_DIM))
	var e := LineEdit.new()
	e.secret = secret
	e.custom_minimum_size = Vector2(0, 54)
	e.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	e.text_direction = Control.TEXT_DIRECTION_RTL if not secret else Control.TEXT_DIRECTION_LTR
	e.add_theme_font_size_override("font_size", 22)
	v.add_child(e)
	return e

func _auth_submit() -> void:
	var u := _auth_user.text.strip_edges()
	var pw := _auth_pw.text
	var err := ""
	if _auth_mode == "register":
		if _auth_pw2 and _auth_pw2.text != pw:
			err = "رمزها یکی نیستند."
		else:
			err = GameState.register_account(u, pw)
	else:
		err = GameState.login_account(u, pw)
	if err != "":
		_auth_err.text = err
		return
	_auth_finish()

func _auth_guest() -> void:
	GameState.use_account("")
	_auth_finish()

func _auth_finish() -> void:
	var has := GameState.has_save()
	_close_main_menu()
	if has:
		_auth_cbs[0].call()
	else:
		_auth_cbs[1].call()

func _close_main_menu() -> void:
	if main_menu:
		main_menu.queue_free()
		main_menu = null
	GameState.ui_blocking = false
	if main and main.has_method("stop_menu_camera"):
		main.stop_menu_camera()

# ------------------------------------------------------------ character creation / clothes shop
var _creation_done_cb: Callable

func open_creation(on_change: Callable, on_done: Callable) -> void:
	GameState.ui_blocking = true
	var d := Dresser.new()
	d.setup("create", GameState.appearance, GameState.player_name)
	d.on_change = func(_l): pass
	creation_panel = d
	_creation_done_cb = on_done
	root.add_child(d)
	d.finished.connect(func(look: Dictionary, _c: int):
		var nm := d.player_name.strip_edges()
		GameState.player_name = nm if nm != "" else "مسافر"
		GameState.hometown = d.hometown
		GameState.age = d.age
		GameState.grade = School.grade_for_age(d.age) if d.age <= 18 else 0
		GameState.appearance = look
		for id in d.items_in(look):
			GameState.own(id)
		on_change.call()
		_creation_done())

func _creation_done() -> void:
	if creation_panel:
		creation_panel.queue_free()
		creation_panel = null
	GameState.ui_blocking = false
	_creation_done_cb.call()

func open_wardrobe(mode: String, title: String, on_done: Callable) -> void:
	close_menu()
	GameState.ui_blocking = true
	var d := Dresser.new()
	d.setup(mode, GameState.appearance, GameState.player_name, title)
	menu_panel = d
	root.add_child(d)
	d.cancelled.connect(close_menu)
	d.finished.connect(func(look: Dictionary, cost: int): on_done.call(look, cost, d))

func do_fade(cb: Callable, text := "") -> void:
	var l: Label = null
	if text != "":
		l = UiKit.lbl(text, 32, UiKit.CREAM, HORIZONTAL_ALIGNMENT_CENTER, true)
		var vs := get_viewport().get_visible_rect().size
		l.position = Vector2(vs.x / 2 - 420, vs.y / 2 - 50)
		l.size = Vector2(840, 100)
		l.modulate.a = 0
		root.add_child(l)
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 1.0, 0.6)
	if l:
		tw.parallel().tween_property(l, "modulate:a", 1.0, 0.6)
	tw.tween_callback(cb)
	tw.tween_interval(1.4)
	tw.tween_property(fade, "color:a", 0.0, 0.8)
	if l:
		tw.parallel().tween_property(l, "modulate:a", 0.0, 0.8)
		tw.tween_callback(l.queue_free)

# ============================================================ v3: context buttons, combat, wallet, ATM, console, phone apps
var ctx_box: HFlowContainer
var crosshair: Control
var ammo_lbl: Label
var stars: Control
var _cross_on := false
var console_panel: Control

func _build_v3() -> void:
	ctx_box = HFlowContainer.new()
	ctx_box.name = "Context"
	ctx_box.layout_direction = Control.LAYOUT_DIRECTION_RTL
	ctx_box.alignment = FlowContainer.ALIGNMENT_CENTER
	ctx_box.add_theme_constant_override("h_separation", 10)
	ctx_box.add_theme_constant_override("v_separation", 10)
	ctx_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(ctx_box)
	crosshair = Control.new()
	crosshair.name = "Crosshair"
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair.size = Vector2(44, 44)
	crosshair.draw.connect(func():
		var c := Vector2(22, 22)
		var col := Color(1, 1, 1, 0.92)
		for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			crosshair.draw_line(c + d * 6.0, c + d * 16.0, Color(0, 0, 0, 0.5), 5.0)
			crosshair.draw_line(c + d * 6.0, c + d * 16.0, col, 2.5)
		crosshair.draw_circle(c, 2.2, UiKit.RED))
	crosshair.visible = false
	root.add_child(crosshair)
	ammo_lbl = UiKit.lbl("", 30, UiKit.CREAM, HORIZONTAL_ALIGNMENT_CENTER, true)
	ammo_lbl.name = "Ammo"
	ammo_lbl.text_direction = Control.TEXT_DIRECTION_LTR
	ammo_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	ammo_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	ammo_lbl.add_theme_constant_override("outline_size", 6)
	root.add_child(ammo_lbl)
	stars = Control.new()
	stars.name = "Wanted"
	stars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stars.size = Vector2(150, 44)
	stars.draw.connect(_draw_stars)
	root.add_child(stars)

func _draw_stars() -> void:
	for i in 3:
		var c := Vector2(stars.size.x - 24 - i * 48, 22)
		var pts := PackedVector2Array()
		for k in 10:
			var r := 19.0 if k % 2 == 0 else 8.0
			var a := -PI / 2 + k * PI / 5
			pts.append(c + Vector2(cos(a), sin(a)) * r)
		var on := i < GameState.wanted
		stars.draw_colored_polygon(pts, UiKit.YELLOW if on else Color(0, 0, 0, 0.35))
		pts.append(pts[0])
		stars.draw_polyline(pts, Color(0, 0, 0, 0.7) if on else Color(1, 1, 1, 0.35), 2.0)

func _layout_v3(vs: Vector2) -> void:
	if ctx_box == null:
		return
	ctx_box.position = Vector2(vs.x / 2 - 330, vs.y - 250)
	ctx_box.size = Vector2(520, 0)
	crosshair.position = vs / 2 - Vector2(22, 22)
	ammo_lbl.position = Vector2(vs.x - 330, vs.y - 330)
	ammo_lbl.size = Vector2(150, 44)
	stars.position = Vector2(vs.x - 466, 104)

func _refresh_v3(show_hud: bool) -> void:
	if ctx_box == null:
		return
	ctx_box.visible = show_hud and not GameState.ui_blocking
	crosshair.visible = _cross_on and show_hud and not GameState.ui_blocking
	ammo_lbl.visible = show_hud and ammo_lbl.text != ""
	stars.visible = show_hud and GameState.wanted > 0
	if stars.visible:
		stars.queue_redraw()
	# keep the context row just above the buttons whatever its height
	var vs := get_viewport().get_visible_rect().size
	ctx_box.position.y = vs.y - 24 - ctx_box.size.y

## Context actions for the prop the player stands next to: [[id, label], ...]
func set_context(acts: Array, cb: Callable) -> void:
	for c in ctx_box.get_children():
		c.queue_free()
	ctx_box.size = Vector2(520, 0)
	var first := true
	for a in acts:
		var aid: String = a[0]
		var b := UiKit.btn(a[1], func(): cb.call(aid), 20, "red" if first else "dark")
		b.custom_minimum_size = Vector2(150, 56)
		b.set_meta("action", aid)
		ctx_box.add_child(b)
		first = false

func context_actions() -> Array:
	var out := []
	for c in ctx_box.get_children():
		if not c.is_queued_for_deletion():
			out.append(str(c.get_meta("action", "")))
	return out

func update_combat(ammo: String, cross: bool) -> void:
	ammo_lbl.text = ammo
	_cross_on = cross

func _bag_items_into(body: VBoxContainer) -> void:
	var ids: Array = GameState.inventory.keys()
	if ids.is_empty():
		body.add_child(UiKit.lbl("کیفت خالی است.", 19, UiKit.CREAM_DIM))
		return
	for id in ids:
		var d := Items.def(id)
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", UiKit.sb(Color(0.2, 0.15, 0.13, 0.95), 20, 12, UiKit.LINE, 1))
		body.add_child(p)
		var row := UiKit.hrow(10)
		row.layout_direction = Control.LAYOUT_DIRECTION_RTL
		p.add_child(row)
		var extra := ""
		if Items.is_gun(id):
			extra = "  · فشنگ " + GameState.fa_num(int(GameState.mag.get(id, 0)) + int(GameState.ammo.get(id, 0)))
		var nm := UiKit.lbl(Items.name_fa(id) + "  ×" + GameState.fa_num(GameState.count(id)) + extra + ("  (در دست)" if GameState.held == id else ""), 21, UiKit.CREAM, HORIZONTAL_ALIGNMENT_RIGHT, true)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(nm)
		if Items.is_consumable(id):
			var e := UiKit.btn({"drink": "نوشیدن", "med": "مصرف"}.get(d.get("kind", ""), "خوردن"), func():
				close_menu()
				main.consume_item(id)
				main._play_eat_anim(), 19, "gold")
			e.custom_minimum_size = Vector2(110, 50)
			row.add_child(e)
		if GameState.held != id:
			var hb := UiKit.btn("در دست بگیر", func(): close_menu(); main.hold_item(id), 19, "red")
			hb.custom_minimum_size = Vector2(140, 50)
			row.add_child(hb)
		else:
			var sb2 := UiKit.btn("بگذار در کیف", func(): close_menu(); main.stow_item(), 19, "outline")
			sb2.custom_minimum_size = Vector2(140, 50)
			row.add_child(sb2)

func open_wallet() -> void:
	var body := _open_sheet("کیف پول", "bag")
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiKit.grad_sb(Color(0.12, 0.3, 0.62), Color(0.06, 0.16, 0.38), 26, 22))
	card.custom_minimum_size = Vector2(0, 170)
	body.add_child(card)
	var cv := UiKit.vcol(6)
	card.add_child(cv)
	cv.add_child(UiKit.lbl("کارت بانک ملی", 22, UiKit.CREAM, HORIZONTAL_ALIGNMENT_RIGHT, true))
	cv.add_child(UiKit.lbl(GameState.fa_digits("6037 9971 •••• 1392"), 26, Color(1, 1, 1, 0.85), HORIZONTAL_ALIGNMENT_LEFT))
	cv.add_child(UiKit.lbl("موجودی: " + GameState.fa_money(GameState.money), 28, UiKit.GOLD, HORIZONTAL_ALIGNMENT_RIGHT, true))
	var cash := PanelContainer.new()
	cash.add_theme_stylebox_override("panel", UiKit.sb(Color(0.3, 0.42, 0.25, 0.95), 22, 18))
	body.add_child(cash)
	var cw := UiKit.vcol(4)
	cash.add_child(cw)
	cw.add_child(UiKit.lbl("پول نقد", 22, UiKit.CREAM, HORIZONTAL_ALIGNMENT_RIGHT, true))
	cw.add_child(UiKit.lbl(GameState.fa_money(GameState.cash), 30, UiKit.CREAM, HORIZONTAL_ALIGNMENT_RIGHT, true))
	body.add_child(UiKit.lbl("کارت برای فروشگاه‌ها و اسنپ؛ نقد برای دکه و فروشندهٔ کوچه. نقد را از عابربانک بگیر.", 18, UiKit.CREAM_DIM))

func open_atm() -> void:
	var body := _open_sheet("عابربانک ملی", "bag")
	body.add_child(_row("موجودی کارت", GameState.fa_money(GameState.money)))
	body.add_child(_row("نقد در کیف", GameState.fa_money(GameState.cash)))
	body.add_child(UiKit.lbl("برداشت وجه نقد", 22, UiKit.CREAM, HORIZONTAL_ALIGNMENT_RIGHT, true))
	var g := GridContainer.new()
	g.columns = 2
	g.layout_direction = Control.LAYOUT_DIRECTION_RTL
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	body.add_child(g)
	for v in [20000, 50000, 100000, 500000]:
		var b := UiKit.btn(GameState.fa_money(v), func():
			if main.atm_withdraw(v):
				open_atm(), 22, "red")
		b.custom_minimum_size = Vector2(300, 60)
		g.add_child(b)
	var d := UiKit.btn("واریز همه پول نقد به کارت", func():
		if main.atm_deposit():
			open_atm(), 22, "gold")
	d.custom_minimum_size = Vector2(0, 60)
	body.add_child(d)

# ---------------------------------------------------------------- console mini-game ("شکار ستاره")
var _cg := {}

func open_console_game(on_done: Callable) -> void:
	close_console_game()
	close_menu()
	tip_panel.visible = false
	_tip_queue.clear()
	GameState.ui_blocking = true
	var vs := get_viewport().get_visible_rect().size
	console_panel = Control.new()
	console_panel.name = "ConsoleGame"
	console_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(console_panel)
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.04, 0.1, 0.94)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	console_panel.add_child(bg)
	var title := UiKit.lbl("شکار ستاره", 32, UiKit.GOLD, HORIZONTAL_ALIGNMENT_RIGHT, true)
	title.position = Vector2(vs.x - 430, 20)
	title.size = Vector2(400, 50)
	console_panel.add_child(title)
	var info := UiKit.lbl("", 28, UiKit.CREAM, HORIZONTAL_ALIGNMENT_CENTER, true)
	info.autowrap_mode = TextServer.AUTOWRAP_OFF
	info.position = Vector2(vs.x / 2 - 220, 22)
	info.size = Vector2(440, 50)
	console_panel.add_child(info)
	var ex := UiKit.btn("خروج", func(): _console_end(true), 22, "red")
	ex.position = Vector2(30, 18)
	ex.size = Vector2(130, 56)
	console_panel.add_child(ex)
	var hint := UiKit.lbl("روی ستاره‌ها بزن!", 20, UiKit.CREAM_DIM, HORIZONTAL_ALIGNMENT_CENTER)
	hint.position = Vector2(0, vs.y - 50)
	hint.size = Vector2(vs.x, 36)
	console_panel.add_child(hint)
	var star := Button.new()
	star.custom_minimum_size = Vector2(96, 96)
	star.size = Vector2(96, 96)
	star.flat = true
	var sc := Control.new()
	sc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sc.size = Vector2(96, 96)
	sc.draw.connect(func():
		var pts := PackedVector2Array()
		for k in 10:
			var r := 44.0 if k % 2 == 0 else 19.0
			var a := -PI / 2 + k * PI / 5
			pts.append(Vector2(48, 48) + Vector2(cos(a), sin(a)) * r)
		sc.draw_colored_polygon(pts, UiKit.YELLOW))
	star.add_child(sc)
	console_panel.add_child(star)
	_cg = {"score": 0, "t": 20.0, "star": star, "info": info, "cb": on_done, "done": false}
	star.pressed.connect(func():
		_cg.score += 1
		_console_move_star())
	_console_move_star()
	var tm := Timer.new()
	tm.wait_time = 0.1
	tm.autostart = true
	console_panel.add_child(tm)
	tm.timeout.connect(_console_tick)
	_console_tick()

func _console_move_star() -> void:
	var vs := get_viewport().get_visible_rect().size
	var s: Button = _cg.star
	s.position = Vector2(randf_range(40, vs.x - 140), randf_range(100, vs.y - 120))

func console_tap() -> void:     # used by the smoke test
	if not _cg.is_empty():
		(_cg.star as Button).pressed.emit()

func _console_tick() -> void:
	if _cg.is_empty() or _cg.done:
		return
	_cg.t -= 0.1
	(_cg.info as Label).text = "امتیاز " + GameState.fa_num(_cg.score) + "  ·  " + GameState.fa_num(int(ceil(max(_cg.t, 0.0)))) + " ثانیه"
	if _cg.t <= 0.0:
		_console_end(false)

func _console_end(_quit: bool) -> void:
	if _cg.is_empty() or _cg.done:
		return
	_cg.done = true
	var sc: int = _cg.score
	var cb: Callable = _cg.cb
	close_console_game()
	cb.call(sc)

func close_console_game() -> void:
	if console_panel:
		console_panel.queue_free()
		console_panel = null
	_cg = {}
	GameState.ui_blocking = menu_panel != null or quiz_panel != null or creation_panel != null or main_menu != null

# ---------------------------------------------------------------- phone: camera, gallery, contacts
func _app_camera() -> void:
	_clear_phone("دوربین")
	phone_content.add_child(UiKit.lbl("گوشی را پایین می‌آوری و از همین منظره عکس می‌گیری.", 20, UiKit.CREAM_DIM))
	var b := UiKit.btn("عکس بگیر", _shoot_photo, 26, "red")
	b.custom_minimum_size = Vector2(0, 90)
	phone_content.add_child(b)
	phone_content.add_child(UiKit.lbl("عکس‌های گرفته‌شده: " + GameState.fa_num(GameState.photos), 20))

func _shoot_photo() -> void:
	phone_panel.visible = false
	var was := root.visible
	root.visible = false
	var p: String = await main.take_photo()
	root.visible = was
	phone_panel.visible = true
	show_toast("عکس ذخیره شد در گالری." if p != "" else "دوربین در این دستگاه کار نکرد.")
	_app_gallery()

func _app_gallery() -> void:
	_clear_phone("گالری")
	var files: Array = []
	var da := DirAccess.open("user://photos")
	if da:
		for f in da.get_files():
			if f.ends_with(".png"):
				files.append(f)
	files.sort()
	files.reverse()
	if files.is_empty():
		phone_content.add_child(_empty_state("camera", Color("#5B6EE1"), "گالری خالیه", "با اپ دوربین از شهر عکس بگیر.", "باز کردن دوربین", func(): _app_camera()))
		return
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	phone_content.add_child(g)
	for f in files.slice(0, 12):
		var img := Image.load_from_file("user://photos/" + f)
		if img == null or img.is_empty():
			continue
		var tr := TextureRect.new()
		tr.texture = ImageTexture.create_from_image(img)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.custom_minimum_size = Vector2(176, 110)
		g.add_child(tr)

const CONTACTS := [
	["بنیامین", ["فعلاً سرم شلوغه، بعداً حرف می‌زنیم. گواهینامه‌ات رو گرفتی؟", "برو آموزشگاه ایمان، بعد اسنپ کار کن. پول درمیاد.", "حواست به پلیس باشه!"]],
	["مامان", ["سلام عزیزم! غذا خوردی؟ مواظب خودت باش.", "زنگ بزن بهم، دلم تنگ شده.", "شب زود بخواب عزیزم."]],
	["پشتیبانی اسنپ", ["سلام، درخواست شما ثبت شد. همکاران ما به‌زودی پاسخ می‌دهند.", "برای کار با اسنپ گواهینامه معتبر لازم است."]],
	["آموزشگاه ایمان", ["کلاس آیین‌نامه هر روز برقرار است. منتظرتان هستیم.", "شهریه را در پذیرش آموزشگاه پرداخت کنید."]],
	["حسن مکانیک", ["الان دستم بنده، ماشینت چشه؟ بیار تعمیرگاه.", "قطعه‌اش رو باید سفارش بدم، دو روز دیگه."]],
]

func _app_contacts() -> void:
	_clear_phone("مخاطب‌ها")
	phone_content.add_child(UiKit.lbl("بازی هنوز آفلاین است؛ مخاطب‌ها پاسخ خودکار می‌دهند.", 17, UiKit.CREAM_DIM))
	var cols := [Color("#E9A93A"), Color("#D9483B"), Color("#2FB36B"), Color("#5B6EE1"), Color("#6B7280")]
	var hints := ["دوست", "خانواده", "پشتیبانی", "آموزشگاه رانندگی", "تعمیرگاه"]
	for i in CONTACTS.size():
		var c: Array = CONTACTS[i]
		var idx := i
		phone_content.add_child(_menu_row("person", cols[i % cols.size()], c[0], hints[i % hints.size()], func(): _app_chat(idx)))

func _app_chat(i: int) -> void:
	var c: Array = CONTACTS[i]
	_clear_phone(c[0])
	for m in GameState.messages.slice(0, 30):
		if str(m.from) == c[0] or str(m.from) == "من → " + c[0]:
			var mine := str(m.from).begins_with("من")
			var p := PanelContainer.new()
			p.add_theme_stylebox_override("panel", UiKit.sb(Color(0.45, 0.14, 0.11, 1) if mine else Color(0.2, 0.15, 0.13, 1), 18, 12))
			var t := UiKit.lbl(str(m.text), 20, UiKit.CREAM, HORIZONTAL_ALIGNMENT_LEFT if mine else HORIZONTAL_ALIGNMENT_RIGHT)
			t.custom_minimum_size = Vector2(320, 0)
			p.add_child(t)
			phone_content.add_child(p)
			m.read = true
	phone_content.add_child(UiKit.lbl("پیام بفرست (شارژ: " + GameState.fa_num(GameState.sim_credit) + " پیامک):", 18, UiKit.CREAM_DIM))
	for q in ["سلام، خوبی؟", "کجایی؟", "یه کمکی می‌کنی؟"]:
		var b := UiKit.btn(q, func(): _send_chat(i, q), 20, "chip")
		b.custom_minimum_size = Vector2(0, 52)
		phone_content.add_child(b)

func _send_chat(i: int, q: String) -> void:
	var c: Array = CONTACTS[i]
	if GameState.sim_credit <= 0:
		show_toast("شارژ سیم‌کارت تمام شده؛ از «موبایل پارسیان» شارژ بخر.")
		return
	GameState.sim_credit -= 1
	var mine := {"from": "من → " + c[0], "text": q, "day": GameState.day, "time": GameState.clock_text(), "read": true}
	GameState.messages.push_front(mine)
	_app_chat(i)
	await get_tree().create_timer(1.2).timeout
	var replies: Array = c[1]
	GameState.send_message(c[0], replies[randi() % replies.size()])
	if phone_panel.visible and phone_title.text == c[0]:
		_app_chat(i)


# ---------------------------------------------------------------- experimental online sheet
var _online_status: Label
var _online_addr: LineEdit

func on_online_status(t: String) -> void:
	if _online_status and is_instance_valid(_online_status):
		_online_status.text = "وضعیت: " + t
	show_toast(t)

func open_online() -> void:
	var body := _open_sheet("آنلاین", "phone")
	body.add_child(UiKit.lbl("جای بازیکن‌ها، حرکت، لباس و چت همگام می‌شود؛ پول و وسایل روی گوشی خودت می‌ماند.", 17, UiKit.CREAM_DIM))
	_online_status = UiKit.lbl("وضعیت: " + Network.last_status, 21, UiKit.GOLD, HORIZONTAL_ALIGNMENT_RIGHT, true)
	body.add_child(_online_status)
	if Network.is_active():
		# v0.9 players in town: route to a friend
		body.add_child(UiKit.lbl("بازیکن‌های شهر (" + GameState.fa_num(max(1, Network.online_count())) + ")", 21, UiKit.CREAM, HORIZONTAL_ALIGNMENT_RIGHT, true))
		for id in main.remote:
			var h: Node3D = main.remote[id]
			var row := HBoxContainer.new()
			row.layout_direction = Control.LAYOUT_DIRECTION_RTL
			row.add_child(UiKit.lbl("👤 " + str(h.get_meta("pname", "بازیکن")) + " — " + GameState.fa_num(int(h.global_position.distance_to(main.player.global_position))) + " متر", 19))
			var rb := UiKit.btn("مسیریابی", func():
				main.set_target(h.global_position, Color(0.4, 0.8, 1.0))
				close_menu()
				show_toast("مسیر دوستت روی نقشه آبی شد"), 17, "outline")
			rb.custom_minimum_size = Vector2(130, 44)
			row.add_child(rb)
			body.add_child(row)
		# v0.9 chat
		body.add_child(UiKit.lbl("چت", 21, UiKit.CREAM, HORIZONTAL_ALIGNMENT_RIGHT, true))
		var log_start: int = max(0, Network.chat_log.size() - 8)
		for i in range(log_start, Network.chat_log.size()):
			var c: Array = Network.chat_log[i]
			body.add_child(UiKit.lbl(str(c[0]) + ": " + str(c[1]), 17, UiKit.CREAM_DIM))
		var ce := LineEdit.new()
		ce.placeholder_text = "پیام به همه…"
		ce.custom_minimum_size = Vector2(0, 54)
		ce.add_theme_font_size_override("font_size", 19)
		ce.max_length = 200
		body.add_child(ce)
		var sb := UiKit.btn("بفرست", func():
			if ce.text.strip_edges() != "":
				Network.send_chat(ce.text)
				ce.text = ""
				await get_tree().create_timer(0.25).timeout
				open_online(), 20, "gold")
		sb.custom_minimum_size = Vector2(0, 52)
		body.add_child(sb)
		var lb := UiKit.btn("قطع اتصال (برگشت به تک‌نفره)", func(): Network.disconnect_from_server(); open_online(), 20, "outline")
		lb.custom_minimum_size = Vector2(0, 54)
		body.add_child(lb)
		return
	var hb := UiKit.btn("میزبان شو (همین وای‌فای)", func():
		Network.host_game(GameState.player_name, GameState.appearance)
		open_online(), 22, "red")
	hb.custom_minimum_size = Vector2(0, 60)
	body.add_child(hb)
	# v0.9 LAN discovery: games heard on this Wi-Fi
	body.add_child(UiKit.lbl("بازی‌های همین وای‌فای:", 19, UiKit.CREAM_DIM))
	var now := Time.get_ticks_msec()
	var any := false
	for url in Network.found:
		var f: Dictionary = Network.found[url]
		if now - int(f.t) > 6000:
			continue
		any = true
		var u: String = url
		var gb := UiKit.btn("بازی " + str(f.name) + " (" + GameState.fa_num(int(f.n)) + " نفر) — وصل شو", func():
			_save_last_server(u)
			Network.connect_to(u, GameState.player_name, GameState.appearance), 20, "gold")
		gb.custom_minimum_size = Vector2(0, 56)
		body.add_child(gb)
	if not any:
		body.add_child(UiKit.lbl("هنوز بازی‌ای پیدا نشد. دوستت «میزبان شو» را بزند، بعد «جستجو».", 17, UiKit.CREAM_DIM))
	var fb := UiKit.btn("جستجو در وای‌فای", func():
		Network.start_discovery()
		show_toast("در حال جستجو…")
		await get_tree().create_timer(2.5).timeout
		open_online(), 20, "outline")
	fb.custom_minimum_size = Vector2(0, 54)
	body.add_child(fb)
	body.add_child(UiKit.lbl("یا آدرس سرور را بنویس:", 19, UiKit.CREAM_DIM))
	_online_addr = LineEdit.new()
	_online_addr.text = _load_last_server()
	_online_addr.placeholder_text = "192.168.1.5  یا  ws://192.168.1.5:7860"
	_online_addr.text_direction = Control.TEXT_DIRECTION_LTR
	_online_addr.custom_minimum_size = Vector2(0, 58)
	_online_addr.add_theme_font_size_override("font_size", 20)
	body.add_child(_online_addr)
	var jb := UiKit.btn("وصل شو", func():
		_save_last_server(_online_addr.text)
		Network.connect_to(_online_addr.text, GameState.player_name, GameState.appearance), 22, "gold")
	jb.custom_minimum_size = Vector2(0, 60)
	body.add_child(jb)

const LAST_SERVER_FILE := "user://last_server.txt"

func _save_last_server(u: String) -> void:
	var f := FileAccess.open(LAST_SERVER_FILE, FileAccess.WRITE)
	if f:
		f.store_string(u.strip_edges())

func _load_last_server() -> String:
	return FileAccess.get_file_as_string(LAST_SERVER_FILE).strip_edges() if FileAccess.file_exists(LAST_SERVER_FILE) else ""
