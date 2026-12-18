extends Node
## Automated test of building physics, the fighter jet and the tank.
## Run:  godot --path . res://tests/military.tscn       (add --headless to skip rendering)
## Pass  -- shots  after the scene to also save screenshots to user://shots/

var main: Node
var shots := false


func _ready() -> void:
	shots = "shots" in OS.get_cmdline_user_args()
	main = load("res://main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
	var p = Game.player
	p.health = 100000.0
	var city = Game.city
	print("[mil] military spots=", city.military_spots.size(), " jets=", _count("is_jet"), " tanks=", _count("is_tank"))

	# ---------------------------------------------------------------- topple
	# Knock out the west half of a tall tower's ground floor: it should lean west and fall.
	var tower = null
	for b in city.buildings:
		if b.size_m.y >= 22 and b.size_m.x >= 8 and (tower == null or b.size_m.y > tower.size_m.y):
			tower = b
	print("[mil] tower size=", tower.size_m, " at ", tower.global_position)
	var base: Vector3 = tower.global_position
	p.global_position = base + Vector3(tower.size_m.x * 0.5, 0.2, tower.size_m.z + 90.0)
	await _wait(0.3)
	# Watch from a distance, up high
	Game.cam_rig.target = null
	Game.cam_rig.global_position = base + Vector3(-40, 55, 110)
	Game.cam_rig.look_at(base + Vector3(0, 22, 5))
	Game.hud.help_l.visible = false
	var half: float = tower.size_m.x * 0.5
	print("[mil] tower cells before=", _solid(tower), " parent=", tower.get_parent().name, " pos=", tower.position, " sx=", tower.sx)
	var y := 0.5
	while y < 3.0:
		var x := 0.5
		while x < half:
			var z := -0.5
			while z < tower.size_m.z + 1.0:
				tower.destroy_sphere(base + Vector3(x, y, z), 1.3)
				z += 1.5
			x += 1.5
		y += 1.5
	print("[mil] tower cells after=", _solid(tower))
	await _wait(0.2)
	var piece = null
	for c in city.get_children():
		if c is RigidBody3D and c.get("_tip_axis") != null and c._tip_axis != Vector3.ZERO:
			piece = c
			print("[mil]   piece size=", c.size, " at ", c.global_position.snapped(Vector3.ONE), " tip until=", int(rad_to_deg(c._tip_until)), " axis=", c._tip_axis.snapped(Vector3.ONE * 0.01), " mass=", int(c.mass))
	print("[mil] toppling piece: ", piece != null, " tower fallen flag=", tower.get("fallen"))
	if piece:
		var up0: Vector3 = piece.global_transform.basis.y
		for i in 16:
			await _wait(1.0)
			if not is_instance_valid(piece):
				break
			var tilt := rad_to_deg(piece.global_transform.basis.y.angle_to(up0))
			print("[mil]   t=%ds tilt=%d deg  centre=%s  speed=%.1f" % [i + 1, int(tilt), str(piece.global_position.snapped(Vector3.ONE)), piece.linear_velocity.length()])
			if i == 1:
				await _shot("m01_topple")
			if i == 4:
				await _shot("m02_topple")
			if i == 15:
				await _shot("m02b_topple")
	await _wait(1.0)

	Game.cam_rig.follow(p, 4.5, 1.6)
	if OS.get_cmdline_user_args().has("topple_only"):
		get_tree().quit()
		return
	# ---------------------------------------------------------------- jet
	var jet = _nearest("is_jet", city.military_spots[0][0])
	if shots:
		var bz: float = city.BASE_Z
		Game.cam_rig.target = null
		Game.cam_rig.global_position = Vector3(city.GATE_X + 60.0, 70.0, bz - 40.0)
		Game.cam_rig.look_at(Vector3(city.GATE_X - 40.0, 0, bz + 110.0))
		await _wait(0.5)
		await _shot("m00_airbase")
		var j2 = _nearest("is_jet", city.military_spots[1][0])
		Game.cam_rig.global_position = j2.global_position + Vector3(-11, 5, 13)
		Game.cam_rig.look_at(j2.global_position + Vector3(0, 1.5, 0))
		await _wait(0.3)
		await _shot("m00b_jet")
		var t2 = _nearest("is_tank", city.military_spots[3][0])
		Game.cam_rig.global_position = t2.global_position + Vector3(9, 4, -9)
		Game.cam_rig.look_at(t2.global_position + Vector3(0, 1.2, 0))
		await _wait(0.3)
		await _shot("m00c_tank")
		Game.cam_rig.follow(p, 4.5, 1.6)
	p.global_position = jet.global_position + jet.global_transform.basis.x * 5.0 + Vector3(0, 0.3, 0)
	await _wait(0.3)
	p._try_enter()
	print("[mil] in jet: ", p.vehicle == jet, " stars=", Game.stars())
	await _shot("m03_jet_parked")
	Input.action_press("throttle_up")
	var t := 0.0
	var dist0: Vector3 = jet.global_position
	while jet.speed < jet.fly_v and t < 30.0:
		await _wait(0.25)
		t += 0.25
	print("[mil] jet rotate speed after %.1fs (%d km/h, %d m of runway) afterburner=%s" % [t, int(jet.speed * 3.6), int(jet.global_position.distance_to(dist0)), jet.afterburner])
	Input.action_press("forward")
	await _wait(1.2)
	Input.action_release("forward")
	await _wait(5.0)
	await _shot("m04_jet_flying")
	print("[mil] jet alt=%d speed=%d km/h wrecked=%s gear shown=%s" % [int(jet.global_position.y), int(jet.speed * 3.6), jet.wrecked, jet.gear[0].visible])
	Input.action_press("right")
	await _wait(0.5)
	Input.action_release("right")
	await _wait(1.5)
	print("[mil] jet bank=", snappedf(jet.global_transform.basis.x.y, 0.01), " heading change ok=", absf(jet.global_rotation.y - (-PI / 2)) > 0.05)
	Input.action_press("shoot")
	await _wait(0.5)
	Input.action_release("shoot")
	Input.action_press("aim")
	await _wait(0.1)
	Input.action_release("aim")
	await _wait(0.5)
	await _wait(8.0)
	print("[mil] jet top speed so far=%d km/h alt=%d" % [int(jet.speed * 3.6), int(jet.global_position.y)])
	Input.action_release("throttle_up")
	p.exit_vehicle()
	await _wait(0.3)
	print("[mil] ejected: parachute=", p.parachute, " player above jet=", p.global_position.y > jet.global_position.y + 3.0)
	await _wait(1.0)
	p.parachute = false
	Game.clear_heat()

	# ---------------------------------------------------------------- tank
	var tank = _nearest("is_tank", city.military_spots[2][0])
	p.global_position = tank.global_position + Vector3(3.0, 0.3, 0)
	await _wait(0.3)
	p._try_enter()
	print("[mil] in tank: ", p.vehicle == tank, " stars=", Game.stars())
	await _shot("m05_tank")
	Input.action_press("forward")
	await _wait(4.0)
	print("[mil] tank speed after 4s=%d km/h" % int(tank.speed * 3.6))
	Input.action_release("forward")
	Input.action_press("left")
	var yaw0: float = tank.global_rotation.y
	await _wait(2.0)
	Input.action_release("left")
	print("[mil] tank turned on the spot by %d deg" % int(rad_to_deg(absf(wrapf(tank.global_rotation.y - yaw0, -PI, PI)))))
	# Drive into a hangar from the south
	var hangar = null
	for b in city.buildings:
		if Vector3(b.size_m) == Vector3(32, 11, 26) and (hangar == null or b.global_position.distance_to(tank.global_position) < hangar.global_position.distance_to(tank.global_position)):
			hangar = b
	tank.global_position = hangar.global_position + Vector3(16.0, 0.1, 26.0 + 12.0)
	tank.rotation = Vector3.ZERO
	tank.speed = 0.0
	var before := _solid(hangar)
	Game.cam_rig.yaw = 0.0
	Game.cam_rig.pitch = -0.05
	await _wait(0.3)
	Input.action_press("forward")
	await _wait(5.0)
	Input.action_release("forward")
	var after_drive := _solid(hangar)
	print("[mil] tank drove through the hangar wall: cells %d -> %d  tank z moved %.1f m into it" % [before, after_drive, (hangar.global_position.z + 26.0) - tank.global_position.z])
	await _shot("m06_tank_smash")
	# Back out, turn the turret and fire at the hangar
	tank.global_position = hangar.global_position + Vector3(16.0, 0.1, 26.0 + 40.0)
	tank.speed = 0.0
	Game.cam_rig.yaw = 0.0
	Game.cam_rig.pitch = 0.05
	await _wait(2.5)
	var before_fire := _solid(hangar)
	print("[mil] turret yaw=%.2f gun pitch=%.2f reload=%.1f" % [tank.turret_yaw, tank.gun_pitch, tank.reload])
	Input.action_press("shoot")
	await _wait(0.1)
	Input.action_release("shoot")
	await _wait(0.2)
	await _shot("m07_tank_fire")
	await _wait(1.0)
	print("[mil] tank shell: cells %d -> %d  reload now %.1f" % [before_fire, _solid(hangar), tank.reload])
	# Destroy it
	tank.take_damage(2000.0, null)
	await _wait(0.5)
	print("[mil] tank wrecked=", tank.wrecked, " player dead=", p.dead)
	print("[mil] DONE")
	get_tree().quit()


func _count(m: String) -> int:
	return get_tree().get_nodes_in_group("vehicle").filter(func(v): return v.has_method(m)).size()


func _nearest(m: String, at: Vector3) -> Node3D:
	var best: Node3D = null
	for v in get_tree().get_nodes_in_group("vehicle"):
		if v.has_method(m) and (best == null or v.global_position.distance_to(at) < best.global_position.distance_to(at)):
			best = v
	return best


func _solid(b: Node) -> int:
	var n := 0
	for c in b.ccount:
		n += c
	return n


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _shot(name: String) -> void:
	if not shots:
		return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("user://shots")
	get_viewport().get_texture().get_image().save_png("user://shots/%s.png" % name)
