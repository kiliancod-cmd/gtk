extends CharacterBody3D
## A car. Driven by the player, by traffic AI along the road grid, or by police AI
## chasing the player. Can be wrecked and blown up.
## The drivetrain has an engine with a torque curve, an automatic gearbox that
## shifts up and down by itself, brakes, tyre grip (handbrake for drifts) and
## air drag, so each kind of car has its own acceleration and top speed.

const NPC = preload("res://scripts/npc.gd")
const Model = preload("res://scripts/car_model.gd")

const COLORS := [Color(0.62, 0.08, 0.08), Color(0.12, 0.27, 0.6), Color(0.92, 0.92, 0.92), Color(0.1, 0.1, 0.11),
	Color(0.55, 0.57, 0.6), Color(0.18, 0.4, 0.28), Color(0.35, 0.36, 0.4), Color(0.55, 0.45, 0.3),
	Color(0.25, 0.3, 0.45), Color(0.8, 0.78, 0.7)]
const SPORTS_COLORS := [Color(0.9, 0.06, 0.06), Color(1.0, 0.78, 0.0), Color(1.0, 0.42, 0.0), Color(0.45, 0.85, 0.1),
	Color(0.0, 0.6, 0.9), Color(0.85, 0.12, 0.55), Color(0.08, 0.08, 0.09), Color(0.96, 0.96, 0.96)]

# Drivetrain per kind of car: idle and redline rpm, the speed (m/s) at redline in
# each gear, acceleration in first gear at full torque, drag, brakes, tyre grip
const SPECS := {
	"car": {"idle": 800.0, "red": 6200.0, "gears": [7.5, 12.5, 17.5, 22.5, 27.5], "a0": 6.0, "drag": 0.0007,
		"brake": 8.5, "grip": 7.5, "shift": 0.38, "steer": 0.6},
	"police": {"idle": 800.0, "red": 6500.0, "gears": [9.0, 15.0, 21.0, 27.0, 33.5], "a0": 6.6, "drag": 0.0006,
		"brake": 9.0, "grip": 8.2, "shift": 0.3, "steer": 0.6},
	"sports": {"idle": 950.0, "red": 7800.0, "gears": [11.0, 17.5, 24.0, 30.5, 37.0, 43.5], "a0": 10.0, "drag": 0.0005,
		"brake": 10.5, "grip": 9.6, "shift": 0.16, "steer": 0.55},
}

var police := false
var sports := false
var style := -1             # body shape, see car_model.gd
var driver := "none"        # none | ai | police | player | remote
var paint := Color.RED
var speed := 0.0            # forward speed, m/s (negative when reversing)
var steer := 0.0
var throttle := 0.0         # what the driver is asking for, -1..1
var health := 100.0
var wrecked := false
var max_speed := 30.0       # roughly; used by the AI and the HUD
var siren_t := 0.0
var smoke_t := 0.0
# Drivetrain
var spec: Dictionary
var gear := 1               # -1 reverse, 1.. forward
var rpm := 800.0
var shift_t := 0.0
var _shift_from_rpm := 0.0
var braking := false
var pv := Vector3.ZERO      # velocity over the ground (x/z)
var _lat_acc := 0.0
var _long_acc := 0.0
var wheelspin := 0.0
var limiter_t := 0.0
var pop_t := 0.0
# Look
var model: Dictionary
var body: Node3D
var wheel_r := 0.34
var wheelbase := 2.7
# Traffic AI
var at := Vector2i.ZERO
var dir := Vector2i(1, 0)
var target := Vector3.ZERO
var stuck_t := 0.0
var reverse_t := 0.0
var deployed := false
# Sound
var engine_lo: AudioStreamPlayer3D
var engine_hi: AudioStreamPlayer3D
var skid: AudioStreamPlayer3D
var siren: AudioStreamPlayer3D
var engine_on := false
var _lo_base := 1500.0
var _hi_base := 4500.0
# Online play (see net.gd)
var net_key := ""
var net_owner := 0
var net_claimed := false
var net_puppet := false
var net_send_once := false
var _net_xf := Transform3D.IDENTITY
var _net_has := false
var _net_yaw := 0.0

