extends CharacterBody3D
## The player on foot: moving, shooting, robbing, getting in and out of vehicles.

const Humanoid = preload("res://scripts/humanoid.gd")

var model: Node3D
var shape: CollisionShape3D
var health := 100.0
var vehicle: Node3D = null
var dead := false
var parachute := false
var chute: Node3D
var wi := 0
var cooldown := 0.0
var regen_wait := 0.0
var fall_speed := 0.0
var aiming := false
var weapons := [
	{"name": "Pistol", "dmg": 34.0, "rate": 0.3, "auto": false, "ammo": 150, "spread": 0.008, "kind": "hit"},
	{"name": "Rifle", "dmg": 22.0, "rate": 0.09, "auto": true, "ammo": 600, "spread": 0.02, "kind": "hit"},
	{"name": "Rocket launcher", "dmg": 140.0, "rate": 0.9, "auto": false, "ammo": 30, "spread": 0.0, "kind": "rocket"},
]


func _ready() -> void:
	add_to_group("damageable")
	add_to_group("player")
	collision_layer = Game.L_CHAR
	collision_mask = Game.L_WORLD | Game.L_CHAR | Game.L_VEHICLE
	floor_snap_length = 0.3
	shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	shape.shape = cap
	shape.position.y = 0.9
	add_child(shape)
	model = Humanoid.new()
	add_child(model)
	var shirt: Color = Net.SLOT_COLORS[Net.my_slot] if Net.active else Color(0.92, 0.32, 0.22)
	model.build(shirt, Color(0.2, 0.24, 0.38), Color(0.93, 0.74, 0.58), Color(0.22, 0.13, 0.08))
	model.set_gun(true)
	model.step.connect(_on_step)
	chute = Node3D.new()
	add_child(chute)
	Game.box(Vector3(3.2, 0.3, 2.2), Vector3(0, 4.2, 0), Color(0.95, 0.4, 0.15), chute)
	Game.box(Vector3(0.04, 2.3, 0.04), Vector3(-1.4, 3.0, 0), Color(0.9, 0.9, 0.9), chute)
	Game.box(Vector3(0.04, 2.3, 0.04), Vector3(1.4, 3.0, 0), Color(0.9, 0.9, 0.9), chute)
	chute.visible = false


func _on_step() -> void:
	if is_on_floor() and vehicle == null:
		var run := Vector2(velocity.x, velocity.z).length() > 7.0
		Sfx.play("step", global_position, -4.0 if run else -8.0, 1.1 if run else 1.0, 3.0)


func weapon() -> Dictionary:
	return weapons[wi]


func _physics_process(delta: float) -> void:
	if dead:
		return
	if vehicle:
		if not is_instance_valid(vehicle):
			vehicle = null
			_show(true)
			return
		global_position = vehicle.global_position
		if Input.is_action_just_pressed("vehicle"):
			exit_vehicle()
		return
	cooldown -= delta
	regen_wait -= delta
	if regen_wait <= 0.0 and health < 100.0:
		health = minf(100.0, health + 4.0 * delta)

	var yaw: float = Game.cam_rig.yaw
	var input := Input.get_vector("left", "right", "forward", "back")
	var dir := Vector3(input.x, 0, input.y).rotated(Vector3.UP, yaw)
	var spd := 9.0 if Input.is_action_pressed("sprint") else 5.0
	var accel := 12.0 if is_on_floor() else 3.0
	velocity.x = move_toward(velocity.x, dir.x * spd, accel * spd * delta)
	velocity.z = move_toward(velocity.z, dir.z * spd, accel * spd * delta)
	if is_on_floor():
		if fall_speed < -16.0:
			take_damage((-fall_speed - 16.0) * 6.0, null, global_position)
		fall_speed = 0.0
		if Input.is_action_just_pressed("jump"):
			velocity.y = 6.5
	else:
		velocity.y -= 20.0 * delta
		if parachute:
			velocity.y = maxf(velocity.y, -7.0)
		fall_speed = velocity.y
	move_and_slide()
	if is_on_floor():
		parachute = false
	chute.visible = parachute

	aiming = Input.is_action_pressed("aim") or Input.is_action_pressed("shoot")
	if aiming:
		model.rotation.y = lerp_angle(model.rotation.y, yaw, 0.5)
	elif dir.length() > 0.1:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-dir.x, -dir.z), clampf(10.0 * delta, 0, 1))
	model.aiming = aiming
	model.animate(Vector2(velocity.x, velocity.z).length(), delta)

	for i in 3:
		if Input.is_action_just_pressed("w%d" % (i + 1)):
			wi = i
	var w := weapon()
	var want_shot: bool = Input.is_action_pressed("shoot") if w.auto else Input.is_action_just_pressed("shoot")
	if want_shot and cooldown <= 0.0 and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_shoot(w)
	if Input.is_action_just_pressed("interact"):
		_interact()
	if Input.is_action_just_pressed("vehicle"):
		_try_enter()
	if global_position.y < -30.0:
		take_damage(999.0, null, global_position)


