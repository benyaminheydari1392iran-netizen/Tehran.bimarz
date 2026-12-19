class_name ModAPI
extends RefCounted
## What a GDScript mod gets in `_mod_ready(api)`. Stable surface for modders (docs/MODDING.md);
## `api.main`, `api.city` and `api.hud` are also there for anything deeper.

var main: Node
var city: City
var hud: HUD
var mod_dir := ""

func _init(p_main: Node) -> void:
	main = p_main
	city = p_main.city
	hud = p_main.hud

## Short message at the bottom of the screen.
func toast(text: String) -> void:
	hud.show_toast(text)

## A message on the in-game phone.
func message(from: String, text: String) -> void:
	GameState.send_message(from, text)

## A new item (food/drink/med/goods). def: {"name", "kind", "food", "drink", "energy", "heal", "price"}.
func add_item(id: String, def: Dictionary) -> void:
	ModLoader.extra_items[id] = def

## Extra things to buy in a shop (shop ids are in scripts/shop_catalog.gd, e.g. "super", "ajil", "farsh").
func add_shop_items(shop_id: String, items: Array) -> void:
	if not ModLoader.extra_shop.has(shop_id):
		ModLoader.extra_shop[shop_id] = []
	(ModLoader.extra_shop[shop_id] as Array).append_array(items)

## School questions. key = subject + stage, e.g. "science2" (stage 1: grades 1-3, 2: 4-6, 3: 7-9, 4: 10-12).
## Each question: [question, right answer, wrong, wrong, wrong].
func add_questions(key: String, questions: Array) -> void:
	if not ModLoader.extra_questions.has(key):
		ModLoader.extra_questions[key] = []
	(ModLoader.extra_questions[key] as Array).append_array(questions)

## Places a model in the city. path: a res:// scene/GLB, or a .glb file inside the mod folder.
## Returns the node (or null). pos is world space; yaw in radians. collider: adds a box collider of that size.
func place_model(path: String, pos: Vector3, yaw := 0.0, collider := Vector3.ZERO) -> Node3D:
	var node: Node3D = null
	var p := path if path.begins_with("res://") or path.begins_with("user://") else mod_dir + "/" + path
	if p.ends_with(".glb") or p.ends_with(".gltf"):
		if ResourceLoader.exists(p):
			var ps = load(p)
			if ps is PackedScene:
				node = (ps as PackedScene).instantiate()
		else:
			var doc := GLTFDocument.new()
			var st := GLTFState.new()
			if doc.append_from_file(p, st) == OK:
				node = doc.generate_scene(st)
	elif ResourceLoader.exists(p):
		var ps2 = load(p)
		if ps2 is PackedScene:
			node = (ps2 as PackedScene).instantiate()
	if node == null:
		push_warning("mod: cannot load " + p)
		return null
	city.add_child(node)
	node.global_position = pos
	node.rotation.y = yaw
	if collider != Vector3.ZERO:
		Mat.add_box_collider(node, collider, Vector3(0, collider.y / 2.0, 0))
	return node

## A simple box building / prop with a colour (for quick prototypes without Blender).
func place_box(size: Vector3, pos: Vector3, color: Color, solid := true) -> MeshInstance3D:
	var n := Node3D.new()
	city.add_child(n)
	n.global_position = pos
	return Mat.box(n, size, Vector3(0, size.y / 2.0, 0), Mat.col(color, 0.8), solid)

## An interaction spot: when the player stands in it a button with `prompt` appears; pressing it
## calls `on_use`. Returns the Area3D.
func add_interaction(pos: Vector3, size: Vector3, prompt: String, on_use: Callable) -> Area3D:
	var a := Area3D.new()
	a.collision_layer = 0
	a.collision_mask = 2
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	a.add_child(cs)
	city.add_child(a)
	a.global_position = pos
	var key := "mod:" + str(a.get_instance_id())
	a.set_meta("shop", key)
	a.set_meta("prompt", prompt)
	city.interactables.append(a)
	main.mod_actions[key] = on_use
	return a

## A shop menu (same look as the game's shops). items: [{"id", "name", "price", "desc"}];
## on_buy(item) is called after the price is paid.
func open_shop(title: String, greeting: String, items: Array, on_buy: Callable) -> void:
	hud.open_menu(title, greeting, items, func(it: Dictionary):
		if GameState.pay(int(it.get("price", 0)), str(it.get("name", ""))):
			on_buy.call(it))

## Gives the player an item into the bag.
func give(id: String, n := 1) -> void:
	GameState.give(id, n)

func money() -> int:
	return GameState.money

func add_money(v: int, reason := "") -> void:
	GameState.money += v
	GameState.money_changed.emit(GameState.money)
	if reason != "":
		main.log_tx(reason + "  +" + GameState.fa_money(v))

func player_position() -> Vector3:
	return main.player.global_position

## Game clock: day number and minutes since midnight.
func day() -> int:
	return GameState.day

func minutes() -> float:
	return GameState.minutes