# Cars far from the player update less often and skip their looks and sound
var _near := true
var _lod_acc := 0.0
var _lod_off := 0
var _light_state := -1


func _ready() -> void:
	add_to_group("vehicle")
	add_to_group("damageable")
	if police:
		add_to_group("police_car")
		paint = Color(0.95, 0.95, 0.97)
	spec = SPECS["sports" if sports else ("police" if police else "car")]
	var g: Array = spec.gears
	max_speed = g[g.size() - 1] * 0.95
	rpm = spec.idle
	if style < 0:
		style = randi() % (Model.SPORTS_STYLES if sports else Model.STYLES)
	collision_layer = Game.L_VEHICLE
	collision_mask = Game.L_WORLD | Game.L_VEHICLE
	floor_snap_length = 0.5
	floor_max_angle = deg_to_rad(40)
	_lod_off = randi() % 8
	model = Model.build(self, sports, police, style, paint)
	body = model.body
	wheel_r = model.wheel_r
	wheelbase = model.wheelbase
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	var tall := not sports and not police and style >= 2
	bs.size = Vector3(2.0, 1.0, 4.5) if sports else Vector3(1.95, 1.3 if tall else 1.15, 5.1 if style == 3 and not police else 4.5)
	cs.shape = bs
	cs.position.y = bs.size.y * 0.5   # resting on its wheels
	add_child(cs)
	if sports:
		# Played back lower than the real rpm: sounds like a bigger, deeper engine
		_lo_base = 1750.0
		_hi_base = 5900.0
	engine_lo = Sfx.loop(self, "eng_sport_lo" if sports else "eng_car_lo", -80.0, 4.0)
	engine_hi = Sfx.loop(self, "eng_sport_hi" if sports else "eng_car_hi", -80.0, 4.0)
	skid = Sfx.loop(self, "skid", -6.0, 3.0)
	skid.stream_paused = true
	engine_lo.stream_paused = true
	engine_hi.stream_paused = true
	if police:
		siren = Sfx.loop(self, "siren", -4.0, 8.0)
		siren.stream_paused = true
	if driver == "ai" or driver == "police":
		engine_on = true
		_ai_start()


func is_car() -> bool:
	return true


func kind_name() -> String:
	if sports:
		return ["Supercar", "Muscle car"][style % 2]
	if police:
		return "Police car"
	return ["Sedan", "Hatchback", "SUV", "Pickup"][style % 4]


## Gear as shown on the dashboard.
func gear_name() -> String:
	if gear < 0:
		return "R"
	if absf(speed) < 0.3 and absf(throttle) < 0.05:
		return "N" if driver == "none" else "D"
	return str(gear)


# ---------------------------------------------------------------- driving

func _physics_process(delta: float) -> void:
	if net_puppet:
		_net_follow(delta)
		return
	_lod_acc += delta
	var every := _lod_every()
	if every > 1 and (Engine.get_physics_frames() + _lod_off) % every != 0:
		return
	delta = _lod_acc
	_lod_acc = 0.0
	var thr := 0.0
	var steer_in := 0.0
	var hand := false
	if not wrecked:
		match driver:
			"player":
				thr = Input.get_axis("back", "forward")
				steer_in = Input.get_axis("right", "left")
				hand = Input.is_action_pressed("handbrake")
			"ai":
				var r := _ai_traffic(delta)
				thr = r.x
				steer_in = r.y
				hand = r.z > 0.5
			"police":
				var r := _ai_police(delta)
				thr = r.x
				steer_in = r.y
				hand = r.z > 0.5
	throttle = thr
	_drive(thr, steer_in, hand, delta)
	if _near:
		_animate(delta)
	_sound(delta)
	if police and not wrecked:
		siren_t += delta
		var on := driver == "police" and Game.stars() > 0
		var flip := int(siren_t * 6.0) % 2 == 0
		model.beacons[0].visible = on and flip
		model.beacons[1].visible = on and not flip
	if health < 35.0 and not wrecked:
		smoke_t -= delta
		if smoke_t <= 0.0:
			smoke_t = 0.12
			Game.puff(global_position + transform.basis * Vector3(0, 0.9, -1.8), Color(0.2, 0.2, 0.2, 0.7), 0.6, 1.2)


