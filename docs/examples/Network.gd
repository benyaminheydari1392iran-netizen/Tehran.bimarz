extends Node
## Network.gd — نمونهٔ autoload شبکهٔ آنلاین برای «تهران بی‌مرز» (Godot 4.3)
##
## یک فایل برای هر دو طرف:
##   • سرور: وقتی بازی با `--server` اجرا شود یا export «dedicated server» باشد
##     (OS.has_feature("dedicated_server"))، روی پورت 7860 با WebSocket گوش می‌دهد.
##     TLS را Hugging Face جلوی Space انجام می‌دهد، پس سرور ws ساده است.
##   • کلاینت: به wss://USERNAME-SPACENAME.hf.space وصل می‌شود.
##
## مدل: server-authoritative ساده. کلاینت فقط «حالت خودش» را می‌فرستد؛ سرور سرعت را
## بررسی می‌کند، نام/چت را تمیز می‌کند و snapshot همه را ۱۰ بار در ثانیه پخش می‌کند.
## پول، خرید، آسیب و نقش‌ها هنوز سمت کلاینت‌اند و باید به این الگو منتقل شوند.
##
## نصب: Project Settings → Autoload → Path: res://scripts/network.gd , Name: Network
## (autoload قدیمی `Net` = LAN آزمایشی را فعلاً نگه دارید؛ این جایگزین آینده است.)
##
## وضعیت تست: فقط محلی تست شده (Godot 4.3 headless، یک سرور + دو کلاینت روی ws://127.0.0.1:7860:
## ورود، snapshot، چت و خروج کار کرد). ⚠️ روی Hugging Face Space واقعی (wss از پشت proxy) تست نشده است.

signal status_changed(text: String)
signal connected                                    # کلاینت: وصل شد و ثبت‌نام سرور پذیرفت
signal disconnected
signal player_joined(id: int, pname: String, look: Dictionary)
signal player_left(id: int)
signal snapshot_received(states: Dictionary)        # id -> [pos: Vector3, yaw: float, spd: float]
signal chat_received(from_name: String, text: String)

const PORT := 7860
## آدرس Space خودتان را اینجا بگذارید (یا از تنظیمات بازی بخوانید).
const DEFAULT_URL := "wss://USERNAME-SPACENAME.hf.space"
const MAX_PLAYERS := 32
const SNAPSHOT_HZ := 10.0
const CLIENT_SEND_HZ := 10.0
const MAX_SPEED := 40.0          # m/s — بیشتر از این = تقلب یا تله‌پورت (ماشین ~۱۴۰ km/h)
const MAX_NAME := 24
const MAX_CHAT := 200
const PROTOCOL := 1              # با هر تغییر ناسازگار در RPCها بالا ببرید

var is_server := false
var peer: WebSocketMultiplayerPeer = null
## سرور: id -> {name, look, pos, yaw, spd, t}. کلاینت: نسخهٔ محلی از snapshotها.
var players := {}
var my_name := ""
var my_look := {}

var _snap_t := 0.0
var _send_t := 0.0
var _local_state := [Vector3.ZERO, 0.0, 0.0]


# ============================================================ راه‌اندازی
func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	if is_server_mode():
		start_server()


## true وقتی این پروسه باید سرور باشد.
static func is_server_mode() -> bool:
	if OS.has_feature("dedicated_server"):
		return true
	return "--server" in OS.get_cmdline_args() or "--server" in OS.get_cmdline_user_args()


# ============================================================ سرور
func start_server(port := PORT) -> Error:
	peer = WebSocketMultiplayerPeer.new()
	# bind روی همهٔ آدرس‌ها؛ داخل Docker لازم است.
	var err := peer.create_server(port, "*")
	if err != OK:
		push_error("Network: create_server failed: %s" % error_string(err))
		return err
	multiplayer.multiplayer_peer = peer
	is_server = true
	print("[server] listening on ws://0.0.0.0:%d  (protocol %d)" % [port, PROTOCOL])
	status_changed.emit("سرور روی پورت %d فعال است" % port)
	return OK


# ============================================================ کلاینت
func connect_to(url := DEFAULT_URL, pname := "", look := {}) -> Error:
	disconnect_from_server()
	my_name = pname
	my_look = look
	peer = WebSocketMultiplayerPeer.new()
	var tls: TLSOptions = TLSOptions.client() if url.begins_with("wss://") else null
	var err := peer.create_client(url, tls)
	if err != OK:
		status_changed.emit("خطا در اتصال: " + error_string(err))
		return err
	multiplayer.multiplayer_peer = peer
	is_server = false
	status_changed.emit("در حال اتصال به سرور…")
	return OK


