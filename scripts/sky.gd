extends Node
## Time of day and weather.
##
## A day lasts 24 minutes (a minute an hour). The sun goes round, the sky goes
## from blue to orange to dark blue; at night the street lamps and car
## headlights come on, and in the dark the police have a harder time seeing
## you (story.gd, game.gd, npc.gd use Game.darkness).
## Every few minutes it rains for a while: streaks of rain around the camera
## (they stop at the roofs), the sound of it, grey skies, and wet roads
## that hold the tyres less well (car.gd uses Game.wet).
## Before the rain, blocky grey clouds gather high over the city (they drift
## with the wind, fade into the haze far away, and break up after the rain).
## Online the host's clock and weather are everybody's.

const HOURS_PER_SEC := 1.0 / 60.0
const NIGHT_LAMPS := 14        # street lamps lit around the camera
const DAY_TOP := Color(0.32, 0.55, 0.9)
const DAY_HORIZON := Color(0.75, 0.82, 0.92)
const DUSK_HORIZON := Color(0.95, 0.58, 0.35)
const NIGHT_TOP := Color(0.02, 0.03, 0.08)
const NIGHT_HORIZON := Color(0.07, 0.09, 0.16)
const RAIN_TOP := Color(0.46, 0.48, 0.52)
const RAIN_HORIZON := Color(0.6, 0.62, 0.65)
const CLOUD_R := 460.0          # clouds cover this far around the camera
const CLOUD_LAYER := 1 << 11    # (the map cameras leave this layer out)
const WIND := Vector2(3.2, 1.1)  # m/s

var env: Environment
var sky_mat: ProceduralSkyMaterial
var sun: DirectionalLight3D
var rain_target := 0.0
var _rain_t := 0.0
var _send_t := 0.0
var _lamp_t := 0.0
var _lights: Array = []        # the pool of lamp lights
var _rain: GPUParticles3D
var _rain_floor: GPUParticlesCollisionHeightField3D
var _rain_snd: AudioStreamPlayer
var _head: SpotLight3D         # the headlights of the car we drive
var _lamp_mat: StandardMaterial3D
var _head_mat: StandardMaterial3D
var cover := 0.0               # 0..1, how much the clouds have gathered
var _clouds: MultiMeshInstance3D
var _cloud_base: Array = []    # each cloud's centre, before the wind moves it
var _cloud_parts: Array = []   # [cloud, offset, size, underside?] per block
var _drift := Vector2.ZERO


func setup(e: Environment, s: DirectionalLight3D) -> void:
	env = e
	sun = s
	sky_mat = env.sky.sky_material
	_rain_t = randf_range(150.0, 300.0)
	_lamp_mat = Game.mat(Color(1.0, 0.95, 0.75), true)
	_head_mat = preload("res://scripts/car_model.gd").light_mat(Color(1.0, 0.97, 0.88), 2.2)
	for i in NIGHT_LAMPS:
		var o := OmniLight3D.new()
		o.omni_range = 14.0
		o.omni_attenuation = 1.3
		o.light_energy = 0.0
		o.light_color = Color(1.0, 0.85, 0.6)
		o.shadow_enabled = false
		o.visible = false
		add_child(o)
		_lights.append(o)
	_build_rain()
	_build_clouds()
	_apply()


func _build_rain() -> void:
	_rain = GPUParticles3D.new()
	_rain.amount = 2600
	_rain.lifetime = 1.1
	_rain.visibility_aabb = AABB(Vector3(-30, -30, -30), Vector3(60, 50, 60))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(24, 1, 24)
	pm.direction = Vector3(0.08, -1, 0.04)
	pm.spread = 2.0
	pm.initial_velocity_min = 20.0
	pm.initial_velocity_max = 25.0
	pm.gravity = Vector3(0, -9.8, 0)
	pm.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT
	_rain.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.025, 0.75)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.75, 0.8, 0.9, 0.35)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.billboard_keep_scale = true
	q.material = m
	_rain.draw_pass_1 = q
	_rain.emitting = false
	add_child(_rain)
	# The rain stops on roofs and awnings, not inside the shops
	_rain_floor = GPUParticlesCollisionHeightField3D.new()
	_rain_floor.size = Vector3(60, 80, 60)
	_rain_floor.resolution = GPUParticlesCollisionHeightField3D.RESOLUTION_256
	_rain_floor.update_mode = GPUParticlesCollisionHeightField3D.UPDATE_MODE_WHEN_MOVED
	_rain_floor.follow_camera_enabled = true
	_rain_floor.visible = false
	add_child(_rain_floor)
	_rain_snd = AudioStreamPlayer.new()
	_rain_snd.stream = Sfx.streams["rain"]
	_rain_snd.volume_db = -60.0
	add_child(_rain_snd)


