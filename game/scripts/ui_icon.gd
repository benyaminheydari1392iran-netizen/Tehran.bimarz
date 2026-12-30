class_name UiIcon
extends Control
## Vector icons drawn in code (no emoji font on Android). Also the need rings of the HUD.

var icon := "heart"
var color := UiKit.CREAM
var ring_value := -1.0      # 0..100 shows a progress ring when >= 0
var ring_color := UiKit.RED
var badge := 0
var bg := Color(0, 0, 0, 0)
var bg_radius := 18.0

func _init(icon_name := "heart", c := UiKit.CREAM) -> void:
	icon = icon_name
	color = c
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func set_ring(v: float) -> void:
	if abs(v - ring_value) > 0.4:
		ring_value = v
		queue_redraw()

func set_badge(n: int) -> void:
	if n != badge:
		badge = n
		queue_redraw()

func _draw() -> void:
	var s := size
	var c := s / 2.0
	var r: float = min(s.x, s.y) / 2.0
	if bg.a > 0:
		var sbx := UiKit.sb(bg, int(bg_radius), 0, UiKit.LINE, 1)
		draw_style_box(sbx, Rect2(Vector2.ZERO, s))
	if ring_value >= 0.0:
		draw_circle(c, r - 1, Color(0.12, 0.09, 0.08, 0.88))
		draw_arc(c, r - 4, 0, TAU, 48, Color(1, 1, 1, 0.12), 5.0, true)
		var frac: float = clamp(ring_value / 100.0, 0.0, 1.0)
		if frac > 0.005:
			var col := ring_color if frac > 0.25 else UiKit.RED.lerp(Color.WHITE, 0.15 + 0.15 * sin(Time.get_ticks_msec() * 0.008))
			draw_arc(c, r - 4, -PI / 2, -PI / 2 + TAU * frac, 48, col, 5.0, true)
		_draw_icon(c, r * 0.5, ring_color)
	else:
		_draw_icon(c, r * 0.5, color)
	if badge > 0:
		var bc := Vector2(s.x - 8, 8)
		draw_circle(bc, 11, UiKit.RED)
		draw_arc(bc, 11, 0, TAU, 20, UiKit.CREAM, 2.0, true)
		var f := Mat.font_bold
		var t := GameState.fa_num(badge)
		var tw := f.get_string_size(t, HORIZONTAL_ALIGNMENT_CENTER, -1, 15).x
		draw_string(f, bc + Vector2(-tw / 2, 6), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UiKit.CREAM)

