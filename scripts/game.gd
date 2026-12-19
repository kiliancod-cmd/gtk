extends Node
## Global game state and shared helpers (autoloaded as "Game").

signal message(text: String)

const L_WORLD := 1
const L_CHAR := 2
const L_VEHICLE := 4
const L_DEBRIS := 8
const L_CORPSE := 16
const MASK_SHOT := L_WORLD | L_CHAR | L_VEHICLE | L_CORPSE

const Rocket = preload("res://scripts/rocket.gd")
const Pickup = preload("res://scripts/pickup.gd")

var money := 0
var armour := 0.0             # body armour soaks up damage before health
var lockpick := false         # quicker, quieter burglaries
var heat := 0.0
var last_crime := -100.0
var resist_t := -100.0        # when the player last fought the police (they stop trying to arrest and shoot)
var player: Node3D
var cam_rig: Node3D
var city: Node3D
var world: Node3D
var hud: CanvasLayer
var story: Node               # the convicts-and-cops rules (story.gd)
var debris_count := 0
var _mats := {}


# Player options (the in-game menu, Esc). Kept in settings.cfg, section "options".
const OPTIONS_FILE := "user://settings.cfg"
const OPTION_DEFAULTS := {"volume": 0.8, "sens": 1.0, "invert_y": false, "fov": 70.0,
	"fullscreen": false, "shadows": true, "show_fps": false}
var options := {}
var darkness := 0.0           # 0 by day, 1 in the middle of the night (see sky.gd)
var wet := 0.0                # 0 dry, 1 pouring with rain: the roads get slippery
var clock := 10.0             # time of day, hours (sky.gd moves it on)
var sky: Node                 # sky.gd
var sun: DirectionalLight3D   # main.gd sets it: the shadows option switches its shadows


func _ready() -> void:
	_setup_input()
	load_options()


func _exit_tree() -> void:
	load("res://scripts/car_model.gd").clear_protos()


func opt(key: String):
	return options.get(key, OPTION_DEFAULTS[key])


func load_options() -> void:
	var cf := ConfigFile.new()
	cf.load(OPTIONS_FILE)
	for k in OPTION_DEFAULTS:
		options[k] = cf.get_value("options", k, OPTION_DEFAULTS[k])
	apply_options()


## Set an option, use it right away and remember it (other sections of the
## file, like the player's name, are left alone).
func set_option(key: String, value) -> void:
	options[key] = value
	apply_options()
	var cf := ConfigFile.new()
	cf.load(OPTIONS_FILE)
	cf.set_value("options", key, value)
	cf.save(OPTIONS_FILE)


func apply_options() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(float(opt("volume")), 0.0001)))
	AudioServer.set_bus_mute(0, float(opt("volume")) <= 0.001)
	if DisplayServer.get_name() != "headless":
		var fs: bool = opt("fullscreen")
		var mode := DisplayServer.window_get_mode()
		var is_fs := mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
		if fs != is_fs:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fs else DisplayServer.WINDOW_MODE_WINDOWED)
	if sun and is_instance_valid(sun):
		sun.shadow_enabled = opt("shadows")
	if cam_rig and is_instance_valid(cam_rig):
		cam_rig.cam.fov = float(opt("fov"))


## Leaving the game for the start menu: forget the world that is about to go.
func forget_world() -> void:
	player = null
	cam_rig = null
	city = null
	world = null
	hud = null
	story = null
	sun = null
	heat = 0.0


func _setup_input() -> void:
	var keys := {
		"forward": [KEY_W], "back": [KEY_S], "left": [KEY_A], "right": [KEY_D],
		"jump": [KEY_SPACE], "handbrake": [KEY_SPACE], "sprint": [KEY_SHIFT],
		"interact": [KEY_E], "vehicle": [KEY_F],
		"w1": [KEY_1], "w2": [KEY_2], "w3": [KEY_3], "w4": [KEY_4], "w5": [KEY_5],
		"surrender": [KEY_X], "start_game": [KEY_ENTER, KEY_KP_ENTER],
		"pitch_up": [KEY_UP], "pitch_down": [KEY_DOWN],
		"throttle_up": [KEY_SHIFT], "throttle_down": [KEY_CTRL],
		"yaw_left": [KEY_Q], "yaw_right": [KEY_E], "help": [KEY_H],
		"map": [KEY_M], "keys": [KEY_F1], "siren": [KEY_Q],
	}
	for a in keys:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
		for k in keys[a]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(a, ev)
	for pair in [["shoot", MOUSE_BUTTON_LEFT], ["aim", MOUSE_BUTTON_RIGHT]]:
		if not InputMap.has_action(pair[0]):
			InputMap.add_action(pair[0])
		var mb := InputEventMouseButton.new()
		mb.button_index = pair[1]
		InputMap.action_add_event(pair[0], mb)


