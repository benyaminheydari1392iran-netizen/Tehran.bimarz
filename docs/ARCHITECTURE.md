# معماری کد — تهران بی‌مرز

این سند توضیح می‌دهد بازی چطور ساخته شده: صحنه‌ها، autoloadها، نقش هر اسکریپت، جریان داده، سیگنال‌ها، و این‌که مغازه‌ها/شغل‌ها/نیازها و assetها چطور کار می‌کنند.

> وضعیت: نسخهٔ 0.3 (در حال یکپارچه‌سازی). مسیرها نسبت به پوشهٔ پروژهٔ Godot (`res://`) هستند. شماره‌خط‌ها عمداً نیامده چون زود عوض می‌شوند؛ اسم تابع‌ها را جست‌وجو کنید.

---

## ۱. تصویر کلی

```
                    ┌──────────────────────────────┐
   autoload ──────► │ GameState (game_state.gd)    │  وضعیت بازیکن، پول، نیازها، کیف، ذخیره
                    │ Network   (network.gd)       │  آنلاین آزمایشی (WebSocket 7860)
                    └──────────────┬───────────────┘
                                   │ (همه می‌خوانند/می‌نویسند)
 Main.tscn ──► Main (main.gd) ─────┼──────────────────────────────────────────┐
                 │  مغز بازی: حلقهٔ زمان، نیازها، مغازه، شغل، آزمون، خواب،  │
                 │  بیمارستان، دست/آیتم، پلیس، ذخیرهٔ خودکار                 │
     ┌───────────┼──────────┬───────────┬──────────┬───────────┐           │
     ▼           ▼          ▼           ▼          ▼           ▼           │
  HUD         City        NPCs       Player      Car[]      Weapons        │
 (hud.gd)   (city.gd)   (npcs.gd)  (player.gd) (car.gd)  (weapons.gd)      │
   │  UI       │ شهر،       │ عابر،     │ حرکت،      │ فیزیک      │ شلیک،      │
   │  ۲بعدی    │ مغازه،     │ ترافیک،   │ دوربین،    │ ماشین،     │ ضربه،       │
   │           │ Prop[]     │ پلیس      │ Humanoid   │ در، داخل   │ ستاره‌ها    │
   ▼           ▼            ▼           ▼                                     │
 Dresser     Prop        Humanoid ◄── Wardrobe (کاتالوگ لباس)                 │
 MapView    (prop.gd)   (humanoid.gd)  ArmPose (ژست دست)                     │
 UiKit/UiIcon            Items (آیتم در دست) ◄── AssetHook (بارگذاری GLB) ◄──┘
 Joystick
```

- **فقط یک صحنه** وجود دارد: `res://scenes/Main.tscn` که فقط یک `Node3D` با اسکریپت `main.gd` است. **همهٔ** شهر، UI، شخصیت‌ها و ماشین‌ها با کد ساخته می‌شوند (procedural). مزیت: فایل صحنهٔ بزرگ و merge-conflict نداریم؛ عیب: برای دیدن چیزی باید بازی را اجرا کرد.
- رندرر: `gl_compatibility` (OpenGL ES 3 روی اندروید). اندازهٔ پایه ۱۲۸۰×۷۲۰، `stretch=canvas_items`، `aspect=expand`، جهت افقی.
- فونت پیش‌فرض UI: Vazirmatn. همهٔ متن‌ها فارسی و راست‌به‌چپ؛ اعداد با `GameState.fa_num()` / `fa_money()` به رقم فارسی تبدیل می‌شوند.

## ۲. Autoloadها (`project.godot` ← `[autoload]`)

