class_name ArmPose
extends SkeletonModifier3D
## Procedural right-arm poses layered on top of the Blender animations (hold an item, look at
## the phone, eat, aim a gun, melee swing). It points the upper arm and forearm along target
## directions given in the character's own space (+Z forward, +Y up, -X = character's right),
## so it works whatever the bone roll of the imported rig is. `influence` (0..1) blends it in;
## tween it for smooth transitions.

const POSES := {
	"hold":   [Vector3(-0.15, -0.85, 0.45), Vector3(0.12, 0.25, 1.0)],
	"phone":  [Vector3(-0.08, -0.85, 0.45), Vector3(0.38, 0.75, 0.55)],
	"wallet": [Vector3(-0.08, -0.85, 0.45), Vector3(0.38, 0.6, 0.7)],
	"eat":    [Vector3(-0.05, -0.55, 0.6), Vector3(0.55, 0.85, 0.05)],
	"aim":    [Vector3(0.12, 0.08, 1.0), Vector3(0.16, 0.06, 1.0)],
	"melee_a": [Vector3(-0.7, 0.55, -0.15), Vector3(-0.3, 0.9, 0.1)],
	"melee_b": [Vector3(0.35, -0.15, 1.0), Vector3(0.5, -0.1, 1.0)],
}

var pose := "hold"
var pose_b := ""          # optional second pose to blend toward (melee swing)
var mix := 0.0            # 0 = pose, 1 = pose_b
var body: Node3D          # the Humanoid (defines character space)
var _ua := -1
var _la := -1
var _hand := -1

func _ready() -> void:
	influence = 0.0
	active = true

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or body == null or influence <= 0.001:
		return
	if _ua < 0:
		_ua = sk.find_bone("upperarm_r")
		_la = sk.find_bone("lowerarm_r")
		_hand = sk.find_bone("hand_r")
		if _ua < 0 or _la < 0 or _hand < 0:
			return
	var p: Array = POSES.get(pose, POSES["hold"])
	var tu: Vector3 = p[0]
	var tl: Vector3 = p[1]
	if pose_b != "" and POSES.has(pose_b):
		tu = tu.lerp(POSES[pose_b][0], mix)
		tl = tl.lerp(POSES[pose_b][1], mix)
	var to_sk: Basis = sk.global_transform.basis.inverse() * body.global_transform.basis
	_aim_bone(sk, _ua, _la, (to_sk * tu).normalized())
	_aim_bone(sk, _la, _hand, (to_sk * tl).normalized())

func _aim_bone(sk: Skeleton3D, bone: int, child: int, target: Vector3) -> void:
	var g := sk.get_bone_global_pose(bone)
	var c := sk.get_bone_global_pose(child)
	var cur := (c.origin - g.origin)
	if cur.length() < 0.0001:
		return
	cur = cur.normalized()
	if cur.dot(target) > 0.9999:
		return
	var q := Quaternion(cur, target)
	var full := Quaternion(g.basis.orthonormalized()).normalized()
	var aimed := (q * full).normalized()
	g.basis = Basis(aimed).scaled(g.basis.get_scale())
	sk.set_bone_global_pose(bone, g)
