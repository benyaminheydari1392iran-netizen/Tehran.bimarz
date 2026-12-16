class_name Wardrobe
extends RefCounted
## Catalogue of every wearable piece. Meshes live in assets/chars/char_{male,female}.glb
## (made in Blender, see assets/chars/README.txt). An item = mesh + texture + colours + price.
## g: "" both bodies, "m" male only, "f" female only.

const SLOTS := ["top", "jacket", "bottom", "shoes", "headwear", "hat", "hair", "beard", "acc"]
const SLOT_FA := {"top": "بالاتنه", "jacket": "کت و کاپشن", "bottom": "شلوار و دامن", "shoes": "کفش", "headwear": "حجاب",
	"hat": "کلاه", "hair": "مو", "beard": "ریش", "acc": "اکسسوری"}

const PATTERNS := {"solid": ["ساده", ""], "stripes": ["راه‌راه", "stripes"], "plaid": ["چهارخانه", "plaid"],
	"check": ["شطرنجی", "check"], "camo": ["چریکی", "camo"], "dots": ["خال‌خالی", "dots"]}

const C_BASIC := ["f2f2f2", "1a1a1a", "2f4f7a", "7a2f2f", "3f6b4a", "c9b48a", "5a5a66", "8a6a4a", "d9a62e", "4a3a5a", "bf1f1f", "1f6fa8"]
const C_DARK := ["1c1c22", "2b2f3a", "3a2a1e", "2a3a2a", "50505a", "6b5040", "1e2a40", "5a1e24"]
const C_PANTS := ["2a3550", "1a1a1e", "3c4660", "6b5a44", "4a4a52", "a08a60", "23283a", "5a6a4a"]
const C_SHOES := ["eeeeee", "1e1a18", "5a3a22", "8a6a4a", "2a3a5a", "bf1f1f", "3a3a3a", "c9b48a"]
const C_SCARF := ["15151a", "6b2a3a", "2a3a5a", "8a6a4a", "3a4a3a", "a0525a", "c0a080", "4a2a4a", "e8e0d0", "1f6f6a"]
const C_HAT := ["22252b", "bf1f1f", "1f6fa8", "f2f2f2", "3f6b4a", "c9b48a", "d9a62e", "6b5040"]
const C_ACC := ["1a1a1a", "c0c0c8", "d4a640", "6b5040", "2f4f7a", "bf1f1f"]

