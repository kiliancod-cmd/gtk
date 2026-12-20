extends CharacterBody3D
## A battle tank, parked at the air base south of the city.
## W/S drive, A/D turn (on the spot when standing still). The turret and gun
## turn towards wherever you look, at their own pace; left click fires a shell,
## one every 2.5 seconds. It drives straight through walls, shoves cars aside
## and flattens anyone on foot. Slow (about 40 km/h) but very hard to destroy.

const Model = preload("res://scripts/car_model.gd")
const MAX_FWD := 11.0
const MAX_REV := 4.5
const TURN := 0.8
const RELOAD := 2.5
const TRACK_X := 1.45      # centre of each track from the middle
const RUN := 5.6           # length of the straight part of a track
const PADS := 14           # track pads per run

var driver := "none"
var police := false        # (code written for cars can ask any vehicle these)
var sports := false
var paint := Color(0.36, 0.4, 0.27)
var speed := 0.0
var throttle := 0.0
var steer := 0.0
var health := 900.0
var wrecked := false
var stolen := false
var engine_on := false
var reload := 0.0
var hull: Node3D
var turret: Node3D
var gun: Node3D            # pitches up and down
var barrel: Node3D         # slides back when it fires
var turret_yaw := 0.0      # relative to the hull
var gun_pitch := 0.0
var _aim_yaw := 0.0
var _aim_pitch := 0.0
var _yaw_rate := 0.0
var _rock := 0.0
var _last_speed := 0.0
var _smash_t := 0.0
var _shoved := {}
var road_wheels: Array = []   # [node, side, radius]
var pads: Array = []          # [node, side, top]
var pad_off := [0.0, 0.0]
var merged: Array = []
var engine: AudioStreamPlayer3D
var tracks: AudioStreamPlayer3D
var _near := true
# Online play (see net.gd)
var net_key := ""
var net_owner := 0
var net_claimed := false
var net_puppet := false
var net_send_once := false
var _net_xf := Transform3D.IDENTITY
var _net_has := false
var _net_yaw := 0.0


func _ready() -> void:
	add_to_group("vehicle")
	add_to_group("damageable")
	collision_layer = Game.L_VEHICLE
	collision_mask = Game.L_WORLD | Game.L_VEHICLE
	floor_snap_length = 0.5
	floor_max_angle = deg_to_rad(40)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(3.5, 2.2, 6.8)
	cs.shape = bs
	cs.position.y = 1.1
	add_child(cs)
	_build()
	engine = Sfx.loop(self, "tank_engine", -80.0, 9.0)
	engine.stream_paused = true
	tracks = Sfx.loop(self, "tracks", -80.0, 7.0)
	tracks.stream_paused = true


func is_tank() -> bool:
	return true


func kind_name() -> String:
	return "Tank"


# ---------------------------------------------------------------- look

