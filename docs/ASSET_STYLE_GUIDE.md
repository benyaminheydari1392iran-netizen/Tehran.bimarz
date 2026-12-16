# راهنمای سبک و ساخت Asset — تهران بی‌مرز

همهٔ مدل‌های v3 (آیتم‌ها، وسایل خانه، غذا، گوشی، سلاح، لباس و ماشین) **با اسکریپت پایتون در Blender headless** ساخته شده‌اند، نه با دست. یعنی هر asset جدید هم باید به همین روش ساخته شود تا سبک، مقیاس، اسم نودها و حجم یکسان بماند. این سند همهٔ قراردادها و یک مثال کامل را دارد.

---

## ۰. ابزار و پیش‌نیاز

| ابزار | نسخه | برای |
|---|---|---|
| Blender | **4.3** (تست‌شده با 4.3.2) | همهٔ اسکریپت‌ها؛ بدون GPU و بدون رابط (`-b`) |
| MPFB2 (افزونهٔ MakeHuman برای Blender) | نسخهٔ extension، نصب‌شده با ماژول `bl_ext.user_default.mpfb` | فقط برای شخصیت‌ها (`build_char.py`) |
| Python 3 + Pillow (با raqm برای شکل‌دهی متن فارسی) | — | `make_atlas.py` (اطلس ماشین)، `sheet.py` (contact sheet) |
| numpy | همراه Blender | بافت‌های procedural و rasterizer پیش‌نمایش |
| Godot 4.3 | — | تست نهایی داخل بازی |

> ⚠️ **مسیرهای مطلق:** اسکریپت‌ها فعلاً مسیرهای سندباکس ساخت را دارند: `OUT = "/workspace/work/chars/out"` در `build_char.py`، `OUT = "/workspace/work/assets_v3/items"` در `items/src/lib.py`، و `exec(open("/workspace/work/chars/uniforms_part.py")...)`. روی سیستم خودتان این‌ها را به مسیر repo (مثلاً `asset_tools/chars/out`) عوض کنید. کارهای بعدی: خواندن از متغیر محیطی (در ROADMAP).

---

## ۱. قراردادهای کلی (برای همه)

### ۱.۱ محورها و جهت

Blender: **+Z بالا**. خروجی glTF با `export_yup=True`، پس در Godot: **+Y بالا**، و Blender ‎`-Y` ← Godot ‎`+Z`، Blender ‎`+Y` ← Godot ‎`-Z`. تبدیل نقطه: `godot_vec(v) = (x, z, -y)`.

| نوع asset | جلوی مدل در Blender | جلوی مدل در Godot | توضیح |
|---|---|---|---|
| **شخصیت‌ها** | ‎`-Y` | **‎`+Z`** | ArmPose و Items در «فضای شخصیت» با +Z جلو کار می‌کنند. ‎`-X` = سمت راستِ خود شخصیت |
| **وسایل خانه / آیتم‌ها** (یخچال، توستر، مبل، تلویزیون، غذا، گوشی) | ‎`-Y` | **‎`+Z`** (رو به بازیکن) | پشت مبل/تخت رو به Godot ‎`-Z` |
| **سلاح‌ها** | ‎`+Y` (لوله) | **‎`-Z`** (قرارداد استاندارد Godot) | `Items.hold_xform` یک چرخش ۱۸۰° می‌دهد تا لوله در جهت +Z شخصیت باشد |
| **ماشین‌ها** | ‎`+Y` | **‎`-Z`** (forward استاندارد Godot) | ‎`+X` راست ماشین |

> این تفاوت عمدی است: «چیزهایی که بازیکن به آن‌ها نگاه می‌کند» رو به +Z، «چیزهایی که جلو می‌روند/شلیک می‌کنند» رو به ‎-Z. asset جدید را مثل هم‌دسته‌اش بسازید.

### ۱.۲ مقیاس و مبدأ

- واحد: **متر، مقیاس واقعی** (`scale = 1`). قد شخصیت مرد حدود ۱٫۷۵ م. پرنده (ماشین کوچک) ۳٫۷ م طول. اسکناس ۱۵۶×۷۲ میلی‌متر. هیچ‌وقت در Godot مقیاس ندهید (به‌جز ماشین‌های قدیمی Kenney که `SCALE=1.3` می‌خورند).
- **مبدأ (origin) شیء ریشه:** وسط کف (z=0) برای وسایل ایستاده؛ وسط بین چرخ‌ها روی زمین برای ماشین؛ برای آیتم دستی معمولاً وسط کف آیتم، و نقطهٔ گرفتن با empty به اسم `grip` مشخص می‌شود.
- **مبدأ قطعات متحرک = لولا/محور.** در، درپوش، اهرم، فرمان، چرخ: مبدأ همان جایی است که دور آن می‌چرخد یا در امتدادش سُر می‌خورد. کد فقط `rotation` یا `position` آن نود را tween می‌کند.
- مدل در حالت **بسته / استراحت** export می‌شود (در بسته، اهرم بالا). حالت باز فقط برای رندر پیش‌نمایش (`pose=`) اعمال می‌شود.

### ۱.۳ بودجهٔ مثلث (triangle budget)

اعداد بر اساس assetهای فعلی (سقف، نه هدف):

