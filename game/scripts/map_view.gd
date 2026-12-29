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

const MARK := {
	"school": ["آموزشگاه", "car", Color("#E9A93A")], "super": ["سوپرمارکت", "cart", Color("#3FA66B")],
	"phone": ["موبایل", "phone", Color("#5B6EE1")], "rest": ["کبابی", "eat", Color("#D9483B")],
	"clothes": ["پوشاک", "shirt", Color("#B4549E")], "hospital": ["بیمارستان", "plus", Color("#E04848")],
	"hostel": ["مسافرخانه", "bed", Color("#2E8FA3")], "bus": ["ایستگاه", "job", Color("#6B7280")],
	"k12": ["مدرسه", "book", Color("#2F855A")], "mosque": ["مسجد", "dome", Color("#1E88A8")],
	"bazaar": ["بازار", "cart", Color("#B7791F")], "gas": ["پمپ بنزین", "fuel", Color("#C8161D")],
	"park": ["پارک لاله", "tree", Color("#4C9A3A")],
	"metro0": ["مترو ترمینال", "metro", Color("#D23A2E")], "metro1": ["مترو بازار", "metro", Color("#D23A2E")],
	"metro2": ["مترو لاله", "metro", Color("#D23A2E")],
}
## v0.8: small walk-in shops as coloured dots, by category (name used by the routing chips too)
const CAT_MARK := {
	"food": ["غذا", Color("#D9483B")], "cafe": ["کافه و بستنی", Color("#2F8F83")], "bakery": ["نانوایی", Color("#A86B32")],
	"grocery": ["سوپری", Color("#3FA66B")], "pharmacy": ["داروخانه", Color("#16A34A")], "bank": ["بانک", Color("#1D4ED8")],
	"barber": ["آرایشگاه", Color("#7C3AED")], "clothes": ["پوشاک", Color("#B4549E")], "tech": ["موبایل", Color("#5B6EE1")],
	"books": ["کتاب", Color("#283E6B")], "flowers": ["گل", Color("#DB2777")], "jewel": ["طلا", Color("#CA8A04")],
	"goods": ["لوازم", Color("#0F766E")], "bazaar": ["حجره", Color("#B7791F")],
}
var labels := true

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.13, 0.12, 0.11, 0.95))
	if main == null or main.player == null:
		return
	var pp: Vector3 = main.player.global_position
	var center := Vector2.ZERO
	var scale: float = min(size.x / (OuterCity.LX * 2.0), size.y / (OuterCity.LZ * 2.0))
	if zoom_follow:
		center = Vector2(pp.x, pp.z)
		scale = 1.1
	var f: Font = Mat.font_bold if Mat.font_bold else get_theme_default_font()
	# city blocks (buildings) and the park
	var all_blocks: Array = main.city._block_ranges() + (main.city.outer.blocks if main.city.outer else [])
	for r: Rect2 in all_blocks:
		var a := _w2m(Vector3(r.position.x, 0, r.position.y), center, scale)
		var b := _w2m(Vector3(r.end.x, 0, r.end.y), center, scale)
		draw_rect(Rect2(a, b - a), Color(0.29, 0.25, 0.22))
		draw_rect(Rect2(a, b - a).grow(-max(1.0, 4.0 * scale)), Color(0.36, 0.31, 0.27))
	var pa := _w2m(Vector3(35, 0, 65), center, scale)
	var pb := _w2m(Vector3(85, 0, 95), center, scale)
	draw_rect(Rect2(pa, pb - pa).grow(-2.0), Color(0.27, 0.45, 0.24))
	var road := Color(0.52, 0.52, 0.55)
	for xr in OuterCity.XR:
		var a := _w2m(Vector3(-OuterCity.LX, 0, xr[0]), center, scale)
		var b := _w2m(Vector3(OuterCity.LX, 0, xr[0]), center, scale)
		draw_line(a, b, road, max(2.0, xr[1] * scale))
	for zr in OuterCity.ZR:
		var a := _w2m(Vector3(zr[0], 0, -OuterCity.LZ), center, scale)
		var b := _w2m(Vector3(zr[0], 0, OuterCity.LZ), center, scale)
		draw_line(a, b, road, max(2.0, zr[1] * scale))
	# street names on the big map
	if labels and not zoom_follow:
		for z in City.STREET_Z:
			var p := _w2m(Vector3(-City.LIMX + 8, 0, z), center, scale)
			draw_string(f, p + Vector2(0, 5), City.STREET_Z[z], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.12, 0.12, 0.12))
	var big := not zoom_follow
	for sh in main.city.small_shops:
		var sq := _w2m((sh.node as Node3D).global_position, center, scale)
		var cm: Array = CAT_MARK.get(str(sh.cat), ["", Color(0.7, 0.7, 0.7)])
		var sr := 4.5 if big else 3.0
		draw_circle(sq, sr + 1.2, Color(0, 0, 0, 0.55))
		draw_circle(sq, sr, cm[1])
	# places: coloured round icons with a name tag
	for k in main.map_markers:
		var mp: Vector3 = main.map_markers[k]
		var q := _w2m(mp, center, scale)
		var d: Array = MARK.get(k, [k, "star", Color(0.3, 0.6, 1.0)])
		var rr := 13.0 if big else 7.0
		draw_circle(q, rr + 2.0, Color(0, 0, 0, 0.5))
		draw_circle(q, rr, d[2])
		if big:
			_glyph(d[1], q, rr * 0.62)
			if labels:
				var tw := f.get_string_size(d[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
				var tr := Rect2(q + Vector2(-tw / 2.0 - 6, rr + 3), Vector2(tw + 12, 20))
				draw_rect(tr, Color(0.08, 0.06, 0.05, 0.8))
				draw_string(f, tr.position + Vector2(6, 15), d[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 0.95, 0.85))
	if main.target_pos != null:
		var tq := _w2m(main.target_pos, center, scale)
		draw_arc(tq, 12.0, 0, TAU, 32, Color(0.2, 1.0, 0.4), 3.0)
		draw_circle(tq, 5.0, Color(0.2, 1.0, 0.4))
	var me := _w2m(pp, center, scale)
	var fwd: Vector3 = -main.player.cam_yaw_node.global_transform.basis.z
	var f2 := Vector2(fwd.x, fwd.z).normalized()
	var r := Vector2(-f2.y, f2.x)
	draw_circle(me, 13.0, Color(1, 0.85, 0.1, 0.25))
	draw_colored_polygon(PackedVector2Array([me + f2 * 11, me - f2 * 7 + r * 7, me - f2 * 7 - r * 7]), Color(1, 0.85, 0.1))
	draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.25), false, 2.0)

