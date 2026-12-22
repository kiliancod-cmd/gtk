extends "res://scripts/plane.gd"
## The police helicopter. A cop of Chief rank buys one at the station; at four
## and five wanted stars the AI police send one after you, with a marksman in
## the door and, after dark, a searchlight.
## Flying it: Shift climbs, Ctrl sinks, W/S fly forward and back, A/D turn,
## Q/E slide sideways. The rotor needs a moment to spin up before it lifts.
## Let go of everything and it hovers where it is. Hitting a wall fast, or
## coming down too hard, is a crash.

const HELI_SCHEMES := [
	[Color(0.95, 0.95, 0.96), Color(0.08, 0.12, 0.3)],
]
const TOP_SPEED := 34.0      # m/s forward (about 120 km/h)
const CLIMB := 9.0           # m/s up or down

var body: Node3D             # the visible helicopter: tilts as it flies
var rotor: Node3D
var tail_rotor: Node3D
var spot: SpotLight3D        # the searchlight (AI, at night)
var _roof := 0.0             # (AI) the highest roof around
var _roof_t := 0.0
var ai_t := 0.0
var _gun_t := 2.0
var _leave_t := 0.0
var _tilt := Vector2.ZERO


func _init() -> void:
	stall_v = -100.0          # (the HUD's stall warning never shows)
	health = 260.0
	model_name = "Police helicopter"


func is_heli() -> bool:
	return true


func _hull_size() -> Vector3:
	return Vector3(2.4, 2.3, 4.2)


func _schemes() -> Array:
	return HELI_SCHEMES


func _sounds() -> void:
	engine = Sfx.loop(self, "rotor", -2.0, 18.0)
	engine.stream_paused = true


