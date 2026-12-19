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
## (autoload قدیمی `Net` (ENet، پورت 24680) در 0.4 حذف شد؛ فقط همین `Network` مانده.)
##
## وضعیت تست: فقط محلی تست شده (Godot 4.3 headless، یک سرور + دو کلاینت روی ws://127.0.0.1:7860:
## ورود، snapshot، چت و خروج کار کرد). ⚠️ روی Hugging Face Space واقعی (wss از پشت proxy) تست نشده است.

signal status_changed(text: String)
signal connected                                    # کلاینت: وصل شد و ثبت‌نام سرور پذیرفت
signal disconnected
signal player_joined(id: int, pname: String, look: Dictionary)
signal player_left(id: int)
signal snapshot_received(states: Dictionary)        # id -> [pos: Vector3, yaw: float, spd: float, flags: int]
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
const PROTOCOL := 2              # با هر تغییر ناسازگار در RPCها بالا ببرید

var is_server := false
var peer: WebSocketMultiplayerPeer = null
## سرور: id -> {name, look, pos, yaw, spd, t}. کلاینت: نسخهٔ محلی از snapshotها.
var players := {}
var my_name := ""
var my_look := {}

var _snap_t := 0.0
var _send_t := 0.0
var _local_state := [Vector3.ZERO, 0.0, 0.0, 0]
## Hark v0.3: a game client can also HOST (listen server): it runs the server inside the game
## and plays as peer 1 at the same time (same Wi-Fi / LAN).
var hosting := false
var last_status := "آفلاین"
const FLAG_SIT := 1
const FLAG_DRIVE := 2
const FLAG_HIDDEN := 4


# ============================================================ راه‌اندازی
func _ready() -> void:
	chat_received.connect(_log_chat)
	status_changed.connect(func(t): last_status = t)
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
	players.clear()
	print("[server] listening on ws://0.0.0.0:%d  (protocol %d)" % [port, PROTOCOL])
	status_changed.emit("سرور روی پورت %d فعال است" % port)
	return OK


## Listen server inside the game: host plays as peer 1.
func host_game(pname: String, look: Dictionary, port := PORT) -> Error:
	disconnect_from_server(false)
	var err := start_server(port)
	if err != OK:
		status_changed.emit("ساخت سرور ممکن نشد (پورت %d اشغال است؟): %s" % [port, error_string(err)])
		return err
	hosting = true
	host_port = port
	my_name = _clean(pname, MAX_NAME)
	my_look = _clean_look(look)
	players[1] = {"name": my_name if my_name != "" else "میزبان", "look": my_look, "pos": _local_state[0], "yaw": 0.0, "spd": 0.0, "flags": 0, "t": Time.get_ticks_msec()}
	var ips := []
	for ip in IP.get_local_addresses():
		if ip.begins_with("192.168.") or ip.begins_with("10.") or ip.begins_with("172."):
			ips.append("ws://%s:%d" % [ip, port])
	status_changed.emit("میزبان شدی. دوستانت در همین وای‌فای وصل شوند به: " + (", ".join(ips) if ips.size() > 0 else "ws://<IP>:%d" % port))
	return OK

## Accepts ws://IP:7860, wss://name.hf.space, or a bare IP / host (ws:// and :7860 are added).
static func normalize_url(u: String) -> String:
	u = u.strip_edges()
	if u == "":
		return ""
	if not (u.begins_with("ws://") or u.begins_with("wss://")):
		if u.ends_with(".hf.space"):
			u = "wss://" + u
		else:
			u = "ws://" + u
			if u.count(":") < 2:
				u += ":%d" % PORT
	return u

# ============================================================ کلاینت
func connect_to(url := DEFAULT_URL, pname := "", look := {}) -> Error:
	disconnect_from_server(false)
	url = normalize_url(url)
	if url == "" or url.contains("USERNAME-SPACENAME"):
		status_changed.emit("آدرس سرور را وارد کن (مثلاً ws://192.168.1.5:7860).")
		return ERR_INVALID_PARAMETER
	my_name = pname
	my_look = look
	_connect_deadline = Time.get_ticks_msec() + 10000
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


var _connect_deadline := 0

func disconnect_from_server(say_offline := true) -> void:
	var was := peer != null
	if peer != null:
		peer.close()
	# v0.4: read our id before dropping the peer (get_unique_id() errors once the peer is null)
	var my_id := multiplayer.get_unique_id() if multiplayer.multiplayer_peer != null else 0
	multiplayer.multiplayer_peer = null
	peer = null
	is_server = false
	hosting = false
	_connect_deadline = 0
	for id in players.keys():
		if id != my_id:
			player_left.emit(id)
	players.clear()
	if was and say_offline:
		status_changed.emit("آفلاین")

## Name / outfit changed (or the game started after connecting from the main menu).
func update_profile(pname: String, look: Dictionary) -> void:
	my_name = pname
	my_look = look
	if hosting and players.has(1):
		players[1].name = _clean(pname, MAX_NAME)
		players[1].look = _clean_look(look)
		s_player_joined.rpc(1, players[1].name, players[1].look)
	elif is_online() and not is_server:
		c_profile.rpc_id(1, pname, look)

func is_active() -> bool:
	return peer != null

func online_count() -> int:
	return players.size()


func is_online() -> bool:
	return peer != null and peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