# id: [slot, mesh, fa name, texture, price, g, colours, patterns allowed]
const ITEMS := {
	# --- tops
	"tshirt": ["top", "top_tshirt", "تی‌شرت", "weave", 25000, "", C_BASIC, ["solid", "stripes", "camo", "dots"]],
	"tank": ["top", "top_tank", "رکابی", "jersey", 18000, "", C_BASIC, ["solid", "stripes", "camo"]],
	"polo": ["top", "top_polo", "پولوشرت", "weave", 38000, "", C_BASIC, ["solid", "stripes"]],
	"longsleeve": ["top", "top_shirt", "بلوز آستین‌بلند", "knit", 35000, "", C_BASIC, ["solid", "stripes", "dots"]],
	"shirt": ["top", "top_shirt", "پیراهن", "weave", 40000, "", C_BASIC, ["solid", "plaid", "check", "stripes"]],
	"formal": ["top", "top_formal", "پیراهن رسمی یقه‌دار", "weave", 55000, "", ["f2f2f2", "c8d8ec", "e8d8d0", "1a1a1a", "5a5a66", "2f4f7a"], ["solid", "stripes"]],
	"jersey": ["top", "top_jersey", "پیراهن ورزشی", "jersey", 45000, "", ["bf1f1f", "1f6fa8", "f2f2f2", "d9a62e", "3f6b4a", "1a1a1a"], ["solid", "stripes"]],
	"sweater": ["top", "top_sweater", "پلیور", "knit", 60000, "", C_BASIC, ["solid", "stripes", "check"]],
	"hoodie": ["top", "top_hoodie", "هودی", "knit", 70000, "", C_BASIC, ["solid", "camo"]],
	# --- jackets (none = "")
	"blazer": ["jacket", "jacket_blazer", "کت رسمی", "weave", 180000, "", C_DARK, ["solid", "plaid", "check"]],
	"sport": ["jacket", "jacket_jacket", "کت اسپرت", "weave", 120000, "", C_DARK, ["solid", "plaid"]],
	"leather": ["jacket", "jacket_jacket", "کاپشن چرم", "leather", 220000, "", ["1a1a1a", "3a2a1e", "5a3a22", "5a1e24"], ["solid"]],
	"denimjacket": ["jacket", "jacket_jacket", "کت جین", "denim", 110000, "", ["2a3a5a", "3c4660", "1a1a1e", "8aa0c0"], ["solid"]],
	"bomber": ["jacket", "jacket_bomber", "بمبر", "weave", 130000, "", ["1c1c22", "2b2f3a", "3a2a1e", "2a3a2a", "50505a", "6b5040", "1e2a40", "5a1e24", "3f6b4a"], ["solid", "camo"]],
	"puffer": ["jacket", "jacket_puffer", "کاپشن پفی", "quilt", 150000, "", ["1c1c22", "2b2f3a", "3a2a1e", "2a3a2a", "50505a", "6b5040", "1e2a40", "5a1e24", "bf1f1f", "d9a62e"], ["solid"]],
	"vest": ["jacket", "jacket_vest", "جلیقه", "weave", 60000, "", C_DARK, ["solid", "plaid", "camo"]],
	"coat": ["jacket", "jacket_manteau", "پالتو بلند", "weave", 200000, "f", ["1c1c22", "2b2f3a", "3a2a1e", "2a3a2a", "50505a", "6b5040", "1e2a40", "5a1e24", "8a6a4a", "c9b48a"], ["solid", "plaid"]],
	"manteau": ["jacket", "jacket_manteau", "مانتو", "weave", 140000, "f", ["1c1c22", "2a3a5a", "6b5040", "3a3a40", "5a2a3a", "c0a080", "3a4a3a", "e8e0d0"], ["solid", "plaid", "dots"]],
	# --- bottoms
	"jeans": ["bottom", "bottom_jeans", "شلوار جین", "denim", 45000, "", ["2a3550", "3c4660", "1a1a1e", "5a6a8a", "8aa0c0"], ["solid"]],
	"pants": ["bottom", "bottom_pants", "شلوار پارچه‌ای", "weave", 38000, "", C_PANTS, ["solid", "check"]],
	"cargo": ["bottom", "bottom_cargo", "شلوار کارگو", "weave", 55000, "", C_PANTS, ["solid", "camo"]],
	"track": ["bottom", "bottom_pants", "شلوار ورزشی", "track", 32000, "", ["1a1a1e", "2a3550", "50505a", "1f6fa8", "bf1f1f"], ["solid", "stripes"]],
	"shorts": ["bottom", "bottom_shorts", "شلوارک", "weave", 22000, "", ["2a3550", "1a1a1e", "3c4660", "6b5a44", "4a4a52", "a08a60", "23283a", "5a6a4a", "2a3550"], ["solid", "camo", "plaid"]],
	"skirt": ["bottom", "bottom_skirt", "دامن کوتاه", "weave", 40000, "f", ["2a3550", "1a1a1e", "3c4660", "6b5a44", "4a4a52", "a08a60", "23283a", "5a6a4a", "5a1e24"], ["solid", "plaid", "dots"]],
	"longskirt": ["bottom", "bottom_longskirt", "دامن بلند", "weave", 48000, "f", ["2a3550", "1a1a1e", "3c4660", "6b5a44", "4a4a52", "a08a60", "23283a", "5a6a4a", "5a1e24", "3a4a3a"], ["solid", "plaid", "dots", "stripes"]],
	# --- shoes
	"sneakers": ["shoes", "shoes_sneakers", "کتانی", "leather", 70000, "", C_SHOES, ["solid"]],
	"hightops": ["shoes", "shoes_hightops", "کتانی ساق‌بلند", "leather", 90000, "", C_SHOES, ["solid"]],
	"boots": ["shoes", "shoes_boots", "بوت", "leather", 110000, "", ["1e1a18", "5a3a22", "8a6a4a", "3a3a3a"], ["solid"]],
	"formalshoes": ["shoes", "shoes_formal", "کفش رسمی", "leather", 120000, "", ["1e1a18", "5a3a22", "3a2a1e"], ["solid"]],
	"loafers": ["shoes", "shoes_formal", "کفش کالج", "leather", 85000, "", ["5a3a22", "8a6a4a", "2a3a5a", "1e1a18"], ["solid"]],
	"sandals": ["shoes", "shoes_sandals", "صندل", "leather", 30000, "", ["5a3a22", "1e1a18", "8a6a4a", "c9b48a"], ["solid"]],
	"slippers": ["shoes", "shoes_slippers", "دمپایی", "weave", 12000, "", ["1f6fa8", "1a1a1a", "bf1f1f", "f2f2f2", "3f6b4a"], ["solid"]],
	"heels": ["shoes", "shoes_heels", "کفش پاشنه‌دار", "leather", 130000, "f", ["1e1a18", "5a1e24", "c9b48a", "f2f2f2"], ["solid"]],
	# --- hijab (female)
	"rousari": ["headwear", "head_rousari", "روسری", "weave", 35000, "f", C_SCARF, ["solid", "dots", "plaid", "stripes"]],
	"maghnae": ["headwear", "head_maghnae", "مقنعه", "weave", 30000, "f", ["15151a", "2a3a5a", "e8e0d0", "6b5040", "3a4a3a"], ["solid"]],
	"shawl": ["headwear", "head_shawl", "شال", "knit", 40000, "f", C_SCARF, ["solid", "stripes", "check"]],
	"chador": ["headwear", "head_chador", "چادر", "weave", 120000, "f", ["15151a", "1a1a22", "e8e0d0", "2a2a3a"], ["solid", "dots"]],
	# --- hats
	"cap": ["hat", "hat_cap", "کلاه کپ", "weave", 25000, "", C_HAT, ["solid", "camo"]],
	"capback": ["hat", "hat_capback", "کپ برعکس", "weave", 25000, "", C_HAT, ["solid", "camo"]],
	"beanie": ["hat", "hat_beanie", "کلاه بافتنی", "knit", 20000, "", C_HAT, ["solid", "stripes"]],
	"fedora": ["hat", "hat_fedora", "کلاه شاپو", "weave", 60000, "", ["22252b", "6b5040", "c9b48a", "50505a"], ["solid"]],
	"bucket": ["hat", "hat_bucket", "کلاه باکت", "weave", 30000, "", C_HAT, ["solid", "camo", "check"]],
	"bandana": ["hat", "hat_bandana", "دستمال‌سر", "weave", 15000, "", C_HAT, ["solid", "dots", "plaid"]],
	# --- hair (free in creator; barber later)
	"buzz": ["hair", "hair_buzz", "ماشینی", "hair", 0, "", [], []],
	"short": ["hair", "hair_short", "کوتاه", "hair", 0, "", [], []],
	"fade": ["hair", "hair_fade", "فید", "hair", 0, "", [], []],
	"quiff": ["hair", "hair_quiff", "کوییف", "hair", 0, "", [], []],
	"slick": ["hair", "hair_slick", "رو به عقب", "hair", 0, "", [], []],
	"spiky": ["hair", "hair_spiky", "سیخ‌سیخی", "hair", 0, "", [], []],
	"medium": ["hair", "hair_medium", "متوسط", "hair", 0, "", [], []],
	"curly": ["hair", "hair_curly", "فرفری", "hair", 0, "", [], []],
	"afro": ["hair", "hair_afro", "آفرو", "hair", 0, "", [], []],
	"mullet": ["hair", "hair_mullet", "مالت", "hair", 0, "", [], []],
	"bob": ["hair", "hair_bob", "کوتاه باب", "hair", 0, "", [], []],
	"long": ["hair", "hair_long", "بلند", "hair", 0, "", [], []],
	"longcurly": ["hair", "hair_longcurly", "بلند فر", "hair", 0, "", [], []],
	"ponytail": ["hair", "hair_ponytail", "دم‌اسبی", "hair", 0, "", [], []],
	"braid": ["hair", "hair_braid", "بافته", "hair", 0, "", [], []],
	"bun": ["hair", "hair_bun", "گوجه‌ای", "hair", 0, "", [], []],
	"bald": ["hair", "", "کچل", "", 0, "", [], []],
	# --- beards (male)
	"stubble": ["beard", "beard_stubble", "ته‌ریش", "hair", 0, "m", [], []],
	"mustache": ["beard", "beard_mustache", "سبیل", "hair", 0, "m", [], []],
	"goatee": ["beard", "beard_goatee", "بزی", "hair", 0, "m", [], []],
	"chinstrap": ["beard", "beard_chinstrap", "خط ریش", "hair", 0, "m", [], []],
	"trimmed": ["beard", "beard_trimmed", "ریش کوتاه", "hair", 0, "m", [], []],
	"full": ["beard", "beard_full", "ریش پر", "hair", 0, "m", [], []],
	"longbeard": ["beard", "beard_long", "ریش بلند", "hair", 0, "m", [], []],
	# --- accessories (several at once)
	"glasses": ["acc", "acc_glasses", "عینک طبی", "", 45000, "", C_ACC, ["solid"]],
	"sunglasses": ["acc", "acc_sunglasses", "عینک آفتابی", "", 60000, "", ["0e0e10", "3a2a1e", "d4a640"], ["solid"]],
	"watch": ["acc", "acc_watch", "ساعت مچی", "", 90000, "", C_ACC, ["solid"]],
	"backpack": ["acc", "acc_backpack", "کوله‌پشتی", "weave", 75000, "", ["1c1c22", "2b2f3a", "3a2a1e", "2a3a2a", "50505a", "6b5040", "1e2a40", "5a1e24", "bf1f1f", "1f6fa8", "d9a62e"], ["solid", "camo"]],
	"chain": ["acc", "acc_chain", "زنجیر گردن", "", 120000, "", ["d4a640", "c0c0c8"], ["solid"]],
	"gloves": ["acc", "acc_gloves", "دستکش", "knit", 20000, "", C_DARK, ["solid"]],
	"mask": ["acc", "acc_mask", "ماسک", "weave", 5000, "", ["8ab8d8", "f2f2f2", "1a1a1a", "e8b0c0"], ["solid"]],
	"tie": ["acc", "acc_tie", "کراوات", "weave", 40000, "", ["5a1e24", "1e2a40", "1a1a1a", "3f6b4a", "d9a62e"], ["solid", "stripes", "dots"]],
	# --- v3 job uniforms (generated from chars/uniforms_catalog.py; 9th field = metadata)
	"uniform": ["top", "top_uniform", "پیراهن فرم", "weave", 65000, "", ["4b5e3f", "3a4a32", "5d6e4a", "1e2a40", "1a1a1e", "2a3550", "6b7a4a", "8a7a5a", "5a5a66", "c8d8ec"], ["solid", "camo"], {"role_only": true, "job": ["police", "traffic", "soldier", "security", "mechanic"]}],
	"scrubs": ["top", "top_scrubs", "لباس اسکراب", "weave", 45000, "", ["3a8a8a", "6aa8d8", "2a4a7a", "a8d8c8", "f4f4f4", "5a3a6a"], ["solid"], {"role_only": true, "short_sleeve": "m", "show_skin_m": ["b_chest"], "job": ["doctor", "nurse"]}],
	"chefjacket": ["top", "top_chef", "کت آشپزی", "weave", 55000, "", ["f4f4f4", "1a1a1a", "e8e0d0"], ["solid"], {"role_only": true, "job": ["chef"]}],
	"hoodup": ["top", "top_hoodup", "هودی کلاه‌به‌سر", "knit", 75000, "", ["1a1a1a", "2b2f3a", "3a3a40", "2a3a2a"], ["solid", "camo"], {"role_only": true, "covers_head": true, "hides_hair": true, "job": ["hacker"]}],
	"prison": ["top", "top_shirt", "لباس زندان", "stripes", 0, "", ["6a7a96", "8a8a8a", "c0a080"], ["stripes"], {"role_only": true, "job": ["prisoner"]}],
	"labcoat": ["jacket", "jacket_labcoat", "روپوش سفید", "weave", 90000, "", ["f4f4f4", "d8ecf0", "a8d8c8"], ["solid"], {"role_only": true, "long_coat": true, "open_front": true, "job": ["doctor", "pharmacist"]}],
	"trench": ["jacket", "jacket_trench", "بارانی بلند", "weave", 240000, "", ["1c1c22", "2b2f3a", "3a2a1e", "50505a", "6b5040"], ["solid"], {"role_only": true, "long_coat": true, "open_front": true, "job": ["smuggler"]}],
	"hivis": ["acc", "acc_hivis", "جلیقه شب‌رنگ", "weave", 30000, "", ["c8e62a", "ff7a1a", "f2d21a"], ["solid"], {"role_only": true, "worn_over": true, "job": ["traffic", "construction"]}],
	"drivervest": ["acc", "acc_hivis", "جلیقه راننده", "weave", 25000, "", ["1fb35a", "e8c020", "2f4f7a"], ["solid"], {"role_only": true, "worn_over": true, "job": ["driver"]}],
	"paramedic": ["jacket", "jacket_paramedic", "کاپشن امدادگر", "weave", 110000, "", ["e8501e", "c81e1e", "f07a1a"], ["solid"], {"role_only": true, "job": ["paramedic"]}],
	"firecoat": ["jacket", "jacket_fire", "کاپشن آتش‌نشانی", "quilt", 180000, "", ["a8884a", "1e2a40", "2a2a2a"], ["solid"], {"role_only": true, "job": ["firefighter"]}],
	"courierjacket": ["jacket", "jacket_courier", "کاپشن پیک", "weave", 90000, "", ["e8641e", "1fb35a", "bf1f1f", "1f6fa8"], ["solid"], {"role_only": true, "job": ["courier"]}],
	"uniformmanteau": ["jacket", "jacket_uniform_f", "مانتو فرم", "weave", 120000, "f", ["4b5e3f", "3a4a32", "5d6e4a", "1e2a40", "1a1a1e", "2a3550", "6b7a4a", "50505a", "2f4f7a"], ["solid", "camo"], {"role_only": true, "long_coat": true, "job": ["police", "traffic", "soldier", "security", "mechanic", "construction"]}],
	"prisonmanteau": ["jacket", "jacket_manteau", "مانتو زندان", "stripes", 0, "f", ["6a7a96", "8a8a8a"], ["stripes"], {"role_only": true, "long_coat": true, "job": ["prisoner"]}],
	"uniformpants": ["bottom", "bottom_pants", "شلوار فرم", "weave", 45000, "", ["4b5e3f", "3a4a32", "5d6e4a", "1e2a40", "1a1a1e", "2a3550", "5a6a4a"], ["solid", "camo"], {"role_only": true}],
	"scrubpants": ["bottom", "bottom_pants", "شلوار اسکراب", "weave", 30000, "", ["3a8a8a", "6aa8d8", "2a4a7a", "a8d8c8", "f4f4f4"], ["solid"], {"role_only": true}],
	"overalls": ["bottom", "bottom_overalls", "لباس کار پیش‌بنددار", "denim", 85000, "", ["2f4f7a", "3a3a40", "5a6a4a", "c9b48a"], ["solid"], {"role_only": true, "job": ["mechanic"]}],
	"firepants": ["bottom", "bottom_bulky", "شلوار آتش‌نشانی", "quilt", 120000, "", ["a8884a", "1e2a40", "2a2a2a"], ["solid"], {"role_only": true, "job": ["firefighter"]}],
	"prisonpants": ["bottom", "bottom_pants", "شلوار زندان", "stripes", 0, "", ["6a7a96", "8a8a8a"], ["stripes"], {"role_only": true, "job": ["prisoner"]}],
	"policecap": ["hat", "hat_police", "کلاه پلیس", "weave", 40000, "", ["4b5e3f", "3a4a32", "5d6e4a", "f2f2f2", "1e2a40"], ["solid"], {"role_only": true, "over_hijab": true, "hides_hair": "bulky", "job": ["police", "traffic"]}],
	"guardcap": ["hat", "hat_police", "کلاه نگهبان", "weave", 30000, "", ["1e2a40", "1a1a1e", "2a3550"], ["solid"], {"role_only": true, "over_hijab": true, "hides_hair": "bulky", "job": ["security"]}],
	"hardhat": ["hat", "hat_hardhat", "کلاه ایمنی", "", 35000, "", ["f2c21a", "f2f2f2", "ff7a1a", "1f6fa8"], ["solid"], {"role_only": true, "over_hijab": true, "hides_hair": "bulky", "job": ["construction"]}],
	"firehelmet": ["hat", "hat_firehelmet", "کلاه آتش‌نشانی", "", 90000, "", ["bf1f1f", "f2c21a", "f2f2f2"], ["solid"], {"role_only": true, "over_hijab": true, "hides_hair": "bulky", "job": ["firefighter"]}],
	"scrubcap": ["hat", "hat_scrubcap", "کلاه جراحی", "weave", 10000, "", ["3a8a8a", "6aa8d8", "2a4a7a", "f4f4f4"], ["solid", "dots"], {"role_only": true, "over_hijab": true, "hides_hair": true, "job": ["doctor", "nurse"]}],
	"chefhat": ["hat", "hat_chef", "کلاه آشپزی", "weave", 15000, "", ["f4f4f4", "1a1a1a"], ["solid"], {"role_only": true, "over_hijab": true, "hides_hair": "bulky", "job": ["chef"]}],
	"beret": ["hat", "hat_beret", "کلاه بره", "knit", 30000, "", ["2a3a2a", "5a1e24", "1e2a40", "1a1a1a"], ["solid"], {"role_only": true, "over_hijab": true, "job": ["soldier"]}],
	"nursecap": ["hat", "hat_nursecap", "کلاه پرستاری", "weave", 10000, "f", ["f4f4f4"], ["solid"], {"role_only": true, "over_hijab": true, "job": ["nurse"]}],
	"badge": ["acc", "acc_badge", "نشان", "", 20000, "", ["d4a640", "c0c0c8"], ["solid"], {"role_only": true, "job": ["police", "security"]}],
	"dutybelt": ["acc", "acc_dutybelt", "کمربند و غلاف", "leather", 60000, "", ["1a1a1a", "3a2a1e"], ["solid"], {"role_only": true, "job": ["police", "security"]}],
	"reflectvest": ["acc", "acc_reflect_vest", "نوار شب‌رنگ جلیقه", "", 0, "", ["d8dce0", "f2f2f2"], ["solid"], {"role_only": true, "needs": "hivis"}],
	"reflectjacket": ["acc", "acc_reflect_jacket", "نوار شب‌رنگ کاپشن", "", 0, "", ["d8dce0", "f2d21a"], ["solid"], {"role_only": true, "needs": "jacket_paramedic"}],
	"reflectfire": ["acc", "acc_reflect_fire", "نوار شب‌رنگ آتش‌نشانی", "", 0, "", ["d8e04a", "d8dce0"], ["solid"], {"role_only": true, "needs": "jacket_fire"}],
	"stethoscope": ["acc", "acc_stethoscope", "گوشی پزشکی", "", 50000, "", ["2a2a2a", "1e2a40", "5a1e24"], ["solid"], {"role_only": true, "job": ["doctor", "nurse"]}],
	"lanyard": ["acc", "acc_lanyard", "کارت شناسایی", "", 5000, "", ["1f6fa8", "bf1f1f", "1a1a1a", "3f6b4a"], ["solid"], {"role_only": true}],
	"apron": ["acc", "acc_apron", "پیش‌بند", "weave", 25000, "", ["6b5040", "1a1a1a", "f4f4f4", "2f4f7a", "5a1e24"], ["solid", "stripes", "check"], {"role_only": true, "job": ["shopkeeper", "chef"]}],
	"deliverybox": ["acc", "acc_deliverybox", "باکس پیک", "", 40000, "", ["e8641e", "1fb35a", "bf1f1f", "1a1a1a"], ["solid"], {"role_only": true, "job": ["courier"]}],
	"facemask": ["acc", "acc_facemask", "ماسک هکری", "", 30000, "", ["f2f2f2", "1a1a1a"], ["solid"], {"role_only": true, "job": ["hacker"]}],
}