func _build(main_c: Color, dark_c: Color) -> void:
	var pm := Model.paint_mat(main_c)
	var dm := Model.paint_mat(dark_c)
	var g := Model.glass_mat()
	var black := Model.black()
	var metal := Model.flat(Color(0.3, 0.31, 0.33), 0.8, 0.35)
	body = Node3D.new()
	body.position.y = 1.2
	add_child(body)
	# Cabin: a rounded box with a big glass nose
	parts.append(Model.box(body, Vector3(2.0, 1.5, 2.6), Vector3(0, 0.25, 0.2), pm))
	parts.append(Model.box(body, Vector3(1.8, 0.35, 2.4), Vector3(0, 1.05, 0.35), pm))
	parts.append(Model.box(body, Vector3(2.02, 0.42, 2.64), Vector3(0, -0.2, 0.2), dm))
	Model.slope(body, Vector2(-1.1, -0.45), Vector2(-1.85, 0.2), 1.8, 0.08, 0, g)
	Model.slope(body, Vector2(-1.85, 0.2), Vector2(-1.1, 1.0), 1.7, 0.08, 0, g)
	for s in [-1.0, 1.0]:
		Model.box(body, Vector3(0.04, 0.8, 1.3), Vector3(s * 1.01, 0.45, -0.35), g)
		Model.box(body, Vector3(0.04, 0.7, 0.9), Vector3(s * 1.01, 0.45, 0.85), g)
		Model.slope(body, Vector2(-1.1, -0.45), Vector2(-1.85, 0.2), 0.08, 0.08, s * 0.88, pm)
		# Skids
		Model.box(body, Vector3(0.1, 0.1, 3.6), Vector3(s * 1.05, -1.15, 0.2), metal)
		for z in [-0.6, 1.0]:
			Model.box(body, Vector3(0.08, 0.7, 0.08), Vector3(s * 1.0, -0.8, z), metal, Vector3(0, 0, s * 0.3))
		var l := Label3D.new()
		l.text = "POLICE"
		l.font_size = 80
		l.pixel_size = 0.006
		l.outline_size = 0
		l.modulate = Color(0.95, 0.95, 0.97)
		l.position = Vector3(s * 1.03, -0.2, 0.3)
		l.rotation.y = s * PI / 2
		body.add_child(l)
	# Seats seen through the glass
	for s in [-0.45, 0.45]:
		Model.box(body, Vector3(0.55, 0.7, 0.15), Vector3(s, 0.2, -0.1), black)
	# Engine hump and tail boom with fins
	parts.append(Model.box(body, Vector3(1.0, 0.5, 1.6), Vector3(0, 1.4, 0.7), pm))
	parts.append(Model.box(body, Vector3(0.45, 0.5, 4.6), Vector3(0, 0.75, 3.6), pm))
	parts.append(Model.box(body, Vector3(0.47, 0.18, 4.6), Vector3(0, 0.55, 3.6), dm))
	parts.append(Model.box(body, Vector3(0.1, 1.3, 0.8), Vector3(0, 1.25, 5.8), dm, Vector3(-0.3, 0, 0)))
	parts.append(Model.box(body, Vector3(1.6, 0.08, 0.5), Vector3(0, 0.8, 5.2), dm))
	# Main rotor (the hub turns; blades or a blur disc depending on speed)
	Model.cyl(body, 0.12, 0.5, Vector3(0, 1.8, 0.4), metal, Vector3.ZERO)
	prop = Node3D.new()
	prop.position = Vector3(0, 2.05, 0.4)
	body.add_child(prop)
	rotor = prop
	blades = Node3D.new()
	prop.add_child(blades)
	for k in 4:
		var holder := Node3D.new()
		holder.rotation.y = k * PI / 2
		blades.add_child(holder)
		Model.box(holder, Vector3(0.28, 0.05, 4.8), Vector3(0, 0, 2.45), black)
	var dm2 := StandardMaterial3D.new()
	dm2.albedo_color = Color(0.2, 0.2, 0.22, 0.13)
	dm2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm2.cull_mode = BaseMaterial3D.CULL_DISABLED
	disc = Model.cyl(prop, 4.9, 0.02, Vector3.ZERO, dm2, Vector3.ZERO)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tail_rotor = Node3D.new()
	tail_rotor.position = Vector3(0.3, 1.25, 5.9)
	body.add_child(tail_rotor)
	for k in 2:
		Model.box(tail_rotor, Vector3(0.04, 1.2, 0.14), Vector3.ZERO, black, Vector3(k * PI / 2, 0, 0))
	# Lights: a red beacon on top, strobes on the tail and skids
	beacon = Model.box(body, Vector3(0.18, 0.12, 0.18), Vector3(0, 1.72, 1.3), Model.light_mat(Color(1.0, 0.1, 0.05), 4.0))
	for p in [Vector3(0, 1.95, 6.0), Vector3(-1.05, -1.1, -1.5), Vector3(1.05, -1.1, -1.5)]:
		strobes.append(Model.box(body, Vector3(0.12, 0.12, 0.12), p, Model.light_mat(Color(1, 1, 1), 6.0)))
	# The searchlight under the nose
	Model.cyl(body, 0.18, 0.25, Vector3(0, -0.55, -1.3), metal, Vector3(PI / 2, 0, 0))
	spot = SpotLight3D.new()
	spot.position = Vector3(0, -0.6, -1.4)
	spot.spot_range = 90.0
	spot.spot_angle = 11.0
	spot.light_energy = 9.0
	spot.light_color = Color(1.0, 0.97, 0.88)
	spot.shadow_enabled = false
	spot.visible = false
	body.add_child(spot)
	# (plane.gd animates these; the helicopter has no such parts)
	nose_wheel = Node3D.new()
	ail_l = Node3D.new()
	ail_r = Node3D.new()
	elev = Node3D.new()
	rud = Node3D.new()
	for n in [nose_wheel, ail_l, ail_r, elev, rud]:
		add_child(n)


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
	var want := Vector3.ZERO     # x sideways, y up, z forward (m/s)
	var turn := 0.0
	if driver == "player":
		want.z = Input.get_axis("back", "forward") * TOP_SPEED
		want.x = Input.get_axis("yaw_left", "yaw_right") * 10.0
		want.y = Input.get_axis("throttle_down", "throttle_up") * CLIMB
		turn = Input.get_axis("right", "left")
	elif driver == "police":
		var cmd := _ai(delta)
		want = cmd[0]
		turn = cmd[1]
	elif not is_on_floor():
		want.y = -4.0          # nobody flying it: it sinks down
	# The rotor spins up first; below full speed it can't hold itself up
	var want_rpm := 2400.0 if driver != "none" else 0.0
	prop_rpm = move_toward(prop_rpm, want_rpm, (700.0 if want_rpm > prop_rpm else 350.0) * delta)
	var power := clampf((prop_rpm - 700.0) / 1700.0, 0.0, 1.0)
	throttle = power
	if power < 0.98:
		want = Vector3(0, -6.0 if not is_on_floor() else 0.0, 0)
		turn = 0.0
	rotate_y(turn * 1.3 * delta)
	var basis_y := Basis(Vector3.UP, global_rotation.y)
	var target := basis_y * Vector3(want.x, 0, -want.z)
	var h := Vector3(velocity.x, 0, velocity.z)
	var acc := 10.0 if target.length() > h.length() else 7.0
	var before := h
	h = h.move_toward(target, acc * delta)
	var vy := move_toward(velocity.y, want.y, 12.0 * delta)
	if is_on_floor() and vy < 0.0:
		vy = -1.0
	velocity = Vector3(h.x, vy, h.z)
	speed = h.length()
	# Nose dips to speed up, lifts to slow down; it leans into turns
	var local_acc: Vector3 = basis_y.inverse() * ((h - before) / maxf(delta, 0.001))
	var local_v: Vector3 = basis_y.inverse() * h
	_tilt = _tilt.lerp(Vector2(clampf(local_acc.z * 0.035 + local_v.z * 0.006, -0.35, 0.35), clampf(-local_v.x * 0.02 - turn * speed * 0.006, -0.4, 0.4)), clampf(4.0 * delta, 0.0, 1.0))
	body.rotation = Vector3(_tilt.x, 0, _tilt.y)
	var vy_before := velocity.y
	move_and_slide()
	_animate(delta)
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var n := c.get_normal()
		if (n.y <= 0.7 and speed > 14.0) or (n.y > 0.7 and vy_before < -10.0):
			_crash(c.get_collider())
			return
	if global_position.y < -20.0:
		_crash(null)


