extends Node
## The round-12 changes: police ranks and the quartermaster, the new police
## vehicles (unmarked car, SWAT van, helicopter), real-player rewards, the city
## safety meter; then the heists, the harder police, day and night, rain and
## the hideout garage.
##   godot --path . res://tests/round12.tscn        (add  -- shots  for screenshots 100_ ...)

const Police = preload("res://scripts/police.gd")
const Car = preload("res://scripts/car.gd")
const Model = preload("res://scripts/car_model.gd")
const HeliT = preload("res://scripts/heli.gd")

var main: Node
var shots := false
var _merit_before := 0


func _ready() -> void:
	shots = "shots" in OS.get_cmdline_user_args()
	Net.my_team = "cop"
	main = load("res://main.tscn").instantiate()
	add_child(main)
	await _wait(1.5)
	Game.hud.help_l.visible = false
	var p = Game.player
	_merit_before = Game.story.police.merit
	# (-- only=NAME runs just one part: night, heists, manhunt, police)
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
	if only == "night":
		await _day_night(p)
	elif only == "heists":
		await _bank(p)
		await _van(p)
		await _stash(p)
	elif only == "manhunt":
		await _manhunt(p)
	elif only == "garage":
		await _garage(p)
	elif only == "drugs":
		await _drugs(p)
	elif only == "locks":
		await _sports_lock(p)
	elif only == "country":
		await _country(p)
	elif only == "villa":
		await _villa(p)
	elif only == "planes":
		await _new_planes(p)
	elif only == "aim":
		await _aim_up(p)
	elif only == "":
		await _everything(p)
	# Put the real rank back the way it was
	Game.story.police.merit = _merit_before
	Game.story.police._save()
	print("[r12] DONE")
	get_tree().quit()


func _everything(p) -> void:
	await _ranks(p)
	await _quartermaster(p)
	await _heli(p)
	_rewards()
	await _safety()
	await _bank(p)
	await _van(p)
	await _stash(p)
	await _manhunt(p)
	await _day_night(p)
	await _garage(p)
	await _drugs(p)
	await _sports_lock(p)
	await _country(p)
	await _villa(p)
	await _new_planes(p)
	await _aim_up(p)


func _ranks(p) -> void:
	var pol = Game.story.police
	pol.merit = 0
	print("[r12] start: %s, merit %d, HUD '%s'" % [pol.rank_name(), pol.merit, Game.hud.team_l.text])
	var got: Array = []
	pol.promoted_hook = func(r): got.append(r)
	pol.earn(1, "booked a suspect")
	pol.earn(3, "booked a real player")
	await _wait(0.2)
	print("[r12] after 4 merit: %s, promotions %s, HUD '%s', next: %s" % [pol.rank_name(), got, Game.hud.team_l.text, pol.next_rank_text()])


func _quartermaster(p) -> void:
	var pol = Game.story.police
	var city = Game.city
	p.global_position = city.quartermaster + Vector3.UP * 0.2
	p.model.rotation.y = 0.0
	Game.cam_rig.yaw = 0.0
	Game.cam_rig.pitch = -0.1
	Game.money = 30000
	await _wait(0.5)
	print("[r12] at the counter=%s hint '%s'" % [pol.at_counter(), p.hint()])
	print("[r12] menu:\n%s" % Game.story.panel())
	await _shot("100_quartermaster")
	Game.story.menu_key(2)
	var cars := _count_style(Model.UNMARKED)
	print("[r12] Sergeant asks for the unmarked car: bought=%s" % (cars > 0))
	pol.merit = 35
	Game.armour = 0.0
	var ammo: int = p.weapons[1].ammo
	for k in 2:
		Game.story.menu_key(k)
	print("[r12] Chief: armour %d, glock ammo %d -> %d, cash $%d" % [Game.armour, ammo, p.weapons[1].ammo, Game.money])
	Game.story.menu_key(2)
	await _wait(0.6)
	var um = _newest(Model.UNMARKED)
	print("[r12] unmarked car: %s, police=%s, spec top %d km/h, health %d" % [um.kind_name(), um.police, int(um.max_speed * 3.6), um.health])
	Game.story.menu_key(3)
	await _wait(0.6)
	var sw = _newest(Model.SWAT)
	print("[r12] SWAT van: %s, health %d, top %d km/h, %.1f m from the unmarked car" % [sw.kind_name(), sw.health, int(sw.max_speed * 3.6), sw.global_position.distance_to(um.global_position)])
	# A cash van next to them, for the picture
	var cv := Car.new()
	cv.style = Model.CASH_VAN
	cv.position = city.motor_pool[0] + Vector3(-9.0, 0, 0)
	cv.rotation.y = city.motor_pool[1]
	cv.set_meta("keep", true)
	main.add_child(cv)
	await _wait(1.0)
	var mp: Vector3 = city.motor_pool[0]
	await _look("101_police_vehicles", mp + Vector3(-4.0, 3.2, 11.0), mp + Vector3(-3.0, 0.8, 0))
	await _look("102_vans_back", mp + Vector3(12.0, 2.5, -7.0), mp + Vector3(-3.0, 1.0, 0))
	# Drive the unmarked car with the hidden lights on
	p.enter_vehicle(um)
	await _wait(0.3)
	Input.action_press("siren")
	await _wait(0.1)
	Input.action_release("siren")
	await _wait(0.4)
	print("[r12] unmarked siren: on=%s active=%s" % [um.siren_on, um.siren_active()])
	await _look("103_unmarked_lights", um.global_position + um.global_transform.basis * Vector3(1.5, 1.2, -6.5), um.global_position + Vector3.UP * 0.6)
	p.exit_vehicle()
	um.siren_on = false
	cv.queue_free()


