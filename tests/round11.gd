extends Node
## The round-11 changes: no grabbing moving cars, locked hideout doors, more
## parked cars, Rusty's Auto buying stolen cars, the police siren switch,
## "real player" radio calls, the item bar and the Esc game menu.
##   godot --path . res://tests/round11.tscn        (add  -- shots  for screenshots 70_ ...)

var main: Node
var shots := false


func _ready() -> void:
	shots = "shots" in OS.get_cmdline_user_args()
	Net.my_team = "robber"
	main = load("res://main.tscn").instantiate()
	add_child(main)
	await _wait(1.5)
	Game.hud.help_l.visible = false
	var p = Game.player
	_parked()
	await _hijack(p)
	await _doors(p)
	await _chop(p)
	await _siren(p)
	await _radio()
	await _items(p)
	await _menu()
	await _tank_lamps(p)
	print("[r11] DONE")
	# Last: back to the start menu (this test goes away with the game)
	var s := GDScript.new()
	s.source_code = "extends Node\nfunc _ready():\n\tawait get_tree().create_timer(1.5).timeout\n\tprint('[r11] after Main menu: scene=%s paused=%s net=%s' % [get_tree().current_scene.name, get_tree().paused, Net.active])\n\tget_tree().quit()\n"
	s.reload()
	var n := Node.new()
	n.set_script(s)
	get_tree().root.add_child(n)
	Game.hud.pause_menu.open()
	Game.hud.pause_menu._to_main_menu()


func _parked() -> void:
	var n := 0
	var everyday := 0
	for v in get_tree().get_nodes_in_group("vehicle"):
		if v.has_method("is_car") and v.driver == "none" and not v.police and not v.has_meta("price") and v.get_meta("keep", false):
			n += 1
			if not v.sports:
				everyday += 1
	print("[r11] parked cars around town: %d (everyday %d)" % [n, everyday])


func _hijack(p) -> void:
	var car = null
	for t in 40:
		for v in get_tree().get_nodes_in_group("vehicle"):
			if v.has_method("is_car") and v.driver == "ai" and absf(v.speed) > 6.0:
				car = v
				break
		if car:
			break
		await _wait(0.25)
	if car == null:
		print("[r11] no moving traffic found")
		return
	var wins := 0
	for k in 200:
		p._hijack_cd = 0.0
		if p._grab_moving(car):
			wins += 1
	print("[r11] grabbing a car doing %d km/h: %d of 200 tries worked, moving_driven=%s" % [int(car.speed * 3.6), wins, p._moving_driven(car)])
	var slow := 0
	car.speed = 1.2
	print("[r11] at 4 km/h: moving_driven=%s" % p._moving_driven(car))
	car.speed = 3.0
	for k in 1000:
		p._hijack_cd = 0.0
		if p._grab_moving(car):
			slow += 1
	print("[r11] crawling at 11 km/h: %d of 1000 tries worked" % slow)
	p._hijack_cd = 0.0
	# Next to it: no "F get in" while it moves
	p.global_position = car.global_position + car.global_transform.basis.x * -2.0 + Vector3.UP * 0.3
	car.speed = 8.0
	print("[r11] hint next to the moving car: '%s'" % p.hint())


func _doors(p) -> void:
	var es = Game.story.estate
	var pr: Dictionary = Game.city.properties[1]
	var d: Vector3 = pr.door
	p.global_position = d + Vector3(0, 0.1, -1.6)
	p.velocity = Vector3.ZERO
	Game.cam_rig.yaw = PI
	await _wait(0.5)
	var blocked: bool = p.test_move(p.global_transform, Vector3(0, 0, 3.0))
	print("[r11] unsold %s: door blocks=%s hint='%s'" % [pr.name, blocked, p.hint()])
	await _look("70_door_locked", d + Vector3(2.5, 2.2, -6.0), d + Vector3(0, 1.3, 0))
	# Somebody else's: still locked for me
	es.set_owner_of(1, 999, "Bob")
	await _wait(0.8)
	print("[r11] Bob's %s: door blocks=%s hint='%s'" % [pr.name, p.test_move(p.global_transform, Vector3(0, 0, 3.0)), p.hint()])
	es.owners.erase(1)
	# Mine: it swings open as I walk up
	es.set_owner_of(1, es.me(), "Me")
	await _wait(1.2)
	print("[r11] my %s: door angle %.2f, blocks=%s" % [pr.name, pr.gate.rotation.y, p.test_move(p.global_transform, Vector3(0, 0, 3.0))])
	await _look("71_door_open", d + Vector3(2.5, 2.2, -6.0), d + Vector3(0, 1.3, 0))
	p.global_position = d + Vector3(0, 0.1, -12.0)
	await _wait(1.2)
	print("[r11] walked away: door angle %.2f, shut=%s" % [pr.gate.rotation.y, not pr.gate.get_meta("shape").disabled])
	es.owners.erase(1)
	es.free_owner(es.me())


