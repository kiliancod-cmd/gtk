extends "res://scripts/plane.gd"
## A fighter jet, parked at the air base south of the city.
## Same controls as the small plane: Shift / Ctrl move the throttle, W/S pitch
## (W nose down, S nose up), the mouse looks around,
## A/D roll, Q/E rudder. Hold the throttle all the way up for the afterburner.
## Left click fires the cannon, right click fires missiles.
## The turbine takes a few seconds to spool up. It lifts off at about 220 km/h,
## after roughly 200 m of runway, and tops out near 500 km/h on afterburner.
## Bank and pull to turn. Getting out in the air ejects you.

const JET_SCHEMES := [
	[Color(0.52, 0.56, 0.6), Color(0.3, 0.33, 0.37)],
	[Color(0.62, 0.56, 0.44), Color(0.42, 0.36, 0.26)],
	[Color(0.36, 0.42, 0.5), Color(0.2, 0.24, 0.3)],
]
const IDLE := 62.0          # turbine speed at idle, % (prop_rpm holds it)

var afterburner := false
var stolen := false
var burner: AudioStreamPlayer3D
var flame: MeshInstance3D
var flame_mat: StandardMaterial3D
var gear: Array = []
var missile_cd := 0.0
var _gun_side := 1.0
var _shots := 0


func _init() -> void:
	stall_v = 38.0
	fly_v = 60.0
	pitch_rate = 1.3
	roll_rate = 3.2
	yaw_rate = 0.3
	health = 320.0


func is_jet() -> bool:
	return true


func kind_name() -> String:
	return "Fighter jet"


func _hull_size() -> Vector3:
	return Vector3(7.5, 2.4, 15.0)


func _schemes() -> Array:
	return JET_SCHEMES


func _sounds() -> void:
	engine = Sfx.loop(self, "jet", -6.0, 14.0)
	engine.stream_paused = true
	burner = Sfx.loop(self, "afterburner", -4.0, 18.0)
	burner.stream_paused = true


func _spool(delta: float) -> float:
	var want := 0.0 if driver == "none" and throttle < 0.02 else IDLE + throttle * (100.0 - IDLE)
	prop_rpm = move_toward(prop_rpm, want, (14.0 if want > prop_rpm else 18.0) * delta)
	afterburner = driver == "player" and throttle > 0.97 and prop_rpm > 96.0
	return clampf((prop_rpm - IDLE) / (100.0 - IDLE), 0.0, 1.0)


func _thrust(power: float) -> float:
	return power * 10.5 + (6.0 if afterburner else 0.0)


func _drag() -> float:
	return 0.00085 * speed * speed


func _weapons(delta: float) -> void:
	missile_cd -= delta
	if Input.is_action_pressed("shoot") and cooldown <= 0.0:
		_gun()
	if Input.is_action_pressed("aim") and missile_cd <= 0.0:
		_missile()


## Cannon: twenty rounds a second, straight ahead.
func _gun() -> void:
	cooldown = 0.05
	_shots += 1
	var fwd := -global_transform.basis.z
	var muzzle := global_transform * Vector3(0.95, 1.95, -5.4)
	var d := (fwd + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.007).normalized()
	var h := Game.ray(muzzle, muzzle + d * 600.0, [get_rid()])
	var end: Vector3 = h.position if h else muzzle + d * 600.0
	if _shots % 2 == 0:
		Game.tracer(muzzle, end, Color(1.0, 0.8, 0.35))
	Net.shot(muzzle, end, "cannon_shot", not h.is_empty())
	Sfx.play("cannon_shot", muzzle, 2.0, 1.0, 14.0)
	Game.puff(muzzle, Color(1, 0.8, 0.3), 0.3, 0.05, true)
	if h:
		var col = h.collider
		if col != null and col.has_method("destroy_sphere") and col.get("index") != null:
			# Heavy rounds: each one knocks a chunk out of a wall
			col.destroy_sphere(h.position, 0.8)
			Net.voxel_op("s", col.index, h.position, Vector3(0.8, 0, 0))
			Game.puff(h.position, Color(1, 0.9, 0.5), 0.4, 0.12, true)
		else:
			Game.bullet_hit(h, 30.0, Game.player)