func _heli(p) -> void:
	var pol = Game.story.police
	p.global_position = Game.city.quartermaster + Vector3.UP * 0.2
	await _wait(0.3)
	var cash: int = Game.money
	Game.story.menu_key(4)
	await _wait(0.5)
	var h = p.vehicle
	print("[r12] helicopter: bought=%s ($%d), in it=%s, on the roof y=%.1f" % [h != null and h.has_method("is_heli"), cash - Game.money, h != null, h.global_position.y if h else -1.0])
	await _look("104_heli_roof", h.global_position + Vector3(9, 5, 9), h.global_position + Vector3.UP)
	var y0: float = h.global_position.y
	Input.action_press("throttle_up")
	await _wait(2.0)
	print("[r12] 2 s of Shift: rotor %d rpm, height gained %.1f m" % [int(h.prop_rpm), h.global_position.y - y0])
	await _wait(4.0)
	Input.action_release("throttle_up")
	print("[r12] 6 s of Shift: height gained %.1f m, crashed=%s" % [h.global_position.y - y0, h.wrecked])
	var p0: Vector3 = h.global_position
	Game.cam_rig.look_yaw = 0.0
	Input.action_press("forward")
	await _wait(4.0)
	print("[r12] 4 s of W: %d km/h, moved %.0f m, nose down %.2f rad" % [int(h.speed * 3.6), Vector2(p0.x, p0.z).distance_to(Vector2(h.global_position.x, h.global_position.z)), h.body.rotation.x])
	await _shot("105_heli_flying")
	Input.action_release("forward")
	Input.action_press("left")
	var yaw0: float = h.global_rotation.y
	await _wait(1.5)
	Input.action_release("left")
	print("[r12] A for 1.5 s: turned %d deg" % int(rad_to_deg(absf(wrapf(h.global_rotation.y - yaw0, -PI, PI)))))
	await _wait(3.0)
	print("[r12] hands off: %d km/h (hovering)" % int(h.speed * 3.6))
	# Find open ground below and set down
	Input.action_press("throttle_down")
	var t := 0.0
	while not h.is_on_floor() and t < 25.0 and not h.wrecked:
		await _wait(0.2)
		t += 0.2
	Input.action_release("throttle_down")
	print("[r12] landed after %.1f s: on the ground=%s crashed=%s" % [t, h.is_on_floor(), h.wrecked])
	p.exit_vehicle()
	await _wait(0.3)
	print("[r12] out of the helicopter: on foot=%s" % (p.vehicle == null))


func _rewards() -> void:
	print("[r12] real convict, 3 stars, $1000 cash: booked $%d, shot $%d (an AI suspect booked: $350)" % [Police.real_reward(1000, 3, true), Police.real_reward(1000, 3, false)])


func _safety() -> void:
	var pol = Game.story.police
	pol.safety = 60.0
	pol.city_event(-10.0)
	var after_crime: float = pol.safety
	pol.city_event(6.0)
	print("[r12] safety 60, a crime -10 -> %d, an arrest +6 -> %d" % [after_crime, pol.safety])
	pol.safety = 90.0
	var m: int = Game.money
	pol._pay_t = 0.0
	await _wait(0.2)
	print("[r12] payday at 90%% safety: +$%d" % (Game.money - m))
	pol.safety = 40.0
	m = Game.money
	pol._pay_t = 0.0
	await _wait(0.2)
	print("[r12] payday at 40%% safety: +$%d" % (Game.money - m))
	print("[r12] HUD: '%s'" % Game.hud.safety_l.text)


# ---------------------------------------------------------------- heists

func _robber(p) -> void:
	Net.my_team = "robber"
	Game.heat = 0.0
	p.health = 100.0
	Game.armour = 100.0
	if p.in_car():
		p.exit_vehicle()


