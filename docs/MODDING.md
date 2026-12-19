# ماد‌سازی برای تهران بی‌مرز (Modding guide)

ماد یک پوشه است با یک فایل `mod.json`. بازی موقع اجرا همهٔ مادها را از این دو جا پیدا می‌کند:

| جا | توضیح |
| --- | --- |
| `res://mods/<id>/` | مادهای همراه بازی (مثل `example_balal`) |
| `user://mods/<id>/` | مادهایی که بازیکن نصب می‌کند |

در بازی: **منو ← مادها**. آنجا می‌شود هر ماد را فعال/غیرفعال کرد (بعد از اجرای دوبارهٔ بازی اعمال می‌شود)، یک ماد را از **لینک فایل zip** نصب کرد، و روی کامپیوتر پوشهٔ مادها را باز کرد.

> ⚠️ ماد اسکریپتی (GDScript) به همهٔ بازی دسترسی دارد. فقط مادهایی را نصب کن که به سازنده‌اش اعتماد داری.

## ۱) ساده‌ترین ماد: فقط داده (بدون برنامه‌نویسی)

```json
{
  "id": "my_first_mod",
  "name": "اولین ماد من",
  "version": "1.0",
  "author": "اسم تو",
  "description": "یک خوراکی تازه و چند سؤال درسی",
  "game_version": "0.6",
  "enabled_by_default": true,

  "items": {
    "lavashak": {"name": "لواشک", "kind": "food", "food": 8, "energy": 3, "price": 5000}
  },
  "shop_items": {
    "super": [{"id": "lavashak", "name": "لواشک", "price": 5000, "desc": "در کیف", "bag": true}]
  },
  "questions": {
    "farsi2": [["«گلستان» را چه کسی نوشت؟", "سعدی", "حافظ", "فردوسی", "مولوی"]]
  },
  "tips": {"bazaar": "متن راهنمایی که بار اول ورود به بازار نشان داده می‌شود"},
  "messages": [["بقالی محل", "لواشک تازه رسید!"]]
}
```

| کلید | کار |
| --- | --- |
| `items` | کالای تازه. `kind`: `food`، `drink`، `med` یا `goods`. عددها: `food` (سیری)، `drink` (آب بدن)، `energy`، `heal`، `price` |
| `shop_items` | کالا به منوی یک مغازه اضافه می‌کند. شناسهٔ مغازه‌ها در `game/scripts/shop_catalog.gd` (`CAT`) است: مثلاً `super`، `ajil`، `attari`، `farsh`، `mive`، `kababi`. `"bag": true` یعنی می‌رود توی کیف |
| `questions` | سؤال درسی. کلید = درس + مرحله: درس‌ها `farsi`، `negaresh`، `quran`، `math`، `science`، `dini`، `social`، `arabi`، `english`، `other`؛ مرحله ۱ (پایه ۱–۳)، ۲ (۴–۶)، ۳ (۷–۹)، ۴ (۱۰–۱۲). هر سؤال: `[سؤال، جواب درست، غلط، غلط، غلط]` |
| `tips` | متن راهنمای ورود به یک ساختمان (`supermarket`، `bazaar`، `k12`، `mosque`، …) |
| `messages` | پیام‌هایی که اول بازی جدید روی گوشی می‌آید |

## ۲) ماد اسکریپتی (GDScript)

در `mod.json` بنویس `"script": "main.gd"`. فایل اسکریپت:

```gdscript
extends RefCounted

var api: ModAPI

func _mod_ready(p_api: ModAPI) -> void:      # شهر ساخته شده
	api = p_api
	var at := Vector3(-66, 0.15, 16)
	api.place_box(Vector3(1.6, 0.9, 0.8), at, Color(0.55, 0.35, 0.2))
	api.add_interaction(at + Vector3(0, 1, 1.2), Vector3(2.4, 2, 1.6), "خرید بلال", _open)

func _open() -> void:
	api.open_shop("دکهٔ بلال", "«بلال داغ!»",
		[{"id": "balal", "name": "بلال", "price": 15000}],
		func(it): api.give("balal"))

func _on_game_start(p_api: ModAPI) -> void:  # بازی جدید شروع شد
	pass

func _on_new_day(day: int) -> void:         # نیمه‌شب
	pass
```

### ModAPI