func _input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and vehicle == null:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			wi = (wi + 2) % 3
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			wi = (wi + 1) % 3


func _shoot(w: Dictionary) -> void:
	if w.ammo <= 0:
		Game.say("Out of ammo")
		Sfx.play("click", global_position + Vector3.UP, -4.0, 1.0, 3.0)
		cooldown = 0.5
		return
	w.ammo -= 1
	cooldown = w.rate
	var cam: Camera3D = Game.cam_rig.cam
	var fwd := -cam.global_transform.basis.z
	var from := cam.global_position
	var far := from + fwd * 400.0
	var hit := Game.ray(from, far, [get_rid()])
	var aim_pt: Vector3 = hit.position if hit else far
	var muzzle := global_position + Vector3.UP * 1.4 + model.global_transform.basis.x * 0.35 + fwd * 0.5
	var d := (aim_pt - muzzle).normalized()
	var snd := "rocket" if w.kind == "rocket" else ("rifle" if w.name == "Rifle" else "pistol")
	if w.kind == "rocket":
		Game.spawn_rocket(muzzle + d * 0.6, d, self)
		Net.rocket(muzzle + d * 0.6, d, 70.0)
	else:
		d = (d + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * w.spread).normalized()
		var h := Game.ray(muzzle, muzzle + d * 300.0, [get_rid()])
		var end: Vector3 = h.position if h else muzzle + d * 300.0
		Game.tracer(muzzle, end)
		Net.shot(muzzle, end, snd, not h.is_empty())
		if h:
			Game.bullet_hit(h, w.dmg, self)
	Game.puff(muzzle, Color(1, 0.8, 0.3), 0.18, 0.06, true)
	Sfx.play(snd, muzzle, 0.0, 1.0, 16.0)
	Game.alert(global_position, 35.0)
	if Game.heat < 1.0:
		Game.crime(0.1)
	else:
		Game.last_crime = Game.now()


## What E / F would do right now, for the on-screen prompt.
func hint() -> String:
	if dead:
		return ""
	if vehicle:
		return "F  get out"
	var t := ""
	var s := _store_here()
	if s:
		t = s.hint()
	elif _npc_in_front():
		t = "E  rob this person"
	var v := _nearest_vehicle()
	if v:
		t += ("     " if t != "" else "") + "F  get in"
	return t


func _store_here() -> Node:
	for s in get_tree().get_nodes_in_group("store"):
		if s.player_in:
			return s
	return null


func _npc_in_front() -> Node:
	var best: Node = null
	var bd := 2.6
	var fwd := -model.global_transform.basis.z
	for n in get_tree().get_nodes_in_group("npc"):
		if n.dead or n.is_cop or n.role == "clerk" or n.state == "handsup":
			continue
		var to: Vector3 = n.global_position - global_position
		var d := to.length()
		if d < bd and fwd.dot(to.normalized()) > 0.3:
			bd = d
			best = n
	return best