| نام | فایل | نقش |
|---|---|---|
| `GameState` | `scripts/game_state.gd` | **منبع حقیقت** برای همهٔ وضعیت بازیکن: نام، ظاهر (`appearance`)، پول بانکی (`money`) و نقد (`cash`)، روز و ساعت، `hunger/thirst/energy/health`، گواهینامه، کیف (`inventory`)، آیتم در دست (`held`)، مهمات، ستاره‌های پلیس (`wanted`)، محتوای یخچال، پیام‌ها، tipهای دیده‌شده. همچنین حساب‌های محلی و ذخیره/بارگذاری. |
| `Network` | `scripts/network.gd` | آنلاین **آزمایشی** با WebSocket روی پورت `7860` (پروتکل ۲): میزبان داخل بازی، اتصال با آدرس، سرور اختصاصی با `-- --server`. موقعیت، جهت، ظاهر و نام را همگام می‌کند؛ بقیه محلی است. (autoload قدیمی `Net`/ENet در 0.4 حذف شد.) |

سیگنال‌های `GameState`: `money_changed(v)`, `message_received(msg)`, `toast(text)`, `stats_changed`.

## ۳. اسکریپت‌ها یکی‌یکی

### هستهٔ بازی
| فایل | کلاس | نقش |
|---|---|---|
| `main.gd` | (ریشهٔ Main) | **ارکستراتور.** در `_ready` به ترتیب: ورودی‌ها (`_setup_input`)، محیط/نور/آسمان، `HUD`، `City.build()`، `NPCs.spawn()`، ماشین‌ها، ادغام مش‌های ثابت (`_merge_static`, `_optimize`)، نقاط سوار کردن اسنپ، `Player`، `Weapons`، اتصال سیگنال Propها، سپس منوی اصلی. در `_process`: زمان و نیازها (`_advance_time`)، روز/شب (`_update_env`)، کنترل‌ها، دست/سلاح/Prop (`_update_v3`)، منطقه‌ها (`_update_zones`)، آموزش، آزمون عملی، اسنپ، ذخیرهٔ خودکار هر ۶۰ ثانیه. ثابت‌های `SHOP_ITEMS` (کالای هر مغازه) و `QUESTIONS` (سؤال‌های آیین‌نامه) اینجا هستند. |
| `game_state.gd` | autoload | بالا توضیح داده شد. |
| `player.gd` | `Player` (CharacterBody3D) | حرکت با جوی‌استیک/کیبورد، دویدن، پرش، جاذبه، آسیب سقوط (`injured`)، دوربین سوم‌شخص با `SpringArm3D` و اول‌شخص (`toggle_camera`)، سوار/پیاده شدن (`enter_vehicle`/`exit_vehicle`)، نشستن، نگه‌داشتن آیتم در دست (`hold`/`drop_held`)، نشانه‌گیری و لگد سلاح. مدل ظاهری یک `Humanoid` است. |
| `car.gd` | `Car` (VehicleBody3D) | ماشین قابل رانندگی. مدل را اول از `res://assets/v3/cars/<v3_id>.glb` می‌گیرد، اگر نبود از Kenney (`res://assets/cars/<model>.glb`, مقیاس ۱٫۳). چرخ‌ها با پیشوند `wheel`، درها `door_l`/`door_r` (اگر در GLB نبود، در جایگزین می‌سازد)، فرمان، داخل ماشین، چراغ‌ها، سرعت‌سنج. سیگنال `crashed(impact)`. |
| `weapons.gd` | `Weapons` (Node) | جدول `STATS` (خشاب، سرعت شلیک، پخش، لگد، برد، خودکار، ساچمه). شلیک hitscan، فلش دهانه، ضربهٔ سرد، خشاب‌گذاری، ترساندن مردم و بالا بردن ستاره‌های پلیس (`_crime`). **غیرخشن:** آدم‌ها می‌افتند و بلند می‌شوند. |
| `smoke_test.gd` | — | تست خودکار؛ با `-- smoke` اجرا می‌شود (و `-- shots` برای اسکرین‌شات با xvfb). در export حذف می‌شود (`exclude_filter`). مسیر اسکرین‌شات‌ها داخلش hard-code شده. |

