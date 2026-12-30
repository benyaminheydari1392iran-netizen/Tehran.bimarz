extends Node
## Global game state + save/load. Kept free of scene references so a future
## networking layer can serialize it (see network.gd).

signal money_changed(v)
signal message_received(msg)
signal toast(text)
signal stats_changed

const SAVE_PATH_GUEST := "user://tehran_save.json"
const ACCOUNTS_PATH := "user://accounts.json"
var account := ""              # "" = guest; otherwise local account name
var SAVE_PATH := SAVE_PATH_GUEST
const START_MONEY := 50000

var player_name := ""
var appearance := {
	"gender": "m", "skin": 1, "hair": "short", "hair_color": 0, "beard": "",
	"top": "tshirt", "shirt": "335599", "bottom": "jeans", "pants": "2a3550", "shoes": "sneakers",
}
var owned: Array = []          # wardrobe item ids the player owns
var hometown := "تهران"
var energy := 100.0
var thirst := 100.0
var money := START_MONEY
var day := 1
var minutes := 7.0 * 60.0     # time of day in game minutes
var hunger := 100.0
var health := 100.0
var has_license := false
var theory_passed := false
var school_paid := false
var phone_model := "basic"     # basic | smart
var sleep_spot := "bus"        # bus | hostel (hostel only valid for the night it was paid)
var hostel_paid_day := -1
var hostel_paid_until := -1     # v0.4: weekly rent at the inn (last night id covered)
var sim_credit := 10            # v0.4: text messages left on the SIM (phone shop sells top-ups)
var snap_rides := 0
var employment := {}       # v0.17 steady job: {job, sid, key, rank, xp, late, shifts, done_day, earned}
var jobs_done := 0          # v0.8 courier deliveries + shifts
var snap_earned := 0
var tutorial_step := 0
var tips_seen := {}
var messages: Array = []
var last_pos := Vector3.ZERO
var has_last_pos := false
var started := false
# v3: pockets, wallet, weapons, kitchen
var cash := 0                  # paper money in the wallet (gun seller and kiosks take cash only)
var inventory := {}            # item id -> count (Items.DEFS)
var held := ""                 # item id in the right hand ("" = empty hand)
var eat_in := ""               # v0.5: dish bought to eat inside (tray in hand until seated)
var ammo := {}                 # weapon id -> spare rounds
var mag := {}                  # weapon id -> rounds in the magazine
var wanted := 0                # police stars 0..3
var fridge := {"bread": 2, "water": 1, "cheese": 1}
var fridge_day := 1
var photos := 0
var console_best := 0
# v0.6 school life (School / Textbooks)
var age := 19                   # 6..18 = school age; 19 = adult (no school)
var grade := 0                  # 1..12 while a student
var track := ""                 # riazi | tajrobi | ensani (grade 10+)
var graduated := false
var marks := {}                 # subject -> {cont: [], exam1, exam2, retake}
var retake := []                # subjects failed in خرداد (شهریور retake)
var absences := 0
var attended := {}              # "day:period" -> true (lesson or exam done)
var school_year_start := 1
var books_given := false
var homework := {}              # subject -> game day it was set (v0.6)
var university := ""            # after the konkur (v0.6)
var konkur_rank := 0

# runtime only
var ui_blocking := false
var in_vehicle = null
var time_scale := 1.0          # game minutes per real second

const SKINS := [Color(0.82, 0.63, 0.50), Color(0.76, 0.56, 0.43), Color(0.68, 0.48, 0.35), Color(0.57, 0.39, 0.28), Color(0.45, 0.31, 0.22)]
const HAIR_COLORS := [Color(0.07, 0.055, 0.05), Color(0.22, 0.13, 0.08), Color(0.45, 0.30, 0.16), Color(0.55, 0.53, 0.5), Color(0.42, 0.12, 0.07)]
const HAIR_STYLES := ["کوتاه", "بلند", "کچل", "فرفری"]

func fa_digits(s: String) -> String:
	var out := ""
	for ch in s:
		var c := ch.unicode_at(0)
		if c >= 48 and c <= 57:
			out += char(0x06F0 + c - 48)
		else:
			out += ch
	return out

func fa_num(n: int) -> String:
	var neg := n < 0
	var s := str(abs(n))
	var g := ""
	var cnt := 0
	for i in range(s.length() - 1, -1, -1):
		g = s[i] + g
		cnt += 1
		if cnt % 3 == 0 and i > 0:
			g = "٬" + g
	return ("-" if neg else "") + fa_digits(g)

func fa_money(n: int) -> String:
	return fa_num(n) + " تومان"

func clock_text() -> String:
	var h := int(minutes / 60.0) % 24
	var m := int(minutes) % 60
	return fa_digits("%02d:%02d" % [h, m])