## How many physics ticks between updates: every tick near the player, less
## often far away, and rarely for parked cars nobody is touching.
func _lod_every() -> int:
	if driver == "player" or Game.player == null:
		_near = true
		return 1
	var d2 := global_position.distance_squared_to(Game.player_body().global_position)
	_near = d2 < 80.0 * 80.0
	if driver == "none" and pv.length_squared() < 0.04 and is_on_floor():
		return 2 if d2 < 30.0 * 30.0 else 8
	if d2 < 60.0 * 60.0:
		return 1
	return 2 if d2 < 130.0 * 130.0 else 3


## Torque the engine makes at a given rpm, 0..1 (peaks in the middle of the range).
func _torque(r: float) -> float:
	var x: float = r / spec.red
	if x < 0.6:
		return 0.62 + 0.38 * sin(clampf(x / 0.6, 0.0, 1.0) * PI * 0.5)
	return 1.0 - 0.25 * pow((x - 0.6) / 0.4, 2.0)


func _gear_rpm(g: int, v: float) -> float:
	var gs: Array = spec.gears
	return absf(v) / gs[clampi(g, 1, gs.size()) - 1] * spec.red


func _drive(thr: float, steer_in: float, hand: bool, delta: float) -> void:
	var basis := global_transform.basis
	var fwd := -basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var right := Vector3(-fwd.z, 0, fwd.x)
	var v_long := pv.dot(fwd)
	var v_lat := pv.dot(right)
	var on_floor := is_on_floor()
	var gs: Array = spec.gears
	var red: float = spec.red
	var idle: float = spec.idle
	var accel := 0.0
	braking = false
	# Which way the driver wants to go: brake first, then select drive or reverse
	if gear > 0 and thr < 0.0:
		if v_long > 0.6:
			braking = true
		else:
			gear = -1
	elif gear < 0 and thr > 0.0:
		if v_long < -0.6:
			braking = true
		else:
			gear = 1
	var drive := 0.0
	shift_t = maxf(shift_t - delta, 0.0)
	if gear > 0:
		# Automatic gearbox: shift up early when cruising, late at full throttle;
		# shift down when the engine bogs or when the driver floors it (kickdown)
		var up_at := lerpf(0.5, 0.93, clampf(thr, 0.0, 1.0))
		var cur := _gear_rpm(gear, v_long)
		if shift_t <= 0.0:
			if gear < gs.size() and cur > red * up_at and thr > 0.0:
				_shift(gear + 1)
			elif gear > 1:
				var lower := _gear_rpm(gear - 1, v_long)
				if (cur < red * 0.3 and lower < red * 0.8) or (thr > 0.95 and lower < red * 0.72) or (braking and lower < red * 0.6):
					_shift(gear - 1)
		var target_rpm := maxf(_gear_rpm(gear, v_long), idle)
		if gear == 1 and v_long < gs[0] * 0.3:
			# Clutch slipping while pulling away
			target_rpm = maxf(target_rpm, idle + maxf(thr, 0.0) * (red * 0.45 - idle))
		if shift_t > 0.0:
			target_rpm = lerpf(target_rpm, _shift_from_rpm, shift_t / spec.shift)
		rpm = move_toward(rpm, minf(target_rpm, red), (red * 2.5 if shift_t <= 0.0 else red * 6.0) * delta)
		if thr > 0.0 and not braking and shift_t <= 0.0:
			if _gear_rpm(gear, v_long) >= red * 0.995:
				# Rev limiter
				limiter_t += delta
				drive = 0.0
				rpm = red - (250.0 if int(limiter_t * 28.0) % 2 == 0 else 0.0)
			else:
				limiter_t = 0.0
				drive = thr * _torque(rpm) * spec.a0 * gs[0] / gs[gear - 1]
				if gear == gs.size():
					# Top gear: power tapers off before the redline (no bouncing off the limiter)
					drive *= clampf((0.98 - rpm / red) / 0.08, 0.0, 1.0)
	else:
		var target_rpm := idle + absf(v_long) / 6.5 * red * 0.5
		rpm = move_toward(rpm, target_rpm, red * 2.5 * delta)
		if thr < 0.0 and not braking and v_long > -6.5:
			drive = thr * 2.8
	accel = drive
	# Resistance: air drag, rolling, engine braking when off the throttle
	var resist: float = spec.drag * v_long * v_long + 0.15
	if absf(thr) < 0.05 and gear > 0:
		resist += 0.45 * rpm / red
	if braking:
		resist += spec.brake * absf(thr)
	if hand:
		resist += 5.0
	if v_long != 0.0:
		var before := v_long
		v_long -= signf(v_long) * resist * delta
		if signf(v_long) != signf(before):
			v_long = 0.0
	v_long += accel * delta
	if not engine_on and driver != "none" and not wrecked:
		engine_on = true
	# Wheelspin when a strong car launches hard (smoke and tyre squeal)
	wheelspin = 0.0
	if gear == 1 and thr > 0.85 and v_long < 9.0 and sports:
		wheelspin = 1.0 - v_long / 9.0
	# Steering: real steering angle, smaller at speed; turning limited by grip
	var max_angle: float = lerpf(spec.steer, 0.09, clampf(absf(v_long) / 35.0, 0.0, 1.0))
	steer = move_toward(steer, steer_in, 2.6 * delta)
	var yaw_rate := v_long * tan(steer * max_angle) / wheelbase
	var grip: float = spec.grip
	if hand:
		grip *= 0.3
		yaw_rate *= 1.6
	var max_rate := grip / maxf(absf(v_long), 1.0)
	var sliding_turn := absf(yaw_rate) > max_rate
	yaw_rate = clampf(yaw_rate, -max_rate * 1.15, max_rate * 1.15)
	if on_floor or driver != "player":
		rotate_y(yaw_rate * delta)
	# Tyres pull the sideways part of the motion back in line
	var lat_grip := grip * (1.6 if not hand else 0.35)
	v_lat = move_toward(v_lat, 0.0, lat_grip * delta)
	_long_acc = lerpf(_long_acc, (v_long - pv.dot(fwd)) / maxf(delta, 0.001), 0.15)
	_lat_acc = lerpf(_lat_acc, yaw_rate * v_long, 0.15)
	basis = global_transform.basis
	fwd = -basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	right = Vector3(-fwd.z, 0, fwd.x)
	pv = fwd * v_long + right * v_lat
	var vy := velocity.y - 25.0 * delta
	velocity = Vector3(pv.x, vy, pv.z)
	var speed_before := v_long
	speed = v_long
	move_and_slide()
	if is_on_floor():
		velocity.y = 0.0
	var real := get_real_velocity()
	if get_slide_collision_count() > 0:
		pv = Vector3(real.x, 0, real.z)
	speed = pv.dot(fwd)
	_collisions(fwd, speed_before)
	if absf(speed) > 4.0 and not wrecked:
		_run_over(fwd)
	skidding = (absf(v_lat) > 2.2 or sliding_turn and absf(v_long) > 12.0 or (braking and absf(v_long) > 10.0 and absf(thr) > 0.9) or wheelspin > 0.2 or (hand and absf(v_long) > 6.0)) and on_floor


