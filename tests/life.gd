extends Node
## Convict life, solo: locked cars, a cop who sees you picking one, the
## soldiers at the air base, the airfield fence, buying a property and its
## stash, the private hangar, and the plane's controls.
##   godot --path . res://tests/life.tscn        (add  -- shots  for screenshots 40_ ...)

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
	p.health = 100.0
	await _locks(p)
	await _arrest(p)
	await _soldiers(p)
	await _fence()
	await _property(p)
	await _furniture(p)
	await _plates(p)
	await _dealer(p)
	await _plane_shop(p)
	await _hangar(p)
	await _maps(p)
	print("[life] DONE")
	get_tree().quit()


## A parked car away from everyone, with no police around.
func _parked_car() -> Node3D:
	for c in get_tree().get_nodes_in_group("cop"):
		c.queue_free()
	for v in get_tree().get_nodes_in_group("police_car"):
		v.queue_free()
	await _wait(0.1)
	var v = Net.vehicles.get("park2")
	if v == null:
		for c in get_tree().get_nodes_in_group("vehicle"):
			if c.has_method("is_car") and c.driver == "none" and not c.police and not c.has_meta("price"):
				v = c
				break
	return v


func _locks(p) -> void:
	var st = Game.story
	var car = await _parked_car()
	if car.has_meta("unlocked"):
		car.remove_meta("unlocked")
	p.global_position = car.global_position + car.global_transform.basis.x * 2.4 + Vector3.UP * 0.2
	Game.cam_rig.yaw = car.rotation.y + PI / 2
	await _wait(0.3)
	print("[life] next to a parked car: '%s'" % p.hint())
	p._try_enter()
	print("[life] F: in the car=%s picking=%s need=%d" % [p.vehicle != null, not st.pick.is_empty(), st.pick.get("need", 0)])
	await _wait(0.4)
	await _shot("40_lockpick")
	# Miss on purpose a few times: sooner or later the alarm goes off
	var misses := 0
	while not st.pick.is_empty() and not st.pick.alarm and misses < 12:
		st.pick.pos = fmod(st.pick.zone + 0.5, 1.0)
		p._try_enter()
		misses += 1
	print("[life] %d misses: alarm=%s stars=%d hits=%d" % [misses, st.pick.get("alarm", false), Game.stars(), st.pick.get("hits", -1)])
	# Then do it properly
	var n := 0
	while not st.pick.is_empty() and n < 6:
		st.pick.pos = st.pick.zone
		p._try_enter()
		n += 1
	print("[life] picked it after %d good presses: in the car=%s" % [n, p.vehicle == car])
	p.exit_vehicle()
	await _wait(0.2)
	p._try_enter()
	print("[life] getting back in my stolen car: no lock=%s" % (p.vehicle == car))
	p.exit_vehicle()
	Game.clear_heat()
	for c in get_tree().get_nodes_in_group("cop"):
		c.calm_down()


func _arrest(p) -> void:
	var st = Game.story
	var car = await _parked_car()
	# A second car, still locked
	for v in get_tree().get_nodes_in_group("vehicle"):
		if v != car and v.has_method("is_car") and v.driver == "none" and not v.police and not v.has_meta("price") and not v.has_meta("unlocked") and not v.has_meta("taken"):
			car = v
			break
	p.global_position = car.global_position + car.global_transform.basis.x * 2.4 + Vector3.UP * 0.2
	Game.money = 700
	await _wait(0.2)
	# A cop on the corner, in plain sight
	var cop = load("res://scripts/npc.gd").new()
	cop.is_cop = true
	cop.position = p.global_position + Vector3(9, 0, 0)
	main.add_child(cop)
	await _wait(0.3)
	var sees: bool = st.police_see(car.global_position)
	p._try_enter()
	await _wait(0.8)
	print("[life] picking with a cop 9 m away: he sees=%s stars=%d cop state=%s" % [sees, Game.stars(), cop.state])
	var t := 0.0
	var fired := false
	var h0: float = p.health
	while p.global_position.distance_to(Game.city.PRISON_GATE) > 10.0 and t < 12.0:
		await _wait(0.25)
		t += 0.25
		if t == 1.0:
			await _shot("41_arrest")
	print("[life] stood still: arrested=%s after %.1fs, money=%d, shot at=%s" % [p.global_position.distance_to(Game.city.PRISON_GATE) < 10.0, t, Game.money, p.health < h0])
	if is_instance_valid(cop):
		cop.queue_free()   # (the city may already have cleared him away)
	# Running away works: a cop on foot is slower than a sprinting convict
	Game.heat = 1.5
	Game.last_crime = Game.now()
	var at: Vector3 = Game.city.corner_pos(Vector2i(8, 8)) + Vector3.UP * 0.2
	p.global_position = at
	cop = load("res://scripts/npc.gd").new()
	cop.is_cop = true
	cop.position = at + Vector3(4, 0, 0)
	main.add_child(cop)
	Game.cam_rig.yaw = PI / 2     # facing away from the cop (-x)
	Input.action_press("forward")
	Input.action_press("sprint")
	await _wait(3.0)
	Input.action_release("forward")
	Input.action_release("sprint")
	print("[life] ran for it: free=%s, cop %.1f m behind" % [p.global_position.distance_to(Game.city.PRISON_GATE) > 20.0, cop.global_position.distance_to(p.global_position)])
	cop.queue_free()
	Game.clear_heat()