func now() -> float:
	return Time.get_ticks_msec() / 1000.0


# ---------------------------------------------------------------- wanted level

func stars() -> int:
	return clampi(int(floor(heat)), 0, 5)


## A crime by the local player. Serious ones (and any with a radio call) go
## out to the police: every cop player gets a dispatch call with the place.
func crime(amount: float, what := "", call := "", at = null) -> void:
	if Net.my_team == "cop":
		return   # the police don't put out a warrant on their own officers
	var before := stars()
	heat = minf(heat + amount, 5.5)
	last_crime = now()
	if story and story.started:
		story.police.city_event(-amount * 3.0)
	if what != "":
		say(what)
	if stars() > before:
		say("Wanted level %d" % stars())
	if call == "" and amount >= 0.5:
		call = what
	if call != "" and story and player:
		story.report(call, at if at is Vector3 else player_body().global_position)


func clear_heat() -> void:
	heat = 0.0
	resist_t = -100.0


func _process(delta: float) -> void:
	if heat <= 0.0 or player == null:
		return
	# Lying low in your own place: the heat dies down fast
	var hideout: bool = story != null and story.estate.hideout()
	var calm_after := 4.0 if hideout else 10.0 + stars() * 4.0
	if now() - last_crime < calm_after:
		return
	# Police need to lose sight of you before the heat cools down.
	var pp := player.global_position
	# In the dark they have to be closer to keep track of you, and lose you sooner
	if not hideout:
		for c in get_tree().get_nodes_in_group("cop"):
			if not c.dead and c.global_position.distance_to(pp) < 35.0 * (1.0 - 0.4 * darkness):
				return
	heat -= delta * (0.45 if hideout else 0.12 * (1.0 + darkness))
	if heat < 1.0:
		heat = 0.0
		say("You lost the police")


# ---------------------------------------------------------------- money / text

func add_money(n: int, why := "") -> void:
	money += n
	say("+$%d %s" % [n, why])


func say(text: String) -> void:
	message.emit(text)


# ---------------------------------------------------------------- materials

func mat(c: Color, glow := false) -> StandardMaterial3D:
	var key := "%s_%s" % [c.to_html(), glow]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	if glow:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 2.0
	_mats[key] = m
	return m


func box(size: Vector3, pos: Vector3, c: Color, parent: Node, glow := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat(c, glow)
	mi.position = pos
	parent.add_child(mi)
	return mi


# ---------------------------------------------------------------- physics helpers

func ray(from: Vector3, to: Vector3, exclude: Array = [], mask := MASK_SHOT) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, mask, exclude)
	return world.get_world_3d().direct_space_state.intersect_ray(q)


## Where the police and NPCs should aim: the player, or whatever they are driving.
func player_body() -> Node3D:
	if player and player.in_car():
		return player.in_car()
	return player


func player_alive() -> bool:
	return player != null and not player.dead


# ---------------------------------------------------------------- combat

func alert(pos: Vector3, radius: float) -> void:
	for n in get_tree().get_nodes_in_group("npc"):
		if not n.dead and n.global_position.distance_to(pos) < radius:
			n.panic(pos)


func bullet_hit(hit: Dictionary, dmg: float, src: Node) -> void:
	var col = hit.collider
	if col == null:
		return
	if col.has_method("take_damage"):
		col.take_damage(dmg, src, hit.position)
	elif col.has_method("chip"):
		col.chip(hit.position, hit.normal)
	puff(hit.position, Color(1, 0.9, 0.5), 0.25, 0.12, true)
	Sfx.play("impact", hit.position, -8.0, 1.0, 4.0)


func tracer(from: Vector3, to: Vector3, c := Color(1, 0.9, 0.4)) -> void:
	var len := from.distance_to(to)
	if len < 0.1:
		return
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.04, 0.04, len)
	mi.mesh = bm
	mi.material_override = mat(c, true)
	world.add_child(mi)
	mi.global_position = (from + to) * 0.5
	mi.look_at(to, Vector3.UP if absf((to - from).normalized().y) < 0.99 else Vector3.RIGHT)
	get_tree().create_timer(0.05).timeout.connect(mi.queue_free)


