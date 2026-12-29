class_name Loader
extends Control
## Port of the browser v3 loader (loader3.html): red radial background with a diagonal
## pattern, Tehran skyline (Alborz with snow, Milad tower, Azadi tower, blinking windows),
## floating logo, progress bar with a spark and Persian percent, rotating tips, then the
## "city reveal": the red layers fade away and the live 3D flyover shows behind the logo.

signal finished

const TIPS := [
	"نکته: بازی را از صفر شروع می‌کنی؛ اول گواهینامه بگیر تا کار اسنپ باز شود.",
	"نکته: کنار هر وسیله که بایستی، دکمه‌اش پایین صفحه ظاهر می‌شود؛ یخچال، توستر، کتری…",
	"نکته: خریدهای سوپرمارکت توی کیف می‌رود؛ بعداً «در دست بگیر» و «خوردن».",
	"نکته: دکه‌ها و فروشندهٔ کوچه فقط پول نقد می‌گیرند؛ از عابربانک برداشت کن.",
	"نکته: فروشندهٔ سلاح توی کوچهٔ بن‌بست قایم شده. شلیک کنار مردم = ستارهٔ پلیس!",
	"نکته: در مسافرخانه آشپزخانه، تلویزیون و کنسول بازی هست.",
	"نکته: با اپ دوربین گوشی عکس بگیر؛ عکس‌ها در گالری می‌مانند.",
	"نکته: ماشین‌ها در دارند؛ برای سوار شدن نزدیک در راننده برو.",
	"نکته: پشت چراغ قرمز ماشین‌ها می‌ایستند؛ از خط عابر رد شو.",
	"نکته: اگر جایی برای خواب نداشته باشی، صبح در ایستگاه اتوبوس بیدار می‌شوی.",
]
const RED := Color("#DC4A3E")
const CREAM := Color("#FDE9B5")
const SKY_MOUNT := [
	[Vector2(0, 210), Vector2(90, 170), Vector2(170, 186), Vector2(260, 120), Vector2(330, 140), Vector2(420, 70), Vector2(470, 52), Vector2(520, 66), Vector2(610, 128), Vector2(700, 104), Vector2(780, 140), Vector2(880, 92), Vector2(960, 120), Vector2(1060, 84), Vector2(1130, 126), Vector2(1200, 110), Vector2(1200, 320), Vector2(0, 320)],
]
const SKY_SNOW := [
	[Vector2(402, 84), Vector2(420, 70), Vector2(470, 52), Vector2(520, 66), Vector2(536, 80), Vector2(505, 74), Vector2(470, 64), Vector2(438, 78)],
	[Vector2(862, 104), Vector2(880, 92), Vector2(900, 98), Vector2(890, 104)],
	[Vector2(1044, 96), Vector2(1060, 84), Vector2(1080, 92), Vector2(1066, 98)],
]
const SKY_CITY := [
	[Vector2(700, 320), Vector2(700, 240), Vector2(712, 240), Vector2(716, 70), Vector2(719, 22), Vector2(722, 70), Vector2(726, 240), Vector2(738, 240), Vector2(738, 320)],
	[Vector2(210, 320), Vector2(210, 238), Vector2(215.7, 235), Vector2(220.7, 226.7), Vector2(225.2, 214), Vector2(229.3, 198), Vector2(232.8, 179.7), Vector2(236, 160), Vector2(256, 150), Vector2(276, 160), Vector2(279.2, 179.7), Vector2(282.7, 198), Vector2(286.8, 214), Vector2(291.3, 226.7), Vector2(296.3, 235), Vector2(302, 238), Vector2(302, 320)],
	[Vector2(240, 320), Vector2(240.9, 296.3), Vector2(243.3, 275.3), Vector2(246.5, 257), Vector2(250.1, 241.3), Vector2(253.4, 228.3), Vector2(256, 218), Vector2(258.6, 228.3), Vector2(261.9, 241.3), Vector2(265.5, 257), Vector2(268.7, 275.3), Vector2(271.1, 296.3), Vector2(272, 320)],
	[Vector2(30, 320), Vector2(30, 230), Vector2(80, 230), Vector2(80, 320)],
	[Vector2(90, 320), Vector2(90, 210), Vector2(130, 210), Vector2(130, 320)],
	[Vector2(140, 320), Vector2(140, 246), Vector2(190, 246), Vector2(190, 320)],
	[Vector2(320, 320), Vector2(320, 226), Vector2(370, 226), Vector2(370, 320)],
	[Vector2(380, 320), Vector2(380, 200), Vector2(420, 200), Vector2(420, 320)],
	[Vector2(430, 320), Vector2(430, 236), Vector2(480, 236), Vector2(480, 320)],
	[Vector2(490, 320), Vector2(490, 214), Vector2(540, 214), Vector2(540, 320)],
	[Vector2(550, 320), Vector2(550, 240), Vector2(600, 240), Vector2(600, 320)],
	[Vector2(610, 320), Vector2(610, 206), Vector2(650, 206), Vector2(650, 320)],
	[Vector2(760, 320), Vector2(760, 220), Vector2(810, 220), Vector2(810, 320)],
	[Vector2(820, 320), Vector2(820, 196), Vector2(860, 196), Vector2(860, 320)],
	[Vector2(870, 320), Vector2(870, 236), Vector2(920, 236), Vector2(920, 320)],
	[Vector2(930, 320), Vector2(930, 208), Vector2(980, 208), Vector2(980, 320)],
	[Vector2(990, 320), Vector2(990, 230), Vector2(1040, 230), Vector2(1040, 320)],
	[Vector2(1050, 320), Vector2(1050, 202), Vector2(1100, 202), Vector2(1100, 320)],
	[Vector2(1110, 320), Vector2(1110, 238), Vector2(1160, 238), Vector2(1160, 320)],
	[Vector2(440, 236), Vector2(442.2, 223.1), Vector2(447.8, 215.3), Vector2(455, 212.8), Vector2(462.2, 215.3), Vector2(467.8, 223.1), Vector2(470, 236)],
	[Vector2(452, 206), Vector2(455, 180), Vector2(458, 206)],
]
const SKY_WIN := [Vector2(98, 222), Vector2(112, 240), Vector2(390, 214), Vector2(404, 232), Vector2(500, 228), Vector2(620, 220), Vector2(636, 242), Vector2(830, 210), Vector2(842, 232), Vector2(940, 222), Vector2(1060, 216), Vector2(1080, 240)]