| دسته | محدوده فعلی | سقف |
|---|---|---|
| آیتم کوچک دستی (کارت، اسکناس، کلید، سیب) | ۱۲–۴۰۰ | **۸۰۰** |
| گوشی، تبلت، کیف پول | ۵۷۰–۱۱۰۰ | **۱۲۰۰** |
| سلاح | ۶۰۰–۲۱۵۰ | **۲۲۰۰** (تک‌تیرانداز)، کمری ≤ ۱۰۰۰ |
| غذا | ۵۰–۲۶۰۰ | **۱۵۰۰** (فقط بشقاب کامل کباب تا ۲۷۰۰) |
| لوازم خانگی (یخچال، توستر، اجاق، ماشین لباسشویی) | ۳۳۰–۱۵۰۰ | **۱۶۰۰** |
| مبلمان (مبل، تخت) | ۱۳۰۰–۲۴۰۰ | **۲۵۰۰** |
| ماشین سواری | ۲۰۷۰ (پرنده) | **۳۵۰۰**؛ اتوبوس/کامیون ≤ ۵۰۰۰ |
| بدن شخصیت (همهٔ بخش‌های `b_*`) | ۶۴۶۰ | ثابت |
| یک تکه لباس | ۵۰–۲۱۰۰ | **۱۶۰۰** (قطعات بلند مثل مانتو/چادر تا ۲۲۰۰) |
| یک مدل مو | ۵۹۰–۱۰۰۰ | **۱۰۰۰** |

مثلث‌ها را `finish()` / گزارش build در `items_report.json`, `cars_report.json`, `char_<g>_report.json` ثبت می‌کند. اگر از سقف رد شد، تعداد segment استوانه/lathe را کم کنید (۲۴ ← ۱۶ ← ۱۲).

### ۱.۴ بافت (texture)

- **حداکثر ۲۵۶×۲۵۶ پیکسل.** `lib.make_tex` با `assert h <= 256 and w <= 256` این را اجبار می‌کند. بیشتر بافت‌ها ۶۴ یا ۱۲۸ هستند.
- بافت‌ها **procedural** با numpy ساخته می‌شوند (`src/tex.py`: `wood`, `stipple`, `fabric`, `leather`, `brushed`, `rubber_rings`, `screen_phone`, `screen_wide`, `laptop_screen`, `keyboard`, `banknote`, `bankcard`). هیچ عکس یا بافت اینترنتی برای آیتم‌ها استفاده نمی‌شود.
- طرح‌های پارچهٔ لباس: `assets/chars/tex/*.png` با ۱۲۸×۱۲۸ (`camo, check, denim, dots, hair, jersey, knit, leather, plaid, quilt, skin, stripes, track, weave`). رنگ لباس **روی بافت خاکستری‌روشن tint** می‌شود (Godot `albedo_color × texture`)، پس بافت طرح باید تقریباً بی‌رنگ و روشن باشد.
- ماشین‌ها **یک اطلس مشترک ۲۵۶×۲۵۶** دارند (`cars/atlas.png` از `make_atlas.py`): پلاک ایرانی ساختگی، آج لاستیک، رینگ، جلوپنجره، برچسب پلیس/اورژانس/تاکسی، LED اتوبوس، لنز چراغ‌ها. نواحی در دیکشنری `REG` تعریف شده‌اند؛ هر ناحیهٔ جدید را آنجا و در `make_atlas.py` اضافه کنید.
- متن روی asset (برند، رقم): فونت بیت‌مپی کوچک داخل `lib.py` (`FONT`, `text()`) برای آیتم‌ها؛ Pillow + raqm برای فارسی در اطلس ماشین.
- بافت آیتم‌ها داخل GLB جاسازی می‌شوند (`export_image_format='AUTO'`). در نسخهٔ فعلی پروژهٔ Godot، اطلس هر ماشین کنار GLB آن هم دیده می‌شود (`<id>_atlas.png`) — هر دو حالت کار می‌کند؛ فقط فایل png را همراه GLB نگه دارید.

### ۱.۵ متریال و ظاهر (look)

- PBR ساده: فقط `Base Color`, `Roughness`, `Metallic`, و در صورت نیاز `Emission` (صفحهٔ گوشی، چراغ، LED). بدون normal map روی آیتم‌ها.
- **اسم متریال معنادار و ثابت** — کد گاهی متریال را با اسم پیدا می‌کند و رنگ عوض می‌کند (`paint` روی ماشین، `case_<رنگ>` روی گوشی، `screen` روی نمایشگرها، `bread_raw`/`bread_toasted` روی نان، `console_light`).
- **پالت و حس کلی:**
  - رنگ‌های واقعی و کمی خاموش (desaturated)، نه کارتونی و نه فوتورئال. مثال: چرم قهوه‌ای `#6b3a22`، استیل `#d0d4d9` (rough 0.2، metal 1)، پلاستیک مشکی `#1b1c1f` (rough 0.5)، سفید لوازم خانگی `#eceef0`.
  - شکل‌ها low-poly ولی **با لبه‌های گرد** (`bm_rbox`, bevel کوچک) و نسبت‌های واقعی؛ از مکعب خام لبه‌تیز پرهیز کنید.
  - جزئیات کوچک که داستان می‌گویند: کارت بانکی بیرون‌زده از کیف، حبه‌قند کنار استکان، کنجد روی بربری، چراغ LED نارنجی روی کتری.
  - **حس ایرانی:** سنگک، بربری، لواش، دوغ، استکان کمرباریک، پنیر سفید، بستنی سنتی، پلاک ایرانی، ماشین‌های آشنای خیابان‌های تهران.
  - **برند واقعی ممنوع.** اسم‌ها ساختگی: گوشی «سیمرغ S9 Ultra»، «آریا A5»، «کویر Go»؛ کنسول «Nova Station 5»؛ ماشین «پرنده، پارس‌نو، سمن، پیکانک، دنیا، مرسده، بیمر، پورچه، هُدای، لندر، وانتی»؛ تفنگ «سهند-۴۷»؛ آب «چشمه»، دوغ «دشت».
  - رنگ برند بازی برای جزئیات خاص: قرمز `#DC4A3E` و کرم `#FDE9B5` (کارت بانک «بی‌مرز» قرمز است).
