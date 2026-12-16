extends Node
func _ready():
	get_window().size = Vector2i(1280, 720)
	await get_tree().process_frame
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.theme = UiKit.make_theme()
	add_child(c)
	var d := Dresser.new()
	d.setup("create", GameState.appearance, "")
	c.add_child(d)
	for i in 5: await get_tree().process_frame
	print("VIEW ", get_viewport().get_visible_rect().size, " d ", d.size, " c ", c.size, " panel ", d.panel.size, " min ", d.panel.get_combined_minimum_size(), " go ", d.go_btn.global_position, d.go_btn.size)
	var stack=[d.panel]
	while stack.size():
		var n=stack.pop_back()
		if n is Control and n.get_combined_minimum_size().y > 200:
			print("  big ", n.get_class(), " ", n.name, " ", n.get_combined_minimum_size(), " ", n.size)
		stack.append_array(n.get_children())
	get_tree().quit()
