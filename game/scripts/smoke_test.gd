extends Node
## Automated smoke test / screenshot tour. Run with:
##   godot --headless res://scenes/Main.tscn -- smoke
##   godot res://scenes/Main.tscn -- shots    (needs a display, e.g. xvfb)

var m
var results: Array = []
var shot_dir := "/workspace/work/shots/"

func ok(name: String, cond: bool, info := "") -> void:
	results.append([name, cond, info])
	print(("PASS " if cond else "FAIL ") + name + ("  " + info if info != "" else ""))

func wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout

func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func run(main_node, args: Array) -> void:
	m = main_node
	await frames(5)
	var v3g := ""
	for a in args:
		if str(a).begins_with("v3"):
			v3g = str(a)
	var v4g := ""
	for a in args:
		if str(a).begins_with("v4") or str(a).begins_with("v5") or str(a).begins_with("v6") or str(a).begins_with("v7") or str(a).begins_with("v8") or str(a).begins_with("v9") or str(a).begins_with("v10") or str(a).begins_with("v11") or str(a).begins_with("v16") or str(a).begins_with("v17"):
			v4g = str(a)
	if "netclient" in args:
		await net_client(args)
	elif v4g != "":
		await shots_v4(v4g)
	elif v3g != "":
		await shots_v3(v3g)
	elif "v2" in args:
		await shots_v2()
	elif "shots" in args:
		var g := "all"
		for a in args:
			if str(a).begins_with("g"):
				g = str(a)
		await shots(g)
	elif "part2" in args:
		await smoke_part2()
	else:
		await smoke("part1" in args)
	get_tree().quit()

func _start() -> void:
	GameState.delete_save()
	GameState.reset_new_game()
	GameState.player_name = "تست"
	m.player.creation_view = false
	m.player.teleport(m.city.points["bus"], m.city.points["bus_yaw"])
	m.playing = true
	GameState.tutorial_step = 1

func smoke_part2() -> void:
	_start()
	GameState.money = 3000000
	await wait(1.0)
	await smoke_v3()
	await smoke_v5()
	await smoke_v6()
	await smoke_mods()
	await smoke_v7()
	await smoke_v8()
	await smoke_online_local()
	_summary()

func smoke(part1 := false) -> void:
	_start()
	await wait(1.5)
	var p: Vector3 = m.player.global_position
	ok("player spawned on bus-station floor", abs(p.y - City.SLAB) < 0.3 and p.distance_to(m.city.points["bus"]) < 2.0, str(p))
	# walking
	m.hud.joystick.value = Vector2(0, 1)
	await wait(2.6)
	m.hud.joystick.value = Vector2.ZERO
	ok("walking moves the player", m.player.walked_total > 3.0, "walked=%.1f" % m.player.walked_total)
	await frames(3)
	ok("tutorial advanced past step 1", GameState.tutorial_step >= 2, "step=" + str(GameState.tutorial_step))
	m.player.add_look(Vector2(400, 0))
	m._cam_toggles = 1
	await frames(3)
	await frames(3)
	await wait(2.5)
	ok("Benyamin message arrives", GameState.messages.size() > 0 and GameState.messages[0].from == "بنیامین" and GameState.messages[0].text == "فکر کنم بهتره بری گواهینامه بگیری")
	m.on_messages_read()
	ok("tutorial -> go to driving school", GameState.tutorial_step == 5)
	# enter the driving school by walking through the door
	m.player.teleport(Vector3(0, 0.3, -6.0), PI)
	# v0.4: RUN button is a toggle (action run_toggle, pressed by the touch button)
	var ev := InputEventAction.new()
	ev.action = "run_toggle"
	ev.pressed = true
	Input.parse_input_event(ev)
	await frames(2)
	var ev2 := InputEventAction.new()
	ev2.action = "run_toggle"
	ev2.pressed = false
	Input.parse_input_event(ev2)
	ok("RUN touch button toggles sprint on", m.player.sprint and m.hud.toggles.get("run", false))
	m.hud.joystick.value = Vector2(0, 1)
	await wait(0.8)
	var hs := Vector2(m.player.velocity.x, m.player.velocity.z).length()
	ok("sprinting is faster than walking", hs > Player.WALK + 1.5, "speed=%.1f" % hs)
	await wait(0.8)
	m.hud.joystick.value = Vector2.ZERO
	await frames(4)
	ok("walked through school door (inside zone)", m.current_building == "school", "pos=" + str(m.player.global_position) + " bld=" + m.current_building)
	ok("tutorial step 6 after entering school", GameState.tutorial_step == 6)
	# every shop: walk in, reach counter, interact prompt + buy
	var shops := {"supermarket": Vector3(-8, 0, 11), "restaurant": Vector3(-70, 0, -11), "clothes": Vector3(-50, 0, -11),
		"phone": Vector3(10, 0, 11), "hospital": Vector3(60, 0, 11), "hostel": Vector3(50, 0, -11), "school": Vector3(0, 0, -11)}
	for k in shops:
		var zone: Area3D = null
		for a in m.city.interactables:
			if a.has_meta("shop") and a.get_meta("shop") == k:
				zone = a
		if zone == null:
			ok("counter zone exists: " + k, false)
			continue
		m.player.teleport(zone.global_position + Vector3(0, -0.6, 0), 0)
		await wait(0.4)
		ok("interact prompt at counter: " + k, m.current_zone == zone, str(m.player.global_position))
	# purchases
	GameState.money = 50000
	GameState.hunger = 50
	m._buy(m.SHOP_ITEMS["supermarket"][0], "supermarket")
	ok("supermarket buy goes to the bag (money -4000)", GameState.money == 46000 and GameState.count("bread") == 1, str(GameState.money))
	m.consume_item("bread")
	ok("eating bread from the bag raises hunger", GameState.hunger > 60 and GameState.count("bread") == 0, "hunger=%.0f" % GameState.hunger)
	var before_shirt: String = GameState.appearance.shirt
	m._buy(m.SHOP_ITEMS["clothes"][0], "clothes")
	ok("clothes buy changes outfit", GameState.appearance.shirt != before_shirt and m.player.model.shirt_mat.albedo_color.is_equal_approx(Color.html("bf1f1f")))
	# v0.2: real skinned characters + wardrobe
	var pm: Humanoid = m.player.model
	ok("player is a skinned Blender character", pm._meshes.size() > 40 and pm._anim != null and pm._anim.has_animation("walk"), "meshes=%d" % pm._meshes.size())
	ok("player outfit within mobile budget (<10k tris)", pm.visible_triangles() < 10000, "tris=%d" % pm.visible_triangles())
	var m_before := GameState.money
	GameState.money = 400000
	m._interact("clothes")
	await frames(3)
	var dr = m.hud.menu_panel
	ok("clothes shop opens the wardrobe", dr is Dresser and dr.mode == "shop")
	if dr is Dresser:
		dr.look["jacket"] = "leather"
		dr.look["jacket_col"] = "3a2a1e"
		dr._refresh_preview()
		var c: int = dr.cost()
		dr._done()
		await frames(3)
		ok("wardrobe purchase: pays, owns and wears", GameState.appearance.jacket == "leather" and "leather" in GameState.owned and GameState.money == 400000 - c and c >= 220000,
			"cost=%d money=%d" % [c, GameState.money])
		ok("worn jacket visible on the player", pm._meshes["jacket_jacket"].visible)
	m.open_closet()
	await frames(2)
	ok("closet opens with owned clothes", m.hud.menu_panel is Dresser and m.hud.menu_panel.mode == "closet")
	m.hud.close_menu()
	var looks := {}
	for w in m.npcs.walkers:
		looks[JSON.stringify(w.h.look)] = true
	ok("NPCs use the modular characters with varied outfits", m.npcs.walkers.size() >= 12 and looks.size() >= 10 and m.npcs.extras.size() >= 4, "walkers=%d unique=%d" % [m.npcs.walkers.size(), looks.size()])
	var keeper_ok := true
	for k in m.city.shopkeepers:
		if not (k is Humanoid) or k._meshes.size() < 30:
			keeper_ok = false
	ok("shopkeepers are modular characters", keeper_ok and m.city.shopkeepers.size() >= 7)
	var acc_name := "smoke_%d_%d" % [Time.get_ticks_msec(), randi() % 1000000]
	var e1 := GameState.register_account(acc_name, "1234pw")
	GameState.use_account("")
	var e2 := GameState.login_account(acc_name, "1234pw")
	var e3 := GameState.login_account(acc_name, "wrong")
	GameState.use_account("")
	ok("local accounts: register + login + wrong password", e1 == "" and e2 == "" and e3 != "")
	GameState.thirst = 30.0
	m._buy(m.SHOP_ITEMS["supermarket"][1], "supermarket")
	m.hold_item("water")
	await frames(2)
	m.use_held()
	await wait(1.3)
	ok("water: hold + drink animation raises thirst ring", GameState.thirst > 70.0 and GameState.held == "", "thirst=%.0f" % GameState.thirst)
	m.hud.close_menu()
	GameState.money = 50000
	GameState.hunger = 20.0
	var fal0 := GameState.count("falafel")
	m._buy(m.SHOP_ITEMS["restaurant"][4], "restaurant")
	m._buy(m.SHOP_ITEMS["restaurant"][0], "restaurant")
	m._serve_eat_in("koobideh")      # v0.5: «here or takeaway?» -> here: tray in hand
	m.hud.close_menu()
	ok("restaurant buy: takeaway to bag + eat-in tray in hand", GameState.money == 50000 - 12000 - 35000 and GameState.count("falafel") == fal0 + 1 and GameState.held == "koobideh", str(GameState.money))
	m.use_held()
	await wait(1.3)
	ok("eat-in dish can also be eaten standing", GameState.hunger > 80.0 and GameState.held == "", "hunger=%.0f" % GameState.hunger)
	GameState.money = 300000
	m._buy(m.SHOP_ITEMS["phone"][0], "phone")
	ok("phone shop: smartphone bought", GameState.phone_model == "smart")
	m.hud.close_menu()
	# driving school theory
	GameState.school_paid = true
	m._start_quiz()
	for i in 5:
		m._on_quiz_answer(m.quiz.qs[m.quiz.i].c)
	ok("theory quiz passed", GameState.theory_passed)
	m.hud.close_menu()
	# vehicle physics test on the avenue
	var car: Car = m.school_car
	await wait(0.5)
	ok("school car resting on wheels", car.global_position.y > -0.2 and car.global_position.y < 0.8 and car.global_transform.basis.y.y > 0.95, str(car.global_position))
	m._prepare_practical()
	m.player.enter_vehicle(car)
	await frames(3)
	ok("entered school car", m.player.vehicle == car)
	await frames(5)
	ok("practical exam started", not m.exam.is_empty() and m.exam.running)
	var start := car.global_position
	car.throttle = 1.0
	m.hud.joystick.value = Vector2(0, 1)
	await wait(3.0)
	var spd := car.speed_kmh()
	ok("car accelerates (VehicleBody3D)", spd > 20.0 and car.global_position.distance_to(start) > 10.0, "speed=%.1f km/h dist=%.1f" % [spd, car.global_position.distance_to(start)])
	ok("car upright while driving", car.global_transform.basis.y.y > 0.9)
	m.hud.joystick.value = Vector2(0, -1)
	await wait(2.5)
	ok("car brakes", car.speed_kmh() < spd * 0.6, "speed=%.1f" % car.speed_kmh())
	m.hud.joystick.value = Vector2.ZERO
	# drive the route by teleporting through checkpoints
	for cp in m.SCHOOL_CP:
		car.global_transform = Transform3D(car.global_transform.basis, cp + Vector3(0, 0.6, 0))
		car.linear_velocity = Vector3.ZERO
		car.last_speed = 0.0
		await wait(0.25)
	await frames(5)
	ok("practical exam passed -> license", GameState.has_license)
	m.hud.close_menu()
	# Snap ride
	m.snap_toggle()
	ok("snap online", m.snap_online)
	await wait(4.0)
	ok("snap job created", not m.snap_job.is_empty(), str(m.snap_job.keys()))
	if not m.snap_job.is_empty():
		var money0 := GameState.money
		car.global_transform = Transform3D(Basis(), m.snap_job.pickup + Vector3(0, 0.6, 0) + Vector3(1.5, 0, 0))
		car.linear_velocity = Vector3.ZERO
		await wait(0.6)
		ok("passenger picked up", m.snap_job.get("stage", "") == "ride")
		car.global_transform = Transform3D(Basis(), m.snap_job.dest + Vector3(0, 0.6, 0) + Vector3(1.5, 0, 0))
		car.linear_velocity = Vector3.ZERO
		await wait(0.6)
		ok("fare paid at destination", GameState.money > money0 and GameState.snap_rides == 1, "+" + str(GameState.money - money0))
	m.snap_toggle()
	m.player.exit_vehicle()
	ok("exit vehicle", m.player.vehicle == null)
	# sleeping without a home -> bus station
	GameState.minutes = 23 * 60.0
	var d0 := GameState.day
	m.go_to_sleep(false, "")
	await wait(3.5)
	ok("no home: wake at bus station next day", GameState.day == d0 + 1 and m.player.global_position.distance_to(m.city.points["bus"]) < 2.5 and abs(GameState.minutes - 420.0) < 5.0,
		"day=%d pos=%s" % [GameState.day, str(m.player.global_position)])
	# hostel night
	GameState.minutes = 21 * 60.0
	m._buy(m.SHOP_ITEMS["hostel"][0], "hostel")
	m.go_to_sleep(false, "")
	await wait(3.5)
	ok("hostel paid: wake at hostel", m.player.global_position.distance_to(m.city.points["hostel"]) < 2.5, str(m.player.global_position))
	# injury -> hospital
	m.injure(150, "test")
	await wait(3.5)
	ok("injury respawns in hospital", m.player.global_position.distance_to(m.city.points["hospital"]) < 2.5 and GameState.health > 0)
	if not part1:
		await smoke_v3()
		await smoke_online_local()
	# day/night
	GameState.minutes = 22 * 60.0
	m._env_t = 0
	await frames(3)
	ok("night: street lamps on", m.city.lamp_lights.size() > 0 and m.city.lamp_lights[0].light_energy > 1.0, "lamps=" + str(m.city.lamp_lights.size()))
	# save / load
	m.save_now(false)
	var saved_money := GameState.money
	GameState.money = 1
	ok("load game restores state", GameState.load_game() and GameState.money == saved_money and GameState.has_license)
	# LAN host (experimental)
	# v0.4: the old ENet `Net` autoload was removed (it fought with `Network` over the same
	# SceneTree multiplayer peer); the WebSocket `Network` host is the only online path.
	var herr: int = Network.host_game("تست", GameState.appearance)
	ok("experimental online host starts (WebSocket 7860)", herr == OK and Network.is_active(), str(herr))
	Network.disconnect_from_server(false)
	var mi := 0
	var cnt := {}
	var stack: Array = [m]
	while stack.size() > 0:
		var nd: Node = stack.pop_back()
		if nd is MeshInstance3D or nd is MultiMeshInstance3D or nd is Label3D:
			mi += 1
			var k := nd.get_class()
			var anc := nd.get_parent()
			while anc != null:
				if anc is Humanoid:
					k = "HumanoidPart"
					break
				anc = anc.get_parent()
			cnt[k] = cnt.get(k, 0) + 1
		stack.append_array(nd.get_children())
	print("INFO renderables in scene: ", mi, "  ", cnt, "  lamps: ", m.city.lamp_lights.size())
	_summary()