func spawn_rocket(pos: Vector3, dir: Vector3, src: Node, speed := 70.0, visual_only := false, shell := false) -> void:
	var r := Rocket.new()
	r.visual_only = visual_only
	r.shell = shell
	r.velocity = dir.normalized() * speed
	r.shooter = src
	world.add_child(r)
	r.global_position = pos
	r.look_at(pos + dir, Vector3.UP if absf(dir.normalized().y) < 0.99 else Vector3.RIGHT)


## from_net: this explosion happened in another player's game.
func explode(pos: Vector3, radius: float, dmg: float, src: Node, from_net := false) -> void:
	if not from_net:
		Net.explode(pos, radius, dmg)
	if city:
		city.blast_lamps(pos, radius)
		var removed: int = city.destroy_sphere(pos, radius)
		if removed > 0 and src == player and player != null:
			crime(0.35)
	var reach := radius * 2.4
	for n in get_tree().get_nodes_in_group("damageable"):
		if not Net.owns(n):
			continue
		var d: float = n.global_position.distance_to(pos)
		if d < reach:
			n.take_damage(dmg * (1.0 - d / reach) + 10.0, src, pos)
	# Fireball
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	mi.mesh = sm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1.0, 0.55, 0.1, 0.9)
	mi.material_override = m
	world.add_child(mi)
	mi.global_position = pos
	mi.scale = Vector3.ONE * 0.5
	var light := OmniLight3D.new()
	light.light_color = Color(1, 0.6, 0.2)
	light.light_energy = 10.0
	light.omni_range = radius * 7.0
	world.add_child(light)
	light.global_position = pos + Vector3.UP
	var tw := world.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * radius * 1.6, 0.45).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.45)
	tw.tween_property(light, "light_energy", 0.0, 0.6)
	tw.chain().tween_callback(func(): mi.queue_free(); light.queue_free())
	for i in 6:
		puff(pos + Vector3(randf_range(-1, 1), randf_range(0, 2), randf_range(-1, 1)) * radius * 0.5,
			Color(0.25, 0.25, 0.25), radius * 0.6, 1.6)
	alert(pos, 60.0)
	Sfx.play("explosion", pos, 6.0, clampf(1.25 - radius * 0.06, 0.8, 1.2), 40.0)
	if cam_rig and player:
		var d := cam_rig.global_position.distance_to(pos)
		cam_rig.shake(clampf(1.2 - d / 60.0, 0.0, 1.0))


## A short-lived cube of smoke or spark.
func puff(pos: Vector3, c: Color, size: float, life: float, glow := false) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * size
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	if glow:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = m
	world.add_child(mi)
	mi.global_position = pos
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "position", pos + Vector3(randf_range(-0.5, 0.5), size * 2.0, randf_range(-0.5, 0.5)), life)
	tw.tween_property(mi, "scale", Vector3.ONE * 1.8, life)
	tw.tween_property(m, "albedo_color:a", 0.0, life)
	tw.chain().tween_callback(mi.queue_free)


## A physics cube thrown off a destroyed wall.
func debris(pos: Vector3, c: Color, push: Vector3, size := 0.9) -> void:
	if debris_count > 140:
		return
	debris_count += 1
	var rb := RigidBody3D.new()
	rb.collision_layer = L_DEBRIS
	rb.collision_mask = L_WORLD
	rb.mass = 2.0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3.ONE * size
	cs.shape = bs
	rb.add_child(cs)
	box(Vector3.ONE * size, Vector3.ZERO, c, rb)
	world.add_child(rb)
	rb.global_position = pos
	rb.linear_velocity = push
	rb.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
	# The piece removes itself; the count drops whenever it leaves (also when the world is unloaded)
	var t := Timer.new()
	t.wait_time = randf_range(5.0, 8.0)
	t.one_shot = true
	t.autostart = true
	t.timeout.connect(rb.queue_free)
	rb.add_child(t)
	rb.tree_exiting.connect(_debris_gone)


func _debris_gone() -> void:
	debris_count -= 1


func spawn_cash(pos: Vector3, amount: int) -> void:
	var p := Pickup.new()
	p.amount = amount
	world.add_child(p)
	p.global_position = pos + Vector3.UP * 0.4