func add_money(v: int, reason := "") -> void:
	money += v
	money_changed.emit(money)
	if reason != "":
		toast.emit(("+" if v >= 0 else "") + fa_num(v) + " تومان  " + reason)

func can_pay(v: int) -> bool:
	return money >= v

func pay(v: int, reason := "") -> bool:
	if money < v:
		toast.emit("پول کافی نداری! موجودی: " + fa_money(money))
		return false
	add_money(-v, reason)
	return true

func pay_cash(v: int, reason := "") -> bool:
	if cash < v:
		toast.emit("پول نقد کافی نداری! نقد: " + fa_money(cash) + " — از عابربانک برداشت کن.")
		return false
	cash -= v
	money_changed.emit(money)
	if reason != "":
		toast.emit("-" + fa_num(v) + " تومان نقد  " + reason)
	return true

func give(id: String, n := 1) -> void:
	inventory[id] = int(inventory.get(id, 0)) + n
	stats_changed.emit()

func take(id: String, n := 1) -> bool:
	var c := int(inventory.get(id, 0))
	if c < n:
		return false
	if c - n <= 0:
		inventory.erase(id)
	else:
		inventory[id] = c - n
	stats_changed.emit()
	return true

func count(id: String) -> int:
	return int(inventory.get(id, 0))

func send_message(from: String, text: String) -> void:
	var m := {"from": from, "text": text, "day": day, "time": clock_text(), "read": false}
	messages.push_front(m)
	message_received.emit(m)

func unread_count() -> int:
	var c := 0
	for m in messages:
		if not m.read:
			c += 1
	return c

func eat(amount: float) -> void:
	hunger = clamp(hunger + amount, 0.0, 100.0)
	stats_changed.emit()

func reset_new_game() -> void:
	money = START_MONEY
	day = 1
	minutes = 7.0 * 60.0
	hunger = 100.0
	health = 100.0
	energy = 100.0
	thirst = 100.0
	owned = []
	has_license = false
	theory_passed = false
	school_paid = false
	phone_model = "basic"
	sleep_spot = "bus"
	hostel_paid_day = -1
	hostel_paid_until = -1
	sim_credit = 10
	snap_rides = 0
	jobs_done = 0
	employment = {}
	snap_earned = 0
	tutorial_step = 0
	tips_seen = {}
	messages = []
	has_last_pos = false
	started = true
	cash = 0
	inventory = {"phone": 1, "wallet": 1}
	held = ""
	ammo = {}
	mag = {}
	wanted = 0
	fridge = {"bread": 2, "water": 1, "cheese": 1}
	fridge_day = 1
	photos = 0
	console_best = 0
	age = 19
	grade = 0
	track = ""
	graduated = false
	marks = {}
	homework = {}
	university = ""
	konkur_rank = 0
	retake = []
	absences = 0
	attended = {}
	school_year_start = 1
	books_given = false

func to_dict() -> Dictionary:
	return {
		"v": 1, "name": player_name, "appearance": appearance, "money": money, "day": day,
		"minutes": minutes, "hunger": hunger, "health": health, "has_license": has_license,
		"theory_passed": theory_passed, "school_paid": school_paid, "phone_model": phone_model,
		"sleep_spot": sleep_spot, "hostel_paid_day": hostel_paid_day, "hostel_paid_until": hostel_paid_until, "sim_credit": sim_credit, "snap_rides": snap_rides, "jobs_done": jobs_done, "employment": employment,
		"snap_earned": snap_earned, "tutorial_step": tutorial_step, "tips_seen": tips_seen,
		"messages": messages, "pos": [last_pos.x, last_pos.y, last_pos.z],
		"owned": owned, "hometown": hometown, "energy": energy, "thirst": thirst,
		"cash": cash, "inventory": inventory, "held": held, "ammo": ammo, "mag": mag, "wanted": wanted,
		"fridge": fridge, "fridge_day": fridge_day, "photos": photos, "console_best": console_best,
		"age": age, "grade": grade, "track": track, "graduated": graduated, "marks": marks, "retake": retake, "homework": homework, "university": university, "konkur_rank": konkur_rank,
		"absences": absences, "attended": attended, "school_year_start": school_year_start, "books_given": books_given,
	}

func save_game() -> bool:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(to_dict()))
	f.close()
	return true

func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

