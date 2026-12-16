extends Node
## EXPERIMENTAL LAN multiplayer (ENet). Only syncs player positions/appearance.
## The game itself is single-player; this is the seam where online play will grow
## (server-authoritative economy, police/smuggler roles etc. are NOT implemented).

const PORT := 24680
signal status_changed(text)
var remote_players := {}    # peer_id -> Humanoid
var world: Node3D = null
var local_player: Node3D = null
var _send_t := 0.0
var active := false

func host() -> String:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(PORT, 8)
	if err != OK:
		return "خطا در ساخت سرور: " + str(err)
	multiplayer.multiplayer_peer = peer
	_hook()
	active = true
	var ips := []
	for ip in IP.get_local_addresses():
		if ip.begins_with("192.") or ip.begins_with("10.") or ip.begins_with("172."):
			ips.append(ip)
	var t := "میزبان فعال شد (آزمایشی). آی‌پی: " + ", ".join(ips)
	status_changed.emit(t)
	return t

func join(ip: String) -> String:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip.strip_edges(), PORT)
	if err != OK:
		return "خطا در اتصال: " + str(err)
	multiplayer.multiplayer_peer = peer
	_hook()
	active = true
	return "در حال اتصال به " + ip + " ..."

func leave() -> void:
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	active = false
	for id in remote_players.keys():
		remote_players[id].queue_free()
	remote_players.clear()
	status_changed.emit("آفلاین")

func _hook() -> void:
	if not multiplayer.peer_connected.is_connected(_on_peer_connected):
		multiplayer.peer_connected.connect(_on_peer_connected)
		multiplayer.peer_disconnected.connect(_on_peer_disconnected)
		multiplayer.connected_to_server.connect(func(): status_changed.emit("وصل شدی! (آزمایشی)"))
		multiplayer.connection_failed.connect(func(): status_changed.emit("اتصال ناموفق بود"); active = false)

func _on_peer_connected(id: int) -> void:
	status_changed.emit("بازیکن جدید وصل شد: " + str(id))
	rpc_id(id, "rpc_hello", GameState.player_name, GameState.appearance)

func _on_peer_disconnected(id: int) -> void:
	if remote_players.has(id):
		remote_players[id].queue_free()
		remote_players.erase(id)

@rpc("any_peer", "reliable")
func rpc_hello(pname: String, look: Dictionary) -> void:
	var id := multiplayer.get_remote_sender_id()
	_ensure_remote(id, pname, look)

func _ensure_remote(id: int, pname: String, look: Dictionary) -> Humanoid:
	if remote_players.has(id):
		return remote_players[id]
	if world == null:
		return null
	var h := Humanoid.new()
	world.add_child(h)
	h.apply_appearance(look)
	Mat.label3d(h, pname, Vector3(0, 2.1, 0), 48, Color(1, 1, 0.6))
	var lbl: Label3D = h.get_child(h.get_child_count() - 1)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	remote_players[id] = h
	return h

@rpc("any_peer", "unreliable")
func rpc_state(pos: Vector3, yaw: float, spd: float) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not remote_players.has(id):
		return
	var h: Humanoid = remote_players[id]
	h.set_meta("target", pos)
	h.rotation.y = yaw
	h.walk_speed = spd

func _process(delta: float) -> void:
	if not active or multiplayer.multiplayer_peer == null:
		return
	for id in remote_players:
		var h: Humanoid = remote_players[id]
		if h.has_meta("target"):
			h.position = h.position.lerp(h.get_meta("target"), min(1.0, 10.0 * delta))
	_send_t += delta
	if _send_t > 0.1 and local_player != null:
		_send_t = 0.0
		var lp = local_player
		var model: Node3D = lp.model
		rpc("rpc_state", lp.global_position, model.global_rotation.y, lp.model.walk_speed)
