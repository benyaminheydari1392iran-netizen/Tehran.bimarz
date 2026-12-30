class_name Jobs
extends Node
## v0.8 jobs (phone → «کار»): food courier (پیک غذا) and shifts at the bakery / supermarket.
## Taxi work stays in the Snapp app (main._update_snap). One job at a time.

var main
var job := {}        # {kind, stage, pick, drop, from, deadline, pay, t}

const SHIFTS := {
	"bakery": {"name": "شاگرد نانوایی", "cat": "bakery", "hours": 2, "pay": 70000, "energy": 15, "desc": "خمیر چانه کن و نان بده دست مشتری؛ آخرش یک نان مجانی."},
	"super": {"name": "فروشندهٔ سوپرمارکت", "cat": "grocery", "hours": 3, "pay": 95000, "energy": 12, "desc": "قفسه‌ها را بچین و صندوق بایست."},
}

func active() -> bool:
	return not job.is_empty()

func status_text() -> String:
	if job.is_empty():
		return ""
	match str(job.kind):
		"courier":
			var left := int(maxf(0.0, float(job.deadline) - float(job.t)))
			return ("برو رستوران و سفارش را بگیر" if job.stage == "pick" else "سفارش را به مشتری برسان") + " — " + GameState.fa_num(left) + " ثانیه"
		"shift":
			return "برو سر کار: " + str(SHIFTS[job.shift].name)
		"work":
			return "سر شیفت در " + str(GameState.employment.get("title", ""))
	return ""

## Random sidewalk point in front of one of the small shops (never the given one).
func _door_point(cat := "", avoid: Vector3 = Vector3.INF) -> Variant:
	var pts := []
	for sh in main.city.small_shops:
		if cat != "" and str(sh.cat) != cat:
			continue
		var n: Node3D = sh.node
		var p: Vector3 = n.global_transform * Vector3(0, 0.2, 2.2)
		if avoid != Vector3.INF and p.distance_to(avoid) < 40.0:
			continue
		pts.append(p)
	if pts.is_empty():
		return null
	return pts[randi() % pts.size()]

func start_courier() -> void:
	if active():
		main.hud.show_toast("اول کار فعلی را تمام کن یا لغوش کن.")
		return
	var pick = _door_point("food")
	if pick == null:
		return
	var drop = _door_point("", pick)
	if drop == null:
		return
	var dist: float = (pick as Vector3).distance_to(main.player.global_position) + (pick as Vector3).distance_to(drop)
	job = {"kind": "courier", "stage": "pick", "pick": pick, "drop": drop, "t": 0.0,
		"deadline": 60.0 + dist / 3.0, "pay": int(round((12000 + dist * 110.0) / 1000.0)) * 1000}
	main.set_target(pick, Color(1.0, 0.55, 0.1))
	main.hud.show_toast("پیک غذا: برو رستوران (ستون نارنجی) و سفارش را بگیر.")

func start_shift(kind: String) -> void:
	if active():
		main.hud.show_toast("اول کار فعلی را تمام کن یا لغوش کن.")
		return
	var s: Dictionary = SHIFTS[kind]
	var p = main.nearest_shop(str(s.cat))
	if p == null:
		return
	job = {"kind": "shift", "shift": kind, "at": p, "t": 0.0}
	main.set_target(p, Color(0.3, 0.7, 1.0))
	main.hud.show_toast(str(s.name) + ": برو نزدیک‌ترین مغازه (ستون آبی).")

func cancel() -> void:
	var was_work: bool = job.get("kind", "") == "work"
	job = {}
	main.set_target(null)
	main.hud.set_objective("")
	if was_work and employed():
		_absent("شیفت را نیمه‌کاره ول کردی!")

