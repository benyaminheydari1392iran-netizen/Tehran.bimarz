class_name AnimLib
extends RefCounted
## v0.15: character animations built in code (ultra quality). Port of the Blender keyer in
## asset_tools/chars/build_char.py: every pose is a set of rotations in the armature's own axes
## (Blender Z-up space below the Root bone), turned into bone-local tracks with the skeleton's rest.

const FPS := 30.0
const SK := "Armature/Skeleton3D:"
static var _done := {}

var sk: Skeleton3D
var G := {}        # bone -> rest rotation in armature (Root) space
var RL := {}       # bone -> local rest rotation
var RO := {}       # bone -> local rest origin
var ARM_DOWN := 40.0
const ELB0 := 22.0
var female := false

static func install(ap: AnimationPlayer, skel: Skeleton3D, key: String, is_female: bool) -> void:
	if _done.has(key) or ap == null or skel == null:
		return
	_done[key] = true
	var b := AnimLib.new()
	b.setup(skel, is_female)
	var lib := ap.get_animation_library("")
	for nm in b.ACTIONS():
		var a: Animation = b.build(nm[0], nm[1], nm[2], nm[3])
		if lib.has_animation(nm[0]):
			lib.remove_animation(nm[0])
		lib.add_animation(nm[0], a)

func setup(skel: Skeleton3D, is_female: bool) -> void:
	sk = skel
	female = is_female
	ARM_DOWN = 39.0 if is_female else 40.0
	for i in sk.get_bone_count():
		var n := sk.get_bone_name(i)
		var r := sk.get_bone_rest(i)
		RL[n] = r.basis.get_rotation_quaternion()
		RO[n] = r.origin
	for i in sk.get_bone_count():
		var n := sk.get_bone_name(i)
		var q := Quaternion()
		var j := i
		var chain := []
		while j >= 0 and sk.get_bone_name(j) != "Root":
			chain.push_front(j)
			j = sk.get_bone_parent(j)
		for c in chain:
			q = q * RL[sk.get_bone_name(c)]
		G[n] = q

static func R(axis: String, deg: float) -> Quaternion:
	var ax := Vector3.RIGHT if axis == "x" else (Vector3(0, 1, 0) if axis == "y" else Vector3(0, 0, 1))
	return Quaternion(ax, deg_to_rad(deg))

func build(nm: String, frames: int, fn: Callable, loop: bool) -> Animation:
	var a := Animation.new()
	a.length = frames / FPS
	a.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var tracks := {}
	var ptrack := a.add_track(Animation.TYPE_POSITION_3D)
	a.track_set_path(ptrack, NodePath(SK + "pelvis"))
	var used := {}
	var poses := []
	for fi in frames + 1:
		var t := float(fi) / frames
		if loop and fi == frames:
			t = 0.0
		var p: Dictionary = fn.call(t)
		poses.append(p)
		for k in p:
			if k != "_loc":
				used[str(k).trim_prefix("L:")] = true
	for bn in used:
		if not G.has(bn):
			continue
		var tr := a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(tr, NodePath(SK + bn))
		tracks[bn] = tr
	for fi in poses.size():
		var p: Dictionary = poses[fi].duplicate()
		var time := fi / FPS
		var locs: Dictionary = p.get("_loc", {})
		p.erase("_loc")
		var D := {}
		for bn in ["upperarm_l", "upperarm_r", "thigh_l", "thigh_r"]:
			D[bn] = p.get(bn, Quaternion())
		for cp in [["lowerarm_l", "upperarm_l"], ["lowerarm_r", "upperarm_r"], ["hand_l", "lowerarm_l"], ["hand_r", "lowerarm_r"],
				["calf_l", "thigh_l"], ["calf_r", "thigh_r"], ["foot_l", "calf_l"], ["foot_r", "calf_r"],
				["ball_l", "foot_l"], ["ball_r", "foot_r"]]:
			var Dp: Quaternion = D.get(cp[1], Quaternion())
			var Rg: Quaternion = p.get(cp[0], Quaternion())
			var rel := Dp.inverse() * Rg * Dp
			if p.has(cp[0]):
				p[cp[0]] = rel
			D[cp[0]] = Dp * rel
		for bn in tracks:
			if p.has("L:" + bn):
				a.rotation_track_insert_key(tracks[bn], time, ((RL[bn] as Quaternion) * (p["L:" + bn] as Quaternion)).normalized())
				continue
			var q: Quaternion = p.get(bn, Quaternion())
			var g: Quaternion = G[bn]
			var local: Quaternion = (RL[bn] as Quaternion) * (g.inverse() * q * g)
			a.rotation_track_insert_key(tracks[bn], time, local.normalized())
		a.position_track_insert_key(ptrack, time, RO["pelvis"] + locs.get("pelvis", Vector3.ZERO))
	return a