func _build() -> void:
	hull = Node3D.new()
	add_child(hull)
	var pm := Model.flat(paint, 0.15, 0.8)
	var dark := Model.flat(paint.darkened(0.3), 0.15, 0.85)
	var trk := Model.flat(Color(0.13, 0.13, 0.12), 0.4, 0.75)
	var rubber := Model.flat(Color(0.08, 0.08, 0.08), 0.0, 0.9)
	var steel := Model.flat(Color(0.32, 0.33, 0.3), 0.6, 0.5)
	var keep := {}
	# Hull: the lower box between the tracks, the wide upper deck over them,
	# a sloped front plate and the engine deck at the back
	Model.box(hull, Vector3(2.3, 0.75, 6.3), Vector3(0, 0.85, 0), pm)
	Model.box(hull, Vector3(3.5, 0.32, 5.0), Vector3(0, 1.36, 0.55), pm)
	Model.slope(hull, Vector2(-3.35, 0.72), Vector2(-1.95, 1.5), 3.4, 0.22, 0, pm)
	Model.box(hull, Vector3(3.4, 0.75, 0.16), Vector3(0, 1.12, 3.1), dark)
	for k in 4:
		Model.box(hull, Vector3(2.6, 0.04, 0.12), Vector3(0, 1.54, 1.6 + k * 0.35), dark)
	for s in [-1.0, 1.0]:
		# Storage boxes and fenders
		Model.box(hull, Vector3(0.55, 0.4, 1.4), Vector3(s * 1.45, 1.72, 2.1), dark)
		Model.box(hull, Vector3(0.75, 0.05, 6.6), Vector3(s * TRACK_X, 1.21, 0.0), dark)
		# Headlights
		var hl := Model.box(hull, Vector3(0.22, 0.15, 0.08), Vector3(s * 1.3, 1.42, -2.05), Model.light_mat(Color(1, 0.95, 0.8), 1.5))
		keep[hl] = true
		# Running gear: six road wheels, a drive sprocket at the back and an idler at the front
		for i in 6:
			var w := Model.cyl(hull, 0.38, 0.55, Vector3(s * TRACK_X, 0.45, -2.25 + i * 0.9), rubber)
			Model.cyl(w, 0.2, 0.58, Vector3.ZERO, steel, Vector3.ZERO)
			road_wheels.append([w, s, 0.38])
			keep[w] = true
		for e in [[2.95, 0.33], [-2.95, 0.3]]:
			var w := Model.cyl(hull, e[1], 0.6, Vector3(s * TRACK_X, 0.72, e[0]), steel)
			Model.cyl(w, e[1] * 0.45, 0.64, Vector3.ZERO, dark, Vector3.ZERO)
			road_wheels.append([w, s, e[1]])
			keep[w] = true
		# Track pads: the bottom run lies on the ground, the top run rides over the wheels
		for top in [false, true]:
			for i in PADS:
				var p := Model.box(hull, Vector3(0.7, 0.09, 0.3), Vector3(s * TRACK_X, 0.98 if top else 0.05, 0), trk)
				p.visibility_range_end = 140.0
				p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				pads.append([p, s, top])
				keep[p] = true
		# The track wrapping round the ends
		for e in [2.95, -2.95]:
			Model.box(hull, Vector3(0.7, 0.9, 0.35), Vector3(s * TRACK_X, 0.52, e + signf(e) * 0.36), trk)
	# Turret, turning on the hull
	turret = Node3D.new()
	turret.position = Vector3(0, 1.52, 0.25)
	hull.add_child(turret)
	keep[turret] = true
	Model.box(turret, Vector3(2.6, 0.72, 2.9), Vector3(0, 0.36, 0.3), pm)
	Model.slope(turret, Vector2(-1.65, 0.06), Vector2(-1.15, 0.7), 2.5, 0.2, 0, pm)
	Model.box(turret, Vector3(2.2, 0.55, 0.9), Vector3(0, 0.38, 2.15), dark)
	Model.cyl(turret, 0.36, 0.28, Vector3(0.6, 0.86, 0.7), dark, Vector3.ZERO)
	Model.cyl(turret, 0.3, 0.06, Vector3(0.6, 1.02, 0.7), pm, Vector3.ZERO)
	Model.box(turret, Vector3(0.07, 0.07, 1.0), Vector3(0.6, 1.1, 0.2), steel)
	Model.box(turret, Vector3(0.04, 2.2, 0.04), Vector3(-0.95, 1.8, 1.9), Model.black())
	for s in [-1.0, 1.0]:
		for k in 3:
			Model.cyl(turret, 0.07, 0.35, Vector3(s * 1.36, 0.55, -0.6 + k * 0.18), steel, Vector3(0, 0, s * 1.2))
	var star := Label3D.new()
	star.text = "★"
	star.font_size = 120
	star.pixel_size = 0.006
	star.outline_size = 0
	star.modulate = Color(0.92, 0.9, 0.82, 0.85)
	star.position = Vector3(1.31, 0.38, 0.6)
	star.rotation.y = PI / 2
	turret.add_child(star)
	# Gun: mantlet, barrel with fume extractor and muzzle brake
	gun = Node3D.new()
	gun.position = Vector3(0, 0.42, -1.4)
	turret.add_child(gun)
	Model.box(gun, Vector3(0.95, 0.6, 0.5), Vector3(0, 0, -0.1), dark)
	barrel = Node3D.new()
	gun.add_child(barrel)
	Model.cyl(barrel, 0.13, 4.8, Vector3(0, 0, -2.6), steel, Vector3(PI / 2, 0, 0))
	Model.cyl(barrel, 0.2, 0.8, Vector3(0, 0, -2.4), pm, Vector3(PI / 2, 0, 0))
	Model.cyl(barrel, 0.19, 0.4, Vector3(0, 0, -5.0), dark, Vector3(PI / 2, 0, 0))
	# Bake the fixed parts together (fewer things to draw)
	merged.append(Model.merge(hull, keep))
	merged.append(Model.merge(turret, {gun: true, star: true}))
	merged.append(Model.merge(gun, {barrel: true}))
	merged.append(Model.merge(barrel, {}))
	_place_pads()


