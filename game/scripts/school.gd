class_name School
extends RefCounted
## v0.6 school life (ages 6-18), modelled on Iran's 6-3-3 system:
##   دبستان پایه ۱-۶ (descriptive marks), متوسطه اول ۷-۹, متوسطه دوم ۱۰-۱۲ (track chosen after ۹ —
##   ریاضی فیزیک / علوم تجربی / علوم انسانی), marks out of 20 from grade 7.
## A school year is compressed to 5 game weeks (35 days) so it can be played:
##   week 1-2  classes Sat-Wed (Thu/Fri off)
##   week 3    Sat+Sun: نوبت اول (دی) exams, Mon-Wed classes
##   week 4    classes
##   week 5    Sat-Mon: نوبت دوم (خرداد) exams, Wed: کارنامه, Fri: شهریور retake for تجدیدی
## Every school day: صف صبحگاه 7:30, three periods (زنگ) 8:00, 9:45, 11:30, each 75 min.

const YEAR_DAYS := 35
const WEEKDAYS := ["شنبه", "یکشنبه", "دوشنبه", "سه‌شنبه", "چهارشنبه", "پنجشنبه", "جمعه"]
const MONTHS := ["مهر", "آبان", "آذر", "دی", "بهمن", "اسفند", "فروردین", "اردیبهشت", "خرداد"]
const PERIODS := [[8 * 60, 9 * 60 + 15], [9 * 60 + 45, 11 * 60], [11 * 60 + 30, 12 * 60 + 45]]
const ASSEMBLY := 7 * 60 + 30
const GRADE_FA := ["", "اول", "دوم", "سوم", "چهارم", "پنجم", "ششم", "هفتم", "هشتم", "نهم", "دهم", "یازدهم", "دوازدهم"]
const TRACK_FA := {"riazi": "ریاضی فیزیک", "tajrobi": "علوم تجربی", "ensani": "علوم انسانی"}
const SUBJECT_FA := {"quran": "قرآن", "farsi": "فارسی", "negaresh": "نگارش", "math": "ریاضی", "science": "علوم",
	"dini": "دینی", "social": "مطالعات اجتماعی", "arabi": "عربی", "english": "زبان انگلیسی", "other": "فرهنگ و مهارت"}

# ------------------------------------------------------------ age / grade
static func is_student() -> bool:
	return GameState.age >= 6 and GameState.age <= 18 and GameState.grade >= 1 and not GameState.graduated

static func grade_for_age(age: int) -> int:
	return clampi(age - 5, 1, 12)

static func stage(grade: int) -> int:
	if grade <= 3:
		return 1
	if grade <= 6:
		return 2
	if grade <= 9:
		return 3
	return 4

static func level_fa(grade: int) -> String:
	if grade <= 6:
		return "دبستان"
	if grade <= 9:
		return "دبیرستان دورهٔ اول"
	return "دبیرستان دورهٔ دوم"

static func school_name(grade: int, gender: String) -> String:
	var g := "پسرانه" if gender == "m" else "دخترانه"
	if grade <= 6:
		return "دبستان " + g + " شهید باهنر"
	return "دبیرستان " + g + " فرهنگ"

static func grade_title() -> String:
	var s: String = "پایهٔ " + str(GRADE_FA[GameState.grade])
	if GameState.grade >= 10 and GameState.track != "":
		s += " — " + str(TRACK_FA.get(GameState.track, ""))
	return s

static func books() -> Array:
	return Textbooks.for_grade(GameState.grade, GameState.track, str(GameState.appearance.get("gender", "m")))

static func subjects() -> Array:
	return Textbooks.subjects(GameState.grade, GameState.track, str(GameState.appearance.get("gender", "m")))

# ------------------------------------------------------------ calendar
static func year_day() -> int:
	return posmod(GameState.day - GameState.school_year_start, YEAR_DAYS)

static func weekday() -> int:
	return posmod(GameState.day - 1, 7)          # game day 1 is a Saturday (1 Mehr)

static func month_fa() -> String:
	return MONTHS[mini(8, year_day() * 9 / YEAR_DAYS)]

static func date_fa() -> String:
	return WEEKDAYS[weekday()] + " · " + month_fa()