func _bank(p) -> void:
	_robber(p)
	var bank = null
	for s in get_tree().get_nodes_in_group("store"):
		if s.bank:
			bank = s
	print("[r12] bank: %s at %s, %.1f x %.1f m, on the map=%s" % [bank.store_name, bank.global_position, bank.w, bank.d, Game.city.landmarks.any(func(l): return l.kind == "bank")])
	p.global_position = bank.global_position + Vector3(0, 0.1, -bank.d / 2 + 1.2)
	p.model.rotation.y = PI
	Game.cam_rig.yaw = PI
	Game.cam_rig.pitch = -0.05
	p._select(1)
	await _wait(1.0)
	print("[r12] in the bank: inside=%s teller=%s hint '%s'" % [bank.player_in, bank._clerk_ok(), p.hint()])
	await _shot("106_bank")
	var m0: int = Game.money
	bank._start()
	await _wait(3.2)
	print("[r12] hold-up: state %s, alarm %s, stars %d, vault open=%s, hint '%s'" % [bank.state, bank.alarm.playing, Game.stars(), bank.vault_open, p.hint()])
	await _shot("107_vault_open")
	p.global_position = bank.to_global(Vector3(0, 0.1, bank.d / 2 - 1.15))
	await _wait(0.4)
	print("[r12] in the vault=%s hint '%s'" % [bank.in_vault(), p.hint()])
	p.global_position = bank.to_global(Vector3(0, 0.1, bank._zv - 0.9))
	await _wait(0.3)
	await _shot("108_vault_door")
	p.global_position = bank.to_global(Vector3(0, 0.1, bank.d / 2 - 1.15))
	await _wait(0.3)
	Input.action_press("interact")
	await _wait(bank.FILL_TIME * bank.BANK_BAGS + 1.5)
	Input.action_release("interact")
	print("[r12] vault: +$%d, bags left %d, state %s, stars %d" % [Game.money - m0, bank.bags_left, bank.state, Game.stars()])
	p.global_position = bank.global_position + Vector3(0, 0.1, -bank.d / 2 - 4.0)
	await _wait(0.5)
	print("[r12] out: state %s, cooldown %d s" % [bank.state, int(bank.cooldown)])


func _van(p) -> void:
	_robber(p)
	var h = Game.story.heists
	h._van_t = 0.0
	await _wait(0.3)
	var v = h.van
	if v == null:
		print("[r12] cash van: NOT SPAWNED")
		return
	await _wait(1.0)
	print("[r12] cash van: %s, %.0f m away, driver %s, health %d, on the map=%s" % [v.kind_name(), v.global_position.distance_to(p.global_position), v.driver, v.health, Game.city.landmarks.any(func(l): return l.kind == "van")])
	await _wait(2.0)
	var vp: Vector3 = v.global_position
	await _wait(2.0)
	print("[r12] it drives: %.1f m in 2 s" % vp.distance_to(v.global_position))
	v.driver = "none"
	await _wait(1.5)
	p.global_position = v.global_position + v.global_transform.basis.x * 2.6 + Vector3.UP * 0.3
	await _wait(0.2)
	print("[r12] by the van: nearest is the van=%s" % (p._nearest_vehicle() == v))
	var said := []
	var hook := func(t): said.append(t)
	Game.message.connect(hook)
	p._try_enter()
	Game.message.disconnect(hook)
	print("[r12] try to get in: in it=%s, said %s" % [p.vehicle == v, said])
	await _look("109_cash_van", v.global_position + v.global_transform.basis * Vector3(4.5, 2.5, 6.0), v.global_position + Vector3.UP * 0.8)
	v.driver = "ai"
	var m0: int = Game.money
	for k in 3:
		v.take_damage(95.0, p)
	await _wait(0.2)
	print("[r12] shot up: health %d, open=%s, driver %s, stars %d, bags %d" % [v.health, h._opened.has(v), v.driver, Game.stars(), h.bags.size()])
	await _wait(1.0)
	await _look("110_van_open", v.global_position + v.global_transform.basis * Vector3(4.0, 3.0, 10.0), v.global_position + v.global_transform.basis * Vector3(0, 0.5, 3.5))
	for id in h.bags.keys():
		var b = h.bags.get(id)
		if b != null and is_instance_valid(b):
			p.global_position = b.global_position
			await _wait(0.25)
	print("[r12] picked up the bags: +$%d, bags left %d" % [Game.money - m0, h.bags.size()])
	h._remove_van()


func _stash(p) -> void:
	_robber(p)
	var h = Game.story.heists
	var city = Game.city
	var gate := Vector3(city.STASH.get_center().x, 0.3, city.STASH.end.y + 14.0)
	p.global_position = gate
	h._guard_t = 0.0
	await _wait(0.5)
	var guards := get_tree().get_nodes_in_group("guard")
	print("[r12] stash: %d guards, hostile outside=%s, on the map=%s" % [guards.size(), h.guards_hostile(), city.landmarks.any(func(l): return l.kind == "stash")])
	await _look("111_stash", gate + Vector3(-9.0, 5.0, 4.0), city.stash_spot + Vector3(0, 1.0, 8.0))
	p.global_position = Vector3(city.STASH.get_center().x, 0.3, city.STASH.end.y - 3.0)
	Game.armour = 0.0
	p.health = 100.0
	await _wait(3.0)
	print("[r12] 3 s in the yard: hostile=%s, health %d" % [h.guards_hostile(), int(p.health)])
	await _shot("112_stash_guards")
	for g in guards:
		g.take_damage(500.0, p)
	p.health = 100.0
	p.global_position = city.stash_spot + Vector3(0, 0.3, 2.2)
	await _wait(0.4)
	print("[r12] at the crates: hint '%s'" % p.hint())
	var m0: int = Game.money
	Input.action_press("interact")
	await _wait(h.STASH_TIME + 0.5)
	Input.action_release("interact")
	print("[r12] stash robbed: +$%d, stars %d, crates shown=%s, hint '%s'" % [Game.money - m0, Game.stars(), city.stash_crates.visible, p.hint()])
	# A cop seizes it instead (once the dealers have restocked)
	Net.my_team = "cop"
	Game.heat = 0.0
	h.stash_empty_until = -1.0
	var pol = Game.story.police
	var merit: int = pol.merit
	var safety: float = pol.safety
	m0 = Game.money
	await _wait(0.2)
	print("[r12] cop at the crates: hint '%s'" % p.hint())
	Input.action_press("interact")
	await _wait(h.STASH_TIME + 0.5)
	Input.action_release("interact")
	print("[r12] seized: +$%d, merit +%d, safety %d -> %d" % [Game.money - m0, pol.merit - merit, int(safety), int(pol.safety)])