# ---------------------------------------------------------------- driving

func _physics_process(delta: float) -> void:
	if net_puppet:
		_net_follow(delta)
		return
	reload -= delta
	_smash_t -= delta
	var thr := 0.0
	var tr := 0.0
	if driver == "player" and not wrecked:
		thr = Input.get_axis("back", "forward")
		tr = Input.get_axis("right", "left")
		_aim_from_camera()
		if Input.is_action_pressed("shoot") and reload <= 0.0:
			_fire()
	throttle = thr
	steer = tr
	# Tracks: slow to get going, quick to stop
	var want := thr * (MAX_FWD if thr > 0.0 else MAX_REV)
	var speeding_up := absf(want) > absf(speed) and (signf(want) == signf(speed) or absf(speed) < 0.2)
	speed = move_toward(speed, want, (2.4 if speeding_up else 6.0) * delta)
	_yaw_rate = tr * TURN * lerpf(1.0, 0.55, clampf(absf(speed) / MAX_FWD, 0.0, 1.0))
	if is_on_floor():
		rotate_y(_yaw_rate * delta)
	var fwd := -global_transform.basis.z
	velocity.x = fwd.x * speed
	velocity.z = fwd.z * speed
	velocity.y = -1.0 if is_on_floor() else velocity.y - 20.0 * delta
	move_and_slide()
	if not wrecked:
		_collisions(fwd)
		if absf(speed) > 1.0:
			_run_over(fwd)
	_turret(delta)
	_near = Game.player == null or global_position.distance_squared_to(Game.player_body().global_position) < 150.0 * 150.0
	if _near:
		_animate(delta)
	_sound()
	if global_position.y < -20.0:
		_blow_up(null)


## Point the gun at whatever is in the middle of the screen.
func _aim_from_camera() -> void:
	var cam: Camera3D = Game.cam_rig.cam
	var from := cam.global_position
	var dir := -cam.global_transform.basis.z
	var ex := [get_rid()]
	if Game.player:
		ex.append(Game.player.get_rid())
	var hit := Game.ray(from, from + dir * 800.0, ex)
	var aim: Vector3 = hit.position if hit else from + dir * 800.0
	var to := aim - gun.global_position
	_aim_yaw = wrapf(atan2(-to.x, -to.z) - global_rotation.y, -PI, PI)
	_aim_pitch = clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.15, 0.35)


func _turret(delta: float) -> void:
	turret_yaw = wrapf(turret_yaw + clampf(wrapf(_aim_yaw - turret_yaw, -PI, PI), -1.1 * delta, 1.1 * delta), -PI, PI)
	gun_pitch = move_toward(gun_pitch, _aim_pitch, 0.6 * delta)
	turret.rotation.y = turret_yaw
	gun.rotation.x = gun_pitch
	barrel.position.z = move_toward(barrel.position.z, 0.0, 1.0 * delta)