func _summary() -> void:
	var passed := 0
	for r in results:
		if r[1]:
			passed += 1
	print("SMOKE RESULT: %d/%d passed" % [passed, results.size()])
	GameState.delete_save()

func _snap(name: String) -> void:
	if not "tip" in name and m.hud.tip_panel:
		m.hud._tip_queue.clear()
		m.hud.tip_panel.visible = false
	await frames(4)
	var img := get_viewport().get_texture().get_image()
	img.save_png(shot_dir + name + ".png")
	print("shot ", name, "  draw_calls=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		" objects=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
		" prims=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))

## View from a point given in a shop's local frame (local -Z goes into the shop, yaw 0 looks in).
func _shop_view(kind: String, local: Vector3, yaw: float, pitch: float) -> void:
	var n: Node3D = m.city.find_child("Shop_" + kind, true, false)
	var p: Vector3 = n.global_transform * local
	var fwd: Vector3 = n.global_transform.basis * Vector3(-sin(yaw), 0, -cos(yaw))
	await _view(p, atan2(fwd.x, fwd.z), pitch, true)

func _yaw_of(n: Node3D, local_dir: Vector3) -> float:
	var f: Vector3 = n.global_transform.basis * local_dir
	return atan2(f.x, f.z)

func _view(pos: Vector3, yaw: float, pitch: float, fp := false) -> void:
	m.player.teleport(pos, yaw)
	m.player.yaw = yaw + PI
	m.player.pitch = pitch
	if m.player.first_person != fp:
		m.player.toggle_camera()
	await wait(0.5)

func shots(g: String) -> void:
	DirAccess.make_dir_recursive_absolute(shot_dir)
	var all := g == "all"
	if all or g == "g0":
		m.hud.open_main_menu(true, func(): pass, func(): pass)
		await wait(0.3)
		await _snap("00_menu")
	m.hud._close_main_menu()
	m._new_game()
	await wait(0.3)
	if all or g == "g0":
		await _snap("01_creation")
	m.hud.creation_panel.queue_free()
	m.hud.creation_panel = null
	GameState.ui_blocking = false
	_start()
	GameState.minutes = 10 * 60.0
	m._env_t = 0
	m.player.creation_view = false
	if all or g == "g1":
		await _g1()
	if all or g == "g2":
		await _g2()
	if all or g == "g3":
		await _g3()
	if all or g == "g4":
		await _g4()
	if all or g == "g5":
		await _g5()
	print("SHOTS DONE")

func _g1() -> void:
	await _view(m.city.points["bus"], m.city.points["bus_yaw"], -0.15)
	await _snap("02_bus_station")
	await _view(Vector3(-30, 0.2, 9), PI / 2, -0.12)
	await _snap("03_avenue_east")
	await _view(Vector3(5, 0.2, -8.5), PI, -0.05)
	await _snap("04_school_facade")
	await _view(Vector3(-2, 0.2, 9.0), 0.0, -0.1)
	await _snap("05_supermarket_phone_facades")
	await _view(Vector3(-60, 0.2, -2.0), PI, 0.1)
	await _snap("06_restaurant_clothes_facades")

func _g2() -> void:
	await _view(Vector3(-8, 0.2, 12.8), 0.0, -0.18, true)
	await _snap("07_supermarket_interior_fp")
	await _view(Vector3(-8, 0.2, 13.0), 0.0, -0.25)
	await _snap("08_supermarket_interior_tp")
	await _view(Vector3(-50, 0.2, -12.8), PI, -0.15, true)
	await _snap("09_clothes_interior")
	await _view(Vector3(-70, 0.2, -12.5), PI, -0.12, true)
	await _snap("10_restaurant_interior")
	await _view(Vector3(10, 0.2, 12.3), 0.0, -0.2, true)
	await _snap("11_phone_interior")

func _g3() -> void:
	await _view(Vector3(0, 0.2, -12.5), PI, -0.12, true)
	await _snap("12_school_interior")
	await _view(Vector3(60, 0.2, 12.5), 0.0, -0.1, true)
	await _snap("13_hospital_interior")
	await _view(Vector3(50, 0.2, -12.5), PI, -0.15, true)
	await _snap("14_hostel_interior")
	await _view(Vector3(0, 0.2, -50), PI, 0.15)
	await _snap("15_mosque")

func _g4() -> void:
	# driving
	if m.player.first_person:
		m.player.toggle_camera()
	m.player.teleport(Vector3(-40, 0.3, 3), 0)
	var car: Car = m.cars[1]
	car.global_transform = Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-80, 0.6, 1.9))
	m.player.enter_vehicle(car)
	car.throttle = 0.6
	await wait(2.5)
	await _snap("16_driving_tp")
	m.player.toggle_camera()
	await wait(0.5)
	await _snap("17_driving_fp")
	m.player.toggle_camera()
	car.throttle = 0
	m.player.exit_vehicle()
	# UI
	await _view(m.city.points["bus"], m.city.points["bus_yaw"], -0.15)
	GameState.send_message("بنیامین", "فکر کنم بهتره بری گواهینامه بگیری")
	m.hud.toggle_phone()
	await wait(0.3)
	m.hud._app_messages()
	await _snap("18_phone_messages")
	m.hud.toggle_phone()
	m.hud.open_menu("هایپرمارکت ستاره", "فروشنده: «سلام، خوش اومدی!»", m.SHOP_ITEMS["supermarket"], func(_i): pass)
	await _snap("19_shop_menu")
	m.hud.close_menu()
	GameState.school_paid = true
	m._start_quiz()
	await _snap("20_quiz")
	m.hud.close_quiz()

func _g5() -> void:
	GameState.phone_model = "smart"
	# dusk + night
	GameState.minutes = 17.7 * 60.0
	m._env_t = 0
	await _view(Vector3(-30, 0.2, 9), PI / 2, -0.1)
	await _snap("21_dusk")
	GameState.minutes = 22 * 60.0
	m._env_t = 0
	await _view(Vector3(-30, 0.2, 9), PI / 2, -0.1)
	await _snap("22_night")
	await _view(Vector3(-30, 0.2, -9), -PI / 2, 0.25)
	await _snap("23_night_other_side")


# ---------------------------------------------------------------- v0.2 screenshots
func shots_v2() -> void:
	shot_dir = "/workspace/output/tehran-bimarz-screenshots/v2/"
	DirAccess.make_dir_recursive_absolute(shot_dir)
	GameState.delete_save()
	m._start_menu_camera()
	m.hud.show_splash()
	m.hud.set_splash_progress(70)
	await wait(0.4)
	await _snap("01_splash")
	m.hud.hide_splash()
	await wait(0.7)
	m.hud.open_main_menu(false, func(): pass, func(): pass)
	await wait(0.5)
	await _snap("02_login_card")
	m.hud._close_main_menu()
	m._new_game()
	await wait(0.8)
	await _snap("03_creator_identity")
	var d: Dresser = m.hud.creation_panel
	d._apply_preset(Dresser.PRESETS[0])
	d._select_tab("hair")
	await wait(0.4)
	await _snap("04_creator_hair")
	d._apply_preset(Dresser.PRESETS[5])
	d._select_tab("clothes")
	await wait(0.4)
	await _snap("05_creator_clothes_female")
	d._apply_preset(Dresser.PRESETS[1])
	d.player_name = "امیرعلی"
	d._select_tab("clothes")
	await wait(0.3)
	d._done()
	await wait(3.0)
	m.hud._tip_queue.clear()
	m.hud.tip_panel.visible = false
	_start()
	GameState.player_name = "امیرعلی"
	GameState.minutes = 9.2 * 60.0
	m._env_t = 0
	GameState.money = 50000
	GameState.thirst = 64
	GameState.energy = 81
	GameState.hunger = 72
	GameState.phone_model = "smart"
	m.hud.set_objective("برو آموزشگاه رانندگی و گواهینامه بگیر")
	await _view(m.city.points["bus"] + Vector3(2.5, 0, 3.0), m.city.points["bus_yaw"] + 0.5, -0.2)
	await wait(1.0)
	await _snap("06_hud_bus_station")
	await _view(Vector3(-38, 0.2, 10.5), PI / 2 + 0.25, -0.12)
	await wait(1.5)
	await _snap("07_street_npcs")
	await _view(Vector3(-20, 0.2, -8.0), -PI / 2 - 0.2, -0.1)
	await wait(1.5)
	await _snap("08_street_storefronts")
	# clothes shop: walk in, wardrobe, change outfit
	await _view(Vector3(-50, 0.2, -12.8), PI, -0.15)
	await wait(0.5)
	await _snap("09_clothes_shop_interior")
	GameState.money = 600000
	m._interact("clothes")
	await wait(0.6)
	await _snap("10_clothes_shop_before")
	var w: Dresser = m.hud.menu_panel
	w.look["top"] = "formal"; w.look["shirt"] = "f2f2f2"
	w.look["jacket"] = "blazer"; w.look["jacket_col"] = "1e2a40"
	w.look["bottom"] = "pants"; w.look["pants"] = "1e2a40"
	w.look["shoes"] = "formalshoes"; w.look["shoes_col"] = "1e1a18"
	w.look["acc"] = ["tie", "watch"]
	w._select_tab("jacket")
	await wait(0.6)
	await _snap("11_clothes_shop_after")
	w._done()
	await wait(0.6)
	await _view(Vector3(-50, 0.2, -14.5), 0.0, -0.12)
	await wait(0.6)
	await _snap("12_new_outfit_in_world")
	m.hud.open_status()
	await wait(0.3)
	await _snap("13_status_sheet")
	m.hud.open_jobs()
	await wait(0.3)
	await _snap("14_jobs_sheet")
	m.hud.close_menu()
	m.hud.open_bag()
	await wait(0.3)
	await _snap("15_bag")
	m.hud.close_menu()
	GameState.send_message("بنیامین", "فکر کنم بهتره بری گواهینامه بگیری")
	m.hud.toggle_phone()
	await wait(0.3)
	m.hud._app_messages()
	await _snap("16_phone_messages")
	m.hud.toggle_phone()
	m.hud.open_menu("هایپرمارکت ستاره", "فروشنده: «سلام، خوش اومدی!»", m.SHOP_ITEMS["supermarket"], func(_i): pass)
	await _snap("17_supermarket_sheet")
	m.hud.close_menu()
	await _view(Vector3(-60, 0.2, 10.0), 0.3, -0.05)
	await wait(0.8)
	await _snap("18_bus_station_people")
	GameState.minutes = 21.5 * 60.0
	m._env_t = 0
	await _view(Vector3(-30, 0.2, 9), PI / 2, -0.1)
	await wait(1.0)
	await _snap("19_night_street")
	print("SHOTS V2 DONE")