func _soldiers(p) -> void:
	var st = Game.story
	var n := get_tree().get_nodes_in_group("soldier").size()
	var gate := Vector3(Game.city.GATE_X, 0, Game.city.BASE_Z)
	p.global_position = gate + Vector3(0, 0.2, -18.0)
	Game.cam_rig.yaw = PI
	Game.cam_rig.pitch = -0.08
	await _wait(0.6)
	await _shot("42_base_gate")
	p.health = 100.0
	p.global_position = gate + Vector3(0, 0.2, 12.0)
	await _wait(2.0)
	var early: float = p.health
	await _wait(4.5)
	print("[life] %d soldiers. In the base: health after 2 s %.0f (warned), after 6.5 s %.0f, hostile=%s stars=%d" % [n, early, p.health, st.base_hostile(), Game.stars()])
	await _shot("43_soldiers_firing")
	p.global_position = gate + Vector3(0, 0.2, -30.0)
	await _wait(1.0)
	print("[life] back out: hostile=%s" % st.base_hostile())
	p.health = 100.0
	Game.clear_heat()


func _fence() -> void:
	var fx: float = Game.city.AIR_FENCE_X
	var blocked := not Game.ray(Vector3(fx - 3, 1, 100), Vector3(fx + 3, 1, 100), [], Game.L_WORLD).is_empty()
	var open := Game.ray(Vector3(fx - 3, 1, Game.city.AIR_GATE_Z), Vector3(fx + 3, 1, Game.city.AIR_GATE_Z), [], Game.L_WORLD).is_empty()
	print("[life] airfield fence: blocks at z=100 %s, entrance open %s" % [blocked, open])
	var p = Game.player
	p.global_position = Vector3(fx - 22.0, 0.2, Game.city.AIR_GATE_Z - 6.0)
	Game.cam_rig.yaw = -PI / 2 - 0.25
	Game.cam_rig.pitch = -0.06
	await _wait(0.6)
	await _shot("44_airfield_entrance")