## Role outfits (21), generated from chars/uniforms_catalog.py: role -> {fa, m, f}
const ROLE_OUTFITS := {
	"police": {"fa": "پلیس", "m": {"skin": 1, "hair_color": 0, "acc": ["badge", "dutybelt"], "acc_col": {"badge": "d4a640", "dutybelt": "1a1a1a"}, "headwear": "", "hat": "policecap", "jacket": "", "beard": "trimmed", "top_pat": "solid", "jacket_pat": "solid", "bottom_pat": "solid", "scarf_pat": "solid", "hat_pat": "solid", "gender": "m", "hair": "short", "top": "uniform", "shirt": "4b5e3f", "bottom": "uniformpants", "pants": "3a4a32", "shoes": "boots", "shoes_col": "1e1a18", "hat_col": "3a4a32"}, "f": {"skin": 1, "hair_color": 0, "acc": ["badge", "dutybelt"], "acc_col": {"badge": "d4a640", "dutybelt": "1a1a1a"}, "headwear": "maghnae", "hat": "policecap", "jacket": "uniformmanteau", "beard": "", "top_pat": "solid", "jacket_pat": "solid", "bottom_pat": "solid", "scarf_pat": "solid", "hat_pat": "solid", "gender": "f", "hair": "bun", "scarf_col": "15151a", "top": "formal", "shirt": "4b5e3f", "jacket_col": "4b5e3f", "bottom": "uniformpants", "pants": "3a4a32", "shoes": "boots", "shoes_col": "1e1a18", "hat_col": "3a4a32"}},
	"traffic": {"fa": "پلیس راهور", "m": {"skin": 1, "hair_color": 0, "acc": ["hivis", "reflectvest", "sunglasses"], "acc_col": {"hivis": "c8e62a", "reflectvest": "d8dce0", "sunglasses": "0e0e10"}, "headwear": "", "hat": "policecap", "jacket": "", "beard": "stubble", "top_pat": "solid", "jacket_pat": "solid", "bottom_pat": "solid", "scarf_pat": "solid", "hat_pat": "solid", "gender": "m", "hair": "short", "top": "uniform", "shirt": "4b5e3f", "bottom": "uniformpants", "pants": "3a4a32", "shoes": "boots", "shoes_col": "1e1a18", "hat_col": "f2f2f2"}, "f": {"skin": 1, "hair_color": 0, "acc": ["hivis", "reflectvest"], "acc_col": {"hivis": "c8e62a", "reflectvest": "d8dce0"}, "headwear": "maghnae", "hat": "policecap", "jacket": "uniformmanteau", "beard": "", "top_pat": "solid", "jacket_pat": "solid", "bottom_pat": "solid", "scarf_pat": "solid", "hat_pat": "solid", "gender": "f", "hair": "bun", "scarf_col": "15151a", "top": "formal", "shirt": "4b5e3f", "jacket_col": "4b5e3f", "bottom": "uniformpants", "pants": "3a4a32", "shoes": "boots", "shoes_col": "1e1a18", "hat_col": "f2f2f2"}},
	"doctor": {"fa": "پزشک", "m": {"skin": 1, "hair_color": 0, "acc": ["stethoscope", "lanyard", "glasses"], "acc_col": {"stethoscope": "2a2a2a", "lanyard": "1f6fa8", "glasses": "1a1a1a"}, "headwear": "", "hat": "", "jacket": "labcoat", "beard": "trimmed", "top_pat": "solid", "jacket_pat": "solid", "bottom_pat": "solid", "scarf_pat": "solid", "hat_pat": "solid", "gender": "m", "hair": "slick", "top": "formal", "shirt": "c8d8ec", "jacket_col": "f4f4f4", "bottom": "pants", "pants": "2a3550", "shoes": "formalshoes", "shoes_col": "1e1a18"}, "f": {"skin": 1, "hair_color": 0, "acc": ["stethoscope", "lanyard"], "acc_col": {"stethoscope": "2a2a2a", "lanyard": "1f6fa8"}, "headwear": "maghnae", "hat": "", "jacket": "labcoat", "beard": "", "top_pat": "solid", "jacket_pat": "solid", "bottom_pat": "solid", "scarf_pat": "solid", "hat_pat": "solid", "gender": "f", "hair": "bun", "scarf_col": "1e2a40", "top": "formal", "shirt": "c8d8ec", "jacket_col": "f4f4f4", "bottom": "pants", "pants": "2a3550", "shoes": "loafers", "shoes_col": "1e1a18"}},
	"surgeon": {"fa": "پزشک (اسکراب)", "m": {"skin": 1, "hair_color": 0, "acc": ["stethoscope", "mask"], "acc_col": {"stethoscope": "2a2a2a", "mask": "8ab8d8"}, "headwear": "", "hat": "scrubcap", "jacket": "", "beard": "", "top_pat": "solid", "jacket_pat": "solid", "bottom_pat": "solid", "scarf_pat": "solid", "hat_pat": "solid", "gender": "m", "hair": "short", "top": "scrubs", "shirt": "3a8a8a", "bottom": "scrubpants", "pants": "3a8a8a", "shoes": "sneakers", "shoes_col": "f2f2f2", "hat_col": "3a8a8a"}, "f": {"skin": 1, "hair_color": 0, "acc": ["stethoscope", "mask"], "acc_col": {"stethoscope": "2a2a2a", "mask": "8ab8d8"}, "headwear": "maghnae", "hat": "scrubcap", "jacket": "", "beard": "", "top_pat": "solid", "jacket_pat": "solid", "bottom_pat": "solid", "scarf_pat": "solid", "hat_pat": "solid", "gender": "f", "hair": "bun", "scarf_col": "2a4a7a", "top": "scrubs", "shirt": "3a8a8a", "bottom": "scrubpants", "pants": "3a8a8a", "shoes": "sneakers", "shoes_col": "f2f2f2", "hat_col": "3a8a8a"}},
	"nurse": {"fa": "پرستار", "m": {"skin": 1, "hair_color": 0, "acc": ["lanyard", "watch"], "acc_col": {"lanyard": "1f6fa8", "watch": "c0c0c8"}, "headwear": "", "hat": "", "jacket": "", "beard": "stubble", "top_pat": "solid", "jacket_pat": "solid", "bottom_pat": "solid", "scarf_pat": "solid", "hat_pat": "solid", "gender": "m", "hair": "fade", "top": "scrubs", "shirt": "6aa8d8", "bottom": "scrubpants", "pants": "2a4a7a", "shoes": "sneakers", "shoes_col": "f2f2f2"}, "f": {"skin": 1, "hair_color": 0, "acc": ["lanyard"], "acc_col": {"lanyard": "1f6fa8"}, "headwear": "maghnae", "hat": "nursecap", "jacket": "", "beard": "", "top_pat": "solid", "jacket_pat": "solid", "bottom_pat": "solid", "scarf_pat": "solid", "hat_pat": "solid", "gender": "f", "hair": "bun", "scarf_col": "1e2a40", "top": "scrubs", "shirt": "f4f4f4", "bottom": "scrubpants", "pants": "1e2a40", "shoes": "sneakers", "shoes_col": "f2f2f2", "hat_col": "f4f4f4"}},
	"paramedic": {"fa": "امدادگر اورژانس", "m": {"skin": 1, "hair_color": 0, "acc": ["reflectjacket", "gloves"], "acc_col": {"reflectjacket": "d8dce0", "gloves": "1a1a1a"}, "headwear": "", "hat": "", "jacket": "paramedic", "beard": "stubble", "top_pat": "solid", "jacket_pat": "solid", "bottom_pat": "solid", "scarf_pat": "solid", "hat_pat": "solid", "gender": "m", "hair": "short", "top": "tshirt", "shirt": "1e2a40", "jacket_col": "e8501e", "bottom": "cargo", "pants": "1e2a40", "shoes": "boots", "shoes_col": "1e1a18"}, "f": {"skin": 1, "hair_color": 0, "acc": ["reflectjacket"], "acc_col": {"reflectjacket": "d8dce0"}, "headwear": "maghnae", "hat": "", "jacket": "paramedic", "beard": "", "top_pat": "solid", "jacket_pat": "solid", "bottom_pat": "solid", "scarf_pat": "solid", "hat_pat": "solid", "gender": "f", "hair": "bun", "scarf_col": "1e2a40", "top": "longsleeve", "shirt": "1e2a40", "jacket_col": "e8501e", "bottom": "cargo", "pants": "1e2a40", "shoes": "boots", "shoes_col": "1e1a18"}},
	"firefighter": {"fa": "آتش‌نشان", "m": {"skin": 1, "hair_color": 0, "acc": ["reflectfire", "gloves"], "acc_col": {"reflectfire": "d8e04a", "gloves": "1a1a1a"}, "headwear": "", "hat": "firehelmet", "jacket": "firecoat", "beard": "", "top_pat": "solid", "jacket_pat": "solid", "bottom_pat": "solid", "scarf_pat": "solid", "hat_pat": "solid", "gender": "m", "hair": "buzz", "top": "tshirt", "shirt": "1a1a1a", "jacket_col": "a8884a", "bottom": "firepants", "pants": "a8884a", "shoes": "boots", "shoes_col": "1a1a1a", "hat_col": "bf1f1f"}, "f": {"skin": 1, "hair_color": 0, "acc": ["reflectfire", "gloves"], "acc_col": {"reflectfire": "d8e04a", "gloves": "1a1a1a"}, "headwear": "maghnae", "hat": "firehelmet", "jacket": "firecoat", "beard": "", "top_pat": "solid", "jacket_pat": "solid", "bottom_pat": "solid", "scarf_pat": "solid", "hat_pat": "solid", "gender": "f", "hair": "bun", "scarf_col": "15151a", "top": "longsleeve", "shirt": "1a1a1a", "jacket_col": "a8884a", "bottom": "firepants", "pants": "a8884a", "shoes": "boots", "shoes_col": "1a1a1a", "hat_col": "bf1f1f"}},
	"soldier": {"fa": "سرباز", "m": {"skin": 1, "hair_color": 0, "acc": [], "acc_col": {}, "headwear": "", "hat": "beret", "jacket": "", "beard": "", "top_pat": "camo", "jacket_pat": "solid", "bottom_pat": "camo", "scarf_pat": "solid", "hat_pat": "solid", "gender": "m", "hair": "buzz", "top": "uniform", "shirt": "6b7a4a", "bottom": "cargo", "pants": "5a6a4a", "shoes": "boots", "shoes_col": "3a2a1e", "hat_col": "2a3a2a"}, "f": {"skin": 1, "hair_color": 0, "acc": [], "acc_col": {}, "headwear": "maghnae", "hat": "", "jacket": "uniformmanteau", "beard": "", "top_pat": "solid", "jacket_pat": "camo", "bottom_pat": "camo", "scarf_pat": "solid", "hat_pat": "solid", "gender": "f", "hair": "bun", "scarf_col": "3a4a32", "top": "formal", "shirt": "6b7a4a", "jacket_col": "6b7a4a", "bottom": "cargo", "pants": "5a6a4a", "shoes": "boots", "shoes_col": "3a2a1e"}},
	"chef": {"fa": "آشپز", "m": {"skin": 1, "hair_color": 0, "acc": ["apron"], "acc_col": {"apron": "1a1a1a"}, "headwear": "", "hat": "chefhat", "jacket": "", "beard": "goatee", "top_pat": "solid", "jacket_pat": "solid", "bottom_pat": "check", "scarf_pat": "solid", "hat_pat": "solid", "gender": "m", "hair": "short", "top": "chefjacket", "shirt": "f4f4f4", "bottom": "pants", "pants": "1a1a1e", "shoes": "sneakers", "shoes_col": "1e1a18", "hat_col": "f4f4f4"}, "f": {"skin": 1, "hair_color": 0, "acc": ["apron"], "acc_col": {"apron": "1a1a1a"}, "headwear": "maghnae", "hat": "chefhat", "jacket": "", "beard": "", "top_pat": "solid", "jacket_pat": "solid", "bottom_pat": "solid", "scarf_pat": "solid", "hat_pat": "solid", "gender": "f", "hair": "bun", "scarf_col": "f4f4f4", "top": "chefjacket", "shirt": "f4f4f4", "bottom": "pants", "pants": "1a1a1e", "shoes": "sneakers", "shoes_col": "1e1a18", "hat_col": "f4f4f4"}},
	"driver": {"fa": "راننده اسنپ / تاکسی", "m": {"skin": 1, "hair_color": 0, "acc": ["drivervest", "sunglasses"], "acc_col": {"drivervest": "1fb35a", "sunglasses": "0e0e10"}, "headwear": "", "hat": "", "jacket": "", "beard": "stubble", "top_pat": "solid", "jacket_pat": "solid", "bottom_pat": "solid", "scarf_pat": "solid", "hat_pat": "solid", "gender": "m", "hair": "short", "top": "polo", "shirt": "f2f2f2", "bottom": "jeans", "pants": "2a3550", "shoes": "sneakers", "shoes_col": "eeeeee"}, "f": {"skin": 1, "hair_color": 0, "acc": ["drivervest"], "acc_col": {"drivervest": "1fb35a"}, "headwear": "rousari", "hat": "", "jacket": "manteau", "beard": "", "top_pat": "solid", "jacket_pat": "solid", "bottom_pat": "solid", "scarf_pat": "solid", "hat_pat": "solid", "gender": "f", "hair": "long", "scarf_col": "2a3a5a", "top": "shirt", "shirt": "f2f2f2", "jacket_col": "1c1c22", "bottom": "jeans", "pants": "2a3550", "shoes": "sneakers", "shoes_col": "eeeeee"}},
	"courier": {"fa": "پیک موتوری", "m": {"skin": 1, "hair_color": 0, "acc": ["deliverybox", "gloves"], "acc_col": {"deliverybox": "e8641e", "gloves": "1a1a1a"}, "headwear": "", "hat": "cap", "jacket": "courierjacket", "beard": "", "top_pat": "solid", "jacket_pat": "solid", "bottom_pat": "solid", "scarf_pat": "solid", "hat_pat": "solid", "gender": "m", "hair": "short", "top": "tshirt", "shirt": "1a1a1a", "jacket_col": "e8641e", "bottom": "cargo", "pants": "1a1a1e", "shoes": "sneakers", "shoes_col": "1e1a18", "hat_col": "e8641e"}, "f": {"skin": 1, "hair_color": 0, "acc": ["deliverybox"], "acc_col": {"deliverybox": "e8641e"}, "headwear": "maghnae", "hat": "", "jacket": "courierjacket", "beard": "", "top_pat": "solid", "jacket_pat": "solid", "bottom_pat": "solid", "scarf_pat": "solid", "hat_pat": "solid", "gender": "f", "hair": "bun", "scarf_col": "15151a", "top": "longsleeve", "shirt": "1a1a1a", "jacket_col": "e8641e", "bottom": "cargo", "pants": "1a1a1e", "shoes": "sneakers", "shoes_col": "1e1a18"}},
	"construction": {"fa": "کارگر ساختمانی", "m": {"skin": 1, "hair_color": 0, "acc": ["hivis", "reflectvest", "gloves"], "acc_col": {"hivis": "ff7a1a", "reflectvest": "d8dce0", "gloves": "8a6a4a"}, "headwear": "", "hat": "hardhat", "jacket": "", "beard": "full", "top_pat": "solid", "jacket_pat": "solid", "bottom_pat": "solid", "scarf_pat": "solid", "hat_pat": "solid", "gender": "m", "hair": "short", "top": "longsleeve", "shirt": "8a6a4a", "bottom": "cargo", "pants": "6b5a44", "shoes": "boots", "shoes_col": "5a3a22", "hat_col": "f2c21a"}, "f": {"skin": 1, "hair_color": 0, "acc": ["hivis", "reflectvest"], "acc_col": {"hivis": "ff7a1a", "reflectvest": "d8dce0"}, "headwear": "maghnae", "hat": "hardhat", "jacket": "uniformmanteau", "beard": "", "top_pat": "solid", "jacket_pat": "solid", "bottom_pat": "solid", "scarf_pat": "solid", "hat_pat": "solid", "gender": "f", "hair": "bun", "scarf_col": "15151a", "top": "longsleeve", "shirt": "8a6a4a", "jacket_col": "50505a", "bottom": "cargo", "pants": "6b5a44", "shoes": "boots", "shoes_col": "5a3a22", "hat_col": "f2c21a"}},
	"mechanic": {"fa": "مکانیک", "m": {"skin": 1, "hair_color": 0, "acc": ["gloves"], "acc_col": {"gloves": "1a1a1a"}, "headwear": "", "hat": "capback", "jacket": "", "beard": "mustache", "top_pat": "solid", "jacket_pat": "solid", "bottom_pat": "solid", "scarf_pat": "solid", "hat_pat": "solid", "gender": "m", "hair": "medium", "top": "tshirt", "shirt": "5a5a66", "bottom": "overalls", "pants": "2f4f7a", "shoes": "boots", "shoes_col": "1e1a18", "hat_col": "bf1f1f"}, "f": {"skin": 1, "hair_color": 0, "acc": ["gloves"], "acc_col": {"gloves": "1a1a1a"}, "headwear": "maghnae", "hat": "", "jacket": "uniformmanteau", "beard": "", "top_pat": "solid", "jacket_pat": "solid", "bottom_pat": "solid", "scarf_pat": "solid", "hat_pat": "solid", "gender": "f", "hair": "bun", "scarf_col": "15151a", "top": "longsleeve", "shirt": "5a5a66", "jacket_col": "2f4f7a", "bottom": "pants", "pants": "2f4f7a", "shoes": "boots", "shoes_col": "1e1a18"}},
	"shopkeeper": {"fa": "مغازه‌دار", "m": {"skin": 1, "hair_color": 0, "acc": ["apron", "watch"], "acc_col": {"apron": "6b5040", "watch": "c0c0c8"}, "headwear": "", "hat": "", "jacket": "", "beard": "trimmed", "top_pat": "solid", "jacket_pat": "solid", "bottom_pat": "solid", "scarf_pat": "solid", "hat_pat": "solid", "gender": "m", "hair": "short", "top": "shirt", "shirt": "c8d8ec", "bottom": "pants", "pants": "4a4a52", "shoes": "loafers", "shoes_col": "5a3a22"}, "f": {"skin": 1, "hair_color": 0, "acc": ["apron"], "acc_col": {"apron": "6b5040"}, "headwear": "rousari", "hat": "", "jacket": "manteau", "beard": "", "top_pat": "solid", "jacket_pat": "solid", "bottom_pat": "solid", "scarf_pat": "solid", "hat_pat": "solid", "gender": "f", "hair": "long", "scarf_col": "6b2a3a", "top": "shirt", "shirt": "e8e0d0", "jacket_col": "3a3a40", "bottom": "pants", "pants": "1a1a1e", "shoes": "loafers", "shoes_col": "5a3a22"}},
	"security": {"fa": "نگهبان", "m": {"skin": 1, "hair_color": 0, "acc": ["badge", "dutybelt"], "acc_col": {"badge": "c0c0c8", "dutybelt": "1a1a1a"}, "headwear": "", "hat": "guardcap", "jacket": "", "beard": "stubble", "top_pat": "solid", "jacket_pat": "solid", "bottom_pat": "solid", "scarf_pat": "solid", "hat_pat": "solid", "gender": "m", "hair": "buzz", "top": "uniform", "shirt": "1e2a40", "bottom": "uniformpants", "pants": "1a1a1e", "shoes": "boots", "shoes_col": "1e1a18", "hat_col": "1e2a40"}, "f": {"skin": 1, "hair_color": 0, "acc": ["badge", "dutybelt"], "acc_col": {"badge": "c0c0c8", "dutybelt": "1a1a1a"}, "headwear": "maghnae", "hat": "", "jacket": "uniformmanteau", "beard": "", "top_pat": "solid", "jacket_pat": "solid", "bottom_pat": "solid", "scarf_pat": "solid", "hat_pat": "solid", "gender": "f", "hair": "bun", "scarf_col": "15151a", "top": "formal", "shirt": "1e2a40", "jacket_col": "1e2a40", "bottom": "uniformpants", "pants": "1a1a1e", "shoes": "boots", "shoes_col": "1e1a18"}},
	"bankclerk": {"fa": "کارمند بانک", "m": {"skin": 1, "hair_color": 0, "acc": ["tie", "lanyard"], "acc_col": {"tie": "1e2a40", "lanyard": "1f6fa8"}, "headwear": "", "hat": "", "jacket": "blazer", "beard": "", "top_pat": "solid", "jacket_pat": "solid", "bottom_pat": "solid", "scarf_pat": "solid", "hat_pat": "solid", "gender": "m", "hair": "slick", "top": "formal", "shirt": "f2f2f2", "jacket_col": "1e2a40", "bottom": "pants", "pants": "1e2a40", "shoes": "formalshoes", "shoes_col": "1e1a18"}, "f": {"skin": 1, "hair_color": 0, "acc": ["lanyard"], "acc_col": {"lanyard": "1f6fa8"}, "headwear": "maghnae", "hat": "", "jacket": "manteau", "beard": "", "top_pat": "solid", "jacket_pat": "solid", "bottom_pat": "solid", "scarf_pat": "solid", "hat_pat": "solid", "gender": "f", "hair": "bun", "scarf_col": "1e2a40", "top": "formal", "shirt": "f2f2f2", "jacket_col": "1e2a40", "bottom": "pants", "pants": "1a1a1e", "shoes": "formalshoes", "shoes_col": "1e1a18"}},
	"teacher": {"fa": "معلم", "m": {"skin": 1, "hair_color": 0, "acc": ["glasses"], "acc_col": {"glasses": "3a2a1e"}, "headwear": "", "hat": "", "jacket": "sport", "beard": "trimmed", "top_pat": "solid", "jacket_pat": "solid", "bottom_pat": "solid", "scarf_pat": "solid", "hat_pat": "solid", "gender": "m", "hair": "short", "top": "shirt", "shirt": "c8d8ec", "jacket_col": "6b5040", "bottom": "pants", "pants": "4a4a52", "shoes": "loafers", "shoes_col": "5a3a22"}, "f": {"skin": 1, "hair_color": 0, "acc": ["glasses"], "acc_col": {"glasses": "1a1a1a"}, "headwear": "maghnae", "hat": "", "jacket": "manteau", "beard": "", "top_pat": "solid", "jacket_pat": "solid", "bottom_pat": "solid", "scarf_pat": "solid", "hat_pat": "solid", "gender": "f", "hair": "bun", "scarf_col": "15151a", "top": "shirt", "shirt": "e8e0d0", "jacket_col": "3a3a40", "bottom": "pants", "pants": "1a1a1e", "shoes": "loafers", "shoes_col": "1e1a18"}},
	"prisoner": {"fa": "زندانی", "m": {"skin": 1, "hair_color": 0, "acc": [], "acc_col": {}, "headwear": "", "hat": "", "jacket": "", "beard": "stubble", "top_pat": "stripes", "jacket_pat": "solid", "bottom_pat": "stripes", "scarf_pat": "solid", "hat_pat": "solid", "gender": "m", "hair": "buzz", "top": "prison", "shirt": "6a7a96", "bottom": "prisonpants", "pants": "6a7a96", "shoes": "slippers", "shoes_col": "1a1a1a"}, "f": {"skin": 1, "hair_color": 0, "acc": [], "acc_col": {}, "headwear": "maghnae", "hat": "", "jacket": "prisonmanteau", "beard": "", "top_pat": "solid", "jacket_pat": "stripes", "bottom_pat": "stripes", "scarf_pat": "solid", "hat_pat": "solid", "gender": "f", "hair": "bun", "scarf_col": "15151a", "top": "prison", "shirt": "6a7a96", "jacket_col": "6a7a96", "bottom": "prisonpants", "pants": "6a7a96", "shoes": "slippers", "shoes_col": "1a1a1a"}},
	"hacker": {"fa": "هکر", "m": {"skin": 1, "hair_color": 0, "acc": ["facemask", "gloves"], "acc_col": {"facemask": "f2f2f2", "gloves": "1a1a1a"}, "headwear": "", "hat": "", "jacket": "", "beard": "", "top_pat": "solid", "jacket_pat": "solid", "bottom_pat": "solid", "scarf_pat": "solid", "hat_pat": "solid", "gender": "m", "hair": "medium", "top": "hoodup", "shirt": "1a1a1a", "bottom": "cargo", "pants": "1a1a1e", "shoes": "hightops", "shoes_col": "1e1a18"}, "f": {"skin": 1, "hair_color": 0, "acc": ["facemask"], "acc_col": {"facemask": "f2f2f2"}, "headwear": "maghnae", "hat": "", "jacket": "", "beard": "", "top_pat": "solid", "jacket_pat": "solid", "bottom_pat": "solid", "scarf_pat": "solid", "hat_pat": "solid", "gender": "f", "hair": "bun", "scarf_col": "15151a", "top": "hoodup", "shirt": "1a1a1a", "bottom": "jeans", "pants": "1a1a1e", "shoes": "hightops", "shoes_col": "1e1a18"}},
	"smuggler": {"fa": "قاچاقچی", "m": {"skin": 1, "hair_color": 0, "acc": ["sunglasses"], "acc_col": {"sunglasses": "0e0e10"}, "headwear": "", "hat": "", "jacket": "trench", "beard": "full", "top_pat": "solid", "jacket_pat": "solid", "bottom_pat": "solid", "scarf_pat": "solid", "hat_pat": "solid", "gender": "m", "hair": "slick", "top": "formal", "shirt": "1a1a1e", "jacket_col": "1c1c22", "bottom": "pants", "pants": "1a1a1e", "shoes": "boots", "shoes_col": "1e1a18"}, "f": {"skin": 1, "hair_color": 0, "acc": ["sunglasses"], "acc_col": {"sunglasses": "0e0e10"}, "headwear": "shawl", "hat": "", "jacket": "trench", "beard": "", "top_pat": "solid", "jacket_pat": "solid", "bottom_pat": "solid", "scarf_pat": "solid", "hat_pat": "solid", "gender": "f", "hair": "long", "scarf_col": "15151a", "top": "formal", "shirt": "1a1a1e", "jacket_col": "1c1c22", "bottom": "pants", "pants": "1a1a1e", "shoes": "boots", "shoes_col": "1e1a18"}},
	"forger": {"fa": "جاعل اسناد / منشی", "m": {"skin": 1, "hair_color": 0, "acc": ["glasses", "watch"], "acc_col": {"glasses": "d4a640", "watch": "d4a640"}, "headwear": "", "hat": "", "jacket": "vest", "beard": "mustache", "top_pat": "solid", "jacket_pat": "solid", "bottom_pat": "solid", "scarf_pat": "solid", "hat_pat": "solid", "gender": "m", "hair": "short", "top": "formal", "shirt": "e8e0d0", "jacket_col": "3a2a1e", "bottom": "pants", "pants": "3a2a1e", "shoes": "loafers", "shoes_col": "5a3a22"}, "f": {"skin": 1, "hair_color": 0, "acc": ["glasses"], "acc_col": {"glasses": "d4a640"}, "headwear": "rousari", "hat": "", "jacket": "manteau", "beard": "", "top_pat": "solid", "jacket_pat": "solid", "bottom_pat": "solid", "scarf_pat": "solid", "hat_pat": "solid", "gender": "f", "hair": "bun", "scarf_col": "3a2a1e", "top": "formal", "shirt": "e8e0d0", "jacket_col": "3a2a1e", "bottom": "pants", "pants": "1a1a1e", "shoes": "loafers", "shoes_col": "5a3a22"}},
}