## "class" | "exam1" | "exam2" | "report" | "retake" | "off"
static func day_kind() -> String:
	var yd := year_day()
	var w := yd / 7
	var dow := yd % 7
	if w == 2 and dow <= 1:
		return "exam1"
	if w == 4:
		if dow <= 2:
			return "exam2"
		if dow == 4:
			return "report"
		if dow == 6:
			return "retake"
		return "off"
	if dow <= 4:
		return "class"
	return "off"

static func day_kind_fa(k: String) -> String:
	return {"class": "روز درسی", "exam1": "امتحانات نوبت اول (دی)", "exam2": "امتحانات نوبت دوم (خرداد)",
		"report": "روز کارنامه", "retake": "امتحان تجدیدی (شهریور)", "off": "تعطیل"}.get(k, "")

## Index of the current period (0..2), or -1 outside class time.
static func period_now() -> int:
	var m := GameState.minutes
	for i in PERIODS.size():
		if m >= PERIODS[i][0] and m < PERIODS[i][1]:
			return i
	return -1

static func next_period() -> int:
	var m := GameState.minutes
	for i in PERIODS.size():
		if m < PERIODS[i][0]:
			return i
	return -1

## Subject of period p today (weekly timetable rotates through the grade's subjects).
static func subject_at(p: int) -> String:
	var s := subjects()
	if s.is_empty():
		return "farsi"
	var dow := weekday()
	return str(s[(dow * 3 + p) % s.size()])

## Exam subjects for the current exam day.
static func exam_subjects() -> Array:
	var s := subjects()
	var k := day_kind()
	var yd := year_day()
	var dow := yd % 7
	if k == "retake":
		return GameState.retake.duplicate()
	var days := 2 if k == "exam1" else 3
	if k != "exam1" and k != "exam2":
		return []
	var out := []
	for i in s.size():
		if i % days == dow:
			out.append(s[i])
	return out

static func fa_digits(t: String) -> String:
	var out := ""
	for ch in t:
		var k := "0123456789".find(ch)
		out += "۰۱۲۳۴۵۶۷۸۹"[k] if k >= 0 else ch
	return out

static func hhmm(m: int) -> String:
	return fa_digits("%d:%02d" % [m / 60, m % 60])

static func period_label(p: int) -> String:
	return "زنگ " + ["اول", "دوم", "سوم"][p] + " (" + hhmm(PERIODS[p][0]) + ")"

# ------------------------------------------------------------ marks
static func add_mark(subject: String, kind: String, score: float) -> void:
	var r: Dictionary = GameState.marks.get(subject, {"cont": [], "exam1": -1.0, "exam2": -1.0, "retake": -1.0})
	if kind == "cont":
		(r.cont as Array).append(snappedf(score, 0.25))
	else:
		r[kind] = snappedf(score, 0.25)
	GameState.marks[subject] = r

static func final_mark(subject: String) -> float:
	var r: Dictionary = GameState.marks.get(subject, {})
	if r.is_empty():
		return 0.0
	var cont: Array = r.get("cont", [])
	var c := 0.0
	for x in cont:
		c += float(x)
	c = c / cont.size() if cont.size() > 0 else 10.0
	var e1: float = float(r.get("exam1", -1.0))
	var e2: float = float(r.get("exam2", -1.0))
	if e1 < 0:
		e1 = 0.0
	if e2 < 0:
		e2 = 0.0
	var f := 0.2 * c + 0.3 * e1 + 0.5 * e2
	var rt: float = float(r.get("retake", -1.0))
	if rt >= 0:
		f = rt
	return snappedf(f, 0.25)

## Elementary report cards are descriptive (ارزشیابی توصیفی).
static func descriptive(m: float) -> String:
	if m >= 17.0:
		return "خیلی خوب"
	if m >= 14.0:
		return "خوب"
	if m >= 10.0:
		return "قابل قبول"
	return "نیاز به تلاش بیشتر"

static func report() -> Dictionary:
	var rows := []
	var total := 0.0
	var failed := []
	for s in subjects():
		var f := final_mark(s)
		total += f
		rows.append({"s": s, "name": SUBJECT_FA.get(s, s), "mark": f})
		if f < 10.0:
			failed.append(s)
	var avg := total / maxf(1.0, rows.size())
	return {"rows": rows, "avg": snappedf(avg, 0.01), "failed": failed, "honor": avg >= 17.0 and failed.is_empty()}

static func absences_fa() -> String:
	return GameState.fa_num(GameState.absences) + " جلسه"