func _property(p) -> void:
	var es = Game.story.estate
	var pr: Dictionary = Game.city.properties[0]
	Game.money = 6000
	p.global_position = pr.door + Vector3(0, 0.2, -1.6)
	Game.cam_rig.yaw = 0.0
	Game.cam_rig.pitch = -0.1
	await _wait(0.3)
	print("[life] at the %s door: '%s'" % [pr.name, p.hint()])
	Game.story.interact()
	print("[life] E at the door: mine=%s (bought at the realtor's now)" % es.mine(0))
	# Cubeburg Realty
	var shop = null
	for s in get_tree().get_nodes_in_group("store"):
		if s.realty:
			shop = s
	p.global_position = shop.global_position + Vector3(0, 0.2, -1.0)
	Game.cam_rig.yaw = PI
	await _wait(0.4)
	print("[life] in %s: in_realty=%s hint='%s'" % [shop.store_name, es.in_realty(), p.hint()])
	print("[life] realtor menu: %s" % Game.story.panel().replace("\n", " | "))
	await _shot("45_realty")
	Game.story.menu_key(2)
	print("[life] 3 (the Villa, $45,000) with $%d: mine=%s" % [Game.money, es.mine(2)])
	Game.story.menu_key(0)
	print("[life] 1 (the Shack): mine=%s money=%d sign='%s'" % [es.mine(0), Game.money, pr.sign.text.replace("\n", " ")])
	p.global_position = pr.door + Vector3(0, 0.2, 4.0)
	Game.cam_rig.yaw = PI
	await _wait(0.3)
	print("[life] inside: hint='%s' menu=%s" % [p.hint(), Game.story.panel().get_slice("\n", 0)])
	# Lying low: the heat drops much faster in here
	Game.heat = 2.5
	Game.last_crime = Game.now() - 5.0
	await _wait(3.0)
	print("[life] hideout: heat 2.5 -> %.1f in 3 s" % Game.heat)
	Game.clear_heat()
	p.health = 50.0
	Game.story.menu_key(0)
	await _wait(2.0)
	print("[life] Green: health 50 -> %.0f, speed x%.2f" % [p.health, es.speed_mult()])
	Game.story.menu_key(1)
	print("[life] Rush: speed x%.2f" % es.speed_mult())
	Game.story.menu_key(3)
	await _wait(0.8)
	await _shot("46_rainbow")
	print("[life] Rainbow: jump x%.1f, screen effect on=%s" % [es.jump_mult(), es._fx_rect.visible])
	Game.story.menu_key(2)
	await _wait(0.3)
	print("[life] 4 doses in a row: dead=%s" % p.dead)
	await _wait(4.6)
	print("[life] woke up: near clinic=%s effects=%d" % [p.global_position.distance_to(Game.city.corner_pos(Game.city.CLINIC)) < 6.0, es.effects.size()])
	# Pictures of all three, outside and in
	for i in 3:
		var pi: Dictionary = Game.city.properties[i]
		var r: Rect2 = pi.rect
		p.global_position = Vector3(r.get_center().x, 0.2, r.get_center().y)
		await _wait(0.4)
		await _look("47_property_%d_out" % i, pi.door + Vector3(7.0, 6.0, -12.0), Vector3(r.get_center().x, 1.5, r.get_center().y))
		await _look("47_property_%d_in_a" % i, Vector3(r.position.x + 0.6, 2.6 if i < 1 else 3.4, r.position.y + 0.6), Vector3(r.end.x - 2.0, 0.6, r.end.y - 2.0))
		await _look("47_property_%d_in_b" % i, Vector3(r.end.x - 0.6, 2.6 if i < 1 else 3.4, r.end.y - 0.6), Vector3(r.position.x + 2.0, 0.6, r.position.y + 2.0))
	Game.clear_heat()