var progress := 0.0
var target := 6.0
var status_text := "در حال بیدار کردن شهر…"
var _t := 0.0
var _tip_i := 0
var _tip_t := 0.0
var _reveal := 0.0        # 0 = red loader, 1 = city visible
var _revealing := false
var _bg: TextureRect
var _sky: Control
var _center: Control
var _logo: TextureRect
var _bar_fill: ColorRect
var _bar_bg: Panel
var _spark: Control
var _pct: Label
var _status: Label
var _tip: Label
var _foot: Label
var _overlay: TextureRect

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_tip_i = randi() % TIPS.size()
	# city-reveal gradient (behind the red layers, visible once they fade)
	_overlay = TextureRect.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.texture = _grad_tex([Color(0.49, 0.13, 0.1, 0.45), Color(0.08, 0.03, 0.02, 0.05), Color(0.08, 0.03, 0.02, 0.6)], [0.0, 0.4, 1.0], false)
	_overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_overlay.stretch_mode = TextureRect.STRETCH_SCALE
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_overlay)
	_bg = TextureRect.new()
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.texture = _grad_tex([Color("#e8574a"), RED, Color("#a8322a"), Color("#6d1c16")], [0.0, 0.35, 0.7, 1.0], true)
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_SCALE
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg)
	_sky = Control.new()
	_sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sky.draw.connect(_draw_sky)
	add_child(_sky)
	_center = Control.new()
	_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_center)
	_logo = TextureRect.new()
	_logo.texture = UiKit.logo_tex()
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_logo.pivot_offset = Vector2(220, 120)
	_center.add_child(_logo)
	var sub := _label("یک شهر · هزار زندگی", 24, true)
	sub.name = "Sub"
	_center.add_child(sub)
	_bar_bg = Panel.new()
	_bar_bg.add_theme_stylebox_override("panel", UiKit.sb(Color(0.24, 0.04, 0.02, 0.35), 6, 0))
	_center.add_child(_bar_bg)
	_bar_fill = ColorRect.new()
	_bar_fill.color = Color("#f6d08a")
	_bar_bg.add_child(_bar_fill)
	_spark = Control.new()
	_spark.size = Vector2(26, 26)
	_spark.draw.connect(func():
		_spark.draw_circle(Vector2(13, 13), 13, Color(CREAM, 0.25))
		_spark.draw_circle(Vector2(13, 13), 9, CREAM))
	_center.add_child(_spark)
	_status = _label(status_text, 20, true)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_center.add_child(_status)
	_pct = _label("۰٪", 20, true)
	_pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_center.add_child(_pct)
	_tip = _label(TIPS[_tip_i], 19, false)
	_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_center.add_child(_tip)
	_foot = _label("نسخهٔ " + str(ProjectSettings.get_setting("application/config/version", "")) + " · " + Graphics.PRESET_NAMES[clampi(Graphics.preset, 0, 3)] + " · " + ("Vulkan" if Graphics.forward_plus() else "GLES3"), 15, false)
	_foot.modulate.a = 0.6
	add_child(_foot)
	resized.connect(_layout)
	_layout()