### شهر و دنیا
| فایل | کلاس | نقش |
|---|---|---|
| `city.gd` | `City` (Node3D) | سازندهٔ procedural محله. `build()` مراحل `BUILD_STEPS` را صدا می‌زند: زمین و بلوک‌ها، خط‌کشی، ساختمان‌های ویژه (مغازه‌ها، آموزشگاه، بیمارستان، مسافرخانه، ایستگاه)، ساختمان‌های عمومی، کوچهٔ بن‌بست (فروشندهٔ سلاح)، پارک لاله، درخت و چراغ، جوی آب، مبلمان شهری (دکه، عابربانک، تابلو)، چراغ راهنمایی، حاشیه و نشانه‌ها (میلاد/آزادی/البرز)، سپس `_flush_batches` (MultiMesh برای پنجره، بالکن، درخت…) و `_make_loops` (مسیر عابر و ترافیک). خروجی‌ها: `points` (نقاط نام‌دار مثل `bus`, `hospital`, `hostel`, `gun_dealer`)، `interactables` (Area3Dها)، `props` (Propها)، `traffic_loops`, `sidewalk_loops`، `shopkeepers`. ابعاد دنیا: `LIMX=125`, `LIMZ=95`. |
| `npcs.gd` | `NPCs` | عابرها روی حلقه‌های پیاده‌رو، ماشین‌های ترافیک (با راننده)، پلیس و آمبولانس با چراغ گردان، رعایت چراغ راهنمایی، فرار از صدای شلیک، تعقیب بازیکن تحت تعقیب. سیگنال‌ها: `player_hit(dmg)` (ماشین به بازیکن زد)، `arrest` (پلیس گرفت). |
| `prop.gd` | `Prop` (Node3D) | **وسایل تعاملی**: `fridge, toaster, kettle, tv, console, sofa, bed, atm, gun_dealer, target, kiosk`. ساخت با `Prop.create(kind, parent, pos, yaw)`. ظاهر از `res://assets/v3/items/<kind>.glb` (اگر نبود، placeholder با کد). `actions(main)` لیست دکمه‌های زمینه‌ای را برمی‌گرداند (مثلاً «باز کردن یخچال»)، `do_action(id, main)` اجرا می‌کند و قطعات متحرک را tween می‌کند. سیگنال `used(prop, action)`. |
| `mat.gd` | `Mat` | کارخانهٔ متریال و مش: `tex()` (بافت Poly Haven با tint/tiling)، `col()`, `glass()`, `box()`, `cyl()`, `sphere()`, `label3d()`, `multibox()`/`multimesh()`. |
| `map_view.gd` | `MapView` (Control) | نقشهٔ ۲بعدی (مینی‌مپ و نقشهٔ بزرگ) که از `main.map_markers` و موقعیت بازیکن می‌کشد. |

