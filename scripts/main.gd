extends Node3D
## Builds the world and keeps it populated: pedestrians, traffic,
## planes at the airfield, and police that respond to your wanted level.

const City = preload("res://scripts/city.gd")
const Player = preload("res://scripts/player.gd")
const CamRig = preload("res://scripts/camera_rig.gd")
const Hud = preload("res://scripts/hud.gd")
const NPC = preload("res://scripts/npc.gd")
const Car = preload("res://scripts/car.gd")
const Airplane = preload("res://scripts/plane.gd")
const Jet = preload("res://scripts/jet.gd")
const Tank = preload("res://scripts/tank.gd")

const PEDS := 45
const TRAFFIC := 18
const POLICE_BY_STARS := [0, 1, 2, 3, 5, 7]

var city: Node3D
var player: CharacterBody3D
var tick := 0.0
var police_tick := 0.0


func _ready() -> void:
	Game.world = self
	_environment()
	city = City.new()
	add_child(city)
	city.generate(20261218)
	Game.city = city

	var rig := CamRig.new()
	add_child(rig)
	Game.cam_rig = rig

	player = Player.new()
	add_child(player)
	player.global_position = Player.spawn_point()
	Game.player = player
	rig.follow(player, 4.5, 1.6)
	rig.yaw = PI

	var hud := Hud.new()
	add_child(hud)
	Game.hud = hud

	# A car waiting right next to you (online: one for each player, in a row):
	# sports cars for the robbers, police cruisers for the cops
	var slots: Array = range(Net.MAX_PLAYERS) if Net.active else [0 if Net.my_team == "robber" else Net.TEAM_SIZE]
	for i in slots:
		var cop: bool = Net.team_of_slot(i) == "cop"
		var base: Vector3 = city.corner_pos(city.COP_SPAWN if cop else city.SPAWN) + Vector3(-4.5, 0.3, 4)
		var k: int = i % Net.TEAM_SIZE
		var start_car: Node3D
		if cop:
			start_car = _spawn_car(base + Vector3(-6.5 * k, 0, 0), "none", true)
		else:
			start_car = _spawn_car(base + Vector3(-6.5 * k, 0, 0), "none", false, true, Car.SPORTS_COLORS[k * 2 % Car.SPORTS_COLORS.size()], k % 2)
		start_car.rotation.y = PI / 2
		_net_register(start_car, "start%d" % i)
	# A few more sports cars parked along the curbs around town
	var k := 0
	for spot in [Vector2i(2, 3), Vector2i(9, 2), Vector2i(4, 9), Vector2i(10, 8), Vector2i(7, 11)]:
		var p: Vector3 = city.intersection(spot) + Vector3(-4.5, 0.3, 12.0)
		_net_register(_spawn_car(p, "none", false, true, Car.SPORTS_COLORS[(k * 3 + 1) % Car.SPORTS_COLORS.size()], (k + 1) % 2), "park%d" % k)
		k += 1
	for i in PEDS:
		_spawn_ped(_random_corner_far(0.0, 140.0))
	for i in TRAFFIC:
		_spawn_traffic(0.0, 150.0)
	for i in 2:
		_spawn_traffic(0.0, 150.0, true)
	for i in 3:
		var c := NPC.new()
		c.is_cop = true
		c.position = _random_corner_far(30.0, 120.0)
		add_child(c)
	for i in city.plane_spots.size():
		_net_register(_spawn_plane(city.plane_spots[i], i), "plane%d" % i)
	var counts := {"jet": 0, "tank": 0}
	for i in city.military_spots.size():
		var s: Array = city.military_spots[i]
		_net_register(_spawn_military(s, counts[s[2]]), "%s%d" % [s[2], counts[s[2]]])
		counts[s[2]] += 1
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Game.say("Welcome to Cubeburg")
	if Net.my_team == "cop":
		Game.say("You're a cop. Bust the robbers: take them out and their cash is yours.")
	elif Net.active:
		Game.say("You're a robber. Rob, steal, and stay away from the cops.")
	if Net.team_switched:
		Game.say("Your team was full, so you joined the %s." % Net.TEAM_NAMES[Net.my_team].to_lower())
	Game.say("Your %s is right behind you. Press F to get in." % ("cruiser" if Net.my_team == "cop" else "car"))
	Game.say("The airfield is east of the city, the air base (jets and tanks) south.")
	if Net.active:
		Net.world_built()
		if Net.is_host:
			var addr: Dictionary = Net.my_addresses()
			if addr.tailscale.size() > 0:
				Game.say("Hosting online. Friends join with %s" % addr.tailscale[0])
			elif addr.lan.size() > 0:
				Game.say("Hosting online. No Tailscale found; on your Wi-Fi friends join with %s" % addr.lan[0])
		else:
			Game.say("You are %s, in %s" % [Net.SLOT_NAMES[Net.my_slot], "a game with " + Net.player_names()])