func tick(delta: float) -> void:
	var pp: Vector3 = main.player.vehicle.global_position if main.player.vehicle else main.player.global_position
	if job.is_empty():
		if employed() and not GameState.ui_blocking:
			_career_tick(delta, pp)
		return
	job.t = float(job.t) + delta
	match str(job.kind):
		"work":
			_work_tick(delta, pp)
		"courier":
			main.hud.set_objective("پیک غذا: " + status_text())
			if float(job.t) > float(job.deadline):
				main.hud.show_toast("دیر شد! مشتری سفارش را لغو کرد.")
				cancel()
				return
			if job.stage == "pick" and pp.distance_to(job.pick) < 5.0:
				job.stage = "drop"
				main.set_target(job.drop, Color(1.0, 0.85, 0.1))
				main.hud.show_toast("سفارش را گرفتی (کیسهٔ غذا). برسانش به ستون زرد!")
			elif job.stage == "drop" and pp.distance_to(job.drop) < 5.0:
				var pay: int = job.pay
				var tip := 0
				if float(job.t) < float(job.deadline) * 0.6:
					tip = 5000
				GameState.add_money(pay + tip, "پیک غذا" + (" + انعام" if tip > 0 else ""))
				GameState.jobs_done += 1
				main.log_tx("پیک غذا  +" + GameState.fa_money(pay + tip))
				cancel()
				main.save_now(false)
		"shift":
			main.hud.set_objective(status_text())
			if pp.distance_to(job.at) < 6.0 and main.player.vehicle == null and not GameState.ui_blocking:
				var s: Dictionary = SHIFTS[job.shift]
				job.t = -1000.0
				main.hud.confirm(str(s.name) + "\n" + str(s.desc) + "\n" + GameState.fa_num(int(s.hours)) + " ساعت کار — مزد " + GameState.fa_money(int(s.pay)),
					"شروع کار", work_shift.bind(str(job.shift)), "نه", cancel)

func work_shift(kind: String) -> void:
	var s: Dictionary = SHIFTS[kind]
	if GameState.energy < float(s.energy) + 5.0:
		main.hud.show_toast("خیلی خسته‌ای؛ اول استراحت کن یا چیزی بخور.")
		cancel()
		return
	main.advance_minutes(float(s.hours) * 60.0)
	GameState.energy = maxf(0.0, GameState.energy - float(s.energy))
	GameState.add_money(int(s.pay), str(s.name))
	GameState.jobs_done += 1
	main.log_tx(str(s.name) + "  +" + GameState.fa_money(int(s.pay)))
	if kind == "bakery":
		GameState.give("bread")
		main.hud.show_toast("شیفت تمام شد. صاحب نانوایی یک نان سنگک داغ هم داد.")
	else:
		main.hud.show_toast("شیفت تمام شد. دستت درد نکنه!")
	cancel()
	main.save_now(false)