## New school year: promote (or repeat), age +1, new books. Returns a summary line.
static func new_year(promoted: bool) -> String:
	GameState.age += 1
	var line := ""
	if promoted:
		if GameState.grade >= 12:
			GameState.graduated = true
			line = "تبریک! دیپلم گرفتی. حالا می‌توانی برای کنکور بخوانی یا سر کار بروی."
		else:
			GameState.grade += 1
			line = "قبول شدی! امسال " + grade_title() + "."
	else:
		line = "امسال باید پایهٔ " + GRADE_FA[GameState.grade] + " را دوباره بخوانی."
	GameState.marks = {}
	GameState.retake = []
	GameState.absences = 0
	GameState.attended = {}
	GameState.school_year_start = GameState.day - posmod(GameState.day - 1, 7)     # back to Saturday
	GameState.books_given = false
	return line

# ------------------------------------------------------------ lessons + questions
## One-line lesson the teacher writes on the board.
static func lesson_line(subject: String, grade: int) -> String:
	var st := stage(grade)
	var L := {
		"quran": ["روخوانی سورهٔ حمد و توحید با صدای بلند", "قواعد روخوانی: حرکات و تنوین", "معنی کلمات قرآنی پرکاربرد", "تدبر در آیات سورهٔ حجرات"],
		"farsi": ["خواندن درس و پیدا کردن کلمه‌های هم‌خانواده", "نوشتن متن کوتاه با کلمه‌های تازه", "آرایه‌های ادبی: تشبیه و استعاره", "شعر کلاسیک فارسی: سعدی و حافظ"],
		"negaresh": ["نوشتن جمله با نشانه‌های نگارشی", "بند نویسی: مقدمه، بدنه، نتیجه", "انشای توصیفی", "نوشتن گزارش و نقد"],
		"math": ["جمع و تفریق اعداد", "ضرب، تقسیم و کسرها", "معادله و توان", "تابع، مشتق و احتمال"],
		"science": ["حواس پنج‌گانه و گیاهان", "آب، هوا و انرژی", "ماده، نیرو و یاخته", "فیزیک، شیمی و زیست"],
		"dini": ["خدا آفرینندهٔ مهربان", "نماز و پیامبران", "اخلاق و زندگی", "معاد، امامت و سبک زندگی"],
		"social": ["خانواده و همسایه‌ها", "نقشهٔ ایران و استان‌ها", "تاریخ ایران و جغرافیا", "جامعه‌شناسی، اقتصاد و تاریخ"],
		"arabi": ["", "", "اسم، فعل و حرف", "ترجمهٔ متن و قواعد فعل"],
		"english": ["", "", "Greetings and numbers", "Reading and grammar"],
		"other": ["هنر و نقاشی", "کار و فناوری", "تفکر و سبک زندگی", "آمادگی دفاعی و سواد رسانه‌ای"],
	}
	var arr: Array = L.get(subject, ["درس امروز"])
	var s := str(arr[st - 1])
	return s if s != "" else "مرور درس‌های گذشته"

## n multiple-choice questions for a subject at the player's grade: {q, a: [4 options], c: index}.
static func questions(subject: String, grade: int, n: int, rng: RandomNumberGenerator) -> Array:
	var out := []
	if subject == "math":
		for i in n:
			out.append(_math_q(grade, rng))
		return out
	var key := subject + str(stage(grade))
	var bank: Array = []
	bank.append_array(QBANK.get(key, []))
	bank.append_array(SchoolQ.bank(key))                         # v0.6 extra questions
	if ModLoader.extra_questions.has(key):                       # v0.6: questions added by mods
		bank.append_array(ModLoader.extra_questions[key])
	if bank.size() < n:      # stage without its own bank: borrow the nearest one
		for alt in [subject + "3", subject + "1", "farsi" + str(stage(grade))]:
			if bank.size() >= n:
				break
			bank.append_array(QBANK.get(alt, []))
			bank.append_array(SchoolQ.bank(alt))
	var idx := range(bank.size())
	for i in idx.size():
		var j := rng.randi_range(i, idx.size() - 1)
		var t = idx[i]
		idx[i] = idx[j]
		idx[j] = t
	for i in mini(n, idx.size()):
		out.append(_shuffle_q(bank[idx[i]], rng))
	return out

