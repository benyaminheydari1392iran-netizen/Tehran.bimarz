class_name ModLoader
extends RefCounted
## v0.6 mod system. A mod is a folder with a `mod.json` manifest:
##
##   user://mods/<id>/mod.json          (installed by the player, or from a zip link in the Mods menu)
##   res://mods/<id>/mod.json           (shipped with the game as examples)
##
## mod.json (all keys optional except id/name):
##   {"id": "gaz_shop", "name": "...", "version": "1.0", "author": "...", "description": "...",
##    "game_version": "0.6", "enabled_by_default": false,
##    "pck": "assets.pck",                    -> ProjectSettings.load_resource_pack (can replace res:// files)
##    "script": "main.gd",                    -> script with optional _mod_ready(api) / _on_new_day(day) /
##                                               _on_game_start(api) callbacks (see ModAPI)
##    "items": {"<id>": {"name": "...", "kind": "food", "food": 20, "price": 9000}},
##    "shop_items": {"<shop id>": [{"id": "...", "name": "...", "price": 9000, "desc": "...", "bag": true}]},
##    "questions": {"<subject><stage>": [["question", "right", "wrong", "wrong", "wrong"]]},
##    "tips": {"<building kind>": "text shown the first time you enter"},
##    "messages": [["from", "text"]]          -> delivered to the phone when a new game starts
##    "events": [{...}]                       -> v0.9 timed events (see GameEvents / docs/MODDING.md)
##   }
## See docs/MODDING.md. GDScript mods run with full access to the game: only install mods you trust.

const USER_DIR := "user://mods"
const RES_DIR := "res://mods"
const STATE_FILE := "user://mods/enabled.json"

static var mods: Array = []           # [{id, name, version, author, description, dir, enabled, builtin, errors: []}]
static var instances: Array = []      # script instances of enabled mods
static var extra_items := {}          # item id -> def (merged into Items.def)
static var extra_shop := {}           # shop id -> Array of menu items (appended in ShopCatalog.items)
static var extra_questions := {}      # "farsi2" -> Array of [q, right, w, w, w]
static var extra_tips := {}
static var start_messages: Array = []
static var _scanned := false

## Called once at start-up, before the city is built (so a .pck can replace assets).
static func scan() -> void:
	if _scanned:
		return
	_scanned = true
	mods.clear()
	DirAccess.make_dir_recursive_absolute(USER_DIR)
	var state := _load_state()
	for base in [RES_DIR, USER_DIR]:
		var d := DirAccess.open(base)
		if d == null:
			continue
		for sub in d.get_directories():
			var dir: String = base + "/" + sub
			var mf := dir + "/mod.json"
			if not FileAccess.file_exists(mf):
				continue
			var txt := FileAccess.get_file_as_string(mf)
			var man = JSON.parse_string(txt)
			if typeof(man) != TYPE_DICTIONARY or not man.has("id"):
				mods.append({"id": sub, "name": sub, "dir": dir, "enabled": false, "builtin": base == RES_DIR, "errors": ["mod.json نامعتبر است"], "man": {}})
				continue
			var id := str(man.id)
			var on: bool = bool(state.get(id, man.get("enabled_by_default", base == USER_DIR)))
			mods.append({"id": id, "name": str(man.get("name", id)), "version": str(man.get("version", "")), "author": str(man.get("author", "")),
				"description": str(man.get("description", "")), "dir": dir, "enabled": on, "builtin": base == RES_DIR, "errors": [], "man": man})
	for m in mods:
		if m.enabled:
			_apply(m)