func _label(t: String, sz: int, bold: bool) -> Label:
	var l := UiKit.lbl(t, sz, CREAM, HORIZONTAL_ALIGNMENT_CENTER, bold)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _grad_tex(cols: Array, offs: Array, radial: bool) -> GradientTexture2D:
	var g := Gradient.new()
	g.colors = PackedColorArray(cols)
	g.offsets = PackedFloat32Array(offs)
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 256
	t.height = 256
	if radial:
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.3)
		t.fill_to = Vector2(1.15, 1.1)
	else:
		t.fill_from = Vector2(0, 0)
		t.fill_to = Vector2(0, 1)
	return t

func _layout() -> void:
	var vs := get_viewport_rect().size
	position = Vector2.ZERO
	size = vs
	for c in [_bg, _overlay, _sky]:
		c.position = Vector2.ZERO
		c.size = vs
	var w: float = min(560.0, vs.x * 0.86)
	_center.size = Vector2(w, 420)
	_center.position = Vector2(vs.x / 2 - w / 2, vs.y * 0.5 - 250 + _reveal * vs.y * 0.08)
	var lw: float = min(420.0, vs.x * 0.7)
	_logo.size = Vector2(lw, min(220.0, vs.y * 0.3))
	_logo.pivot_offset = _logo.size / 2
	_logo.position = Vector2(w / 2 - lw / 2, 0)
	var sub: Label = _center.get_node("Sub")
	sub.position = Vector2(0, _logo.size.y + 2)
	sub.size = Vector2(w, 36)
	var by := _logo.size.y + 58
	_bar_bg.position = Vector2(0, by)
	_bar_bg.size = Vector2(w, 12)
	_status.position = Vector2(w * 0.3, by + 22)
	_status.size = Vector2(w * 0.7, 30)
	_pct.position = Vector2(0, by + 22)
	_pct.size = Vector2(w * 0.3, 30)
	_tip.position = Vector2(0, by + 66)
	_tip.size = Vector2(w, 70)
	_foot.position = Vector2(0, vs.y - 34)
	_foot.size = Vector2(vs.x, 24)

var _stall_t := 0.0
var _real := 0.0
var _dbg: Label
var _dbg_lines: Array = []
var _ft := 0.0
var _safe_btn: Button

func set_progress(p: float, text := "") -> void:
	if p > target or text != status_text:
		_stall_t = 0.0
	_real = max(_real, p)
	target = max(target, p)
	if text != "" and text != status_text:
		print("[loader] %d%% %s" % [int(p), text])
		_dbg_lines.append("%.1fs %d%% %s" % [Time.get_ticks_msec() / 1000.0, int(p), text])
		if _dbg_lines.size() > 6:
			_dbg_lines.pop_front()
	if text != "":
		status_text = text
		_status.text = text

## Fades the red layers away so the 3D flyover behind shows, then hides itself.
func reveal(hold := 1.6) -> void:
	target = 100.0
	progress = max(progress, 99.0)
	_status.text = "شهر آماده است!"
	_revealing = true
	var tw := create_tween()
	tw.tween_property(self, "_reveal", 1.0, 1.6).set_trans(Tween.TRANS_SINE)
	tw.tween_interval(hold)
	tw.tween_property(self, "modulate:a", 0.0, 0.9)
	tw.tween_callback(func(): finished.emit(); queue_free())

