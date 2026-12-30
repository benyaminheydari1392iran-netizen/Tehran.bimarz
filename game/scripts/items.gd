class_name Items
extends RefCounted
## Every carryable thing: food, drinks, phone, wallet, weapons. An item is held in the right
## hand as a real 3D object (GLB from res://assets/v3/items/<id>.glb when present, otherwise
## the placeholder built here). Meshes face +Z (barrels/fronts forward), +Y up.

# id: name, kind (food|drink|phone|wallet|weapon|ammo), food, drink, energy, price, hold pose
const DEFS := {
	"bread":   {"name": "نان سنگک", "kind": "food", "food": 18, "price": 4000, "pose": "hold"},
	"toast":   {"name": "نان تست داغ", "kind": "food", "food": 26, "energy": 4, "price": 0, "pose": "hold"},
	"cheese":  {"name": "نان و پنیر", "kind": "food", "food": 28, "price": 12000, "pose": "hold"},
	"puff":    {"name": "پفک", "kind": "food", "food": 8, "price": 6000, "pose": "hold"},
	"kaik":    {"name": "کیک یزدی", "kind": "food", "food": 14, "energy": 3, "price": 5000, "pose": "hold"},
	"beans":   {"name": "کنسرو لوبیا", "kind": "food", "food": 35, "price": 15000, "pose": "hold"},
	"falafel": {"name": "ساندویچ فلافل", "kind": "food", "food": 35, "price": 12000, "pose": "hold"},
	"chips":   {"name": "چیپس", "kind": "food", "food": 10, "price": 7000, "pose": "hold"},
	"apple":   {"name": "سیب", "kind": "food", "food": 10, "drink": 5, "price": 3000, "pose": "hold"},
	"water":   {"name": "آب معدنی", "kind": "drink", "food": 2, "drink": 45, "price": 3000, "pose": "hold"},
	"milk":    {"name": "شیر", "kind": "drink", "food": 12, "drink": 20, "price": 7000, "pose": "hold"},
	"juice":   {"name": "آب‌میوه", "kind": "drink", "food": 6, "drink": 35, "price": 9000, "pose": "hold"},
	"doogh":   {"name": "دوغ", "kind": "drink", "food": 6, "drink": 40, "price": 5000, "pose": "hold"},
	"medkit":  {"name": "جعبه کمک‌های اولیه", "kind": "med", "heal": 40, "price": 15000, "pose": "hold"},
	"painkiller": {"name": "قرص مسکن", "kind": "med", "heal": 15, "energy": 5, "price": 4000, "pose": "hold"},
	# v0.5 eat-in dishes (restaurants serve them on a tray; sit at a table to eat)
	"koobideh": {"name": "چلوکباب کوبیده", "kind": "food", "food": 75, "price": 35000, "pose": "hold", "dish": "plate"},
	"joojeh":  {"name": "جوجه‌کباب", "kind": "food", "food": 70, "price": 32000, "pose": "hold", "dish": "plate"},
	"barg":    {"name": "چلوکباب برگ", "kind": "food", "food": 85, "price": 58000, "pose": "hold", "dish": "plate"},
	"ghormeh": {"name": "قورمه‌سبزی", "kind": "food", "food": 65, "price": 28000, "pose": "hold", "dish": "plate"},
	"jegar":   {"name": "جگر سیخی", "kind": "food", "food": 55, "price": 28000, "pose": "hold", "dish": "skewer"},
	"del":     {"name": "دل و قلوه", "kind": "food", "food": 55, "price": 30000, "pose": "hold", "dish": "skewer"},
	"samosa":  {"name": "سمبوسه", "kind": "food", "food": 25, "price": 9000, "pose": "hold", "dish": "wrap"},
	"pizza":   {"name": "پیتزا مخلوط", "kind": "food", "food": 70, "price": 45000, "pose": "hold", "dish": "pizza"},
	"pizza_m": {"name": "پیتزا قارچ و گوشت", "kind": "food", "food": 75, "price": 52000, "pose": "hold", "dish": "pizza"},
	"sandwich": {"name": "ساندویچ بندری", "kind": "food", "food": 40, "price": 14000, "pose": "hold", "dish": "wrap"},
	"sosis":   {"name": "ساندویچ سوسیس", "kind": "food", "food": 38, "price": 13000, "pose": "hold", "dish": "wrap"},
	"dizi":    {"name": "دیزی سنگی", "kind": "food", "food": 80, "price": 38000, "pose": "hold", "dish": "bowl"},
	"halim":   {"name": "حلیم", "kind": "food", "food": 45, "price": 18000, "pose": "hold", "dish": "bowl"},
	"adasi":   {"name": "عدسی", "kind": "food", "food": 35, "price": 12000, "pose": "hold", "dish": "bowl"},
	"ghalyan_food": {"name": "نان و پنیر و سبزی", "kind": "food", "food": 28, "price": 10000, "pose": "hold", "dish": "plate"},
	"bastani": {"name": "بستنی سنتی", "kind": "food", "food": 15, "drink": 15, "price": 15000, "pose": "hold", "dish": "cup"},
	"faloodeh": {"name": "فالوده", "kind": "food", "food": 10, "drink": 25, "price": 14000, "pose": "hold", "dish": "cup"},
	"shirini": {"name": "جعبه شیرینی", "kind": "food", "food": 25, "energy": 10, "price": 45000, "pose": "hold"},
	"ajil":    {"name": "آجیل مخلوط", "kind": "food", "food": 20, "energy": 5, "price": 25000, "pose": "hold"},
	"vitamin": {"name": "قرص ویتامین", "kind": "med", "heal": 5, "energy": 20, "price": 9000, "pose": "hold"},
	# v0.5 bazaar goods: sweets eat like food; carpet/copper/china/fabric/saffron are goods you keep
	"gaz":     {"name": "گز اصفهان", "kind": "food", "food": 18, "energy": 12, "price": 30000, "pose": "hold"},
	"sohan":   {"name": "سوهان قم", "kind": "food", "food": 20, "energy": 10, "price": 28000, "pose": "hold"},
	"khorma":  {"name": "خرمای مضافتی", "kind": "food", "food": 15, "energy": 8, "price": 12000, "pose": "hold"},
	"nabat":   {"name": "نبات زعفرانی", "kind": "food", "food": 4, "drink": 6, "energy": 15, "price": 9000, "pose": "hold"},
	"saffron": {"name": "زعفران (یک مثقال)", "kind": "goods", "price": 60000, "pose": "hold"},
	"carpet":  {"name": "فرش دستباف", "kind": "goods", "price": 950000, "pose": "hold"},
	"copper":  {"name": "دیزی‌پز مسی", "kind": "goods", "price": 120000, "pose": "hold"},
	"china":   {"name": "سرویس چینی گل‌سرخی", "kind": "goods", "price": 180000, "pose": "hold"},
	"fabric":  {"name": "طاقهٔ پارچهٔ ترمه", "kind": "goods", "price": 90000, "pose": "hold"},
	"hendevane": {"name": "هندوانه", "kind": "food", "food": 30, "drink": 40, "price": 35000, "pose": "hold"},
	"anar":    {"name": "انار", "kind": "food", "food": 15, "drink": 10, "price": 12000, "pose": "hold"},
	# v0.7 new shops
	"mahi":    {"name": "ماهی سرخ‌کرده", "kind": "food", "food": 75, "price": 48000, "pose": "hold", "dish": "plate"},
	"meygoo":  {"name": "میگو سوخاری", "kind": "food", "food": 60, "price": 55000, "pose": "hold", "dish": "plate"},
	"kotob":   {"name": "کتاب کمک‌درسی", "kind": "goods", "price": 45000, "pose": "hold"},
	"daftar":  {"name": "دفتر و خودکار", "kind": "goods", "price": 15000, "pose": "hold"},
	"divan":   {"name": "دیوان حافظ", "kind": "goods", "price": 60000, "pose": "hold"},
	"roman":   {"name": "رمان", "kind": "goods", "price": 35000, "pose": "hold"},
	"jamedadi": {"name": "جامدادی", "kind": "goods", "price": 20000, "pose": "hold"},
	"majale":  {"name": "مجلهٔ جدول", "kind": "goods", "price": 8000, "pose": "hold"},
	"gol":     {"name": "دسته‌گل", "kind": "goods", "price": 40000, "pose": "hold"},
	"seke":    {"name": "ربع سکه", "kind": "goods", "price": 420000, "pose": "hold"},
	"eynak":   {"name": "عینک آفتابی", "kind": "goods", "price": 120000, "pose": "hold"},
	"eynak_t": {"name": "عینک طبی", "kind": "goods", "price": 200000, "pose": "hold"},
	"katani":  {"name": "کفش کتانی دو", "kind": "goods", "price": 250000, "pose": "hold"},
	"toop":    {"name": "توپ فوتبال", "kind": "goods", "price": 60000, "pose": "hold"},
	"aroosak": {"name": "عروسک", "kind": "goods", "price": 40000, "pose": "hold"},
	"mashin":  {"name": "ماشین کنترلی", "kind": "goods", "price": 90000, "pose": "hold"},
	"powerbank": {"name": "پاوربانک", "kind": "goods", "price": 80000, "pose": "hold"},
	"lamp":    {"name": "لامپ ال‌ای‌دی", "kind": "goods", "price": 12000, "pose": "hold"},
	"tea":     {"name": "چای داغ", "kind": "drink", "drink": 30, "energy": 12, "price": 0, "pose": "hold"},
	"phone":   {"name": "گوشی", "kind": "phone", "price": 0, "pose": "phone"},
	"wallet":  {"name": "کیف پول", "kind": "wallet", "price": 0, "pose": "wallet"},
	"pistol":  {"name": "کلت کمری", "kind": "weapon", "price": 450000, "pose": "hold"},
	"smg":     {"name": "مسلسل دستی", "kind": "weapon", "price": 1200000, "pose": "hold"},
	"revolver": {"name": "هفت‌تیر", "kind": "weapon", "price": 650000, "pose": "hold"},
	"shotgun": {"name": "شاتگان ساچمه‌ای", "kind": "weapon", "price": 1500000, "pose": "hold"},
	"rifle":   {"name": "تفنگ سهند-۴۷", "kind": "weapon", "price": 2400000, "pose": "hold"},
	"bat":     {"name": "چوب بیسبال", "kind": "weapon", "price": 90000, "pose": "hold"},
	"knuckles": {"name": "پنجه بوکس", "kind": "weapon", "price": 40000, "pose": "hold"},
	"ammo_pistol": {"name": "جعبه فشنگ کلت (۲۴ تیر)", "kind": "ammo", "price": 60000, "ammo_for": "pistol", "amount": 24},
	"ammo_smg":    {"name": "جعبه فشنگ مسلسل (۶۰ تیر)", "kind": "ammo", "price": 140000, "ammo_for": "smg", "amount": 60},
	"ammo_revolver": {"name": "فشنگ هفت‌تیر (۱۸ تیر)", "kind": "ammo", "price": 70000, "ammo_for": "revolver", "amount": 18},
	"ammo_shotgun": {"name": "ساچمه (۱۶ تیر)", "kind": "ammo", "price": 90000, "ammo_for": "shotgun", "amount": 16},
	"ammo_rifle": {"name": "فشنگ تفنگ (۶۰ تیر)", "kind": "ammo", "price": 220000, "ammo_for": "rifle", "amount": 60},
}