func _net_register(v: Node3D, key: String) -> void:
	v.set_meta("keep", true)     # placed cars and planes stay where they are
	if Net.active:
		Net.register(v, key)


## A vehicle another player has, which this computer had not seen yet.
func net_spawn_vehicle(kind: String, paint: Color, xf: Transform3D) -> Node3D:
	var v: Node3D
	var parts := kind.split(":")
	if parts[0] == "plane":
		v = Airplane.new()
		v.paint = paint
	elif parts[0] == "jet":
		v = Jet.new()
		v.paint = paint
	elif parts[0] == "tank":
		v = Tank.new()
	else:
		var c := Car.new()
		c.police = parts[0] == "police"
		c.sports = parts[0] == "sports"
		c.paint = paint
		if parts.size() > 1:
			c.style = int(parts[1])
		v = c
	v.transform = xf
	add_child(v)
	return v


func _environment() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.32, 0.55, 0.9)
	sm.sky_horizon_color = Color(0.75, 0.82, 0.92)
	sm.ground_horizon_color = Color(0.7, 0.75, 0.8)
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.66, 0.66, 0.68)
	env.ambient_light_energy = 0.85
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.75, 0.82, 0.92)
	env.fog_density = 0.0011
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.1
	env.adjustment_contrast = 1.08
	env.ssao_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-52), deg_to_rad(35), 0)
	sun.light_energy = 1.5
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.shadow_enabled = true
	# Two shadow cascades instead of four: half the shadow drawing, looks the same
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1 = 0.25
	sun.directional_shadow_max_distance = 130.0
	sun.directional_shadow_blend_splits = true
	add_child(sun)


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and e.physical_keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif e is InputEventMouseButton and e.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# ---------------------------------------------------------------- spawning

func _random_corner_far(min_d: float, max_d: float) -> Vector3:
	var pp := player.global_position if player else Vector3(160, 0, 160)
	for tries in 40:
		var c := Vector2i(randi() % city.lattice_n(), randi() % city.lattice_n())
		var p: Vector3 = city.corner_pos(c)
		var d := p.distance_to(Vector3(pp.x, 0, pp.z))
		if d >= min_d and d <= max_d:
			return p + Vector3(randf_range(-1, 1), 0.2, randf_range(-1, 1))
	return city.corner_pos(Vector2i(randi() % 16, randi() % 16)) + Vector3.UP * 0.2


func _spawn_ped(pos: Vector3) -> void:
	var n := NPC.new()
	n.position = pos
	add_child(n)


func _spawn_car(pos: Vector3, drv: String, police: bool, sports := false, paint = null, style := -1) -> Node3D:
	var c := Car.new()
	c.style = style
	c.police = police
	c.sports = sports and not police
	c.driver = drv
	if paint != null:
		c.paint = paint
	else:
		c.paint = Car.SPORTS_COLORS.pick_random() if c.sports else Car.COLORS.pick_random()
	c.position = pos
	add_child(c)
	return c


