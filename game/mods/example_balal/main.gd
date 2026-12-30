extends RefCounted
## Example GDScript mod (see docs/MODDING.md). Callbacks are optional:
##   _mod_ready(api)        the city exists; place things, add interactions
##   _on_game_start(api)    a new game was started
##   _on_new_day(day)       midnight passed

var api: ModAPI

func _mod_ready(p_api: ModAPI) -> void:
	api = p_api
	# a corn-on-the-cob stand on the bus-station plaza (simple boxes; a mod can ship a .glb instead)
	var at := Vector3(-66, 0.15, 16)
	api.place_box(Vector3(1.6, 0.9, 0.8), at, Color(0.55, 0.35, 0.2))
	api.place_box(Vector3(1.4, 0.08, 0.6), at + Vector3(0, 0.92, 0), Color(0.15, 0.15, 0.15), false)
	api.place_box(Vector3(1.8, 0.06, 1.2), at + Vector3(0, 2.1, 0), Color(0.85, 0.2, 0.15), false)
	for x in [-0.85, 0.85]:
		api.place_box(Vector3(0.05, 1.2, 0.05), at + Vector3(x, 0.9, 0.5), Color(0.3, 0.3, 0.3), false)
	api.add_interaction(at + Vector3(0, 1.0, 1.2), Vector3(2.4, 2.0, 1.6), "خرید بلال", _open_stand)

func _open_stand() -> void:
	api.open_shop("دکهٔ بلال", "فروشنده: «بلال داغ، با نمک و لیمو!»",
		[{"id": "balal", "name": "بلال کبابی", "price": 15000, "desc": "در کیف؛ +۲۲ سیری"}],
		func(it: Dictionary):
			api.give("balal")
			api.toast("بلال کبابی در کیفت گذاشته شد."))

func _on_new_day(day: int) -> void:
	if day % 7 == 0:
		api.message("دکهٔ بلال", "امروز جمعه است؛ بلال دوتا بخری یکی را مهمان مایی! (شوخی بود)")
