class_name ShopCatalog
extends RefCounted
## v0.5: the neighbourhood's small shops. Every ground-floor shop in a category below is a real
## walk-in shop (door, interior, shopkeeper behind a counter) with its own goods and interaction.
## Shop ids come from City.CHENAR_SHOPS. Eat-in food (eatin = true) asks "here or takeaway?":
## here -> the tray is in your hand, sit at a table to eat (bonus); takeaway -> into the bag.

const CAT := {
	"kababi": "food", "jegaraki": "food", "falafel": "food", "pizza": "food", "sandwich": "food",
	"dizi": "food", "halim": "food",
	"chaikhane": "cafe", "bastani": "cafe", "abmive": "cafe",
	"sangak": "bakery", "barbari": "bakery", "ghannadi": "bakery", "shirini": "bakery",
	"super": "grocery", "mive": "grocery", "ajil": "grocery", "labaniat": "grocery", "attari": "grocery",
	"daru": "pharmacy",
	"bufe": "grocery",      # v0.6 school buffet (city.gd _int_k12)
	"barber": "barber", "salon": "barber",
	"bank": "bank",
	"mobile": "tech", "computer": "tech",
	"pooshak": "clothes", "kafsh": "clothes", "khiati": "clothes",
	# v0.5 covered bazaar stalls (city.gd _bazaar)
	"farsh": "bazaar", "mesgari": "bazaar", "chini": "bazaar", "parche": "bazaar", "gaz": "bazaar",
}

## Bazaar shop ids (haggling allowed; see main.gd _interact_small).
const BAZAAR := ["attari", "ajil", "farsh", "mesgari", "chini", "parche", "gaz"]

const ROLE := {"food": "cook", "cafe": "cook", "bakery": "cook", "grocery": "shopkeeper", "pharmacy": "nurse",
	"barber": "shopkeeper", "bank": "clerk", "tech": "clerk", "clothes": "shopkeeper", "bazaar": "shopkeeper"}

const PROMPT := {"food": "سفارش غذا", "cafe": "سفارش", "bakery": "خرید نان و شیرینی", "grocery": "خرید",
	"pharmacy": "داروخانه", "barber": "اصلاح سر و صورت", "bank": "باجهٔ بانک", "tech": "خرید از فروشنده",
	"clothes": "دیدن لباس‌ها", "bazaar": "خرید از حجره"}

const ICON := {"food": "eat", "cafe": "drop", "bakery": "bread", "grocery": "cart", "pharmacy": "plus",
	"barber": "person", "bank": "cash", "tech": "phone", "clothes": "shirt", "bazaar": "cart"}

const GREET := {"food": "«غذا تازه‌ست! اینجا می‌خوری یا می‌بری؟»", "cafe": "«بفرما بشین، الان می‌آرم.»",
	"bakery": "«نون داغ داریم، تازه از تنور دراومده.»", "grocery": "«هرچی بخوای داریم.»",
	"pharmacy": "«نسخه داری یا دارو بدون نسخه می‌خوای؟»", "barber": "«بفرما روی صندلی، چه مدلی بزنم؟»",
	"bank": "«سلام، کارت‌به‌کارت یا برداشت؟»", "tech": "«شارژ و گوشی، هرچی بخوای.»", "clothes": "",
	"bazaar": "«بفرما داخل، قابل نداره! جنس اصل، قیمت مناسب.»"}

const HINT := {"food": "غذا را بخر؛ اگر «اینجا می‌خورم» را بزنی سینی دستت است، سر یک میز بنشین تا با خیال راحت بخوری (سیری بیشتر).",
	"cafe": "نوشیدنی یا بستنی بخر و سر میز بنشین.", "bakery": "نان و شیرینی می‌رود توی کیف؛ نان را در یخچال خانه هم می‌شود گذاشت.",
	"grocery": "خوراکی‌ها توی کیفت می‌روند.", "pharmacy": "دارو سلامتی را بالا می‌برد؛ در کیف بماند برای روز مبادا.",
	"barber": "مدل مو و ریش را عوض کن.", "bank": "از باجه پول نقد بگیر.", "tech": "گوشی و شارژ سیم‌کارت.",
	"clothes": "لباس‌ها را پرو کن و بخر.",
	"bazaar": "در بازار می‌شود چانه زد! «چانه زدن» را بزن؛ شاید فروشنده تخفیف بدهد. فرش دستباف را که بخری، در خانه‌ات پهن می‌شود."}