func _missile() -> void:
	missile_cd = 0.6
	_gun_side = -_gun_side
	var fwd := -global_transform.basis.z
	var pos := global_transform * Vector3(_gun_side * 2.7, 1.2, -0.5)
	Game.spawn_rocket(pos, fwd, Game.player, 140.0 + speed)
	Net.rocket(pos, fwd, 140.0 + speed)
	Sfx.play("rocket", pos, 0.0, 0.9, 14.0)


func enter(p: Node) -> bool:
	if not super.enter(p):
		return false
	if not stolen:
		stolen = true
		Game.crime(2.0, "Stolen fighter jet")
	return true


func exit_point() -> Vector3:
	if is_on_floor():
		return global_position - global_transform.basis.x * 5.5 + Vector3.UP * 0.3
	# Ejection seat
	Game.say("Ejected!")
	return global_position + Vector3.UP * 8.0


# ---------------------------------------------------------------- look

func _build(main_c: Color, dark_c: Color) -> void:
	var pm := Model.paint_mat(main_c)
	var dm := Model.paint_mat(dark_c)
	var g := Model.glass_mat()
	var black := Model.black()
	var metal := Model.flat(Color(0.25, 0.25, 0.27), 0.8, 0.35)
	# Fuselage, nose to tail (y is the centre line, about 1.9 m up)
	parts.append(Model.box(self, Vector3(0.5, 0.5, 0.9), Vector3(0, 1.95, -7.45), dm))
	parts.append(Model.box(self, Vector3(0.85, 0.8, 1.6), Vector3(0, 1.95, -6.3), pm))
	parts.append(Model.box(self, Vector3(1.25, 1.1, 2.2), Vector3(0, 1.95, -4.4), pm))
	parts.append(Model.box(self, Vector3(1.7, 1.25, 7.2), Vector3(0, 1.9, 0.2), pm))
	parts.append(Model.box(self, Vector3(1.45, 1.1, 2.0), Vector3(0, 1.9, 4.8), pm))
	parts.append(Model.box(self, Vector3(1.2, 0.8, 0.4), Vector3(0, 2.6, 1.5), dm))   # spine
	# Canopy
	Model.slope(self, Vector2(-5.2, 2.45), Vector2(-4.1, 2.95), 0.8, 0.06, 0, g)
	Model.box(self, Vector3(0.82, 0.45, 1.6), Vector3(0, 2.75, -3.3), g)
	Model.slope(self, Vector2(-2.5, 2.95), Vector2(-1.3, 2.55), 0.8, 0.06, 0, g)
	Model.box(self, Vector3(0.84, 0.05, 0.08), Vector3(0, 2.98, -4.05), black)
	# Air intakes on both sides
	for s in [-1.0, 1.0]:
		parts.append(Model.box(self, Vector3(0.6, 0.95, 3.2), Vector3(s * 1.1, 1.75, -1.6), pm))
		Model.box(self, Vector3(0.5, 0.8, 0.05), Vector3(s * 1.1, 1.75, -3.22), black)
	# Delta wing in three steps, thin, with flaperons at the back
	parts.append(Model.box(self, Vector3(9.4, 0.14, 2.6), Vector3(0, 1.6, 1.7), pm))
	parts.append(Model.box(self, Vector3(6.6, 0.14, 1.8), Vector3(0, 1.6, -0.5), pm))
	parts.append(Model.box(self, Vector3(3.8, 0.14, 1.6), Vector3(0, 1.6, -2.2), pm))
	for s in [-1.0, 1.0]:
		parts.append(Model.box(self, Vector3(0.9, 0.16, 2.7), Vector3(s * 4.35, 1.62, 1.75), dm))
		# Wing-tip missile rails and the missiles on them
		Model.box(self, Vector3(0.12, 0.12, 2.6), Vector3(s * 4.8, 1.6, 1.3), metal)
		Model.cyl(self, 0.09, 2.6, Vector3(s * 4.8, 1.45, 1.1), Model.flat(Color(0.92, 0.92, 0.9)), Vector3(PI / 2, 0, 0))
		Model.cyl(self, 0.09, 0.3, Vector3(s * 4.8, 1.45, -0.35), Model.flat(Color(0.2, 0.2, 0.2)), Vector3(-PI / 2, 0, 0), 0.01)
		# Missiles under the wings
		Model.cyl(self, 0.16, 3.0, Vector3(s * 2.7, 1.25, 0.6), Model.flat(Color(0.88, 0.88, 0.86)), Vector3(PI / 2, 0, 0))
		Model.cyl(self, 0.16, 0.4, Vector3(s * 2.7, 1.25, -1.1), Model.flat(Color(0.75, 0.15, 0.1)), Vector3(-PI / 2, 0, 0), 0.02)
		Model.box(self, Vector3(0.08, 0.2, 0.6), Vector3(s * 2.7, 1.45, 0.6), metal)
		# Nav lights (red left, green right) and strobes
		Model.box(self, Vector3(0.1, 0.1, 0.2), Vector3(s * 4.75, 1.72, 2.7), Model.light_mat(Color(1, 0.1, 0.05) if s < 0 else Color(0.1, 1, 0.2), 3.0))
		strobes.append(Model.box(self, Vector3(0.1, 0.08, 0.1), Vector3(s * 4.75, 1.72, 2.9), Model.light_mat(Color(1, 1, 1), 6.0)))
	ail_l = _surface(Vector3(-2.9, 1.6, 3.0), Vector3(2.2, 0.1, 0.5), dm)
	ail_r = _surface(Vector3(2.9, 1.6, 3.0), Vector3(2.2, 0.1, 0.5), dm)
	# All-moving tailplane
	elev = Node3D.new()
	elev.position = Vector3(0, 1.75, 5.6)
	add_child(elev)
	parts.append(Model.box(elev, Vector3(5.4, 0.12, 1.5), Vector3(0, 0, 0.3), pm))
	parts.append(Model.box(elev, Vector3(1.2, 0.13, 1.4), Vector3(-2.2, 0, 0.35), dm))
	parts.append(Model.box(elev, Vector3(1.2, 0.13, 1.4), Vector3(2.2, 0, 0.35), dm))
	# Twin fins, canted out (rud is only there for the shared flight code)
	rud = Node3D.new()
	add_child(rud)
	for s in [-1.0, 1.0]:
		var fin := Model.box(self, Vector3(0.14, 2.4, 2.1), Vector3(s * 0.75, 3.1, 4.6), pm)
		fin.rotation.z = -s * 0.28
		parts.append(fin)
		var tip := Model.box(self, Vector3(0.15, 0.35, 1.2), Vector3(s * 1.05, 4.15, 5.0), dm)
		tip.rotation.z = -s * 0.28
		parts.append(tip)
		var lbl := Label3D.new()
		lbl.text = "CB-%02d" % (scheme * 7 + 11)
		lbl.font_size = 64
		lbl.pixel_size = 0.008
		lbl.outline_size = 0
		lbl.modulate = Color(0.1, 0.1, 0.1, 0.8)
		lbl.position = Vector3(s * 0.84, 3.0, 4.7)
		lbl.rotation = Vector3(0, s * PI / 2, -s * 0.28)
		add_child(lbl)
		# Roundel on the wings
		Model.cyl(self, 0.45, 0.02, Vector3(s * 3.3, 1.68, 1.6), Model.flat(Color(0.1, 0.2, 0.5)), Vector3.ZERO)
		Model.cyl(self, 0.25, 0.03, Vector3(s * 3.3, 1.68, 1.6), Model.flat(Color(0.95, 0.95, 0.95)), Vector3.ZERO)
		Model.cyl(self, 0.1, 0.04, Vector3(s * 3.3, 1.68, 1.6), Model.flat(Color(0.8, 0.1, 0.1)), Vector3.ZERO)
	# Engine nozzle and its flame
	Model.cyl(self, 0.62, 1.1, Vector3(0, 1.9, 6.3), metal, Vector3(PI / 2, 0, 0), 0.5)
	Model.cyl(self, 0.45, 0.05, Vector3(0, 1.9, 6.86), Model.flat(Color(0.05, 0.03, 0.02)), Vector3(PI / 2, 0, 0))
	flame_mat = StandardMaterial3D.new()
	flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flame_mat.albedo_color = Color(1.0, 0.55, 0.2, 0.6)
	flame_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var fp := Node3D.new()
	fp.position = Vector3(0, 1.9, 6.9)
	add_child(fp)
	var cm := CylinderMesh.new()
	cm.top_radius = 0.05
	cm.bottom_radius = 0.42
	cm.height = 3.0
	flame = MeshInstance3D.new()
	flame.mesh = cm
	flame.material_override = flame_mat
	flame.rotation.x = PI / 2
	flame.position.z = 1.5
	fp.add_child(flame)
	flame.set_meta("pivot", fp)
	beacon = Model.box(self, Vector3(0.1, 0.1, 0.1), Vector3(0, 2.85, 2.5), Model.light_mat(Color(1, 0.1, 0.05), 4.0))
	# Landing gear: tucked away in flight
	nose_wheel = Node3D.new()
	nose_wheel.position = Vector3(0, 0.34, -4.6)
	add_child(nose_wheel)
	gear.append(nose_wheel)
	Model.box(nose_wheel, Vector3(0.12, 1.05, 0.12), Vector3(0, 0.6, 0), Model.chrome())
	wheels.append(Model.cyl(nose_wheel, 0.34, 0.22, Vector3.ZERO, black))
	for s in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(s * 1.35, 0.42, 1.2)
		add_child(leg)
		gear.append(leg)
		Model.box(leg, Vector3(0.14, 1.0, 0.14), Vector3(0, 0.55, 0), Model.chrome())
		Model.box(leg, Vector3(0.05, 0.9, 0.7), Vector3(-s * 0.12, 0.6, 0.2), pm)
		wheels.append(Model.cyl(leg, 0.42, 0.3, Vector3.ZERO, black))