## The clouds: a few dozen clumps of big flat blocks, in one multimesh.
func _build_clouds() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for c in 58:
		_cloud_base.append(Vector3(rng.randf_range(-CLOUD_R, CLOUD_R), rng.randf_range(120.0, 160.0), rng.randf_range(-CLOUD_R, CLOUD_R)))
		var w := rng.randf_range(40.0, 95.0)
		for k in rng.randi_range(4, 7):
			var size := Vector3(rng.randf_range(0.4, 0.8) * w, rng.randf_range(7.0, 15.0), rng.randf_range(0.3, 0.6) * w)
			var off := Vector3(rng.randf_range(-0.4, 0.4) * w, rng.randf_range(-3.0, 7.0), rng.randf_range(-0.35, 0.35) * w)
			_cloud_parts.append([c, off, size, off.y < 1.0])
	var box := BoxMesh.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.disable_fog = true       # (we fade them into the haze ourselves)
	box.material = m
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = box
	mm.instance_count = _cloud_parts.size()
	_clouds = MultiMeshInstance3D.new()
	_clouds.multimesh = mm
	_clouds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_clouds.layers = CLOUD_LAYER
	_clouds.custom_aabb = AABB(Vector3(-5000, 0, -5000), Vector3(10000, 400, 10000))
	_clouds.visible = false
	add_child(_clouds)


func _update_clouds(delta: float) -> void:
	var want := 1.0 if rain_target > 0.0 else 0.0
	want = maxf(want, Game.wet)
	cover = move_toward(cover, want, delta / (30.0 if want > cover else 45.0))
	_drift += WIND * delta
	var cam: Camera3D = get_viewport().get_camera_3d()
	_clouds.visible = cover > 0.01 and cam != null
	if not _clouds.visible:
		return
	var c := cam.global_position
	# Where each cloud is now: blown along, and kept within reach of the camera
	var at: Array = []
	for b in _cloud_base:
		at.append(Vector3(c.x + wrapf(b.x + _drift.x - c.x, -CLOUD_R, CLOUD_R), b.y, c.z + wrapf(b.z + _drift.y - c.z, -CLOUD_R, CLOUD_R)))
	# Grey, darker with more rain and at night; far away they melt into the sky
	var col := Color(0.66, 0.68, 0.72).lerp(Color(0.44, 0.46, 0.5), Game.wet)
	col = col.lerp(Color(0.07, 0.08, 0.12), Game.darkness)
	var under := col.darkened(0.2)
	var hor := sky_mat.sky_horizon_color
	var grow := 0.2 + 0.8 * cover
	var mm := _clouds.multimesh
	for i in _cloud_parts.size():
		var part: Array = _cloud_parts[i]
		var p: Vector3 = at[part[0]] + part[1] * grow
		var d := Vector2(p.x - c.x, p.z - c.z).length()
		var fade := smoothstep(CLOUD_R * 0.45, CLOUD_R * 0.95, d)
		var s: Vector3 = part[2] * grow
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(s), p))
		mm.set_instance_color(i, (under if part[3] else col).lerp(hor, fade))


func _process(delta: float) -> void:
	if env == null:
		return
	var authority := not Net.active or Net.is_host
	if authority:
		Game.clock = fmod(Game.clock + delta * HOURS_PER_SEC, 24.0)
		_rain_t -= delta
		if _rain_t <= 0.0:
			if rain_target > 0.0:
				rain_target = 0.0
				_rain_t = randf_range(300.0, 540.0)
			else:
				rain_target = randf_range(0.6, 1.0)
				_rain_t = randf_range(120.0, 240.0)
		if Net.active:
			_send_t -= delta
			if _send_t <= 0.0:
				_send_t = 3.0
				Net.send_sky(Game.clock, rain_target, Game.wet)
	else:
		Game.clock = fmod(Game.clock + delta * HOURS_PER_SEC, 24.0)
	Game.wet = move_toward(Game.wet, rain_target, delta / 25.0)
	_apply()
	_update_clouds(delta)
	_lamp_t -= delta
	if _lamp_t <= 0.0:
		_lamp_t = 0.4
		_place_lamps()
	_headlights()
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam and Game.wet > 0.02:
		_rain.global_position = cam.global_position + Vector3.UP * 14.0
		_rain.emitting = true
		_rain.amount_ratio = clampf(Game.wet, 0.05, 1.0)
		_rain_floor.visible = true
	elif _rain.emitting:
		_rain.emitting = false
		_rain_floor.visible = false     # (it redraws the rooftops as you move: only while it rains)
	var vol := -60.0 if Game.wet < 0.02 else lerpf(-30.0, -13.0, Game.wet)
	_rain_snd.volume_db = vol
	if vol > -59.0 and not _rain_snd.playing:
		_rain_snd.play()
	elif vol <= -59.0 and _rain_snd.playing:
		_rain_snd.stop()


