extends CharacterBody3D
## Arcade propeller plane. Shift / Ctrl raise and lower the throttle, W/S (or the
## arrow keys) climb and dive, A/D bank left and right, Q/E rudder, the mouse
## also steers, left click fires rockets.
## Hitting anything hard, or landing nose-first, is a crash.

var driver := "none"
var throttle := 0.0
var speed := 0.0
var health := 160.0
var wrecked := false
var prop: Node3D
var parts: Array = []
var cooldown := 0.0
var m_pitch := 0.0
var m_roll := 0.0
var air_time := 0.0
var last_vy := 0.0
var side := 1.0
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
	bs.size = Vector3(5.0, 1.6, 7.6)
	cs.shape = bs
	cs.position.y = 0.8
	add_child(cs)
	var body := Color(0.95, 0.82, 0.2)
	var stripe := Color(0.8, 0.15, 0.15)
	parts.append(Game.box(Vector3(1.3, 1.3, 7.0), Vector3(0, 1.5, 0), body, self))
	parts.append(Game.box(Vector3(1.32, 0.25, 7.02), Vector3(0, 1.6, 0), stripe, self))
	parts.append(Game.box(Vector3(11.0, 0.2, 1.8), Vector3(0, 1.3, -0.6), body, self))
	parts.append(Game.box(Vector3(1.2, 0.22, 1.82), Vector3(-4.6, 1.3, -0.6), stripe, self))
	parts.append(Game.box(Vector3(1.2, 0.22, 1.82), Vector3(4.6, 1.3, -0.6), stripe, self))
	parts.append(Game.box(Vector3(3.6, 0.15, 1.0), Vector3(0, 1.7, 3.1), body, self))
	parts.append(Game.box(Vector3(0.15, 1.3, 1.1), Vector3(0, 2.6, 3.1), stripe, self))
	Game.box(Vector3(1.0, 0.6, 1.4), Vector3(0, 2.3, -0.6), Color(0.3, 0.45, 0.6), self)
	Game.box(Vector3(0.9, 0.9, 0.4), Vector3(0, 1.5, -3.6), Color(0.25, 0.25, 0.27), self)
	for x in [-1.3, 1.3]:
		Game.box(Vector3(0.12, 0.9, 0.12), Vector3(x, 0.55, -1.0), Color(0.2, 0.2, 0.2), self)
		Game.box(Vector3(0.25, 0.5, 0.5), Vector3(x, 0.25, -1.0), Color(0.06, 0.06, 0.06), self)
	Game.box(Vector3(0.2, 0.3, 0.3), Vector3(0, 0.95, 3.2), Color(0.06, 0.06, 0.06), self)
	prop = Node3D.new()
	prop.position = Vector3(0, 1.5, -3.85)
	add_child(prop)
	Game.box(Vector3(2.6, 0.22, 0.08), Vector3.ZERO, Color(0.15, 0.15, 0.15), prop)
	engine = Sfx.loop(self, "prop", -4.0, 10.0)
	engine.stream_paused = true


func is_plane() -> bool:
	return true


func _unhandled_input(e: InputEvent) -> void:
	if driver == "player" and e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		m_pitch -= e.relative.y * 0.02
		m_roll += e.relative.x * 0.02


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
			throttle = minf(1.0, throttle + 0.6 * delta)
		if Input.is_action_pressed("throttle_down"):
			throttle = maxf(0.0, throttle - 0.6 * delta)
		# W climbs, S dives
		pitch_in = clampf(Input.get_axis("back", "forward") + Input.get_axis("pitch_down", "pitch_up") + m_pitch, -1.0, 1.0)
		roll_in = clampf(Input.get_axis("left", "right") + m_roll, -1.0, 1.0)
		yaw_in = Input.get_axis("yaw_right", "yaw_left")
		if Input.is_action_pressed("shoot") and cooldown <= 0.0:
			_fire()
	else:
		throttle = move_toward(throttle, 0.0, 0.15 * delta)
	m_pitch = move_toward(m_pitch, 0.0, 6.0 * delta)
	m_roll = move_toward(m_roll, 0.0, 6.0 * delta)

	var target_speed := throttle * 72.0
	speed = move_toward(speed, target_speed, (14.0 if target_speed > speed else 5.0) * delta)
	var lift := clampf((speed - 20.0) / 14.0, 0.0, 1.0)
	var grounded := is_on_floor()
	if grounded:
		# Taxi: steer with A/D, level out, pull up to take off once fast enough
		rotate_y(-Input.get_axis("left", "right") * 1.1 * delta * clampf(speed / 6.0, 0.0, 1.0) if driver == "player" else 0.0)
		var level := Basis(Vector3.UP, global_rotation.y)
		if pitch_in > 0.1 and lift > 0.6:
			rotate_object_local(Vector3.RIGHT, pitch_in * 0.9 * delta)
		else:
			global_transform.basis = Basis(Quaternion(global_transform.basis.orthonormalized()).slerp(Quaternion(level), clampf(5.0 * delta, 0, 1)))
	else:
		var ctl := 0.25 + 0.75 * lift
		rotate_object_local(Vector3.RIGHT, pitch_in * 1.3 * delta * ctl)
		rotate_object_local(Vector3.FORWARD, roll_in * 2.4 * delta * ctl)
		rotate_object_local(Vector3.UP, (yaw_in - roll_in * 0.35) * 0.5 * delta * ctl)
		# Let go of A/D and the wings level out by themselves
		if absf(roll_in) < 0.1:
			rotate_object_local(Vector3.FORWARD, global_transform.basis.x.y * 1.6 * delta * ctl)
		# Banking turns the plane
		var bank := global_transform.basis.x.y
		rotate(Vector3.UP, bank * 1.1 * delta * lift)
		# Without airspeed the nose drops
		if lift < 0.5:
			rotate_object_local(Vector3.RIGHT, -(0.5 - lift) * 0.8 * delta)
		global_transform.basis = global_transform.basis.orthonormalized()
	var fwd := -global_transform.basis.z
	var v := fwd * speed
	v.y -= (1.0 - lift) * 16.0
	if grounded:
		v.y = minf(v.y, 0.0) - 1.0
	velocity = v
	last_vy = velocity.y
	var was_air := not grounded and air_time > 0.4
	air_time = 0.0 if grounded else air_time + delta
	move_and_slide()
	prop.rotate_z((throttle * 45.0 + 2.0) * delta)
	engine.stream_paused = driver == "none" and throttle < 0.02 and speed < 1.0
	engine.pitch_scale = 0.55 + throttle * 0.9 + speed / 72.0 * 0.3
	engine.volume_db = -6.0 + throttle * 6.0
	_check_crash(was_air, fwd)
	if global_position.y < -20.0:
		_crash(null)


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
	var pos := global_transform * Vector3(side * 2.4, 1.0, -2.0)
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
	prop.rotate_z((throttle * 45.0 + 2.0) * delta)
	engine.stream_paused = wrecked or (throttle < 0.02 and speed < 1.0)
	engine.pitch_scale = 0.55 + throttle * 0.9 + speed / 72.0 * 0.3
	engine.volume_db = -8.0 + throttle * 6.0