### شخصیت و لباس
| فایل | کلاس | نقش |
|---|---|---|
| `humanoid.gd` | `Humanoid` (Node3D) | یک شخصیت (بازیکن یا NPC). GLB را از `res://assets/chars/char_male.glb` / `char_female.glb` بارگذاری می‌کند. **همهٔ تکه‌لباس‌ها داخل همان یک GLB هستند**؛ `apply_appearance(look)` فقط مش‌های لازم را `visible` می‌کند و رنگ/بافت را روی متریال مشترک هر slot می‌گذارد. متریال بر اساس **پیشوند اسم مش** انتخاب می‌شود: `b_*` پوست، `hair_*`/`beard_*`/`brows` مو، `top_*` پیراهن، `jacket_*` کت، `bottom_*` شلوار، `shoes_*` کفش، `head_*` حجاب، `hat_*` کلاه، `acc_*` اکسسوری (متریال جدا). بخش‌های پوست زیر لباس پنهان می‌شوند (`_apply_visibility`) تا از بدن بیرون نزند. انیمیشن‌ها: `idle, walk, run, sit, drive, talk, wave`. `random_look()` برای NPCها، `normalize()` برای سازگاری ذخیره‌های قدیمی، `set_lod()` برای حذف از فاصله. |
| `wardrobe.gd` | `Wardrobe` | **کاتالوگ لباس.** `SLOTS`، پالت‌های رنگ، `PATTERNS`، و دیکشنری `ITEMS` با فرمت: `id: [slot, mesh, نام فارسی, texture, قیمت, جنسیت ("", "m", "f"), رنگ‌ها, طرح‌های مجاز]`. ترتیب موها `HAIR_ORDER`، ریش‌ها `BEARD_ORDER`، قطعات بلند `LONG_PIECES`، فقط‌نقش `ROLE_ONLY`، و `role_look(role, rng)` برای ست‌های شغلی. |
| `dresser.gd` | `Dresser` (Control) | شخصیت‌ساز و اتاق پرو مغازه: پیش‌نمایش سه‌بعدی در `SubViewport` (چرخاندن با کشیدن)، تب‌ها (هویت، بدن، مو، لباس، اکسسوری)، پیش‌تنظیم‌ها، تصادفی. سیگنال‌ها: `finished(look, cost)`, `cancelled`. |
| `arm_pose.gd` | `ArmPose` (SkeletonModifier3D) | لایهٔ ژست **دست راست** روی انیمیشن‌های Blender: `hold, phone, wallet, eat, aim, melee_a, melee_b`. جهت بازو و ساعد را در فضای خود شخصیت (+Z جلو، +Y بالا، ‎-X راستِ شخصیت) نشانه می‌گیرد، پس به roll استخوان‌ها وابسته نیست. با `influence` نرم وارد/خارج می‌شود. استخوان‌ها: `upperarm_r`, `lowerarm_r`, `hand_r`. |
| `items.gd` | `Items` | **همهٔ آیتم‌های قابل حمل**: `DEFS` (نام، نوع `food/drink/phone/wallet/weapon/ammo`، مقدار سیری/آب/انرژی، قیمت، ژست). `GLB_NAMES` نگاشت id بازی ← اسم فایل GLB (مثلاً `rifle` ← `weapon_rifle_ak`). `hold_xform(id)` جابه‌جایی/چرخش آیتم نسبت به دست. `make(id)` GLB را می‌سازد یا placeholder. |
| `asset_hook.gd` | `AssetHook` | **نقطهٔ اتصال assetهای Blender.** `path_for(kind, id)`، `instance(kind, id)` (با cache)، `find(root, name)` (جست‌وجوی نود بر اساس اسم). ریشه‌ها: `car` ← `res://assets/v3/cars/`، `item` ← `res://assets/v3/items/` و `res://assets/v3/props/`. اگر فایل نبود `null` برمی‌گرداند و کد placeholder می‌سازد — پس اضافه کردن GLB جدید هیچ کد دیگری لازم ندارد. |

### رابط کاربری
| فایل | کلاس | نقش |
|---|---|---|
| `hud.gd` | `HUD` (CanvasLayer) | **همهٔ UI ۲بعدی:** صفحهٔ بارگذاری قرمز، کارت ورود/ثبت‌نام روی پرواز دوربین شهر، شخصیت‌ساز، HUD (چیپ پروفایل، حلقه‌های نیاز، ساعت، دکمه‌های کیف/وضعیت/گوشی/نقشه/منو، جوی‌استیک، دکمه‌های لمسی)، toast و tip، شیت وضعیت و **شغل‌ها** (`open_jobs`)، منوی مغازه (`open_menu`)، آزمون (`open_quiz`)، گوشی و اپ‌هایش (پیام، اسنپ، بانک، نقشه، دوربین/گالری، مخاطبین، چت، تنظیمات)، کیف و کیف پول، ATM، بازی کنسول، کنسول توسعه‌دهنده (PIN پیش‌فرض `1234` — قبل از انتشار عوض شود)، دکمه‌های زمینه‌ای Prop (`set_context`)، نشانه‌گیری و ستاره‌ها. |
| `ui_kit.gd` | `UiKit` | رنگ‌های برند (`RED #DC4A3E`, `CREAM #FDE9B5`, `GOLD`…)، StyleBoxها، theme، سازندهٔ Label/Button. |
| `ui_icon.gd` | `UiIcon` (Control) | آیکن‌های برداری کشیده‌شده با کد + حلقهٔ پیشرفت + badge. |
| `joystick.gd` | `Joystick` (Control) | جوی‌استیک لمسی شناور (multi-touch). |

