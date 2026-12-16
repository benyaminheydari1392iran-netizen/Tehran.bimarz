extends Node
var t := 0.0
func _process(d):
	t += d
	if t > 3.0:
		t = 0
		print("FRAMES ", Engine.get_frames_drawn(), " msec ", Time.get_ticks_msec())
