extends Node
func _ms() -> float:
	await get_tree().process_frame
	var t0 := Time.get_ticks_usec()
	for i in 4:
		await get_tree().process_frame
	return (Time.get_ticks_usec() - t0) / 4000.0
func _ready() -> void:
	for i in 10: await get_tree().process_frame
	var m := get_parent()
	print("base ms ", await _ms())
	for n in m.get_children():
		if n == self: continue
		var pm = n.process_mode
		n.process_mode = Node.PROCESS_MODE_DISABLED
		var v: float = await _ms()
		n.process_mode = pm
		print("without ", n.name, " (", n.get_class(), "): ", int(v))
	m.set_process(false)
	print("without main._process: ", int(await _ms()))
	m.set_process(true)
	get_tree().quit()