### ابزارهای توسعه (`tools_dev/`)
`preview.gd` (رندر یک شخصیت با انیمیشن به PNG)، `studio.gd`، `ui_dbg.gd`، صحنه‌های `Al2.tscn`/`UiDbg.tscn`. در بازی استفاده نمی‌شوند.

## ۴. جریان داده و حلقهٔ اصلی

```
شروع برنامه
  └─ Main._ready
       ├─ HUD.show_splash  →  City.build  →  NPCs.spawn  →  ماشین‌ها  →  Player  →  Weapons
       ├─ اگر آرگومان smoke/shots بود → smoke_test.run و پایان
       └─ دوربین پرواز منو + HUD.open_main_menu(has_save, _continue_game, _new_game)
             ├─ ورود/ثبت‌نام/مهمان → GameState.use_account(...)
             ├─ بازی جدید → شخصیت‌ساز (Dresser) → _begin_after_creation → ایستگاه اتوبوس + پیام بنیامین
             └─ ادامه → GameState.load_game → teleport به آخرین موقعیت

هر فریم (Main._process):
  HUD.refresh_status ← GameState
  اگر playing:
    _advance_time    زمان بازی + کم شدن نیازها + خواب اجباری ۲ بامداد
    _update_controls جوی‌استیک → Player.move_input یا Car.throttle/steer؛ دکمهٔ ماشین/تعامل
    _update_v3       آیتم در دست ↔ GameState.held، دکمه‌های شلیک/خوردن، Prop نزدیک → دکمه‌های زمینه‌ای، پلیس
    _update_zones    Area3D مغازه/ساختمان که بازیکن داخلش است
    _update_tutorial / _update_exam / _update_snap
    ذخیرهٔ خودکار هر ۶۰ ثانیه
```

قاعدهٔ کلی: **UI و دنیا مستقیم به هم ربط ندارند**؛ هر دو از طریق `Main` و `GameState` حرف می‌زنند. HUD با `hud.main` (duck-typed) به Main دسترسی دارد تا وابستگی حلقوی کلاس پیش نیاید.

## ۵. سیگنال‌ها

| فرستنده | سیگنال | گیرنده / اثر |
|---|---|---|
| `GameState` | `toast(text)` | `HUD.show_toast` |
| `GameState` | `message_received(msg)` | `HUD._on_message` (اعلان پیام گوشی) |
| `GameState` | `money_changed(v)`, `stats_changed` | به‌روزرسانی UI |
| `NPCs` | `player_hit(dmg)` | `Main.injure(dmg, "یک ماشین بهت زد!")` |
| `NPCs` | `arrest` | `Main._on_arrest` (جریمه = ۳۰٬۰۰۰ × ستاره، ضبط سلاح‌ها، صفر شدن ستاره‌ها) |
| `Player` | `injured(amount)` | `Main.injure` (سقوط) |
| `Player` | `entered_vehicle(car)`, `exited_vehicle(car)` | دوربین/UI ماشین |
| `Car` | `crashed(impact)` | `Main._on_car_crash` (در امتحان رانندگی ۳ تصادف = رد؛ ضربهٔ شدید = آسیب) |
| `Prop` | `used(prop, action)` | `Main._on_prop_used` (خوردن، خواب، کنسول، ATM، فروشندهٔ سلاح…) |
| `Dresser` | `finished(look, cost)`, `cancelled` | `Main._on_wardrobe_done` / بستن منو |
| `Network` | `status_changed(text)` | `HUD.on_online_status` |

## ۶. مغازه‌ها، شغل‌ها، نیازها

### مغازه‌ها
1. `City._shop(kind, …)` ساختمان را با فضای داخلی، قفسه‌های پر و فروشنده می‌سازد و یک `Area3D` جلوی پیشخوان با متا‌دیتای `shop=<kind>` و `prompt=<متن دکمه>` به `interactables` اضافه می‌کند. یک Area3D بزرگ‌تر با متای `building` کل داخل مغازه را می‌پوشاند (برای tip ورود).
2. `Main._update_zones` هر فریم می‌بیند بازیکن در کدام Area3D است → دکمهٔ «تعامل» با متن `prompt` ظاهر می‌شود.
3. با زدن دکمه، `Main._interact(kind)`:
   - `supermarket/restaurant/phone/hospital/hostel` → `HUD.open_menu(عنوان, جملهٔ فروشنده, SHOP_ITEMS[kind], _buy)`
   - `clothes` → `HUD.open_wardrobe("shop", …)` (اتاق پرو؛ قیمت از `Wardrobe.price`)
   - `school` → منوی آموزشگاه؛ `bench`/`hostel_bed` → خواب