static func cat(sid: String) -> String:
	return str(CAT.get(sid, ""))

static func enterable(sid: String) -> bool:
	return CAT.has(sid)

## Items per shop id (falls back to the category list).
static func items(sid: String) -> Array:
	var base := _items(sid)
	if ModLoader.extra_shop.has(sid):              # v0.6: goods added by mods
		base = base.duplicate()
		base.append_array(ModLoader.extra_shop[sid])
	return base

static func _items(sid: String) -> Array:
	match sid:
		"kababi":
			return [_e("koobideh", "چلوکباب کوبیده", 35000, 75), _e("joojeh", "جوجه‌کباب", 32000, 70), _e("barg", "چلوکباب برگ", 58000, 85),
				_d("doogh", "دوغ", 5000), _d("tea", "چای و قند", 3000)]
		"jegaraki":
			return [_e("jegar", "جگر سیخی (۴ سیخ)", 28000, 55), _e("del", "دل و قلوه", 30000, 55), _d("tea", "چای", 3000), _d("doogh", "دوغ", 5000)]
		"falafel":
			return [_e("falafel", "ساندویچ فلافل", 12000, 35), _e("samosa", "سمبوسه (۳ عدد)", 9000, 25), _d("doogh", "دوغ", 5000)]
		"pizza":
			return [_e("pizza", "پیتزا مخلوط", 45000, 70), _e("pizza_m", "پیتزا قارچ و گوشت", 52000, 75), _d("juice", "نوشابه", 6000)]
		"sandwich":
			return [_e("sandwich", "ساندویچ بندری", 14000, 40), _e("sosis", "ساندویچ سوسیس", 13000, 38), _d("juice", "نوشابه", 6000)]
		"dizi":
			return [_e("dizi", "دیزی سنگی", 38000, 80), _e("ghormeh", "قورمه‌سبزی", 28000, 65), _d("doogh", "دوغ", 5000)]
		"halim":
			return [_e("halim", "حلیم بوقلمون", 18000, 45), _e("adasi", "عدسی", 12000, 35), _d("tea", "چای", 3000)]
		"chaikhane":
			return [_d("tea", "چای و قند", 3000), _e("ghalyan_food", "نان و پنیر و سبزی", 10000, 28), _e("dizi", "دیزی سنگی", 38000, 80)]
		"bastani":
			return [_e("bastani", "بستنی سنتی", 15000, 15, 15), _e("faloodeh", "فالوده شیرازی", 14000, 10, 25), _d("juice", "آب‌هویج بستنی", 18000)]
		"abmive":
			return [_d("juice", "آب‌پرتقال طبیعی", 15000), _d("water", "آب معدنی", 3000), _e("bastani", "بستنی", 15000, 15, 15)]
		"sangak", "barbari":
			return [_b("bread", "نان سنگک" if sid == "sangak" else "نان بربری", 4000), _b("cheese", "نان و پنیر", 12000)]
		"ghannadi", "shirini":
			return [_b("shirini", "جعبه شیرینی تر", 45000, "در کیف؛ +۲۵ سیری، +۱۰ انرژی"), _b("bread", "نان شیرمال", 6000)]
		"super", "labaniat":
			return [_b("milk", "شیر", 7000), _b("cheese", "پنیر و نان", 12000), _b("water", "آب معدنی", 3000), _b("beans", "کنسرو لوبیا", 15000),
				_b("chips", "چیپس", 7000), _b("puff", "پفک", 6000), _b("doogh", "دوغ", 5000)]
		"mive":
			return [_b("apple", "سیب", 3000), _b("juice", "آب‌میوه", 9000)]
		"bufe":
			return [_b("puff", "پفک", 6000), _b("kaik", "کیک یزدی", 5000, "در کیف؛ +۱۴ سیری"), _b("milk", "شیر کاکائو", 7000),
				_b("juice", "آب‌میوه", 9000), _b("sandwich", "ساندویچ الویه", 14000, "در کیف؛ +۴۰ سیری"), _b("water", "آب معدنی", 3000)]
		"ajil":
			return [_b("ajil", "آجیل مخلوط", 25000, "در کیف؛ +۲۰ سیری، +۵ انرژی"), _b("chips", "تخمه و چیپس", 7000)]
		"farsh":
			return [_b("carpet", "فرش دستباف کاشان (۶ متری)", 950000, "در خانه‌ات پهن می‌شود"), _b("fabric", "گلیم و جاجیم", 90000)]
		"mesgari":
			return [_b("copper", "دیزی‌پز مسی", 120000, "کار دست مسگرهای بازار"), _b("china", "سینی و کاسهٔ قلم‌زنی", 180000)]
		"chini":
			return [_b("china", "سرویس چینی گل‌سرخی", 180000), _b("copper", "قوری و سماور برنجی", 120000)]
		"parche":
			return [_b("fabric", "طاقهٔ پارچهٔ ترمه", 90000), _b("fabric", "پارچهٔ چادری", 70000)]
		"gaz":
			return [_b("gaz", "گز اصفهان", 30000, "در کیف؛ +۱۸ سیری، +۱۲ انرژی"), _b("sohan", "سوهان قم", 28000, "در کیف؛ +۲۰ سیری، +۱۰ انرژی"),
				_b("khorma", "خرمای مضافتی", 12000, "در کیف؛ +۱۵ سیری، +۸ انرژی")]
		"attari":
			return [_b("tea", "دمنوش گل‌گاوزبان", 8000, "در کیف؛ +انرژی"), _b("painkiller", "عرق نعنا (مسکن گیاهی)", 5000, "در کیف؛ +۱۵ سلامتی"),
				_b("saffron", "زعفران (یک مثقال)", 60000, "سوغاتی"), _b("nabat", "نبات زعفرانی", 9000, "در کیف؛ +۱۵ انرژی")]
		"daru":
			return [_b("painkiller", "قرص مسکن", 4000, "در کیف؛ +۱۵ سلامتی"), _b("medkit", "جعبه کمک‌های اولیه", 15000, "در کیف؛ +۴۰ سلامتی"),
				_b("vitamin", "قرص ویتامین", 9000, "در کیف؛ +۲۰ انرژی، +۵ سلامتی")]
		"mobile", "computer":
			return [{"id": "smart", "name": "گوشی هوشمند گلکسی", "desc": "نقشهٔ کوچک روی صفحه فعال می‌شود", "price": 180000},
				{"id": "sim", "name": "شارژ سیم‌کارت", "desc": "+۳۰ پیامک برای مخاطب‌ها", "price": 5000},
				{"id": "sim_big", "name": "بستهٔ شارژ بزرگ", "desc": "+۱۵۰ پیامک (ارزان‌تر)", "price": 20000}]
	return []