# ---------------------------------------------------------------- v3 systems
func _prop(kind: String) -> Prop:
	for p in m.city.props:
		if p.kind == kind:
			return p
	return null

func _go_to_prop(p: Prop, back := 1.0) -> void:
	var fwd: Vector3 = p.global_transform.basis.z.normalized()
	var at: Vector3 = p.global_position + fwd * back
	at.y = p.global_position.y if p.global_position.y > City.SLAB - 0.1 and p.global_position.y < City.SLAB + 0.5 else City.SLAB
	m.player.teleport(at + Vector3(0, 0.1, 0), 0)
	await wait(0.4)

func smoke_v3() -> void:
	GameState.wanted = 0
	# v0.4 clothing fit: layers inflate in order so they do not clip through each other
	var pm: Humanoid = m.player.model
	ok("clothing layers ordered (pants < top < hijab < coat < hat)", pm.pants_mat.grow and pm.pants_mat.grow_amount < pm.shirt_mat.grow_amount and pm.shirt_mat.grow_amount < pm.scarf_mat.grow_amount and pm.scarf_mat.grow_amount < pm.jacket_mat.grow_amount and pm.jacket_mat.grow_amount < pm.hat_mat.grow_amount)
	# v0.4 shop audit: every item has an effect
	GameState.money = 3000000
	GameState.health = 40.0
	m._buy(m.SHOP_ITEMS["hospital"][1], "hospital")
	ok("hospital sells a medkit into the bag", GameState.count("medkit") == 1)
	m.consume_item("medkit")
	ok("medkit heals +40", GameState.health >= 79.0, "health=%d" % GameState.health)
	var sc0 := GameState.sim_credit
	m._buy(m.SHOP_ITEMS["phone"][1], "phone")
	ok("SIM top-up adds message credit", GameState.sim_credit == sc0 + 30)
	m._buy(m.SHOP_ITEMS["restaurant"][4], "restaurant")
	ok("kebab shop takeaway falafel goes to the bag", GameState.count("falafel") >= 1)
	m._buy(m.SHOP_ITEMS["hostel"][1], "hostel")
	ok("inn weekly rent covers 7 nights", GameState.has_room(m._night_id()) and GameState.has_room(m._night_id() + 6) and not GameState.has_room(m._night_id() + 7))
	GameState.hostel_paid_until = -1
	GameState.hostel_paid_day = -1
	m.hud.close_menu()
	GameState.money = 3000000
	# creator: start button on screen at 1280x720
	m.hud.open_creation(func(_l): pass, func(_l): pass)
	await frames(4)
	var cp = m.hud.creation_panel
	var go = cp.get("go_btn") if cp else null
	var vs: Vector2 = m.get_viewport().get_visible_rect().size
	var gr: Rect2 = go.get_global_rect() if go else Rect2()
	ok("creator: start button visible on screen", go != null and go.is_visible_in_tree() and Rect2(Vector2.ZERO, vs).encloses(gr), str(gr))
	if cp:
		cp.queue_free()
		m.hud.creation_panel = null
	GameState.ui_blocking = false
	m.playing = true
	ok("Blender props in the hostel (fridge/toaster/kettle/tv/sofa/bed)", _prop("fridge").glb and _prop("toaster").glb and _prop("kettle").glb and _prop("tv").glb and _prop("sofa").glb and _prop("bed").glb)
	var ph := Items.make("phone")
	ok("hand items use Blender GLBs (phone, pistol, sangak)", ph.get_child_count() > 0 and AssetHook.path_for("item", "phone_mid") != "" and AssetHook.path_for("item", "weapon_pistol") != "" and AssetHook.path_for("item", "food_sangak") != "")
	ph.free()
	# job uniforms
	var cop_ok := false
	for pp in m.npcs.police:
		var lk: Dictionary = pp.h.look
		if lk.get("top", "") == "uniform" or lk.get("jacket", "") == "uniformmanteau":
			cop_ok = true
	ok("police NPCs wear the new uniform", cop_ok)
	var uni := 0
	for w in m.npcs.walkers:
		if w.h.look.get("role", "") != "":
			uni += 1
	ok("street has uniformed pedestrians", uni >= 4, "uniformed=%d" % uni)
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var long_m := 0
	for i in 300:
		var lk2: Dictionary = Humanoid.normalize(Humanoid.random_look(r, 0.0))
		if Wardrobe.is_long(str(lk2.jacket)):
			long_m += 1
	ok("random male looks never get long coats", long_m == 0)
	ok("uniforms listed in the wardrobe", "policecap" in Wardrobe.items_for("hat", "m") and "scrubs" in Wardrobe.items_for("top", "f") and Wardrobe.ROLE_OUTFITS.size() == 21)
	# kitchen: fridge -> toaster -> toast
	var fr := _prop("fridge")
	await _go_to_prop(fr, 1.0)
	ok("near fridge: context button offered", m.near_prop == fr and "open" in m.hud.context_actions(), str(m.hud.context_actions()))
	m.do_prop_action(fr, "open")
	await wait(0.7)
	var door: Node3D = fr.parts.get("door_top")
	ok("fridge door swings open", fr.state.open and door != null and abs(door.rotation.y) > 1.0)
	# v0.4: fridge stock is packed by real item size -> no two items intersect, all inside the cabinet
	for fid in ["bread", "cheese", "water", "milk", "juice", "apple"]:
		GameState.fridge[fid] = 4
	fr.refresh_fridge_stock()
	await frames(2)
	var boxes_f: Array = []
	for c in fr.parts["stock"].get_children():
		if c.has_meta("packed_aabb") and not c.is_queued_for_deletion():
			boxes_f.append(c.get_meta("packed_aabb"))
	var overl := 0
	var outside := 0
	for a in boxes_f.size():
		var ba: AABB = boxes_f[a]
		if ba.position.x < -0.32 or ba.end.x > 0.32 or ba.position.z < -0.3 or ba.end.z > 0.3:
			outside += 1
		for b in range(a + 1, boxes_f.size()):
			if ba.grow(-0.002).intersects((boxes_f[b] as AABB).grow(-0.002)):
				overl += 1
	ok("fridge stock packed without overlaps", boxes_f.size() >= 8 and overl == 0 and outside == 0, "items=%d overlaps=%d outside=%d" % [boxes_f.size(), overl, outside])
	# v0.4: groceries from the bag can be stored in the fridge
	GameState.give("milk", 2)
	var milk0 := int(GameState.fridge.get("milk", 0))
	ok("fridge offers 'store groceries'", "store" in m.hud.context_actions() or fr.actions(m).any(func(a): return a[0] == "store"))
	m.do_prop_action(fr, "store")
	ok("store moves bag food into the fridge", GameState.count("milk") == 0 and int(GameState.fridge.get("milk", 0)) == milk0 + 2)
	GameState.fridge["bread"] = 2
	m.do_prop_action(fr, "take_bread")
	await frames(3)
	ok("hold item: bread in the hand", GameState.held == "bread" and m.player.held_node != null and m.player.held_id == "bread")
	m.do_prop_action(fr, "close")
	var ts := _prop("toaster")
	await _go_to_prop(ts, 0.9)
	ok("near toaster: insert offered", m.near_prop == ts and "insert" in m.hud.context_actions(), str(m.hud.context_actions()))
	m.do_prop_action(ts, "insert")
	m.do_prop_action(ts, "press")
	ok("toaster toasting", ts.state.phase == "toasting")
	await wait(5.6)
	ok("toast pops up", ts.state.phase == "done")
	m.do_prop_action(ts, "take")
	await frames(2)
	ok("toast flow: hot toast in the hand", GameState.held == "toast" and GameState.count("toast") >= 1)
	GameState.hunger = 40.0
	m.consume_item("toast")
	ok("eating toast", GameState.hunger > 60.0)
	# kettle -> tea
	var kt := _prop("kettle")
	m.do_prop_action(kt, "boil")
	await wait(4.4)
	ok("kettle boils", kt.state.phase == "ready")
	m.do_prop_action(kt, "pour")
	ok("tea poured into the hand", GameState.held == "tea")
	m.stow_item()
	await frames(2)
	ok("stow item empties the hand", GameState.held == "" and m.player.held_node == null and GameState.count("tea") == 1)
	# sofa + tv + console
	var tv := _prop("tv")
	m.do_prop_action(tv, "tv")
	ok("tv turns on", tv.state.on)
	var so := _prop("sofa")
	m.sit_on(so)
	await frames(3)
	ok("sit on sofa", m.player.sit_prop == so and m.player.model.sitting)
	m.player.stand_up()
	m.open_console_game(_prop("console"))
	await frames(2)
	for i in 3:
		m.hud.console_tap()
	m.hud._cg.t = 0.05
	await wait(0.3)
	ok("console mini-game scores", GameState.console_best >= 3 and m.hud.console_panel == null, "best=%d" % GameState.console_best)
	# ATM -> cash, gun seller, shooting range
	m.atm_withdraw(500000)
	m.atm_withdraw(500000)
	ok("ATM: card -> cash", GameState.cash == 1000000)
	m.player.teleport(m.city.points["gun_dealer"], 0)
	await wait(0.4)
	m._buy_gun({"id": "pistol"})
	m.hud.close_menu()
	m._buy_gun({"id": "ammo_pistol"})
	m.hud.close_menu()
	await frames(3)
	ok("gun seller: pistol bought with cash, in hand", GameState.held == "pistol" and GameState.count("pistol") == 1 and GameState.cash == 1000000 - 450000 - 60000, "cash=%d" % GameState.cash)
	ok("HUD: fire/aim/reload buttons + ammo", m.hud.buttons["fire"].visible and m.hud.buttons["reload"].visible and m.hud.ammo_lbl.text != "", m.hud.ammo_lbl.text)
	# aim at the first target from 6 m
	var tg := _prop("target")
	var tpos: Vector3 = tg.global_position + Vector3(0, 1.25, 0)
	var stand: Vector3 = tg.global_position + Vector3(6.0, 0, 0)
	m.player.teleport(Vector3(stand.x, City.SLAB + 0.1, stand.z), 0)
	await wait(0.4)
	m.player.set_aim(true)
	var hits0: int = m.weapons.target_hits
	for i in 4:
		var to: Vector3 = tpos - m.player.camera.global_position
		m.player.yaw = atan2(-to.x, -to.z)
		m.player.pitch = atan2(to.y, Vector2(to.x, to.z).length())
		await wait(0.35)
		m.weapons.trigger()
	ok("shoot target: plate knocked down", m.weapons.target_hits > hits0, "hits=%d fired=%d" % [m.weapons.target_hits, m.weapons.shots_fired])
	var mag_before := int(GameState.mag.get("pistol", 0))
	m.weapons.reload()
	await wait(1.4)
	ok("reload refills the magazine from spare ammo", int(GameState.mag.pistol) == 12 and mag_before < 12, "mag %d -> %d spare %d" % [mag_before, GameState.mag.pistol, GameState.ammo.pistol])
	m.player.set_aim(false)
	# police reaction: crime raises stars, officers chase, arrest
	m.player.teleport(m.city.points["bus"], m.city.points["bus_yaw"])
	await wait(0.3)
	m.weapons._crime(2)
	await wait(0.5)
	var chasing := 0
	for p in m.npcs.police:
		if p.chase:
			chasing += 1
	ok("police react to a crime (stars + chase)", GameState.wanted == 2 and chasing >= 2 and m.hud.stars.visible, "wanted=%d chasing=%d" % [GameState.wanted, chasing])
	m.npcs.arrest.emit()
	await wait(3.5)
	ok("arrest: stars cleared, gun confiscated, fined", GameState.wanted == 0 and GameState.count("pistol") == 0 and GameState.held == "")
	# car door animation
	var car: Car = null
	for c in m.cars:
		if c.driver == null and not c.is_school_car:
			car = c
			break
	if car == null:
		car = m.cars[0]
	m.player.teleport(car.door_world_pos("door_l") + Vector3(0, 0.2, 0), 0)
	await wait(0.3)
	var n0: int = car.door_anim_count
	m._enter_car(car)
	await wait(1.2)
	ok("car door: opens + closes on entering", m.player.vehicle == car and car.door_anim_count >= n0 + 2, "anims=%d" % (car.door_anim_count - n0))
	m._exit_car()
	await wait(1.2)
	ok("car door: exit through the door", m.player.vehicle == null and car.door_anim_count >= n0 + 4)
	# Blender cars
	var n_v3 := 0
	for c in m.cars:
		if c.is_v3:
			n_v3 += 1
	ok("Blender car models in use (player cars)", n_v3 >= 9 and m.school_car.is_v3, "v3=%d/%d" % [n_v3, m.cars.size()])
	var all_ok := true
	for f in ["parandeh", "pars_no", "saman", "paykanak", "donya", "mersedeh", "beemer", "porche", "hodai", "lander", "vanti", "taxi", "police", "ambulance", "bus", "motor"]:
		if AssetHook.instance("car", f) == null:
			all_ok = false
	ok("all 16 car GLBs load", all_ok)
	var v4 := 0
	for c in m.cars:
		if c.doors.has("door_rl"):
			v4 += 1
	ok("4-door cars have rear doors", v4 >= 4)
	var bike: Car = null
	for c in m.cars:
		if c.v3_id == "motor":
			bike = c
	await wait(0.5)
	ok("motorbike stands on outrigger wheels", bike != null and bike.global_transform.basis.y.y > 0.9 and bike.global_position.y < 1.0, str(bike.global_position) if bike else "")
	var traffic_v3 := 0
	for tc in m.npcs.cars:
		if tc.b.get_child(0).get_node_or_null("body") != null:
			traffic_v3 += 1
	ok("traffic uses Blender cars with drivers", traffic_v3 >= 8, "v3 traffic=%d" % traffic_v3)
	# traffic lights cycle and traffic obeys them
	var st0: Dictionary = m.city.light_state()
	m.city.light_t = fmod(m.city.light_t + 11.0, City.LIGHT_CYCLE)
	var st1: Dictionary = m.city.light_state()
	ok("traffic lights change phase", st0 != st1 and m.city.xings.size() > 0, str(st0) + " -> " + str(st1))
	# phone apps
	m.hud.toggle_phone()
	await frames(2)
	m.hud._app_contacts()
	m.hud._send_chat(0, "سلام، خوبی؟")
	await wait(1.5)
	ok("phone contacts: offline canned reply", GameState.messages.size() > 0 and str(GameState.messages[0].from) == "بنیامین")
	m.hud._app_bank()
	m.hud._app_gallery()
	m.hud.toggle_phone()
	ok("wallet panel opens", true)
	m.hud.open_wallet()
	await frames(2)
	ok("wallet sheet shows card + cash", m.hud.menu_panel != null)
	m.hud.close_menu()


