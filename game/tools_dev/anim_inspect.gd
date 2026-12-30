extends SceneTree
func _init():
	var sc: Node = (load("res://assets/chars/char_male.glb") as PackedScene).instantiate()
	var sk: Skeleton3D = sc.find_children("*", "Skeleton3D", true, false)[0]
	var ap: AnimationPlayer = sc.find_children("*", "AnimationPlayer", true, false)[0]
	print("skel path ", sc.get_path_to(sk), " ap root ", ap.root_node, " ap path ", sc.get_path_to(ap))
	print("skel xform ", sk.transform, " parent ", sk.get_parent().name, " ", sk.get_parent().transform if sk.get_parent() is Node3D else "")
	for i in sk.get_bone_count():
		print(i, " ", sk.get_bone_name(i), " p=", sk.get_bone_parent(i), " rest=", sk.get_bone_rest(i).basis.get_rotation_quaternion(), " o=", sk.get_bone_rest(i).origin)
	var a := ap.get_animation("walk")
	print("len ", a.length, " tracks ", a.get_track_count())
	for t in a.get_track_count():
		var p := str(a.track_get_path(t))
		if "thigh_l" in p or "pelvis" in p or "upperarm_l" in p or "calf_l" in p:
			print(p, " type ", a.track_get_type(t), " keys ", a.track_get_key_count(t), " k0 ", a.track_get_key_value(t, 0), " k7 ", a.track_get_key_value(t, min(7, a.track_get_key_count(t)-1)))
	quit()
