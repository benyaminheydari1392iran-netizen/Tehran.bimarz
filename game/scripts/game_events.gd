class_name GameEvents
extends RefCounted
## v0.9 events (رویدادها) — defined by mods in mod.json under "events" (see docs/MODDING.md).
## Shipped example: res://mods/event_yalda (شب یلدا). An event is active when ANY of its "when" rules
## matches and the game clock is inside "hours":
##
##   "events": [{
##     "id": "yalda", "name": "شب یلدا",
##     "when": {"real_dates": [[12, 20], [12, 22]],      // month/day range on the phone's calendar (Gregorian)
##              "game_year_day": [11],                    // days of the in-game school year (0..34)
##              "game_days": [5, 6],                      // absolute game days
##              "hours": [17, 3]},                        // from 17:00 to 03:00 (wraps midnight); omit = all day
##     "toast": "...", "message": ["from", "text"],      // once per event night
##     "home_model": "yalda_sofreh",                      // item GLB (res://assets/v3/items/<id>.glb) on the home table
##     "decor": {"lanterns": "#C8102E"},                  // string lights over the avenue in this colour
##     "menu": {"title": "...", "subtitle": "...", "prompt": "شب یلدا",
##              "actions": [
##                {"id": "fal", "name": "فال حافظ", "desc": "...", "button": "باز کن",
##                 "texts": ["...", "..."], "text_title": "فال حافظ", "ok": "...", "share_online": true},
##                {"id": "eat", "name": "...", "desc": "...", "button": "بخور", "once_per_night": true,
##                 "effects": {"hunger": 40, "thirst": 30, "energy": 15, "health": 0, "money": 0},
##                 "give": {"anar": 1}, "toast": "..."}]}
##   }]

static var events: Array = []          # merged from every enabled mod (ModLoader._apply)
static var _done_night := {}           # "<event id>:<action id>" -> game day (once_per_night)

static func add(ev: Dictionary, mod_id: String) -> void:
	if not ev.has("id"):
		return
	var e := ev.duplicate(true)
	e["mod"] = mod_id
	events.append(e)

static func _in_hours(hrs) -> bool:
	if typeof(hrs) != TYPE_ARRAY or hrs.size() != 2:
		return true
	var h: float = GameState.minutes / 60.0
	var a := float(hrs[0])
	var b := float(hrs[1])
	return (h >= a and h < b) if a <= b else (h >= a or h < b)

static func is_active(e: Dictionary, today := {}) -> bool:
	var w: Dictionary = e.get("when", {})
	if not _in_hours(w.get("hours", null)):
		return false
	var d: Dictionary = today if not today.is_empty() else Time.get_date_dict_from_system()
	var rd = w.get("real_dates", null)
	if typeof(rd) == TYPE_ARRAY and rd.size() == 2:
		var k := int(d.month) * 100 + int(d.day)
		var k0 := int(rd[0][0]) * 100 + int(rd[0][1])
		var k1 := int(rd[1][0]) * 100 + int(rd[1][1])
		if (k >= k0 and k <= k1) if k0 <= k1 else (k >= k0 or k <= k1):
			return true
	if School.year_day() in w.get("game_year_day", []):
		return true
	if GameState.day in w.get("game_days", []):
		return true
	return false

static func active() -> Array:
	var out := []
	for e in events:
		if is_active(e):
			out.append(e)
	return out

static func by_id(id: String) -> Dictionary:
	for e in events:
		if str(e.id) == id:
			return e
	return {}

## Menu rows for the event's home table (shape of hud.open_menu items).
static func menu_items(e: Dictionary) -> Array:
	var out := []
	for a in e.get("menu", {}).get("actions", []):
		var done: bool = bool(a.get("once_per_night", false)) and _done_night.get(str(e.id) + ":" + str(a.id), -1) == GameState.day
		out.append({"id": str(a.id), "name": str(a.get("name", a.id)), "price": 0,
			"desc": ("امشب انجام دادی" if done else str(a.get("desc", ""))), "button": str(a.get("button", "انجام بده"))})
	return out

## Runs one action; returns a dict {toast, text_title, text, ok, share} for the caller to show.
static func run_action(e: Dictionary, action_id: String) -> Dictionary:
	for a in e.get("menu", {}).get("actions", []):
		if str(a.id) != action_id:
			continue
		var key := str(e.id) + ":" + action_id
		if bool(a.get("once_per_night", false)):
			if _done_night.get(key, -1) == GameState.day:
				return {"toast": "امشب این کار را کرده‌ای."}
			_done_night[key] = GameState.day
		var fx: Dictionary = a.get("effects", {})
		GameState.hunger = clampf(GameState.hunger + float(fx.get("hunger", 0)), 0.0, 100.0)
		GameState.thirst = clampf(GameState.thirst + float(fx.get("thirst", 0)), 0.0, 100.0)
		GameState.energy = clampf(GameState.energy + float(fx.get("energy", 0)), 0.0, 100.0)
		GameState.health = clampf(GameState.health + float(fx.get("health", 0)), 0.0, 100.0)
		if int(fx.get("money", 0)) != 0:
			GameState.add_money(int(fx.money), str(e.get("name", "")))
		for gid in a.get("give", {}):
			GameState.give(str(gid), int(a.give[gid]))
		var res := {"toast": str(a.get("toast", ""))}
		var texts = a.get("texts", [])
		if typeof(texts) == TYPE_ARRAY and texts.size() > 0:
			res["text"] = str(texts[randi() % texts.size()])
			res["text_title"] = str(a.get("text_title", a.get("name", "")))
			res["ok"] = str(a.get("ok", "باشه"))
			res["share"] = bool(a.get("share_online", false))
		return res
	return {}