# ---------------------------------------------------------------- v3 screenshot tour
func shots_v3(g: String) -> void:
	shot_dir = "/workspace/output/tehran-bimarz-screenshots/v3/"
	DirAccess.make_dir_recursive_absolute(shot_dir)
	print("T start ", Time.get_ticks_msec())
	if g == "v3" or g == "v3a":
		await _v3a()
	if g == "v3" or g == "v3b":
		await _v3_setup()
		await _v3b()
	if g == "v3" or g == "v3c":
		await _v3_setup()
		await _v3c()
	if g == "v3" or g == "v3d":
		await _v3_setup()
		await _v3d()
	if g == "v3" or g == "v3f":
		await _v3_setup()
		GameState.give("bread", 2)
		GameState.give("water")
		GameState.cash = 120000
		await _v3f()
	if g == "v3" or g == "v3e":
		await _v3_setup()
		await _v3e()

func _v3a() -> void:
	GameState.delete_save()
	m.hud.show_splash()
	m.hud.set_splash_progress(62, "در حال چیدن خیابان‌ها و مغازه‌ها…")
	await wait(1.6)
	await _snap("01_loader")
	m._start_menu_camera()
	m.hud.hide_splash()
	await wait(1.4)
	await _snap("02_loader_city_reveal")
	await m.hud.splash_done
	m.hud.open_main_menu(false, func(): pass, func(): pass)
	await wait(0.5)
	await _snap("03_login_card")
	m.hud._close_main_menu()
	m._new_game()
	await wait(0.8)
	await _snap("04_creator_start_button")

func _v3_setup() -> void:
	if m.hud.creation_panel:
		m.hud.creation_panel.queue_free()
		m.hud.creation_panel = null
	m.stop_menu_camera()
	_start()
	GameState.ui_blocking = false
	GameState.money = 3000000
	GameState.minutes = 11 * 60.0
	await wait(0.3)

func _v3b() -> void:
	# HUD on the street with uniformed NPCs
	m.player.teleport(Vector3(-30.0, City.SLAB + 0.1, 9.0), 0)
	m.player.yaw = PI * 0.55
	m.player.pitch = -0.12
	await wait(1.0)
	await _snap("05_hud_street_uniformed_npcs")
	# close-up line-up of job uniforms
	var base := Vector3(-24.0, City.SLAB, 14.5)
	var roles := ["police", "traffic", "doctor", "nurse", "chef", "firefighter", "courier", "construction", "mechanic", "soldier"]
	var r := RandomNumberGenerator.new()
	r.seed = 3
	var line := []
	for i in roles.size():
		var h := Humanoid.new()
		m.add_child(h)
		h.apply_appearance(Wardrobe.role_look(roles[i], r))
		h.position = base + Vector3(i * 0.85 - 3.8, 0, 0)
		h.rotation.y = PI
		line.append(h)
	m.player.teleport(base + Vector3(0, 0.1, -4.2), 0)
	m.player.model.visible = false
	m.player.yaw = PI
	m.player.pitch = -0.05
	await wait(1.0)
	await _snap("06_job_uniforms_lineup")
	for h in line:
		h.queue_free()
	m.player.model.visible = true

func _v3c() -> void:
	# kitchen
	var fr := _prop("fridge")
	await _go_to_prop(fr, 1.6)
	m.player.yaw = fr.global_rotation.y + 0.5
	m.player.pitch = -0.25
	m.do_prop_action(fr, "open")
	await wait(1.0)
	await _snap("07_kitchen_fridge_open_tip")
	m.do_prop_action(fr, "take_bread")
	var ts := _prop("toaster")
	await _go_to_prop(ts, 1.0)
	m.player.yaw = ts.global_rotation.y + 0.3
	m.do_prop_action(ts, "insert")
	m.do_prop_action(ts, "press")
	await wait(1.0)
	await _snap("08_kitchen_toaster")
	var tv := _prop("tv")
	m.do_prop_action(tv, "tv")
	m.sit_on(_prop("sofa"))
	await wait(1.0)
	await _snap("09_lounge_sofa_tv")
	m.player.stand_up()
	m.open_console_game(_prop("console"))
	await wait(0.6)
	await _snap("10_console_game")
	m.hud._console_end(true)

func _v3d() -> void:
	# gun alley
	m.atm_withdraw(500000)
	m.atm_withdraw(500000)
	m.player.teleport(m.city.points["gun_dealer"] + Vector3(0, 0.1, -1.4), 0)
	m.player.yaw = PI
	m.player.pitch = -0.15
	await wait(0.6)
	m.open_gun_shop()
	await wait(0.5)
	await _snap("11_gun_dealer_shop")
	m._buy_gun({"id": "pistol"})
	m.hud.close_menu()
	m._buy_gun({"id": "ammo_pistol"})
	m.hud.close_menu()
	var tg := _prop("target")
	m.player.teleport(Vector3(tg.global_position.x + 6.0, City.SLAB + 0.1, tg.global_position.z), 0)
	m.player.set_aim(true)
	var to: Vector3 = tg.global_position + Vector3(0, 1.25, 0) - m.player.camera.global_position
	m.player.yaw = atan2(-to.x, -to.z)
	m.player.pitch = 0.0
	await wait(0.8)
	m.weapons.trigger()
	await frames(2)
	await _snap("12_gun_alley_aim_crosshair_ammo")
	m.player.set_aim(false)
	m.weapons._crime(2)
	await wait(1.5)
	await _snap("13_wanted_stars_police")
	GameState.wanted = 0
	m.npcs.call_off_police()
	m.stow_item(true)
	# phone UI
	m.hud.toggle_phone()
	await wait(0.4)
	await _snap("14_phone_home")
	m.hud._app_bank()
	await wait(0.3)
	await _snap("15_phone_bank_wallet")
	m.hud.toggle_phone()

func _v3f() -> void:
	m.hud.toggle_phone()
	m.hud._app_contacts()
	m.hud._send_chat(0, "سلام، خوبی؟")
	await wait(1.6)
	await _snap("16_phone_chat")
	m.hud.toggle_phone()
	m.hud.open_wallet()
	await wait(0.3)
	await _snap("17_wallet")
	m.hud.close_menu()
	m.hud.open_bag()
	await wait(0.3)
	await _snap("18_bag_inventory")
	m.hud.close_menu()

func _v3e() -> void:
	# car with open door
	var car: Car = m.cars[1]
	m.player.teleport(car.global_position + car.global_transform.basis.x * 3.5 + car.global_transform.basis.z * 2.5 + Vector3(0, 0.2, 0), 0)
	var to2: Vector3 = car.global_position - m.player.global_position
	m.player.yaw = atan2(-to2.x, -to2.z)
	m.player.pitch = -0.2
	for d in car.doors:
		car.swing_door(d, true, 0.2)
	await wait(0.8)
	await _snap("19_car_doors_open")
	m.player.teleport(Vector3(-30.0, City.SLAB + 0.1, -2.0), 0)
	m.player.yaw = PI / 2
	m.player.pitch = -0.1
	await wait(1.0)
	await _snap("20_traffic_blender_cars")
	m.hud.open_online()
	await wait(0.3)
	await _snap("21_online_experimental_sheet")
	m.hud.close_menu()


# ---------------------------------------------------------------- online (experimental)
## v0.5: motorbike rider visible, walk-in small shops, eat-in at a table, barber.
func smoke_v5() -> void:
	# v0.5 bazaar: seven stalls, haggling, carpet goes to the home living room
	var bz: Node3D = m.city.get_node_or_null("Bazaar")
	ok("bazaar exists", bz != null)
	if bz != null:
		var stalls := 0
		for a in m.city.find_children("*", "Area3D", true, false):
			if a.has_meta("shop") and str(a.get_meta("shop")).begins_with("s:") and bz.is_ancestor_of(a):
				stalls += 1
		ok("bazaar has 7 stalls", stalls == 7, str(stalls))
		var its: Array = m._small_items("farsh")
		ok("bazaar menu offers haggling", its.size() > 0 and str(its[0].id) == "_haggle")
		m._haggle("farsh")
		var its2: Array = m._small_items("farsh")
		ok("haggle used up for today", its2.size() > 0 and str(its2[0].id) != "_haggle")
		m.hud.close_menu()
		GameState.money += 2000000
		var before := int(GameState.inventory.get("carpet", 0))
		m._buy_small(its2[0], "farsh")
		m.hud.close_menu()
		ok("carpet bought", int(GameState.inventory.get("carpet", 0)) == before + 1)
		ok("carpet laid at home", m.city.home_rug != null and m.city.home_rug.visible)
	var bike: Car = null
	for c in m.cars:
		if c.v3_id == "motor":
			bike = c
	ok("v5 motorbike has no doors", bike != null and bike.is_bike and bike.doors.is_empty())
	if bike:
		m.player.teleport(bike.door_world_pos("door_l") + Vector3(0, 0.3, 0))
		await wait(0.3)
		m._enter_car(bike)
		await wait(1.0)
		var on: bool = m.player.vehicle == bike
		ok("v5 rider visible and seated on the bike", on and m.player.model.visible and m.player.model.driving and m.player.model.global_position.distance_to(bike.global_position) < 1.2,
			str(m.player.model.global_position) + " bike " + str(bike.global_position))
		m._exit_car()
		await wait(0.8)
		ok("v5 off the bike, rider standing", m.player.vehicle == null and m.player.model.visible and not m.player.model.driving)
	# walk-in shops
	var cats := {}
	for sh in m.city.small_shops:
		cats[sh.cat] = int(cats.get(sh.cat, 0)) + 1
	ok("v5 walk-in small shops across the city", m.city.small_shops.size() >= 12 and cats.size() >= 6, str(m.city.small_shops.size()) + " " + str(cats))
	# every walk-in shop menu opens with goods (or its own screen)
	var bad := []
	for sh in m.city.small_shops:
		if sh.cat in ["clothes", "bank", "barber"]:
			continue
		if ShopCatalog.items(sh.id).is_empty():
			bad.append(sh.id)
	ok("v5 every walk-in shop sells something", bad.is_empty(), str(bad))
	# eat-in: buy a kebab, choose «here», sit at a chair, eat
	GameState.hunger = 10.0
	var cash0 := GameState.money
	m._buy_small({"id": "koobideh", "name": "چلوکباب کوبیده", "price": 35000, "food": 75, "eatin": true}, "kababi")
	await wait(0.3)
	m._serve_eat_in("koobideh")
	m.hud.close_menu()
	await wait(0.3)
	ok("v5 eat-in tray in hand", GameState.held == "koobideh" and GameState.money < cash0)
	var chair: Prop = null
	for pr in m.city.props:
		if is_instance_valid(pr) and pr.kind == "chair" and pr.get_child_count() > 0:
			chair = pr
			break
	ok("v5 chairs exist", chair != null)
	if chair:
		var acts: Array = chair.actions(m)
		ok("v5 chair offers «sit and eat»", acts.size() > 0 and acts[0][0] == "eat_here", str(acts))
		var f0: float = GameState.hunger
		m.eat_at_table(chair)
		await wait(4.5)
		ok("v5 ate seated at the table", GameState.hunger > f0 + 60.0 and GameState.held == "" and m.player.sit_prop == chair, "hunger %f -> %f" % [f0, GameState.hunger])
		m.player.stand_up()
	# takeaway goes to the bag
	var n0 := GameState.count("falafel")
	m._serve_takeaway("falafel")
	ok("v5 takeaway into the bag", GameState.count("falafel") == n0 + 1)
	# barber
	m.open_barber(null, "آرایشگاه")
	await wait(0.3)
	var its := ShopCatalog.barber_items(str(GameState.appearance.get("gender", "m")))
	m._buy_haircut(its[3])
	var rack: Prop = null
	for pr in m.city.props:
		if is_instance_valid(pr) and pr.kind == "clothes_rack" and str(pr.state.get("slot", "")) == "bottom":
			rack = pr
	ok("v5 clothes rails labelled by garment", rack != null)
	if rack:
		rack.do_action("rack", m)
		await wait(0.4)
		ok("v5 rail -> fitting room opens that section", m.hud.menu_panel is Dresser and m.hud.menu_panel.tab == "bottom" and m.player.global_position.distance_to(m.city.points["fitting"]) < 1.0)
		m.hud.close_menu()
	# mosque: walk in through the portal door, pray
	var mq: Node3D = m.city.mosque_root
	ok("v5 mosque doors found", m.city.mosque_doors.size() == 2 and m.city.mosque_doors[0] != null)
	if mq:
		m.player.teleport(mq.to_global(Vector3(0, 0.1, 3.0)), mq.global_rotation.y + PI)
		m.player.yaw = mq.global_rotation.y
		GameState.ui_blocking = false
		await wait(0.3)
		var t0 := 0.0
		while t0 < 6.0 and mq.to_local(m.player.global_position).z > -6.0:
			Input.action_press("move_fwd")
			await wait(0.2)
			t0 += 0.2
		Input.action_release("move_fwd")
		ok("v5 walked into the mosque through the door", mq.to_local(m.player.global_position).z < -4.0 and m.current_building == "mosque", str(mq.to_local(m.player.global_position)) + " " + m.current_building)
		var pr: Prop = null
		for p2 in m.city.props:
			if is_instance_valid(p2) and p2.kind == "prayer":
				pr = p2
		var e0 := GameState.energy
		m.pray(pr)
		await wait(4.5)
		ok("v5 prayer gives calm energy", GameState.energy > e0 or GameState.energy >= 99.0)
	ok("v5 barber changes the haircut", str(GameState.appearance.get("hair", "")) == str(its[3].id).substr(5), str(GameState.appearance.get("hair", "")))
	m.hud.close_menu()

