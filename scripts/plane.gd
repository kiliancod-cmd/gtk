extends CharacterBody3D
## A small high-wing propeller plane. Shift / Ctrl move the throttle lever,
## W pushes the nose down and S pulls it up (like a joystick; the arrow keys
## too), A/D roll, Q/E rudder, left click fires rockets. The mouse looks around.
## The engine takes a moment to spool up. Thrust fades as speed builds, drag grows
## with speed, climbing costs speed and diving gains it. Below about 70 km/h the
## wings stop lifting and the nose drops (a stall). Banking is what turns the plane.
## Hitting anything hard, or landing nose-first, is a crash.

const Model = preload("res://scripts/car_model.gd")
const SCHEMES := [
	[Color(0.95, 0.95, 0.93), Color(0.78, 0.1, 0.1)],
	[Color(0.95, 0.95, 0.93), Color(0.1, 0.25, 0.65)],
	[Color(0.98, 0.8, 0.12), Color(0.08, 0.08, 0.09)],
	[Color(0.55, 0.75, 0.92), Color(0.97, 0.97, 0.97)],
	[Color(0.85, 0.3, 0.12), Color(0.95, 0.9, 0.8)],
]
const STALL := 16.0       # m/s: no lift below this
const FLY := 25.0         # m/s: full lift

# The fighter jet (jet.gd) reuses all of this and changes these
var stall_v := STALL
var fly_v := FLY
var pitch_rate := 0.85
var roll_rate := 1.7
var yaw_rate := 0.35

var driver := "none"
var throttle := 0.0       # the lever
var prop_rpm := 0.0
var speed := 0.0
var health := 160.0
var wrecked := false
var scheme := -1
var paint := Color.WHITE
var prop: Node3D
var blades: Node3D
var disc: MeshInstance3D
var parts: Array = []
var ail_l: Node3D
var ail_r: Node3D
var elev: Node3D
var rud: Node3D
var nose_wheel: Node3D
var wheels: Array = []
var strobes: Array = []
var beacon: MeshInstance3D
var light_t := 0.0
var cooldown := 0.0
var m_pitch := 0.0
var m_roll := 0.0
var air_time := 0.0
var last_vy := 0.0
var side := 1.0
var _pitch_in := 0.0
var _roll_in := 0.0
var _yaw_in := 0.0
var engine: AudioStreamPlayer3D
# Online play (see net.gd)
var net_key := ""
var net_owner := 0
var net_claimed := false
var net_puppet := false
var net_send_once := false
var _net_xf := Transform3D.IDENTITY
var _net_has := false


func _ready() -> void:
	add_to_group("vehicle")
	add_to_group("damageable")
	collision_layer = Game.L_VEHICLE
	collision_mask = Game.L_WORLD | Game.L_VEHICLE
	floor_max_angle = deg_to_rad(30)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = _hull_size()
	cs.shape = bs
	cs.position.y = bs.size.y * 0.5
	add_child(cs)
	var sch: Array = _schemes()
	if scheme < 0:
		scheme = 0
		for i in sch.size():
			if sch[i][1].is_equal_approx(paint):
				scheme = i
	paint = sch[scheme][1]
	_build(sch[scheme][0], sch[scheme][1])
	_sounds()


func _hull_size() -> Vector3:
	return Vector3(5.0, 1.6, 7.6)


func _schemes() -> Array:
	return SCHEMES


func _sounds() -> void:
	engine = Sfx.loop(self, "prop", -4.0, 10.0)
	engine.stream_paused = true


var model_name := "Plane"    # what the hangar sold it as
var boost := 1.0             # engine power (the hangar's sport plane has more)


func kind_name() -> String:
	return model_name


## Engine response to the throttle lever; returns how much power it makes, 0..1.
func _spool(delta: float) -> float:
	var want_rpm := 0.0 if driver == "none" and throttle < 0.02 else 700.0 + throttle * 1800.0
	prop_rpm = move_toward(prop_rpm, want_rpm, 900.0 * delta)
	return clampf((prop_rpm - 700.0) / 1800.0, 0.0, 1.0)


## Forward push from the engine in m/s², before drag and gravity.
func _thrust(power: float) -> float:
	return power * 4.6 * boost * maxf(1.0 - speed / (75.0 * sqrt(boost)), 0.0)


func _drag() -> float:
	return 0.0009 * speed * speed


func _weapons(_delta: float) -> void:
	if Input.is_action_pressed("shoot") and cooldown <= 0.0:
		_fire()