## Barber: haircuts and beard styles for the player's gender.
static func barber_items(gender: String) -> Array:
	var out := []
	var hairs: Array = (Wardrobe.HAIR_ORDER if gender == "m" else Wardrobe.HAIR_ORDER_F).slice(0, 10)
	for h in hairs:
		out.append({"id": "hair:" + h, "name": "مدل مو: " + Wardrobe.name_fa(h), "price": 30000, "desc": "اصلاح و سشوار"})
	if gender == "m":
		for b in Wardrobe.BEARD_ORDER:
			out.append({"id": "beard:" + b, "name": "ریش: " + (Wardrobe.name_fa(b) if b != "" else "سه‌تیغه"), "price": 15000})
	return out

static func _e(id: String, nm: String, price: int, food: int, drink := 0) -> Dictionary:
	var d := {"id": id, "name": nm, "price": price, "food": food, "eatin": true, "desc": "اینجا یا بیرون‌بر"}
	if drink > 0:
		d["drink"] = drink
	return d

static func _d(id: String, nm: String, price: int) -> Dictionary:
	return {"id": id, "name": nm, "price": price, "eatin": true, "desc": "اینجا یا بیرون‌بر"}

static func _b(id: String, nm: String, price: int, desc := "در کیف") -> Dictionary:
	return {"id": id, "name": nm, "price": price, "desc": desc, "bag": true}