static func _shuffle_q(q: Array, rng: RandomNumberGenerator) -> Dictionary:
	# bank format: [question, correct, wrong1, wrong2, wrong3]
	var opts := [q[1], q[2], q[3], q[4]]
	var order := [0, 1, 2, 3]
	for i in 4:
		var j := rng.randi_range(i, 3)
		var t = order[i]
		order[i] = order[j]
		order[j] = t
	var a := []
	var c := 0
	for k in 4:
		a.append(str(opts[order[k]]))
		if order[k] == 0:
			c = k
	return {"q": q[0], "a": a, "c": c}

static func _num_opts(right: int, rng: RandomNumberGenerator, spread := 3) -> Array:
	var s := {right: true}
	var opts := [right]
	while opts.size() < 4:
		var w := right + rng.randi_range(-spread, spread)
		if w != right and (w >= 0 or right < spread) and not s.has(w):
			s[w] = true
			opts.append(w)
	return opts

static func _fa(n) -> String:
	return GameState.fa_num(n)

static func _math_q(grade: int, rng: RandomNumberGenerator) -> Dictionary:
	var q := ""
	var r := 0
	match grade:
		1:
			var a := rng.randi_range(1, 9)
			var b := rng.randi_range(1, 9 - mini(a, 8))
			q = _fa(a) + " + " + _fa(b) + " = ؟"
			r = a + b
		2:
			var a := rng.randi_range(10, 60)
			var b := rng.randi_range(1, 30)
			if rng.randf() < 0.5:
				q = _fa(a) + " + " + _fa(b) + " = ؟"
				r = a + b
			else:
				q = _fa(a + b) + " − " + _fa(b) + " = ؟"
				r = a
		3:
			var a := rng.randi_range(2, 9)
			var b := rng.randi_range(2, 9)
			q = _fa(a) + " × " + _fa(b) + " = ؟"
			r = a * b
		4:
			var b := rng.randi_range(2, 9)
			r = rng.randi_range(3, 12)
			q = _fa(r * b) + " ÷ " + _fa(b) + " = ؟"
		5:
			var d: int = [2, 4, 5, 10][rng.randi_range(0, 3)]
			var a := rng.randi_range(1, d - 1)
			var b := rng.randi_range(1, d - 1)
			q = "کسر " + _fa(a) + "/" + _fa(d) + " + " + _fa(b) + "/" + _fa(d) + " ؛ صورت کسر حاصل (با همان مخرج) چند است؟"
			r = a + b
		6:
			var p: int = [10, 20, 25, 50][rng.randi_range(0, 3)]
			var n: int = [20, 40, 60, 80, 100, 200][rng.randi_range(0, 5)]
			q = "٪" + _fa(p) + " عدد " + _fa(n) + " چند می‌شود؟"
			r = n * p / 100
		7:
			var a := rng.randi_range(-9, 9)
			var b := rng.randi_range(-9, 9)
			q = "(" + _fa(a) + ") + (" + _fa(b) + ") = ؟"
			r = a + b
			var o := _num_opts(r, rng, 4)
			return _pack(q, o, r)
		8:
			var x := rng.randi_range(1, 9)
			var a := rng.randi_range(2, 6)
			var b := rng.randi_range(1, 9)
			q = "اگر " + _fa(a) + "x + " + _fa(b) + " = " + _fa(a * x + b) + " باشد، x چند است؟"
			r = x
		9:
			var a := rng.randi_range(2, 5)
			var e := rng.randi_range(2, 3)
			q = _fa(a) + " به توان " + _fa(e) + " چند است؟"
			r = int(pow(a, e))
			return _pack(q, _num_opts(r, rng, 6), r)
		10:
			var a := rng.randi_range(1, 5)
			var b := rng.randi_range(1, 9)
			var x := rng.randi_range(-3, 4)
			q = "اگر f(x) = " + _fa(a) + "x + " + _fa(b) + " ، مقدار f(" + _fa(x) + ") چند است؟"
			r = a * x + b
			return _pack(q, _num_opts(r, rng, 5), r)
		11:
			var a := rng.randi_range(2, 6)
			q = "مشتق تابع f(x) = " + _fa(a) + "x² در نقطهٔ x = ۱ چند است؟"
			r = 2 * a
			return _pack(q, _num_opts(r, rng, 4), r)
		_:
			var n := rng.randi_range(4, 6)
			q = "به چند طریق می‌توان " + _fa(n) + " کتاب مختلف را در یک ردیف چید؟ (" + _fa(n) + "!)"
			r = [1, 1, 2, 6, 24, 120, 720][n]
			return _pack(q, [r, r / 2, r + n, r * 2], r)
	return _pack(q, _num_opts(r, rng), r)