var skidding := false


func _shift(to: int) -> void:
	var up := to > gear
	_shift_from_rpm = rpm
	gear = to
	shift_t = spec.shift
	# Sports cars crackle on the way up
	if up and sports and throttle > 0.7 and model.exhaust.size() > 0:
		var ex: Vector3 = global_transform * model.exhaust[0]
		Sfx.play("pop", ex, -4.0, 1.0, 6.0)
		Game.puff(ex, Color(1.0, 0.55, 0.15, 0.9), 0.25, 0.12, true)


func push(v: Vector3) -> void:
	pv += Vector3(v.x, 0, v.z)


func _collisions(fwd: Vector3, v_before: float) -> void:
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var n := c.get_normal()
		if absf(n.y) > 0.6:
			continue
		var impact := absf(v_before) * absf(fwd.dot(n))
		if impact < 4.0:
			continue
		var col = c.get_collider()
		if impact > 7.0:
			Sfx.play("crash", c.get_position(), clampf(impact * 0.4 - 6.0, -8.0, 6.0), 1.0, 8.0)
			take_damage(impact * 1.3, col, c.get_position())
			if driver == "player":
				Game.cam_rig.shake(clampf(impact / 30.0, 0.1, 0.6))
		if col and col.has_method("is_car") and impact > 6.0:
			col.take_damage(impact * 1.5, self, c.get_position())
			col.push(fwd * v_before * 0.4)
		# Fast enough to smash straight through a wall
		if impact > 20.0 and col and col.has_method("destroy_sphere"):
			col.destroy_sphere(c.get_position() + fwd * 0.5, 1.8)
			Net.voxel_op("s", col.index, c.get_position() + fwd * 0.5, Vector3(1.8, 0, 0))
			if driver == "player":
				Game.crime(0.3)
			pv = fwd * v_before * 0.7
		else:
			pv *= 0.35
		speed = pv.dot(fwd)
		break


