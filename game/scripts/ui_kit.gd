class_name UiKit
extends RefCounted
## Visual language ported from the browser version (v3): logo red + cream, dark warm-brown
## glass panels, rounded pills, Vazirmatn, Persian RTL.

const RED := Color("#DC4A3E")
const RED_D := Color("#B8352B")
const CREAM := Color("#FDE9B5")
const CREAM_DIM := Color(0.99, 0.91, 0.71, 0.66)
const GOLD := Color("#E9A93A")
const GOLD_D := Color("#D98B2B")
const DARK := Color(0.165, 0.122, 0.106, 0.94)     # #2a1f1b
const DARK2 := Color(0.22, 0.17, 0.15, 0.96)
const DARK3 := Color(0.29, 0.23, 0.2, 0.96)
const LINE := Color(0.99, 0.91, 0.71, 0.14)
const GREEN := Color("#3FA66B")
const BLUE := Color("#3B8FD9")
const YELLOW := Color("#F2C230")
const ORANGE := Color("#E58A2E")

static var logo: Texture2D

static func logo_tex() -> Texture2D:
	if logo == null:
		logo = load("res://assets/ui/logo_cream.png")
	return logo

static func sb(c: Color, r := 18, pad := 14, border := Color(0, 0, 0, 0), bw := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(r)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad * 0.6
	s.content_margin_bottom = pad * 0.6
	if bw > 0:
		s.border_color = border
		s.set_border_width_all(bw)
	s.anti_aliasing = true
	return s

static func grad_sb(c1: Color, c2: Color, r := 18, pad := 14) -> StyleBoxTexture:
	var g := Gradient.new()
	g.set_color(0, c1)
	g.set_color(1, c2)
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(1, 1)
	gt.width = 64
	gt.height = 64
	var s := StyleBoxTexture.new()
	s.texture = gt
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad * 0.6
	s.content_margin_bottom = pad * 0.6
	s.texture_margin_left = r
	s.texture_margin_right = r
	s.texture_margin_top = r
	s.texture_margin_bottom = r
	return s

static func make_theme() -> Theme:
	Mat.fonts()
	var t := Theme.new()
	t.default_font = Mat.font_regular
	t.default_font_size = 24
	t.set_stylebox("normal", "Button", sb(DARK2, 18, 16, LINE, 1))
	t.set_stylebox("hover", "Button", sb(DARK3, 18, 16, LINE, 1))
	t.set_stylebox("pressed", "Button", sb(RED, 18, 16))
	t.set_stylebox("disabled", "Button", sb(Color(0.2, 0.17, 0.16, 0.6), 18, 16))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", CREAM)
	t.set_color("font_hover_color", "Button", CREAM)
	t.set_color("font_pressed_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color(0.99, 0.91, 0.71, 0.35))
	t.set_stylebox("panel", "PanelContainer", sb(DARK, 26, 20, LINE, 1))
	t.set_stylebox("normal", "LineEdit", sb(Color(0.12, 0.09, 0.08, 0.85), 18, 16, Color(0.99, 0.91, 0.71, 0.25), 2))
	t.set_stylebox("focus", "LineEdit", sb(Color(0.12, 0.09, 0.08, 0.9), 18, 16, GOLD, 2))
	t.set_color("font_color", "LineEdit", CREAM)
	t.set_color("font_placeholder_color", "LineEdit", Color(0.99, 0.91, 0.71, 0.35))
	t.set_color("caret_color", "LineEdit", GOLD)
	t.set_stylebox("background", "ProgressBar", sb(Color(0, 0, 0, 0.45), 8, 0))
	t.set_stylebox("fill", "ProgressBar", sb(CREAM, 8, 0))
	t.set_color("font_color", "Label", CREAM)
	t.set_color("font_color", "CheckBox", CREAM)
	t.set_stylebox("grabber", "VScrollBar", sb(Color(0.99, 0.91, 0.71, 0.3), 6, 0))
	t.set_stylebox("scroll", "VScrollBar", sb(Color(0, 0, 0, 0.15), 6, 0))
	t.set_stylebox("grabber_highlight", "VScrollBar", sb(Color(0.99, 0.91, 0.71, 0.5), 6, 0))
	return t

static func lbl(text: String, size := 24, color := CREAM, align := HORIZONTAL_ALIGNMENT_RIGHT, bold := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if bold:
		l.add_theme_font_override("font", Mat.font_bold)
	l.horizontal_alignment = align
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.text_direction = Control.TEXT_DIRECTION_RTL
	return l

static func btn(text: String, cb: Callable, size := 24, kind := "dark") -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_font_override("font", Mat.font_bold)
	b.text_direction = Control.TEXT_DIRECTION_RTL
	b.pressed.connect(cb)
	style_btn(b, kind)
	return b

static func style_btn(b: Button, kind: String) -> void:
	match kind:
		"red":
			b.add_theme_stylebox_override("normal", grad_sb(RED, RED_D, 22, 18))
			b.add_theme_stylebox_override("hover", grad_sb(RED.lightened(0.08), RED_D, 22, 18))
			b.add_theme_stylebox_override("pressed", sb(RED_D, 22, 18))
			b.add_theme_color_override("font_color", CREAM)
		"gold":
			b.add_theme_stylebox_override("normal", grad_sb(Color("#F0B54A"), GOLD_D, 24, 18))
			b.add_theme_stylebox_override("hover", grad_sb(Color("#F5C060"), GOLD_D, 24, 18))
			b.add_theme_stylebox_override("pressed", sb(GOLD_D, 24, 18))
			b.add_theme_color_override("font_color", Color("#2a1f1b"))
			b.add_theme_color_override("font_hover_color", Color("#2a1f1b"))
			b.add_theme_color_override("font_pressed_color", Color("#2a1f1b"))
		"outline":
			b.add_theme_stylebox_override("normal", sb(Color(0, 0, 0, 0.12), 22, 18, Color(0.99, 0.91, 0.71, 0.3), 2))
			b.add_theme_stylebox_override("hover", sb(Color(1, 1, 1, 0.06), 22, 18, Color(0.99, 0.91, 0.71, 0.5), 2))
		"chip":
			b.add_theme_stylebox_override("normal", sb(DARK2, 30, 16, LINE, 1))
			b.add_theme_stylebox_override("hover", sb(DARK3, 30, 16, LINE, 1))
			b.add_theme_stylebox_override("pressed", sb(RED, 30, 16))
		"chip_on":
			b.add_theme_stylebox_override("normal", sb(RED, 30, 16, Color(1, 0.6, 0.5, 0.6), 2))
			b.add_theme_stylebox_override("hover", sb(RED.lightened(0.06), 30, 16))
			b.add_theme_stylebox_override("pressed", sb(RED_D, 30, 16))
			b.add_theme_color_override("font_color", CREAM)

static func hrow(sep := 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h

static func vcol(sep := 10) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v