# ------------------------------------------------------------------ helpers
## periodic Catmull-Rom through keys [[u, value], ...] (u in 0..1, first key at 0, last below 1)
static func kp(u: float, keys: Array) -> float:
	u = fposmod(u, 1.0)
	var n := keys.size()
	var i := n - 1
	for k in n:
		if keys[k][0] > u:
			i = k - 1
			break
	if i < 0:
		i = n - 1
	var k0: Array = keys[(i - 1 + n) % n]; var k1: Array = keys[i]; var k2: Array = keys[(i + 1) % n]; var k3: Array = keys[(i + 2) % n]
	var u1: float = k1[0]; var u2: float = k2[0]
	if u2 <= u1: u2 += 1.0
	var uu := u if u >= u1 else u + 1.0
	var t: float = (uu - u1) / max(u2 - u1, 1e-5)
	var p0: float = k0[1]; var p1: float = k1[1]; var p2: float = k2[1]; var p3: float = k3[1]
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t * t * t)

func arms_rest(fwd_l := 0.0, fwd_r := 0.0, elbow_l := 8.0, elbow_r := 8.0, extra_l := 0.0, extra_r := 0.0) -> Dictionary:
	return {
		"upperarm_l": R("x", -fwd_l) * R("y", ARM_DOWN + extra_l),
		"upperarm_r": R("x", -fwd_r) * R("y", -(ARM_DOWN + extra_r)),
		"lowerarm_l": R("x", ELB0 - elbow_l), "lowerarm_r": R("x", ELB0 - elbow_r),
		"hand_l": R("x", -4), "hand_r": R("x", -4),
	}

## relaxed finger curl (0 open .. 1 fist) as local bone rotations
func fingers(p: Dictionary, side: String, c: float) -> void:
	for f in ["index", "middle", "ring", "pinky"]:
		var spread: float = {"index": 0.0, "middle": 0.1, "ring": 0.2, "pinky": 0.3}[f]
		p["L:" + f + "_01_" + side] = R("x", (14.0 + spread * 10.0) + 60.0 * c)
		p["L:" + f + "_02_" + side] = R("x", 18.0 + 75.0 * c)
		p["L:" + f + "_03_" + side] = R("x", 10.0 + 45.0 * c)
	p["L:thumb_02_" + side] = R("x", 6.0 + 18.0 * c)
	p["L:thumb_03_" + side] = R("x", 8.0 + 25.0 * c)

# ------------------------------------------------------------------ cycles
func ACTIONS() -> Array:
	return [["idle", 120, idle, true], ["walk", 32, walk, true], ["run", 20, run, true], ["sit", 120, sit, true],
		["drive", 90, drive, true], ["talk", 90, talk, true], ["wave", 40, wave, true], ["fall", 24, fall, true]]