# ---------------------------------------------------------------- harder police

func _manhunt(p) -> void:
	_robber(p)
	var mh = Game.story.manhunt
	# (the bank robbery earlier brought one out already: start afresh)
	if mh.heli and is_instance_valid(mh.heli):
		mh.heli.queue_free()
	mh.heli = null
	# A car on a straight road (heading east, +x)
	var start: Vector3 = Game.city.intersection(Vector2i(3, 3)) + Vector3(4.0, 0.3, 1.5)
	var car := Car.new()
	car.paint = Color(0.8, 0.2, 0.1)
	car.position = start
	car.rotation.y = -PI / 2
	car.set_meta("keep", true)     # (we may still be far off: the traffic would clear it away)
	main.add_child(car)
	await _wait(0.3)
	p.enter_vehicle(car)
	# Top speed with good tyres (4 s of throttle)
	Input.action_press("forward")
	await _wait(4.0)
	Input.action_release("forward")
	var good := int(car.speed * 3.6)
	car.speed = 0.0
	car.pv = Vector3.ZERO
	car.global_position = start
	car.rotation.y = -PI / 2
	Game.heat = 5.2
	mh._block_t = 99.0
	mh._t = 0.0
	await _wait(1.3)
	print("[r12] 5 stars: helicopter %s, %.0f m away" % [mh.heli != null, mh.heli.global_position.distance_to(car.global_position) if mh.heli else -1.0])
	var ok: bool = mh.roadblock(true)
	var b: Dictionary = mh.blocks[-1] if ok else {}
	print("[r12] roadblock: %s at %s (%.0f m ahead), %d parts" % [ok, b.get("pos"), b.get("pos", start).x - start.x, b.get("nodes", []).size()])
	await _wait(0.8)
	var bp: Vector3 = b.pos
	await _look("114_roadblock", bp + Vector3(-34.0, 4.0, 5.0), bp + Vector3(0, 1.0, 0))
	Input.action_press("forward")
	var t := 0.0
	while car.flat == 0.0 and t < 12.0:
		await _wait(0.1)
		t += 0.1
	print("[r12] over the spike strip after %.1f s: flat=%s, %d km/h" % [t, car.flat > 0.0, int(car.speed * 3.6)])
	Input.action_release("forward")
	Input.action_press("back")
	await _wait(2.0)
	Input.action_release("back")
	# Top speed on shredded tyres
	car.speed = 0.0
	car.pv = Vector3.ZERO
	car.global_position = start
	car.rotation.y = -PI / 2
	Input.action_press("forward")
	await _wait(4.0)
	Input.action_release("forward")
	print("[r12] 4 s of throttle: good tyres %d km/h, shredded %d km/h (flat %s, in it %s), wandered %.1f m off the line" % [good, int(car.speed * 3.6), car.flat, p.vehicle == car, absf(car.global_position.z - start.z)])
	print("[r12] stars now %d, first helicopter: crashed=%s" % [Game.stars(), mh.heli.wrecked if is_instance_valid(mh.heli) else "gone"])
	p.exit_vehicle()
	p.health = 100.0
	Game.armour = 0.0
	# Out in the open with the helicopter overhead
	Game.heat = 5.2
	mh._t = 0.0
	await _wait(1.2)
	var h = mh.heli
	for k in 4:
		Game.heat = 5.2
		await _wait(2.0)
	print("[r12] 8 s under the helicopter: it is %.0f m up, %.0f m away, my health %d" % [h.global_position.y, Vector2(h.global_position.x, h.global_position.z).distance_to(Vector2(p.global_position.x, p.global_position.z)), int(p.health)])
	await _look("115_heli_chase", p.global_position + Vector3(10, 4, 14), h.global_position, false)
	Game.heat = 0.0
	p.health = 100.0
	await _wait(2.0)
	print("[r12] wanted level gone: the helicopter is leaving=%s" % (h.velocity.y > 0.0 or h.global_position.y > 35.0))


# ---------------------------------------------------------------- day, night and rain