- سلاح‌ها: ظاهر «بازی‌گونه»، بدون خون یا جزئیات آسیب.

### ۱.۶ قرارداد نام‌گذاری فایل

| دسته | الگو | مثال |
|---|---|---|
| غذا/نوشیدنی | `food_<name>.glb` | `food_doogh.glb`, `food_tea_glass.glb` |
| سلاح | `weapon_<name>.glb` | `weapon_pistol.glb`, `weapon_rifle_ak.glb` |
| گوشی | `phone_<tier>[_<colour>].glb` | `phone_flagship_jade.glb` |
| کنسول | `console_<name>.glb` | `console_controller.glb` |
| اسکناس | `banknote_<value>.glb` | `banknote_50000.glb` |
| وسیلهٔ خانه (Prop) | **`<kind>.glb`** = همان `kind` در `prop.gd` | `fridge.glb`, `toaster.glb`, `tv.glb` |
| ماشین | `<id>.glb` (حروف کوچک لاتین، بدون فاصله) | `parandeh.glb`, `pars_no.glb`, `taxi.glb` |

همه `snake_case` لاتین. اسم فارسی فقط در متادیتا/کد (`DEFS[..].name`, `persian_name`).

---

## ۲. اسم نودها (Node naming) — مهم‌ترین قرارداد

کد Godot قطعات را **با اسم دقیق نود** پیدا می‌کند (`AssetHook.find(root, "door_top")`). اسم اشتباه = قطعه تکان نمی‌خورد (بدون خطا!).

### ۲.۱ ماشین

| نود | نقش | مبدأ / حرکت |
|---|---|---|
| `body` | بدنهٔ اصلی (MeshInstance) — AABB آن برای اندازهٔ داخل ماشین استفاده می‌شود | — |
| `door_l`, `door_r` | درهای جلو چپ/راست | مبدأ روی **لولای جلوی در**؛ باز شدن = چرخش حول Y |
| `door_rl`, `door_rr` | درهای عقب چپ/راست (ماشین ۴ در) | همان. ⚠️ `car.gd` فعلاً فقط `door_l`/`door_r` را می‌خواند؛ درهای عقب اضافه کنید ولی تا پشتیبانی کد، ثابت می‌مانند |
| `wheel_fl`, `wheel_fr`, `wheel_rl`, `wheel_rr` | چرخ‌ها (front/rear, left/right) | مبدأ = **مرکز توپی**؛ چرخش حول X محلی. کد هر نودی که با `wheel` شروع شود را چرخ می‌داند |
| `wheel_fl_arch` … | گلگیر/قوس چرخ (ثابت) | جدا از چرخ تا با آن نچرخد |
| `steering` | فرمان | مبدأ = توپی فرمان، محور ستون فرمان |
| `light_head`, `light_tail` | چراغ جلو و عقب (مش با متریال emissive همان‌نام) | شب روشن؛ `light_tail` برای ترمز |
| `glasshouse` | شیشه‌ها | متریال `glass` |
| `interior` | داخل کابین، صندلی‌ها، داشبورد | — |
| `details` | آینه، دستگیره، پلاک و … | — |
| `lightbar` (اختیاری) | چراغ گردان پلیس/آمبولانس | — |
| `seat_driver` (اختیاری، empty) | جای نشستن راننده | — |

متریال‌های ماشین: **`paint`** (رنگ بدنه — کد برای رنگ‌های مختلف فقط همین را عوض می‌کند)، `glass`, `trim`, `tyre`, `rim`, `interior`, `decal` (اطلس)، `light_head`, `light_tail`. رنگ‌های پیشنهادی در `paint_colour_variants` گزارش.

### ۲.۲ وسایل خانه (Prop)

| فایل | نودها | حرکت در Godot |
|---|---|---|
| `fridge.glb` | `door_top`, `door_bottom`, `shelves`, `light` (empty) | درها لولای راست-جلو؛ باز = `rotation_degrees.y = +100` |
| `toaster.glb` | `lever`, `slot_1`, `slot_2` (empty) | اهرم مبدأ در حالت **بالا**؛ پایین = `position.y -= 0.07`. نان در `slot_1`/`slot_2` قرار می‌گیرد. ⚠️ توضیح بالای `prop.gd`/`asset_hook.gd` هنوز `slot_l`/`slot_r` نوشته؛ اسم درست GLB `slot_1`/`slot_2` است — کد باید با آن هماهنگ شود |
| `bread_slice.glb` / `toast_slice.glb` | — | متریال `bread_raw`/`crust_raw` ← `bread_toasted`/`crust_toasted` |
| `kettle.glb` | `lid`, `spout` (empty بخار)، `grip` | درپوش لولای پشت، چرخش حول Z |
| `tv.glb` | `screen` | UV کامل ۰..۱ با نسبت ۱۶:۹، متریال `screen` (emissive) |
| `stove.glb` | `oven_door`, `knob_1..4`, `burner_1..4` | در فر لولای پایین: `rotation_degrees.x = +85` |
| `microwave.glb` | `door`, `plate_center` | `rotation_degrees.y = -100` |
| `washing_machine.glb` | `door`, `drawer`, `knob`, `drum_center` | در `-110°` حول Y، کشو `+Z 0.12` |
| `wardrobe.glb` | `door_left`, `door_right`, `hang_rail` | چپ `-100°`، راست `+100°` |
| `sink.glb` | `tap_handle`, `water_spout` | — |
| `sofa.glb` | `sit_1`, `sit_2`, `sit_3` (empty) | جای لگن شخصیت نشسته، رو به +Z |
| `bed.glb` | `sleep_pos` (empty) | — |
| `glass.glb` / `food_tea_glass.glb` | `liquid` / `tea` | مقیاس Y = سطح مایع (مبدأ در کف) |
| `console_home.glb` | `light` | متریال `console_light` (روشن/خاموش با emission) |
| `console_controller.glb` | `stick_l`, `stick_r`, `trigger_l`, `trigger_r`, `grip_l`, `grip_r` | — |
| `laptop.glb` | `lid`, `screen` | `lid` لولا؛ ۰ = بسته |