const META_EXISTING := {"coat": {"long_coat": true}, "manteau": {"long_coat": true}}

static func meta(id: String) -> Dictionary:
	var it: Array = item(id)
	if it.size() > 8:
		return it[8]
	return META_EXISTING.get(id, {})

static func is_role_only(id: String) -> bool:
	return meta(id).get("role_only", false) or id in ROLE_ONLY

static func jobs_of(id: String) -> Array:
	var j = meta(id).get("job", [])
	return j if typeof(j) == TYPE_ARRAY else [j]


const HAIR_ORDER := ["short", "buzz", "fade", "quiff", "slick", "spiky", "medium", "curly", "afro", "mullet", "bob", "long",
	"longcurly", "ponytail", "braid", "bun", "bald"]
const HAIR_ORDER_F := ["long", "bun", "ponytail", "braid", "bob", "longcurly", "medium", "curly", "short", "afro", "slick", "quiff",
	"mullet", "spiky", "fade", "buzz", "bald"]
const BEARD_ORDER := ["", "stubble", "mustache", "goatee", "chinstrap", "trimmed", "full", "longbeard"]
const OLD_HAIR := ["short", "long", "bald", "curly"]           # v0.1 hair_style ints
const OLD_BEARD := ["", "stubble", "mustache", "goatee", "full"]

