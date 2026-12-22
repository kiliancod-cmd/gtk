extends Node3D
## Builds the world and keeps it populated: pedestrians, traffic,
## planes at the airfield, cars for sale, soldiers at the air base gate, and
## police that respond to your wanted level. The story rules live in story.gd.

const City = preload("res://scripts/city.gd")
const Player = preload("res://scripts/player.gd")
const CamRig = preload("res://scripts/camera_rig.gd")
const Hud = preload("res://scripts/hud.gd")
const NPC = preload("res://scripts/npc.gd")
const Car = preload("res://scripts/car.gd")
const Airplane = preload("res://scripts/plane.gd")
const Jet = preload("res://scripts/jet.gd")
const Tank = preload("res://scripts/tank.gd")
const Heli = preload("res://scripts/heli.gd")
const CarModel = preload("res://scripts/car_model.gd")
const SkyCycle = preload("res://scripts/sky.gd")
const Story = preload("res://scripts/story.gd")
const PLANE_PRICE := 25000

const PEDS := 45
const TRAFFIC := 18
const POLICE_BY_STARS := [0, 1, 2, 3, 5, 7]

var city: Node3D
var player: CharacterBody3D
var tick := 0.0
var police_tick := 0.0


func _ready() -> void:
	Game.world = self
	Game.money = 0
	Game.heat = 0.0
	Game.armour = 0.0
	Game.lockpick = false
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
	var lobby: bool = Net.active and Net.phase == "lobby"
	player.global_position = Player.lobby_point() if lobby else Player.spawn_point()
	Game.player = player
	rig.follow(player, 4.5, 1.6)
	rig.yaw = 0.0 if lobby else PI

	var hud := Hud.new()
	add_child(hud)
	Game.hud = hud
	var story := Story.new()
	add_child(story)
	Game.story = story

	# Police cruisers parked at the station, one for each cop
	# (convicts start with nothing: they have to steal or buy a ride)
	for k in Net.TEAM_SIZE:
		var spot: Array = city.cop_spots[k]
		var cruiser := _spawn_car(spot[0], "none", true)
		cruiser.rotation.y = spot[1]
		_net_register(cruiser, "start%d" % (Net.TEAM_SIZE + k))
	# Cubeburg Motors: cars with price tags
	for i in city.dealer_spots.size():
		_net_register(_spawn_for_sale(city.dealer_spots[i]), "deal%d" % i)
	# A few more sports cars parked along the curbs around town
	var k := 0
	for spot in [Vector2i(2, 3), Vector2i(9, 2), Vector2i(4, 9), Vector2i(10, 8), Vector2i(7, 11)]:
		var p: Vector3 = city.intersection(spot) + Vector3(-5.0, 0.3, 12.0)   # tight against the curb, clear of the lane
		_net_register(_spawn_car(p, "none", false, true, Car.SPORTS_COLORS[(k * 3 + 1) % Car.SPORTS_COLORS.size()], (k + 1) % 2), "park%d" % k)
		k += 1
	# The hypercar at Hilltop Ranch, out in the country
	var hc := _spawn_car(city.ranch_car[0], "none", false, true, Color(0.45, 0.85, 0.1), Car.Model.HYPER)
	hc.rotation.y = city.ranch_car[1]
	_net_register(hc, "ranch0")
	# And some everyday cars at the curbs, both sides of the street (the same
	# ones for every player online: fixed colours and models)
	var everyday := [[Vector2i(1, 4), 1], [Vector2i(3, 1), -1], [Vector2i(5, 4), 1], [Vector2i(6, 9), -1],
		[Vector2i(8, 5), 1], [Vector2i(11, 3), -1], [Vector2i(2, 11), 1], [Vector2i(9, 10), -1]]
	for e in everyday:
		var side: int = e[1]
		var p: Vector3 = city.intersection(e[0]) + Vector3(-5.0 * side, 0.3, 14.0 * side)
		var c := _spawn_car(p, "none", false, false, Car.COLORS[(k * 7) % Car.COLORS.size()], k % Car.Model.STYLES)
		c.rotation.y = PI if side > 0 else 0.0     # facing the way the traffic goes on that side
		_net_register(c, "park%d" % k)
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
		_net_register(_price(_spawn_plane(city.plane_spots[i], i), PLANE_PRICE), "plane%d" % i)
	var counts := {"jet": 0, "tank": 0}
	for i in city.military_spots.size():
		var s: Array = city.military_spots[i]
		_net_register(_spawn_military(s, counts[s[2]]), "%s%d" % [s[2], counts[s[2]]])
		counts[s[2]] += 1
	for s in city.soldier_posts:
		_spawn_soldier(s)
	for s in city.dealer_posts:
		_spawn_dealer(s)
	# Rusty himself, at his workbench
	var rusty := NPC.new()
	rusty.role = "clerk"
	rusty.position = city.chop_guy[0]
	add_child(rusty)
	rusty.model.rotation.y = city.chop_guy[1]
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Game.say("Welcome to Cubeburg")
	if Net.team_switched:
		Game.say("Your team was full, so you joined the %s." % Net.TEAM_NAMES[Net.my_team].to_lower())
	if lobby:
		Game.say("This is the waiting room. Walk to the red side to be a convict, the blue side to be a cop.")
	if Net.active:
		Net.world_built()
	if not lobby:
		story.begin()
	if Net.active:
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
		if parts.size() > 1:
			v.set_type(int(parts[1]))
	elif parts[0] == "jet":
		v = Jet.new()
		v.paint = paint
	elif parts[0] == "tank":
		v = Tank.new()
	elif parts[0] == "heli":
		v = Heli.new()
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
	sun.shadow_enabled = Game.opt("shadows")
	Game.sun = sun
	# Two shadow cascades instead of four: half the shadow drawing, looks the same
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1 = 0.25
	sun.directional_shadow_max_distance = 130.0
	sun.directional_shadow_blend_splits = true
	add_child(sun)
	# Day and night, rain (sky.gd)
	var sc := SkyCycle.new()
	add_child(sc)
	sc.setup(env, sun)
	Game.sky = sc


