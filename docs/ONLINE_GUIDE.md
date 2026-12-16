# راهنمای آنلاین — سرور روی Hugging Face Space

این سند نشان می‌دهد چطور یک سرور آزمایشی برای «تهران بی‌مرز» روی **Hugging Face Space (Docker SDK)** با **Godot 4.3 headless** راه بیندازید و بازی اندروید را به آن وصل کنید.

> ## ⚠️ قبل از شروع، صادقانه
> - این راهنما و فایل‌های نمونه **روی Space واقعی تست نشده‌اند.** فقط `Network.gd` به‌صورت محلی تست شده: یک سرور headless و دو کلاینت روی `ws://127.0.0.1:7860` (ورود، snapshot موقعیت، چت، خروج کار کرد)، و export یک `server.pck` با `dedicated_server` که خودبه‌خود حالت سرور را روشن کرد.
> - بازی الان **تک‌نفره** است. با این راهنما فقط «دیدن هم و چت» راه می‌افتد؛ اقتصاد، نقش‌ها (پلیس/قاچاق/هکر/جاعل)، و ذخیرهٔ سمت سرور **هنوز ساخته نشده‌اند**.
> - **حساب‌ها فعلاً فقط روی گوشی ذخیره می‌شوند** (`user://accounts.json`). سرور هیچ حسابی را نمی‌شناسد؛ هر کس می‌تواند هر اسمی بگذارد.

---

## ۱. معماری پیشنهادی

```
 گوشی اندروید (کلاینت Godot)                Hugging Face Space (Docker, x86_64)
 ┌──────────────────────────┐   wss://     ┌──────────────────────────────────────┐
 │ بازی کامل + Network.gd   │ ───TLS────►  │ proxy خود HF (TLS را باز می‌کند)     │
 │ WebSocketMultiplayerPeer │              │        │ ws://  پورت 7860             │
 │ create_client(url)       │ ◄─────────── │        ▼                              │
 └──────────────────────────┘              │ godot --headless --main-pack server.pck│
                                           │ Network.gd → create_server(7860)       │
                                           └──────────────────────────────────────┘
```

چرا WebSocket و نه ENet (UDP)؟ Hugging Face فقط **یک پورت HTTP(S)** (`app_port`) را بیرون می‌دهد و UDP را عبور نمی‌دهد. WebSocket روی همان HTTPS می‌رود و Godot `WebSocketMultiplayerPeer` را به‌صورت آماده دارد، پس RPCها مثل ENet کار می‌کنند.

## ۲. فایل‌های آماده در این repo

| فایل | چیست |
|---|---|
| [`docs/examples/Network.gd`](examples/Network.gd) | autoload شبکه: سرور با `--server` یا `OS.has_feature("dedicated_server")` روی پورت 7860؛ کلاینت به `wss://USERNAME-SPACENAME.hf.space`. ثبت‌نام بازیکن، snapshot موقعیت ۱۰Hz، چت، سقف بازیکن، اعتبارسنجی سرعت و پاک‌سازی ورودی. |
| [`docs/examples/Dockerfile`](examples/Dockerfile) | دانلود باینری رسمی Godot 4.3 لینوکس x86_64، کپی `server.pck`، `EXPOSE 7860`، اجرای `godot --headless --main-pack server.pck`. |
| [`docs/examples/space_README.md`](examples/space_README.md) | README مخصوص Space با frontmatter (`sdk: docker`, `app_port: 7860`). در Space اسمش باید `README.md` باشد. |

## ۳. قدم‌به‌قدم

### قدم ۱ — Network.gd را به پروژه اضافه کنید
1. `docs/examples/Network.gd` را به `game/scripts/network.gd` کپی کنید.
2. **Project ← Project Settings ← Autoload**: مسیر `res://scripts/network.gd`، اسم **`Network`**، فعال. (`Net` قدیمی = LAN را فعلاً نگه دارید.)
3. در ابتدای `Main._ready()` در `main.gd`:
   ```gdscript
   if Network.is_server_mode():
       return   # سرور headless شهر، HUD و گرافیک نمی‌سازد
   ```
   (این یعنی سرور فعلاً «دنیای فیزیکی» ندارد و فقط پیام‌ها و موقعیت‌ها را جابه‌جا می‌کند. برای سرور واقعاً authoritative بعداً یک صحنهٔ سبک سرور با collision شهر لازم است — بخش ۶.)
4. در کلاینت: بعد از ورود، `Network.connect_to(url, GameState.player_name, GameState.appearance)`، هر فریم `Network.set_local_state(pos, yaw, speed)`، و برای سیگنال‌های `player_joined` / `player_left` / `snapshot_received` / `chat_received` بازیکن‌های دیگر را با `Humanoid` بسازید (نمونهٔ کد در انتهای `Network.gd`). `net.gd` فعلی همین الگو را برای LAN دارد و می‌شود از آن کپی کرد.
5. آدرس Space را در `DEFAULT_URL` بگذارید یا در اپ «تنظیمات» گوشی داخل بازی یک فیلد برایش بسازید.