func _build(main_c: Color, stripe_c: Color) -> void:
	var pm := Model.paint_mat(main_c)
	var sm := Model.paint_mat(stripe_c)
	var g := Model.glass_mat()
	var dark := Model.trim()
	# Fuselage, tapering towards the tail
	parts.append(Model.box(self, Vector3(1.1, 1.0, 1.3), Vector3(0, 1.45, -3.0), pm))
	parts.append(Model.box(self, Vector3(1.24, 1.3, 2.5), Vector3(0, 1.6, -1.15), pm))
	parts.append(Model.box(self, Vector3(1.04, 1.05, 1.6), Vector3(0, 1.62, 0.9), pm))
	parts.append(Model.box(self, Vector3(0.8, 0.8, 1.6), Vector3(0, 1.7, 2.45), pm))
	parts.append(Model.box(self, Vector3(0.55, 0.55, 1.5), Vector3(0, 1.8, 3.95), pm))
	for s in [-1.0, 1.0]:
		parts.append(Model.box(self, Vector3(0.02, 0.14, 7.6), Vector3(s * 0.52, 1.35, 0.3), sm))
		var reg := Label3D.new()
		reg.text = "CB-%d%d" % [scheme + 2, 17 + scheme * 3]
		reg.font_size = 64
		reg.pixel_size = 0.007
		reg.outline_size = 0
		reg.modulate = stripe_c.darkened(0.1)
		reg.position = Vector3(s * 0.53, 1.72, 1.4)
		reg.rotation.y = s * PI / 2
		add_child(reg)
	# Cowling vents, exhaust, cabin glass
	Model.box(self, Vector3(0.7, 0.18, 0.05), Vector3(0, 1.2, -3.66), dark)
	Model.box(self, Vector3(0.08, 0.08, 0.3), Vector3(0.45, 1.0, -2.6), Model.chrome())
	Model.slope(self, Vector2(-2.35, 1.95), Vector2(-1.75, 2.25), 1.1, 0.05, 0, g)
	for s in [-1.0, 1.0]:
		Model.box(self, Vector3(0.04, 0.5, 1.6), Vector3(s * 0.62, 1.95, -1.1), g)
		Model.box(self, Vector3(0.04, 0.35, 0.6), Vector3(s * 0.53, 1.95, 0.35), g)
	# Spinner and propeller
	prop = Node3D.new()
	prop.position = Vector3(0, 1.45, -3.75)
	add_child(prop)
	Model.cyl(prop, 0.26, 0.45, Vector3(0, 0, -0.1), sm, Vector3(-PI / 2, 0, 0), 0.04)
	blades = Node3D.new()
	prop.add_child(blades)
	for a in [0.0, PI]:
		var bl := Model.box(blades, Vector3(0.17, 0.95, 0.04), Vector3(0, 0.55, 0.05), Model.flat(Color(0.1, 0.1, 0.1), 0.2, 0.5))
		bl.position = Vector3(0, 0.55, 0.05).rotated(Vector3.FORWARD, a)
		bl.rotation.z = a
		var tip := Model.box(blades, Vector3(0.17, 0.1, 0.045), Vector3.ZERO, Model.flat(Color(1.0, 0.85, 0.1)))
		tip.position = Vector3(0, 0.98, 0.05).rotated(Vector3.FORWARD, a)
		tip.rotation.z = a
	disc = Model.cyl(prop, 1.05, 0.02, Vector3(0, 0, 0.05), _disc_mat(), Vector3(PI / 2, 0, 0))
	disc.visible = false
	# High wing on top of the cabin, with struts, flaps and ailerons
	parts.append(Model.box(self, Vector3(11.0, 0.16, 1.55), Vector3(0, 2.32, -1.15), pm))
	for s in [-1.0, 1.0]:
		parts.append(Model.box(self, Vector3(1.2, 0.17, 1.56), Vector3(s * 4.9, 2.32, -1.15), sm))
		Model.box(self, Vector3(2.2, 0.08, 0.3), Vector3(s * 1.7, 2.27, -0.22), pm)
		var a := Vector3(s * 0.6, 1.05, -1.0)
		var b := Vector3(s * 2.7, 2.24, -1.0)
		var sb := Model.box(self, Vector3(0.07, (b - a).length(), 0.12), (a + b) * 0.5, dark)
		sb.rotation.z = -atan2(b.x - a.x, b.y - a.y)
		# Nav lights: red on the left wing tip, green on the right
		Model.box(self, Vector3(0.06, 0.1, 0.2), Vector3(s * 5.52, 2.32, -1.6), Model.light_mat(Color(1, 0.1, 0.05) if s < 0 else Color(0.1, 1, 0.2), 3.0))
		strobes.append(Model.box(self, Vector3(0.06, 0.08, 0.12), Vector3(s * 5.52, 2.32, -0.55), Model.light_mat(Color(1, 1, 1), 6.0)))
	ail_l = _surface(Vector3(-3.9, 2.3, -0.37), Vector3(2.5, 0.07, 0.36), pm)
	ail_r = _surface(Vector3(3.9, 2.3, -0.37), Vector3(2.5, 0.07, 0.36), pm)
	# Tail: stabiliser with elevator, fin with rudder
	parts.append(Model.box(self, Vector3(3.5, 0.09, 0.85), Vector3(0, 1.85, 4.05), pm))
	elev = _surface(Vector3(0, 1.85, 4.48), Vector3(3.3, 0.07, 0.42), sm)
	parts.append(Model.box(self, Vector3(0.09, 1.25, 1.05), Vector3(0, 2.6, 4.15), pm))
	parts.append(Model.box(self, Vector3(0.09, 0.5, 0.65), Vector3(0, 3.35, 4.35), sm))
	rud = Node3D.new()
	rud.position = Vector3(0, 2.75, 4.68)
	add_child(rud)
	Model.box(rud, Vector3(0.07, 1.55, 0.36), Vector3(0, 0, 0.18), sm)
	beacon = Model.box(self, Vector3(0.12, 0.1, 0.12), Vector3(0, 3.64, 4.4), Model.light_mat(Color(1, 0.1, 0.05), 4.0))
	Model.box(self, Vector3(0.08, 0.08, 0.06), Vector3(0, 1.8, 4.72), Model.light_mat(Color(1, 1, 1), 2.0))
	# Tricycle landing gear with wheel fairings
	nose_wheel = Node3D.new()
	nose_wheel.position = Vector3(0, 0.25, -2.75)
	add_child(nose_wheel)
	Model.box(nose_wheel, Vector3(0.08, 0.75, 0.08), Vector3(0, 0.45, 0), Model.chrome())
	wheels.append(Model.cyl(nose_wheel, 0.25, 0.14, Vector3.ZERO, Model.black()))
	parts.append(Model.box(nose_wheel, Vector3(0.22, 0.3, 0.62), Vector3(0, 0.12, 0), pm))
	for s in [-1.0, 1.0]:
		var leg := Model.box(self, Vector3(0.09, 1.05, 0.14), Vector3(s * 0.85, 0.72, -0.45), Model.flat(main_c.darkened(0.1), 0.3, 0.4))
		leg.rotation.z = s * 0.75
		wheels.append(Model.cyl(self, 0.3, 0.18, Vector3(s * 1.25, 0.3, -0.45), Model.black()))
		parts.append(Model.box(self, Vector3(0.28, 0.36, 0.85), Vector3(s * 1.25, 0.38, -0.45), pm))