# ============================================================ v0.17 careers (steady jobs)
## A steady job is with ONE real shop in the city. Shops that need staff show a paper notice in the
## window («به یک نفر نیرو نیازمندیم»); talk to the shopkeeper to apply. Every day you must be at the
## shop at the shift's start (up to 15 min late is fine, up to 90 min counts as late, later = absent).
## At work you do the shift's tasks at stations inside the shop (stand in the ring until it fills),
## then the rest of the shift passes and you are paid. On-time shifts earn work points; ranks raise the
## wage (x1.0 / 1.25 / 1.5 / 2.0). Three lates/absences = fired.
const CAREERS := {
	"bakery": {"title": "شاگرد نانوایی", "sids": ["sangak", "barbari", "lavash"], "start": 6, "hours": 3, "pay": 90000,
		"ranks": ["شاگرد", "شاطر", "استادکار", "سرپرست نانوایی"], "perk": "bread",
		"tasks": [["back", "چانه زدن خمیر"], ["back2", "گذاشتن نان در تنور"], ["counter", "دادن نان به مشتری"]]},
	"pastry": {"title": "شاگرد قنادی", "sids": ["ghannadi", "shirini"], "start": 9, "hours": 4, "pay": 110000,
		"ranks": ["شاگرد", "قناد", "استاد قناد", "سرپرست کارگاه"],
		"tasks": [["back", "هم زدن خامه"], ["shelf", "چیدن شیرینی در ویترین"], ["counter", "بسته‌بندی برای مشتری"]]},
	"grocery": {"title": "فروشندهٔ سوپرمارکت", "sids": ["super", "labaniat", "sabzi", "mive", "morgh", "ajil"], "start": 8, "hours": 4, "pay": 120000,
		"ranks": ["فروشنده", "صندوق‌دار", "سرشیفت", "مدیر فروشگاه"],
		"tasks": [["shelf", "چیدن قفسهٔ چپ"], ["shelf2", "چیدن قفسهٔ راست"], ["door", "مرتب کردن جلوی مغازه"], ["counter", "ایستادن پشت صندوق"]]},
	"kebab": {"title": "شاگرد کبابی", "sids": ["kababi", "jegaraki", "dizi", "halim", "kalepaz"], "start": 12, "hours": 4, "pay": 120000,
		"ranks": ["شاگرد", "کباب‌پز", "سرآشپز", "شریک"], "perk": "koobideh",
		"tasks": [["back", "سیخ زدن گوشت"], ["back2", "کباب روی منقل"], ["counter", "سرو غذا"], ["door", "جمع کردن میزها"]]},
	"fastfood": {"title": "آشپز فست‌فود", "sids": ["pizza", "sandwich", "falafel"], "start": 17, "hours": 4, "pay": 115000,
		"ranks": ["کمک‌آشپز", "آشپز", "سرآشپز", "مدیر شعبه"], "perk": "sandwich",
		"tasks": [["back", "آماده کردن مواد"], ["back2", "پخت سفارش"], ["counter", "تحویل سفارش"]]},
	"cafe": {"title": "کافه‌چی", "sids": ["chaikhane", "bastani", "abmive", "cafe"], "start": 15, "hours": 4, "pay": 100000,
		"ranks": ["کافه‌چی", "باریستا", "سرشیفت", "مدیر کافه"],
		"tasks": [["back", "دم کردن چای و قهوه"], ["door", "بردن سفارش سر میز"], ["counter", "حساب کردن"]]},
	"pharmacy": {"title": "نسخه‌پیچ داروخانه", "sids": ["daru"], "start": 18, "hours": 4, "pay": 150000, "req_jobs": 3,
		"ranks": ["کمک نسخه‌پیچ", "نسخه‌پیچ", "مسئول فنی", "مدیر داروخانه"],
		"tasks": [["shelf", "پیدا کردن دارو در قفسه"], ["shelf2", "چیدن داروهای رسیده"], ["counter", "تحویل نسخه"]]},
	"tech": {"title": "فروشنده و تعمیرکار موبایل", "sids": ["mobile", "computer", "cafenet"], "start": 10, "hours": 4, "pay": 140000, "req_jobs": 2,
		"ranks": ["تازه‌کار", "تعمیرکار", "متخصص برد", "مدیر مغازه"],
		"tasks": [["back", "باز کردن گوشی خراب"], ["back2", "تعویض باتری و ال‌سی‌دی"], ["counter", "تحویل به مشتری"]]},
	"clothes": {"title": "فروشندهٔ پوشاک", "sids": ["pooshak", "kafsh", "khiati", "kif"], "start": 10, "hours": 5, "pay": 130000,
		"ranks": ["فروشنده", "فروشندهٔ ارشد", "سرپرست فروش", "مدیر بوتیک"],
		"tasks": [["shelf", "تا کردن لباس‌ها"], ["shelf2", "عوض کردن ویترین"], ["counter", "صندوق"]]},
	"books": {"title": "فروشندهٔ کتاب‌فروشی", "sids": ["ketab", "tahrir"], "start": 9, "hours": 4, "pay": 100000,
		"ranks": ["فروشنده", "کتاب‌دار", "مسئول خرید", "مدیر کتاب‌فروشی"],
		"tasks": [["shelf", "چیدن کتاب‌های تازه"], ["shelf2", "مرتب کردن قفسه"], ["counter", "صندوق"]]},
	"barber": {"title": "شاگرد آرایشگاه", "sids": ["barber", "salon"], "start": 11, "hours": 5, "pay": 130000,
		"ranks": ["شاگرد", "آرایشگر", "استادکار", "صاحب‌امتیاز"],
		"tasks": [["back", "شستن ابزار"], ["shelf", "جارو کردن"], ["counter", "اصلاح مشتری"]]},
	"goods": {"title": "فروشندهٔ مغازه", "sids": ["varzeshi", "toy", "electric", "abzar", "rang", "khanegi"], "start": 10, "hours": 5, "pay": 120000,
		"ranks": ["فروشنده", "فروشندهٔ ارشد", "انباردار", "مدیر فروشگاه"],
		"tasks": [["back", "باز کردن کارتن‌های جنس"], ["shelf", "چیدن جنس"], ["counter", "صندوق"]]},
	"jewel": {"title": "فروشندهٔ طلا و ساعت", "sids": ["tala", "eynak", "saat"], "start": 10, "hours": 5, "pay": 170000, "req_jobs": 5,
		"ranks": ["فروشنده", "کارشناس", "ارزیاب", "مدیر"],
		"tasks": [["shelf", "تمیز کردن ویترین"], ["back", "ثبت موجودی"], ["counter", "مشاوره به مشتری"]]},
	"flowers": {"title": "گل‌آرا", "sids": ["gol"], "start": 8, "hours": 4, "pay": 100000,
		"ranks": ["شاگرد", "گل‌آرا", "طراح گل", "صاحب مغازه"],
		"tasks": [["door", "آب دادن گل‌ها"], ["back", "درست کردن دسته‌گل"], ["counter", "تحویل سفارش"]]},
	"guard": {"title": "نگهبان شب بانک", "sids": ["bank"], "start": 22, "hours": 6, "pay": 160000, "req_health": 60,
		"ranks": ["نگهبان", "سرنگهبان", "مسئول حراست", "مدیر حراست"],
		"tasks": [["door", "بستن و چک کردن در"], ["back", "گشت در سالن"], ["counter", "ثبت ساعت در دفتر"]]},
}
const RANK_MULT := [1.0, 1.25, 1.5, 2.0]
const RANK_XP := [0, 40, 100, 200]
const MAX_LATE := 3