func _turn_test(car, start: Vector3) -> float:
	car.global_position = start
	car.rotation.y = -PI / 2
	car.speed = 0.0
	car.pv = Vector3.ZERO
	car.flat = 0.0
	Input.action_press("forward")
	await _wait(3.0)
	var y0: float = car.rotation.y
	print("[r12] turning at %d km/h (driver %s, gear %d, in it %s, pos %s)" % [int(car.speed * 3.6), car.driver, car.gear, Game.player.vehicle == car, car.global_position])
	Input.action_press("right")
	await _wait(1.0)
	Input.action_release("right")
	Input.action_release("forward")
	var turned := absf(rad_to_deg(wrapf(car.rotation.y - y0, -PI, PI)))
	Input.action_press("back")
	await _wait(1.5)
	Input.action_release("back")
	return turned


func _day_night(p) -> void:
	await _wait(6.0)     # (busted at the end of the manhunt: back on our feet)
	_robber(p)
	var sky = Game.sky
	sky._rain_t = 9999.0
	sky.rain_target = 0.0
	Game.wet = 0.0
	Game.clock = 13.0
	await _wait(0.6)
	print("[r12] 13:00: darkness %.2f, sun %.2f, lamps lit %d" % [Game.darkness, Game.sun.light_energy, sky._lights.filter(func(o): return o.visible).size()])
	Game.clock = 19.6
	await _wait(0.6)
	print("[r12] 19:36: darkness %.2f, sun %.2f" % [Game.darkness, Game.sun.light_energy])
	await _street("116_dusk", p)
	Game.clock = 23.0
	await _wait(0.8)
	print("[r12] 23:00: darkness %.2f, moon %.2f, lamps lit %d, ambient %.2f" % [Game.darkness, Game.sun.light_energy, sky._lights.filter(func(o): return o.visible).size(), sky.env.ambient_light_energy])
	await _street("117_night", p)
	# Police see less far at night
	var cop = null
	for c in get_tree().get_nodes_in_group("cop"):
		if not c.dead:
			cop = c
			break
	if cop:
		var spot: Vector3 = cop.global_position + Vector3(32.0, 0, 0)
		var clear: bool = Game.story._clear(cop.global_position + Vector3.UP * 1.6, spot + Vector3.UP * 1.2)
		Game.clock = 13.0
		await _wait(0.3)
		var day_sees: bool = Game.story.police_see(spot)
		Game.clock = 23.0
		await _wait(0.3)
		print("[r12] a cop 32 m away (clear view %s): sees you by day %s, at night %s" % [clear, day_sees, Game.story.police_see(spot)])
	# Headlights
	var start: Vector3 = Game.city.intersection(Vector2i(2, 5)) + Vector3(4.0, 0.3, 1.5)
	var car := Car.new()
	car.paint = Color(0.15, 0.35, 0.8)
	car.position = start
	car.rotation.y = -PI / 2
	car.set_meta("keep", true)     # (we may still be far off: the traffic would clear it away)
	main.add_child(car)
	await _wait(0.3)
	p.enter_vehicle(car)
	await _wait(0.5)
	print("[r12] night drive: headlight beam %s" % (sky._head != null and is_instance_valid(sky._head) and sky._head.get_parent() == car))
	Game.cam_rig.yaw = -PI / 2
	await _wait(0.5)
	await _shot("118_headlights")
	# Rain makes the roads slippery: how far the car turns in 1 s at speed
	Game.clock = 12.0
	var dry: float = await _turn_test(car, start)
	sky.rain_target = 1.0
	Game.wet = 1.0
	await _wait(0.5)
	var wet: float = await _turn_test(car, start)
	print("[r12] (at %d km/h)" % int(car.speed * 3.6))
	print("[r12] full lock for 1 s at speed: dry %d deg, wet %d deg; rain falling %s, sound %s, sky %s" % [dry, wet, sky._rain.emitting, sky._rain_snd.playing, sky.sky_mat.sky_top_color])
	p.exit_vehicle()
	await _wait(1.5)
	await _street("119_rain", p)
	sky.cover = 1.0
	await _wait(0.3)
	print("[r12] clouds: shown=%s, cover %.2f, %d blocks" % [sky._clouds.visible, sky.cover, sky._clouds.multimesh.instance_count])
	Game.cam_rig.pitch = 0.35
	await _wait(0.5)
	await _shot("122_clouds")
	Game.cam_rig.pitch = -0.08
	sky.rain_target = 0.0
	Game.wet = 0.0
	Game.clock = 10.0


# ---------------------------------------------------------------- aiming up at a helicopter