### قدم ۲ — export سرور (Linux, dedicated server)
1. Godot ← **Project ← Export ← Add… ← Linux**. اسم preset: **`Linux Server`**.
2. تب **Resources**: «Export Mode» = **Export as dedicated server** (یعنی `dedicated_server=true` در `export_presets.cfg`). این بافت‌ها و مش‌ها را با placeholder سبک جایگزین می‌کند تا pck کوچک شود، و feature tag `dedicated_server` را فعال می‌کند.
3. Architecture: **x86_64** (Spaceها x86_64 هستند).
4. فقط **pck** لازم است (باینری را Dockerfile دانلود می‌کند):
   ```bash
   cd game
   godot --headless --export-pack "Linux Server" ../build/server.pck
   ```
   نکته: در تست محلی، export فقط-pck بدون نصب templateهای لینوکس هم انجام شد؛ اگر نسخهٔ شما خطای template داد، Export Templates 4.3 را نصب کنید.
5. تست محلی قبل از آپلود (روی هر لینوکس/مک/ویندوز با Godot 4.3):
   ```bash
   godot --headless --main-pack ../build/server.pck
   # باید ببینید:  [server] listening on ws://0.0.0.0:7860
   ```
   و از یک نسخهٔ دیگر بازی روی همان کامپیوتر به `ws://127.0.0.1:7860` وصل شوید.