## The host's clock and weather (online).
func from_host(clock: float, target: float, wet: float) -> void:
	var diff := wrapf(clock - Game.clock, -12.0, 12.0)
	Game.clock = fmod(Game.clock + (diff if absf(diff) > 0.25 else diff * 0.3) + 24.0, 24.0)
	rain_target = target
	if absf(wet - Game.wet) > 0.2:
		Game.wet = wet


## Sun, moon, sky colours, ambient light and fog for the time and weather.
func _apply() -> void:
	var h := Game.clock
	# Sun height: up at 6:00, highest at 13:00, down at 20:00
	var day := sin((h - 6.0) / 14.0 * PI) if h >= 6.0 and h <= 20.0 else -sin(((h - 20.0) if h > 20.0 else h + 4.0) / 10.0 * PI)
	Game.darkness = clampf((0.12 - day) / 0.3, 0.0, 1.0)
	var dusk := clampf(1.0 - absf(day) / 0.25, 0.0, 1.0)
	var wet := Game.wet
	var dark := Game.darkness
	var grey := maxf(wet, cover * 0.7)
	var top := DAY_TOP.lerp(RAIN_TOP, grey * 0.95).lerp(NIGHT_TOP, dark)
	var hor := DAY_HORIZON.lerp(DUSK_HORIZON, dusk * (1.0 - wet) * (1.0 - dark * 0.6)).lerp(RAIN_HORIZON, wet * 0.7).lerp(NIGHT_HORIZON, dark)
	sky_mat.sky_top_color = top
	sky_mat.sky_horizon_color = hor
	sky_mat.ground_horizon_color = hor
	sky_mat.ground_bottom_color = hor.darkened(0.5)
	if day > 0.0:
		# The sun across the sky, east to west
		var arc := (h - 6.0) / 14.0
		sun.rotation = Vector3(-asin(clampf(day, 0.06, 1.0)) * 0.95, deg_to_rad(-70.0 + arc * 180.0), 0)
		sun.light_color = Color(1.0, 0.96, 0.88).lerp(Color(1.0, 0.65, 0.4), dusk)
		sun.light_energy = lerpf(0.25, 1.5, clampf(day * 3.0, 0.0, 1.0)) * (1.0 - wet * 0.55)
	else:
		# Moonlight
		sun.rotation = Vector3(deg_to_rad(-55), deg_to_rad(150), 0)
		sun.light_color = Color(0.55, 0.65, 1.0)
		sun.light_energy = lerpf(0.25, 0.18, dark) * (1.0 - wet * 0.5)
	env.ambient_light_color = Color(0.66, 0.66, 0.68).lerp(Color(0.25, 0.3, 0.45), dark)
	env.ambient_light_energy = lerpf(0.85, 0.35, dark) * (1.0 - wet * 0.15)
	env.fog_light_color = hor
	env.fog_density = 0.0011 + wet * 0.006 + dark * 0.0008
	# Lamp heads and headlights glow brighter in the dark
	_lamp_mat.emission_energy_multiplier = lerpf(2.0, 7.0, dark)
	_head_mat.emission_energy_multiplier = lerpf(2.2, 6.0, dark)


## Light the street lamps closest to the camera (once it's dark enough).
func _place_lamps() -> void:
	var on := Game.darkness > 0.35 or (Game.wet > 0.6 and Game.darkness > 0.15)
	var cam: Camera3D = get_viewport().get_camera_3d()
	if not on or cam == null or Game.city == null:
		for o in _lights:
			o.visible = false
		return
	var c := cam.global_position
	var near: Array = []
	for L in Game.city.lamps:
		if L.down:
			continue
		var d: float = Vector2(L.p.x - c.x, L.p.z - c.z).length_squared()
		if d < 90.0 * 90.0:
			near.append([d, L.head])
	near.sort_custom(func(a, b): return a[0] < b[0])
	var e := clampf((Game.darkness - 0.2) / 0.5, 0.3, 1.0) * 3.2
	for i in _lights.size():
		var o: OmniLight3D = _lights[i]
		if i < near.size():
			o.global_position = near[i][1]
			o.light_energy = e
			o.visible = true
		else:
			o.visible = false


## Our car's headlights at night (a real light on the road ahead).
func _headlights() -> void:
	var v = Game.player.vehicle if Game.player else null
	var want: bool = v != null and v.has_method("is_car") and Game.darkness > 0.3
	if not want:
		if _head and is_instance_valid(_head):
			_head.queue_free()
		_head = null
		return
	if _head and is_instance_valid(_head) and _head.get_parent() == v:
		return
	if _head and is_instance_valid(_head):
		_head.queue_free()
	_head = SpotLight3D.new()
	_head.position = Vector3(0, 0.8, -2.4)
	_head.rotation.x = deg_to_rad(-6.0)
	_head.spot_range = 38.0
	_head.spot_angle = 32.0
	_head.light_energy = 3.0
	_head.light_color = Color(1.0, 0.95, 0.85)
	_head.shadow_enabled = false
	v.add_child(_head)