## کلاینت هر فریم (یا هر بار که حرکت کرد) این را صدا بزند؛ ارسال خودش محدود به ۱۰Hz است.
func set_local_state(pos: Vector3, yaw: float, spd: float, flags := 0) -> void:
	_local_state = [pos, yaw, spd, flags]
	if hosting and players.has(1):
		var p: Dictionary = players[1]
		p.pos = pos
		p.yaw = wrapf(yaw, -PI, PI)
		p.spd = spd
		p.flags = flags


func send_chat(text: String) -> void:
	if hosting:                                   # v0.9: the host can chat too
		text = _clean(text, MAX_CHAT)
		if text == "":
			return
		var nm: String = players[1].name if players.has(1) else my_name
		s_chat.rpc(nm, text)
		chat_received.emit(nm, text)
	elif is_online() and not is_server:
		c_chat.rpc_id(1, text)

# ============================================================ v0.9 LAN discovery (same Wi-Fi)
# The host shouts a small UDP beacon every second; the Online sheet listens for a few seconds and
# lists the games it heard, so friends join with one tap instead of typing an IP.
const DISCOVERY_PORT := 7862
var _beacon: PacketPeerUDP = null
var host_port := PORT
var _beacon_t := 0.0
var _listen: PacketPeerUDP = null
var found := {}            # url -> {"name", "n", "t"}
var chat_log: Array = []   # [[from, text], ...] newest last (max 30)

func _beacon_tick(delta: float) -> void:
	if not hosting:
		return
	_beacon_t -= delta
	if _beacon_t > 0.0:
		return
	_beacon_t = 1.0
	if _beacon == null:
		_beacon = PacketPeerUDP.new()
		_beacon.set_broadcast_enabled(true)
		_beacon.set_dest_address("255.255.255.255", DISCOVERY_PORT)
	var msg := JSON.stringify({"g": "tbm", "v": PROTOCOL, "name": str(players[1].name) if players.has(1) else my_name, "port": host_port, "n": players.size()})
	_beacon.put_packet(msg.to_utf8_buffer())

func start_discovery() -> void:
	found.clear()
	if _listen != null:
		_listen.close()
	_listen = PacketPeerUDP.new()
	if _listen.bind(DISCOVERY_PORT) != OK:
		_listen = null

func stop_discovery() -> void:
	if _listen != null:
		_listen.close()
	_listen = null

func _listen_tick() -> void:
	if _listen == null:
		return
	while _listen.get_available_packet_count() > 0:
		var pkt := _listen.get_packet()
		var ip := _listen.get_packet_ip()
		var d = JSON.parse_string(pkt.get_string_from_utf8())
		if typeof(d) != TYPE_DICTIONARY or str(d.get("g", "")) != "tbm" or int(d.get("v", 0)) != PROTOCOL:
			continue
		var url := "ws://%s:%d" % [ip, int(d.get("port", PORT))]
		found[url] = {"name": _clean(str(d.get("name", "")), MAX_NAME), "n": int(d.get("n", 1)), "t": Time.get_ticks_msec()}


# ============================================================ حلقه
func _process(delta: float) -> void:
	_listen_tick()
	if peer == null:
		return
	_beacon_tick(delta)
	if _connect_deadline > 0 and not is_server and Time.get_ticks_msec() > _connect_deadline:
		if peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
			disconnect_from_server(false)
			status_changed.emit("اتصال ناموفق بود: سرور جواب نداد (آدرس درست است؟ هر دو در یک وای‌فای هستید؟)")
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
			c_state.rpc_id(1, _local_state[0], _local_state[1], _local_state[2], int(_local_state[3]))


func _broadcast_snapshot() -> void:
	if players.is_empty():
		return
	var states := {}
	for id in players:
		var p: Dictionary = players[id]
		states[id] = [p.pos, p.yaw, p.spd, int(p.get("flags", 0))]
	s_snapshot.rpc(states)          # از سرور به همه (unreliable_ordered)
	if hosting:
		var mine := states.duplicate()
		mine.erase(1)
		snapshot_received.emit(mine)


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
			if hosting:
				player_left.emit(id)
	else:
		players.erase(id)


func _on_connected_to_server() -> void:
	_connect_deadline = 0
	status_changed.emit("وصل شدی؛ در حال ورود…")
	c_hello.rpc_id(1, PROTOCOL, my_name, my_look)


func _on_connection_failed() -> void:
	disconnect_from_server(false)
	status_changed.emit("اتصال ناموفق بود (سرور خواب است یا اینترنت قطع است؟)")


func _on_server_disconnected() -> void:
	disconnect_from_server(false)
	status_changed.emit("ارتباط با سرور قطع شد — بازی تک‌نفره ادامه دارد")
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
	if hosting:
		player_joined.emit(id, pname, safe_look)
		status_changed.emit(pname + " وارد شهر شد")


@rpc("any_peer", "call_remote", "reliable")
func c_profile(pname: String, look: Dictionary) -> void:
	if not is_server:
		return
	var id := multiplayer.get_remote_sender_id()
	if not players.has(id):
		return
	players[id].name = _clean(pname, MAX_NAME) if _clean(pname, MAX_NAME) != "" else players[id].name
	players[id].look = _clean_look(look)
	s_player_joined.rpc(id, players[id].name, players[id].look)
	if hosting:
		player_joined.emit(id, players[id].name, players[id].look)

@rpc("any_peer", "call_remote", "unreliable_ordered")
func c_state(pos: Vector3, yaw: float, spd: float, flags: int) -> void:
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
	p.flags = flags & 7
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
	if hosting:
		chat_received.emit(players[id].name, text)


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

func _log_chat(from_name: String, text: String) -> void:
	chat_log.append([from_name, text])
	if chat_log.size() > 30:
		chat_log.pop_front()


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