func _aim_up(p) -> void:
	_robber(p)
	p.add_weapon("ar15", 60)
	p.global_position = Vector3(560, 0.3, 250)
	await _wait(0.4)
	var h := HeliT.new()
	h.position = p.global_position + Vector3(0, 30, -12)
	main.add_child(h)
	await _wait(0.3)
	h.set_physics_process(false)     # hanging there, for the test
	h.global_position = p.global_position + Vector3(0, 30, -12)
	var eye: Vector3 = p.global_position + Vector3.UP * 1.6
	var to: Vector3 = h.global_position + Vector3.UP * 0.8 - eye
	var want := atan2(to.y, Vector2(to.x, to.z).length())
	Game.cam_rig.yaw = atan2(-to.x, -to.z)
	# Turn the view up with the mouse, as a player would, as far as it goes
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	for i in 30:
		var e := InputEventMouseMotion.new()
		e.relative = Vector2(0, -60.0 * (-1.0 if Game.opt("invert_y") else 1.0))
		Game.cam_rig._unhandled_input(e)
	var top: float = Game.cam_rig.pitch
	Game.cam_rig.pitch = minf(want, top)
	await _wait(0.5)
	if shots:
		await _shot("139_aim_at_heli")
	var h0: float = h.health
	var hits := 0
	for i in 12:
		p._shoot(p.weapon())
		await _wait(0.15)
	print("[r12] aiming up: the mouse goes up to %d deg (the helicopter is %d deg up); 12 shots took the helicopter from %d to %d" % [int(rad_to_deg(top)), int(rad_to_deg(want)), int(h0), int(h.health)])
	h.queue_free()
	Game.cam_rig.pitch = -0.25


# ---------------------------------------------------------------- the two new planes

func _new_planes(p) -> void:
	_robber(p)
	var es = Game.story.estate
	var ps: Rect2 = Game.city.PLANE_SHOP
	p.global_position = Vector3(ps.get_center().x, 0.2, ps.position.y + 3.0)
	await _wait(0.4)
	print("[r12] plane shop: '%s' | %s" % [p.hint(), Game.story.panel().replace("\n", " | ")])
	Game.money = 200000
	var bought: Array = []
	for k in [0, 3, 4]:
		var v = es.buy_plane(k)
		bought.append(v)
		await _wait(0.4)
		print("[r12] bought: %s (frame %d, %s, health %d, roll %.1f) money left %d" % [v.kind_name() if v else "none", v.frame if v else -1, "Net kind " + Net.kind_of(v) if v else "", int(v.health) if v else 0, v.roll_rate if v else 0.0, Game.money])
	if shots:
		for i in bought.size():
			var v = bought[i]
			if v == null:
				continue
			p.global_position = v.global_position + Vector3(-9.0, 0.3, 7.0)
			Game.cam_rig.yaw = -0.9
			Game.cam_rig.pitch = -0.12
			await _wait(1.0)
			await _shot("137_plane_%s" % v.kind_name().to_lower())
	# Fly each one: full power, climb, then a full roll for a second
	for v in bought:
		if v == null:
			continue
		v.set_meta("unlocked", true)
		p.global_position = v.global_position + Vector3(0, 0.2, 4.0)
		await _wait(0.2)
		p._try_enter()
		v.global_position = Vector3(555, 150, 200)
		v.rotation = Vector3(0, PI, 0)
		v.speed = 30.0
		v.throttle = 1.0
		v.prop_rpm = 2500.0
		await _wait(6.0)
		var s6: float = v.speed
		var r0: float = v.global_transform.basis.x.y
		Input.action_press("right")
		await _wait(0.6)
		Input.action_release("right")
		var bank: float = rad_to_deg(asin(clampf(v.global_transform.basis.x.y, -1.0, 1.0)))
		print("[r12] %s in the air: %d km/h after 6 s at full power (prop spinning %s, extra props %d), banked %d deg in 0.6 s" % [v.kind_name(), int(s6 * 3.6), v.disc.visible, v.extra_props.size(), int(absf(bank))])
		if shots and v.frame == 2:
			Game.cam_rig.pitch = -0.2
			await _shot("138_twin_flying")
		await _wait(20.0)
		print("[r12] %s after 26 s: %d km/h" % [v.kind_name(), int(v.speed * 3.6)])
		p.exit_vehicle()
		await _wait(0.3)
		v.queue_free()
	Game.cam_rig.pitch = -0.08


# ---------------------------------------------------------------- the Hillside Villa's details

func _villa(p) -> void:
	_robber(p)
	var door: Vector3 = Game.city.properties[2].door
	var stools := 0
	for s in Game.city.seats:
		if s.p.distance_to(door) < 30.0 and absf(s.h - 0.78) < 0.01:
			stools += 1
	print("[r12] villa: %d bar stools to sit on, %d seats in all" % [stools, Game.city.seats.filter(func(s): return s.p.distance_to(door) < 30.0).size()])
	if not shots:
		return
	Game.clock = 12.0
	var views := [[Vector3(3, 0.3, -11), PI * 0.97, 0.1, "130_villa_front"], [Vector3(-8, 0.3, 22.5), -0.64, -0.2, "131_villa_garden"],
		[Vector3(-1, 0.3, 3.5), PI / 2, -0.1, "132_villa_living"], [Vector3(2, 0.3, 8.5), -2.1, -0.15, "133_villa_kitchen"],
		[Vector3(-2, 0.3, 8.5), 2.1, -0.15, "134_villa_bedroom"]]
	for vw in views:
		p.global_position = door + vw[0]
		Game.cam_rig.yaw = vw[1]
		Game.cam_rig.pitch = vw[2]
		await _wait(1.0)
		await _shot(vw[3])
	Game.clock = 21.5
	p.global_position = door + Vector3(3, 0.3, -11)
	Game.cam_rig.yaw = PI * 0.97
	Game.cam_rig.pitch = 0.1
	await _wait(1.5)
	await _shot("135_villa_night")
	p.global_position = door + Vector3(10, 0.3, 21.5)
	Game.cam_rig.yaw = 0.45
	await _wait(1.0)
	await _shot("136_villa_garden_night")
	Game.clock = 10.0
	Game.cam_rig.pitch = -0.08