4. `Main._buy` پول را با `GameState.pay()` کم می‌کند، تراکنش را لاگ می‌کند و اثر را اعمال می‌کند (در v3 خوراکی‌ها به **کیف** می‌روند و بعداً با دکمهٔ «خوردن» مصرف می‌شوند).
5. فروشندهٔ سلاح، دکه و عابربانک `Prop` هستند و **فقط پول نقد** (`GameState.cash`) می‌گیرند؛ پول نقد از ATM برداشت می‌شود.

**افزودن کالای جدید به مغازه:** یک ردیف به `SHOP_ITEMS[<kind>]` در `main.gd` اضافه کنید (`id, name, price, food/drink…`)، و اگر آیتم قابل حمل است تعریفش را در `Items.DEFS` بگذارید.

### شغل‌ها
- شیت شغل‌ها `HUD.open_jobs()` است؛ لیست شغل‌ها با وضعیت `ready / license / soon / online`. فعلاً فقط **راننده اسنپ** فعال است.
- **آموزشگاه:** `Main._school_menu` ← ثبت‌نام (۳۰٬۰۰۰ تومان) ← آزمون آیین‌نامه (`_start_quiz`, سؤال‌ها از `QUESTIONS`) ← امتحان عملی (`_prepare_practical`/`_update_exam`: عبور از نقاط `SCHOOL_CP` با ماشین آموزشگاه، بدون تصادف) ← `GameState.has_license = true`.
- **اسنپ:** `snap_toggle()` آنلاین/آفلاین؛ `_new_snap_job` یک مسافر NPC در یکی از `pickup_points` و مقصد تصادفی می‌سازد؛ `_update_snap` مراحل «برو سراغ مسافر ← سوار کن ← برسان» را پیش می‌برد و کرایه می‌دهد. ستون نوری سبز (`set_target`) مقصد را نشان می‌دهد.
- **افزودن شغل جدید (الگو):** یک وضعیت در `GameState` (مثلاً `courier_rides`) + اضافه به `to_dict/load_game`، یک تابع `_update_<job>(delta)` در `Main` که در `_process` صدا زده شود، یک کارت در `HUD.open_jobs`، و در صورت نیاز لباس فرم از `Wardrobe.role_look`.

### نیازها و زمان
- `GameState.time_scale` = دقیقهٔ بازی به ازای هر ثانیهٔ واقعی. `_advance_time` در هر فریم سیری، آب بدن و انرژی را کم می‌کند (دویدن انرژی بیشتری می‌خورد).
- سیری یا آب صفر ← سلامتی کم می‌شود ← سلامتی صفر ← `_go_hospital` (بیدار شدن در بیمارستان، دو ساعت گذشته، هزینهٔ درمان).
- انرژی صفر یا ساعت ۲ تا ۵ بامداد ← `go_to_sleep(true)`: اگر شب مسافرخانه پرداخت شده آنجا، وگرنه ایستگاه اتوبوس بیدار می‌شوی. صبح ساعت ۷.
- tipهای آموزشی هر کدام فقط یک بار (`_tip_once`, ذخیره در `GameState.tips_seen`).
- پلیس: جرم ← `GameState.wanted` (۰ تا ۳ ستاره) ← `NPCs.dispatch_police` ← در صورت گرفتن، `arrest`. ستاره‌ها با گذشت زمان بدون جرم کم می‌شوند.

## ۷. ذخیره‌سازی

