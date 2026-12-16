class_name MapView
extends Control
## Top-down neighbourhood map (phone app + minimap for the smartphone).

var main
var zoom_follow := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true

func _w2m(p: Vector3, center: Vector2, scale: float) -> Vector2:
	return size / 2.0 + (Vector2(p.x, p.z) - center) * scale

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.18, 0.2, 0.22, 0.9))
	if main == null or main.player == null:
		return
	var pp: Vector3 = main.player.global_position
	var center := Vector2.ZERO
	var scale: float = min(size.x / (City.LIMX * 2.0), size.y / (City.LIMZ * 2.0))
	if zoom_follow:
		center = Vector2(pp.x, pp.z)
		scale = 1.1
	var road := Color(0.45, 0.45, 0.48)
	for xr in City.XROADS:
		var a := _w2m(Vector3(-City.LIMX, 0, xr[0]), center, scale)
		var b := _w2m(Vector3(City.LIMX, 0, xr[0]), center, scale)
		draw_line(a, b, road, max(2.0, xr[1] * scale))
	for zr in City.ZROADS:
		var a := _w2m(Vector3(zr[0], 0, -City.LIMZ), center, scale)
		var b := _w2m(Vector3(zr[0], 0, City.LIMZ), center, scale)
		draw_line(a, b, road, max(2.0, zr[1] * scale))
	for k in main.map_markers:
		var mp: Vector3 = main.map_markers[k]
		draw_circle(_w2m(mp, center, scale), 5.0, Color(0.3, 0.6, 1.0))
	if main.target_pos != null:
		draw_circle(_w2m(main.target_pos, center, scale), 7.0, Color(0.2, 1.0, 0.4))
	var me := _w2m(pp, center, scale)
	var fwd: Vector3 = -main.player.cam_yaw_node.global_transform.basis.z
	var f2 := Vector2(fwd.x, fwd.z).normalized()
	var r := Vector2(-f2.y, f2.x)
	draw_colored_polygon(PackedVector2Array([me + f2 * 10, me - f2 * 6 + r * 6, me - f2 * 6 - r * 6]), Color(1, 0.85, 0.1))
	draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.5), false, 2.0)