### ۲.۳ آیتم‌های دستی

| آیتم | نودها | نکته |
|---|---|---|
| گوشی `phone_*` | `screen`, `case`, `grip` | `screen` UV کامل ۰..۱ عمودی؛ Godot بافت اپ را روی آن می‌گذارد. متریال قاب `case_<رنگ>` |
| کیف پول `wallet` | `flap` | لولا روی تیزهٔ کیف؛ باز = `rotation_degrees.z = +165`. export بسته |
| سلاح `weapon_*` | `mag`, `muzzle` (empty)، `grip` (empty)، و بسته به نوع `slide`, `hammer`, `pump`, `bolt`, `scope_eye` | `grip` = جای دست؛ آیتم را به استخوان دست وصل کنید و به اندازهٔ `-grip` جابه‌جا کنید. `muzzle` = محل فلش و شروع تیر. `mag` = خشاب (هنگام reload پایین می‌رود)؛ برای هفت‌تیر = سیلندر |
| کوله `backpack` | `pocket`, `back_attach`, `hand_grip` | بندها رو به Godot ‎`-Z` |
| غذا/نوشیدنی | `grip` (اختیاری) | — |

هر empty با `lib.empty(name, loc, parent)` ساخته می‌شود و در glTF یک نود خالی است.

---

## ۳. ساخت آیتم و وسیله (`asset_tools/items`)

### ۳.۱ ساختار

```
items/
├── build_items.py        ← نقطهٔ ورود
├── items_report.json     ← گزارش (مثلث‌ها، نودها، یادداشت‌ها) — Godot از آن استفاده نمی‌کند ولی مرجع است
├── renders/tiles/*.png   ← پیش‌نمایش هر آیتم (rasterizer نرم‌افزاری، چون EEVEE در headless اجرا نمی‌شود)
├── renders/sheet_<cat>.png
└── src/
    ├── lib.py            ← رنگ، بافت، متریال، primitiveها، assemble، export، رندر، گزارش
    ├── tex.py            ← بافت‌های procedural
    ├── items_weapons.py  items_phones.py  items_electronics.py
    ├── items_personal.py items_home.py    items_food.py
    └── sheet.py          ← ساخت contact sheet
```

هر فایل `items_<category>.py` یک لیست `ITEMS = [تابع، تابع، …]` دارد؛ هر تابع یک GLB می‌سازد.

### ۳.۲ فرمان‌ها

```bash
cd asset_tools/items
# همه
blender -b --factory-startup --python build_items.py -- all
# یک دسته
blender -b --factory-startup --python build_items.py -- home
# فقط چند آیتم (اسم تابع)
blender -b --factory-startup --python build_items.py -- home kettle toaster
# contact sheet یک دسته (python معمولی)
python3 src/sheet.py home
```
خروجی کنسول: `ITEM <name> tris=<n> kb=<size>` و در صورت نبودن نود انیمیشن: `WARN missing anim node`.

### ۳.۳ API کتابخانه (`lib.py`) — خلاصه

```python
mat(name, col="#888888", rough=0.6, metal=0.0, tex=None, emit=None, estr=1.0, alpha=1.0)
group(name, pivot=(x,y,z), parent=None)   # یک قطعهٔ جدا (نود) با مبدأ pivot = لولا
empty(name, loc, parent=None)             # نقطهٔ خالی (grip, muzzle, slot_1…)
add(bmesh, material, grp='body', loc=, rot=(deg), scale=, smooth=False, uv='box'|'x'|'y'|'z'|'cylz'|'keep')
bm_box  bm_rbox  bm_cyl  bm_sphere  bm_lathe(prof=[(r,h)…])  bm_profile  bm_torus  bm_tube(path, r)  bm_rrect_plane
assemble(root_name)                       # قطعات هر group را join می‌کند، pivot و parent را تنظیم می‌کند
finish(fname, category, root_objs, anim=[نودهای متحرک], grip=dict(...), notes="", view=(az, el), pose=fn)
godot_vec(v)                              # Blender → Godot
```
همهٔ اندازه‌ها متر و Blender-space (+Z بالا، جلو ‎-Y).

### ۳.۴ مثال کامل: افزودن «فلاسک چای» (thermos) با درِ لولایی

**قدم ۱ — تابع را به `src/items_home.py` اضافه کنید** (کنار `kettle`):