## Long robe-like pieces (they use the knee-length jacket_manteau mesh or cover the whole body).
## They are female styles, except the lab coat which only appears on doctors/nurses (role_look).
const LONG_PIECES := ["coat", "manteau", "labcoat", "chador"]
const ROLE_ONLY := ["labcoat"]

static func is_long(id: String) -> bool:
	return id in LONG_PIECES or meta(id).get("long_coat", false)

static func item(id: String) -> Array:
	return ITEMS.get(id, [])

static func fits(id: String, gender: String) -> bool:
	var it: Array = item(id)
	if it.is_empty():
		return false
	return it[5] == "" or it[5] == gender

static func items_for(slot: String, gender: String) -> Array:
	var out := []
	if slot == "hair":
		for h in (HAIR_ORDER if gender == "m" else HAIR_ORDER_F):
			out.append(h)
		return out
	if slot == "beard":
		return BEARD_ORDER.duplicate() if gender == "m" else []
	for id in ITEMS:
		var it: Array = ITEMS[id]
		if it[0] == slot and (it[5] == "" or it[5] == gender):
			if gender == "m" and is_long(id):
				continue        # long robe-like coats are worn only by women (and by roles in role_look)
			out.append(id)
	return out

static func name_fa(id: String) -> String:
	if id == "":
		return "هیچ"
	var it: Array = item(id)
	return it[2] if not it.is_empty() else id