# ---------------------------------------------------------------- the countryside

func _country(p) -> void:
	_robber(p)
	var city = Game.city
	var road: PackedVector3Array = city.country_road
	var length := 0.0
	for i in road.size() - 1:
		length += road[i].distance_to(road[i + 1])
	print("[r12] country road: %d m long, %d points; hills %d" % [int(length), road.size(), city._hills.size()])
	for at in [Vector3(200, 0, -100), city.FARM, city.RANCH + Vector3(5, 0, 0), city.WINDMILL, Vector3(500, 0, -330)]:
		print("[r12]   place name at %s: %s" % [at, city.place_name(at)])
	# The hypercar waiting at the ranch
	var hyper = null
	for v in get_tree().get_nodes_in_group("vehicle"):
		if v.has_method("is_car") and v.sports and v.style == 2:
			print("[r12] %s at %s (%s), top speed about %d km/h" % [v.kind_name(), v.global_position.round(), city.place_name(v.global_position), int(v.max_speed * 3.6)])
			if v.global_position.z < -50.0:
				hyper = v
	# Drive out of the city through the gap in the north wall
	var car = main._spawn_car(Vector3(203.0, 0.3, 20.0), "none", false, true, null, 2)
	car.rotation.y = 0.0     # nose to -z: north
	car.set_meta("unlocked", true)
	await _wait(0.5)
	p.global_position = car.global_position + Vector3(2.5, 0.2, 0)
	await _wait(0.2)
	p._try_enter()
	await _wait(0.3)
	Input.action_press("forward")
	await _wait(4.5)
	Input.action_release("forward")
	print("[r12] drove north from z=20 in the hypercar: now at z=%d, %d km/h, through the wall gap %s, in %s" % [int(car.global_position.z), int(car.speed * 3.6), car.global_position.z < -50.0, city.place_name(car.global_position)])
	Input.action_press("back")
	await _wait(2.0)
	Input.action_release("back")
	p.exit_vehicle()
	await _wait(0.5)
	if shots:
		var views := [[Vector3(205, 1.5, -40), 0.0, -0.02, "123_country_gate"], [city.FARM + Vector3(-12, 1.5, 48), 0.15, 0.02, "124_farm"],
			[city.WINDMILL + Vector3(-20, 1.5, 32), -0.56, 0.15, "125_windmill"], [city.RANCH + Vector3(32, 1.5, 12), 1.25, -0.02, "126_ranch"],
			[Vector3(585, 1.5, -175), -0.3, -0.03, "127_curves"], [city.RANCH + Vector3(13.5, 1.5, 9.5), 0.62, -0.25, "129_hypercar"]]
		for vw in views:
			p.global_position = vw[0]
			Game.cam_rig.yaw = vw[1]
			Game.cam_rig.pitch = vw[2]
			await _wait(1.2)
			await _shot(vw[3])
		Game.hud.toggle_map()
		await _wait(0.8)
		await _shot("128_big_map")
		Game.hud.toggle_map()
	if is_instance_valid(car):
		car.queue_free()
	Game.cam_rig.pitch = -0.08


# ---------------------------------------------------------------- sports cars are harder to steal

func _sports_lock(p) -> void:
	_robber(p)
	var st = Game.story
	for sports in [false, true]:
		Game.clear_heat()
		Game.lockpick = false
		var at: Vector3 = Game.city.intersection(Vector2i(4, 3)) + Vector3(5.0 if sports else -5.0, 0.3, 12.0)
		var car = main._spawn_car(at, "none", false, sports)
		await _wait(0.5)
		p.global_position = car.global_position + Vector3(2.4, 0.2, 0)
		await _wait(0.3)
		var hint: String = p.hint()
		st.try_steal(car)
		var need: int = st.pick.need
		var width: float = st.pick.width
		# One slip
		st.pick.pos = fmod(st.pick.zone + 0.5, 1.0)
		st.try_steal(car)
		var alarm: bool = st.pick.alarm
		var n := 0
		while not st.pick.is_empty() and n < 8:
			st.pick.pos = st.pick.zone
			st.try_steal(car)
			n += 1
		print("[r12] %s: hint '%s', presses needed %d, green zone %.3f, one slip -> alarm %s, stars %d; in after %d presses: %s" % [car.kind_name(), hint, need, width, alarm, Game.stars(), n, p.vehicle == car])
		if p.vehicle:
			p.exit_vehicle()
		await _wait(0.5)
		car.queue_free()
	Game.clear_heat()