```python
def thermos():
    # متریال‌ها: استیل و پلاستیک قرمز برند
    steel = mat('thermos_steel', '#c9cdd2', rough=0.25, metal=1.0)
    red   = mat('thermos_red', '#dc4a3e', rough=0.45)
    blk   = mat('thermos_black', '#1b1c1f', rough=0.5)
    H = 0.30                                   # ۳۰ سانتی‌متر
    group('body')
    group('lid', (-0.04, 0, H))                # مبدأ درپوش = لولای پشت، بالای بدنه
    # بدنه با lathe (پروفایل از پایین به بالا: (شعاع, ارتفاع))
    prof = [(0.0, 0.0), (0.045, 0.0), (0.048, 0.01), (0.048, 0.26), (0.040, 0.29), (0.034, H), (0.0, H)]
    add(bm_lathe(prof, 16), steel, smooth=True, uv='cylz')
    add(bm_cyl(0.049, 0.049, 0.06, 16), red, loc=(0, 0, 0.12))      # نوار دور بدنه
    # درپوش (روی group 'lid')
    add(bm_lathe([(0.0, 0.0), (0.036, 0.0), (0.036, 0.03), (0.0, 0.034)], 16), blk, 'lid', loc=(0, 0, H), smooth=True)
    # دسته
    add(bm_tube([(-0.048, 0, 0.22), (-0.075, 0, 0.2), (-0.075, 0, 0.09), (-0.048, 0, 0.07)], 0.009, 8), blk, smooth=True)
    empty('grip', (-0.075, 0, 0.15))           # جای دست
    empty('spout', (0.03, 0, H + 0.01))        # جای بخار/ریختن
    ro = assemble('thermos')
    def pose(o):                               # فقط برای عکس پیش‌نمایش: در باز
        o['lid'].rotation_euler = (0, math.radians(-100), 0); bpy.context.view_layer.update()
    finish('thermos', 'home', ro, ['lid', 'grip', 'spout'],
           grip=dict(grip_empty_godot=godot_vec((-0.075, 0, 0.15))),
           notes="'lid' hinge at back edge: open = Godot rotation_degrees.z -100. 'spout' empty for steam",
           view=(-20, 18), pose=pose)
```

**قدم ۲ — به لیست اضافه کنید:** انتهای فایل `ITEMS = [..., kettle, thermos, ...]`.

**قدم ۳ — بسازید و بررسی کنید:**
```bash
blender -b --factory-startup --python build_items.py -- home thermos
python3 src/sheet.py home
```
- خروجی باید `ITEM thermos tris=…` با عدد ≤ ۱۶۰۰ باشد و هیچ `WARN missing anim node` نداشته باشد.
- `renders/tiles/thermos.png` را نگاه کنید: نسبت‌ها، رنگ، جهت (رو به دوربین = جلو).
- در `items_report.json` ورودی `thermos.glb` با `animatable_nodes` درست ثبت شده باشد.

**قدم ۴ — ثبت در Godot:** به بخش ۶ بروید.

---

## ۴. ساخت لباس (`asset_tools/chars`)

### ۴.۱ مفهوم

- هر جنسیت **یک GLB** دارد (`char_male.glb`, `char_female.glb`) که شامل بدن، **همهٔ** لباس‌ها، موها، ریش‌ها و اکسسوری‌هاست، همه روی یک اسکلت مشترک. بازی فقط visibility و رنگ را عوض می‌کند. پس افزودن لباس = افزودن یک مش به `build_char.py` و ساخت دوبارهٔ GLB.
- بدن پایه: MPFB2 (MakeHuman) با rig `game_engine` → **اسکلت ۵۳ استخوانی**:
  `Root, pelvis, spine_01, spine_02, spine_03, neck_01, head, clavicle_l/r, upperarm_l/r, lowerarm_l/r, hand_l/r, (thumb|index|middle|ring|pinky)_0[1-3]_l/r, thigh_l/r, calf_l/r, foot_l/r, ball_l/r`.
- انیمیشن‌ها با keyframe در همان اسکریپت: `idle, walk, run, sit, drive, talk, wave` (۳۰ fps، NLA tracks). ژست دست راست در Godot با `ArmPose` اضافه می‌شود.

### ۴.۲ فایل‌ها

| فایل | نقش |
|---|---|
| `build_char.py` | **اسکریپت اصلی** (حدود ۱۳۰۰ خط): بدن، بخش‌بندی پوست، صورت، مو، کلاه، حجاب، لباس‌ها، کفش، اکسسوری، انیمیشن، export. |
| `wrap_part.py`, `hair_part.py`, `extras_part.py`, `shoe_part.py` | نسخهٔ جدای بخش‌هایی که **داخل `build_char.py` کپی شده‌اند** (مرجع/پیش‌نویس). اجرا نمی‌شوند؛ تغییر را در `build_char.py` بدهید. |
| `uniforms_part.py` | لباس‌های فرم شغلی؛ از `build_char.py` با `exec(...)` قبل از «finalize meshes» اجرا می‌شود و از helperها و landmarkهای آن استفاده می‌کند. |
| `uniforms_catalog.py` | **منبع واحد** ورودی‌های wardrobe لباس فرم (`NEW_ITEMS`) و ست‌های نقش (`OUTFITS`، ۲۱ نقش × مرد/زن). |
| `render_uniforms.py`, `run_uniforms.sh`, `render_all.sh` | ساخت contact sheet لباس‌ها با Workbench. |
| `out/char_<g>.glb`, `out/char_<g>.blend`, `out/char_<g>_report.json` | خروجی‌ها؛ گزارش = تعداد مثلث هر مش + `_bones` + `_height`. |

