extends SceneTree
func _initialize():
	var s = load("res://assets/chars/char_male.glb").instantiate()
	get_root().add_child(s)
	var st=[s]
	while st.size():
		var n=st.pop_back()
		if n is AnimationPlayer: print("ANIMS ", n.get_animation_list(), " cur=", n.current_animation)
		if n is Skeleton3D: print("SKEL ", n.get_bone_count(), " ", n.get_path())
		st.append_array(n.get_children())
	quit()