var hiring: Array = []        # small_shops entries that show the notice
var _signs := {}              # entry key -> notice node

static func career_for(sid: String) -> String:
	for k in CAREERS:
		if sid in CAREERS[k].sids:
			return k
	return ""

static func key_of(e: Dictionary) -> String:
	var p: Vector3 = (e.node as Node3D).global_position
	return "%d,%d" % [int(round(p.x)), int(round(p.z))]

func entry_by_key(k: String) -> Dictionary:
	for e in main.city.small_shops:
		if key_of(e) == k:
			return e
	return {}

## After the city is built: about half the shops whose trade has a career put up the notice.
func setup_hiring() -> void:
	hiring.clear()
	for e in main.city.small_shops:
		if career_for(str(e.id)) == "":
			continue
		var k := key_of(e)
		var hv := fposmod(sin(float(hash(k) % 100000) * 12.9898) * 43758.5453, 1.0)
		if hv < 0.55:
			hiring.append(e)
			_put_sign(e)

func _put_sign(e: Dictionary) -> void:
	var n: Node3D = e.node
	var w: float = float(e.get("w", 6.0))
	var sg := Node3D.new()
	sg.name = "HiringNotice"
	sg.set_meta("dynamic", true)
	sg.position = Vector3(minf(w - 1.0, 7.0) / 2.0 - 1.0, 1.6, 0.22)
	n.add_child(sg)
	Mat.box(sg, Vector3(0.9, 0.6, 0.012), Vector3.ZERO, Mat.col(Color(0.98, 0.97, 0.92), 0.9))
	Mat.box(sg, Vector3(0.9, 0.08, 0.014), Vector3(0, 0.26, 0.001), Mat.col(Color(0.8, 0.1, 0.1), 0.6))
	var lb := Mat.label3d(sg, "به یک نفر نیرو\nنیازمندیم", Vector3(0, -0.04, 0.012), 15, Color(0.7, 0.06, 0.06), 0, 0)
	lb.visibility_range_end = 25.0
	_signs[key_of(e)] = sg

func employed() -> bool:
	return not GameState.employment.is_empty()

func career() -> Dictionary:
	return CAREERS.get(str(GameState.employment.get("job", "")), {})