func disconnect_from_server() -> void:
	if peer != null:
		peer.close()
	multiplayer.multiplayer_peer = null
	peer = null
	players.clear()


func is_online() -> bool:
	return peer != null and peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


## کلاینت هر فریم (یا هر بار که حرکت کرد) این را صدا بزند؛ ارسال خودش محدود به ۱۰Hz است.
func set_local_state(pos: Vector3, yaw: float, spd: float) -> void:
	_local_state = [pos, yaw, spd]


func send_chat(text: String) -> void:
	if is_online() and not is_server:
		c_chat.rpc_id(1, text)


# ============================================================ حلقه
func _process(delta: float) -> void:
	if peer == null:
		return
	if is_server:
		_snap_t += delta
		if _snap_t >= 1.0 / SNAPSHOT_HZ:
			_snap_t = 0.0
			_broadcast_snapshot()
	elif is_online():
		_send_t += delta
		if _send_t >= 1.0 / CLIENT_SEND_HZ:
			_send_t = 0.0
			c_state.rpc_id(1, _local_state[0], _local_state[1], _local_state[2])


func _broadcast_snapshot() -> void:
	if players.is_empty():
		return
	var states := {}
	for id in players:
		var p: Dictionary = players[id]
		states[id] = [p.pos, p.yaw, p.spd]
	s_snapshot.rpc(states)          # از سرور به همه (unreliable_ordered)


# ============================================================ سیگنال‌های multiplayer
func _on_peer_connected(id: int) -> void:
	if not is_server:
		return
	if players.size() >= MAX_PLAYERS:
		print("[server] full, kicking ", id)
		peer.disconnect_peer(id)
		return
	print("[server] peer connected ", id, " (waiting for hello)")


func _on_peer_disconnected(id: int) -> void:
	if is_server:
		if players.has(id):
			print("[server] left ", id, " ", players[id].name)
			players.erase(id)
			s_player_left.rpc(id)
	else:
		players.erase(id)


func _on_connected_to_server() -> void:
	status_changed.emit("وصل شدی؛ در حال ورود…")
	c_hello.rpc_id(1, PROTOCOL, my_name, my_look)


func _on_connection_failed() -> void:
	status_changed.emit("اتصال ناموفق بود (سرور خواب است یا اینترنت قطع است؟)")
	disconnect_from_server()


func _on_server_disconnected() -> void:
	status_changed.emit("ارتباط با سرور قطع شد")
	disconnect_from_server()
	disconnected.emit()


# ============================================================ RPC: کلاینت → سرور
# همهٔ RPCها باید در هر دو طرف با همین اسم و همین مسیر نود (/root/Network) وجود داشته باشند.

@rpc("any_peer", "call_remote", "reliable")
func c_hello(protocol: int, pname: String, look: Dictionary) -> void:
	if not is_server:
		return
	var id := multiplayer.get_remote_sender_id()
	if protocol != PROTOCOL:
		s_rejected.rpc_id(id, "نسخهٔ بازی با سرور فرق دارد؛ بازی را به‌روز کن.")
		peer.disconnect_peer(id)
		return
	pname = _clean(pname, MAX_NAME)
	if pname == "":
		pname = "بازیکن %d" % (id % 1000)
	# look فقط کلیدهای شناخته‌شده و رشته/عدد را نگه می‌دارد (جلوی دادهٔ بزرگ/مخرب)
	var safe_look := _clean_look(look)
	players[id] = {"name": pname, "look": safe_look, "pos": Vector3.ZERO, "yaw": 0.0, "spd": 0.0,
		"t": Time.get_ticks_msec()}
	print("[server] hello ", id, " ", pname, "  online=", players.size())
	# به تازه‌وارد: همهٔ بازیکن‌های موجود
	for other in players:
		if other != id:
			s_player_joined.rpc_id(id, other, players[other].name, players[other].look)
	# به همه (از جمله خودش): تازه‌وارد
	s_player_joined.rpc(id, pname, safe_look)
	s_welcome.rpc_id(id, id)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func c_state(pos: Vector3, yaw: float, spd: float) -> void:
	if not is_server:
		return
	var id := multiplayer.get_remote_sender_id()
	if not players.has(id):
		return
	var p: Dictionary = players[id]
	var now := Time.get_ticks_msec()
	var dt: float = max(0.05, (now - int(p.t)) / 1000.0)
	# اعتبارسنجی سادهٔ سمت سرور: پرش بیش از حد = رد (موقعیت قبلی می‌ماند)
	if p.pos != Vector3.ZERO and pos.distance_to(p.pos) > MAX_SPEED * dt + 2.0:
		return
	if not (is_finite(pos.x) and is_finite(pos.y) and is_finite(pos.z)):
		return
	p.pos = pos
	p.yaw = wrapf(yaw, -PI, PI)
	p.spd = clampf(spd, 0.0, MAX_SPEED)
	p.t = now