### ۴.۳ فرمان‌ها

```bash
cd asset_tools/chars
blender -b --python build_char.py -- male      # ~۱ تا ۲ دقیقه
blender -b --python build_char.py -- female
# هر دو موازی + رندر لباس‌های فرم:
sh run_uniforms.sh
# فقط رندر بدون ساخت دوباره:
sh run_uniforms.sh norebuild
# پیش‌نمایش داخل Godot (نیاز به xvfb):
xvfb-run -a godot --path ../../game --rendering-driver opengl3 --script res://tools_dev/preview.gd -- /tmp/p.png walk full
```
دنبال `DONE <path> <size>` در خروجی بگردید؛ `Traceback` یعنی خطا.

### ۴.۴ قراردادهای تکه‌لباس

**پیشوند اسم مش = slot = متریال.** Godot متریال را از پیشوند انتخاب می‌کند:

| پیشوند | slot در `Wardrobe` | متریال Blender | مثال |
|---|---|---|---|
| `top_` | `top` | `cloth_top` | `top_tshirt`, `top_polo`, `top_uniform` |
| `jacket_` | `jacket` | `cloth_jacket` | `jacket_blazer`, `jacket_manteau`, `jacket_labcoat` |
| `bottom_` | `bottom` | `cloth_bottom` | `bottom_jeans`, `bottom_skirt`, `bottom_overalls` |
| `shoes_` | `shoes` | `cloth_shoes` | `shoes_sneakers`, `shoes_heels` |
| `head_` | `headwear` (حجاب) | `cloth_scarf` | `head_rousari`, `head_maghnae`, `head_chador`, `head_shawl` |
| `hat_` | `hat` | `cloth_hat` | `hat_cap`, `hat_police` |
| `hair_` / `beard_` / `brows` | `hair` / `beard` | `hair` | `hair_ponytail`, `beard_goatee` |
| `acc_` | `acc` (چندتایی) | `acc`, `acc_gold`, `acc_lens`, `acc_bag`, `acc_mask` | `acc_glasses`, `acc_tie`, `acc_hivis` |
| `b_` | پوست (بدن) | `skin` | `b_chest`, `b_farm` |

قوانین ساخت:
1. **از بدن «پوسته» (shell) بسازید:** تابع `tsrc(name, BONES, d, tris, smooth=, off_fn=, hem=, cut=, extra=)` سطح بدن (یا جوراب‌شلواری `tights_src`) را در ناحیهٔ استخوان‌های داده‌شده کپی و به اندازهٔ `d` متر بیرون می‌دهد. مجموعه‌ها: `TORSO`, `UARM`, `FARM`, `LEGS`, `{"pelvis"}`. لایه‌ها: پیراهن ~۰٫۰۰۷، کت ~۰٫۰۲، کاپشن پفی ~۰٫۰۳ — هر لایهٔ بیرونی باید از لایهٔ زیرین ضخیم‌تر باشد تا clipping نشود.
2. **وزن‌دهی (skin weights) فقط به استخوان‌های بدنهٔ اصلی** (نه انگشت‌ها) و از نزدیک‌ترین نقطهٔ بدن (`near_weights`). helperها: `torso_w`, `waist_w`, `low_w`, `coat_w`, `hood_w`, `head_weights`, `drape_weights`, `const_w(bone)`.
3. شکل‌های تمیز (مو، کلاه، حجاب، چادر، دامن، کفش) با **ژنراتورهای پارامتریک** ساخته می‌شوند (`cap_gen`, `hood_gen`, `skirt_gen`, `shoe_gen`, `tail_mesh`) که با ray-cast روی سر/بدن پیچیده می‌شوند — لبه‌ها منحنی صاف، نه برش دندانه‌ای.
4. `decimate` تا بودجهٔ مثلث؛ مثلث‌بندی، UV و Armature modifier در «finalize» خودکار است.
5. مش را با اسم درست در دیکشنری `pieces` بگذارید: `pieces["top_vest2"] = …`.
6. قطعات زنانه که **روی حجاب** می‌نشینند (کلاه فرم) یک لایهٔ حجاب بزرگ‌ترند (`HOFF = 0.024`).
7. ممکن است چند item در wardrobe از **یک مش** استفاده کنند (مثلاً `sport`, `leather`, `denimjacket` همه `jacket_jacket` با بافت/رنگ متفاوت). اول ببینید مش موجود کافی است یا نه.
8. بدن زیر لباس در Godot پنهان می‌شود (`Humanoid._apply_visibility`): مثلاً با هر top به‌جز رکابی، `b_chest`, `b_belly`, `b_uarm` پنهان، و اگر آستین کوتاه نبود `b_farm` هم. پس لباس جدید باید آن ناحیه را **کامل** بپوشاند.

### ۴.۵ ورودی wardrobe و متادیتا

فرمت هر item در `Wardrobe.ITEMS` (و `uniforms_catalog.NEW_ITEMS`):

```
"<id>": [slot, mesh, "نام فارسی", texture, قیمت(تومان), جنسیت, [رنگ‌ها hex], [طرح‌های مجاز], {META اختیاری}]
```
- `جنسیت`: `""` هر دو، `"m"` فقط مرد، `"f"` فقط زن.
- `texture`: اسم بافت پایه از `assets/chars/tex/` (`weave`, `knit`, `denim`, `leather`, `quilt`, `jersey` …) یا `""`.
- `طرح‌ها`: از `Wardrobe.PATTERNS` (`solid, stripes, plaid, check, camo, dots …`).