func _spawn_traffic(min_d: float, max_d: float, police := false) -> void:
	var pp := player.global_position
	for tries in 30:
		var a := Vector2i(randi() % (city.lattice_n() / 2 + 1), randi() % (city.lattice_n() / 2 + 1))
		var p: Vector3 = city.intersection(a)
		var d := p.distance_to(Vector3(pp.x, 0, pp.z))
		if d < min_d or d > max_d:
			continue
		var busy := false
		for v in get_tree().get_nodes_in_group("vehicle"):
			if v.global_position.distance_to(p) < 12.0:
				busy = true
				break
		if busy:
			continue
		var c := _spawn_car(p + Vector3.UP * 0.3, "police" if police and Game.stars() > 0 else "ai", police, randf() < 0.15)
		var to: Vector3 = c.target - c.global_position
		c.rotation.y = atan2(-to.x, -to.z)
		return


func _spawn_plane(spot: Array, scheme := -1) -> Node3D:
	var p := Airplane.new()
	p.scheme = scheme if scheme >= 0 else randi() % Airplane.SCHEMES.size()
	p.position = spot[0] + Vector3.UP * 0.05
	p.rotation.y = spot[1]
	add_child(p)
	return p


func _spawn_military(spot: Array, n := 0) -> Node3D:
	var v: Node3D
	if spot[2] == "jet":
		var j := Jet.new()
		j.scheme = n % Jet.JET_SCHEMES.size()
		v = j
	else:
		v = Tank.new()
	v.position = spot[0] + Vector3.UP * 0.05
	v.rotation.y = spot[1]
	add_child(v)
	return v


func _physics_process(delta: float) -> void:
	tick -= delta
	police_tick -= delta
	if tick <= 0.0:
		tick = 1.0
		_maintain()
	if police_tick <= 0.0:
		police_tick = 2.5
		_police()


func _maintain() -> void:
	var pp := player.global_position
	var peds := 0
	for n in get_tree().get_nodes_in_group("npc"):
		if n.role == "clerk":
			continue
		var d: float = n.global_position.distance_to(pp)
		if d > 150.0 and not (n.is_cop and n.state == "chase"):
			n.queue_free()
		elif not n.dead and not n.is_cop:
			peds += 1
	for i in mini(PEDS - peds, 4):
		_spawn_ped(_random_corner_far(45.0, 120.0))
	var cars := 0
	for v in get_tree().get_nodes_in_group("vehicle"):
		if v.has_method("is_plane") or v.has_method("is_tank"):
			continue
		var d: float = v.global_position.distance_to(pp)
		if v == player.vehicle or v.net_key != "" or v.has_meta("keep"):
			continue
		if d > 180.0 and (v.driver == "ai" or v.driver == "none" or v.wrecked):
			v.queue_free()
		elif v.driver == "ai":
			cars += 1
	for i in mini(TRAFFIC - cars, 2):
		_spawn_traffic(70.0, 150.0, randf() < 0.1)
	# Keep planes parked at the airfield
	for s in city.plane_spots:
		var spot: Vector3 = s[0]
		if pp.distance_to(spot) < 60.0:
			continue
		var taken := false
		for v in get_tree().get_nodes_in_group("vehicle"):
			if v.has_method("is_plane") and v.global_position.distance_to(spot) < 12.0:
				taken = true
		if not taken:
			_spawn_plane(s)
	# ... and the jets and tanks at the air base
	for s in city.military_spots:
		var spot: Vector3 = s[0]
		if pp.distance_to(spot) < 80.0:
			continue
		var taken := false
		for v in get_tree().get_nodes_in_group("vehicle"):
			if v.has_method("is_jet" if s[2] == "jet" else "is_tank") and v.global_position.distance_to(spot) < 10.0:
				taken = true
		if not taken:
			_spawn_military(s)


func _police() -> void:
	var s := Game.stars()
	if s == 0 or player.dead:
		return
	var pp := Game.player_body().global_position
	var units := 0
	for c in get_tree().get_nodes_in_group("police_car"):
		if not c.wrecked and c.driver == "police" and c.global_position.distance_to(pp) < 220.0:
			units += 1
	# Patrol cars nearby join the chase
	for c in get_tree().get_nodes_in_group("police_car"):
		if units >= POLICE_BY_STARS[s]:
			break
		if not c.wrecked and c.driver == "ai" and c.global_position.distance_to(pp) < 200.0:
			c.driver = "police"
			units += 1
	if units < POLICE_BY_STARS[s]:
		_spawn_traffic(60.0, 130.0, true)