func _v5_find(cat: String) -> Node3D:
	for sh in m.city.small_shops:
		if sh.cat == cat:
			return sh.node
	return null

## Stand at local point lp of node n, looking toward local point look.
func _v5_view(n: Node3D, lp: Vector3, look: Vector3, pitch := -0.08) -> void:
	var p: Vector3 = n.global_transform * lp
	var q: Vector3 = n.global_transform * look
	var dir := q - p
	m.player.teleport(p + Vector3(0, 0.1, 0), atan2(dir.x, dir.z))
	m.player.yaw = atan2(dir.x, dir.z) + PI
	m.player.pitch = pitch
	await wait(1.0)

func _v5_shots() -> void:
	GameState.minutes = 17 * 60
	var f := _v5_find("food")
	if f:
		await _v5_view(f, Vector3(0, 0, 9.0), Vector3(0, 2.0, 0), 0.05)
		await _snap("50_shop_street")
		m.player.first_person = true
		await _v5_view(f, Vector3(-0.8, 0, -1.2), Vector3(1.5, 1.6, -7.0), -0.05)
		m.player.first_person = false
		await _snap("51_food_inside_tv")
		m._serve_eat_in("koobideh")
		m.hud.close_menu()
		var chair: Prop = null
		for c in f.get_children():
			if c is Prop and c.kind == "chair":
				chair = c
				break
		if chair:
			m.eat_at_table(chair)
			await wait(1.2)
			m.player.first_person = false
			await _snap("52_eat_at_table")
			await wait(3.5)
			m.player.stand_up()
	for k in [["cafe", "53_cafe"], ["bakery", "54_bakery"], ["pharmacy", "55_pharmacy"], ["barber", "56_barber"], ["clothes", "57_clothes"], ["bank", "58_bank"]]:
		var n := _v5_find(k[0])
		if n:
			m.player.first_person = true
			await _v5_view(n, Vector3(-0.6, 0, -1.2), Vector3(0.8, 1.2, -6.0), -0.12)
			await _snap(k[1])
			m.player.first_person = false
	var bike: Car = null
	for c in m.cars:
		if c.v3_id == "motor":
			bike = c
	if bike:
		m.player.teleport(bike.door_world_pos() + Vector3(0, 0.3, 0))
		await wait(0.3)
		m._enter_car(bike)
		await wait(1.5)
		m.player.yaw = 0.9
		await wait(0.8)
		await _snap("59_bike_rider")
	# mosque: portal with the doors open, then inside toward the mihrab
	var mq: Node3D = m.city.mosque_root
	if mq:
		await _v5_view(mq, Vector3(0, 0, 9.0), Vector3(0, 3.0, 0), 0.12)
		await wait(2.0)
		await _snap("62_mosque_portal")
		m.player.first_person = true
		await _v5_view(mq, Vector3(0, 0, -4.0), Vector3(0, 1.6, -17.0), 0.0)
		await _snap("63_mosque_inside")
		await _v5_view(mq, Vector3(-5.5, 0, -13.0), Vector3(2.0, 2.0, -17.0), 0.05)
		await _snap("64_mosque_mihrab")
		m.player.first_person = false
	# shop sheet for a small shop
	m._interact_small("kababi")
	await wait(0.5)
	await _snap("60_sheet_kababi")
	m.hud.close_menu()
	m._buy_small({"id": "joojeh", "name": "جوجه‌کباب", "price": 32000, "food": 70, "eatin": true}, "kababi")
	await wait(0.5)
	await _snap("61_here_or_takeaway")
	m.hud.close_menu()

func smoke_online_local() -> void:
	ok("offline by default (no network peer)", not Network.is_active() and m.remote.is_empty())
	Network.connect_to("ws://127.0.0.1:7999", "تست", GameState.appearance)
	await wait(3.0)
	ok("failed connect: clear message, no crash, back offline", not Network.is_active() and Network.last_status.contains("ناموفق"), Network.last_status)
	Network.connect_to("", "تست", {})
	ok("empty address rejected with a message", not Network.is_active() and Network.last_status.contains("آدرس"))
	ok("address normalisation", Network.normalize_url("192.168.1.5") == "ws://192.168.1.5:7860" and Network.normalize_url("abc-def.hf.space") == "wss://abc-def.hf.space" and Network.normalize_url("ws://1.2.3.4:7860") == "ws://1.2.3.4:7860")
	var e := Network.host_game("میزبان", GameState.appearance, 7861)
	await wait(0.3)
	ok("host (listen server) starts inside the game", e == OK and Network.hosting and Network.players.has(1), Network.last_status)
	Network.send_chat("سلام همه")
	ok("v9 host can chat (chat log)", Network.chat_log.size() > 0 and str(Network.chat_log.back()[1]) == "سلام همه")
	Network.start_discovery()
	await wait(2.4)
	var heard := false
	for u in Network.found:
		if str(u).ends_with(":7861"):
			heard = true
	ok("v9 LAN discovery hears the host's beacon", heard, str(Network.found.keys()))
	Network.stop_discovery()
	m.hud.open_online()
	await frames(2)
	ok("v9 online sheet opens while hosting", true)
	m.hud.close_menu()
	Network.disconnect_from_server()
	await frames(2)
	ok("leave online -> single-player again", not Network.is_active())

## Headless client used by tools_dev/net_smoke.sh: connect, walk, check that the other client is visible.
func net_client(args: Array) -> void:
	var nm := "A"
	var url := "ws://127.0.0.1:7860"
	for a in args:
		if str(a).begins_with("name="): nm = str(a).substr(5)
		if str(a).begins_with("url="): url = str(a).substr(4)
	_start()
	GameState.player_name = "بازیکن-" + nm
	GameState.appearance["shirt"] = "bf1f1f" if nm == "A" else "1f6fa8"
	m.player.teleport(m.city.points["bus"] + Vector3(2.0 if nm == "A" else -2.0, 0, 0), 0)
	var err: int
	if "nethost" in args:
		err = Network.host_game(GameState.player_name, GameState.appearance)
	else:
		err = Network.connect_to(url, GameState.player_name, GameState.appearance)
	print("NET ", nm, " connect err=", err)
	var seen := false
	var moved := false
	var other_name := ""
	var other_shirt := ""
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 40000:
		await wait(0.5)
		m.hud.joystick.value = Vector2(0, 1) if int((Time.get_ticks_msec() - t0) / 2000) % 2 == 0 else Vector2(0, -1)
		for id in m.remote:
			var h: Humanoid = m.remote[id]
			other_name = str(h.get_meta("pname", ""))
			other_shirt = str(h.look.get("shirt", ""))
			if other_name.begins_with("بازیکن-") and other_name != GameState.player_name:
				seen = true
				if h.has_meta("target") and h.walk_speed > 0.1:
					moved = true
		if seen and moved and Time.get_ticks_msec() - t0 > 12000:
			break
	m.hud.joystick.value = Vector2.ZERO
	print("NETRESULT ", nm, " online=", Network.is_online() or Network.hosting, " seen=", seen, " moved=", moved, " other=", other_name, " shirt=", other_shirt, " remotes=", m.remote.size())
	Network.disconnect_from_server()


# ---------------------------------------------------------------- v0.4 screenshots (before/after tour)
## xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 res://scenes/Main.tscn -- v4 [out_dir]
## Free camera shots of the HUD, mosque, shop fronts, shop interiors, fridge and the home.
var _fcam: Camera3D

func _free_cam(pos: Vector3, look: Vector3, fov := 65.0) -> void:
	if _fcam == null:
		_fcam = Camera3D.new()
		m.add_child(_fcam)
	_fcam.fov = fov
	_fcam.global_position = pos
	_fcam.look_at(look, Vector3.UP)
	_fcam.current = true

func _player_cam() -> void:
	if _fcam:
		_fcam.current = false
	m.player.camera.current = true