func _chop(p) -> void:
	var c: Rect2 = Game.city.CHOP
	var mid := Vector3(c.get_center().x, 0, c.end.y)
	await _look("72_rustys", mid + Vector3(-12, 5, 26), mid + Vector3(0, 2, 0), false)
	var car = null
	for v in get_tree().get_nodes_in_group("vehicle"):
		if v.has_method("is_car") and v.driver == "none" and not v.police and not v.has_meta("price") and not v.sports:
			car = v
			break
	car.global_position = mid + Vector3(0, 0.5, 6.0)
	car.rotation = Vector3(0, 0, 0)
	car.velocity = Vector3.ZERO
	car.speed = 0.0
	await _wait(0.4)
	car.set_meta("unlocked", true)
	p.global_position = car.global_position + Vector3(2.5, 0.3, 0)
	await _wait(0.2)
	car.set_meta("owner", Net.my_id())     # bought: not stolen
	p.enter_vehicle(car)
	await _wait(0.5)
	print("[r11] at Rusty's in my own car: in_chop=%s hint='%s'" % [Game.city.in_chop(car.global_position), p.hint()])
	car.set_meta("stolen", true)
	await _wait(0.2)
	print("[r11] in a stolen %s: hint='%s'" % [car.kind_name(), p.hint()])
	await _shot("73_rustys_sell")
	var before: int = Game.money
	var sold: bool = Game.story.vehicle_interact()
	await _wait(0.3)
	print("[r11] sold=%s money %d -> %d, car gone=%s, on foot=%s" % [sold, before, Game.money, not is_instance_valid(car), p.vehicle == null])
	print("[r11] prices: police %d, sports %d" % [_price_of(true, false), _price_of(false, true)])
	await _look("74_rustys_inside", mid + Vector3(0, 3.0, 4.0), mid + Vector3(-3, 1, -12), false)


func _price_of(police: bool, sports: bool) -> int:
	var v = CharacterBody3D.new()
	v.set_script(load("res://scripts/car.gd"))
	v.police = police
	v.sports = sports
	v.set_meta("stolen", true)
	var price: int = Game.story.chop_price(v)
	v.free()
	return price


func _siren(p) -> void:
	Net.my_team = "cop"
	var car = null
	for v in get_tree().get_nodes_in_group("vehicle"):
		if v.has_method("is_car") and v.police and v.driver == "none":
			car = v
	car.global_position = Game.city.intersection(Vector2i(6, 6)) + Vector3(0, 0.5, 0)
	car.rotation = Vector3.ZERO
	await _wait(0.3)
	p.global_position = car.global_position + Vector3(2.5, 0.3, 0)
	await _wait(0.2)
	p.enter_vehicle(car)
	await _wait(0.4)
	print("[r11] cop in a police car: hint='%s' siren=%s" % [p.hint(), car.siren_active()])
	await _tap("siren")
	await _wait(0.5)
	print("[r11] Q: siren_on=%s active=%s sound playing=%s beacon lit=%s aux=%s" % [car.siren_on, car.siren_active(),
		not car.siren.stream_paused, car.model.beacons[0].visible or car.model.beacons[1].visible, car.net_aux()])
	await _shot("75_siren")
	await _tap("siren")
	await _wait(0.3)
	print("[r11] Q again: siren_on=%s sound paused=%s" % [car.siren_on, car.siren.stream_paused])
	p.exit_vehicle()
	await _wait(0.3)


func _radio() -> void:
	var st = Game.story
	var pos: Vector3 = Game.player.global_position + Vector3(60, 0, 40)
	st.dispatch("Mugging", pos + Vector3(-80, 0, 0), "a masked man", 0)
	st.dispatch("Stolen supercar", pos, "Bob", 7)
	await _wait(0.4)
	var inc: Dictionary = st.incidents[st.incidents.size() - 1]
	print("[r11] radio line: '%s'" % st.dispatch_line())
	print("[r11] real=%s label='%s' banner='%s' (a=%.2f)" % [inc.real, inc.label.text.replace("\n", " | "), Game.hud.alert_l.text.replace("\n", " | "), Game.hud.alert_l.modulate.a])
	print("[r11] AI call real=%s" % st.incidents[0].real)
	await _shot("76_real_player_radio")
	Net.my_team = "robber"
	for i in st.incidents.duplicate():
		st._drop(i)