### قدم ۳ — ساخت Space
1. در [huggingface.co](https://huggingface.co/join) حساب بسازید.
2. **New Space** ([huggingface.co/new-space](https://huggingface.co/new-space)): اسم مثلاً `tehran-bimarz-server`، SDK = **Docker** (قالب Blank)، Hardware = **CPU basic**، Visibility = Public (یا Private؛ Space خصوصی برای اتصال بیرونی توکن می‌خواهد که بازی ندارد، پس برای بازی Public لازم است).
3. ⚠️ طبق مستندات فعلی Hugging Face، سخت‌افزار CPU basic هزینهٔ ساعتی ندارد، ولی «**ساخت Space جدیدی که روی compute اجرا می‌شود (Gradio یا Docker) پلن پولی لازم دارد**» ([منبع](https://huggingface.co/docs/hub/spaces-gpus)). قبل از برنامه‌ریزی، روی حساب خودتان بررسی کنید که اجازهٔ ساخت Docker Space دارید.

### قدم ۴ — آپلود فایل‌ها
ریشهٔ Space باید این سه فایل را داشته باشد:
```
README.md      ← کپی docs/examples/space_README.md
Dockerfile     ← کپی docs/examples/Dockerfile
server.pck     ← خروجی قدم ۲
```
با git:
```bash
git clone https://huggingface.co/spaces/USERNAME/SPACENAME
cd SPACENAME
cp ../tehran-bimarz/docs/examples/Dockerfile .
cp ../tehran-bimarz/docs/examples/space_README.md README.md
cp ../tehran-bimarz/build/server.pck .
git add . && git commit -m "Godot 4.3 headless server" && git push
# رمز = یک Access Token با دسترسی write از Settings → Access Tokens
```
یا از تب **Files** وب‌سایت Space آپلود کنید. بعد از push، Space خودش Docker را build و اجرا می‌کند؛ در تب **Logs** باید `[server] listening on ws://0.0.0.0:7860` را ببینید.

> `server.pck` باینری است؛ اگر بزرگ شد (> ۱۰ مگ) ممکن است push معمولی git رد شود و Git LFS / Xet لازم باشد. pck سرور با dedicated_server معمولاً کوچک است.

### قدم ۵ — آدرس را در کلاینت بگذارید
- آدرس عمومی Space: `https://USERNAME-SPACENAME.hf.space` ← برای WebSocket: **`wss://USERNAME-SPACENAME.hf.space`** (حروف کوچک؛ زیرخط/نقطه در اسم به خط تیره تبدیل می‌شود — آدرس دقیق را از منوی «Embed this Space» بردارید).
- در `Network.gd`: `const DEFAULT_URL := "wss://USERNAME-SPACENAME.hf.space"`.
- APK را دوباره بسازید و با دو گوشی تست کنید.

## ۴. محدودیت‌ها و نکات واقعی

| موضوع | واقعیت |
|---|---|
| **خواب Space** | Space روی CPU basic اگر مدتی استفاده نشود به خواب می‌رود (طبق مستندات فعلی HF «بیش از ۴۸ ساعت»؛ [منبع](https://huggingface.co/docs/hub/spaces-gpus)). با بازدید صفحهٔ Space بیدار می‌شود و build/اجرا چند ثانیه تا چند دقیقه طول می‌کشد. معلوم نیست اتصال WebSocket بازی به‌تنهایی آن را بیدار کند؛ اگر وصل نشد، یک بار صفحهٔ Space را در مرورگر باز کنید. |
| **منابع** | CPU basic = **۲ vCPU، ۱۶ گیگ RAM، ۵۰ گیگ دیسک** ([منبع](https://huggingface.co/docs/hub/spaces-gpus)). |
| **تعداد بازیکن** | واقع‌بینانه **ده‌ها نفر** (مثلاً ۱۰ تا ۳۰)، نه صدها. با snapshot ۱۰Hz، پهنای باند هر کلاینت با تعداد بازیکن‌ها خطی بالا می‌رود (هر snapshot شامل همه است). برای بیشتر: فقط بازیکن‌های نزدیک را بفرستید (interest management)، فرمت باینری فشرده به‌جای Dictionary، و سرور قوی‌تر. هیچ عددی تضمین‌شده نیست تا زیر بار واقعی تست شود. `MAX_PLAYERS = 32` در نمونه. |
| **ذخیرهٔ داده** | دیسک Docker Space با هر ری‌استارت **پاک می‌شود** ([منبع](https://huggingface.co/docs/hub/spaces-sdks-docker)). برای حساب و پیشرفت بازیکن، دیتابیس بیرونی یا Storage Bucket (پولی) لازم است. |
| **دیگر کاربرد سرور** | Space برای دمو ساخته شده، نه سرور بازی تولیدی؛ ری‌استارت‌های گاه‌به‌گاه و تأخیر proxy محتمل است. برای انتشار عمومی، VPS (با Docker همین Dockerfile اجرا می‌شود) گزینهٔ پایدارتری است. |
| **ایران** | ثبت‌نام و دسترسی به Hugging Face از داخل ایران ممکن است **VPN** بخواهد؛ این‌که بازیکن‌ها بدون VPN بتوانند به `*.hf.space` وصل شوند **تضمین نیست** و باید از چند اینترنت ایرانی (همراه اول، ایرانسل، ثابت) تست شود. |
| **تقلب** | کلاینت قابل‌دست‌کاری است. هر چیزی که روی بازیکن‌های دیگر اثر دارد (پول، آسیب، دزدی بار، بانک، پلیس) باید **روی سرور** حساب شود؛ کلاینت فقط «درخواست» می‌فرستد. نمونهٔ فعلی فقط سرعت/پرش موقعیت را چک می‌کند. |
| **HTTP health** | اگر Space روی وضعیت «Starting» ماند، احتمال دارد HF روی `app_port` جواب HTTP معمولی انتظار داشته باشد (سرور WebSocket گودو به GET معمولی جواب صفحه نمی‌دهد). راه‌حل: یک reverse proxy سبک (nginx/Caddy) روی 7860 که `/` را با 200 جواب دهد و درخواست‌های Upgrade را به گودو روی پورت داخلی (مثلاً 7861) بفرستد. تست نشده؛ فقط اگر مشکل دیده شد. |

## ۵. امنیت حداقلی که قبل از تست با دوستان لازم است

1. **اسم/چت تمیز:** نمونه طول و خط‌جدید را محدود می‌کند؛ فیلتر فحش و rate-limit چت را اضافه کنید.
2. **سقف داده:** `look` ورودی فقط کلیدهای مجاز و طول محدود را نگه می‌دارد.
3. **نسخه:** `PROTOCOL` در `c_hello` چک می‌شود؛ با هر تغییر RPC بالا ببرید تا کلاینت قدیمی وصل نشود.
4. **حساب:** تا وقتی حساب سمت سرور نیست، هر کس با هر اسمی وارد می‌شود. برای مرحلهٔ بعد: ثبت‌نام/ورود روی سرور با هش امن (مثلاً PBKDF2/Argon2 در یک سرویس جدا) و توکن جلسه.
5. **PIN کنسول توسعه‌دهنده** (`1234`) و دکمهٔ «همهٔ لباس‌ها» را در نسخهٔ عمومی غیرفعال کنید.

## ۶. مسیر رشد (از دمو به بازی آنلاین)

1. **حالا:** دیدن هم، چت (این راهنما).
2. **سرور authoritative برای اقتصاد:** `c_buy(item_id)` ← سرور قیمت را از جدول خودش می‌خواند، پول را کم می‌کند، `s_inventory(...)` می‌فرستد. همین الگو برای کار اسنپ، آسیب، بیمارستان.
3. **حساب سمت سرور** + ذخیرهٔ پیشرفت در دیتابیس بیرونی.
4. **دنیای فیزیکی سرور:** یک صحنهٔ سبک با collision شهر (بدون گرافیک) تا سرور بتواند برخورد، شلیک (raycast) و ماشین را خودش شبیه‌سازی کند.
5. **interest management و فشرده‌سازی** snapshotها.
6. **نقش‌های بازیکن‌محور:** پلیس، قاچاق (اعتماد، دزدی بار)، هکر، جاعل، پرونده برای نقش‌های آفلاین (طراحی در `ROADMAP.md`).
7. **انتقال به VPS** وقتی تعداد بازیکن یا پایداری لازم شد.