static func price(id: String) -> int:
	var it: Array = item(id)
	return int(it[4]) if not it.is_empty() else 0

static func colors(id: String) -> Array:
	var it: Array = item(id)
	return it[6] if not it.is_empty() else []

static func patterns(id: String) -> Array:
	var it: Array = item(id)
	return it[7] if not it.is_empty() else ["solid"]

static func tex_for(id: String, pattern: String) -> String:
	if pattern != "" and pattern != "solid" and PATTERNS.has(pattern):
		return PATTERNS[pattern][1]
	var it: Array = item(id)
	return it[3] if not it.is_empty() else "weave"

# ---------------------------------------------------------------- role outfits
## Every NPC uses the same modular system as the player.
const ROLE_ALIASES := {"cook": "chef", "clerk": "bankclerk"}

static func role_look(role: String, rng: RandomNumberGenerator) -> Dictionary:
	var r2: String = ROLE_ALIASES.get(role, role)
	if ROLE_OUTFITS.has(r2):
		var base: Dictionary = Humanoid.random_look(rng, 0.45)
		var g: String = base.gender
		var o2: Dictionary = (ROLE_OUTFITS[r2][g] as Dictionary).duplicate(true)
		o2["skin"] = base.skin
		o2["hair_color"] = base.hair_color
		o2["role"] = r2
		if g == "m" and rng.randf() < 0.5:
			o2["beard"] = base.get("beard", o2.get("beard", ""))
		return o2
	var o: Dictionary = Humanoid.random_look(rng, 0.45)
	var f: bool = o.gender == "f"
	match role:
		"doctor":
			o["role"] = "doctor"
			o["jacket"] = "labcoat"; o["jacket_col"] = "f4f4f4"; o["top"] = "formal"; o["shirt"] = "c8d8ec"
			o["bottom"] = "pants"; o["pants"] = "2a3550"; o["shoes"] = "formalshoes"; o["acc"] = ["glasses"] if rng.randf() < 0.5 else []
			if f: o["headwear"] = "maghnae"; o["scarf_col"] = "2a3a5a"
		"nurse":
			o["role"] = "nurse"
			o["jacket"] = "labcoat"; o["jacket_col"] = ["d8ecf0", "a8d8c8", "f4f4f4"][rng.randi() % 3]
			o["bottom"] = "pants"; o["pants"] = "f2f2f2"; o["shoes"] = "sneakers"; o["shoes_col"] = "f2f2f2"; o["acc"] = []
			if f: o["headwear"] = "maghnae"; o["scarf_col"] = "15151a"
		"police":
			o["top"] = "formal"; o["shirt"] = "3a4a3a"; o["jacket"] = ""; o["bottom"] = "pants"; o["pants"] = "2a3a2a"
			o["shoes"] = "boots"; o["shoes_col"] = "1e1a18"; o["hat"] = "cap"; o["hat_col"] = "2a3a2a"; o["acc"] = ["sunglasses"] if rng.randf() < 0.3 else []
			if f: o["headwear"] = "maghnae"; o["scarf_col"] = "15151a"; o["hat"] = ""
		"instructor":
			o["top"] = "polo"; o["shirt"] = "f2f2f2"; o["jacket"] = "vest"; o["jacket_col"] = "1e2a40"
			o["bottom"] = "pants"; o["pants"] = "2a3550"; o["shoes"] = "loafers"; o["acc"] = ["watch", "glasses"]
			if f: o["headwear"] = "maghnae"; o["scarf_col"] = "2a3a5a"; o["jacket"] = "manteau"
		"shopkeeper":
			o["top"] = ["shirt", "polo", "longsleeve"][rng.randi() % 3]; o["jacket"] = "vest" if rng.randf() < 0.4 else ""
			o["bottom"] = "pants"; o["shoes"] = "loafers"; o["acc"] = ["watch"] if rng.randf() < 0.5 else []
			if f: o["jacket"] = "manteau"
		"cook":
			o["top"] = "tshirt"; o["shirt"] = "f2f2f2"; o["jacket"] = ""; o["bottom"] = "pants"; o["pants"] = "1a1a1e"
			o["hat"] = "bandana"; o["hat_col"] = "f2f2f2"; o["acc"] = []
			if f: o["headwear"] = "maghnae"; o["scarf_col"] = "f2f2f2"; o["hat"] = ""
		"driver":
			o["top"] = ["shirt", "polo", "tshirt"][rng.randi() % 3]; o["acc"] = ["sunglasses"] if rng.randf() < 0.4 else ["watch"]
		"clerk":
			o["top"] = "formal"; o["jacket"] = "blazer" if not f else "manteau"; o["bottom"] = "pants"; o["shoes"] = "formalshoes"
			o["acc"] = ["tie"] if not f and rng.randf() < 0.6 else []
		"mosque":
			o["top"] = "shirt"; o["shirt"] = ["f2f2f2", "c9b48a", "5a5a66"][rng.randi() % 3]; o["jacket"] = ""; o["bottom"] = "pants"
			o["hat"] = ""; o["acc"] = []
			if f: o["headwear"] = "chador"
	return o
