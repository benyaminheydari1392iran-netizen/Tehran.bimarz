class_name Preloader
extends RefCounted
## v0.11.4: loads every GLB under res://assets on worker threads before the city is built, so the
## loading bar keeps moving (and Android never sees a frozen main thread) while big interiors, the
## facade kit and the Alborz mesh decode. Loaded scenes stay referenced here, so the city's later
## load() calls come straight from the resource cache.

static var keep: Array = []

static func list_glbs(dir := "res://assets") -> PackedStringArray:
	var out := PackedStringArray()
	var d := DirAccess.open(dir)
	if d == null:
		return out
	for f in d.get_files():
		# exported builds list "x.glb.import" / "x.glb.remap" instead of the source file
		var name := f.trim_suffix(".import").trim_suffix(".remap")
		if name.ends_with(".glb") and not out.has(dir + "/" + name):
			out.append(dir + "/" + name)
	for sub in d.get_directories():
		out.append_array(list_glbs(dir + "/" + sub))
	return out

## progress(done, total) is called every frame; returns when everything is loaded (or failed).
static func run(tree: SceneTree, progress: Callable) -> void:
	var files := list_glbs()
	var pending := []
	Graphics.load_cfg()
	for f in files:
		if Graphics.safe_mode and (f.contains("facade_") or f.contains("alborz") or f.contains("tree_chenar")):
			continue
		if ResourceLoader.load_threaded_request(f, "", true) == OK:
			pending.append(f)
	var total := pending.size()
	var t0 := Time.get_ticks_msec()
	while not pending.is_empty():
		for f in pending.duplicate():
			var st := ResourceLoader.load_threaded_get_status(f)
			if st == ResourceLoader.THREAD_LOAD_LOADED:
				keep.append(ResourceLoader.load_threaded_get(f))
				pending.erase(f)
			elif st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				pending.erase(f)
		progress.call(total - pending.size(), total)
		await tree.process_frame
		if Time.get_ticks_msec() - t0 > 180000:      # never wait forever: the city loads the rest itself
			break