func _fire() -> void:
	reload = RELOAD
	var bx := barrel.global_transform
	var muzzle := bx * Vector3(0, 0, -5.3)
	var dir := -bx.basis.z
	Game.spawn_rocket(muzzle, dir, Game.player if driver == "player" else self, 170.0, false, true)
	Net.rocket(muzzle, dir, 170.0, "tank_gun")
	Sfx.play("tank_gun", muzzle, 8.0, 1.0, 30.0)
	barrel.position.z = 0.7
	_rock = 0.06
	Game.puff(muzzle, Color(1, 0.7, 0.3), 1.2, 0.08, true)
	for i in 7:
		Game.puff(muzzle + dir * randf_range(0.0, 3.0) + Vector3(randf_range(-1, 1), randf_range(-0.5, 1), randf_range(-1, 1)), Color(0.78, 0.75, 0.7, 0.8), randf_range(0.8, 1.5), randf_range(1.0, 1.8))
	if driver == "player" and Game.cam_rig:
		Game.cam_rig.shake(0.35)
	Game.alert(global_position, 70.0)


## Walls give way, cars get shoved and dented.
func _collisions(fwd: Vector3) -> void:
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if absf(c.get_normal().y) > 0.6:
			continue
		var col = c.get_collider()
		if col == null:
			continue
		# Lamp posts: a tank just flattens them, even at a crawl
		var lamp: int = Game.city.lamp_index(col, c.get_collider_shape_index())
		if lamp >= 0:
			if absf(speed) > 0.3 and Game.city.hit_lamp(lamp, fwd * signf(speed) * 14.0) and driver == "player":
				Game.cam_rig.shake(0.08)
			continue
		if col.has_method("destroy_sphere") and col.get("index") != null:
			if absf(speed) > 1.5 and _smash_t <= 0.0:
				_smash_t = 0.25
				var at := c.get_position() + fwd * signf(speed) * 0.6
				at.y = global_position.y + 1.3
				col.destroy_sphere(at, 2.3)
				Net.voxel_op("s", col.index, at, Vector3(2.3, 0, 0))
				Sfx.play("crash", at, 2.0, 0.7, 12.0)
				if driver == "player":
					Game.cam_rig.shake(0.2)
					Game.crime(0.05)
		elif col.has_method("take_damage") and col.has_method("push") and absf(speed) > 1.0:
			var last: float = _shoved.get(col, -10.0)
			if Game.now() - last > 0.5:
				_shoved[col] = Game.now()
				col.take_damage(absf(speed) * 10.0 + 15.0, Game.player if driver == "player" else self, c.get_position())
				col.push(fwd * speed * 0.9)
				Sfx.play("crash", c.get_position(), 0.0, 0.8, 8.0)


func _run_over(fwd: Vector3) -> void:
	var front := global_position + fwd * 3.0 * signf(speed)
	var src: Node = Game.player if driver == "player" else self
	for n in get_tree().get_nodes_in_group("npc"):
		if not n.dead and n.global_position.distance_squared_to(front) < 6.8:
			n.take_damage(300.0, src)
	var p := Game.player
	if driver != "player" and p and not p.dead and p.in_car() == null and p.global_position.distance_squared_to(front) < 6.8:
		p.take_damage(300.0, self)
	if driver == "player":
		for rp in get_tree().get_nodes_in_group("remote_player"):
			if rp.global_position.distance_squared_to(front) < 6.8:
				rp.hit_by_car(300.0)


# ---------------------------------------------------------------- moving parts and sound

func _track_speed(side: float) -> float:
	return speed + side * _yaw_rate * TRACK_X


func _animate(delta: float) -> void:
	if wrecked:
		return
	for w in road_wheels:
		w[0].rotate_x(-_track_speed(w[1]) / w[2] * delta)
	for k in 2:
		pad_off[k] = fposmod(pad_off[k] + _track_speed(-1.0 if k == 0 else 1.0) * delta, RUN)
	_place_pads()
	# The hull rocks back when it fires and when it speeds up or brakes
	var acc := (speed - _last_speed) / maxf(delta, 0.001)
	_last_speed = speed
	_rock = move_toward(_rock, 0.0, 0.25 * delta)
	hull.rotation.x = lerpf(hull.rotation.x, clampf(acc * 0.006, -0.03, 0.03) + _rock, clampf(5.0 * delta, 0.0, 1.0))


