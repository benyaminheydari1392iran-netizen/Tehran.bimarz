class_name Sfx
extends Node
## v0.13 sound (realism 91, 94, 95, 97): the city bed, footsteps on the walk cycle and the player's
## engine. The sounds are made in code by asset_tools/audio/make_sfx.py (no recordings, no licences).

var main: Node
var _bed: AudioStreamPlayer
var _engine: AudioStreamPlayer
var _steps: Array = []
var _step_p: AudioStreamPlayer
var _step_d := 0.0
var _last_pos := Vector3.ZERO

static func _looped(path: String) -> AudioStreamWAV:
	var s := load(path) as AudioStreamWAV
	if s and s.loop_mode == AudioStreamWAV.LOOP_DISABLED:     # the .import already loops it
		s = s.duplicate()
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = int(s.data.size() / 2)          # 16-bit mono: frames = bytes / 2
	return s

func _ready() -> void:
	_bed = AudioStreamPlayer.new()
	_bed.stream = _looped("res://assets/audio/city_bed.wav")
	_bed.volume_db = -14.0
	add_child(_bed)
	_bed.play()
	_engine = AudioStreamPlayer.new()
	_engine.stream = _looped("res://assets/audio/engine_loop.wav")
	_engine.volume_db = -60.0
	add_child(_engine)
	for i in 4:
		_steps.append(load("res://assets/audio/step_%d.wav" % i))
	_step_p = AudioStreamPlayer.new()
	_step_p.volume_db = -10.0
	add_child(_step_p)

func horn() -> void:
	var p := AudioStreamPlayer.new()
	p.stream = load("res://assets/audio/horn.wav")
	p.volume_db = -6.0
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)

func _process(delta: float) -> void:
	if main == null or main.player == null:
		return
	var pl = main.player
	var pos: Vector3 = pl.global_position
	# indoors (interiors sit far below/away from the street) the city goes quiet
	var indoor: bool = main.get("in_interior") == true or pos.y < -5.0 or pos.y > 40.0
	_bed.volume_db = lerp(_bed.volume_db, -30.0 if indoor else -14.0, clamp(delta * 2.0, 0.0, 1.0))
	# engine: pitch from speed (5 gears), louder with throttle
	if pl.vehicle != null:
		var kmh: float = pl.vehicle.speed_kmh()
		var gear_span := 22.0
		var in_gear: float = fmod(kmh, gear_span) / gear_span if kmh > 4.0 else 0.0
		var g := int(kmh / gear_span)
		_engine.pitch_scale = clamp(0.8 + in_gear * 1.3 + g * 0.08, 0.6, 2.6)
		_engine.volume_db = lerp(_engine.volume_db, -8.0, clamp(delta * 4.0, 0.0, 1.0))
		if not _engine.playing:
			_engine.play()
	elif _engine.playing:
		_engine.volume_db = lerp(_engine.volume_db, -60.0, clamp(delta * 4.0, 0.0, 1.0))
		if _engine.volume_db < -50.0:
			_engine.stop()
	# footsteps tied to distance walked: 0.7 m a step walking, 1.1 m running
	if pl.vehicle == null and pl.is_on_floor():
		var flat := Vector2(pos.x - _last_pos.x, pos.z - _last_pos.z).length()
		if flat < 2.0:
			_step_d += flat
		var stride: float = 1.1 if pl.running_now else 0.7
		if _step_d > stride:
			_step_d = 0.0
			_step_p.stream = _steps[randi() % _steps.size()]
			_step_p.pitch_scale = randf_range(0.92, 1.08) * (0.9 if pl.running_now else 1.0)
			_step_p.volume_db = randf_range(-12.0, -8.0) + (2.0 if pl.running_now else 0.0)
			_step_p.play()
	_last_pos = pos
