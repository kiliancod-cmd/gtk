extends Node
## Automated smoke test: drives the game through its main features.
## Run:  godot --path . res://tests/smoke.tscn          (add --headless to skip rendering)
## Pass  -- shots  after the scene to also save screenshots to user://shots/

var main: Node
var shots := false


func _ready() -> void:
	shots = "shots" in OS.get_cmdline_user_args()
	main = load("res://main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
	var p = Game.player
	await _shot("01_start")
	print("[test] buildings=", Game.city.buildings.size(), " npcs=", get_tree().get_nodes_in_group("npc").size(), " vehicles=", get_tree().get_nodes_in_group("vehicle").size())

	# Convicts start with their fists: give them the three robber guns
	for id in ["glock", "sawnoff", "rocket"]:
		p.add_weapon(id, 40)
	# Shoot at a building with each weapon
	Game.cam_rig.pitch = -0.05
	for wi in range(1, 4):
		p.wi = wi
		for i in 4:
			p.cooldown = 0
			p._shoot(p.weapon())
			await _wait(0.1)
	await _wait(1.0)
	print("[test] after shooting: heat=", Game.heat, " money=", Game.money)

	# Big explosion at the base of a tall building -> collapse
	var tallest = Game.city.buildings[0]
	for b in Game.city.buildings:
		if b.size_m.y > tallest.size_m.y:
			tallest = b
	p.global_position = tallest.global_position + Vector3(tallest.size_m.x * 0.5, 0.2, -70)
	Game.cam_rig.yaw = PI
	Game.cam_rig.pitch = 0.05
	await _wait(0.5)
	var x := 0.5
	while x < tallest.size_m.x:
		var z := 0.5
		while z < tallest.size_m.z:
			Game.explode(tallest.global_position + Vector3(x, 1.0, z), 3.5, 0.0, p)
			z += 3.0
		x += 3.0
	p.health = 100
	await _wait(0.6)
	await _shot("02_collapse")
	await _wait(1.5)
	await _shot("02b_collapse")
	await _wait(2.0)
	await _shot("02c_collapse")
	print("[test] falling pieces: ", Game.city.get_children().filter(func(c): return c is RigidBody3D).size(), " tallest building solid voxels left in bottom layer: ", tallest.ccount.slice(0, tallest.cw * tallest.cd).count(8))
	await _wait(2.0)

	# Wanted level -> police
	Game.crime(3.2, "test crime")
	await _wait(6.0)
	print("[test] stars=", Game.stars(), " police cars=", get_tree().get_nodes_in_group("police_car").size(), " cops=", get_tree().get_nodes_in_group("cop").size())
	await _shot("03_police")
	Game.clear_heat()
	p.health = 100

	# Drive a car
	# (the one furthest from the collapsed tower, so nothing falls on it)
	var car = null
	for v in get_tree().get_nodes_in_group("vehicle"):
		if v.has_method("is_car") and not v.wrecked and v.sports and v.driver == "none":
			if car == null or v.global_position.distance_to(tallest.global_position) > car.global_position.distance_to(tallest.global_position):
				car = v
	p.global_position = car.global_position + Vector3(2.5, 0.2, 0)
	await _wait(0.2)
	p._try_enter()
	print("[test] in car: ", p.vehicle != null)
	Input.action_press("forward")
	Input.action_press("left")
	await _wait(3.0)
	await _shot("04_driving")
	print("[test] ", car.kind_name(), " driver=", car.driver, " player dead=", p.dead, " wrecked=", car.wrecked, " speed=", car.speed, " pos=", car.global_position, " gear=", car.gear, " rpm=", int(car.rpm), " engine paused=", car.engine_lo.stream_paused)
	Input.action_release("left")
	Input.action_release("forward")
	p.exit_vehicle()
	await _wait(0.5)

	# Hold up a shop clerk at gunpoint
	Game.clear_heat()
	var store = get_tree().get_nodes_in_group("store")[0]
	p.global_position = store.global_position + Vector3(0, 0.2, -store.d / 2 + 1.0)
	Game.cam_rig.yaw = PI
	Game.cam_rig.pitch = -0.1
	await _wait(1.0)
	print("[test] in store=", store.player_in, " clerk ok=", store._clerk_ok(), " hint=", p.hint())
	await _shot("06_shop")
	var before: int = Game.money
	Input.action_press("aim")
	await _wait(2.2)
	await _shot("07_holdup")
	print("[test] store state=", store.state, " heat=", Game.heat)
	await _wait(5.0)
	Input.action_release("aim")
	await _wait(0.5)
	print("[test] holdup money: ", before, " -> ", Game.money, " state=", store.state, " clerk=", store.clerk.state)

	# Rob a person
	var npc = null
	for n in get_tree().get_nodes_in_group("npc"):
		if not n.dead and not n.is_cop and n.role == "ped":
			npc = n
			break
	npc.rob(p)
	await _wait(2.5)
	print("[test] after mugging money=", Game.money, " npc state=", npc.state)

	# Fly the plane
	Game.clear_heat()
	var plane = null
	for v in get_tree().get_nodes_in_group("vehicle"):
		if v.has_method("is_plane") and not v.has_method("is_jet"):
			plane = v
			break
	p.global_position = plane.global_position + Vector3(4, 0.3, 0)
	await _wait(0.3)
	p._try_enter()
	print("[test] in plane: ", p.vehicle == plane)
	Input.action_press("throttle_up")
	var t0 := 0.0
	while plane.speed < plane.FLY and t0 < 20.0:
		await _wait(0.25)
		t0 += 0.25
	print("[test] plane take-off speed reached after %.1fs (%d km/h)" % [t0, int(plane.speed * 3.6)])
	Input.action_press("forward")
	await _wait(1.5)
	Input.action_release("forward")
	await _wait(3.0)
	Input.action_press("right")
	await _wait(0.6)
	Input.action_release("right")
	var bank_after_turn: float = plane.global_transform.basis.x.y
	await _wait(2.0)
	print("[test] plane bank while turning=", bank_after_turn, " after letting go=", plane.global_transform.basis.x.y)
	Input.action_press("throttle_down")
	await _wait(0.5)
	Input.action_release("throttle_down")
	print("[test] throttle after Ctrl=", plane.throttle)
	await _wait(3.0)
	await _shot("05_flying")
	print("[test] plane speed=", plane.speed, " alt=", plane.global_position.y, " wrecked=", plane.wrecked)
	Input.action_press("shoot")
	await _wait(1.0)
	Input.action_release("shoot")
	# Bail out mid-air
	p.exit_vehicle()
	Input.action_release("throttle_up")
	await _wait(2.0)
	print("[test] parachute=", p.parachute, " player y=", p.global_position.y)
	await _wait(6.0)
	print("[test] plane wrecked=", plane.wrecked if is_instance_valid(plane) else "freed")

	# Death and respawn
	p.take_damage(500, null)
	await _wait(5.0)
	print("[test] respawned dead=", p.dead, " health=", p.health)
	print("[test] DONE")
	get_tree().quit()


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _shot(name: String) -> void:
	if not shots:
		return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("user://shots")
	get_viewport().get_texture().get_image().save_png("user://shots/%s.png" % name)
