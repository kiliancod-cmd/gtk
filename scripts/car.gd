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
# each gear, acceleration in first gear at full torque, drag, brakes, tyre grip,
# and weight (1 = an ordinary car: a lighter car is shoved further in a crash and
# shoves others less)
const SPECS := {
	"car": {"idle": 800.0, "red": 6200.0, "gears": [7.5, 12.5, 17.5, 22.5, 27.5], "a0": 6.0, "drag": 0.0007,
		"brake": 8.5, "grip": 7.5, "shift": 0.38, "steer": 0.6},
	"police": {"idle": 800.0, "red": 6500.0, "gears": [9.5, 16.0, 22.5, 29.0, 36.0], "a0": 7.3, "drag": 0.00055,
		"brake": 9.6, "grip": 9.0, "shift": 0.28, "steer": 0.6},
	"van": {"idle": 700.0, "red": 5200.0, "gears": [7.0, 12.0, 17.0, 22.5, 28.0], "a0": 4.8, "drag": 0.0011,
		"brake": 7.5, "grip": 6.9, "shift": 0.42, "steer": 0.62},
	"sports": {"idle": 950.0, "red": 7800.0, "gears": [11.0, 17.5, 24.0, 30.5, 37.0, 43.5], "a0": 10.0, "drag": 0.0005,
		"brake": 10.5, "grip": 9.6, "shift": 0.16, "steer": 0.55},
	# The hypercar is all carbon fibre: a quarter lighter, so it pulls harder,
	# stops shorter and turns in sharper, but gets knocked about more
	"hyper": {"idle": 1000.0, "red": 8600.0, "gears": [12.5, 20.0, 27.5, 35.0, 42.5, 50.5, 59.0], "a0": 15.5, "drag": 0.00042,
		"brake": 13.8, "grip": 11.8, "shift": 0.09, "steer": 0.53, "mass": 0.75},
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
var siren_on := false          # a cop player switched the siren and lights on (Q)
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
var flat := 0.0               # tyres shredded by a spike strip (0 to 1)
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
var net_ai_drv := ""          # a copy of someone else's traffic ("ai") or police ("police") car
var net_engine := true        # (a copy) the engine is running
var _net_far := 0

# Cars far from the player update less often and skip their looks and sound
var _near := true
var _lod_acc := 0.0
var _lod_off := 0
var _light_state := -1


func _ready() -> void:
	add_to_group("vehicle")
	add_to_group("damageable")
	var van := style == Model.SWAT or style == Model.CASH_VAN
	if police:
		add_to_group("police_car")
		paint = Color(0.07, 0.09, 0.16) if style == Model.SWAT else (Color(0.11, 0.11, 0.12) if style == Model.UNMARKED else Color(0.95, 0.95, 0.97))
	elif style == Model.CASH_VAN:
		paint = Color(0.3, 0.34, 0.31)
	spec = SPECS["van" if van else ("hyper" if sports and style == Model.HYPER else ("sports" if sports or style == Model.UNMARKED else ("police" if police else "car")))]
	if van:
		health = 300.0 if style == Model.SWAT else 450.0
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
	var tall := not sports and not police and style >= 2 and style < 10
	bs.size = Vector3(2.0, 1.0, 4.5) if sports or style == Model.UNMARKED else Vector3(1.95, 1.3 if tall else 1.15, 5.1 if style == 3 and not police else 4.5)
	if van:
		bs.size = Vector3(2.15, 2.0, 5.7)
	cs.shape = bs
	cs.position.y = bs.size.y * 0.5   # resting on its wheels
	add_child(cs)
	var deep := sports or style == Model.UNMARKED
	if deep:
		# Played back lower than the real rpm: sounds like a bigger, deeper engine
		_lo_base = 1750.0
		_hi_base = 5900.0
	elif van:
		_lo_base = 1800.0
		_hi_base = 5600.0
	engine_lo = Sfx.loop(self, "eng_sport_lo" if deep else "eng_car_lo", -80.0, 4.0)
	engine_hi = Sfx.loop(self, "eng_sport_hi" if deep else "eng_car_hi", -80.0, 4.0)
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
		return "Hypercar" if style == Model.HYPER else ["Supercar", "Muscle car"][style % 2]
	if style == Model.SWAT:
		return "SWAT van"
	if style == Model.UNMARKED:
		return "Unmarked car"
	if style == Model.CASH_VAN:
		return "Cash van"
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
				if police and Net.my_team == "cop" and Input.is_action_just_pressed("siren"):
					siren_on = not siren_on
					net_send_once = true
					Game.say("Siren on" if siren_on else "Siren off")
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
	_beacons(delta)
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
	if net_key != "" and Net.active:
		var o: float = Net.nearest_other(global_position)[1]
		d2 = minf(d2, o * o)     # someone else is watching it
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
	accel = drive * (1.0 - 0.5 * flat)
	# Resistance: air drag, rolling, engine braking when off the throttle
	var resist: float = spec.drag * v_long * v_long + 0.15 + flat * (1.2 + absf(v_long) * 0.06)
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
	var max_angle := _max_angle(v_long)
	# The player's car answers the wheel a little quicker than the traffic
	if flat > 0.0 and absf(v_long) > 2.0:
		# Shredded tyres: the car wanders and shudders
		steer_in = clampf(steer_in + sin(Game.now() * 2.3) * 0.25 * flat, -1.0, 1.0)
	steer = move_toward(steer, steer_in, (3.2 if driver == "player" else 2.6) * delta)
	var yaw_rate := v_long * tan(steer * max_angle) / wheelbase
	# Wet roads (rain) and shredded tyres hold less
	var grip: float = spec.grip * (1.0 - 0.38 * Game.wet) * (1.0 - 0.4 * flat)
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
	pv += Vector3(v.x, 0, v.z) / float(spec.get("mass", 1.0))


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
		# Lamp posts bend and sway; the car loses some speed and gets a dent, never more
		var lamp: int = Game.city.lamp_index(col, c.get_collider_shape_index()) if col else -1
		if lamp >= 0:
			if Game.city.hit_lamp(lamp, fwd * v_before):
				var dent := minf(clampf(impact * 0.35, 1.0, 8.0), maxf(health - 20.0, 0.0))
				if dent > 0.0:
					take_damage(dent, col, c.get_position())
				pv *= 0.6
				if Game.city.lamps[lamp].down:
					# It went over: carry on through at the lower speed
					speed = pv.dot(fwd)
					velocity = pv
					break
				if driver == "player":
					Game.cam_rig.shake(clampf(impact / 50.0, 0.05, 0.3))
			speed = pv.dot(fwd)
			break
		if impact > 7.0:
			Sfx.play("crash", c.get_position(), clampf(impact * 0.4 - 6.0, -8.0, 6.0), 1.0, 8.0)
			take_damage(impact * 1.3, col, c.get_position())
			if driver == "player":
				Game.cam_rig.shake(clampf(impact / 30.0, 0.1, 0.6))
		if col and col.has_method("is_car") and impact > 6.0:
			col.take_damage(impact * 1.5, self, c.get_position())
			col.push(fwd * v_before * 0.4 * float(spec.get("mass", 1.0)))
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
		if n.dead or n.state == "seated":
			continue
		if n.global_position.distance_squared_to(front) < 4.84:
			n.take_damage(absf(speed) * 7.0, Game.player if driver == "player" else self)
	var p := Game.player
	if driver != "player" and p and not p.dead and p.in_car() == null:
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
	var max_angle := _max_angle(speed)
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
		siren.stream_paused = not siren_active()


## Two engine recordings, one made at low rpm and one at high rpm, are pitched to
## the current rpm and faded into each other. More throttle: louder and harsher.
func _engine_mix(r: float, load: float, shifting: bool) -> void:
	var near := driver == "player"
	var base := (-3.0 if near else -11.0) + (2.0 if sports else 0.0)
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
	next_dir = _dirs_from(at + dir, dir).pick_random()
	_avoid_want = 0.0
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
	target = Game.city.intersection(nxt) + dv.cross(Vector3.UP) * LANE_R


const BLOCK := 40.0         # distance between intersections (city.gd B)
const LANE_R := 3.0         # our lane: this far right of the road's centre line
const CW := 7.6             # crosswalks: this far out from each intersection

var next_dir := Vector2i(1, 0)   # where the AI turns at the next intersection
var ai_state := ""          # cruise | yield | queue | wait | pass  (for tests)
var avoid := 0.0            # how far left of our lane we have pulled out to pass, m
var _avoid_want := 0.0
var _avoid_back_t := 0.0
var _passing: Object = null
var _pass_t := 0.0
var _pass_seen := false
var _wedged_t := 0.0
var _pass_check_t := 0.0
var _blocked_t := 0.0
var _cw_t := 0.0
var _cw_stop := INF         # distance to the stop line of a crosswalk with people on it
var _cw_wait := 0.0
var _cw_ignore_t := 0.0
var _cw_q: PhysicsShapeQueryParameters3D


## Traffic driving. Keeps to the right lane, gives way at crosswalks, queues
## behind moving traffic and pulls out to pass anything that blocks the lane
## (parked or wrecked cars, rubble, someone standing in the road).
## Returns Vector3(throttle, steer, brake)
func _ai_traffic(delta: float) -> Vector3:
	var to := target - global_position
	to.y = 0
	if to.length() < 5.0:
		at = at + dir
		dir = next_dir
		next_dir = _dirs_from(at + dir, dir).pick_random()
		_set_target()
		_cw_t = 0.0
		_avoid_want = 0.0
		_passing = null
	var dv := Vector3(dir.x, 0, dir.y)
	var right := dv.cross(Vector3.UP)
	var start: Vector3 = Game.city.intersection(at)
	var along := (global_position - start).dot(dv)
	var fwd := -global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()

	# Pull out to pass, and back in once our lane is clear beside and ahead of us
	avoid = move_toward(avoid, _avoid_want, 2.5 * delta)
	if _avoid_want > 0.0:
		_pass_t += delta
		if not _lane_clear(start, dv, right, LANE_R, along - 3.0, along + 12.0):
			_pass_seen = true
			_avoid_back_t = 0.0
		elif _pass_seen or _pass_t > 4.0:
			_avoid_back_t += delta
			if _avoid_back_t > 0.4:
				_avoid_want = 0.0
				_passing = null
		# Wedged against it? Back up a little and try again
		if absf(speed) < 0.3 and reverse_t <= 0.0:
			_wedged_t += delta
			if _wedged_t > 1.2:
				_wedged_t = 0.0
				reverse_t = 2.0
		else:
			_wedged_t = 0.0

	# Steer at a point on our lane a little ahead, or at the next turn
	var aim: Vector3
	if along < BLOCK - 14.0:
		var ahead := 6.0 if _avoid_want > 0.0 or avoid > 0.5 else 10.0
		aim = start + dv * (maxf(along, 0.0) + ahead) + right * (LANE_R - avoid)
	else:
		aim = target - right * avoid
	var steer_v := _steer_to(aim - global_position)
	var want := 11.0 if absf(steer_v) < 0.4 else 6.0
	if next_dir != dir and along > BLOCK - 22.0:
		want = minf(want, 7.0)
	if avoid > 0.2 or _avoid_want > 0.0:
		want = minf(want, 4.5)
	if reverse_t > 0.0:
		reverse_t -= delta
		ai_state = "pass"
		return Vector3(-0.6, -steer_v, 0)

	# People on a crosswalk ahead: stop at the line until they are across
	_cw_ignore_t -= delta
	_cw_t -= delta
	if _cw_t <= 0.0:
		_cw_t = 0.2
		_cw_stop = _crosswalk_stop(start, dv, along + 2.3)
	else:
		_cw_stop -= maxf(speed, 0.0) * delta
	var yielding := false
	if _cw_stop < 30.0 and _cw_ignore_t <= 0.0:
		var ok_speed := sqrt(2.0 * 3.0 * maxf(_cw_stop, 0.0))
		if ok_speed < want:
			want = ok_speed
			yielding = true
	if yielding and absf(speed) < 0.5:
		_cw_wait += delta
		if _cw_wait > 12.0:
			# Someone is just standing on it: edge past (the ray below still stops us)
			_cw_ignore_t = 5.0
			_cw_wait = 0.0
	elif not yielding:
		_cw_wait = 0.0

	# Anything right in front of us?
	var from := global_position + Vector3.UP * 0.8 + fwd * 2.3
	# (stop well back from something we will have to drive round, so there is
	# room to pull out; queue closer behind moving traffic)
	var look := clampf(9.0 + absf(speed) * 0.8, 11.0, 17.0)
	var hit := Game.ray(from, from + fwd * look, [get_rid()], Game.L_CHAR | Game.L_VEHICLE | Game.L_DEBRIS | Game.L_WORLD)
	var block := _blocker(hit)
	if block != "" and hit.collider == _passing:
		block = ""
	if block == "traffic" and from.distance_to(hit.position) > clampf(4.0 + absf(speed) * 0.8, 6.0, 14.0):
		block = ""
	match block:
		"":
			_blocked_t = 0.0
		"traffic":
			_blocked_t = 0.0
			ai_state = "queue"
			return Vector3(0, steer_v, 1)
		_:
			_blocked_t += delta
			ai_state = "wait"
			var patience := 6.0 if block == "person" else 1.0
			if _blocked_t > patience:
				_pass_check_t -= delta
				if _pass_check_t <= 0.0:
					_pass_check_t = 0.4
					_try_pass(start, dv, right, along, hit.collider)
			return Vector3(0, steer_v, 1)

	ai_state = "pass" if _avoid_want > 0.0 else ("yield" if yielding else "cruise")
	if want < 0.8:
		return Vector3(0, steer_v, 1)
	var thr := clampf((want - speed) / 3.0, -1.0, 1.0)
	if speed < 0.5:
		thr = maxf(thr, 0.0)
	return Vector3(thr, steer_v, 0)


## What a ray hit means for traffic: "" (nothing that matters), "person",
## "traffic" (a moving or queueing car: wait behind it) or "thing" (go round it).
func _blocker(hit: Dictionary) -> String:
	if hit.is_empty():
		return ""
	var c = hit.collider
	if not (c is CollisionObject3D):
		return ""
	if c.collision_layer & Game.L_CHAR:
		return "person"
	if c.collision_layer & Game.L_VEHICLE:
		if c.get("wrecked"):
			return "thing"
		var s = c.get("speed")
		if s != null and absf(s) > 1.0:
			return "traffic"
		if c.has_method("ai_drv") and c.ai_drv() in ["ai", "police"] and c.get("_blocked_t") < 8.0:
			return "traffic"
		return "thing"
	# Walls, rubble, fallen pieces of building: only when they are on the road
	return "thing" if _on_road(hit.position) else ""


func _on_road(p: Vector3) -> bool:
	return fposmod(p.x + 6.0, BLOCK) < 12.0 or fposmod(p.z + 6.0, BLOCK) < 12.0


## Is a strip of road (a car's width, at `lat` m right of the centre line)
## free between two distances along this block?
func _lane_clear(start: Vector3, dv: Vector3, right: Vector3, lat: float, a0: float, a1: float, ignore: Object = null) -> bool:
	var ex: Array = [get_rid()]
	if ignore is CollisionObject3D:
		ex.append(ignore.get_rid())
	for side in [-0.95, 0.95]:
		var p0: Vector3 = start + dv * a0 + right * (lat + side) + Vector3.UP * 0.8
		var p1: Vector3 = start + dv * a1 + right * (lat + side) + Vector3.UP * 0.8
		var h := Game.ray(p0, p1, ex, Game.L_CHAR | Game.L_VEHICLE | Game.L_DEBRIS | Game.L_WORLD)
		if not h.is_empty() and (h.collider.collision_layer & (Game.L_CHAR | Game.L_VEHICLE) or _on_road(h.position)):
			return false
	return true


## Find a way past whatever blocks our lane: further and further left,
## and only into the oncoming half when nothing is coming.
func _try_pass(start: Vector3, dv: Vector3, right: Vector3, along: float, what: Object) -> void:
	for a in [3.0, 4.5, 6.5]:
		var lat: float = LANE_R - a
		if not _lane_clear(start, dv, right, lat, along + 1.0, along + 18.0):
			continue
		if lat < 1.6 and _oncoming(start, dv, right, along):
			return
		_avoid_want = a
		_avoid_back_t = 0.0
		_pass_t = 0.0
		_pass_seen = false
		_wedged_t = 0.0
		_passing = what
		_blocked_t = 0.0
		return


func _oncoming(start: Vector3, dv: Vector3, right: Vector3, along: float) -> bool:
	for v in get_tree().get_nodes_in_group("vehicle"):
		if v == self:
			continue
		var rel: Vector3 = v.global_position - start
		var ah := rel.dot(dv) - along
		var lat := rel.dot(right)
		if ah < -3.0 or ah > 55.0 or lat > 0.5 or lat < -7.0:
			continue
		var s = v.get("speed")
		if s != null and absf(s) > 1.0 and (-v.global_transform.basis.z).dot(dv) < -0.5:
			return true
	return false


## Distance from our front bumper to the stop line of the nearest crosswalk
## ahead that has someone on it (INF when they are all clear).
func _crosswalk_stop(start: Vector3, dv: Vector3, front: float) -> float:
	var ahead: Array = []
	for cw in [CW, BLOCK - CW]:
		ahead.append([start + dv * cw, dv, cw - 1.2 - 1.2 - front])
	var nd := Vector3(next_dir.x, 0, next_dir.y)
	ahead.append([Game.city.intersection(at + dir) + nd * CW, nd, BLOCK - front + CW - 2.4])
	for c in ahead:
		var d: float = c[2]
		if d < -1.0:
			continue   # already on it or past it
		if d > 28.0:
			break
		if _people_on(c[0], c[1]):
			return d
	return INF


func _people_on(center: Vector3, axis: Vector3) -> bool:
	if _cw_q == null:
		var box := BoxShape3D.new()
		box.size = Vector3(13.2, 2.0, 3.2)   # across the road, height, along it
		_cw_q = PhysicsShapeQueryParameters3D.new()
		_cw_q.shape = box
		_cw_q.collision_mask = Game.L_CHAR
	_cw_q.transform = Transform3D(Basis.looking_at(axis, Vector3.UP), center + Vector3.UP)
	for r in Game.world.get_world_3d().direct_space_state.intersect_shape(_cw_q, 4):
		var c = r.collider
		if c and not c.get("dead"):
			return true
	return false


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
	if Game.player.in_car() == null and d < 16.0:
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


## Over a spike strip: the tyres are done for (until the car is fixed).
func puncture() -> void:
	if flat > 0.0 or wrecked:
		return
	flat = 1.0
	Sfx.play("clang", global_position, 0.0, 1.8, 10.0)
	Sfx.play("shotgun", global_position, -6.0, 1.6, 10.0)
	if driver == "player":
		Game.say("Spike strip! Your tyres are shredded: the car is slow and wanders. Get another one.")
		Game.hud.big_text("TYRES SHREDDED", 1.5)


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
	if ai_drv() == "ai" or ai_drv() == "police":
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


## How far the front wheels turn at this speed. The player's car turns a
## touch sharper (6% more lock, and a bit more left at high speed).
func _max_angle(v: float) -> float:
	var t := clampf(absf(v) / 35.0, 0.0, 1.0)
	if driver == "player":
		return lerpf(spec.steer * 1.06, 0.1, t)
	return lerpf(spec.steer, 0.09, t)


## AI police on a chase, or a cop player who switched them on.
func siren_active() -> bool:
	return police and not wrecked and (siren_on or (driver == "police" and Game.stars() > 0))


func _beacons(delta: float) -> void:
	if not police or wrecked:
		return
	siren_t += delta
	var on := siren_active()
	var flip := int(siren_t * 6.0) % 2 == 0
	model.beacons[0].visible = on and flip
	model.beacons[1].visible = on and not flip


## Who is driving: "ai" (traffic), "police", "player", "none"; for a copy of
## someone else's car, who drives it on their computer.
func ai_drv() -> String:
	return net_ai_drv if driver == "remote" else driver


## Online: the siren, who drives it and the engine ride along with the car's position.
func net_aux() -> Vector2:
	var code := 1 if driver == "ai" else (2 if driver == "police" else 0)
	return Vector2(1.0 if siren_active() else 0.0, float(code + (4 if engine_on else 0)))


func net_aim(aux: Vector2) -> void:
	siren_on = aux.x > 0.5
	var code := int(aux.y)
	net_ai_drv = ["", "ai", "police", ""][code & 3]
	net_engine = code & 4 != 0


## Another player's traffic car is ours to drive now (it came close to us).
func net_take_over(spd: float) -> void:
	var drv := net_ai_drv
	net_set_puppet(false)
	driver = drv if drv != "" else "none"
	speed = spd
	pv = -global_transform.basis.z * spd
	if driver == "ai" or driver == "police":
		engine_on = true
		_ai_start()


func exit_point() -> Vector3:
	return global_position - global_transform.basis.x * 2.2 + Vector3.UP * 0.3


# ---------------------------------------------------------------- damage

func take_damage(amount: float, src: Node, _pos = null) -> void:
	if wrecked:
		return
	var p := Game.player
	if p and p.ride == self and src != p and src != self:
		# Riding along, leaning out of the window: some of it gets us
		p.take_damage(amount * 0.3, self)
	if style == Model.CASH_VAN and Game.story and Net.caused_by_me(src):
		Game.story.heists.van_hit(self)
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
		siren_on = false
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
		var max_angle := _max_angle(speed)
		steer = clampf(atan(yaw_rate * wheelbase / speed) / max_angle, -1.0, 1.0)
	gear = -1 if speed < -0.3 else 1
	if gear > 0:
		var gs: Array = spec.gears
		while gear < gs.size() and _gear_rpm(gear, speed) > spec.red * (0.5 + 0.4 * maxf(throttle, 0.0)):
			gear += 1
	rpm = move_toward(rpm, maxf(_gear_rpm(gear, speed) if gear > 0 else spec.idle, spec.idle), spec.red * 3.0 * delta)
	braking = throttle < -0.1 and speed > 0.6
	_lat_acc = yaw_rate * speed
	engine_on = not wrecked and ((driver == "remote" and net_engine) or absf(speed) > 0.5)
	# Far away: the wheels and lights only now and then
	var d2 := global_position.distance_squared_to(Game.player_body().global_position) if Game.player else 0.0
	_near = d2 < 80.0 * 80.0
	_net_far += 1
	if d2 < 150.0 * 150.0 or _net_far % 4 == 0:
		_animate(delta)
		_beacons(delta)
	_sound(delta)
	if absf(speed) > 4.0 and not wrecked:
		_run_over(-global_transform.basis.z)