func idle(t: float) -> Dictionary:
	var ph := t * TAU
	var br := sin(ph * 3.0)                 # ~3 breaths in 4 s
	var shift := sin(ph)                     # slow weight shift between feet
	var p := arms_rest(2.0 + 1.0 * br, 2.0 + 1.0 * br, 10.0, 12.0, -1.0 + 0.8 * br, -1.0 + 0.8 * br)
	p["pelvis"] = R("y", 2.2 * shift) * R("z", 3.0 * sin(ph + 0.4))
	p["spine_01"] = R("y", -1.2 * shift)
	p["spine_02"] = R("x", -0.9 * br) * R("y", -0.8 * shift)
	p["spine_03"] = R("x", -1.4 * br)
	p["clavicle_l"] = R("y", -1.2 * max(br, 0.0))
	p["clavicle_r"] = R("y", 1.2 * max(br, 0.0))
	p["neck_01"] = R("x", 0.8 * br)
	p["head"] = R("z", 9.0 * sin(ph + 1.0) + 4.0 * sin(ph * 2.0 + 0.3)) * R("x", 2.5 * sin(ph * 2.0))
	# the leg that carries less weight relaxes its knee
	var rl: float = max(0.0, -shift)
	var rr: float = max(0.0, shift)
	p["thigh_l"] = R("x", -3.0 * rl) * R("y", 1.0)
	p["thigh_r"] = R("x", -3.0 * rr) * R("y", -1.0)
	p["calf_l"] = R("x", 7.0 * rl + 1.0)
	p["calf_r"] = R("x", 7.0 * rr + 1.0)
	p["foot_l"] = R("x", -3.0 * rl)
	p["foot_r"] = R("x", -3.0 * rr)
	fingers(p, "l", 0.15)
	fingers(p, "r", 0.18)
	p["_loc"] = {"pelvis": Vector3(0.014 * shift, 0, -0.008 * (abs(shift)) - 0.002 * br)}
	return p

func _leg(p: Dictionary, s: String, u: float, thigh: Array, knee: Array, ankle: Array, ball: Array) -> void:
	p["thigh_" + s] = R("x", kp(u, thigh)) * R("y", 2.0 if s == "l" else -2.0)
	p["calf_" + s] = R("x", kp(u, knee))
	p["foot_" + s] = R("x", kp(u, ankle))
	p["ball_" + s] = R("x", kp(u, ball))

const W_THIGH := [[0.0, -24.0], [0.18, -12.0], [0.40, 4.0], [0.58, 15.0], [0.70, 2.0], [0.86, -27.0]]
const W_KNEE := [[0.0, 3.0], [0.12, 16.0], [0.35, 5.0], [0.55, 12.0], [0.63, 40.0], [0.73, 62.0], [0.88, 22.0]]
const W_ANKLE := [[0.0, -8.0], [0.08, 4.0], [0.40, -9.0], [0.58, 17.0], [0.66, 10.0], [0.76, -7.0], [0.92, -4.0]]
const W_BALL := [[0.0, 0.0], [0.44, -4.0], [0.57, -26.0], [0.66, -2.0], [0.8, 0.0]]

func walk(t: float) -> Dictionary:
	var ph := t * TAU
	var ul := t                  # left heel strike at t = 0
	var ur := fposmod(t + 0.5, 1.0)
	var sw := cos(ph)            # +1 when the left leg is forward
	var p := {}
	_leg(p, "l", ul, W_THIGH, W_KNEE, W_ANKLE, W_BALL)
	_leg(p, "r", ur, W_THIGH, W_KNEE, W_ANKLE, W_BALL)
	# arms swing against the legs, the forearm and hand trail a little behind
	var al := -sw
	var al_lag := -cos(ph - 0.45)
	var a := arms_rest(17.0 * al, -17.0 * al, 12.0 + 10.0 * max(al_lag, 0.0), 12.0 + 10.0 * max(-al_lag, 0.0), -1.0, -1.0)
	p.merge(a)
	p["hand_l"] = R("x", -4.0 - 6.0 * al_lag)
	p["hand_r"] = R("x", -4.0 + 6.0 * al_lag)
	# pelvis turns with the swinging leg and drops on the swing side; chest turns back against it
	var stance_l := sin(ph)      # positive while the left foot carries (mid-stance at t = .25)
	p["pelvis"] = R("z", -6.0 * sw) * R("y", -3.0 * stance_l)
	p["spine_01"] = R("x", -2.0) * R("z", 2.5 * sw) * R("y", 1.5 * stance_l)
	p["spine_02"] = R("x", -1.5) * R("z", 3.5 * sw)
	p["spine_03"] = R("x", -1.0) * R("z", 3.0 * sw) * R("y", 1.0 * stance_l)
	p["clavicle_l"] = R("z", 2.0 * al)
	p["clavicle_r"] = R("z", 2.0 * al)
	p["neck_01"] = R("x", 2.0) * R("z", -2.5 * sw)
	p["head"] = R("x", 1.2 * cos(ph * 2.0)) * R("z", -1.5 * sw)
	fingers(p, "l", 0.25)
	fingers(p, "r", 0.25)
	# lowest at heel strike, highest at mid-stance; sway over the carrying foot
	var bob := 0.032 * (0.5 - 0.5 * cos(ph * 2.0 + PI))
	p["_loc"] = {"pelvis": Vector3(0.022 * stance_l, 0, -0.035 + bob)}
	return p