# ---------------------------------------------------------------- drugs wear off at death

func _drugs(p) -> void:
	_robber(p)
	var es = Game.story.estate
	Game.money = 5000
	es.take(3)     # Rainbow
	es.take(1)     # Rush
	await _wait(3.0)
	print("[r12] on drugs: %s, screen effect %s, hue %.2f, doses %d" % [es.effects.keys(), es._fx_rect.visible, es._hue, es.doses.size()])
	p.die()
	await _wait(0.5)
	print("[r12] dead: effects %s, screen effect %s, doses %d" % [es.effects.keys(), es._fx_rect.visible, es.doses.size()])
	await _wait(5.0)
	print("[r12] back on my feet (dead=%s): effects %s, screen effect %s, jump x%.1f, speed x%.2f" % [p.dead, es.effects.keys(), es._fx_rect.visible, es.jump_mult(), es.speed_mult()])
	# After Rainbow wears off by itself the colours come back within a couple of seconds
	es.take(3)
	await _wait(2.5)
	es.effects["rainbow"] = 0.01
	await _wait(2.0)
	print("[r12] Rainbow ran out: screen effect %s, hue %.2f" % [es._fx_rect.visible, es._hue])


# ---------------------------------------------------------------- the hideout garage

func _garage(p) -> void:
	_robber(p)
	var est = Game.story.estate
	Game.money = 50000
	est.set_owner_of(0, est.me(), "you")
	var spot: Vector3 = est.garage_spot(0)
	# Steal a car and drive it up to the kerb outside the Shack
	var car := Car.new()
	car.paint = Color(0.2, 0.6, 0.3)
	car.position = spot + Vector3(-14.0, 0, 0)
	car.rotation.y = -PI / 2
	car.set_meta("keep", true)     # (we may still be far off: the traffic would clear it away)
	main.add_child(car)
	await _wait(0.3)
	p.enter_vehicle(car)
	print("[r12] stolen car: stolen=%s" % car.get_meta("stolen", false))
	car.global_position = spot
	await _wait(0.5)
	print("[r12] at the garage: %d, hint '%s'" % [est.garage_at(), p.hint()])
	print("[r12] menu:\n%s" % Game.story.panel())
	await _shot("120_garage_menu")
	# Respray it
	var m0: int = Game.money
	Game.heat = 2.5
	Game.last_crime = -100.0
	Input.action_press("w2")
	await _wait(0.1)
	Input.action_release("w2")
	await _wait(0.4)
	var c2 = p.vehicle
	print("[r12] resprayed: a new car=%s, paint %s, stolen=%s, mine=%s, -$%d, stars %d (were 2)" % [c2 != car and c2 != null, c2.paint if c2 else null, c2.get_meta("stolen", false) if c2 else null, c2.get_meta("owner", -1) == est.me() if c2 else false, m0 - Game.money, Game.stars()])
	await _wait(0.4)
	await _look("121_respray", spot + Vector3(-5.0, 2.5, -6.0), spot + Vector3(0, 0.6, 0))
	# Put it away, then take it out again
	Input.action_press("w1")
	await _wait(0.1)
	Input.action_release("w1")
	await _wait(0.4)
	print("[r12] put away: on foot=%s, garage %s" % [p.vehicle == null, est.garage.map(func(r): return r.name)])
	print("[r12] on foot outside: hint '%s'" % p.hint())
	# Busted: everything else goes, the garage stays
	p._police_hit_t = Game.now()
	p.die()
	await _wait(9.0)
	print("[r12] after a bust: garage %s" % [est.garage.map(func(r): return r.name)])
	p.global_position = spot + Vector3(0, 0, 3.0)
	await _wait(0.5)
	Input.action_press("w3")
	await _wait(0.1)
	Input.action_release("w3")
	await _wait(0.4)
	var out = null
	for v in get_tree().get_nodes_in_group("vehicle"):
		if v.global_position.distance_to(spot) < 2.0 and not v.wrecked:
			out = v
	print("[r12] taken out: %s at the kerb, paint %s, garage now %d" % [out.kind_name() if out else "nothing", out.paint if out else null, est.garage.size()])


func _street(name: String, p) -> void:
	if not shots:
		return
	var at: Vector3 = Game.city.intersection(Vector2i(5, 5)) + Vector3(-12.0, 0.3, 1.0)
	p.global_position = at
	p.model.rotation.y = -PI / 2
	Game.cam_rig.yaw = -PI / 2
	Game.cam_rig.pitch = -0.08
	await _wait(1.0)
	await _shot(name)


func _count_style(s: int) -> int:
	var n := 0
	for v in get_tree().get_nodes_in_group("vehicle"):
		if v.has_method("is_car") and v.style == s:
			n += 1
	return n


func _newest(s: int) -> Node3D:
	var best: Node3D = null
	for v in get_tree().get_nodes_in_group("vehicle"):
		if v.has_method("is_car") and v.style == s:
			best = v
	return best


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