func _surface(hinge: Vector3, size: Vector3, m: Material) -> Node3D:
	var n := Node3D.new()
	n.position = hinge
	add_child(n)
	parts.append(Model.box(n, size, Vector3(0, 0, size.z * 0.5), m))
	return n


func _disc_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.2, 0.2, 0.22, 0.22)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func is_plane() -> bool:
	return true


func _physics_process(delta: float) -> void:
	if net_puppet:
		_net_follow(delta)
		return
	if wrecked:
		velocity.y -= 20.0 * delta
		velocity.x = move_toward(velocity.x, 0, 5 * delta)
		velocity.z = move_toward(velocity.z, 0, 5 * delta)
		move_and_slide()
		return
	cooldown -= delta
	var pitch_in := 0.0
	var roll_in := 0.0
	var yaw_in := 0.0
	if driver == "player":
		if Input.is_action_pressed("throttle_up"):
			throttle = minf(1.0, throttle + 0.5 * delta)
		if Input.is_action_pressed("throttle_down"):
			throttle = maxf(0.0, throttle - 0.5 * delta)
		# Like a joystick: W (or up) pushes the nose down, S (or down) pulls it up
		pitch_in = clampf(Input.get_axis("forward", "back") + Input.get_axis("pitch_up", "pitch_down"), -1.0, 1.0)
		roll_in = clampf(Input.get_axis("left", "right"), -1.0, 1.0)
		yaw_in = Input.get_axis("yaw_right", "yaw_left")
		_weapons(delta)
	else:
		throttle = move_toward(throttle, 0.0, 0.15 * delta)
	m_pitch = move_toward(m_pitch, 0.0, 6.0 * delta)
	m_roll = move_toward(m_roll, 0.0, 6.0 * delta)
	_pitch_in = pitch_in
	_roll_in = roll_in
	_yaw_in = yaw_in

	# Engine spools up and down behind the lever
	var power := _spool(delta)
	var grounded := is_on_floor()
	var fwd := -global_transform.basis.z
	var thrust := _thrust(power)
	var drag := _drag()
	if grounded:
		drag += 0.25 + (2.5 if throttle < 0.05 else 0.0)
	else:
		thrust -= 9.8 * fwd.y * 0.85
	speed = maxf(speed + (thrust - drag) * delta, 0.0)
	var lift := clampf((speed - stall_v) / (fly_v - stall_v), 0.0, 1.0)
	if grounded:
		# Taxi: A/D steer the nose wheel; pull up once fast enough to fly
		var steer_in := -Input.get_axis("left", "right") if driver == "player" else 0.0
		rotate_y(steer_in * 0.9 * delta * clampf(speed / 5.0, 0.0, 1.0) * lerpf(1.0, 0.25, clampf(speed / 20.0, 0, 1)))
		nose_wheel.rotation.y = steer_in * 0.5
		var level := Basis(Vector3.UP, global_rotation.y)
		if pitch_in > 0.1 and lift > 0.55:
			rotate_object_local(Vector3.RIGHT, pitch_in * 0.6 * delta)
		else:
			global_transform.basis = Basis(Quaternion(global_transform.basis.orthonormalized()).slerp(Quaternion(level), clampf(5.0 * delta, 0, 1)))
	else:
		nose_wheel.rotation.y = 0.0
		var ctl := 0.2 + 0.8 * clampf((speed - stall_v * 0.5) / (fly_v * 1.2 - stall_v * 0.5), 0.0, 1.0)
		rotate_object_local(Vector3.RIGHT, pitch_in * pitch_rate * delta * ctl)
		rotate_object_local(Vector3.FORWARD, roll_in * roll_rate * delta * ctl)
		rotate_object_local(Vector3.UP, yaw_in * yaw_rate * delta * ctl)
		# Let go of A/D and the wings level out by themselves
		if absf(roll_in) < 0.1:
			rotate_object_local(Vector3.FORWARD, global_transform.basis.x.y * 1.0 * delta * ctl)
		# Banking turns the plane: a coordinated turn, tighter when slow
		var bank := asin(clampf(global_transform.basis.x.y, -0.99, 0.99))
		rotate(Vector3.UP, 9.8 * tan(clampf(bank, -1.2, 1.2)) / maxf(speed, 14.0) * 1.3 * delta * lift)
		# Too slow: the wings stall and the nose drops
		if lift < 0.6:
			rotate_object_local(Vector3.RIGHT, -(0.6 - lift) * 1.1 * delta)
		global_transform.basis = global_transform.basis.orthonormalized()
	fwd = -global_transform.basis.z
	var v := fwd * speed
	v.y -= (1.0 - lift) * 14.0
	if not grounded:
		# A steep bank spills lift: hold the nose up in tight turns
		var bank_c := sqrt(maxf(1.0 - pow(global_transform.basis.x.y, 2.0), 0.0))
		v.y -= (1.0 - bank_c) * 6.0 * lift
	if grounded:
		v.y = minf(v.y, 0.0) - 1.0
	velocity = v
	last_vy = velocity.y
	var was_air := not grounded and air_time > 0.4
	air_time = 0.0 if grounded else air_time + delta
	move_and_slide()
	_animate(delta)
	_check_crash(was_air, fwd)
	if global_position.y < -20.0:
		_crash(null)