func _run_over(fwd: Vector3) -> void:
	if not _near:
		return
	var front := global_position + fwd * 1.6 * signf(speed)
	for n in get_tree().get_nodes_in_group("npc"):
		if n.dead:
			continue
		if n.global_position.distance_squared_to(front) < 4.84:
			n.take_damage(absf(speed) * 7.0, Game.player if driver == "player" else self)
	var p := Game.player
	if driver != "player" and p and not p.dead and p.vehicle == null:
		if p.global_position.distance_to(front) < 2.0:
			p.take_damage(absf(speed) * 3.0, self)
	if driver == "player":
		for rp in get_tree().get_nodes_in_group("remote_player"):
			if rp.global_position.distance_to(front) < 2.2:
				rp.hit_by_car(absf(speed) * 3.0)


# ---------------------------------------------------------------- look

func _animate(delta: float) -> void:
	if wrecked:
		return
	# Wheels roll with the car, the front ones steer
	var spin := speed / wheel_r * delta
	var max_angle: float = lerpf(spec.steer, 0.09, clampf(absf(speed) / 35.0, 0.0, 1.0))
	for w in model.wheels:
		var extra := wheelspin * 30.0 * delta if not w.front else 0.0
		w.spin.rotate_x(-spin - extra)
		if w.front:
			w.pivot.rotation.y = steer * max_angle
	# The body leans in corners and dips when braking
	var roll := clampf(-_lat_acc * 0.007, -0.07, 0.07)
	var pitch := clampf(_long_acc * 0.006, -0.05, 0.04)
	body.rotation.z = lerpf(body.rotation.z, roll, clampf(6.0 * delta, 0, 1))
	body.rotation.x = lerpf(body.rotation.x, pitch, clampf(6.0 * delta, 0, 1))
	# Brake and reverse lights
	var brake_on := braking or (driver != "none" and absf(speed) < 0.3 and absf(throttle) < 0.05)
	var rev_on := gear < 0 and driver != "none"
	var ls := (1 if brake_on else 0) + (2 if rev_on else 0)
	if ls != _light_state:
		_light_state = ls
		for t in model.tail:
			t.material_override = Model.light_mat(Color(1.0, 0.05, 0.03), 4.0) if brake_on else Model.light_mat(Color(0.6, 0.02, 0.02), 0.9)
		for r in model.reverse:
			r.material_override = Model.light_mat(Color(1, 1, 1), 2.5) if rev_on else r.get_meta("off")
	if wheelspin > 0.3 and is_on_floor():
		smoke_t -= delta
		if smoke_t <= 0.0:
			smoke_t = 0.05
			for s in [-0.8, 0.8]:
				Game.puff(global_transform * Vector3(s, 0.3, wheelbase * 0.5), Color(0.85, 0.85, 0.85, 0.6), 0.7, 0.9)