static func _apply(m: Dictionary) -> void:
	var man: Dictionary = m.man
	var dir: String = m.dir
	if man.has("pck"):
		var p := dir + "/" + str(man.pck)
		if not ProjectSettings.load_resource_pack(p, true):
			(m.errors as Array).append("بستهٔ " + str(man.pck) + " بار نشد")
	for id in man.get("items", {}):
		var dd = man.items[id]
		if typeof(dd) == TYPE_DICTIONARY:
			extra_items[str(id)] = dd
	for sid in man.get("shop_items", {}):
		var arr = man.shop_items[sid]
		if typeof(arr) == TYPE_ARRAY:
			if not extra_shop.has(str(sid)):
				extra_shop[str(sid)] = []
			for it in arr:
				if typeof(it) == TYPE_DICTIONARY and it.has("id") and it.has("price"):
					(extra_shop[str(sid)] as Array).append(it)
	for key in man.get("questions", {}):
		var qs = man.questions[key]
		if typeof(qs) == TYPE_ARRAY:
			if not extra_questions.has(str(key)):
				extra_questions[str(key)] = []
			for q in qs:
				if typeof(q) == TYPE_ARRAY and q.size() == 5:
					(extra_questions[str(key)] as Array).append(q)
	for k in man.get("tips", {}):
		extra_tips[str(k)] = str(man.tips[k])
	for ev in man.get("events", []):              # v0.9 events (GameEvents)
		if typeof(ev) == TYPE_DICTIONARY:
			GameEvents.add(ev, str(m.id))
	for msg in man.get("messages", []):
		if typeof(msg) == TYPE_ARRAY and msg.size() == 2:
			start_messages.append(msg)
	if man.has("script"):
		var sp := dir + "/" + str(man.script)
		var sc = load(sp)
		if sc is GDScript:
			var inst = (sc as GDScript).new()
			if inst != null:
				inst.set_meta("mod_id", m.id)
				inst.set_meta("mod_dir", dir)
				instances.append(inst)
		else:
			(m.errors as Array).append("اسکریپت " + str(man.script) + " بار نشد")

## After the world exists: hand every script mod the API.
static var apis: Array = []

static func ready(main: Node) -> void:
	apis.clear()
	for inst in instances:
		var api := ModAPI.new(main)
		api.mod_dir = str(inst.get_meta("mod_dir", ""))
		apis.append(api)
		if inst.has_method("_mod_ready"):
			inst.call("_mod_ready", api)

static func game_started() -> void:
	for msg in start_messages:
		GameState.send_message(str(msg[0]), str(msg[1]))
	for i in instances.size():
		if instances[i].has_method("_on_game_start"):
			instances[i].call("_on_game_start", apis[i] if i < apis.size() else null)

static func new_day(day: int) -> void:
	for inst in instances:
		if inst.has_method("_on_new_day"):
			inst.call("_on_new_day", day)

static func set_enabled(id: String, on: bool) -> void:
	var st := _load_state()
	st[id] = on
	var f := FileAccess.open(STATE_FILE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(st))
	for m in mods:
		if m.id == id:
			m.enabled = on

static func _load_state() -> Dictionary:
	if not FileAccess.file_exists(STATE_FILE):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(STATE_FILE))
	return d if typeof(d) == TYPE_DICTIONARY else {}

## Installs a mod from a .zip (downloaded or local): every file is extracted under user://mods/<id>/.
## The zip must contain a mod.json (at its root or inside one top folder). Returns "" or an error.
static func install_zip(zip_path: String) -> String:
	var z := ZIPReader.new()
	if z.open(zip_path) != OK:
		return "فایل zip باز نشد"
	var files := z.get_files()
	var root := ""
	var man_path := ""
	for f in files:
		if f.ends_with("mod.json") and f.count("/") <= 1:
			man_path = f
			root = f.substr(0, f.length() - "mod.json".length())
			break
	if man_path == "":
		z.close()
		return "داخل zip فایل mod.json پیدا نشد"
	var man = JSON.parse_string(z.read_file(man_path).get_string_from_utf8())
	if typeof(man) != TYPE_DICTIONARY or not man.has("id"):
		z.close()
		return "mod.json نامعتبر است"
	var id := str(man.id).validate_filename()
	var dest := USER_DIR + "/" + id
	DirAccess.make_dir_recursive_absolute(dest)
	for f in files:
		if not f.begins_with(root) or f.ends_with("/"):
			continue
		var rel := f.substr(root.length())
		if rel.contains(".."):
			continue
		var out := dest + "/" + rel
		DirAccess.make_dir_recursive_absolute(out.get_base_dir())
		var fh := FileAccess.open(out, FileAccess.WRITE)
		if fh:
			fh.store_buffer(z.read_file(f))
	z.close()
	set_enabled(id, true)
	return ""

static func summary() -> String:
	var on := 0
	for m in mods:
		if m.enabled:
			on += 1
	return GameState.fa_num(on) + " فعال از " + GameState.fa_num(mods.size())