func _process(delta: float) -> void:
	_t += delta
	# v0.13.1: small on-screen boot log so a screen recording shows where time goes
	_ft = lerp(_ft, delta * 1000.0, 0.2)
	if _dbg == null:
		_dbg = Label.new()
		_dbg.add_theme_font_size_override("font_size", 13)
		_dbg.modulate = Color(1, 1, 1, 0.55)
		_dbg.position = Vector2(12, 8)
		add_child(_dbg)
	_dbg.text = "frame %d ms\n%s" % [int(_ft), "\n".join(_dbg_lines)]
	# v0.11.3: if loading makes no progress for 20 s, offer safe mode (light graphics) and say where it stopped
	if not _revealing:
		_stall_t += delta
		if _stall_t > 20.0 and _safe_btn == null:
			_safe_btn = Button.new()
			_safe_btn.text = "گیر کرد؟ اجرای حالت امن (گرافیک سبک)"
			_safe_btn.add_theme_font_size_override("font_size", 22)
			_safe_btn.custom_minimum_size = Vector2(420, 64)
			_safe_btn.position = Vector2(get_viewport_rect().size.x / 2.0 - 210, get_viewport_rect().size.y - 120)
			_safe_btn.pressed.connect(func():
				Graphics.enter_safe()
				_status.text = "حالت امن روشن شد. بازی رو ببند و دوباره باز کن."
				await get_tree().create_timer(2.5).timeout
				get_tree().quit())
			add_child(_safe_btn)
			_status.text = "گیر کرده در: " + status_text
	if progress < target:
		progress = min(target, progress + max(0.4, (target - progress) * 0.08) * delta * 25.0)
	elif target < 85.0 and progress < _real + 4.0:
		target += 0.02 * delta * 25.0
	var w := _bar_bg.size.x
	_bar_fill.size = Vector2(w * progress / 100.0, 12)
	_bar_fill.position = Vector2(w - _bar_fill.size.x, 0)     # fills right-to-left (RTL)
	_spark.position = _bar_bg.position + Vector2(w - _bar_fill.size.x - 13, -7)
	_pct.text = GameState.fa_num(int(round(progress))) + "٪"
	# logo: pop-in then float
	var a: float = clamp(_t / 1.4, 0.0, 1.0)
	_logo.modulate.a = a
	_logo.scale = Vector2.ONE * lerp(0.88, 1.0, ease(a, 0.4))
	_logo.position.y = (1.0 - a) * 14.0 - (sin((_t - 1.4) * TAU / 5.0) * 6.0 if _t > 1.4 else 0.0)
	# tips rotate every 3.4 s with a small rise-in
	_tip_t += delta
	if _tip_t > 3.4:
		_tip_t = 0.0
		_tip_i = (_tip_i + 1) % TIPS.size()
		_tip.text = TIPS[_tip_i]
	var ta: float = clamp(_tip_t / 0.5, 0.0, 1.0)
	_tip.modulate.a = 0.85 * ta
	_tip.position.y = _logo.size.y + 124 + (1.0 - ta) * 6.0
	# city reveal
	_bg.modulate.a = 1.0 - _reveal
	_sky.modulate.a = 1.0 - _reveal
	_sky.position.y = _reveal * 40.0
	_overlay.modulate.a = _reveal
	var vs := get_viewport_rect().size
	if size != vs:
		_layout()
	_center.position.y = vs.y * 0.5 - 250 + _reveal * vs.y * 0.08
	_sky.queue_redraw()

func _draw_sky() -> void:
	var vs := _sky.size if _sky.size.x > 10 else get_viewport_rect().size
	# preserveAspectRatio="xMidYMax slice": 1200x320 scaled to cover 46% of the height
	var h := vs.y * 0.46
	var sc: float = max(vs.x / 1200.0, h / 320.0)
	var off := Vector2((vs.x - 1200.0 * sc) / 2.0, vs.y - 320.0 * sc)
	var xf := func(p: Array) -> PackedVector2Array:
		var o := PackedVector2Array()
		for v in p:
			o.append(off + v * sc)
		return o
	# diagonal pattern (repeating 45° lines, very faint)
	var pc := Color(CREAM, 0.09 * (1.0 - _reveal))
	var step := 28.0
	var n := int((vs.x + vs.y) / step) + 2
	for i in n:
		var x0 := i * step - vs.y
		_sky.draw_line(Vector2(x0, vs.y), Vector2(x0 + vs.y, 0), pc, 2.0)
		_sky.draw_line(Vector2(x0, 0), Vector2(x0 + vs.y, vs.y), pc, 2.0)
	for p in SKY_MOUNT:
		_sky.draw_colored_polygon(xf.call(p), Color("#b63a2f"))
	for p in SKY_SNOW:
		_sky.draw_colored_polygon(xf.call(p), Color(Color("#f6d9a8"), 0.8))
	var cc := Color("#7c2019")
	_sky.draw_rect(Rect2(off + Vector2(0, 252) * sc, Vector2(1200, 70) * sc), cc)
	for p in SKY_CITY:
		if p.size() >= 3:
			_sky.draw_colored_polygon(xf.call(p), cc)
	# Milad tower pod + mast
	_draw_ellipse(off + Vector2(719, 96) * sc, Vector2(26, 12) * sc, cc)
	_sky.draw_rect(Rect2(off + Vector2(716, 0) * sc, Vector2(6, 26) * sc), cc)
	# blinking windows
	var wa := 1.0 - 0.55 * (0.5 + 0.5 * sin(_t * TAU / 3.0))
	for wv in SKY_WIN:
		_sky.draw_rect(Rect2(off + wv * sc, Vector2(5, 6) * sc), Color(CREAM, wa))
	_sky.draw_circle(off + Vector2(719, 96) * sc, 3.0 * sc, Color(CREAM, wa))

func _draw_ellipse(c: Vector2, r: Vector2, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		var a := i * TAU / 24.0
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
	_sky.draw_colored_polygon(pts, col)