func _sound(delta: float) -> void:
	if wrecked:
		engine_lo.stream_paused = true
		engine_hi.stream_paused = true
		skid.stream_paused = true
		if siren:
			siren.stream_paused = true
		return
	var running := engine_on and (driver != "none" or absf(speed) > 0.5)
	if not running and driver == "none" and absf(speed) < 0.5:
		engine_on = false
		rpm = spec.idle
	# Too far away to hear: don't spend time on it
	if not _near:
		running = false
	engine_lo.stream_paused = not running
	engine_hi.stream_paused = not running
	if running:
		_engine_mix(rpm, maxf(throttle, 0.0), shift_t > 0.0)
		# Sports cars crackle when you lift off at high revs
		if sports and throttle < 0.05 and rpm > spec.red * 0.55:
			pop_t -= delta
			if pop_t <= 0.0:
				pop_t = randf_range(0.06, 0.25)
				if model.exhaust.size() > 0:
					Sfx.play("pop", global_transform * model.exhaust[randi() % model.exhaust.size()], -10.0, randf_range(0.85, 1.2), 5.0)
	skid.stream_paused = not (skidding and _near)
	if siren:
		siren.stream_paused = not (driver == "police" and Game.stars() > 0)


## Two engine recordings, one made at low rpm and one at high rpm, are pitched to
## the current rpm and faded into each other. More throttle: louder and harsher.
func _engine_mix(r: float, load: float, shifting: bool) -> void:
	var near := driver == "player"
	var base := (-1.0 if near else -9.0) + (2.0 if sports else 0.0)
	var w := clampf((r - _lo_base * 1.25) / (_hi_base * 0.85 - _lo_base * 1.25), 0.0, 1.0)
	var loud := 0.45 + 0.55 * load
	if shifting:
		loud *= 0.55
	if limiter_t > 0.0 and load > 0.5:
		loud *= 0.8
	engine_lo.pitch_scale = clampf(r / _lo_base, 0.3, 4.0)
	engine_hi.pitch_scale = clampf(r / _hi_base, 0.3, 4.0)
	engine_lo.volume_db = base + linear_to_db(maxf((1.0 - w) * loud, 0.0001))
	engine_hi.volume_db = base + linear_to_db(maxf(w * loud * (0.75 + 0.35 * load), 0.0001))


# ---------------------------------------------------------------- AI

func _ai_start() -> void:
	at = Game.city.nearest_intersection(global_position)
	var opts := _dirs_from(at, Vector2i.ZERO)
	dir = opts.pick_random()
	_set_target()


func _dirs_from(p: Vector2i, came: Vector2i) -> Array:
	var r: Array = []
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if Game.city.in_grid(p + d) and d != -came:
			r.append(d)
	if r.is_empty():
		r.append(-came)
	return r


func _set_target() -> void:
	var nxt := at + dir
	var dv := Vector3(dir.x, 0, dir.y)
	target = Game.city.intersection(nxt) + dv.cross(Vector3.UP) * 3.0


## Returns Vector3(throttle, steer, brake)
func _ai_traffic(delta: float) -> Vector3:
	var to := target - global_position
	to.y = 0
	if to.length() < 5.0:
		at = at + dir
		dir = _dirs_from(at, dir).pick_random()
		_set_target()
		to = target - global_position
		to.y = 0
	var steer_v := _steer_to(to)
	var want := 11.0 if absf(steer_v) < 0.4 else 6.0
	# Stop for anything in the way
	var fwd := -global_transform.basis.z
	var from := global_position + Vector3.UP * 0.8 + fwd * 2.3
	var hit := Game.ray(from, from + fwd * 8.0, [get_rid()], Game.L_CHAR | Game.L_VEHICLE)
	if hit:
		stuck_t += delta
		if stuck_t < 4.0:
			return Vector3(0, steer_v, 1)
		if stuck_t > 6.0:
			stuck_t = 0.0
	else:
		stuck_t = 0.0
	return Vector3(clampf((want - speed) / 3.0, -1.0, 1.0), steer_v, 0)