static func def(id: String) -> Dictionary:
	if DEFS.has(id):
		return DEFS[id]
	return ModLoader.extra_items.get(id, {})      # v0.6: items added by mods

static func name_fa(id: String) -> String:
	return str(def(id).get("name", id))

static func is_consumable(id: String) -> bool:
	return def(id).get("kind", "") in ["food", "drink", "med"]

## GLB file names used by the asset agents for each item id (first found wins).
const GLB_NAMES := {"pistol": ["weapon_pistol"], "smg": ["weapon_smg"], "revolver": ["weapon_revolver"],
	"shotgun": ["weapon_shotgun"], "rifle": ["weapon_rifle_ak"], "bat": ["weapon_bat"], "knuckles": ["weapon_knuckles"],
	"phone": ["phone_mid", "phone_smart", "phone"], "wallet": ["wallet"],
	"bread": ["food_sangak"], "toast": ["toast_slice"], "apple": ["food_apple"], "doogh": ["food_doogh"],
	"juice": ["food_juice_box"], "chips": ["food_chips_bag"], "water": ["food_water_bottle"], "tea": ["food_tea_glass"],
	"cheese": ["food_cheese"], "falafel": ["food_sandwich"],
	"sandwich": ["food_sandwich"], "sosis": ["food_sandwich"], "samosa": ["food_sandwich"], "pizza": ["food_pizza_slice"], "pizza_m": ["food_pizza_slice"],
	"koobideh": ["food_kebab_plate"], "joojeh": ["food_kebab_plate"], "barg": ["food_kebab_plate"], "jegar": ["food_kebab_plate"], "del": ["food_kebab_plate"],
	"bastani": ["food_ice_cream"], "hendevane": ["food_watermelon_slice"], "milk": ["food_juice_box"]}