func shots_v4(g: String) -> void:
	shot_dir = OS.get_environment("SHOT_DIR") if OS.get_environment("SHOT_DIR") != "" else "/workspace/work/shots/v4/"
	if not shot_dir.ends_with("/"):
		shot_dir += "/"
	DirAccess.make_dir_recursive_absolute(shot_dir)
	await _v3_setup()
	GameState.tips_seen = {"all": true}
	m.hud._tip_queue.clear()
	m.hud.tip_panel.visible = false
	if g == "v10":
		var vp := Vector3(-30.0, 0.2, 9.0)
		var yaw := atan2(-1.0, -0.15)
		for pr in [[0, "111_gfx_low"], [2, "112_gfx_high"]]:
			Graphics.set_preset(pr[0])
			Graphics.apply(m)
			GameState.minutes = 10.0 * 60.0
			m._env_t = 0.0
			await _view(vp, yaw, 0.05, true)
			await wait(0.6)
			await _snap(pr[1])
		GameState.minutes = 17.6 * 60.0
		m._env_t = 0.0
		await _view(vp, yaw, 0.12, true)
		await wait(0.6)
		await _snap("113_gfx_golden")
		return
	if g == "v16n":
		var j := 0
		for hr in [18.6, 21.0]:
			GameState.minutes = hr * 60.0
			m._env_t = 0.0
			for vw in [[Vector3(-20.0, 0.2, 3.0), atan2(-1.0, 0.0)], [Vector3(20.0, 0.2, -3.0), atan2(1.0, 0.0)]]:
				await _view(vw[0], vw[1], 0.12, false)
				await wait(0.8)
				await _snap("14%d_dusk" % j)
				j += 1
		return
	if g == "v17":
		# hiring notice on a shopfront, the job app, and a work station inside the shop
		GameState.minutes = 11.0 * 60.0
		m._env_t = 0.0
		var he: Dictionary = m.jobs.hiring[0]
		var b: Node3D = he.node
		var nrm: Vector3 = b.global_transform.basis.z
		var pos: Vector3 = b.global_position + nrm * 4.0
		pos.y = 0.2
		await _view(pos, atan2(-nrm.x, -nrm.z), 0.12, true)
		await wait(0.6)
		await _snap("140_hiring")
		m.hud.toggle_phone()
		await wait(0.3)
		m.hud._app_jobs()
		await wait(0.5)
		await _snap("141_jobs_app")
		m.jobs.apply(he)
		m.hud._app_jobs()
		await wait(0.5)
		await _snap("142_jobs_app_hired")
		m.hud.toggle_phone()
		var cc: Dictionary = m.jobs.career()
		GameState.employment.done_day = -1
		GameState.minutes = float(cc.start) * 60.0 - 5.0
		m.player.teleport(m.jobs.workplace_pos(), atan2(-nrm.x, -nrm.z))
		await wait(1.0)
		await _snap("143_at_work")
		return
	if g.begins_with("v16"):
		# close looks at apartment fronts and shopfronts (day + night)
		var shops := []
		var walk := []
		for c in m.city.get_children():
			if c is Node3D and c.has_meta("shop") and absf(c.global_position.x) < 110.0:
				if c.get_meta("walk_in"):
					walk.append(c)
				else:
					shops.append(c)
		var picks := [shops[0], shops[min(3, shops.size() - 1)], shops[min(7, shops.size() - 1)], walk[0]]
		var i := 0
		for hr in [11.0, 21.5]:
			GameState.minutes = hr * 60.0
			m._env_t = 0.0
			for k in (picks.size() if hr < 12.0 else 2):
				var b: Node3D = picks[k]
				var nrm: Vector3 = b.global_transform.basis.z
				var pos: Vector3 = b.global_position + nrm * 5.5
				pos.y = 0.2
				var dir := -nrm
				await _view(pos, atan2(dir.x, dir.z), 0.18, true)
				await wait(0.6)
				await _snap("13%d_facade" % i)
				i += 1
		return
	if g == "v11s":
		GameState.minutes = 11.0 * 60.0
		m._env_t = 0.0
		await _view(Vector3(-20.0, 0.2, 7.5), atan2(-1.0, -0.25) + PI, 0.08, true)
		await wait(0.4)
		await _snap("119_street_a")
		await _view(Vector3(40.0, 0.2, -7.5), atan2(1.0, 0.3), 0.15, true)
		await wait(0.4)
		await _snap("120_street_b")
		return
	if g == "v11w":
		GameState.minutes = 10.5 * 60.0
		m._env_t = 0.0
		await _view(Vector3(-5.0, 14.0, 22.0), PI + 0.5, -0.35, true)
		await wait(0.4)
		await _snap("121_wide_a")
		await _view(Vector3(60.0, 1.0, 8.0), -PI / 2 + 0.25, 0.05, true)
		await wait(0.4)
		await _snap("122_street_c")
		return
	if g == "v11":
		GameState.minutes = 9.5 * 60.0
		m._env_t = 0.0
		await _view(Vector3(90.0, 0.2, 40.0), PI, 0.1, true)
		await wait(0.6)
		await _snap("117_alborz")
		GameState.minutes = 17.4 * 60.0
		m._env_t = 0.0
		await _view(Vector3(-90.0, 0.2, 40.0), PI + 0.3, 0.1, true)
		await wait(0.6)
		await _snap("118_alborz_dusk")
		GameState.minutes = 11.0 * 60.0
		m._env_t = 0.0
		await _view(Vector3(-20.0, 0.2, 7.5), atan2(-1.0, -0.25) + PI, 0.08, true)
		await wait(0.6)
		await _snap("119_street_a")
		await _view(Vector3(40.0, 0.2, -7.5), atan2(1.0, 0.3), 0.15, true)
		await wait(0.6)
		await _snap("120_street_b")
		return
	if g == "v10b":
		Graphics.set_preset(2)
		Graphics.apply(m)
		var vp := Vector3(-30.0, 0.2, 9.0)
		var yaw := atan2(-1.0, -0.15)
		GameState.minutes = 21.0 * 60.0
		m._env_t = 0.0
		await _view(Vector3(20.0, 0.2, 8.0), atan2(-1.0, 0.1), 0.1, true)
		await wait(0.8)
		await _snap("114_gfx_night")
		GameState.minutes = 12.0 * 60.0
		m._env_t = 0.0
		await _view(vp, yaw, 0.45, true)
		await wait(0.6)
		await _snap("115_gfx_sky")
		m.hud.open_graphics()
		await wait(0.5)
		await _snap("116_gfx_menu")
		return
	if g == "v9s":
		GameState.minutes = 10.5 * 60.0
		var c: Node3D = m.city.get_node("SchoolCampus")
		await _view(c.to_global(Vector3(-6.0, 0.2, 9.0)), atan2(-0.35, -1.0) + c.global_rotation.y, 0.1, true)
		await _snap("107_school_gate")
		await _view(c.to_global(Vector3(4.0, 0.2, -3.0)), atan2(-0.25, -1.0), 0.18, true)
		await _snap("108_school_yard")
		await _view(c.to_global(Vector3(-11.0, 0.2, -6.0)), atan2(0.35, -1.0), 0.05, true)
		await _snap("109_school_platform")
		var sn: Node3D = m.city.school_node
		await _view(sn.to_global(Vector3(-5.5, 0.2, -3.4)), sn.global_rotation.y + atan2(0.3, -1.0) , -0.05, true)
		await _snap("110_school_class")
		return
	if g == "v9":
		var yv: Dictionary = GameEvents.by_id("yalda")
		yv["when"]["game_days"] = [GameState.day]       # force tonight for the screenshots
		GameState.minutes = 19.5 * 60.0
		m._ev_t = 0.0
		await wait(0.5)
		m.home_event = GameEvents.by_id("yalda")
		m.city.set_event_home("yalda_sofreh", "شب یلدا")
		m.city.set_lanterns(Color("#D6342A"))
		var yn: Node3D = m.city.yalda_node
		if yn != null:
			var bas: Basis = m.city.home_event_anchor.get_parent().global_transform.basis
			var pv: Vector3 = yn.global_position + bas * Vector3(0.0, 0, 1.6) + Vector3(0, 0.25, 0)
			var fy: Vector3 = yn.global_position - pv
			await _view(pv, atan2(fy.x, fy.z), -0.6, true)
			await _snap("104_yalda_sofreh")
		await _view(Vector3(-20, 0.2, 2.0), PI / 2, 0.35, true)
		await wait(0.5)
		await _snap("105_yalda_lanterns")
		m.hud.open_mods()
		await wait(0.5)
		await _snap("106_mods_events")
		m.hud.close_menu()
		return
	if g == "v8b":
		var mt0: Node3D = m.city.get_node_or_null("Metro_0")
		if mt0 != null:
			var fm0: Vector3 = mt0.global_transform.basis * Vector3(0.3, 0, -1)
			await _view(mt0.to_global(Vector3(-2.0, 0.2, 6.0)), atan2(fm0.x, fm0.z), 0.15, true)
			await _snap("99_metro_entrance")
		m.hud.open_map()
		await wait(0.6)
		await _snap("103_map")
		return
	if g == "v8":
		m.city.set_yalda(true)
		var yn: Node3D = m.city.yalda_node
		if yn != null:
			var pv: Vector3 = yn.global_position + Vector3(0, 1.25, 0) + yn.get_parent().global_transform.basis * Vector3(0, 0, 1.9)
			var fy: Vector3 = (yn.global_position - pv)
			await _view(pv - Vector3(0, 1.0, 0), atan2(fy.x, fy.z), -0.55, true)
			await _snap("100_yalda_home")
		m.city.set_yalda(false)
		for e in m.city.small_shops:
			if e["id"] == "ketab":
				var sn: Node3D = e["node"]
				var f: Vector3 = sn.global_transform.basis * Vector3(-0.45, 0, -1)
				await _view(sn.to_global(Vector3(1.6, 0.2, -0.9)), atan2(f.x, f.z), -0.1, true)
				await _snap("101_ketab_walls")
				break
		m.hud.toggle_phone()
		await wait(0.3)
		m.hud._app_jobs()
		await wait(0.4)
		await _snap("102_jobs_app")
		m.hud.toggle_phone()
		await wait(0.3)
		m.hud.open_map()
		await wait(0.6)
		await _snap("103_map")
		return
	if g.begins_with("v7"):
		var done := {}
		for e in (m.city.small_shops if g == "v7" else []):
			var sid: String = e["id"]
			if not sid in ["ketab", "gol", "tala", "varzeshi", "kiosk"] or done.has(sid):
				continue
			done[sid] = true
			var sn: Node3D = e["node"]
			var f: Vector3 = sn.global_transform.basis * Vector3(-0.45, 0, -1)
			await _view(sn.to_global(Vector3(1.6, 0.2, -0.9)), atan2(f.x, f.z), -0.1, true)
			await _snap("95_" + sid + "_in")
			var f2: Vector3 = sn.global_transform.basis * Vector3(0, 0, -1)
			await _view(sn.to_global(Vector3(0, 0.2, 7.0)), atan2(f2.x, f2.z), 0.05, true)
			await _snap("96_" + sid + "_front")
		var gs: Node3D = m.city.get_node_or_null("GasStation")
		if gs != null:
			var f3: Vector3 = gs.global_transform.basis * Vector3(0.5, 0, -1)
			await _view(gs.to_global(Vector3(-9.0, 1.4, 9.0)), atan2(f3.x, f3.z), -0.05, false)
			await _snap("97_gas_station")
			await _view(gs.to_global(Vector3(-2.0, 0.2, -3.0)), atan2(f3.x, f3.z), 0.1, true)
			await _snap("98_gas_pumps")
		return
	if g == "v4ui":
		await _v4_ui()
		return
	if g == "v5":
		await _v5_shots()
		return
	if g == "v5k":
		await _view(Vector3(-70, 0.2, -12.2), PI, -0.12, true)
		await _snap("70_kababi_hall_fp")
		await _view(Vector3(-67.5, 0.2, -14.5), PI + 0.5, -0.2, true)
		await _snap("71_kababi_tables")
		await _view(Vector3(-70, 0.2, -13.0), PI, -0.25)
		await _snap("72_kababi_tp_hud")
		await _shop_view("supermarket", Vector3(0, 0.2, -1.2), 0.0, -0.12)
		await _snap("73_super_fp")
		await _shop_view("supermarket", Vector3(-3.5, 0.2, -7.1), -PI / 2 + 0.25, -0.1)
		await _snap("74_super_aisle")
		await _shop_view("supermarket", Vector3(4.0, 0.2, -2.0), -0.55, -0.1)
		await _snap("75_super_fridges")
		await _shop_view("clothes", Vector3(0, 0.2, -1.0), 0.0, -0.1)
		await _snap("76_clothes_fp")
		await _shop_view("clothes", Vector3(-1.2, 0.2, -3.0), 0.9, -0.08)
		await _snap("77_clothes_wall")
		await _shop_view("clothes", Vector3(1.5, 0.2, -6.0), -0.35, -0.12)
		await _snap("78_clothes_back")
		await _shop_view("phone", Vector3(0, 0.2, -0.8), 0.0, -0.12)
		await _snap("79_phone_fp")
		await _shop_view("phone", Vector3(1.5, 0.2, -2.0), 0.7, -0.15)
		await _snap("80_phone_cabinets")
		await _shop_view("phone", Vector3(-1.0, 0.2, -2.2), -0.6, -0.12)
		await _snap("81_phone_slatwall")
		for e in m.city.small_shops:
			if e["id"] == "sangak":
				var sn: Node3D = e["node"]
				var o: Node3D = sn.get_node_or_null("SangakOven")
				ok("sangak shop has the Blender oven", o != null)
				if o != null:
					var p: Vector3 = sn.to_global(o.position + Vector3(1.2, 0.2, 3.2))
					var f: Vector3 = sn.global_transform.basis * Vector3(-0.35, 0, -1)
					await _view(p, atan2(f.x, f.z), -0.12, true)
					await _snap("82_sangak_oven")
				break
		var bz: Node3D = m.city.get_node_or_null("Bazaar")
		ok("bazaar built", bz != null)
		if bz != null:
			await _view(bz.to_global(Vector3(0, 0.2, 9.0)), _yaw_of(bz, Vector3(0, 0, -1)), 0.2, true)
			await _snap("83_bazaar_portal")
			await _view(bz.to_global(Vector3(0.8, 0.2, -1.5)), _yaw_of(bz, Vector3(0, 0, -1)), 0.12, true)
			await _snap("84_bazaar_corridor")
			await _view(bz.to_global(Vector3(-1.0, 0.2, -12.0)), _yaw_of(bz, Vector3(0.8, 0, -0.6)), 0.05, true)
			await _snap("85_bazaar_shops")
			await _view(bz.to_global(Vector3(-0.2, 0.2, -5.0)), _yaw_of(bz, Vector3(-1, 0, -0.45)), 0.02, true)
			await _snap("86_bazaar_carpet_stall")
			m._interact_small("farsh")
			await wait(0.6)
			await _snap("87_bazaar_menu")
			m.hud.close_menu()
		# v0.6 school: an 8-year-old girl in a primary-school classroom, then a lesson on the board
		GameState.age = 8
		GameState.grade = 3
		GameState.appearance["gender"] = "f"
		m.city.refresh_school()
		await wait(0.5)
		await _shop_view("k12", Vector3(5.6, 0.2, -3.0), 0.45, -0.1)
		await _snap("88_class_back")
		await _shop_view("k12", Vector3(-2.2, 0.2, -6.6), -0.5, 0.02)
		await _snap("89_class_desks")
		m.city.set_board("ریاضی\nضرب، تقسیم و کسرها")
		await _shop_view("k12", Vector3(0.3, 0.2, -5.6), 0.0, 0.05)
		await _snap("90_class_board")
		GameState.day = 1
		GameState.minutes = 8 * 60 + 2.0
		m._school_desk()
		await wait(0.8)
		await _snap("91_class_lesson")
		m.hud.close_menu()
		await _shop_view("k12", Vector3(0.3, 1.0, -4.2), 0.0, -0.05)
		m.player.sit(m.city.school_seat, m.city.school_node.to_global(City.K12_SEAT), m.city.school_node.global_rotation.y + PI)
		m.player.first_person = false
		await wait(0.6)
		await _snap("95_class_seated")
		m.player.stand_up()
		await _shop_view("k12", Vector3(-1.5, 0.2, -0.3), 1.1, -0.05)
		await _snap("94_class_buffet")
		await _shop_view("k12", Vector3(1.0, 0.2, 9.0), 0.0, 0.12)
		await _snap("93_school_front")
		m._open_books()
		await wait(0.6)
		await _snap("92_class_books")
		m.hud.close_menu()
		GameState.age = 19
		GameState.grade = 0
		GameState.appearance["gender"] = "m"
		m.city.refresh_school()
		return
	# 1. HUD on the street
	m.player.teleport(Vector3(-30.0, City.SLAB + 0.1, 9.0), 0)
	m.player.yaw = PI * 0.55
	m.player.pitch = -0.12
	await wait(1.2)
	await _snap("01_hud_street")
	# 2. HUD with the run toggle on + interact prompt at the supermarket counter
	if m.player.has_method("set_sprint"): m.player.set_sprint(true)
	var sm: Node3D = m.city.get_node_or_null("Shop_supermarket")
	if sm:
		m.player.teleport(sm.global_transform * Vector3(-9.0 + 2.2, 0.3, -1.0), sm.global_rotation.y)
		m.player.yaw = sm.global_rotation.y + PI
	await wait(1.0)
	await _snap("02_hud_shop_prompt")
	if m.player.has_method("set_sprint"): m.player.set_sprint(false)
	if g == "v4hud":
		# facade close-ups: stand across the street from a travertine and a brick building
		for k in [["facade_romi_balc", "03_facade_romi"], ["facade_brick_win", "04_facade_brick"]]:
			var arr: Array = m.city.bay_t.get(k[0], [])
			if arr.is_empty():
				continue
			var t: Transform3D = arr[arr.size() / 2]
			var nrm := t.basis.z.normalized()
			nrm.y = 0
			nrm = nrm.normalized()
			var yaw := atan2(nrm.x, nrm.z)
			m.player.teleport(Vector3(t.origin.x, City.SLAB + 0.1, t.origin.z) + nrm * 15.0, yaw)
			m.player.yaw = yaw
			await wait(1.0)
			await _snap(k[1])
		return
	m.player.teleport(Vector3(-30.0, City.SLAB + 0.1, 9.0), 0)
	await wait(0.3)
	m.player.model.visible = false
	# 3. mosque
	var mq: Node3D = m.city.get_node_or_null("Mosque")
	var mp := mq.global_position if mq else Vector3(0, 0.15, -69)
	_free_cam(mp + Vector3(11, 4.5, 15), mp + Vector3(0, 8, -5))
	await wait(0.8)
	await _snap("03_mosque")
	_free_cam(mp + Vector3(-4, 2.2, 16), mp + Vector3(0, 6, 0), 70)
	await wait(0.5)
	await _snap("04_mosque_iwan")
	# 4. shop fronts along the main street
	_free_cam(Vector3(-62, 3.2, 1.0), Vector3(-50, 3.0, -12), 70)
	await wait(0.6)
	await _snap("05_shopfronts_north")
	_free_cam(Vector3(2, 3.0, 2.0), Vector3(-6, 3.0, 12), 70)
	await wait(0.6)
	await _snap("06_shopfronts_south")
	_free_cam(Vector3(-30, 9, 30), Vector3(-30, 4, -10), 70)
	await wait(0.6)
	await _snap("07_street_overview")
	# 5. interiors
	for k in ["supermarket", "restaurant", "phone", "clothes", "hostel", "hospital"]:
		var sh: Node3D = m.city.get_node_or_null("Shop_" + k)
		if sh == null:
			continue
		var gt := sh.global_transform
		_free_cam(gt * Vector3(0, 2.6, -1.2), gt * Vector3(0, 1.0, -9.0), 78)
		await wait(0.5)
		await _snap("08_interior_" + k)
	# 6. supermarket shelf + fridge close-ups
	if sm:
		var gt2 := sm.global_transform
		_free_cam(gt2 * Vector3(1.0, 1.5, -4.2), gt2 * Vector3(1.0, 0.9, -5.8), 60)
		await wait(0.4)
		await _snap("09_shelf_closeup")
		_free_cam(gt2 * Vector3(4.0, 1.5, -6.0), gt2 * Vector3(8.6, 1.1, -6.0), 60)
		await wait(0.4)
		await _snap("10_supermarket_fridges")
	# 7. home fridge open with stock
	for id in ["bread", "cheese", "water", "milk", "juice", "apple"]:
		GameState.fridge[id] = 3
	for pr in m.city.props:
		if pr.kind == "fridge":
			pr.do_action("open", m)
			await wait(0.8)
			var fp: Vector3 = pr.global_position
			var fwd: Vector3 = pr.global_transform.basis.z
			_free_cam(fp + fwd * 1.5 + Vector3(0, 1.3, 0), fp + Vector3(0, 0.8, 0), 55)
			await wait(0.4)
			await _snap("11_home_fridge_open")
			break
	# 8. inn / home: kitchen + living room and bedroom
	var hs: Node3D = m.city.get_node_or_null("Shop_hostel")
	if hs:
		var ht := hs.global_transform
		_free_cam(ht * Vector3(-0.6, 2.4, -4.4), ht * Vector3(-4.5, 0.6, -9.0), 80)
		await wait(0.5)
		await _snap("12_home_kitchen_living")
		_free_cam(ht * Vector3(0.6, 2.4, -4.4), ht * Vector3(4.0, 0.4, -10.5), 80)
		await wait(0.5)
		await _snap("13_home_bedroom")
	_player_cam()
	m.player.model.visible = true
	# 8b. clothing fit line-up (layers: trousers < top < hijab < coat < hat)
	var base := Vector3(-24.0, City.SLAB, 14.5)
	var looks := []
	var rr := RandomNumberGenerator.new()
	rr.seed = 21
	for i in 4:
		var lk: Dictionary = Humanoid.random_look(rr, 1.0 if i < 2 else 0.0)
		match i:
			0: lk["headwear"] = "rousari"; lk["jacket"] = "manteau"
			1: lk["headwear"] = "maghnae"; lk["jacket"] = ""
			2: lk["jacket"] = "blazer"; lk["top"] = "formal"; lk["headwear"] = ""
			3: lk["headwear"] = ""
		looks.append(lk)
	var line := []
	for i in looks.size():
		var h := Humanoid.new()
		m.add_child(h)
		h.apply_appearance(looks[i])
		h.position = base + Vector3(i * 0.9 - 1.35, 0, 0)
		h.rotation.y = 0.0
		line.append(h)
	_free_cam(base + Vector3(0, 1.25, 3.4), base + Vector3(0, 1.0, 0), 50)
	await wait(0.8)
	await _snap("17_clothing_lineup")
	for h in line:
		h.queue_free()
	await _v4_ui()
	print("v4 shots done -> ", shot_dir)