@rpc("any_peer", "call_remote", "reliable")
func c_chat(text: String) -> void:
	if not is_server:
		return
	var id := multiplayer.get_remote_sender_id()
	if not players.has(id):
		return
	text = _clean(text, MAX_CHAT)
	if text == "":
		return
	s_chat.rpc(players[id].name, text)


# ============================================================ RPC: سرور → کلاینت
# "authority" = فقط سرور (peer 1) حق صدا زدن دارد.

@rpc("authority", "call_remote", "reliable")
func s_welcome(my_id: int) -> void:
	status_changed.emit("آنلاین شدی (شناسه %d)" % my_id)
	connected.emit()


@rpc("authority", "call_remote", "reliable")
func s_rejected(reason: String) -> void:
	status_changed.emit(reason)


@rpc("authority", "call_remote", "reliable")
func s_player_joined(id: int, pname: String, look: Dictionary) -> void:
	if id == multiplayer.get_unique_id():
		return
	players[id] = {"name": pname, "look": look}
	player_joined.emit(id, pname, look)


@rpc("authority", "call_remote", "reliable")
func s_player_left(id: int) -> void:
	players.erase(id)
	player_left.emit(id)


@rpc("authority", "call_remote", "unreliable_ordered")
func s_snapshot(states: Dictionary) -> void:
	states.erase(multiplayer.get_unique_id())   # خودمان را محلی حرکت می‌دهیم
	snapshot_received.emit(states)


@rpc("authority", "call_remote", "reliable")
func s_chat(from_name: String, text: String) -> void:
	chat_received.emit(from_name, text)


# ============================================================ کمکی
func _clean(s: String, max_len: int) -> String:
	s = s.strip_edges().replace("\n", " ").replace("\r", " ")
	if s.length() > max_len:
		s = s.substr(0, max_len)
	return s


const LOOK_KEYS := ["gender", "skin", "hair", "hair_color", "beard", "top", "shirt", "top_pat", "jacket", "jacket_col",
	"jacket_pat", "bottom", "pants", "bottom_pat", "shoes", "shoes_col", "headwear", "scarf_col", "scarf_pat", "hat", "hat_col", "hat_pat", "acc", "acc_col"]

func _clean_look(look: Dictionary) -> Dictionary:
	var out := {}
	for k in LOOK_KEYS:
		if not look.has(k):
			continue
		var v = look[k]
		match typeof(v):
			TYPE_STRING:
				out[k] = _clean(v, 16)
			TYPE_INT, TYPE_FLOAT:
				out[k] = v
			TYPE_ARRAY:
				var arr := []
				for x in v.slice(0, 8):
					if typeof(x) == TYPE_STRING:
						arr.append(_clean(x, 16))
				out[k] = arr
			TYPE_DICTIONARY:
				var d := {}
				for kk in (v as Dictionary).keys().slice(0, 8):
					if typeof(kk) == TYPE_STRING and typeof(v[kk]) == TYPE_STRING:
						d[_clean(kk, 16)] = _clean(v[kk], 8)
				out[k] = d
	return out


# ============================================================ نمونهٔ اتصال به دنیای بازی (کلاینت)
# در main.gd (فقط کلاینت):
#
#   Network.player_joined.connect(func(id, n, look):
#       var h := Humanoid.new(); add_child(h); h.apply_appearance(Humanoid.normalize(look)); remote[id] = h)
#   Network.player_left.connect(func(id): if remote.has(id): remote[id].queue_free(); remote.erase(id))
#   Network.snapshot_received.connect(func(st):
#       for id in st: if remote.has(id):
#           remote[id].set_meta("target", st[id])      # در _process با lerp نرم حرکت دهید
#   )
#   # هر فریم:
#   Network.set_local_state(player.global_position, player.yaw, player.velocity.length())
#
# و در ابتدای Main._ready برای سرور headless:
#   if Network.is_server_mode():
#       return      # سرور شهر/HUD/گرافیک نمی‌سازد
