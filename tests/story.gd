extends Node
## The story, played solo.
##   godot --path . res://tests/story.tscn                  a convict's day
##   godot --path . res://tests/story.tscn -- cop           a cop's shift
## Add  shots  after -- to save screenshots to user://shots/.

var main: Node
var shots := false


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	shots = "shots" in args
	Net.my_team = "cop" if "cop" in args else "robber"
	main = load("res://main.tscn").instantiate()
	add_child(main)
	await _wait(1.5)
	Game.hud.help_l.visible = false
	if Net.my_team == "cop":
		await _cop()
	else:
		await _convict()
	print("[story] DONE")
	get_tree().quit()


func _convict() -> void:
	var p = Game.player
	var st = Game.story
	print("[story] released at %s (gate %s) money=%d weapon=%s started=%s" % [p.global_position.snapped(Vector3.ONE * 0.1), Game.city.PRISON_GATE, Game.money, p.weapon().id, st.started])
	Game.cam_rig.yaw = PI / 2
	Game.cam_rig.pitch = -0.12
	p.global_position = Game.city.PRISON_GATE + Vector3(14, 0.2, 2)
	await _wait(1.0)
	await _shot("30_prison_gate")
	Game.cam_rig.yaw = -PI / 2

	# Punch someone
	var ped = _ped()
	p.global_position = ped.global_position + Vector3(0, 0.2, 1.2)
	Game.cam_rig.yaw = 0.0
	await _wait(0.1)
	var h0: float = ped.health
	p.global_position = ped.global_position + Vector3(0, 0.2, 1.2)
	p.cooldown = 0
	p._shoot(p.weapon())
	print("[story] punch: ped health %.0f -> %.0f, holding %s" % [h0, ped.health, p.model.gun_id])

	# Mug someone (fists are enough)
	ped = _ped()
	var m0: int = Game.money
	ped.rob(p)
	await _wait(2.5)
	print("[story] mugging: money %d -> %d" % [m0, Game.money])
	Game.clear_heat()

	# A shop hold-up needs a gun
	var store = null
	var arms = null
	for s in get_tree().get_nodes_in_group("store"):
		if s.guns and arms == null:
			arms = s
		elif not s.guns and store == null:
			store = s
	p.global_position = store.global_position + Vector3(0, 0.2, -store.d / 2 + 1.0)
	await _wait(0.5)
	print("[story] in %s with fists: '%s'" % [store.store_name, p.hint()])

	# Cubeburg Arms: buy a Glock, ammo, armour and a lock pick
	p.global_position = arms.global_position + Vector3(0, 0.2, -arms.d / 2 + 1.0)
	Game.cam_rig.yaw = PI
	await _wait(0.6)
	print("[story] in the gun shop: in=%s menu shown=%s" % [arms.player_in, Game.hud.shop_l.visible])
	Game.story.shop_key(0)
	print("[story] with $%d: weapons=%s" % [Game.money, _ids(p)])
	Game.money = 2000
	Game.story.shop_key(0)
	Game.story.shop_key(0)
	Game.story.shop_key(3)
	Game.story.shop_key(4)
	print("[story] bought: weapons=%s glock ammo=%d armour=%.0f lockpick=%s money=%d" % [_ids(p), p.weapons[1].ammo, Game.armour, Game.lockpick, Game.money])
	await _wait(0.3)
	await _shot("31_gun_shop")
	p.take_damage(20.0, null)
	print("[story] hit for 20 with armour: health=%.0f armour=%.0f" % [p.health, Game.armour])
	p.health = 100.0

	# Hold up the shop with the Glock
	p.global_position = store.global_position + Vector3(0, 0.2, -store.d / 2 + 1.0)
	Game.cam_rig.yaw = PI
	Game.cam_rig.pitch = -0.1
	await _wait(0.6)
	Input.action_press("aim")
	await _wait(1.6)
	print("[story] hold-up with the Glock: state=%s heat=%.1f" % [store.state, Game.heat])
	Input.action_release("aim")
	Game.clear_heat()
	await _wait(0.5)

	# Break into a house
	var hs: Array = Game.city.houses
	var hi := hs.size() / 2
	var house: Dictionary = hs[hi]
	p.global_position = house.door + house.out * 0.8 + Vector3.UP * 0.2
	Game.cam_rig.yaw = atan2(house.out.x, house.out.z)
	await _wait(0.4)
	print("[story] %d houses. At the door: '%s'" % [hs.size(), p.hint()])
	await _shot("32_house_door")
	m0 = Game.money
	Input.action_press("interact")
	Game.story.interact()
	await _wait(2.4)
	Input.action_release("interact")
	print("[story] burglary with lock pick: money %d -> %d, heat=%.1f, hint now '%s'" % [m0, Game.money, Game.heat, p.hint()])
	Game.clear_heat()

	# Cubeburg Motors: buy one car, steal another
	var deals: Array = []
	for v in get_tree().get_nodes_in_group("vehicle"):
		if v.has_meta("price") and v.has_method("is_car"):
			deals.append(v)
	print("[story] cars for sale: %d" % deals.size())
	var cheap = deals[0]
	for v in deals:
		if v.get_meta("price") < cheap.get_meta("price"):
			cheap = v
	p.global_position = cheap.global_position + cheap.global_transform.basis.x * 2.4 + Vector3.UP * 0.2
	Game.cam_rig.yaw = cheap.rotation.y + PI / 2
	await _wait(0.4)
	print("[story] at the dealer: '%s'" % p.hint())
	await _shot("33_dealer")
	Game.money = 5000
	m0 = Game.money
	Game.story.interact()
	print("[story] bought %s: money %d -> %d, owner=%s, still for sale=%s, heat=%.1f" % [cheap.kind_name(), m0, Game.money, cheap.get_meta("owner", -1), cheap.has_meta("price"), Game.heat])
	p._try_enter()
	print("[story] in my own car: %s heat=%.1f" % [p.vehicle == cheap, Game.heat])
	p.exit_vehicle()
	var pricey = null
	for v in deals:
		if v != cheap and (pricey == null or v.get_meta("price") > pricey.get_meta("price")):
			pricey = v
	p.global_position = pricey.global_position + pricey.global_transform.basis.x * 2.4 + Vector3.UP * 0.2
	await _wait(0.3)
	await _pick_open(p, pricey)
	print("[story] stole the %s: in=%s heat=%.1f stars=%d" % [pricey.kind_name(), p.vehicle == pricey, Game.heat, Game.stars()])
	p.exit_vehicle()
	Game.clear_heat()

	# Steal a parked car on the street
	var parked = Net.vehicles.get("park0")
	if parked == null:
		for v in get_tree().get_nodes_in_group("vehicle"):
			if v.has_method("is_car") and v.driver == "none" and not v.police and not v.has_meta("price") and not v.has_meta("taken"):
				parked = v
				break
	p.global_position = parked.global_position + parked.global_transform.basis.x * 2.4 + Vector3.UP * 0.2
	await _wait(0.3)
	await _pick_open(p, parked)
	print("[story] car theft: in=%s heat=%.1f" % [p.vehicle == parked, Game.heat])
	p.exit_vehicle()

	# Hands up in front of an AI officer: arrested, everything gone
	Game.heat = 3.2
	Game.last_crime = Game.now()
	var cop = _spawn_cop(p.global_position + Vector3(12, 0, 0))
	await _wait(0.5)
	p.hands_up = true
	var t := 0.0
	while p.global_position.distance_to(Game.city.PRISON_GATE) > 10.0 and t < 15.0:
		await _wait(0.25)
		t += 0.25
		if fmod(t, 2.0) < 0.01:
			print("[story]   cop state=%s d=%.1f stars=%d hands_up=%s" % [cop.state, cop.global_position.distance_to(p.global_position), Game.stars(), p.hands_up])
	print("[story] arrested by the AI police after %.1fs: at gate=%s money=%d weapons=%s armour=%.0f lockpick=%s bought car still mine=%s stars=%d" % [
		t, p.global_position.distance_to(Game.city.PRISON_GATE) < 10.0, Game.money, _ids(p), Game.armour, Game.lockpick, cheap.get_meta("owner", -1) == 1, Game.stars()])

	# Shot dead by the police: busted, same loss
	Game.money = 500
	p.add_weapon("glock", 30)
	p.global_position = Game.city.corner_pos(Vector2i(10, 10)) + Vector3.UP * 0.2
	p.take_damage(200.0, cop)
	await _wait(4.6)
	print("[story] killed by police: at gate=%s money=%d weapons=%s" % [p.global_position.distance_to(Game.city.PRISON_GATE) < 10.0, Game.money, _ids(p)])

	# An ordinary death costs 10% and you wake up at the clinic
	p._police_hit_t = -100.0
	Game.money = 500
	p.global_position = Game.city.corner_pos(Vector2i(10, 10)) + Vector3.UP * 0.2
	p.take_damage(200.0, null)
	await _wait(4.6)
	print("[story] flattened: near clinic=%s money=%d" % [p.global_position.distance_to(Game.city.corner_pos(Game.city.CLINIC)) < 6.0, Game.money])