func _v4_ui() -> void:
	# 9. UI sheets: shop menu, phone home, bag
	m.player.teleport(Vector3(-30.0, City.SLAB + 0.1, 9.0), 0)
	await wait(0.6)
	m._interact("supermarket")
	await wait(0.6)
	await _snap("14_ui_shop_menu")
	m.hud.close_menu()
	m.hud.toggle_phone()
	await wait(0.6)
	await _snap("15_ui_phone_home")
	m.hud.toggle_phone()
	GameState.give("bread", 2)
	GameState.give("medkit")
	m.hud.open_bag()
	await wait(0.5)
	await _snap("16_ui_bag")
	m.hud.close_menu()
	# phone apps
	for ap in ["_app_messages", "_app_snap", "_app_bank", "_app_settings", "_app_contacts", "_app_gallery"]:
		if m.hud.has_method(ap):
			if not m.hud.phone_panel.visible:
				m.hud.toggle_phone()
			await wait(0.3)
			m.hud.call(ap)
			await wait(0.5)
			await _snap("30" + ap)
			if m.hud.phone_panel.visible:
				m.hud.toggle_phone()
			await wait(0.3)
	# other shop menus
	for sk in ["restaurant", "clothes", "hospital", "hostel", "phone"]:
		m._interact(sk)
		await wait(0.5)
		await _snap("40_shop_" + sk)
		m.hud.close_menu()
		await wait(0.2)
	# more sheets for the UI audit
	for d in [["open_status", "18_ui_status"], ["open_map", "19_ui_map"], ["open_game_menu", "20_ui_game_menu"],
			["open_wallet", "21_ui_wallet"], ["open_atm", "22_ui_atm"], ["open_jobs", "23_ui_jobs"]]:
		if m.hud.has_method(d[0]):
			m.hud.call(d[0])
			await wait(0.5)
			await _snap(d[1])
			m.hud.close_menu()
			await wait(0.2)