const R_THIGH := [[0.0, -30.0], [0.15, -14.0], [0.33, 18.0], [0.42, 22.0], [0.60, -10.0], [0.76, -46.0], [0.9, -38.0]]
const R_KNEE := [[0.0, 16.0], [0.12, 36.0], [0.30, 20.0], [0.40, 42.0], [0.50, 92.0], [0.62, 112.0], [0.78, 68.0], [0.92, 22.0]]
const R_ANKLE := [[0.0, -4.0], [0.12, -16.0], [0.33, 26.0], [0.46, 16.0], [0.70, -12.0], [0.9, -6.0]]
const R_BALL := [[0.0, 0.0], [0.24, -8.0], [0.34, -30.0], [0.44, -2.0], [0.7, 0.0]]

func run(t: float) -> Dictionary:
	var ph := t * TAU
	var sw := cos(ph)
	var p := {}
	_leg(p, "l", t, R_THIGH, R_KNEE, R_ANKLE, R_BALL)
	_leg(p, "r", fposmod(t + 0.5, 1.0), R_THIGH, R_KNEE, R_ANKLE, R_BALL)
	var al := -cos(ph - 0.25)
	var a := arms_rest(30.0 * al, -30.0 * al, 80.0 + 10.0 * al, 80.0 - 10.0 * al, -6.0, -6.0)
	p.merge(a)
	p["upperarm_l"] = R("z", 8.0) * p["upperarm_l"]
	p["upperarm_r"] = R("z", -8.0) * p["upperarm_r"]
	p["hand_l"] = R("x", -8.0)
	p["hand_r"] = R("x", -8.0)
	p["pelvis"] = R("x", -6.0) * R("z", -9.0 * sw) * R("y", -3.0 * sin(ph))
	p["spine_01"] = R("x", -6.0) * R("z", 4.0 * sw)
	p["spine_02"] = R("x", -5.0) * R("z", 6.0 * sw)
	p["spine_03"] = R("x", -3.0) * R("z", 5.0 * sw)
	p["clavicle_l"] = R("z", 4.0 * al)
	p["clavicle_r"] = R("z", 4.0 * al)
	p["neck_01"] = R("x", 9.0) * R("z", -4.0 * sw)
	p["head"] = R("x", 3.0) * R("z", -3.0 * sw)
	fingers(p, "l", 0.7)
	fingers(p, "r", 0.7)
	# lowest just after each foot lands (t ~ .12 / .62), highest in the flight phase
	var bob := 0.05 * (0.5 + 0.5 * cos((t - 0.37) * TAU * 2.0))
	p["_loc"] = {"pelvis": Vector3(0.012 * sin(ph), 0, -0.06 + bob)}
	return p

func sit_base() -> Dictionary:
	var p := arms_rest(14.0, 14.0, 45.0, 45.0, -6.0, -6.0)
	p["thigh_l"] = R("x", -88) * R("y", 5)
	p["thigh_r"] = R("x", -88) * R("y", -5)
	p["calf_l"] = R("x", 86)
	p["calf_r"] = R("x", 90)
	p["foot_l"] = R("x", -2)
	p["foot_r"] = R("x", -6)
	p["spine_01"] = R("x", 5)
	p["_loc"] = {"pelvis": Vector3(0, 0.06, -0.40)}
	return p

func sit(t: float) -> Dictionary:
	var ph := t * TAU
	var p := sit_base()
	var br := sin(ph * 3.0)
	p["spine_02"] = R("x", -1.0 * br)
	p["spine_03"] = R("x", -1.2 * br) * R("z", 2.0 * sin(ph))
	p["head"] = R("z", 10.0 * sin(ph + 0.5)) * R("x", 3.0 * sin(ph * 2.0))
	p["hand_l"] = R("x", -10)
	p["hand_r"] = R("x", -10)
	fingers(p, "l", 0.3)
	fingers(p, "r", 0.3)
	return p