کلیدهای **META** (فیلد نهم؛ کد قدیمی نادیده‌اش می‌گیرد):

| کلید | معنی |
|---|---|
| `role_only` | هیچ‌وقت در `Humanoid.random_look` انتخاب نمی‌شود؛ فقط شغل/مغازهٔ خاص |
| `long_coat` | تا زانو یا بلندتر (مانتو، روپوش، بارانی)؛ `random_look` نباید به مردها بدهد (رفع باگ «کت بلند روی مردها») |
| `open_front` | جلوی کت باز است و top زیرش دیده می‌شود (مثل `OPEN_JACKETS`) |
| `worn_over` | اکسسوری روی همهٔ لایه‌ها (جلیقهٔ شب‌رنگ، جلیقهٔ راننده) |
| `short_sleeve` | ساعد پیداست (`"m"` = فقط مش مردانه آستین‌کوتاه است) |
| `show_skin` / `show_skin_m` | بخش‌های پوستی که با وجود این top باید دیده شوند |
| `over_hijab` | کلاه را می‌شود روی حجاب گذاشت (مش زنانه بزرگ‌تر ساخته شده) |
| `hides_hair` | مو را پنهان کند: `True` همیشه، `"bulky"` فقط موهای حجیم |
| `covers_head` | پوشش سر حساب می‌شود (هود روی سر) — مو پنهان |
| `needs` | فقط همراه این قطعه معنا دارد (نوار شب‌رنگ ← `hivis`) |
| `job` | نقش‌هایی که این قطعه مال آن‌هاست (`["police", "traffic"]`) |

> وضعیت فعلی: `Wardrobe.gd` فقط `LONG_PIECES` و `ROLE_ONLY` (لیست ثابت) دارد. خواندن METAها در `humanoid.gd`/`wardrobe.gd` بخشی از کار یکپارچه‌سازی v0.3 است؛ تا آن موقع قطعهٔ بلند جدید را به `LONG_PIECES` و قطعهٔ فقط‌نقش را به `ROLE_ONLY` هم اضافه کنید.

### ۴.۶ مثال کامل: افزودن «جلیقهٔ بافتنی» (`knitvest`)

**قدم ۱ — مش را در `build_char.py` بسازید** (در بخش `# ---- jackets`، بعد از `jacket_vest`):

```python
# جلیقهٔ بافتنی: پوستهٔ تنه + لگن، بدون آستین، یقهٔ هفت
pieces["jacket_knitvest"] = tsrc("jacket_knitvest", TORSO | {"pelvis"}, 0.016, 900, smooth=6, hem=0.004,
                                 cut=v_open(0.02, 0.028, 1.05, 1.3),
                                 extra=lambda vs, c: c.z > PELV.z - 0.04
                                     and not (abs(c.x) > 0.11 and c.z > SHOULDER_Z - 0.18)   # حلقهٔ آستین
                                     and not (c.z > SHOULDER_Z - 0.01 and abs(c.x) > 0.065))
```
- `d=0.016` بین پیراهن (۰٫۰۰۷) و کت (۰٫۰۲) است؛ پس روی پیراهن می‌نشیند و زیر کت clipping نمی‌کند.
- پیشوند `jacket_` ← متریال `cloth_jacket` خودکار.

**قدم ۲ — بسازید و گزارش را چک کنید:**
```bash
blender -b --python build_char.py -- male
blender -b --python build_char.py -- female
grep knitvest out/char_male_report.json      # باید ≤ ۱۶۰۰ مثلث باشد
```

**قدم ۳ — ورودی wardrobe در `game/scripts/wardrobe.gd`** (بخش jackets):
```gdscript
"knitvest": ["jacket", "jacket_knitvest", "جلیقه بافتنی", "knit", 85000, "", C_BASIC, ["solid", "stripes", "check"]],
```
اگر لباس فرم/شغلی است، به‌جای آن در `uniforms_catalog.py` ← `NEW_ITEMS` با META مناسب بنویسید و ورودی‌ها را دوباره تولید کنید.

**قدم ۴ — نمایش درست بدن:** چون جلیقه آستین ندارد، در `Humanoid._apply_visibility` بازوها نباید به‌خاطر آن پنهان شوند. اگر کت بدون آستین است، id را مثل `vest` مدیریت کنید (شرط `if jk != "vest"` را به لیستی مثل `["vest", "knitvest"]` تبدیل کنید).

**قدم ۵ — تست:** GLBها را به `game/assets/chars/` کپی کنید، بازی را اجرا کنید، در شخصیت‌ساز ← لباس ← کت و کاپشن، «جلیقه بافتنی» را انتخاب کنید، با انیمیشن `walk` و `sit` (پیش‌نمایش در `tools_dev/preview.gd`) clipping را چک کنید.

---

## ۵. ساخت ماشین (`asset_tools/cars`)

### ۵.۱ فایل‌ها و فرمان‌ها

```bash
cd asset_tools/cars
python3 make_atlas.py                                   # اطلس مشترک 256×256 → atlas.png (فقط اگر نواحی عوض شد)
blender -b --python build_cars.py -- --only parandeh    # یک ماشین
blender -b --python build_cars.py -- --only taxi,police --render   # با رندر پیش‌نمایش در renders/
blender -b --python build_cars.py                       # همه
```
خروجی: `<name>.glb`, `cars_report.json` (ابعاد، wheelbase، شعاع چرخ، مثلث، نودها، متریال‌ها، رنگ‌ها)، `renders/<name>.png`.

