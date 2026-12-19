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
	job = {}
	main.set_target(null)
	main.hud.set_objective("")

func tick(delta: float) -> void:
	if job.is_empty():
		return
	job.t = float(job.t) + delta
	var pp: Vector3 = main.player.vehicle.global_position if main.player.vehicle else main.player.global_position
	match str(job.kind):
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