func _ai_police(delta: float) -> Vector3:
	if Game.stars() == 0 or not Game.player_alive():
		driver = "ai"
		_chasing_roads = false
		_ai_start()
		return Vector3.ZERO
	var tgt := Game.player_body()
	var to := tgt.global_position - global_position
	to.y = 0
	var d := to.length()
	# Far away or behind buildings: follow the roads towards the player
	var direct := d < 28.0
	if not direct and d < 80.0:
		var eye := global_position + Vector3.UP
		direct = Game.ray(eye, tgt.global_position + Vector3.UP, [get_rid()], Game.L_WORLD) == null
	var near_turn := false
	if not direct:
		var flat := target - global_position
		flat.y = 0
		if not _chasing_roads or flat.length() < 6.0:
			_next_road_target(tgt.global_position)
			flat = target - global_position
			flat.y = 0
		near_turn = flat.length() < 22.0
		to = flat
	else:
		_chasing_roads = false
	if reverse_t > 0.0:
		reverse_t -= delta
		return Vector3(-1, -_steer_to(to), 0)
	# On foot and close: stop and send the officers out
	if Game.player.vehicle == null and d < 16.0:
		if absf(speed) < 1.0 and not deployed:
			_deploy()
		return Vector3(0, 0, 1)
	if absf(speed) < 1.5:
		stuck_t += delta
		if stuck_t > 1.5:
			stuck_t = 0.0
			reverse_t = 2.0
			_chasing_roads = false
	else:
		stuck_t = 0.0
	var steer_v := _steer_to(to)
	var want := 26.0
	if absf(steer_v) > 0.75:
		want = 6.0
	elif absf(steer_v) > 0.3 or near_turn:
		want = 11.0
	return Vector3(clampf((want - speed) / 3.0, -1.0, 1.0), steer_v, 0)


var _chasing_roads := false


## Pick the next intersection to drive to: the neighbour closest to the player.
func _next_road_target(goal: Vector3) -> void:
	if not _chasing_roads:
		_chasing_roads = true
		at = Game.city.nearest_intersection(global_position)
		target = Game.city.intersection(at)
		if global_position.distance_to(target) > 8.0:
			# Behind us? Carry on to the intersection in front instead of turning round
			var fwd := -global_transform.basis.z
			if fwd.dot(target - global_position) < 0.0:
				var step := Vector2i(int(signf(fwd.x)), 0) if absf(fwd.x) > absf(fwd.z) else Vector2i(0, int(signf(fwd.z)))
				if Game.city.in_grid(at + step):
					at += step
					target = Game.city.intersection(at)
			return
	var best := at
	var best_d := INF
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var n: Vector2i = at + d
		if not Game.city.in_grid(n):
			continue
		var dd: float = Game.city.intersection(n).distance_to(goal)
		if dd < best_d:
			best_d = dd
			best = n
	at = best
	target = Game.city.intersection(at)


func _steer_to(to: Vector3) -> float:
	var want := atan2(-to.x, -to.z)
	var diff := wrapf(want - global_rotation.y, -PI, PI)
	return clampf(diff * 2.0, -1.0, 1.0)


func _deploy() -> void:
	deployed = true
	driver = "none"
	for side in [-1.0, 1.0]:
		var cop := NPC.new()
		cop.is_cop = true
		cop.position = global_position + global_transform.basis.x * side * 2.2 + Vector3.UP * 0.3
		get_parent().add_child(cop)
		cop.state = "chase"


# ---------------------------------------------------------------- entering

func enter(p: Node) -> bool:
	if wrecked:
		return false
	if driver == "ai" or driver == "police":
		var guy := NPC.new()
		guy.is_cop = police
		guy.position = exit_point()
		get_parent().add_child(guy)
		if police:
			Game.crime(1.2, "Stole a police car")
		else:
			Game.crime(0.6, "Carjacking")
			guy.panic(global_position)
	elif deployed and police:
		Game.crime(1.0, "Stole a police car")
	if not engine_on:
		Sfx.play("starter_sport" if sports else "starter", global_position, -3.0, 1.0, 5.0)
		engine_on = true
		rpm = spec.idle * 1.6
	driver = "player"
	return true