func wage() -> int:
	var c := career()
	if c.is_empty():
		return 0
	return int(round(float(c.pay) * RANK_MULT[int(GameState.employment.get("rank", 0))] / 1000.0)) * 1000

func rank_name() -> String:
	var c := career()
	return "" if c.is_empty() else str(c.ranks[int(GameState.employment.get("rank", 0))])

func shift_text(c: Dictionary) -> String:
	var a := int(c.start)
	var b := (a + int(c.hours)) % 24
	return "هر روز ساعت " + GameState.fa_num(a) + " تا " + GameState.fa_num(b)

## Entry of the shop with this id nearest to the player (the one being talked to).
func entry_near(sid: String) -> Dictionary:
	var best := {}
	var bd := 1e9
	for e in main.city.small_shops:
		if str(e.id) != sid:
			continue
		var d := (e.node as Node3D).global_position.distance_to(main.player.global_position)
		if d < bd:
			bd = d
			best = e
	return best

func is_hiring(e: Dictionary) -> bool:
	return e in hiring

func works_at(e: Dictionary) -> bool:
	return employed() and not e.is_empty() and str(GameState.employment.get("key", "")) == key_of(e)

func offer_text(e: Dictionary) -> String:
	var c: Dictionary = CAREERS[career_for(str(e.id))]
	var t := str(e.title) + " نیرو می‌خواهد: «" + str(c.title) + "»\n"
	t += shift_text(c) + " — روزی " + GameState.fa_money(int(c.pay)) + "\n"
	t += "رتبه‌ها: " + " ← ".join(c.ranks)
	var req := requirement_problem(c)
	if req != "":
		t += "\n⚠ " + req
	return t

static func requirement_problem_static(c: Dictionary) -> String:
	if GameState.jobs_done < int(c.get("req_jobs", 0)) or GameState.health < float(c.get("req_health", 0)):
		return "req"
	return ""

func requirement_problem(c: Dictionary) -> String:
	if GameState.jobs_done < int(c.get("req_jobs", 0)):
		return "سابقهٔ کار لازم است: حداقل " + GameState.fa_num(int(c.req_jobs)) + " کار انجام‌شده (الان " + GameState.fa_num(GameState.jobs_done) + ")."
	if GameState.health < float(c.get("req_health", 0)):
		return "سلامتت باید بالای " + GameState.fa_num(int(c.req_health)) + " باشد."
	return ""

## Talking to a shopkeeper: true when a job dialog took over (hiring notice or your own workplace).
func shop_dialog(sid: String, open_shop: Callable) -> bool:
	var e := entry_near(sid)
	if e.is_empty():
		return false
	if works_at(e):
		if job.get("kind", "") == "work":
			return false
		main.hud.confirm("اینجا محل کار توست (" + rank_name() + ").\n" + shift_text(career()) + " — روزی " + GameState.fa_money(wage()),
			"خرید", open_shop, "")
		return true
	if not is_hiring(e):
		return false
	main.hud.confirm(offer_text(e), "درخواست کار", apply.bind(e), "فقط خرید", open_shop)
	return true

func apply(e: Dictionary) -> void:
	var ck := career_for(str(e.id))
	var c: Dictionary = CAREERS[ck]
	if employed():
		main.hud.show_toast("الان جای دیگری کار می‌کنی. اول از گوشی ← «کار» استعفا بده.")
		return
	var prob := requirement_problem(c)
	if prob != "":
		main.hud.show_toast("صاحب مغازه: «فعلاً نه. " + prob + "»")
		return
	GameState.employment = {"job": ck, "sid": str(e.id), "key": key_of(e), "title": str(e.title), "rank": 0, "xp": 0,
		"late": 0, "shifts": 0, "done_day": -1, "earned": 0, "hired_day": GameState.day}
	if GameState.minutes > float(c.start) * 60.0 + 15.0:
		GameState.employment.done_day = GameState.day     # too late for today's shift: start tomorrow
	hiring.erase(e)
	if _signs.has(key_of(e)):
		(_signs[key_of(e)] as Node3D).queue_free()
		_signs.erase(key_of(e))
	GameState.send_message(str(e.title), "خوش اومدی! " + shift_text(c) + " اینجا باش. دیر نکنی‌ها؛ سه بار دیر کنی باید بری.")
	main.hud.show_toast("استخدام شدی: " + str(c.title) + " در " + str(e.title))
	main.save_now(false)