func _animate(delta: float) -> void:
	rotor.rotate_y(prop_rpm / 60.0 * TAU * delta * 0.12)
	tail_rotor.rotate_x(prop_rpm / 60.0 * TAU * delta * 0.5)
	disc.visible = prop_rpm > 1200.0
	blades.visible = prop_rpm < 2000.0
	light_t += delta
	var on := driver != "none" or prop_rpm > 0.0
	for s in strobes:
		s.visible = on and fmod(light_t, 1.0) < 0.06
	beacon.visible = on and fmod(light_t + 0.5, 0.9) < 0.15
	engine.stream_paused = prop_rpm < 50.0
	engine.pitch_scale = clampf(prop_rpm / 2400.0, 0.3, 1.2)
	engine.volume_db = -16.0 + clampf(prop_rpm / 2400.0, 0.0, 1.0) * 12.0 + (2.0 if driver == "player" else 0.0)
	if spot:
		spot.visible = driver == "police" and Game.darkness > 0.4


func enter(p: Node) -> bool:
	if wrecked or driver == "police":
		return false
	return super.enter(p)


func exit_point() -> Vector3:
	if is_on_floor():
		return global_position - global_transform.basis.x * 2.0 + Vector3.UP * 0.3
	return global_position - global_transform.basis.x * 3.0 - Vector3.UP * 2.5


func _weapons(_delta: float) -> void:
	pass     # (a passenger can shoot out of the door)


# ---------------------------------------------------------------- the AI police helicopter