- فرمت: JSON با `GameState.to_dict()` (کلید `"v": 1` برای نسخهٔ فرمت).
- مسیر: مهمان ← `user://tehran_save.json`؛ با حساب ← `user://tehran_save_<sha256(نام)[0:12]>.json`.
- حساب‌ها: `user://accounts.json` با هش `sha256("tbm:"+user+":"+pass)`. **فقط محلی** است؛ امنیت واقعی ندارد (salt ثابت، روی خود دستگاه) و برای آنلاین باید با حساب سمت سرور جایگزین شود.
- روی اندروید `user://` داخل حافظهٔ خصوصی برنامه است؛ `retain_data_on_uninstall=false` پس با حذف برنامه پاک می‌شود.
- **افزودن فیلد جدید به ذخیره:** به `reset_new_game()`، `to_dict()` و `load_game()` (با مقدار پیش‌فرض در `d.get(...)`) اضافه کنید تا ذخیره‌های قدیمی خراب نشوند.

## ۸. بارگذاری assetها

| نوع | مسیر | چه کسی بارگذاری می‌کند |
|---|---|---|
| شخصیت‌ها | `res://assets/chars/char_male.glb`, `char_female.glb` | `Humanoid._build` (یک بار load و cache) |
| بافت طرح پارچه | `res://assets/chars/tex/<pattern>.png` | `Humanoid.tex()` / `Wardrobe.tex_for()` |
| آیتم‌های دستی | `res://assets/v3/items/<file>.glb` | `Items.make(id)` ← `AssetHook.instance("item", name)` با نگاشت `Items.GLB_NAMES` |
| وسایل (Prop) | `res://assets/v3/items/<kind>.glb` (یا `v3/props/`) | `Prop._build` ← `AssetHook.instance("item", kind)` و سپس `AssetHook.find` برای نودهای متحرک |
| ماشین‌ها | `res://assets/v3/cars/<id>.glb`؛ جایگزین: `res://assets/cars/<model>.glb` (Kenney) | `Car._ready`, `NPCs.spawn` (جدول `CAR_TYPES`: `[v3 id, Kenney placeholder, role]`) |
| بافت شهر | `res://assets/tex/<name>_diff.jpg`, `_nor_gl.jpg` | `Mat.tex()` |

قانون مهم: **کد با اسم نود کار می‌کند، نه با ساختار سلسله‌مراتب.** درِ یخچال باید دقیقاً `door_top` باشد و مبدأ (origin) آن روی لولا. فهرست کامل اسم‌ها در `docs/ASSET_STYLE_GUIDE.md`.

نکته‌های import: GLBها با import پیش‌فرض Godot وارد می‌شوند (اسم نودها حفظ می‌شود). فایل‌های `*.import` در گیت نگه داشته می‌شوند تا تنظیمات import (مثل فشرده‌سازی ETC2/ASTC) ثابت بماند.

## ۹. کارایی (موبایل)

- `Main._merge_static` مش‌های ثابت شهر را بر اساس متریال ادغام می‌کند (تعداد draw call کم شود).
- پنجره‌ها، درخت‌ها، بالکن‌ها، چراغ‌ها با `MultiMeshInstance3D` (`Mat.multibox`).
- `Humanoid.set_lod(d)` برای رانندگان ترافیک (پنهان شدن در فاصله).
- گزینهٔ «گرافیک پایین» (`Main.toggle_gfx`).
- سایهٔ جهت‌دار ۲۰۴۸، MSAA 2x. بودجهٔ مثلث هر asset در ASSET_STYLE_GUIDE آمده.

## ۱۰. نقاط ضعف معماری که باید بدانید

- `main.gd` و `hud.gd` هر کدام بیش از ۱۲۰۰ خط‌اند. برای رشد، بهتر است شغل‌ها/مغازه‌ها به کلاس‌های جدا (`jobs/snap.gd` …) و اپ‌های گوشی به Controlهای جدا شکسته شوند.
- منطق بازی **سمت کلاینت** است (پول، خرید، آسیب). برای آنلاین باید به سرور منتقل شود (server-authoritative) — به `ONLINE_GUIDE.md` نگاه کنید.
- `Net` (LAN) و `Network` (پیشنهادی آنلاین) دو autoload جدا خواهند بود تا آنلاین کامل شود؛ بعد `Net` حذف شود.