func leave() -> void:
	driver = "none"
	net_send_once = true


func exit_point() -> Vector3:
	return global_position - global_transform.basis.x * 2.2 + Vector3.UP * 0.3


# ---------------------------------------------------------------- damage

func take_damage(amount: float, src: Node, _pos = null) -> void:
	if wrecked:
		return
	if not Net.owns(self):
		# Another player's car: their game keeps track of its damage
		if Net.caused_by_me(src):
			Net.vehicle_damage(self, amount)
		return
	health -= amount
	if health <= 0.0:
		_blow_up(src)


func _blow_up(src: Node) -> void:
	var was_player := driver == "player"
	net_wreck()
	Net.vehicle_wrecked(self)
	var killer: Node = src
	if was_player:
		Game.player.die()
	Game.explode(global_position + Vector3.UP, 3.0, 90.0, killer)
	await get_tree().create_timer(45.0).timeout
	if is_instance_valid(self) and net_key == "" and Game.player and global_position.distance_to(Game.player.global_position) > 60.0:
		queue_free()


## Burnt-out look, no explosion (online: the owner's explosion is sent separately).
func net_wreck() -> void:
	wrecked = true
	pv *= 0.3
	speed *= 0.3
	var burnt := Game.mat(Color(0.12, 0.1, 0.09))
	var mm: MeshInstance3D = model.merged
	for i in mm.mesh.get_surface_count():
		var m := mm.mesh.surface_get_material(i)
		if m is StandardMaterial3D and (m as StandardMaterial3D).clearcoat_enabled:
			mm.set_surface_override_material(i, burnt)
	for l in model.head + model.tail + model.beacons:
		l.visible = false
	for w in model.wheels:
		w.spin.visible = randf() < 0.6
	body.rotation = Vector3(randf_range(-0.04, 0.04), 0, randf_range(-0.05, 0.05))
	body.position.y = -0.12
	driver = "none"
	engine_on = false
	remove_from_group("damageable")
	_sound(0.0)


# ---------------------------------------------------------------- online copies

func net_set_puppet(on: bool) -> void:
	net_puppet = on
	if on:
		driver = "remote"
	elif driver == "remote":
		driver = "none"
		speed = 0.0
	velocity = Vector3.ZERO


func net_target(xf: Transform3D, spd: float, thr: float) -> void:
	_net_xf = xf
	speed = spd
	throttle = thr
	_net_has = true


func _net_follow(delta: float) -> void:
	if not _net_has:
		return
	if global_position.distance_to(_net_xf.origin) > 20.0:
		global_transform = _net_xf
	else:
		global_transform = global_transform.interpolate_with(_net_xf, clampf(14.0 * delta, 0.0, 1.0))
	# Steering and gear worked out from how it moves
	var yaw := global_rotation.y
	var yaw_rate := wrapf(yaw - _net_yaw, -PI, PI) / maxf(delta, 0.001)
	_net_yaw = yaw
	if absf(speed) > 1.0:
		var max_angle: float = lerpf(spec.steer, 0.09, clampf(absf(speed) / 35.0, 0.0, 1.0))
		steer = clampf(atan(yaw_rate * wheelbase / speed) / max_angle, -1.0, 1.0)
	gear = -1 if speed < -0.3 else 1
	if gear > 0:
		var gs: Array = spec.gears
		while gear < gs.size() and _gear_rpm(gear, speed) > spec.red * (0.5 + 0.4 * maxf(throttle, 0.0)):
			gear += 1
	rpm = move_toward(rpm, maxf(_gear_rpm(gear, speed) if gear > 0 else spec.idle, spec.idle), spec.red * 3.0 * delta)
	braking = throttle < -0.1 and speed > 0.6
	_lat_acc = yaw_rate * speed
	engine_on = not wrecked and (driver == "remote" or absf(speed) > 0.5)
	_animate(delta)
	_sound(delta)
	if absf(speed) > 4.0 and not wrecked:
		_run_over(-global_transform.basis.z)