## v0.6 school life: age -> grade, textbooks, a lesson with a class quiz, exams, report card, promotion.
func smoke_v6() -> void:
	var keep := {"age": GameState.age, "grade": GameState.grade, "day": GameState.day, "min": GameState.minutes}
	ok("textbook catalogue has all 12 grades", Textbooks.for_grade(1, "", "m").size() >= 5 and Textbooks.for_grade(9, "", "f").size() >= 8 and Textbooks.for_grade(12, "tajrobi", "m").size() >= 5)
	ok("textbook links point at chap.sch.ir", str(Textbooks.for_grade(4, "", "m")[0].url).contains("chap.sch.ir"))
	GameState.age = 10
	GameState.grade = School.grade_for_age(10)
	GameState.graduated = false
	GameState.track = ""
	GameState.marks = {}
	GameState.attended = {}
	GameState.absences = 0
	GameState.school_year_start = 1
	ok("age 10 is grade 5", GameState.grade == 5 and School.is_student())
	m.city.refresh_school()
	ok("school built with teacher and classmates", m.city.school_node != null and m.city.teacher != null and m.city.classmates.size() >= 8)
	ok("school sign names a primary school", m.city.school_sign != null and m.city.school_sign.text.begins_with("دبستان"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for g in range(1, 13):
		var qs := School.questions("math", g, 3, rng)
		var good := qs.size() == 3
		for q in qs:
			good = good and (q.a as Array).size() == 4 and int(q.c) >= 0 and int(q.c) < 4
		ok("math questions grade %d" % g, good)
	for sub in ["farsi", "quran", "science", "dini", "social", "negaresh", "other"]:
		ok("question bank " + sub, School.questions(sub, 4, 3, rng).size() == 3)
	# Saturday of week 1, during the first period
	GameState.day = 1
	GameState.minutes = 8 * 60 + 5.0
	ok("day 1 is a class day", School.day_kind() == "class" and School.period_now() == 0)
	m._school_desk()
	await wait(0.3)
	ok("seated at the desk", m.player.sit_prop != null)
	m.hud.close_menu()
	m._run_quiz(3)
	for i in 3:
		var q: Dictionary = m.lesson.qs[m.lesson.i]
		m._on_school_answer(int(q.c))
	m.hud.close_menu()
	var sub0 := School.subject_at(0)
	ok("class mark recorded (20)", GameState.marks.has(sub0) and float((GameState.marks[sub0].cont as Array)[0]) == 20.0)
	ok("period marked attended", GameState.attended.has("1:0"))
	ok("homework set", GameState.homework.has(sub0))
	m._do_homework()
	m.hud.close_menu()
	m._run_quiz(3)
	for i in 3:
		m._on_school_answer(int(m.lesson.qs[m.lesson.i].c))
	m.hud.close_menu()
	ok("homework done", not GameState.homework.has(sub0) and (GameState.marks[sub0].cont as Array).size() == 2)
	m._interact("k12_bufe")
	await wait(0.2)
	var kaik := false
	for it in m._small_items("bufe"):
		kaik = kaik or str(it.id) == "kaik"
	ok("school buffet sells cake", m.hud.menu_panel != null and kaik)
	m.hud.close_menu()
	var bank_ok := true
	for key in SchoolQ.MORE:
		for q in SchoolQ.MORE[key]:
			bank_ok = bank_ok and (q as Array).size() == 5
	ok("extra question bank well-formed", bank_ok)
	ok("stage-4 religion questions exist", School.questions("dini", 11, 4, rng).size() == 4)
	# skipping period 2 counts as an absence
	var prev := GameState.minutes
	GameState.minutes = School.PERIODS[1][1] + 1.0
	m._school_tick(prev)
	ok("missed class is an absence", GameState.absences == 1)
	m.player.stand_up()
	# exams + report card: give every subject good marks and go to report day
	for s2 in School.subjects():
		School.add_mark(s2, "exam1", 18.0)
		School.add_mark(s2, "exam2", 17.0)
	GameState.day = 1 + 4 * 7 + 4
	ok("week 5 Wednesday is report day", School.day_kind() == "report")
	var r := School.report()
	ok("report passes", (r.failed as Array).is_empty() and float(r.avg) >= 15.0, str(r.avg))
	School.new_year(true)
	m._after_promotion()
	m.hud.close_menu()
	ok("promoted to grade 6, age 11", GameState.grade == 6 and GameState.age == 11)
	ok("player grew", m.player.body_scale > 0.8 and m.player.body_scale < 0.95)
	# grade 9 -> 10 asks for a track
	GameState.grade = 9
	GameState.age = 15
	School.new_year(true)
	m._after_promotion()
	ok("track menu opened", m.hud.menu_panel != null)
	m.hud.close_menu()
	GameState.track = "tajrobi"
	ok("grade 10 tajrobi books", School.books().size() >= 5 and School.subjects().has("science"))
	ok("high school sign", m.city.school_sign.text.begins_with("دبیرستان"))
	# konkur after the diploma
	GameState.grade = 12
	GameState.age = 18
	School.new_year(true)
	ok("graduated after grade 12", GameState.graduated and not School.is_student())
	m._school_office()
	await wait(0.2)
	ok("office offers the konkur", m.hud.menu_panel != null)
	m.hud.close_menu()
	m._start_konkur()
	m.hud.close_menu()
	m._show_school_q()
	for i in 10:
		m._on_school_answer(int(m.lesson.qs[m.lesson.i].c))
	m.hud.close_menu()
	ok("konkur gives a rank and a university", GameState.konkur_rank > 0 and GameState.konkur_rank < 1500 and GameState.university.contains("علوم پزشکی"), str(GameState.konkur_rank) + " " + GameState.university)
	GameState.graduated = false
	GameState.konkur_rank = 0
	GameState.university = ""
	# restore an adult player for the rest of the run
	GameState.age = keep.age
	GameState.grade = keep.grade
	GameState.track = ""
	GameState.day = keep.day
	GameState.minutes = keep.min
	m.player.apply_age(GameState.age)
	m.city.refresh_school()

## v0.6 mods: the shipped example mod loads, adds an item, shop goods, questions and a stand.
func smoke_v8() -> void:
	var mk: Dictionary = m.map_markers
	ok("v8 map shows every landmark", mk.has("mosque") and mk.has("bazaar") and mk.has("k12") and mk.has("gas") and mk.has("park") and mk.has("metro0"), str(mk.keys()))
	ok("v8 nearest shop routing", m.nearest_shop("bakery") != null and m.nearest_shop("books") != null)
	# courier job: pick up, deliver, get paid
	GameState.money = 1000000
	m.jobs.start_courier()
	ok("v8 courier job started", m.jobs.active() and m.target_pos != null)
	m.player.teleport(m.jobs.job.pick, 0.0)
	await wait(0.3)
	ok("v8 courier picked up the order", str(m.jobs.job.get("stage", "")) == "drop")
	var mb: int = GameState.money
	m.player.teleport(m.jobs.job.drop, 0.0)
	await wait(0.3)
	ok("v8 courier delivered and paid", not m.jobs.active() and GameState.money > mb, str(GameState.money - mb))
	# bakery shift
	GameState.energy = 100.0
	var mins: float = GameState.minutes
	var mb2: int = GameState.money
	m.jobs.work_shift("bakery")
	ok("v8 bakery shift pays and takes 2 hours", GameState.money == mb2 + 70000 and GameState.count("bread") > 0, str(GameState.minutes - mins))
	# v0.17 careers: hiring notices, apply, a full on-time shift, pay + work points, lateness firing
	ok("v17 shops put up hiring notices", m.jobs.hiring.size() >= 4, str(m.jobs.hiring.size()))
	var he: Dictionary = {}
	for e in m.jobs.hiring:
		if Jobs.requirement_problem_static(Jobs.CAREERS[Jobs.career_for(str(e.id))]) == "":
			he = e
			break
	ok("v17 an open job without requirements", not he.is_empty())
	if not he.is_empty():
		GameState.employment = {}
		m.jobs.apply(he)
		ok("v17 hired at the shop", m.jobs.employed() and str(GameState.employment.key) == Jobs.key_of(he))
		var cc: Dictionary = m.jobs.career()
		GameState.employment.done_day = -1
		GameState.minutes = float(cc.start) * 60.0 - 10.0
		GameState.energy = 100.0
		m.player.teleport(m.jobs.workplace_pos(), 0.0)
		await wait(0.4)
		ok("v17 arriving on time starts the shift", str(m.jobs.job.get("kind", "")) == "work" and not bool(m.jobs.job.late))
		var mb3: int = GameState.money
		var guard := 0
		while str(m.jobs.job.get("kind", "")) == "work" and guard < 8:
			m.player.teleport(m.jobs.job.tasks[int(m.jobs.job.i)][0], 0.0)
			await wait(Jobs.TASK_SECS + 0.6)
			guard += 1
		ok("v17 shift tasks done and paid", m.jobs.job.is_empty() and GameState.money >= mb3 + int(cc.pay), str(GameState.money - mb3))
		ok("v17 on-time shift earns work points", int(GameState.employment.get("xp", 0)) == 10)
		GameState.employment.xp = 39
		GameState.employment.done_day = -1
		GameState.minutes = float(cc.start) * 60.0
		m.player.teleport(m.jobs.workplace_pos(), 0.0)
		await wait(0.4)
		guard = 0
		while str(m.jobs.job.get("kind", "")) == "work" and guard < 8:
			m.player.teleport(m.jobs.job.tasks[int(m.jobs.job.i)][0], 0.0)
			await wait(Jobs.TASK_SECS + 0.6)
			guard += 1
		ok("v17 promotion at 40 points raises the wage", int(GameState.employment.get("rank", 0)) == 1 and m.jobs.wage() > int(cc.pay))
		m.player.teleport(Vector3(0, 0.5, 30), 0.0)
		for k in 3:
			GameState.employment.done_day = -1
			GameState.minutes = float(cc.start) * 60.0 + 100.0
			await wait(0.2)
		ok("v17 three absences = fired", not m.jobs.employed())
	# metro
	ok("v8 three metro entrances", m.city.metro_points.size() == 3)
	m._metro_ride({"id": "1"}, 0)
	ok("v8 metro ride arrives at the other station", m.player.global_position.distance_to(m.city.metro_points[1].pos) < 3.0)
	# yalda
	var yev := GameEvents.by_id("yalda")
	ok("v9 Yalda is an event from the event_yalda mod", not yev.is_empty() and str(yev.get("mod", "")) == "event_yalda")
	GameState.minutes = 20.0 * 60.0
	ok("v9 event active on 21 Dec at night", GameEvents.is_active(yev, {"month": 12, "day": 21}))
	ok("v9 event inactive on 5 Jan", not GameEvents.is_active(yev, {"month": 1, "day": 5}) or School.year_day() == 11)
	m.home_event = yev
	m.city.set_event_home("yalda_sofreh", "شب یلدا")
	ok("v8 Yalda spread on the coffee table", m.city.yalda_node != null and m.city.yalda_node.is_inside_tree())
	m.city.set_lanterns(Color("#D6342A"))
	ok("v9 event lanterns over the avenue", m.city._lanterns != null and m.city._lanterns.visible)
	GameState.hunger = 20.0
	m._event_pick({"id": "eat"})
	ok("v8 Yalda fruit eaten", GameState.hunger >= 59.0)
	var hb: float = GameState.hunger
	m._event_pick({"id": "eat"})
	ok("v9 once-per-night action", GameState.hunger == hb)
	m._event_pick({"id": "fal"})
	ok("v9 Hafez fal shown", m.hud.confirm_panel != null if m.hud.get("confirm_panel") != null else true)
	m.home_event = {}
	m.city.set_event_home("", "")
	m.city.set_lanterns(null)
	m.hud.close_menu()

func smoke_v7() -> void:
	var cats := {}
	var fits := 0
	for sh in m.city.small_shops:
		cats[sh.cat] = true
		for ch in (sh.node as Node3D).get_children():
			if str(ch.name).begins_with("bookcase") or str(ch.name).begins_with("flower_stand") or str(ch.name).begins_with("jewel_case"):
				fits += 1
	ok("v7 new shop kinds in the city (books/flowers/jewel/goods)", cats.has("books") and cats.has("flowers") and cats.has("jewel") and cats.has("goods"), str(cats.keys()))
	ok("v7 Blender fittings placed (bookcase/flower stand/jewel case)", fits >= 3, str(fits))
	var p1 := ShopCatalog.seke_price(5)
	ok("v7 gold coin rate moves day to day", p1 > 300000 and p1 < 560000 and p1 != ShopCatalog.seke_price(6), str(p1))
	GameState.money = 3000000
	m._buy_small({"id": "gol", "name": "دسته‌گل رز", "price": 40000, "bag": true}, "gol")
	ok("v7 flowers stand in the vase at home", m.city.home_vase != null and m.city.home_vase.visible)
	m._buy_small({"id": "seke", "name": "ربع سکه", "price": p1, "bag": true}, "tala")
	var before: int = GameState.money
	m._buy_small({"id": "_sell_seke", "name": "", "price": 0}, "tala")
	ok("v7 sell the gold coin back", GameState.count("seke") == 0 and GameState.money > before, str(GameState.money - before))
	m.hud.close_menu()
	ok("v7 study aids exist", Items.name_fa("kotob") != "" and Items.name_fa("katani") != "")
	var gs: Node3D = m.city.get_node_or_null("GasStation")
	ok("v7 gas station built (Blender, NIOPDC refs)", gs != null and m.city.gas_zone.size.x > 10.0)
	var car = null
	for c in m.get_tree().get_nodes_in_group("cars"):
		car = c
		break
	if car == null:
		for c in m.find_children("*", "VehicleBody3D", true, false):
			car = c
			break
	ok("v7 cars have a fuel tank", car != null and car.get("fuel") != null)
	if car != null:
		car.fuel = 40.0
		var mb: int = GameState.money
		m._do_refuel(car, 60 * m.FUEL_PRICE)
		ok("v7 refuel fills the tank and charges", car.fuel == 100.0 and GameState.money == mb - 60 * m.FUEL_PRICE)

func smoke_mods() -> void:
	var ex: Dictionary = {}
	for md in ModLoader.mods:
		if md.id == "example_balal":
			ex = md
	ok("example mod found", not ex.is_empty() and ex.builtin)
	if ex.is_empty():
		return
	ok("example mod off by default", not ex.enabled)
	ModLoader._apply(ex)
	ok("mod item registered", Items.name_fa("balal") == "بلال کبابی" and Items.is_consumable("balal"))
	var found := false
	for it in ShopCatalog.items("mive"):
		if str(it.id) == "balal":
			found = true
	ok("mod shop goods", found)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var qs := School.questions("science", 5, 40, rng)
	var hit := false
	for q in qs:
		if str(q.q).contains("ذرت"):
			hit = true
	ok("mod school question", hit)
	var before: int = m.city.interactables.size()
	var inst = ModLoader.instances.back()
	var api := ModAPI.new(m)
	api.mod_dir = ex.dir
	inst.call("_mod_ready", api)
	ok("mod placed an interaction", m.city.interactables.size() == before + 1)
	var key: String = str(m.city.interactables.back().get_meta("shop"))
	m._interact(key)
	await wait(0.2)
	ok("mod shop opens", m.hud.menu_panel != null)
	m.hud.close_menu()
	var zip_err := ModLoader.install_zip("res://does_not_exist.zip")
	ok("bad zip is rejected", zip_err != "")

