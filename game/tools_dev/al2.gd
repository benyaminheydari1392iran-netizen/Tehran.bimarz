extends Node
class Mod extends SkeletonModifier3D:
	var n := 0
	func _process_modification() -> void:
		n += 1
		var sk := get_skeleton()
		var b := sk.find_bone("upperarm_r")
		var g := sk.get_bone_global_pose(b)
		sk.set_bone_global_pose(b, g)
func _ready():
	var s = load("res://assets/chars/char_male.glb").instantiate()
	add_child(s)
	var sk: Skeleton3D = s.find_children("*", "Skeleton3D", true, false)[0]
	var m := Mod.new()
	sk.add_child(m)
	var ba := BoneAttachment3D.new()
	ba.bone_name = "hand_r"
	sk.add_child(ba)
	print("sk path ", s.get_path_to(sk), " sk basis ", sk.global_transform.basis, " rest hand ", sk.get_bone_global_rest(sk.find_bone("hand_r")).origin, " ua ", sk.get_bone_global_rest(sk.find_bone("upperarm_r")).origin, " la ", sk.get_bone_global_rest(sk.find_bone("lowerarm_r")).origin)
	for i in 5: await get_tree().process_frame
	print("mod runs ", m.n, " att ", ba.global_position)
	get_tree().quit()