func drive(t: float) -> Dictionary:
	var ph := t * TAU
	var p := sit_base()
	var steer := 6.0 * sin(ph) + 2.0 * sin(ph * 3.0)
	p["upperarm_l"] = R("x", -50 + steer * 0.5) * R("y", ARM_DOWN - 8)
	p["upperarm_r"] = R("x", -50 - steer * 0.5) * R("y", -(ARM_DOWN - 8))
	p["lowerarm_l"] = R("x", ELB0 - 35 - steer * 0.4)
	p["lowerarm_r"] = R("x", ELB0 - 35 + steer * 0.4)
	p["spine_03"] = R("z", steer * 0.25)
	p["head"] = R("z", 7.0 * sin(ph * 2.0 + 0.4)) * R("x", 2.0 * sin(ph))
	fingers(p, "l", 0.8)
	fingers(p, "r", 0.8)
	return p

func talk(t: float) -> Dictionary:
	var p := idle(t)
	var ph := t * TAU
	var g := 0.5 + 0.5 * sin(ph * 2.0)
	var g2 := 0.5 + 0.5 * sin(ph * 3.0 + 1.3)
	p["upperarm_r"] = R("x", -(8.0 + 10.0 * g)) * R("y", -(ARM_DOWN - 4.0))
	p["lowerarm_r"] = R("x", ELB0 - (45.0 + 25.0 * g)) * R("z", -14.0 * sin(ph * 3.0))
	p["hand_r"] = R("x", 10.0 * sin(ph * 4.0)) * R("z", -20.0)
	p["upperarm_l"] = R("x", -(3.0 + 8.0 * g2)) * R("y", ARM_DOWN - 2.0)
	p["lowerarm_l"] = R("x", ELB0 - (22.0 + 22.0 * g2)) * R("z", 12.0 * sin(ph * 2.0 + 0.5))
	p["hand_l"] = R("z", 18.0)
	p["spine_03"] = R("z", 3.0 * sin(ph * 2.0)) * R("x", -1.0)
	p["head"] = R("x", 5.0 * sin(ph * 4.0)) * R("z", 7.0 * sin(ph)) * R("y", 3.0 * sin(ph * 2.0 + 0.7))
	fingers(p, "r", 0.1 + 0.25 * g)
	fingers(p, "l", 0.2)
	return p

func wave(t: float) -> Dictionary:
	var p := idle(t)
	var ph := t * TAU
	p["clavicle_r"] = R("y", 8.0)
	p["upperarm_r"] = R("x", -20.0) * R("y", -(ARM_DOWN - 150.0))
	p["lowerarm_r"] = R("y", -28.0 * sin(ph * 2.0)) * R("x", -10.0)
	p["hand_r"] = R("y", -14.0 * sin(ph * 2.0 - 0.6))
	p["spine_03"] = R("z", -3.0) * R("y", 2.0)
	p["head"] = R("z", -4.0) * R("x", -3.0 + 2.0 * sin(ph * 2.0))
	fingers(p, "r", 0.0)
	return p

## falling / in the air: arms out for balance, legs bicycle slowly
func fall(t: float) -> Dictionary:
	var ph := t * TAU
	var p := arms_rest(6.0 + 8.0 * sin(ph), 6.0 + 8.0 * sin(ph + PI), 28.0, 28.0, -32.0 + 8.0 * sin(ph * 2.0), -32.0 + 8.0 * cos(ph * 2.0))
	_leg(p, "l", t, [[0.0, -30.0], [0.5, -5.0]], [[0.0, 45.0], [0.5, 20.0]], [[0.0, 10.0], [0.5, -5.0]], [[0.0, 0.0], [0.5, 0.0]])
	_leg(p, "r", fposmod(t + 0.5, 1.0), [[0.0, -30.0], [0.5, -5.0]], [[0.0, 45.0], [0.5, 20.0]], [[0.0, 10.0], [0.5, -5.0]], [[0.0, 0.0], [0.5, 0.0]])
	p["spine_02"] = R("x", 6.0)
	p["head"] = R("x", -10.0)
	fingers(p, "l", 0.05)
	fingers(p, "r", 0.05)
	return p