func _items(p) -> void:
	var bar = Game.hud.item_bar
	await _wait(0.2)
	print("[r11] item bar: %d slots, visible=%s" % [bar._slots.size(), bar.visible])
	p.add_weapon("glock", 40)
	p.add_weapon("rocket", 3)
	Game.armour = 60.0
	Game.lockpick = true
	await _wait(0.3)
	var ids: Array = []
	for s in bar._slots:
		ids.append(s.id)
	print("[r11] with a glock, a launcher, armour and a lock pick: %s, selected=%s" % [ids, p.weapon().id])
	print("[r11] counts: %s" % [bar._slots.map(func(s): return s.count.text)])
	Game.cam_rig.pitch = -0.15
	await _wait(0.6)
	await _shot("77_item_bar")


func _menu() -> void:
	var pm = Game.hud.pause_menu
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_ESCAPE
	ev.pressed = true
	Input.parse_input_event(ev)
	await _wait(0.3)
	print("[r11] Esc: menu open=%s paused=%s mouse=%d" % [pm.is_open(), get_tree().paused, Input.mouse_mode])
	await _shot("78_menu")
	pm._show_settings()
	await _wait(0.2)
	await _shot("79_settings")
	Game.set_option("fov", 90.0)
	print("[r11] fov option 90: camera fov %.0f" % Game.cam_rig.cam.fov)
	Game.set_option("fov", 70.0)
	Game.set_option("shadows", false)
	print("[r11] shadows off: sun shadows=%s" % Game.sun.shadow_enabled)
	Game.set_option("shadows", true)
	pm.close()
	await _wait(0.2)
	print("[r11] closed: open=%s paused=%s" % [pm.is_open(), get_tree().paused])


## A tank flattens a lamp post it drives into, and a blast knocks posts over.
func _tank_lamps(p) -> void:
	Net.my_team = "robber"
	var tank = null
	for v in get_tree().get_nodes_in_group("vehicle"):
		if v.has_method("is_tank"):
			tank = v
	var city = Game.city
	var li := -1
	for i in city.lamps.size():
		var lp: Vector3 = city.lamps[i].p
		if lp.x > 150.0 and lp.x < 330.0 and lp.z > 150.0 and lp.z < 330.0 and absf(fmod(lp.z, 40.0) - 33.4) < 0.3:
			li = i
			break
	if li < 0:
		li = 100
	var L: Dictionary = city.lamps[li]
	Game.clear_heat()
	for c in get_tree().get_nodes_in_group("cop"):
		c.queue_free()
	for v in get_tree().get_nodes_in_group("vehicle"):
		if v != tank and v.global_position.distance_to(L.p) < 30.0:
			v.queue_free()
	tank.global_position = L.p + Vector3(-9.0, 0.3, 0)
	tank.rotation = Vector3(0, -PI / 2, 0)
	tank.speed = 0.0
	await _wait(0.3)
	p.enter_vehicle(tank)
	await _wait(0.3)
	Input.action_press("forward")
	var t := 0.0
	while not L.down and t < 8.0:
		await _wait(0.1)
		t += 0.1
	await _wait(1.5)
	Input.action_release("forward")
	print("[r11] tank into lamp %d: down=%s after %.1f s, lean %.0f deg, tank %d km/h, front past the post=%s" % [li, L.down, t, rad_to_deg(L.lean), int(tank.speed * 3.6), tank.global_position.x > L.p.x - 1.0])
	await _look("80_tank_lamp", L.p + Vector3(-6, 5, -9), L.p)
	p.exit_vehicle()
	# A blast near two other posts
	var near: Array = []
	for i in city.lamps.size():
		if i != li and not city.lamps[i].down and city.lamps[i].p.distance_to(Vector3(L.p.x + 40.0, 0, L.p.z)) < 12.0:
			near.append(i)
	var at: Vector3 = city.lamps[near[0]].p + Vector3(1.5, 1.0, 0)
	Game.explode(at, 3.4, 0.0, null)
	await _wait(0.5)
	var downs: Array = near.map(func(i): return "%d m: %s" % [int(city.lamps[i].p.distance_to(at)), city.lamps[i].down])
	print("[r11] rocket blast: lamps nearby %s" % [downs])


func _tap(action: String) -> void:
	Input.action_press(action)
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release(action)
	await get_tree().physics_frame


func _look(name: String, from: Vector3, at: Vector3, hide := true) -> void:
	if not shots:
		return
	var c := Camera3D.new()
	c.fov = 75.0
	c.cull_mask &= ~(1 << 10)
	add_child(c)
	c.global_position = from
	c.look_at(at)
	c.current = true
	Game.player.visible = not hide
	await _wait(0.3)
	await _shot(name)
	Game.player.visible = true
	Game.cam_rig.cam.current = true
	c.queue_free()


func _shot(name: String) -> void:
	if not shots:
		return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("user://shots")
	get_viewport().get_texture().get_image().save_png("user://shots/%s.png" % name)


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