func _cop() -> void:
	var p = Game.player
	var st = Game.story
	print("[story] on duty at %s money=%d weapons=%s, cruisers at station: %d" % [p.global_position.snapped(Vector3.ONE * 0.1), Game.money, _ids(p), _cruisers_near(p.global_position)])
	Game.cam_rig.pitch = -0.15
	await _wait(0.5)
	await _shot("34_station")
	# An AI criminal: the radio call
	st._suspect_t = 0.0
	await _wait(0.3)
	var s = st.suspect
	print("[story] radio: '%s' incidents=%d suspect=%s" % [st.dispatch_line(), st.incidents.size(), s != null])
	await _wait(0.2)
	await _shot("35_radio_call")
	# Get there and hold them at gunpoint
	var t := 0.0
	Input.action_press("aim")
	while s.state != "surrender" and t < 12.0:
		var to: Vector3 = s.global_position - p.global_position
		if to.length() > 9.0 or to.length() < 5.0:
			p.global_position = s.global_position + Vector3(0, 0.2, 7.0)
			to = s.global_position - p.global_position
		Game.cam_rig.yaw = atan2(-to.x, -to.z)
		Game.cam_rig.pitch = -0.05
		await _wait(0.1)
		t += 0.1
	Input.action_release("aim")
	print("[story] suspect state after %.1fs at gunpoint: %s, health %.0f" % [t, s.state, s.health])
	if s.state != "surrender":
		s.health = 20.0
		s._surrender()
	# Cuff
	p.global_position = s.global_position + Vector3(0, 0.2, 1.6)
	await _wait(0.2)
	print("[story] next to the suspect: '%s'" % p.hint())
	Input.action_press("interact")
	st.interact()
	await _wait(1.4)
	Input.action_release("interact")
	print("[story] cuffed: state=%s custody=%d incidents=%d hint='%s'" % [s.state, st.custody.size(), st.incidents.size(), p.hint()])
	await _shot("36_cuffed")
	# Walk to a car on an open crossing: they follow
	p.global_position = Game.city.intersection(Vector2i(5, 5)) + Vector3(0, 0.2, 0)
	await _wait(1.5)
	var car = Net.vehicles.get("start3")
	if car == null:
		for v in get_tree().get_nodes_in_group("police_car"):
			car = v
			break
	car.global_position = p.global_position + Vector3(4, 0.3, 0)
	car.rotation = Vector3(0, 0, 0)
	car.velocity = Vector3.ZERO
	await _wait(1.0)
	p.global_position = car.global_position + car.global_transform.basis.x * 2.4 + Vector3.UP * 0.1
	await _wait(1.5)
	print("[story] by the car: '%s' suspect %.1f m away, car %.1f m away wrecked=%s at %s" % [p.hint(), s.global_position.distance_to(p.global_position), car.global_position.distance_to(p.global_position), car.wrecked, car.global_position.snapped(Vector3.ONE * 0.1)])
	p._try_enter()
	print("[story] F: suspect state=%s, I'm in the car=%s" % [s.state, p.vehicle != null])
	p._try_enter()
	print("[story] F again: in the car=%s" % [p.vehicle == car])
	# Drive off with the suspect in the back: they must arrive in one piece
	var start: Vector3 = car.global_position
	Input.action_press("forward")
	await _wait(4.0)
	Input.action_release("forward")
	print("[story] drove %.0f m, now %d km/h: suspect alive=%s state=%s health=%.0f, blue beam up=%s" % [car.global_position.distance_to(start), int(car.speed * 3.6), is_instance_valid(s) and not s.dead, s.state, s.health, st._book_beam != null])
	# Drive to the booking bay
	var r: Rect2 = Game.city.booking
	var m0: int = Game.money
	car.global_position = Vector3(r.get_center().x, 0.4, r.get_center().y)
	await _wait(1.2)
	print("[story] booking bay: custody=%d money %d -> %d suspect in the interrogation room=%s" % [st.custody.size(), m0, Game.money, s.state == "jailed"])
	await _shot("37_booking")
	p.exit_vehicle()
	await _wait(0.3)
	print("[story] by the bay: '%s'" % p.hint())
	st.interact()
	await _wait(0.5)
	print("[story] interrogation room: in_room=%s hint='%s' suspect %.1f m away" % [st.jail.in_room(), p.hint(), s.global_position.distance_to(p.global_position)])
	await _shot("38_interrogation")
	m0 = Game.money
	var presses := 0
	var keys := [1, 2, 0, 0, 0, 3, 0, 0, 3, 0, 0, 0]
	for k in keys:
		if st.jail.cells.is_empty():
			break
		st.jail._cd[k] = 0.0
		st.menu_key(k)
		presses += 1
		if k == 1:
			await _wait(0.4)
			await _shot("39_lamp")
		await _wait(0.2)
	print("[story] after %d actions: confessed=%s money %d -> %d suspect gone=%s" % [presses, st.jail.cells.is_empty(), m0, Game.money, not is_instance_valid(s) or s.is_queued_for_deletion()])
	p.global_position = st.jail._exit_spot() + Vector3(0, 0.2, -0.5)
	await _wait(0.2)
	print("[story] at the exit: '%s'" % p.hint())
	st.interact()
	await _wait(0.3)
	print("[story] back at the station: %s" % (p.global_position.distance_to(Game.city.station_door) < 5.0))
	# A drug dealer on his corner: bust him
	var dealer = null
	for n in get_tree().get_nodes_in_group("dealer"):
		dealer = n
		break
	p.global_position = dealer.global_position + Vector3(0, 0.2, 1.8)
	await _wait(0.3)
	print("[story] next to a dealer: '%s'" % p.hint())
	m0 = Game.money
	st.interact()
	await _wait(3.0)
	print("[story] busted the dealer: money %d -> %d, dealer gone=%s" % [m0, Game.money, not is_instance_valid(dealer)])
	# The AR-15 fires as long as you hold the trigger
	p._select(2)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var a0: int = p.weapon().ammo
	Input.action_press("shoot")
	await _wait(1.0)
	Input.action_release("shoot")
	print("[story] %s held down for 1 s: %d shots (mouse captured=%s)" % [p.weapon().name, a0 - p.weapon().ammo, Input.mouse_mode == Input.MOUSE_MODE_CAPTURED])