func _animate(delta: float) -> void:
	ail_l.rotation.x = lerpf(ail_l.rotation.x, _roll_in * 0.3 - _pitch_in * 0.15, 0.25)
	ail_r.rotation.x = lerpf(ail_r.rotation.x, -_roll_in * 0.3 - _pitch_in * 0.15, 0.25)
	elev.rotation.x = lerpf(elev.rotation.x, -_pitch_in * 0.25, 0.25)
	rud.rotation.y = lerpf(rud.rotation.y, -_yaw_in * 0.4, 0.2)
	var grounded := is_on_floor()
	if grounded:
		for w in wheels:
			w.rotate_x(-speed / 0.38 * delta)
	var down := grounded or (speed < 80.0 and global_position.y < 40.0) or air_time < 1.5
	for gnode in gear:
		gnode.visible = down
	var p := clampf((prop_rpm - IDLE) / (100.0 - IDLE), 0.0, 1.0)
	flame.visible = prop_rpm > 30.0
	var pivot: Node3D = flame.get_meta("pivot")
	var len := (0.15 + p * 0.5) if not afterburner else randf_range(1.3, 1.6)
	pivot.scale = Vector3(1.0 if afterburner else 0.8, 1.0 if afterburner else 0.8, len)
	flame_mat.albedo_color = Color(1.0, 0.55, 0.2, 0.85) if afterburner else Color(0.55, 0.7, 1.0, 0.25 + p * 0.25)
	light_t += delta
	var on := driver != "none" or prop_rpm > 0.0
	for s in strobes:
		s.visible = on and fmod(light_t, 1.2) < 0.06
	beacon.visible = on and fmod(light_t + 0.5, 1.0) < 0.12
	engine.stream_paused = prop_rpm < 5.0
	engine.pitch_scale = clampf(0.45 + prop_rpm / 100.0 * 0.65, 0.3, 1.3)
	engine.volume_db = -12.0 + p * 9.0 + (2.0 if driver == "player" else -3.0)
	burner.stream_paused = not afterburner
	burner.volume_db = -2.0 if driver == "player" else -6.0


func net_wreck() -> void:
	wrecked = true
	afterburner = false
	engine.stream_paused = true
	burner.stream_paused = true
	prop_rpm = 0.0
	flame.visible = false
	for s in strobes:
		s.visible = false
	beacon.visible = false
	for p in parts:
		p.material_override = Game.mat(Color(0.12, 0.1, 0.09))
	remove_from_group("damageable")
	driver = "none"


func _net_follow(delta: float) -> void:
	if not _net_has:
		return
	if global_position.distance_to(_net_xf.origin) > 60.0:
		global_transform = _net_xf
	else:
		global_transform = global_transform.interpolate_with(_net_xf, clampf(14.0 * delta, 0.0, 1.0))
	if wrecked:
		return
	var want := 0.0 if throttle < 0.02 and speed < 1.0 else IDLE + throttle * (100.0 - IDLE)
	prop_rpm = move_toward(prop_rpm, want, 16.0 * delta)
	afterburner = throttle > 0.97 and prop_rpm > 96.0
	air_time = 0.0 if is_on_floor() else air_time + delta
	_animate(delta)