## The furniture: what you see from each front door, and sitting and lying
## down on the sofas, the beds and a bench in town.
func _furniture(p) -> void:
	var counts := []
	for i in 3:
		var r: Rect2 = Game.city.properties[i].rect.grow(0.5)
		var sit := 0
		var lie := 0
		for s in Game.city.seats:
			if r.has_point(Vector2(s.p.x, s.p.z)):
				if s.lie:
					lie += 1
				else:
					sit += 1
		counts.append("%s %d seats %d beds" % [Game.city.properties[i].name, sit, lie])
	var benches := 0
	for s in Game.city.seats:
		if not s.lie and s.h == 0.5:
			benches += 1
	print("[life] seats: %s, %d bench seats in town" % [", ".join(counts), benches])
	for i in [1, 2]:
		var door: Vector3 = Game.city.properties[i].door
		await _look("57_door_view_%d" % i, door + Vector3(0, 1.7, -1.2), door + Vector3(0, 1.0, 6.0))
	# Sit on each sofa seat in the villa's living room and the loft's: facing the right way?
	for i in [2, 1]:
		var r: Rect2 = Game.city.properties[i].rect
		var best := {}
		for s in Game.city.seats:
			if s.h == 0.56 and r.has_point(Vector2(s.p.x, s.p.z)) and absf(s.yaw) > 1.0:
				best = s
				break
		var f := Vector3(0, 0, -1).rotated(Vector3.UP, best.yaw)
		p.global_position = best.p + f * 0.95 + Vector3.UP * 0.1
		await _wait(0.5)
		var h: String = p.hint()
		p._interact()
		await _wait(0.3)
		print("[life] %s, the side sofa: hint '%s', sitting=%s pose=%s, facing %s" % [Game.city.properties[i].name, h, not p.rest.is_empty(), p.model.rest, "west" if f.x < -0.9 else ("east" if f.x > 0.9 else str(f))])
		await _look("58_sofa_%d" % i, best.p + f * 2.6 + Vector3(0.8, 1.7, 0), best.p + Vector3(0, 0.7, 0), false)
		Input.action_press("interact")
		await get_tree().physics_frame
		await get_tree().physics_frame
		Input.action_release("interact")
		await _wait(0.4)
		print("[life]   E: standing=%s, %.1f m in front of the seat" % [p.rest.is_empty(), Vector2(p.global_position.x - best.p.x, p.global_position.z - best.p.z).length()])
	# Lie down on the villa's bed
	var vr: Rect2 = Game.city.properties[2].rect
	for s in Game.city.seats:
		if s.lie and s.h == 0.8 and vr.has_point(Vector2(s.p.x, s.p.z)):
			p.global_position = s.p + Vector3(0, 0, -0.9) + Vector3.UP * 0.1
			await _wait(0.5)
			var h2: String = p.hint()
			p._interact()
			await _wait(0.3)
			print("[life] villa bed: hint '%s', pose=%s, model tipped %.2f" % [h2, p.model.rest, p.model.rotation.x])
			await _look("59_bed", s.p + Vector3(2.2, 2.2, 0.4), s.p + Vector3(0, 0.8, 1.0), false)
			p.take_damage(1.0, null)
			print("[life]   hurt: up again=%s" % p.rest.is_empty())
			break
	# A bench in town; a step forward gets you up
	for s in Game.city.seats:
		if not s.lie and s.h == 0.5 and absf(s.p.x) < 300.0 and s.p.z > 100.0:
			var f := Vector3(0, 0, -1).rotated(Vector3.UP, s.yaw)
			p.global_position = s.p + f * 0.9 + Vector3.UP * 0.2
			await _wait(0.5)
			p._interact()
			await _wait(0.3)
			print("[life] bench: sitting=%s at %s, net flag=%s" % [not p.rest.is_empty(), (s.p as Vector3).snapped(Vector3.ONE * 0.1), not p.rest.is_empty()])
			await _look("60_bench", s.p + f * 2.6 + Vector3(0.6, 1.6, 0), s.p + Vector3(0, 0.6, 0), false)
			Input.action_press("forward")
			await _wait(0.4)
			Input.action_release("forward")
			print("[life]   W: standing=%s" % p.rest.is_empty())
			break


## Driving a stolen car past the police: they need time to read the plate.
func _plates(p) -> void:
	var st = Game.story
	var car = await _parked_car()
	var at: Vector3 = Game.city.intersection(Vector2i(4, 6)) + Vector3(0, 0.5, 0)
	car.global_position = at
	car.rotation = Vector3.ZERO
	await _wait(0.3)
	car.set_meta("unlocked", true)
	p.global_position = car.global_position + Vector3(2.5, 0.3, 0)
	await _wait(0.3)
	p.enter_vehicle(car)
	await _wait(0.3)
	print("[life] stole a car: stolen=%s stars=%d" % [car.get_meta("stolen", false), Game.stars()])
	Game.clear_heat()
	await _wait(0.5)
	# A cop on the corner, 18 m away, in plain sight
	var cop = load("res://scripts/npc.gd").new()
	cop.is_cop = true
	cop.position = at + Vector3(0, 0, 18.0)
	main.add_child(cop)
	await _wait(1.5)
	print("[life] 1.5 s in front of a cop: checking=%.2f stars=%d" % [st.scan / st.SCAN_TIME, Game.stars()])
	await _shot("61_plate_check")
	cop.queue_free()
	await _wait(2.5)
	print("[life] cop gone before he finished: stars=%d, check back to %.2f" % [Game.stars(), st.scan])
	cop = load("res://scripts/npc.gd").new()
	cop.is_cop = true
	cop.position = at + Vector3(0, 0, 18.0)
	main.add_child(cop)
	var t := 0.0
	while Game.stars() == 0 and t < 6.0:
		await _wait(0.1)
		t += 0.1
	print("[life] cop stays: stars=%d after %.1f s, cop state=%s" % [Game.stars(), t, cop.state])
	cop.queue_free()
	Game.clear_heat()
	# A car you bought: nothing to see
	car.remove_meta("stolen")
	cop = load("res://scripts/npc.gd").new()
	cop.is_cop = true
	cop.position = at + Vector3(0, 0, 18.0)
	main.add_child(cop)
	await _wait(4.0)
	print("[life] own car in front of a cop for 4 s: stars=%d" % Game.stars())
	cop.queue_free()
	p.exit_vehicle()
	Game.clear_heat()
	await _wait(0.3)


