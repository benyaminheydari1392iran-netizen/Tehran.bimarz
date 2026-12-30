class_name Joystick
extends Control
## Multi-touch virtual joystick (floating within its area). Output: value (x right, y up/forward).

var value := Vector2.ZERO
var touch_index := -1
var center := Vector2.ZERO
var knob := Vector2.ZERO
var radius := 110.0
var active_area := Rect2()   # in viewport coords

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _area() -> Rect2:
	var vs := get_viewport_rect().size
	return Rect2(0, vs.y * 0.35, vs.x * 0.42, vs.y * 0.65)

func _rest_center() -> Vector2:
	var vs := get_viewport_rect().size
	return Vector2(190, vs.y - 190)

func _input(event: InputEvent) -> void:
	if GameState.ui_blocking:
		if touch_index != -1:
			touch_index = -1
			value = Vector2.ZERO
			queue_redraw()
		return
	if event is InputEventScreenTouch:
		if event.pressed and touch_index == -1 and _area().has_point(event.position):
			touch_index = event.index
			center = event.position
			knob = center
			value = Vector2.ZERO
			queue_redraw()
		elif not event.pressed and event.index == touch_index:
			touch_index = -1
			value = Vector2.ZERO
			queue_redraw()
	elif event is InputEventScreenDrag and event.index == touch_index:
		var d: Vector2 = event.position - center
		if d.length() > radius:
			d = d.normalized() * radius
		knob = center + d
		value = Vector2(d.x, -d.y) / radius
		queue_redraw()

func owns(index: int) -> bool:
	return index == touch_index

func _draw() -> void:
	var c := center if touch_index != -1 else _rest_center()
	var k := knob if touch_index != -1 else c
	# resting stick is a faint hint; it lights up only while a thumb is on it
	var on := touch_index != -1
	draw_circle(c, radius, Color(0, 0, 0, 0.22 if on else 0.1))
	draw_arc(c, radius, 0, TAU, 48, Color(1, 1, 1, 0.5 if on else 0.22), 3.0, true)
	draw_circle(k, 44, Color(1, 1, 1, 0.6 if on else 0.28))