## tiny white glyph inside a marker (simple shapes, no textures)
func _glyph(kind: String, c: Vector2, k: float) -> void:
	var w := Color(1, 1, 1)
	match kind:
		"plus":
			draw_rect(Rect2(c - Vector2(k * 0.25, k), Vector2(k * 0.5, k * 2)), w)
			draw_rect(Rect2(c - Vector2(k, k * 0.25), Vector2(k * 2, k * 0.5)), w)
		"bed":
			draw_rect(Rect2(c + Vector2(-k, -k * 0.1), Vector2(k * 2, k * 0.6)), w)
			draw_rect(Rect2(c + Vector2(-k, -k * 0.7), Vector2(k * 0.5, k * 0.6)), w)
		"cart":
			draw_rect(Rect2(c + Vector2(-k * 0.8, -k * 0.6), Vector2(k * 1.6, k * 0.9)), w)
			draw_circle(c + Vector2(-k * 0.5, k * 0.65), k * 0.22, w)
			draw_circle(c + Vector2(k * 0.5, k * 0.65), k * 0.22, w)
		"phone":
			draw_rect(Rect2(c + Vector2(-k * 0.5, -k), Vector2(k, k * 2)), w)
		"car":
			draw_rect(Rect2(c + Vector2(-k, -k * 0.2), Vector2(k * 2, k * 0.6)), w)
			draw_rect(Rect2(c + Vector2(-k * 0.55, -k * 0.65), Vector2(k * 1.1, k * 0.5)), w)
		"shirt":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-k, -k * 0.6), c + Vector2(-k * 0.35, -k * 0.9), c + Vector2(k * 0.35, -k * 0.9),
				c + Vector2(k, -k * 0.6), c + Vector2(k * 0.6, -k * 0.2), c + Vector2(k * 0.5, k), c + Vector2(-k * 0.5, k), c + Vector2(-k * 0.6, -k * 0.2)]), w)
		"eat":
			draw_circle(c, k * 0.8, w)
		"dome":
			draw_circle(c + Vector2(0, k * 0.1), k * 0.7, w)
			draw_rect(Rect2(c + Vector2(-k * 0.8, k * 0.1), Vector2(k * 1.6, k * 0.8)), w)
			draw_rect(Rect2(c + Vector2(k * 0.85, -k * 0.9), Vector2(k * 0.2, k * 1.8)), w)
		"metro":
			draw_rect(Rect2(c + Vector2(-k * 0.8, -k * 0.7), Vector2(k * 0.3, k * 1.4)), w)
			draw_rect(Rect2(c + Vector2(k * 0.5, -k * 0.7), Vector2(k * 0.3, k * 1.4)), w)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-k * 0.5, -k * 0.7), c + Vector2(-k * 0.2, -k * 0.7), c + Vector2(0, -k * 0.1), c + Vector2(k * 0.2, -k * 0.7), c + Vector2(k * 0.5, -k * 0.7), c + Vector2(0, k * 0.35)]), w)
		"fuel":
			draw_rect(Rect2(c + Vector2(-k * 0.6, -k * 0.8), Vector2(k * 0.9, k * 1.7)), w)
			draw_rect(Rect2(c + Vector2(k * 0.4, -k * 0.4), Vector2(k * 0.25, k * 0.9)), w)
		"tree":
			draw_circle(c + Vector2(0, -k * 0.25), k * 0.7, w)
			draw_rect(Rect2(c + Vector2(-k * 0.15, k * 0.3), Vector2(k * 0.3, k * 0.7)), w)
		"book":
			draw_rect(Rect2(c + Vector2(-k * 0.9, -k * 0.6), Vector2(k * 0.85, k * 1.3)), w)
			draw_rect(Rect2(c + Vector2(k * 0.05, -k * 0.6), Vector2(k * 0.85, k * 1.3)), w)
		_:
			draw_rect(Rect2(c + Vector2(-k * 0.8, -k * 0.5), Vector2(k * 1.6, k)), w)