func quit_job() -> void:
	if not employed():
		return
	GameState.send_message(str(GameState.employment.get("title", "")), "حلالمون کن. هر وقت خواستی برگرد.")
	GameState.employment = {}
	if job.get("kind", "") == "work":
		cancel()
	main.set_target(null)
	main.hud.set_objective("")
	main.save_now(false)

func _wraps(c: Dictionary) -> bool:
	return int(c.start) + int(c.hours) > 24

## Minutes since today's shift start (negative before it).
func _since_start(c: Dictionary) -> float:
	return GameState.minutes - float(c.start) * 60.0

func workplace_pos() -> Variant:
	var e := entry_by_key(str(GameState.employment.get("key", "")))
	if e.is_empty():
		return null
	return (e.node as Node3D).global_transform * Vector3(0, 0.2, -1.2)

func _station(e: Dictionary, s: String) -> Vector3:
	var w: float = float(e.get("w", 6.0))
	var dp: float = float(e.get("depth", 6.0))
	var cp: Vector3 = e.get("cpos", Vector3(0, 0, -dp + 1.9))
	var l := Vector3.ZERO
	match s:
		"counter": l = cp + Vector3(0, 0, 1.0)
		"back": l = Vector3(-w / 2.0 + 1.1, 0, -dp + 1.1)
		"back2": l = Vector3(-w / 2.0 + 1.1, 0, -dp * 0.55)
		"shelf": l = Vector3(-w / 2.0 + 1.0, 0, -dp * 0.35)
		"shelf2": l = Vector3(w / 2.0 - 1.0, 0, -dp * 0.4)
		_: l = Vector3(0.4, 0, -1.0)
	return (e.node as Node3D).global_transform * (l + Vector3(0, 0.1, 0))

var _remind_day := -1

## Called every frame from tick() while employed and not already working.
func _career_tick(_delta: float, pp: Vector3) -> void:
	var c := career()
	if c.is_empty():
		GameState.employment = {}
		return
	var emp: Dictionary = GameState.employment
	if int(emp.done_day) == GameState.day:
		return
	var since := _since_start(c)
	var wp = workplace_pos()
	if wp == null:
		return
	if since > 90.0:
		_absent("امروز سر کار نیامدی!")
		return
	if since >= -60.0:
		if _remind_day != GameState.day:
			_remind_day = GameState.day
			main.set_target(wp, Color(0.3, 0.7, 1.0))
			main.hud.show_toast("شیفت «" + str(c.title) + "» ساعت " + GameState.fa_num(int(c.start)) + " شروع می‌شود — برو سر کار (ستون آبی).")
		var left := int(-since)
		main.hud.set_objective(("شیفت تا " + GameState.fa_num(left) + " دقیقهٔ دیگر" if left > 0 else "دیر کردی! زود برو سر کار") + " — " + str(emp.title))
		if main.player.vehicle == null and pp.distance_to(wp) < 2.6:
			begin_work(since > 15.0)

func _absent(why: String) -> void:
	var emp: Dictionary = GameState.employment
	emp.done_day = GameState.day
	emp.late = int(emp.late) + 1
	main.set_target(null)
	main.hud.set_objective("")
	if int(emp.late) >= MAX_LATE:
		GameState.send_message(str(emp.title), why + " این سومین بار بود؛ متأسفم، دیگر لازم نیست بیایی.")
		main.hud.show_toast("اخراج شدی از " + str(emp.title) + ".")
		GameState.employment = {}
	else:
		GameState.send_message(str(emp.title), why + " اخطار " + GameState.fa_num(int(emp.late)) + " از " + GameState.fa_num(MAX_LATE) + ".")
		main.hud.show_toast(why + " (اخطار " + GameState.fa_num(int(emp.late)) + " از " + GameState.fa_num(MAX_LATE) + ")")
	main.save_now(false)