### ۵.۲ تعریف یک ماشین (spec)

ماشین‌ها **داده‌محور**اند: لیست `SPECS` با تابع کمکی `sedan(...)` یا یک `dict` برای ون/اتوبوس/موتور:
```python
SPECS.append(sedan("parandeh", "پرنده", 3.70, 1.60, 1.42, 2.40, 0.275, paint, colours, ...))
#                   id         فارسی   L     W     H    wheelbase  شعاع_چرخ
```
کلیدهای مهم: `style` (`sedan`, `van`, `bus`, `bike`)، `paint` (RGB)، `colours` (رنگ‌های جایگزین)، `door_f0`/`door_f1` (محدودهٔ طولی در)، `roof_z`، `bpillar`، `wheel_seg` (تعداد segment چرخ = کنترل مثلث)، `track`، `wheel_tilt` (زاویهٔ فرمان)، `driver_x`.

### ۵.۳ قوانین ماشین

- جلو = Blender ‎`+Y` ← Godot ‎`-Z`؛ مبدأ روی زمین وسط محورها؛ ابعاد واقعی.
- اسم نودها دقیقاً طبق جدول ۲.۱. درها باید **واقعاً از بدنه بریده** باشند (سوراخ بدنه پشت در پر شود) تا هنگام باز شدن داخل خالی دیده نشود.
- همهٔ رنگ بدنه با یک متریال `paint` تا Godot با عوض کردن `albedo_color` همین یکی، رنگ ماشین را عوض کند.
- `light_head`/`light_tail` متریال emissive با همان اسم.
- الهام از ماشین‌های آشنای تهران **بدون** اسم یا لوگوی واقعی (پلاک ساختگی در اطلس).

### ۵.۴ ثبت ماشین در Godot
1. `<id>.glb` را به `game/assets/v3/cars/` کپی کنید.
2. در `npcs.gd` ← `CAR_TYPES` یک ردیف `[<id>, <Kenney placeholder>, <role>]` برای ترافیک؛ برای ماشین قابل رانندگی در `Main._spawn_cars` با `car.setup(model, "نام فارسی", "<id>", role)`.
3. اگر کد در ماشین جدید جهت را برعکس نشان داد، مدل را نچرخانید؛ جهت `car.gd` را با قرارداد ‎`-Z` هماهنگ کنید (ماشین‌های placeholder قدیمی رو به +Z بودند — در ROADMAP).

---

## ۶. ثبت asset جدید در Godot

1. **کپی فایل:**
   - آیتم/وسیله ← `game/assets/v3/items/<file>.glb`
   - ماشین ← `game/assets/v3/cars/<id>.glb`
   - شخصیت ← `game/assets/chars/char_male.glb`, `char_female.glb` (جایگزین)
2. **باز کردن Godot** تا import شود (فایل `.import` کنار GLB ساخته می‌شود — آن را هم commit کنید).
3. **وصل کردن در کد:**
   - **آیتم دستی** (مثلاً `thermos`): در `scripts/items.gd`:
     ```gdscript
     # DEFS
     "thermos": {"name": "فلاسک چای", "kind": "drink", "drink": 30, "energy": 10, "price": 45000, "pose": "hold"},
     # GLB_NAMES (فقط اگر اسم فایل با id فرق دارد)
     # hold_xform: اگر جای گرفتن پیش‌فرض خوب نبود، یک case اضافه کنید
     ```
     سپس برای فروش، ردیفش را به `SHOP_ITEMS["supermarket"]` در `main.gd` اضافه کنید.
   - **وسیلهٔ تعاملی (Prop)** با kind جدید: در `prop.gd` یک `_b_<kind>()` برای placeholder، یک case در `actions()` (دکمه‌ها) و `do_action()` (tween قطعات با `parts["lid"]` …) بنویسید؛ سپس در `city.gd` با `Prop.create("thermos", parent, pos, yaw)` بگذارید و به `props` اضافه کنید. `AssetHook` خودش GLB را پیدا می‌کند.
   - **لباس**: ورودی `Wardrobe.ITEMS` (بخش ۴.۵).
   - **ماشین**: بخش ۵.۴.
4. **تست:** `godot --headless --path game res://scenes/Main.tscn -- smoke` باید همهٔ PASSها را بدهد؛ سپس اجرای واقعی و دیدن asset.
5. **حجم:** هر GLB آیتم معمولاً ۱۰ تا ۱۵۰ کیلوبایت است؛ چیزی بالای ۳۰۰KB یعنی بافت یا مثلث زیادی.

## ۷. چک‌لیست قبل از commit

- [ ] مقیاس واقعی، +Y بالا در Godot، جهت جلو طبق جدول ۱.۱
- [ ] مبدأ قطعات متحرک روی لولا/محور؛ export در حالت بسته
- [ ] اسم نودها دقیقاً طبق بخش ۲ (حروف کوچک، `_`)
- [ ] مثلث‌ها زیر سقف؛ بافت ≤ ۲۵۶px؛ GLB زیر ~۳۰۰KB
- [ ] بدون برند/لوگوی واقعی؛ رنگ‌های خاموش و واقعی؛ لبه‌های گرد
- [ ] پیش‌نمایش (tile یا render) دیده شد
- [ ] گزارش JSON به‌روز شد
- [ ] در Godot ثبت شد و smoke test پاس است