## Circle over the suspect, nose towards them, and shoot from the door.
## Returns [wanted velocity (sideways, up, forward), turn].
func _ai(delta: float) -> Array:
	ai_t += delta
	var tgt := Game.player_body()
	var leaving: bool = Game.stars() < 4 or tgt == null or Game.player.dead
	if leaving:
		_leave_t += delta
		if _leave_t > 25.0:
			queue_free()
		return [Vector3(0, CLIMB, TOP_SPEED * 0.8), 0.0]
	_leave_t = 0.0
	var tp: Vector3 = tgt.global_position
	var ring := Vector3(cos(ai_t * 0.22), 0, sin(ai_t * 0.22)) * 32.0
	var goal := tp + ring + Vector3.UP * 34.0
	var hv := Vector3(velocity.x, 0, velocity.z)
	var look := hv * 2.5 if hv.length() > 4.0 else Basis(Vector3.UP, global_rotation.y) * Vector3(0, 0, -10.0)
	# Fly well above the rooftops where we are, where we're heading and where we want to be
	_roof_t -= delta
	if _roof_t <= 0.0:
		_roof_t = 0.4
		_roof = 0.0
		var pts: Array = [goal, global_position, global_position + look, global_position + look * 2.0]
		for k in 8:
			pts.append(global_position + Vector3(cos(k * TAU / 8.0), 0, sin(k * TAU / 8.0)) * 42.0)
		for at: Vector3 in pts:
			var hit := Game.ray(Vector3(at.x, 200.0, at.z), Vector3(at.x, -1.0, at.z), [get_rid()], Game.L_WORLD)
			if hit:
				_roof = maxf(_roof, hit.position.y)
	goal.y = maxf(goal.y, _roof + 14.0)
	var to := goal - global_position
	var yaw_to := atan2(-(tp - global_position).x, -(tp - global_position).z)
	var turn := clampf(wrapf(yaw_to - global_rotation.y, -PI, PI) * 1.5, -1.0, 1.0)
	var local: Vector3 = Basis(Vector3.UP, global_rotation.y).inverse() * Vector3(to.x, 0, to.z)
	var want := Vector3(clampf(local.x * 0.5, -10.0, 10.0), clampf(to.y * 0.6, -CLIMB, CLIMB), clampf(-local.z * 0.5, -TOP_SPEED, TOP_SPEED))
	# Well below where we should be: climb first, then go
	if to.y > 6.0:
		want.x *= 0.25
		want.z *= 0.25
	# Something right in front anyway (a tower we're below): hold back and climb
	var side := look.normalized().cross(Vector3.UP) * 3.5
	for off in [Vector3.ZERO, side, -side]:
		var from: Vector3 = global_position + off
		if not Game.ray(from, from + look + Vector3.DOWN * 3.0, [get_rid()], Game.L_WORLD).is_empty():
			want = Vector3(want.x * 0.3, CLIMB, minf(want.z, 0.0))
			break
	_gun_t -= delta
	if _gun_t <= 0.0:
		_gun_t = randf_range(1.4, 2.4)
		_door_gun(tp + Vector3.UP * 1.0)
	if spot.visible:
		spot.look_at(tp, Vector3.UP if absf((tp - spot.global_position).normalized().y) < 0.99 else Vector3.RIGHT)
	return [want, turn]


## The marksman in the door: a burst at the suspect, if they can see them.
func _door_gun(at: Vector3) -> void:
	var from := global_position + Vector3.UP * 1.0 + global_transform.basis.x * 1.3
	var d := at - from
	if d.length() > 90.0:
		return
	for k in 3:
		var pd := (d.normalized() + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.024).normalized()
		var h := Game.ray(from, from + pd * 110.0, [get_rid()])
		var end: Vector3 = h.position if h else from + pd * 110.0
		Game.tracer(from, end)
		Net.shot(from, end, "ar15" if k == 0 else "", h != null)
		if h:
			Game.bullet_hit(h, 9.0, self)
	Sfx.play("ar15", from, 2.0, 0.95, 30.0)