func _draw_icon(c: Vector2, k: float, col: Color) -> void:
	match icon:
		"heart":
			draw_circle(c + Vector2(-k * 0.45, -k * 0.2), k * 0.5, col)
			draw_circle(c + Vector2(k * 0.45, -k * 0.2), k * 0.5, col)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-k * 0.93, 0), c + Vector2(k * 0.93, 0), c + Vector2(0, k * 0.95)]), col)
		"bolt":
			draw_colored_polygon(PackedVector2Array([c + Vector2(k * 0.15, -k), c + Vector2(-k * 0.6, k * 0.15), c + Vector2(-k * 0.05, k * 0.15),
				c + Vector2(-k * 0.2, k), c + Vector2(k * 0.6, -k * 0.2), c + Vector2(k * 0.05, -k * 0.2)]), col)
		"drop":
			draw_circle(c + Vector2(0, k * 0.3), k * 0.62, col)
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -k), c + Vector2(-k * 0.58, k * 0.1), c + Vector2(k * 0.58, k * 0.1)]), col)
		"bread":
			var rr := Rect2(c + Vector2(-k * 0.85, -k * 0.45), Vector2(k * 1.7, k * 1.1))
			draw_style_box(UiKit.sb(col, int(k * 0.5), 0), rr)
			for i in 3:
				var x := -k * 0.45 + i * k * 0.45
				draw_line(c + Vector2(x - k * 0.12, -k * 0.25), c + Vector2(x + k * 0.12, k * 0.35), Color(0.3, 0.18, 0.08, 0.8), 2.0, true)
		"menu":
			for i in 3:
				var y := -k * 0.6 + i * k * 0.6
				draw_line(c + Vector2(-k * 0.8, y), c + Vector2(k * 0.8, y), col, 3.5, true)
		"map":
			var pts := PackedVector2Array([c + Vector2(-k, -k * 0.7), c + Vector2(-k * 0.33, -k * 0.95), c + Vector2(k * 0.33, -k * 0.7),
				c + Vector2(k, -k * 0.95), c + Vector2(k, k * 0.7), c + Vector2(k * 0.33, k * 0.95), c + Vector2(-k * 0.33, k * 0.7), c + Vector2(-k, k * 0.95)])
			draw_colored_polygon(pts, Color(col.r, col.g, col.b, 0.25))
			pts.append(pts[0])
			draw_polyline(pts, col, 2.5, true)
			draw_line(c + Vector2(-k * 0.33, -k * 0.95), c + Vector2(-k * 0.33, k * 0.7), col, 2.0, true)
			draw_line(c + Vector2(k * 0.33, -k * 0.7), c + Vector2(k * 0.33, k * 0.95), col, 2.0, true)
		"phone":
			draw_style_box(UiKit.sb(Color(0, 0, 0, 0), int(k * 0.3), 0, col, 3), Rect2(c + Vector2(-k * 0.55, -k), Vector2(k * 1.1, k * 2.0)))
			draw_circle(c + Vector2(0, k * 0.7), k * 0.12, col)
		"bag":
			draw_style_box(UiKit.sb(col, int(k * 0.3), 0), Rect2(c + Vector2(-k * 0.8, -k * 0.35), Vector2(k * 1.6, k * 1.35)))
			draw_arc(c + Vector2(0, -k * 0.35), k * 0.42, PI, TAU, 16, col, 3.0, true)
			draw_rect(Rect2(c + Vector2(-k * 0.5, k * 0.05), Vector2(k, k * 0.18)), Color(0.2, 0.1, 0.08, 0.6))
		"person":
			draw_circle(c + Vector2(0, -k * 0.55), k * 0.38, col)
			draw_style_box(UiKit.sb(col, int(k * 0.45), 0), Rect2(c + Vector2(-k * 0.6, -k * 0.1), Vector2(k * 1.2, k * 1.1)))
		"sun":
			draw_circle(c, k * 0.5, UiKit.YELLOW)
			for i in 8:
				var a := i * TAU / 8
				draw_line(c + Vector2(cos(a), sin(a)) * k * 0.7, c + Vector2(cos(a), sin(a)) * k * 0.95, UiKit.YELLOW, 2.5, true)
		"moon":
			draw_circle(c, k * 0.7, UiKit.CREAM)
			draw_circle(c + Vector2(k * 0.32, -k * 0.2), k * 0.6, Color(0.16, 0.12, 0.1))
		"star":
			var p := PackedVector2Array()
			for i in 10:
				var a := -PI / 2 + i * TAU / 10
				var rr := k if i % 2 == 0 else k * 0.45
				p.append(c + Vector2(cos(a), sin(a)) * rr)
			draw_colored_polygon(p, UiKit.GOLD)
		"close":
			draw_line(c + Vector2(-k * 0.6, -k * 0.6), c + Vector2(k * 0.6, k * 0.6), col, 3.0, true)
			draw_line(c + Vector2(k * 0.6, -k * 0.6), c + Vector2(-k * 0.6, k * 0.6), col, 3.0, true)
		"job":
			draw_style_box(UiKit.sb(col, int(k * 0.25), 0), Rect2(c + Vector2(-k * 0.9, -k * 0.4), Vector2(k * 1.8, k * 1.3)))
			draw_style_box(UiKit.sb(Color(0, 0, 0, 0), 4, 0, col, 3), Rect2(c + Vector2(-k * 0.4, -k * 0.85), Vector2(k * 0.8, k * 0.5)))
		"car":
			draw_style_box(UiKit.sb(col, int(k * 0.3), 0), Rect2(c + Vector2(-k, -k * 0.1), Vector2(k * 2, k * 0.75)))
			draw_style_box(UiKit.sb(col, int(k * 0.3), 0), Rect2(c + Vector2(-k * 0.55, -k * 0.6), Vector2(k * 1.1, k * 0.6)))
			draw_circle(c + Vector2(-k * 0.55, k * 0.68), k * 0.25, Color(0.1, 0.08, 0.07))
			draw_circle(c + Vector2(k * 0.55, k * 0.68), k * 0.25, Color(0.1, 0.08, 0.07))
		"dice":
			draw_style_box(UiKit.sb(col, int(k * 0.35), 0), Rect2(c - Vector2(k, k) * 0.8, Vector2(k, k) * 1.6))
			for d in [Vector2(-0.4, -0.4), Vector2(0.4, 0.4), Vector2(0, 0), Vector2(0.4, -0.4), Vector2(-0.4, 0.4)]:
				draw_circle(c + d * k, k * 0.13, Color(0.2, 0.1, 0.08))
		"rot_l", "rot_r":
			var sgn := 1.0 if icon == "rot_r" else -1.0
			draw_arc(c, k * 0.7, -PI * 0.9, PI * 0.5, 20, col, 3.0, true)
			var tip := c + Vector2(cos(PI * 0.5), sin(PI * 0.5)) * k * 0.7
			if sgn < 0:
				tip = c + Vector2(cos(-PI * 0.9), sin(-PI * 0.9)) * k * 0.7
			draw_circle(tip, k * 0.18, col)
		"run":
			# sprinting figure
			draw_circle(c + Vector2(k * 0.35, -k * 0.78), k * 0.2, col)
			var body: Array = [c + Vector2(k * 0.2, -k * 0.5), c + Vector2(-k * 0.1, k * 0.15)]
			draw_line(body[0], body[1], col, k * 0.22, true)
			draw_polyline(PackedVector2Array([c + Vector2(-k * 0.1, k * 0.15), c + Vector2(k * 0.35, k * 0.45), c + Vector2(k * 0.2, k * 0.95)]), col, k * 0.18, true)
			draw_polyline(PackedVector2Array([c + Vector2(-k * 0.1, k * 0.15), c + Vector2(-k * 0.45, k * 0.55), c + Vector2(-k * 0.85, k * 0.5)]), col, k * 0.18, true)
			draw_polyline(PackedVector2Array([c + Vector2(k * 0.15, -k * 0.4), c + Vector2(k * 0.55, -k * 0.1), c + Vector2(k * 0.85, -k * 0.35)]), col, k * 0.15, true)
			draw_polyline(PackedVector2Array([c + Vector2(k * 0.12, -k * 0.38), c + Vector2(-k * 0.3, -k * 0.2), c + Vector2(-k * 0.55, -k * 0.5)]), col, k * 0.15, true)
			for i in 3:
				var yy := -k * 0.3 + i * k * 0.3
				draw_line(c + Vector2(-k * 1.0, yy), c + Vector2(-k * 0.7, yy), Color(col.r, col.g, col.b, 0.5), 2.0, true)
		"jump":
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -k * 0.95), c + Vector2(-k * 0.7, -k * 0.15), c + Vector2(-k * 0.25, -k * 0.15),
				c + Vector2(-k * 0.25, k * 0.45), c + Vector2(k * 0.25, k * 0.45), c + Vector2(k * 0.25, -k * 0.15), c + Vector2(k * 0.7, -k * 0.15)]), col)
			draw_line(c + Vector2(-k * 0.8, k * 0.85), c + Vector2(k * 0.8, k * 0.85), col, 3.0, true)
		"hand":
			# open palm
			draw_style_box(UiKit.sb(col, int(k * 0.35), 0), Rect2(c + Vector2(-k * 0.55, -k * 0.1), Vector2(k * 1.05, k * 1.0)))
			for i in 4:
				var fx := -k * 0.45 + i * k * 0.29
				var fh: float = [0.75, 0.95, 0.9, 0.7][i]
				draw_style_box(UiKit.sb(col, int(k * 0.12), 0), Rect2(c + Vector2(fx, -k * fh), Vector2(k * 0.22, k * fh + 0.1 * k)))
			draw_polyline(PackedVector2Array([c + Vector2(k * 0.45, k * 0.25), c + Vector2(k * 0.85, -k * 0.15), c + Vector2(k * 0.95, -k * 0.05)]), col, k * 0.22, true)
		"camera":
			draw_style_box(UiKit.sb(col, int(k * 0.25), 0), Rect2(c + Vector2(-k * 0.9, -k * 0.45), Vector2(k * 1.8, k * 1.2)))
			draw_rect(Rect2(c + Vector2(-k * 0.35, -k * 0.7), Vector2(k * 0.7, k * 0.3)), col)
			draw_circle(c + Vector2(0, k * 0.15), k * 0.42, Color(0.12, 0.09, 0.08))
			draw_circle(c + Vector2(0, k * 0.15), k * 0.25, col)
		"brake":
			draw_arc(c, k * 0.8, 0, TAU, 32, col, k * 0.18, true)
			draw_string(Mat.font_bold, c + Vector2(-k * 0.28, k * 0.38), "P", HORIZONTAL_ALIGNMENT_LEFT, -1, int(k * 1.1), col)
		"fire":
			draw_circle(c, k * 0.3, col)
			for i in 8:
				var a := i * TAU / 8
				draw_line(c + Vector2(cos(a), sin(a)) * k * 0.5, c + Vector2(cos(a), sin(a)) * k * (0.95 if i % 2 == 0 else 0.75), col, 3.0, true)
		"aim":
			draw_arc(c, k * 0.7, 0, TAU, 32, col, 2.5, true)
			draw_circle(c, k * 0.12, col)
			for v in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
				draw_line(c + v * k * 0.4, c + v * k * 1.0, col, 2.5, true)
		"reload":
			draw_arc(c, k * 0.7, -PI * 0.25, PI * 1.35, 24, col, k * 0.18, true)
			var tp := c + Vector2(cos(-PI * 0.25), sin(-PI * 0.25)) * k * 0.7
			draw_colored_polygon(PackedVector2Array([tp + Vector2(-k * 0.35, -k * 0.1), tp + Vector2(k * 0.2, -k * 0.3), tp + Vector2(k * 0.1, k * 0.3)]), col)
		"eat":
			# fork + knife
			draw_line(c + Vector2(-k * 0.35, -k * 0.9), c + Vector2(-k * 0.35, k * 0.95), col, k * 0.16, true)
			for i in 3:
				draw_line(c + Vector2(-k * 0.6 + i * k * 0.25, -k * 0.9), c + Vector2(-k * 0.6 + i * k * 0.25, -k * 0.35), col, k * 0.09, true)
			draw_arc(c + Vector2(-k * 0.35, -k * 0.4), k * 0.25, 0, PI, 10, col, k * 0.09, true)
			draw_colored_polygon(PackedVector2Array([c + Vector2(k * 0.35, -k * 0.9), c + Vector2(k * 0.62, -k * 0.5), c + Vector2(k * 0.55, k * 0.05), c + Vector2(k * 0.35, k * 0.05)]), col)
			draw_line(c + Vector2(k * 0.45, 0), c + Vector2(k * 0.45, k * 0.95), col, k * 0.16, true)
		"exit":
			draw_style_box(UiKit.sb(Color(0, 0, 0, 0), 4, 0, col, 3), Rect2(c + Vector2(-k * 0.9, -k * 0.9), Vector2(k * 1.0, k * 1.8)))
			draw_line(c + Vector2(-k * 0.2, 0), c + Vector2(k * 0.9, 0), col, 3.5, true)
			draw_colored_polygon(PackedVector2Array([c + Vector2(k * 1.0, 0), c + Vector2(k * 0.55, -k * 0.4), c + Vector2(k * 0.55, k * 0.4)]), col)
		"cart":
			draw_polyline(PackedVector2Array([c + Vector2(-k, -k * 0.7), c + Vector2(-k * 0.65, -k * 0.7), c + Vector2(-k * 0.4, k * 0.35), c + Vector2(k * 0.7, k * 0.35), c + Vector2(k * 0.9, -k * 0.4), c + Vector2(-k * 0.55, -k * 0.4)]), col, 3.0, true)
			draw_circle(c + Vector2(-k * 0.3, k * 0.75), k * 0.15, col)
			draw_circle(c + Vector2(k * 0.55, k * 0.75), k * 0.15, col)
		"cash":
			draw_style_box(UiKit.sb(col, int(k * 0.15), 0), Rect2(c + Vector2(-k, -k * 0.55), Vector2(k * 2, k * 1.1)))
			draw_circle(c, k * 0.3, Color(0.12, 0.09, 0.08, 0.85))
		"plus":
			draw_line(c + Vector2(-k * 0.7, 0), c + Vector2(k * 0.7, 0), col, k * 0.3, true)
			draw_line(c + Vector2(0, -k * 0.7), c + Vector2(0, k * 0.7), col, k * 0.3, true)
		"bed":
			draw_rect(Rect2(c + Vector2(-k, -k * 0.1), Vector2(k * 2, k * 0.5)), col)
			draw_rect(Rect2(c + Vector2(-k, -k * 0.6), Vector2(k * 0.2, k * 1.4)), col)
			draw_style_box(UiKit.sb(col, int(k * 0.15), 0), Rect2(c + Vector2(-k * 0.7, -k * 0.45), Vector2(k * 0.5, k * 0.3)))
			draw_rect(Rect2(c + Vector2(k * 0.8, k * 0.1), Vector2(k * 0.2, k * 0.7)), col)
		"shirt":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-k * 0.3, -k * 0.85), c + Vector2(-k * 1.0, -k * 0.45), c + Vector2(-k * 0.75, 0), c + Vector2(-k * 0.5, -k * 0.15),
				c + Vector2(-k * 0.5, k * 0.9), c + Vector2(k * 0.5, k * 0.9), c + Vector2(k * 0.5, -k * 0.15), c + Vector2(k * 0.75, 0), c + Vector2(k * 1.0, -k * 0.45), c + Vector2(k * 0.3, -k * 0.85),
				c + Vector2(0, -k * 0.55)]), col)
		"gear":
			draw_arc(c, k * 0.55, 0, TAU, 24, col, k * 0.3, true)
			for i in 8:
				var a := i * TAU / 8
				draw_line(c + Vector2(cos(a), sin(a)) * k * 0.6, c + Vector2(cos(a), sin(a)) * k * 0.98, col, k * 0.28, true)
		"chat":
			draw_style_box(UiKit.sb(col, int(k * 0.4), 0), Rect2(c + Vector2(-k * 0.95, -k * 0.75), Vector2(k * 1.9, k * 1.3)))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-k * 0.5, k * 0.5), c + Vector2(-k * 0.6, k * 0.95), c + Vector2(-k * 0.1, k * 0.5)]), col)
		_:
			draw_circle(c, k * 0.5, col)