func _unhandled_input(e: InputEvent) -> void:
	# Esc opens the game menu (pause_menu.gd); a click grabs the mouse again
	if e is InputEventMouseButton and e.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED \
			and not (Game.hud and Game.hud.menu_open()):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# ---------------------------------------------------------------- spawning

## Where the action is: the player, or (in the waiting room) where they
## will start, so the city is busy by the time the game begins.
func _focus() -> Vector3:
	if player == null:
		return Vector3(160, 0, 160)
	if Game.story and not Game.story.started:
		return Player.spawn_point()
	return Game.player_body().global_position


func _random_corner_far(min_d: float, max_d: float) -> Vector3:
	var pp := _focus()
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


## The armoured cash van (heists.gd): out on its rounds, somewhere 120 to 260 m
## from where the robbers are, so they have to go and find it.
func spawn_cash_van(near: Vector3) -> Node3D:
	for tries in 60:
		var a := Vector2i(randi() % (city.lattice_n() / 2 + 1), randi() % (city.lattice_n() / 2 + 1))
		var p: Vector3 = city.intersection(a)
		var d := p.distance_to(Vector3(near.x, 0, near.z))
		if d < 120.0 or d > 260.0:
			continue
		var busy := false
		for v in get_tree().get_nodes_in_group("vehicle"):
			if v.global_position.distance_to(p) < 12.0:
				busy = true
				break
		if busy:
			continue
		var c := _spawn_car(p + Vector3.UP * 0.3, "ai", false, false, Color(0.33, 0.38, 0.34), CarModel.CASH_VAN)
		var to: Vector3 = c.target - c.global_position
		c.rotation.y = atan2(-to.x, -to.z)
		c.set_meta("keep", true)
		return c
	return null


func _spawn_traffic(min_d: float, max_d: float, police := false) -> void:
	var pp := _focus()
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


## Something with a price tag over it: E buys it, F steals it.
func _price(v: Node3D, price: int) -> Node3D:
	v.set_meta("price", price)
	var tag := Label3D.new()
	tag.name = "PriceTag"
	tag.text = "FOR SALE\n$%s" % Game.hud._commas(price)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font_size = 64
	tag.pixel_size = 0.006
	tag.outline_size = 10
	tag.modulate = Color(0.55, 1.0, 0.55)
	tag.position.y = 4.2 if v.has_method("is_plane") else 2.6
	tag.visibility_range_end = 60.0
	v.add_child(tag)
	return v