## Pick a car's lock the way a player would: F each time the pin is in the green.
func _pick_open(p, v) -> void:
	p._try_enter()
	var st = Game.story
	var n := 0
	while not st.pick.is_empty() and n < 6:
		st.pick.pos = st.pick.zone
		await _wait(0.05)
		st.pick.pos = st.pick.zone
		p._try_enter()
		n += 1
	await _wait(0.1)


func _spawn_cop(at: Vector3) -> Node:
	var c = load("res://scripts/npc.gd").new()
	c.is_cop = true
	c.position = at
	main.add_child(c)
	return c


func _cruisers_near(pos: Vector3) -> int:
	var n := 0
	for v in get_tree().get_nodes_in_group("police_car"):
		if v.global_position.distance_to(pos) < 20.0:
			n += 1
	return n


func _ped() -> Node:
	var best = null
	for n in get_tree().get_nodes_in_group("npc"):
		if not n.dead and not n.is_cop and n.role == "ped" and n.state == "walk":
			if best == null or n.global_position.distance_to(Game.player.global_position) < best.global_position.distance_to(Game.player.global_position):
				best = n
	return best


func _ids(p) -> String:
	var r: Array = []
	for w in p.weapons:
		r.append(w.id)
	return ",".join(r)


func _shot(name: String) -> void:
	if not shots:
		return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("user://shots")
	get_viewport().get_texture().get_image().save_png("user://shots/%s.png" % name)


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