func begin_work(late: bool) -> void:
	var c := career()
	var e := entry_by_key(str(GameState.employment.get("key", "")))
	if c.is_empty() or e.is_empty():
		return
	if GameState.energy < 12.0:
		main.hud.show_toast("خیلی خسته‌ای؛ یک چیزی بخور یا استراحت کن، بعد بیا سر کار.")
		return
	var pts := []
	for t in c.tasks:
		pts.append([_station(e, str(t[0])), str(t[1])])
	job = {"kind": "work", "tasks": pts, "i": 0, "hold": 0.0, "late": late, "t": 0.0, "m0": GameState.minutes}
	if late:
		main.hud.show_toast("دیر رسیدی؛ صاحب‌کار اخم کرد. (دیرکرد ثبت شد)")
	else:
		main.hud.show_toast("سر وقت رسیدی. کارها را یکی‌یکی انجام بده (ستون سبز).")
	main.set_target(pts[0][0], Color(0.2, 1.0, 0.4))

const TASK_SECS := 2.5

func _work_tick(delta: float, pp: Vector3) -> void:
	var tasks: Array = job.tasks
	var i := int(job.i)
	var p: Vector3 = tasks[i][0]
	var flat := Vector2(pp.x - p.x, pp.z - p.z).length()
	if flat < 1.3 and main.player.vehicle == null:
		job.hold = float(job.hold) + delta
	var pct := int(clampf(float(job.hold) / TASK_SECS, 0.0, 1.0) * 100.0)
	main.hud.set_objective("سر کار (" + GameState.fa_num(i + 1) + "/" + GameState.fa_num(tasks.size()) + "): " + str(tasks[i][1]) + (" — " + GameState.fa_num(pct) + "٪" if pct > 0 else " — برو داخل حلقهٔ سبز"))
	if float(job.hold) >= TASK_SECS:
		job.i = i + 1
		job.hold = 0.0
		if int(job.i) >= tasks.size():
			_finish_work()
		else:
			main.set_target(tasks[int(job.i)][0], Color(0.2, 1.0, 0.4))

func _finish_work() -> void:
	var c := career()
	var emp: Dictionary = GameState.employment
	var late: bool = job.late
	job = {}
	main.set_target(null)
	main.hud.set_objective("")
	var elapsed := GameState.minutes - float(c.start) * 60.0
	var rest := maxf(30.0, float(c.hours) * 60.0 - maxf(0.0, elapsed))
	main.advance_minutes(rest)
	GameState.energy = maxf(0.0, GameState.energy - float(c.hours) * 4.0)
	var pay := wage()
	if late:
		pay = int(round(pay * 0.85 / 1000.0)) * 1000
	GameState.add_money(pay, str(c.title))
	main.log_tx(str(c.title) + "  +" + GameState.fa_money(pay))
	emp.done_day = GameState.day if not _wraps(c) else GameState.day - (1 if GameState.minutes < float(c.start) * 60.0 else 0)
	emp.shifts = int(emp.shifts) + 1
	emp.earned = int(emp.earned) + pay
	GameState.jobs_done += 1
	var msg := "شیفت تمام شد: " + GameState.fa_money(pay)
	if late:
		emp.late = int(emp.late) + 1
		msg += " (۱۵٪ کسر برای دیرکرد)"
	else:
		emp.xp = int(emp.xp) + 10
	if c.has("perk"):
		GameState.give(str(c.perk))
		msg += " + غذا/نان مجانی"
	main.hud.show_toast(msg)
	var r := int(emp.rank)
	if r < 3 and int(emp.xp) >= RANK_XP[r + 1]:
		emp.rank = r + 1
		GameState.send_message(str(emp.title), "دستت درد نکنه! از امروز «" + str(c.ranks[r + 1]) + "» هستی و حقوقت شد روزی " + GameState.fa_money(wage()) + ".")
		main.hud.show_toast("ترفیع! رتبهٔ جدید: " + str(c.ranks[r + 1]))
	if int(emp.late) >= MAX_LATE:
		GameState.send_message(str(emp.title), "سه بار دیر کردی؛ متأسفم، دیگر لازم نیست بیایی.")
		GameState.employment = {}
	main.save_now(false)