static func _pack(q: String, opts: Array, right: int) -> Dictionary:
	var a := []
	var c := 0
	var shuffled := opts.duplicate()
	shuffled.shuffle()
	for i in shuffled.size():
		a.append(GameState.fa_num(shuffled[i]))
		if int(shuffled[i]) == right:
			c = i
	return {"q": q, "a": a, "c": c}

## [question, correct, wrong, wrong, wrong] per subject + stage (1: grades 1-3, 2: 4-6, 3: 7-9, 4: 10-12).
const QBANK := {
	"farsi1": [["کدام کلمه با «دانش» هم‌خانواده است؟", "دانا", "دانه", "دست", "درخت"],
		["جمع «کتاب» کدام است؟", "کتاب‌ها", "کتابی", "کتابدار", "کتابخانه"],
		["متضاد «بزرگ» چیست؟", "کوچک", "بلند", "پهن", "زیاد"],
		["کدام حرف در اول کلمهٔ «آب» آمده است؟", "آ", "ب", "الف کوتاه", "ت"],
		["«مهربان» یعنی کسی که ...", "محبت می‌کند", "می‌دود", "می‌خوابد", "می‌خندد"],
		["کدام جمله درست نوشته شده است؟", "من به مدرسه می‌روم.", "من مدرسه به می‌روم.", "می‌روم من مدرسه.", "مدرسه من می‌روم به."]],
	"farsi2": [["مترادف «شاد» کدام است؟", "خوشحال", "غمگین", "خسته", "آرام"],
		["کدام کلمه «صفت» است؟", "زیبا", "رفتن", "کتاب", "دیروز"],
		["«گل‌ها» جمع کدام کلمه است؟", "گل", "گلی", "گلدان", "گلاب"],
		["سرایندهٔ «شاهنامه» کیست؟", "فردوسی", "سعدی", "حافظ", "مولوی"],
		["در جملهٔ «علی کتاب را خواند» فعل کدام است؟", "خواند", "علی", "کتاب", "را"],
		["متضاد «روشن» چیست؟", "تاریک", "سفید", "زیبا", "گرم"]],
	"farsi3": [["«گلستان» اثر کیست؟", "سعدی", "حافظ", "فردوسی", "عطار"],
		["در «مثل شیر شجاع است» چه آرایه‌ای هست؟", "تشبیه", "واج‌آرایی", "تضاد", "جناس"],
		["نهاد جملهٔ «باران آرام می‌بارد» کدام است؟", "باران", "آرام", "می‌بارد", "ندارد"],
		["«دیوان شمس» از کیست؟", "مولوی", "سعدی", "نظامی", "پروین اعتصامی"],
		["کدام کلمه مرکب است؟", "کتابخانه", "کتاب", "دانش", "خوب"],
		["«ضرب‌المثل» «کار نیکو کردن از پر کردن است» یعنی ...", "تمرین مهارت می‌آورد", "کار زیاد بد است", "نیکی کن", "پر نکن"]],
	"farsi4": [["کدام شاعر «لسان‌الغیب» لقب گرفته است؟", "حافظ", "سعدی", "فردوسی", "جامی"],
		["قالب شعری «غزل» معمولاً چند بیت است؟", "۵ تا ۱۵ بیت", "۲ بیت", "بیش از ۱۰۰ بیت", "فقط ۴ مصراع"],
		["«استعاره» چیست؟", "تشبیهی که یکی از دو طرف آن حذف شده", "تکرار یک صامت", "آوردن دو کلمهٔ متضاد", "هم‌آوایی دو کلمه"],
		["«مثنوی معنوی» در چند دفتر است؟", "شش", "سه", "ده", "یک"],
		["«واج‌آرایی» یعنی ...", "تکرار یک صامت یا مصوت", "تشبیه پنهان", "اغراق", "تلمیح"],
		["«کلیله و دمنه» به چه زبانی از هندی ترجمه شد؟", "پهلوی", "عربی", "ترکی", "یونانی"]],
	"negaresh1": [["پایان جملهٔ خبری چه نشانه‌ای می‌گذاریم؟", "نقطه", "علامت سؤال", "ویرگول", "دو نقطه"],
		["پایان جملهٔ پرسشی چه می‌آید؟", "؟", ".", "!", "،"],
		["کدام املا درست است؟", "مدرسه", "مدرصه", "مذرسه", "مدرسح"],
		["کدام املا درست است؟", "صبح", "سبح", "صبه", "ثبح"],
		["برای جدا کردن چند کلمه در جمله چه می‌گذاریم؟", "ویرگول (،)", "نقطه", "علامت تعجب", "گیومه"],
		["کدام املا درست است؟", "ظهر", "زهر (به معنی نیمروز)", "ضهر", "ذهر"]],
	"negaresh3": [["یک انشای خوب چند بخش دارد؟", "مقدمه، بدنه، نتیجه", "فقط بدنه", "عنوان و امضا", "دو بند"],
		["کدام املا درست است؟", "مسئول", "مسعول", "مصئول", "مسعل"],
		["در «نوشتهٔ توصیفی» بیشتر از چه استفاده می‌کنیم؟", "صفت‌ها و جزئیات", "اعداد", "فرمول", "سؤال"],
		["کدام املا درست است؟", "اجتماعی", "اجتمائی", "اجطماعی", "اجتماای"],
		["گیومه « » برای چه به کار می‌رود؟", "نقل قول مستقیم", "پایان جمله", "شمارش", "سؤال"],
		["کدام املا درست است؟", "ذوق", "زوق", "ضوق", "ظوق"]],
	"quran1": [["سورهٔ اول قرآن کدام است؟", "حمد", "توحید", "ناس", "کوثر"],
		["قرآن چند سوره دارد؟", "۱۱۴", "۳۰", "۱۰۰", "۱۲"],
		["کدام سوره با «قل هو الله احد» شروع می‌شود؟", "توحید", "حمد", "فلق", "ناس"],
		["قرآن به چه زبانی نازل شد؟", "عربی", "فارسی", "عبری", "یونانی"],
		["آخرین سورهٔ قرآن کدام است؟", "ناس", "فلق", "توحید", "بقره"],
		["قرآن چند جزء دارد؟", "۳۰", "۱۱۴", "۶۰", "۱۰"]],
	"quran3": [["طولانی‌ترین سورهٔ قرآن کدام است؟", "بقره", "کوثر", "حمد", "یس"],
		["کوتاه‌ترین سورهٔ قرآن کدام است؟", "کوثر", "بقره", "نساء", "یس"],
		["«تنوین» در «کتابٌ» چه صدایی می‌دهد؟", "ـُن", "ـَن", "ـِن", "بی‌صدا"],
		["«رحمن» به چه معناست؟", "بسیار بخشنده", "پادشاه", "دانا", "توانا"],
		["سورهٔ «حجرات» دربارهٔ چیست؟", "آداب اجتماعی و اخلاقی", "داستان موسی", "روز قیامت", "خلقت آسمان"],
		["کدام سوره «قلب قرآن» نامیده شده؟", "یس", "حمد", "ناس", "بقره"]],
	"science1": [["گیاهان برای رشد به چه نیاز دارند؟", "آب، نور و هوا", "فقط تاریکی", "فقط سنگ", "شکلات"],
		["با کدام حس بو را می‌فهمیم؟", "بویایی", "شنوایی", "بینایی", "چشایی"],
		["آب در سرما به چه تبدیل می‌شود؟", "یخ", "بخار", "سنگ", "شن"],
		["کدام جانور پستاندار است؟", "گاو", "مرغ", "ماهی", "مار"],
		["خورشید به ما چه می‌دهد؟", "نور و گرما", "باران", "برف", "صدا"],
		["کدام قسمت گیاه آب را از خاک می‌گیرد؟", "ریشه", "برگ", "گل", "میوه"]],
	"science2": [["گیاهان برای ساختن غذا از چه استفاده می‌کنند؟", "نور خورشید (فتوسنتز)", "صدا", "سنگ", "تاریکی"],
		["آب در چند درجه (سلسیوس) می‌جوشد؟", "۱۰۰", "۰", "۵۰", "۲۰۰"],
		["کدام سیاره به خورشید نزدیک‌تر است؟", "تیر (عطارد)", "زمین", "مریخ", "مشتری"],
		["هوا بیشتر از چه گازی تشکیل شده؟", "نیتروژن", "اکسیژن", "کربن دی‌اکسید", "هیدروژن"],
		["کدام اندام خون را پمپ می‌کند؟", "قلب", "ریه", "معده", "کبد"],
		["آهنربا کدام را جذب می‌کند؟", "آهن", "چوب", "شیشه", "پلاستیک"]],
	"science3": [["واحد سازندهٔ بدن جانداران چیست؟", "یاخته (سلول)", "اتم", "مولکول آب", "استخوان"],
		["فرمول شیمیایی آب چیست؟", "H₂O", "CO₂", "O₂", "NaCl"],
		["واحد نیرو در SI کدام است؟", "نیوتون", "ژول", "وات", "متر"],
		["کدام گاز برای سوختن لازم است؟", "اکسیژن", "نیتروژن", "هلیم", "آرگون"],
		["مرکز کنترل سلول کجاست؟", "هسته", "دیواره", "واکوئل", "غشا"],
		["سرعت = ...", "مسافت ÷ زمان", "زمان ÷ مسافت", "جرم × شتاب", "نیرو × جابه‌جایی"]],
	"science4": [["قانون دوم نیوتون کدام است؟", "F = m·a", "E = m·c²", "V = I·R", "P = F/A"],
		["عدد اتمی کربن چند است؟", "۶", "۸", "۱۲", "۱"],
		["DNA در کدام بخش سلول جانوری بیشتر است؟", "هسته", "ریبوزوم", "غشا", "واکوئل"],
		["واحد مقاومت الکتریکی چیست؟", "اهم", "آمپر", "ولت", "وات"],
		["pH محلول خنثی چند است؟", "۷", "۰", "۱۴", "۱"],
		["کدام پیوند در NaCl وجود دارد؟", "یونی", "کووالانسی", "فلزی", "هیدروژنی"]],
	"dini1": [["چه کسی ما را آفریده است؟", "خداوند", "خورشید", "ماه", "دریا"],
		["پیامبر اسلام کیست؟", "حضرت محمد (ص)", "حضرت موسی (ع)", "حضرت عیسی (ع)", "حضرت نوح (ع)"],
		["قبل از غذا خوردن چه می‌گوییم؟", "بسم الله", "خداحافظ", "سلام", "تشکر"],
		["نماز صبح چند رکعت است؟", "دو", "سه", "چهار", "یک"],
		["کتاب آسمانی مسلمانان چیست؟", "قرآن", "انجیل", "تورات", "زبور"],
		["وقتی کسی به ما کمک می‌کند چه می‌گوییم؟", "متشکرم", "برو", "نه", "بعداً"]],
	"dini3": [["نماز مغرب چند رکعت است؟", "سه", "دو", "چهار", "پنج"],
		["امام اول شیعیان کیست؟", "حضرت علی (ع)", "امام حسن (ع)", "امام حسین (ع)", "امام رضا (ع)"],
		["ماه روزه‌داری کدام است؟", "رمضان", "محرم", "شعبان", "رجب"],
		["قبلهٔ مسلمانان کجاست؟", "کعبه در مکه", "مسجدالاقصی", "مدینه", "کربلا"],
		["کدام از اصول دین است؟", "توحید", "نماز", "روزه", "حج"],
		["امام هشتم شیعیان کیست؟", "امام رضا (ع)", "امام صادق (ع)", "امام باقر (ع)", "امام جواد (ع)"]],
	"social1": [["پایتخت ایران کجاست؟", "تهران", "اصفهان", "شیراز", "مشهد"],
		["رنگ‌های پرچم ایران کدام است؟", "سبز، سفید، قرمز", "آبی، سفید", "زرد، سبز", "قرمز، مشکی"],
		["کدام شغل به بیماران کمک می‌کند؟", "پزشک", "نانوا", "راننده", "کشاورز"],
		["قانون عبور از خیابان: از کجا رد می‌شویم؟", "خط عابر پیاده", "وسط خیابان", "پشت ماشین", "هر جا"],
		["اعضای خانواده چه کسانی‌اند؟", "پدر، مادر، خواهر و برادر", "همکلاسی‌ها", "معلم‌ها", "همسایه‌ها"],
		["بلندترین قلهٔ ایران کدام است؟", "دماوند", "سهند", "سبلان", "تفتان"]],
	"social3": [["بزرگ‌ترین دریاچهٔ جهان که در شمال ایران است؟", "دریای خزر", "دریاچهٔ ارومیه", "خلیج فارس", "دریای عمان"],
		["تخت جمشید در کدام استان است؟", "فارس", "اصفهان", "یزد", "کرمان"],
		["ایران چند استان دارد؟", "۳۱", "۲۴", "۲۸", "۳۵"],
		["کورش بنیان‌گذار کدام سلسله بود؟", "هخامنشیان", "ساسانیان", "صفویان", "قاجاریان"],
		["پایتخت صفویان در زمان شاه عباس کجا بود؟", "اصفهان", "تبریز", "قزوین", "شیراز"],
		["بزرگ‌ترین استان ایران از نظر مساحت؟", "کرمان", "تهران", "قم", "گیلان"]],
	"arabi3": [["«کتاب» در عربی جمعش چیست؟", "کُتُب", "کتابات", "کاتبون", "مکتب"],
		["«هذا» برای اشاره به ... است.", "نزدیک مذکر", "دور مؤنث", "جمع", "دور مذکر"],
		["معنی «مدرسة» چیست؟", "مدرسه", "معلم", "درس", "کتاب"],
		["فعل «ذَهَبَ» یعنی ...", "رفت", "آمد", "نوشت", "خورد"],
		["«هي» برای ... است.", "مؤنث غایب", "مذکر غایب", "متکلم", "مخاطب"],
		["معنی «شَجَرة» چیست؟", "درخت", "سنگ", "آب", "گل"]],
	"english3": [["How do you say «سلام» in English?", "Hello", "Goodbye", "Thanks", "Sorry"],
		["What is the plural of «book»?", "books", "bookes", "bookies", "book"],
		["«I ___ a student.»", "am", "is", "are", "be"],
		["What color is the sky on a sunny day?", "blue", "green", "black", "red"],
		["«Seven» is the number ...", "۷", "۶", "۸", "۱۷"],
		["Which one is a fruit?", "apple", "chair", "pencil", "bus"]],
	"english4": [["«She ___ to school every day.»", "goes", "go", "going", "gone"],
		["Past tense of «write»?", "wrote", "writed", "written", "writes"],
		["«If I ___ rich, I would travel.»", "were", "am", "be", "been"],
		["Opposite of «cheap»?", "expensive", "easy", "small", "quiet"],
		["«I have lived here ___ 2010.»", "since", "for", "at", "from"],
		["Which is a correct question?", "Where do you live?", "Where you live?", "Where lives you?", "Do where you live?"]],
	"other1": [["رنگ‌های اصلی کدام‌اند؟", "قرمز، زرد، آبی", "سبز، بنفش، نارنجی", "سیاه و سفید", "صورتی، قهوه‌ای"],
		["قبل از غذا چه کنیم؟", "دست‌ها را بشوییم", "بازی کنیم", "بخوابیم", "تلویزیون ببینیم"],
		["برای سلامتی بهتر است ...", "ورزش کنیم", "دیر بخوابیم", "فقط پفک بخوریم", "تکان نخوریم"],
		["کدام وسیله برای بریدن کاغذ است؟", "قیچی", "مداد", "پاک‌کن", "خط‌کش"],
		["زباله را کجا بریزیم؟", "سطل زباله", "خیابان", "جوی آب", "پارک"],
		["با رنگ زرد و آبی چه رنگی ساخته می‌شود؟", "سبز", "قرمز", "بنفش", "نارنجی"]],
	"other3": [["کدام کار در فضای مجازی درست است؟", "رمز عبور را به کسی ندهیم", "هر لینکی را باز کنیم", "عکس شخصی پخش کنیم", "رمز ساده بگذاریم"],
		["خبر جعلی را چطور تشخیص دهیم؟", "منبع آن را بررسی کنیم", "فوراً بازنشر کنیم", "فقط تیتر بخوانیم", "باور کنیم"],
		["در هنگام زلزله کجا پناه بگیریم؟", "زیر میز محکم", "کنار پنجره", "توی آسانسور", "روی پله"],
		["کدام کار به محیط زیست کمک می‌کند؟", "بازیافت", "سوزاندن زباله", "هدر دادن آب", "قطع درخت"],
		["اولین کمک به فرد دچار خونریزی؟", "فشار مستقیم روی زخم", "آب سرد ریختن", "تکان دادن", "خوراندن آب"],
		["کار گروهی یعنی ...", "همکاری برای یک هدف مشترک", "تنها کار کردن", "رقابت بی‌دلیل", "کار نکردن"]],
}