func _animate(delta: float) -> void:
	prop.rotate_z(prop_rpm / 60.0 * TAU * delta * 0.25)
	disc.visible = prop_rpm > 1300.0
	blades.visible = prop_rpm < 1900.0
	ail_l.rotation.x = lerpf(ail_l.rotation.x, _roll_in * 0.35, 0.2)
	ail_r.rotation.x = lerpf(ail_r.rotation.x, -_roll_in * 0.35, 0.2)
	elev.rotation.x = lerpf(elev.rotation.x, -_pitch_in * 0.4, 0.2)
	rud.rotation.y = lerpf(rud.rotation.y, -_yaw_in * 0.45, 0.2)
	if is_on_floor():
		for w in wheels:
			w.rotate_x(-speed / 0.28 * delta)
	light_t += delta
	var on := driver != "none" or prop_rpm > 0.0
	for s in strobes:
		s.visible = on and fmod(light_t, 1.2) < 0.06
	beacon.visible = on and fmod(light_t + 0.5, 1.0) < 0.12
	engine.stream_paused = prop_rpm < 50.0
	engine.pitch_scale = clampf(prop_rpm / 1200.0, 0.4, 2.5)
	engine.volume_db = -11.0 + clampf((prop_rpm - 700.0) / 1800.0, 0.0, 1.0) * 8.0 + (2.0 if driver == "player" else -3.0)