func _nearest_vehicle() -> Node3D:
	var best: Node3D = null
	var bd := 99.0
	for v in get_tree().get_nodes_in_group("vehicle"):
		if v.wrecked or Net.occupied_by_other(v):
			continue
		var d: float = v.global_position.distance_to(global_position)
		var reach := 6.5 if v.has_method("is_plane") else (5.0 if v.has_method("is_tank") else 3.8)
		if d < reach and d < bd:
			bd = d
			best = v
	return best


func _interact() -> void:
	var n := _npc_in_front()
	if n:
		n.rob(self)


func _try_enter() -> void:
	var v := _nearest_vehicle()
	if v and v.enter(self):
		Net.claim(v)
		vehicle = v
		Sfx.play("door", v.global_position, -2.0, 1.0, 4.0)
		_show(false)
		if v.has_method("is_jet"):
			Game.cam_rig.follow(v, 20.0, 3.6)
		elif v.has_method("is_plane"):
			Game.cam_rig.follow(v, 16.0, 3.0)
		elif v.has_method("is_tank"):
			Game.cam_rig.follow(v, 10.5, 3.4)
		else:
			Game.cam_rig.follow(v, 7.5, 1.8)
		Game.cam_rig.yaw = v.global_rotation.y


func exit_vehicle() -> void:
	if vehicle == null:
		return
	var v := vehicle
	var out: Vector3 = v.exit_point()
	var airborne: bool = v.has_method("is_plane") and not v.is_on_floor()
	v.leave()
	vehicle = null
	Sfx.play("door", v.global_position, -2.0, 0.9, 4.0)
	global_position = out
	velocity = Vector3.ZERO
	fall_speed = 0.0
	parachute = airborne
	if airborne:
		Game.say("Parachute open!")
	_show(true)
	Game.cam_rig.follow(self, 4.5, 1.6)


func _show(on: bool) -> void:
	visible = on
	shape.disabled = not on


func take_damage(amount: float, src: Node, _pos = null) -> void:
	if dead:
		return
	if vehicle and src != vehicle:
		return
	health -= amount
	regen_wait = 6.0
	if Game.hud:
		Game.hud.flash_damage()
	if health <= 0.0:
		die()


func die() -> void:
	if dead:
		return
	dead = true
	health = 0.0
	if vehicle and is_instance_valid(vehicle):
		var v := vehicle
		vehicle = null
		v.leave()
		global_position = v.global_position + Vector3.UP
	_show(true)
	shape.disabled = true
	parachute = false
	chute.visible = false
	var tw := create_tween()
	tw.tween_property(model, "rotation:x", PI / 2, 0.4)
	Game.hud.big_text("FLATTENED", 3.5)
	Net.report_death()
	await get_tree().create_timer(4.0).timeout
	_respawn()


## Where this player starts and wakes up (online players stand side by side).
static func spawn_point() -> Vector3:
	var slot := Net.my_slot if Net.active else 0
	return Game.city.corner_pos(Game.city.SPAWN) + Vector3(slot * 1.6, 0.2, 0)


func _respawn() -> void:
	var lost := int(Game.money * 0.1)
	Game.money -= lost
	Game.clear_heat()
	for c in get_tree().get_nodes_in_group("cop"):
		c.calm_down()
	global_position = spawn_point()
	velocity = Vector3.ZERO
	model.rotation = Vector3.ZERO
	health = 100.0
	dead = false
	_show(true)
	Game.cam_rig.follow(self, 4.5, 1.6)
	for w in weapons:
		w.ammo = maxi(w.ammo, {"Pistol": 60, "Rifle": 200, "Rocket launcher": 10}[w.name])
	Game.say("Patched up at the clinic. Medical bill: $%d" % lost)