func _place_pads() -> void:
	var step := RUN / PADS
	var idx := [0, 0]
	for p in pads:
		var k := 0 if p[1] < 0.0 else 1
		var d: float = fposmod(idx[k] * step + pad_off[k], RUN)
		if p[2]:
			# Top run moves forward as the tank drives forward
			p[0].position.z = RUN * 0.5 - d
			idx[k] += 1
		else:
			p[0].position.z = -RUN * 0.5 + d


func _sound() -> void:
	var running := engine_on and not wrecked and _near
	engine.stream_paused = not running
	var moving := running and (absf(speed) > 0.3 or absf(_yaw_rate) > 0.05)
	tracks.stream_paused = not moving
	if not running:
		return
	var load := maxf(absf(throttle), absf(steer))
	var near := driver == "player"
	engine.pitch_scale = 0.7 + 0.45 * absf(speed) / MAX_FWD + 0.15 * load
	engine.volume_db = (-5.0 if near else -11.0) + load * 5.0
	if moving:
		tracks.pitch_scale = clampf((absf(speed) + absf(_yaw_rate) * 3.0) / 7.0, 0.35, 1.6)
		tracks.volume_db = (-8.0 if near else -12.0) + clampf(absf(speed) / MAX_FWD, 0.0, 1.0) * 5.0


# ---------------------------------------------------------------- getting in and out

func enter(_p: Node) -> bool:
	if wrecked:
		return false
	if not engine_on:
		engine_on = true
		Sfx.play("starter", global_position, 0.0, 0.6, 8.0)
	if not stolen:
		stolen = true
		Game.crime(2.0, "Stolen tank")
	driver = "player"
	return true


func leave() -> void:
	driver = "none"
	net_send_once = true


func exit_point() -> Vector3:
	return global_position - global_transform.basis.x * 2.8 + Vector3.UP * 0.3


# ---------------------------------------------------------------- damage

func take_damage(amount: float, src: Node, _pos = null) -> void:
	if wrecked:
		return
	if not Net.owns(self):
		if Net.caused_by_me(src):
			Net.vehicle_damage(self, amount)
		return
	health -= amount
	if health <= 0.0:
		_blow_up(src)


func _blow_up(src: Node) -> void:
	if wrecked:
		return
	var was_player := driver == "player"
	net_wreck()
	Net.vehicle_wrecked(self)
	if was_player:
		Game.player.die()
	Game.explode(global_position + Vector3.UP * 1.5, 4.0, 150.0, src)


## Burnt out: the turret is knocked askew, everything blackened.
func net_wreck() -> void:
	wrecked = true
	speed = 0.0
	engine_on = false
	var burnt := Game.mat(Color(0.12, 0.1, 0.09))
	for m in merged:
		for i in m.mesh.get_surface_count():
			m.set_surface_override_material(i, burnt)
	turret.position.y += 0.25
	turret.rotation = Vector3(0.12, turret.rotation.y + 0.4, -0.1)
	driver = "none"
	remove_from_group("damageable")
	_sound()


# ---------------------------------------------------------------- online copies

func net_aux() -> Vector2:
	return Vector2(turret_yaw, gun_pitch)


func net_aim(aux: Vector2) -> void:
	_aim_yaw = aux.x
	_aim_pitch = aux.y


func net_set_puppet(on: bool) -> void:
	net_puppet = on
	if on:
		driver = "remote"
		engine_on = true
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
	var yaw := global_rotation.y
	_yaw_rate = wrapf(yaw - _net_yaw, -PI, PI) / maxf(delta, 0.001)
	_net_yaw = yaw
	steer = clampf(_yaw_rate / TURN, -1.0, 1.0)
	_turret(delta)
	if not wrecked:
		_animate(delta)
	_sound()