func _spawn_for_sale(spot: Array) -> Node3D:
	var sports: bool = spot[2]
	var paint = Car.SPORTS_COLORS[spot[3] * 3 % Car.SPORTS_COLORS.size()] if sports else Car.COLORS[(spot[3] * 4 + 1) % Car.COLORS.size()]
	var c := _spawn_car(spot[0], "none", false, sports, paint, spot[3])
	c.rotation.y = spot[1]
	c.set_meta("keep", true)
	return _price(c, spot[4])


func _spawn_plane(spot: Array, scheme := -1) -> Node3D:
	var p := Airplane.new()
	p.scheme = scheme if scheme >= 0 else randi() % Airplane.SCHEMES.size()
	p.position = spot[0] + Vector3.UP * 0.05
	p.rotation.y = spot[1]
	add_child(p)
	return p


func _spawn_dealer(post: Array) -> void:
	var n := NPC.new()
	n.role = "dealer"
	n.home_yaw = post[1]
	n.position = post[0]
	add_child(n)


func _spawn_soldier(post: Array) -> void:
	var n := NPC.new()
	n.role = "soldier"
	n.home_yaw = post[1]
	n.position = post[0]
	add_child(n)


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
	var pp := _focus()
	var peds := 0
	for n in get_tree().get_nodes_in_group("npc"):
		if n.role == "clerk" or n.role == "suspect" or n.role == "soldier" or n.role == "dealer" or n.net_puppet:
			continue     # (copies of other players' officers: theirs to remove)
		var d: float = n.global_position.distance_to(pp)
		if n.net_key != "":
			d = minf(d, Net.nearest_other(n.global_position)[1])   # one of ours someone else can see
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
		if v == player.vehicle:
			continue
		if v.net_key != "" and Net.active:
			if v.net_puppet:
				if v.get("net_ai_drv") == "ai" and d < 180.0:
					cars += 1     # someone else's traffic, around us
			elif v.has_meta("ai_shared") and v.has_method("is_car") and v.net_owner == Net.my_id():
				# Our traffic and police: gone once nobody's near, handed over
				# when it has driven off towards another player
				var other: Array = Net.nearest_other(v.global_position)
				if d > 180.0 and other[1] > 180.0 and (v.driver == "ai" or v.driver == "none" or v.wrecked):
					v.queue_free()
				elif d > 150.0 and other[1] < Net.HAND_OVER and not v.wrecked and (v.driver == "ai" or v.driver == "none"):
					Net.give(v, other[0])
				elif v.driver == "ai" and d < 180.0:
					cars += 1
			continue
		if v.net_key != "" or v.has_meta("keep"):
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
			_price(_spawn_plane(s), PLANE_PRICE)
	# ... and new cars on the dealer's lot
	for s in city.dealer_spots:
		var spot: Vector3 = s[0]
		if pp.distance_to(spot) < 60.0:
			continue
		var taken := false
		for v in get_tree().get_nodes_in_group("vehicle"):
			if v.global_position.distance_to(spot) < 3.5:
				taken = true
		if not taken:
			_spawn_for_sale(s)
	# ... and soldiers back at their posts
	var gate := Vector3(city.GATE_X, 0, city.BASE_Z)
	if pp.distance_to(gate) > 120.0:
		for s in city.soldier_posts:
			var manned := false
			for n in get_tree().get_nodes_in_group("soldier"):
				if not n.dead and n.home.distance_to(s[0]) < 1.0:
					manned = true
			if not manned:
				_spawn_soldier(s)
	# ... and a dealer back on each corner, once nobody is looking
	for s in city.dealer_posts:
		if pp.distance_to(s[0]) < 100.0:
			continue
		var there := false
		for n in get_tree().get_nodes_in_group("dealer"):
			if not n.dead and n.home.distance_to(s[0]) < 1.0:
				there = true
		if not there:
			for n in get_tree().get_nodes_in_group("dealer"):
				if n.dead and n.home.distance_to(s[0]) < 1.0:
					n.queue_free()
			_spawn_dealer(s)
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
	if s == 0 or player.dead or not Game.story.started:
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