static func is_gun(id: String) -> bool:
	return id in ["pistol", "smg", "revolver", "shotgun", "rifle"]

## Hold transform of the item relative to the hand, in the character's space
## (+Z forward, +Y up, -X right). [offset, basis]. Items follow the Godot convention
## "front = -Z", so guns get a half turn to point the barrel along the character's +Z.
static func hold_xform(id: String) -> Array:
	match id:
		"phone":
			return [Vector3(0.02, 0.03, 0.03), Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -0.5)]
		"wallet":
			return [Vector3(0.02, 0.02, 0.03), Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -0.9)]
		"pistol", "smg", "revolver", "shotgun", "rifle":
			return [Vector3(0.0, 0.0, 0.02), Basis(Vector3.UP, PI)]
		"bat":
			return [Vector3(0.0, 0.0, 0.0), Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, 0.5)]
		"knuckles":
			return [Vector3(0.0, 0.0, 0.03), Basis(Vector3.UP, PI)]
		"tea", "water", "milk", "juice", "doogh":
			return [Vector3(0.0, 0.04, 0.04), Basis()]
	return [Vector3(0.0, 0.03, 0.05), Basis()]

## Builds the 3D object for an item. Named parts (screen, flap, mag, muzzle, grip) match the
## GLB node names so animation code works on both.
static func make(id: String) -> Node3D:
	var g: Node3D = null
	for gn in GLB_NAMES.get(id, []) + [id]:
		g = AssetHook.instance("item", gn)
		if g:
			break
	if g:
		g.name = "Item_" + id
		g.set_meta("item", id)
		return g
	var root := Node3D.new()
	root.name = "Item_" + id
	root.set_meta("item", id)
	var n := root
	if Items.is_gun(id) or id in ["bat", "knuckles"]:
		n = Node3D.new()
		n.name = "body"
		n.rotation.y = PI      # placeholder built barrel +Z, turned to the GLB convention (-Z)
		root.add_child(n)
	if ItemModels.build(id, n):
		return root
	var mid := id
	if id == "revolver": mid = "pistol"
	if id in ["shotgun", "rifle"]: mid = "smg"
	match mid:
		"bread":
			var b := Mat.box(n, Vector3(0.24, 0.025, 0.14), Vector3(0, 0, 0.05), Mat.col(Color(0.78, 0.55, 0.3), 0.9))
			b.rotation.z = 0.1
			for i in 4:
				Mat.sphere(n, 0.012, Vector3(-0.08 + i * 0.05, 0.014, 0.05), Mat.col(Color(0.35, 0.25, 0.15), 0.9), Vector3(1, 0.5, 1), 6)
		"toast":
			Mat.box(n, Vector3(0.11, 0.11, 0.015), Vector3(0, 0.03, 0.04), Mat.col(Color(0.72, 0.42, 0.16), 0.85))
			Mat.box(n, Vector3(0.09, 0.09, 0.017), Vector3(0, 0.03, 0.04), Mat.col(Color(0.88, 0.62, 0.3), 0.85))
		"cheese", "falafel":
			Mat.box(n, Vector3(0.2, 0.05, 0.08), Vector3(0, 0, 0.04), Mat.col(Color(0.86, 0.68, 0.42), 0.9))
			Mat.box(n, Vector3(0.18, 0.02, 0.09), Vector3(0, 0.02, 0.04), Mat.col(Color(0.95, 0.93, 0.85) if id == "cheese" else Color(0.45, 0.55, 0.2), 0.8))
		"puff":
			Mat.box(n, Vector3(0.12, 0.18, 0.05), Vector3(0, 0.05, 0.04), Mat.col(Color(0.95, 0.55, 0.1), 0.5))
			Mat.label3d(n, "پفک", Vector3(0, 0.06, 0.066), 10, Color.WHITE, 0, 2)
		"beans":
			Mat.cyl(n, 0.04, 0.04, 0.1, Vector3(0, 0.04, 0.04), Mat.col(Color(0.7, 0.72, 0.75), 0.3, 0.8))
			Mat.cyl(n, 0.041, 0.041, 0.06, Vector3(0, 0.04, 0.04), Mat.col(Color(0.75, 0.2, 0.1), 0.6))
		"apple":
			Mat.sphere(n, 0.04, Vector3(0, 0.03, 0.04), Mat.col(Color(0.75, 0.1, 0.1), 0.4), Vector3.ONE, 10)
		"water", "milk", "juice", "doogh":
			var c: Color = {"water": Color(0.6, 0.8, 1.0, 0.7), "milk": Color(0.97, 0.97, 0.95), "juice": Color(0.95, 0.55, 0.1), "doogh": Color(0.92, 0.95, 0.9)}[id]
			if id == "juice" or id == "milk":
				Mat.box(n, Vector3(0.07, 0.16, 0.05), Vector3(0, 0.06, 0.04), Mat.col(c, 0.6))
			else:
				Mat.cyl(n, 0.03, 0.035, 0.2, Vector3(0, 0.07, 0.04), Mat.col(c, 0.15))
				Mat.cyl(n, 0.016, 0.016, 0.03, Vector3(0, 0.185, 0.04), Mat.col(Color(0.1, 0.4, 0.8) if id == "water" else Color(0.2, 0.6, 0.3), 0.5))
		"tea":
			Mat.cyl(n, 0.032, 0.026, 0.08, Vector3(0, 0.03, 0.04), Mat.glass(Color(0.85, 0.9, 0.95, 0.35)))
			Mat.cyl(n, 0.028, 0.024, 0.06, Vector3(0, 0.025, 0.04), Mat.col(Color(0.55, 0.15, 0.05, 0.92), 0.2))
			Mat.cyl(n, 0.045, 0.045, 0.006, Vector3(0, -0.012, 0.04), Mat.col(Color(0.85, 0.75, 0.4), 0.3, 0.8))
		"phone":
			Mat.box(n, Vector3(0.075, 0.155, 0.009), Vector3.ZERO, Mat.col(Color(0.08, 0.08, 0.1), 0.25, 0.4))
			var scr := Mat.box(n, Vector3(0.068, 0.145, 0.002), Vector3(0, 0, 0.0055), Mat.col(Color(0.1, 0.3, 0.6), 0.1, 0, Color(0.3, 0.6, 1.0), 1.2))
			scr.name = "screen"
			var lens := Mat.cyl(n, 0.008, 0.008, 0.004, Vector3(0.022, 0.06, -0.006), Mat.col(Color(0.05, 0.05, 0.05), 0.1))
			lens.rotation.x = PI / 2
		"wallet":
			Mat.box(n, Vector3(0.11, 0.08, 0.012), Vector3(0, 0, 0), Mat.col(Color(0.35, 0.2, 0.1), 0.6))
			var card := Mat.box(n, Vector3(0.085, 0.054, 0.002), Vector3(0, 0.01, 0.008), Mat.col(Color(0.1, 0.35, 0.7), 0.3, 0.3))
			card.name = "card"
			var cash := Mat.box(n, Vector3(0.1, 0.05, 0.003), Vector3(0, 0.028, 0.004), Mat.col(Color(0.55, 0.7, 0.45), 0.8))
			cash.name = "cash"
			var flap := Node3D.new()
			flap.name = "flap"
			flap.position = Vector3(-0.055, 0, 0.007)
			n.add_child(flap)
			Mat.box(flap, Vector3(0.11, 0.08, 0.01), Vector3(0.055, 0, 0.002), Mat.col(Color(0.3, 0.17, 0.08), 0.6))
		"pistol":
			var steel := Mat.col(Color(0.12, 0.12, 0.13), 0.35, 0.8)
			Mat.box(n, Vector3(0.035, 0.035, 0.19), Vector3(0, 0.055, 0.06), steel)          # slide
			var gp := Mat.box(n, Vector3(0.032, 0.11, 0.05), Vector3(0, -0.005, -0.01), Mat.col(Color(0.2, 0.15, 0.1), 0.7))
			gp.rotation.x = 0.25
			gp.name = "grip"
			var mag := Mat.box(n, Vector3(0.026, 0.06, 0.038), Vector3(0, -0.075, -0.025), steel)
			mag.name = "mag"
			var mz := Node3D.new()
			mz.name = "muzzle"
			mz.position = Vector3(0, 0.055, 0.16)
			n.add_child(mz)
		"smg":
			var steel2 := Mat.col(Color(0.1, 0.1, 0.11), 0.35, 0.8)
			Mat.box(n, Vector3(0.05, 0.07, 0.34), Vector3(0, 0.05, 0.08), steel2)
			var brl := Mat.cyl(n, 0.012, 0.012, 0.12, Vector3(0, 0.06, 0.3), steel2)
			brl.rotation.x = PI / 2
			var g2 := Mat.box(n, Vector3(0.035, 0.1, 0.045), Vector3(0, -0.02, -0.02), Mat.col(Color(0.15, 0.15, 0.15), 0.7))
			g2.rotation.x = 0.2
			g2.name = "grip"
			var mag2 := Mat.box(n, Vector3(0.03, 0.16, 0.04), Vector3(0, -0.06, 0.09), steel2)
			mag2.name = "mag"
			Mat.box(n, Vector3(0.04, 0.05, 0.16), Vector3(0, 0.04, -0.12), steel2)
			var mz2 := Node3D.new()
			mz2.name = "muzzle"
			mz2.position = Vector3(0, 0.06, 0.37)
			n.add_child(mz2)
		"bat":
			var bm := Mat.cyl(n, 0.035, 0.016, 0.8, Vector3(0, 0.0, 0.38), Mat.col(Color(0.75, 0.55, 0.32), 0.6))
			bm.rotation.x = PI / 2
			var gr := Node3D.new()
			gr.name = "grip"
			n.add_child(gr)
		"knuckles":
			for i in 4:
				var r := Mat.cyl(n, 0.014, 0.014, 0.02, Vector3(-0.03 + i * 0.02, 0.0, 0.0), Mat.col(Color(0.75, 0.75, 0.78), 0.2, 0.9), 8)
				r.rotation.z = PI / 2
			var gk := Node3D.new()
			gk.name = "grip"
			n.add_child(gk)
		_:
			match str(Items.def(id).get("dish", "")):
				"plate", "skewer":
					# tray with a plate of rice and kebab (or skewers)
					Mat.box(n, Vector3(0.3, 0.012, 0.22), Vector3(0, 0.0, 0.08), Mat.col(Color(0.55, 0.12, 0.1), 0.5))
					Mat.cyl(n, 0.1, 0.085, 0.015, Vector3(0, 0.012, 0.08), Mat.col(Color(0.96, 0.96, 0.95), 0.3))
					if Items.def(id).dish == "plate":
						Mat.sphere(n, 0.065, Vector3(-0.02, 0.025, 0.08), Mat.col(Color(0.98, 0.95, 0.82), 0.8), Vector3(1, 0.45, 1), 10)
					for k in 2:
						Mat.box(n, Vector3(0.16, 0.018, 0.022), Vector3(0.02, 0.03, 0.05 + k * 0.05), Mat.col(Color(0.42, 0.2, 0.08), 0.8))
				"bowl":
					Mat.cyl(n, 0.07, 0.05, 0.07, Vector3(0, 0.03, 0.06), Mat.col(Color(0.45, 0.3, 0.2), 0.6))
					Mat.cyl(n, 0.062, 0.062, 0.01, Vector3(0, 0.062, 0.06), Mat.col(Color(0.72, 0.5, 0.25), 0.7))
				"pizza":
					Mat.box(n, Vector3(0.26, 0.03, 0.26), Vector3(0, 0.0, 0.1), Mat.col(Color(0.82, 0.72, 0.55), 0.8))
					Mat.cyl(n, 0.11, 0.11, 0.01, Vector3(0, 0.02, 0.1), Mat.col(Color(0.85, 0.45, 0.15), 0.7))
				"wrap":
					var wr := Mat.cyl(n, 0.035, 0.035, 0.18, Vector3(0, 0.02, 0.06), Mat.col(Color(0.88, 0.7, 0.45), 0.8))
					wr.rotation.z = PI / 2
				"cup":
					Mat.cyl(n, 0.04, 0.03, 0.06, Vector3(0, 0.02, 0.05), Mat.col(Color(0.95, 0.95, 0.9), 0.4))
					Mat.sphere(n, 0.042, Vector3(0, 0.06, 0.05), Mat.col(Color(0.98, 0.88, 0.45), 0.6), Vector3(1, 0.7, 1), 8)
				_:
					Mat.box(n, Vector3(0.08, 0.08, 0.08), Vector3(0, 0.03, 0.04), Mat.col(Color(0.7, 0.7, 0.7), 0.6))
	if id in ["shotgun", "rifle"]:
		n.scale = Vector3(1.0, 1.0, 1.9)
	return root