| تابع | کار |
| --- | --- |
| `toast(text)` | پیام کوتاه پایین صفحه |
| `message(from, text)` | پیام روی گوشی بازی |
| `add_item(id, def)` / `add_shop_items(shop_id, items)` / `add_questions(key, qs)` | مثل بخش داده‌ای بالا، از داخل اسکریپت |
| `place_model(path, pos, yaw, collider)` | گذاشتن مدل `.glb` (داخل پوشهٔ ماد یا `res://`) یا صحنهٔ `.tscn` در شهر |
| `place_box(size, pos, color, solid)` | جعبهٔ رنگی برای نمونه‌سازی سریع |
| `add_interaction(pos, size, prompt, on_use)` | جایی که وقتی بازیکن آنجا بایستد دکمه با متن `prompt` می‌آید |
| `open_shop(title, greeting, items, on_buy)` | منوی خرید با ظاهر خود بازی؛ پول کم می‌کند و بعد `on_buy(item)` |
| `give(id, n)` / `money()` / `add_money(v, reason)` | کیف و پول بازیکن |
| `player_position()` / `day()` / `minutes()` | جای بازیکن و ساعت بازی |
| `main`، `city`، `hud` | برای کارهای عمیق‌تر (همهٔ اسکریپت‌های `game/scripts`) |

مختصات: خیابان ولیعصر در امتداد محور x روی z=0 است؛ ایستگاه اتوبوس حدود (−60، 0، 16). نقشهٔ کامل در `game/scripts/city.gd` (`XROADS`، `ZROADS`، `_reserve_specials`).

## ۳) عوض کردن مدل‌ها و تکسچرها (pack)

برای «بهتر کردن» خود بازی می‌شود فایل‌های `res://` را عوض کرد: در Godot 4.3 یک پروژهٔ خالی بساز، فایل‌ها را با **همان مسیر** بازی بگذار (مثلاً `res://assets/v3/buildings/interior_k12.glb`)، از Project → Export یک `.pck` بگیر و در `mod.json` بنویس `"pck": "my_assets.pck"`. پک قبل از ساخت شهر بار می‌شود و فایل‌های هم‌مسیر را جایگزین می‌کند.

## ۴) نصب و پخش

* پوشهٔ ماد را zip کن (`mod.json` در ریشهٔ zip یا داخل یک پوشه) و روی گیت‌هاب یا هر جای دیگر بگذار.
* در بازی: منو ← مادها ← «نصب ماد از لینک» ← لینک مستقیم zip.
* روی کامپیوتر: پوشه را در `user://mods/` کپی کن (دکمهٔ «باز کردن پوشهٔ مادها»).

## ۵) کمک به خود بازی

اگر ایده یا تغییرت برای همه خوب است، به جای ماد یک Pull Request بفرست: شاخه بساز، تست را اجرا کن (`godot --headless --path game res://scenes/Main.tscn -- smoke part1` و `part2`) و قانون `docs/TASKS.md` را رعایت کن. مدل‌ها باید از روی عکس واقعی در Blender ساخته شوند (`asset_tools/`).

---

*English summary:* a mod is a folder with `mod.json` in `res://mods/` (shipped) or `user://mods/` (installed). Data keys: `items`, `shop_items`, `questions`, `tips`, `messages`; `script` points at a GDScript with optional `_mod_ready(api)`, `_on_game_start(api)`, `_on_new_day(day)`; `pck` loads a resource pack that can replace game files. Install from a zip URL in Menu → Mods. Script mods have full access — install only trusted mods. API reference: `game/scripts/mod_api.gd`; loader: `game/scripts/mod_loader.gd`; example: `game/mods/example_balal/`.

## رویدادها (v0.9) — `events`
هر ماد می‌تواند رویداد زمان‌دار بسازد (نمونهٔ کامل: `game/mods/event_yalda/mod.json`):
- `when`: `real_dates` (بازهٔ ماه/روز تقویم میلادی گوشی، مثل `[[12,20],[12,22]]`)، `game_year_day` (روزهای سال تحصیلی بازی ۰ تا ۳۴)، `game_days` (روز مطلق بازی)، `hours` (مثل `[17,3]` یعنی ۱۷ تا ۳ بامداد).
- `toast` و `message` (یک بار در هر شب رویداد).
- `home_model`: شناسهٔ مدل GLB در `assets/v3/items/` که روی میز هال خانه چیده می‌شود (با .pck می‌توانی مدل خودت را بیاوری).
- `decor.lanterns`: رنگ ریسه‌های چراغ بالای خیابان.
- `menu.actions`: کارهای کنار سفره؛ `effects` (hunger/thirst/energy/health/money)، `give` (وسیله به کیف)، `once_per_night`، `texts` (یک متن تصادفی، مثل فال)، `share_online` (متن در چت آنلاین هم فرستاده می‌شود).