## A street dealer: street prices, and a cop might be watching.
func _dealer(p) -> void:
	var es = Game.story.estate
	var d = null
	for n in get_tree().get_nodes_in_group("dealer"):
		d = n
		break
	print("[life] %d street dealers" % get_tree().get_nodes_in_group("dealer").size())
	p.global_position = d.global_position + Vector3(0, 0.2, 1.8)
	Game.cam_rig.yaw = 0.0
	Game.cam_rig.pitch = -0.15
	Game.money = 1000
	await _wait(0.5)
	print("[life] next to a dealer: '%s' menu: %s" % [p.hint(), Game.story.panel().get_slice("\n", 0)])
	await _shot("51_dealer")
	es.doses.clear()
	Game.story.menu_key(1)
	print("[life] bought Rush on the street: money 1000 -> %d (street price), rush=%s" % [Game.money, es.has("rush")])
	es.sober_up()
	es.doses.clear()


## Cubeburg Aviation: planes go on the apron behind the shop (no hangar yet).
func _plane_shop(p) -> void:
	var es = Game.story.estate
	var r: Rect2 = Game.city.PLANE_SHOP
	Game.money = 100000
	p.global_position = Vector3(r.get_center().x, 0.2, r.position.y - 14.0)
	Game.cam_rig.yaw = PI
	Game.cam_rig.pitch = -0.08
	await _wait(0.5)
	await _shot("52_plane_shop")
	p.global_position = Vector3(r.get_center().x, 0.2, r.position.y + 3.0)
	await _wait(0.4)
	print("[life] in the plane shop: '%s' menu: %s" % [p.hint(), Game.story.panel().replace("\n", " | ")])
	await _look("52_plane_shop_in", Vector3(r.position.x + 1.0, 3.5, r.position.y + 1.0), Vector3(r.end.x - 4.0, 1.0, r.end.y - 2.0))
	var n0 := _planes_near(r)
	Game.story.menu_key(0)
	Game.story.menu_key(2)
	Game.story.menu_key(1)
	await _wait(0.5)
	print("[life] bought a Trainer and a Sport, then a Tourer: money=%d, planes on the apron %d -> %d" % [Game.money, n0, _planes_near(r)])
	var mine = null
	for v in get_tree().get_nodes_in_group("vehicle"):
		if v.has_method("is_plane") and v.get_meta("owner", -1) == es.me() and v.global_position.z > r.end.y:
			mine = v
	print("[life] my %s on the apron: owner=%s, facing the runway=%s" % [mine.kind_name(), mine.get_meta("owner", -1), (-mine.global_transform.basis.z).x > 0.9])
	await _look("53_apron", Vector3(r.position.x - 6.0, 9.0, r.end.y + 2.0), Vector3(r.get_center().x + 2.0, 0.0, r.end.y + 16.0))


func _planes_near(r: Rect2) -> int:
	var n := 0
	for v in get_tree().get_nodes_in_group("vehicle"):
		if v.has_method("is_plane") and absf(v.global_position.x - r.get_center().x) < 20.0 and v.global_position.z > r.end.y and v.global_position.z < r.end.y + 35.0:
			n += 1
	return n


## The minimap's icons, the big map (M) and every key (F1).
func _maps(p) -> void:
	p.global_position = Game.city.corner_pos(Vector2i(10, 12)) + Vector3.UP * 0.2
	Game.cam_rig.yaw = 0.0
	await _wait(0.6)
	await _shot("54_minimap")
	Game.hud.toggle_map()
	await _wait(0.5)
	print("[life] M: big map shown=%s" % Game.hud.map_panel.visible)
	await _shot("55_big_map")
	Game.hud.toggle_keys()
	await _wait(0.3)
	print("[life] F1: keys shown=%s, map hidden=%s" % [Game.hud.keys_panel.visible, not Game.hud.map_panel.visible])
	await _shot("56_keys")
	Game.hud.toggle_keys()


## A picture from a free camera at 'from' looking at 'at'.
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