func _check_crash(was_air: bool, fwd: Vector3) -> void:
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var n := c.get_normal()
		var col = c.get_collider()
		var hard_floor := n.y > 0.7 and was_air and (last_vy < -9.0 or fwd.y < -0.35 or absf(global_transform.basis.x.y) > 0.45)
		var wall := n.y <= 0.7 and speed > 10.0
		if hard_floor or wall:
			_crash(col)
			return


func _fire() -> void:
	cooldown = 0.35
	side = -side
	var fwd := -global_transform.basis.z
	var pos := global_transform * Vector3(side * 2.4, 1.9, -1.8)
	Game.spawn_rocket(pos, fwd, Game.player, 90.0 + speed)
	Net.rocket(pos, fwd, 90.0 + speed)
	Sfx.play("rocket", pos, -3.0, 1.1, 12.0)


func enter(_p: Node) -> bool:
	if wrecked:
		return false
	driver = "player"
	return true


func leave() -> void:
	driver = "none"
	net_send_once = true


func exit_point() -> Vector3:
	if is_on_floor():
		return global_position - global_transform.basis.x * 3.5 + Vector3.UP * 0.3
	# Bail out behind and below the plane so it doesn't scoop you up
	return global_position + global_transform.basis.z * 9.0 - Vector3.UP * 4.0


func take_damage(amount: float, src: Node, _pos = null) -> void:
	if wrecked:
		return
	if not Net.owns(self):
		if Net.caused_by_me(src):
			Net.vehicle_damage(self, amount)
		return
	health -= amount
	if health <= 0.0:
		_crash(src)


func _crash(src: Node) -> void:
	if wrecked:
		return
	var was_player := driver == "player"
	net_wreck()
	velocity = -global_transform.basis.z * speed * 0.2
	Net.vehicle_wrecked(self)
	if was_player:
		Game.player.die()
	Game.explode(global_position + Vector3.UP * 1.5, 5.0, 160.0, Game.player if was_player else src)
	await get_tree().create_timer(60.0).timeout
	if is_instance_valid(self):
		queue_free()


## Burnt-out look, no explosion.
func net_wreck() -> void:
	wrecked = true
	engine.stream_paused = true
	prop_rpm = 0.0
	disc.visible = false
	blades.visible = true
	for s in strobes:
		s.visible = false
	beacon.visible = false
	for p in parts:
		p.material_override = Game.mat(Color(0.12, 0.1, 0.09))
	remove_from_group("damageable")
	driver = "none"


# ---------------------------------------------------------------- online copies

func net_set_puppet(on: bool) -> void:
	net_puppet = on
	if on:
		driver = "remote"
	elif driver == "remote":
		driver = "none"
		speed = 0.0
		throttle = 0.0
	velocity = Vector3.ZERO


func net_target(xf: Transform3D, spd: float, thr: float) -> void:
	_net_xf = xf
	speed = spd
	throttle = thr
	_net_has = true


func _net_follow(delta: float) -> void:
	if not _net_has:
		return
	if global_position.distance_to(_net_xf.origin) > 40.0:
		global_transform = _net_xf
	else:
		global_transform = global_transform.interpolate_with(_net_xf, clampf(14.0 * delta, 0.0, 1.0))
	if wrecked:
		return
	var want_rpm := 0.0 if throttle < 0.02 and speed < 1.0 else 700.0 + throttle * 1800.0
	prop_rpm = move_toward(prop_rpm, want_rpm, 900.0 * delta)
	_animate(delta)