func load_game() -> bool:
	if not has_save():
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return false
	var d = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(d) != TYPE_DICTIONARY:
		return false
	player_name = d.get("name", "بازیکن")
	var ap = d.get("appearance", appearance)
	appearance = Humanoid.normalize(ap if typeof(ap) == TYPE_DICTIONARY else appearance)
	owned = d.get("owned", [])
	hometown = str(d.get("hometown", "تهران"))
	energy = float(d.get("energy", 100.0))
	thirst = float(d.get("thirst", 100.0))
	money = int(d.get("money", START_MONEY))
	day = int(d.get("day", 1))
	minutes = float(d.get("minutes", 420.0))
	hunger = float(d.get("hunger", 100.0))
	health = float(d.get("health", 100.0))
	has_license = bool(d.get("has_license", false))
	theory_passed = bool(d.get("theory_passed", false))
	school_paid = bool(d.get("school_paid", false))
	phone_model = str(d.get("phone_model", "basic"))
	sleep_spot = str(d.get("sleep_spot", "bus"))
	hostel_paid_day = int(d.get("hostel_paid_day", -1))
	hostel_paid_until = int(d.get("hostel_paid_until", -1))
	sim_credit = int(d.get("sim_credit", 10))
	snap_rides = int(d.get("snap_rides", 0))
	jobs_done = int(d.get("jobs_done", 0))
	employment = d.get("employment", {})
	snap_earned = int(d.get("snap_earned", 0))
	tutorial_step = int(d.get("tutorial_step", 0))
	tips_seen = d.get("tips_seen", {})
	messages = d.get("messages", [])
	cash = int(d.get("cash", 0))
	inventory = _int_dict(d.get("inventory", {"phone": 1, "wallet": 1}))
	held = str(d.get("held", ""))
	ammo = _int_dict(d.get("ammo", {}))
	mag = _int_dict(d.get("mag", {}))
	wanted = int(d.get("wanted", 0))
	fridge = _int_dict(d.get("fridge", {"bread": 2, "water": 1}))
	fridge_day = int(d.get("fridge_day", day))
	photos = int(d.get("photos", 0))
	age = int(d.get("age", 19))
	grade = int(d.get("grade", 0))
	track = str(d.get("track", ""))
	graduated = bool(d.get("graduated", false))
	marks = d.get("marks", {})
	homework = d.get("homework", {})
	university = str(d.get("university", ""))
	konkur_rank = int(d.get("konkur_rank", 0))
	retake = d.get("retake", [])
	absences = int(d.get("absences", 0))
	attended = d.get("attended", {})
	school_year_start = int(d.get("school_year_start", 1))
	books_given = bool(d.get("books_given", false))
	console_best = int(d.get("console_best", 0))
	var p = d.get("pos", [0, 0, 0])
	last_pos = Vector3(p[0], p[1], p[2])
	has_last_pos = true
	started = true
	return true

func _int_dict(v) -> Dictionary:
	var o := {}
	if typeof(v) == TYPE_DICTIONARY:
		for k in v:
			o[str(k)] = int(v[k])
	return o

func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))


# ---------------------------------------------------------------- local accounts (online is not available yet)
func _accounts() -> Dictionary:
	if not FileAccess.file_exists(ACCOUNTS_PATH):
		return {}
	var f := FileAccess.open(ACCOUNTS_PATH, FileAccess.READ)
	var d = JSON.parse_string(f.get_as_text())
	f.close()
	return d if typeof(d) == TYPE_DICTIONARY else {}

func _hash(user: String, pw: String) -> String:
	return ("tbm:" + user + ":" + pw).sha256_text()

func register_account(user: String, pw: String) -> String:
	user = user.strip_edges()
	if user.length() < 2:
		return "نام کاربری باید حداقل ۲ حرف باشد."
	if pw.length() < 4:
		return "رمز عبور باید حداقل ۴ حرف باشد."
	var a := _accounts()
	if a.has(user):
		return "این نام کاربری قبلاً ساخته شده؛ وارد شو."
	a[user] = {"h": _hash(user, pw), "created": Time.get_datetime_string_from_system()}
	var f := FileAccess.open(ACCOUNTS_PATH, FileAccess.WRITE)
	if f == null:
		return "ذخیره حساب ممکن نشد."
	f.store_string(JSON.stringify(a))
	f.close()
	use_account(user)
	return ""

func login_account(user: String, pw: String) -> String:
	user = user.strip_edges()
	var a := _accounts()
	if not a.has(user):
		return "حسابی با این نام نیست. ثبت‌نام کن."
	if a[user].get("h", "") != _hash(user, pw):
		return "رمز عبور اشتباه است."
	use_account(user)
	return ""

func use_account(user: String) -> void:
	account = user
	if user == "":
		SAVE_PATH = SAVE_PATH_GUEST
	else:
		SAVE_PATH = "user://tehran_save_%s.json" % user.sha256_text().substr(0, 12)

func own(id: String) -> void:
	if id != "" and not id in owned:
		owned.append(id)


## v0.4: true when the inn bed is paid for this night (single night or weekly rent).
func has_room(night: int) -> bool:
	return hostel_paid_day == night or (hostel_paid_until >= night and hostel_paid_until >= 0)