func _hangar(p) -> void:
	var es = Game.story.estate
	var r: Rect2 = Game.city.HANGAR_RECT
	Game.money = 100000
	p.global_position = Vector3(r.position.x - 14.0, 0.2, r.get_center().y + 6.0)
	Game.cam_rig.yaw = -PI / 2 + 0.3
	Game.cam_rig.pitch = -0.05
	await _wait(0.5)
	await _shot("48_hangar")
	p.global_position = Vector3(r.end.x - 4.0, 0.2, r.position.y + 5.0)
	await _wait(0.3)
	print("[life] in the hangar: hint='%s'" % p.hint())
	Game.story.menu_key(0)
	print("[life] rented a bay: hangar=%s money=%d; menu: %s" % [es.hangar, Game.money, Game.story.panel().replace("\n", " | ")])
	# The plane shop delivers to the bay
	var ps: Rect2 = Game.city.PLANE_SHOP
	p.global_position = Vector3(ps.get_center().x, 0.2, ps.position.y + 3.0)
	await _wait(0.3)
	Game.money = 200000
	Game.story.menu_key(1)
	Game.story.menu_key(2)
	Game.story.menu_key(0)
	print("[life] bought a Tourer, a Sport and a Trainer with a bay: bay=%s money=%d" % [es.bay, Game.money])
	p.global_position = Vector3(r.end.x - 4.0, 0.2, r.position.y + 5.0)
	await _wait(0.3)
	Game.story.menu_key(2)
	print("[life] 3 picks the next one: bay=%s" % [es.bay])
	Game.story.menu_key(0)
	await _wait(0.5)
	var plane: Node3D = null
	for v in get_tree().get_nodes_in_group("vehicle"):
		if v.has_method("is_plane") and Game.city.in_hangar(v.global_position):
			plane = v
	print("[life] rolled out: %s %s owner=%s, bay=%s" % [plane != null, plane.kind_name() if plane else "", plane.get_meta("owner", -1) if plane else -1, es.bay])
	Game.cam_rig.yaw = PI / 2
	await _wait(0.3)
	await _shot("49_hangar_inside")
	# Fly it a bit: S pulls the nose up now
	p.global_position = plane.global_position + Vector3(0, 0.2, 4.0)
	await _wait(0.2)
	p._try_enter()
	print("[life] in my plane: %s, heat=%.1f" % [p.vehicle == plane, Game.heat])
	plane.global_position = Vector3(555, 120, 200)
	plane.rotation = Vector3(0, PI, 0)
	plane.speed = 40.0
	plane.throttle = 1.0
	await _wait(0.3)
	var pitch0: float = plane.rotation.x
	Input.action_press("back")
	await _wait(0.8)
	Input.action_release("back")
	var pitch_s: float = plane.rotation.x
	Input.action_press("forward")
	await _wait(1.2)
	Input.action_release("forward")
	print("[life] plane: S pitch %.2f -> %.2f (up), then W -> %.2f (down)" % [pitch0, pitch_s, plane.rotation.x])
	var yaw0: float = Game.cam_rig.yaw
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var ev := InputEventMouseMotion.new()
	ev.relative = Vector2(300, 0)
	Game.cam_rig._unhandled_input(ev)
	await _wait(0.1)
	print("[life] mouse in the plane: camera turned %.2f rad (look %.2f), plane roll input %.2f" % [wrapf(Game.cam_rig.yaw - yaw0, -PI, PI), Game.cam_rig.look_yaw, plane._roll_in])
	await _shot("50_plane_look")
	# Back in the hangar and put away
	plane.rotation = Vector3(0, PI / 2, 0)
	plane.velocity = Vector3.ZERO
	plane.air_time = 0.0
	plane.last_vy = 0.0
	plane.speed = 0.0
	plane.throttle = 0.0
	plane.global_position = Vector3(r.position.x + 13.0, 0.1, r.get_center().y)
	await _wait(0.5)
	p.exit_vehicle()
	await _wait(0.3)
	print("[life] parked at %s in the hangar=%s wrecked=%s health=%.0f" % [plane.global_position.snapped(Vector3.ONE * 0.1), Game.city.in_hangar(plane.global_position), plane.wrecked, plane.health])
	p.global_position = Vector3(r.end.x - 4.0, 0.2, r.position.y + 5.0)
	await _wait(0.2)
	Game.story.menu_key(1)
	await _wait(0.2)
	print("[life] stored it: bay=%s plane gone=%s" % [es.bay, not is_instance_valid(plane) or plane.is_queued_for_deletion()])
	# Busted: the planes in the bay stay ours
	p._lose_everything()
	print("[life] after losing everything: hangar=%s bay=%s" % [es.hangar, es.bay])


func _shot(name: String) -> void:
	if not shots:
		return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("user://shots")
	get_viewport().get_texture().get_image().save_png("user://shots/%s.png" % name)


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
