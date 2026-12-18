extends CharacterBody3D
## Arcade car. Driven by the player, by traffic AI along the road grid,
## or by police AI chasing the player. Can be wrecked and blown up.

const NPC = preload("res://scripts/npc.gd")

const COLORS := [Color(0.8, 0.15, 0.15), Color(0.15, 0.35, 0.8), Color(0.95, 0.95, 0.95), Color(0.12, 0.12, 0.14),
	Color(0.95, 0.75, 0.1), Color(0.2, 0.6, 0.35), Color(0.55, 0.55, 0.6), Color(0.9, 0.45, 0.1)]

var police := false
var driver := "none"      # none | ai | police | player
var paint := Color.RED
var speed := 0.0
var steer := 0.0
var health := 100.0
var wrecked := false
var max_speed := 30.0
var parts: Array = []
var lights: Array = []
var siren_t := 0.0
var smoke_t := 0.0
# Traffic AI
var at := Vector2i.ZERO
var dir := Vector2i(1, 0)
var target := Vector3.ZERO
var stuck_t := 0.0
var reverse_t := 0.0
var deployed := false


func _ready() -> void:
	add_to_group("vehicle")
	add_to_group("damageable")
	if police:
		add_to_group("police_car")
		paint = Color(0.95, 0.95, 0.97)
		max_speed = 36.0
	collision_layer = Game.L_VEHICLE
	collision_mask = Game.L_WORLD | Game.L_VEHICLE
	floor_snap_length = 0.5
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.0, 1.2, 4.2)
	cs.shape = bs
	cs.position.y = 0.6
	add_child(cs)
	_build()
	if driver == "ai" or driver == "police":
		_ai_start()


func is_car() -> bool:
	return true


func _build() -> void:
	parts.append(Game.box(Vector3(2.0, 0.7, 4.2), Vector3(0, 0.65, 0), paint, self))
	parts.append(Game.box(Vector3(1.8, 0.6, 2.2), Vector3(0, 1.3, 0.2), paint.darkened(0.1), self))
	Game.box(Vector3(1.7, 0.45, 0.05), Vector3(0, 1.3, -0.92), Color(0.2, 0.3, 0.4), self)
	Game.box(Vector3(1.7, 0.45, 0.05), Vector3(0, 1.3, 1.32), Color(0.2, 0.3, 0.4), self)
	Game.box(Vector3(1.82, 0.4, 1.8), Vector3(0, 1.3, 0.2), Color(0.2, 0.3, 0.4), self)
	for x in [-1.0, 1.0]:
		for z in [-1.35, 1.35]:
			Game.box(Vector3(0.3, 0.7, 0.7), Vector3(x, 0.35, z), Color(0.08, 0.08, 0.08), self)
		lights.append(Game.box(Vector3(0.4, 0.2, 0.05), Vector3(x * 0.65, 0.75, -2.11), Color(1, 0.95, 0.7), self, true))
		Game.box(Vector3(0.4, 0.2, 0.05), Vector3(x * 0.65, 0.75, 2.11), Color(0.8, 0.05, 0.05), self, true)
	if police:
		Game.box(Vector3(2.02, 0.3, 1.6), Vector3(0, 0.75, 0.1), Color(0.1, 0.12, 0.2), self)
		var red := Game.box(Vector3(0.6, 0.18, 0.4), Vector3(-0.35, 1.7, 0.2), Color(0.9, 0.1, 0.1), self, true)
		var blue := Game.box(Vector3(0.6, 0.18, 0.4), Vector3(0.35, 1.7, 0.2), Color(0.1, 0.3, 1.0), self, true)
		lights.append_array([red, blue])


# ---------------------------------------------------------------- driving

func _physics_process(delta: float) -> void:
	var throttle := 0.0
	var steer_in := 0.0
	var brake := false
	if not wrecked:
		match driver:
			"player":
				throttle = Input.get_axis("back", "forward")
				steer_in = Input.get_axis("right", "left")
				brake = Input.is_action_pressed("handbrake")
			"ai":
				var r := _ai_traffic(delta)
				throttle = r.x
				steer_in = r.y
				brake = r.z > 0.5
			"police":
				var r := _ai_police(delta)
				throttle = r.x
				steer_in = r.y
				brake = r.z > 0.5
	_drive(throttle, steer_in, brake, delta)
	if police and not wrecked:
		siren_t += delta
		var on := driver == "police" and Game.stars() > 0
		var flip := int(siren_t * 6.0) % 2 == 0
		lights[2].visible = (not on) or flip
		lights[3].visible = (not on) or not flip
	if health < 35.0 and not wrecked:
		smoke_t -= delta
		if smoke_t <= 0.0:
			smoke_t = 0.12
			Game.puff(global_position + transform.basis * Vector3(0, 1.0, -1.8), Color(0.2, 0.2, 0.2, 0.7), 0.6, 1.2)


func _drive(throttle: float, steer_in: float, brake: bool, delta: float) -> void:
	var accel := 15.0
	if throttle > 0.0:
		speed += accel * throttle * delta * (2.5 if speed < 0.0 else 1.0)
	elif throttle < 0.0:
		speed += accel * throttle * delta * (2.5 if speed > 0.0 else 0.6)
	else:
		speed = move_toward(speed, 0.0, 4.0 * delta)
	if brake:
		speed = move_toward(speed, 0.0, 28.0 * delta)
	speed = clampf(speed, -10.0, max_speed)
	steer = move_toward(steer, steer_in, 3.5 * delta)
	if is_on_floor() or driver != "player":
		var grip := clampf(absf(speed) / 5.0, 0.0, 1.0) * lerpf(1.0, 0.5, clampf(absf(speed) / max_speed, 0.0, 1.0))
		var turn := steer * 1.9 * grip * signf(speed)
		if brake and absf(speed) > 8.0:
			turn *= 1.6
		rotate_y(turn * delta)
	var fwd := -global_transform.basis.z
	var vy := velocity.y - 25.0 * delta
	velocity = fwd * speed
	velocity.y = vy
	move_and_slide()
	if is_on_floor():
		velocity.y = 0.0
	_collisions(fwd)
	if absf(speed) > 4.0 and not wrecked:
		_run_over(fwd)


func _collisions(fwd: Vector3) -> void:
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var n := c.get_normal()
		if absf(n.y) > 0.6:
			continue
		var impact := absf(speed) * absf(fwd.dot(n))
		if impact < 4.0:
			continue
		var col = c.get_collider()
		if impact > 7.0:
			take_damage(impact * 1.3, col, c.get_position())
			if driver == "player":
				Game.cam_rig.shake(clampf(impact / 30.0, 0.1, 0.6))
		if col and col.has_method("is_car") and impact > 6.0:
			col.take_damage(impact * 1.5, self, c.get_position())
			col.speed += speed * 0.4
		# Fast enough to smash straight through a wall
		if impact > 20.0 and col and col.has_method("destroy_sphere"):
			col.destroy_sphere(c.get_position() + fwd * 0.5, 1.8)
			if driver == "player":
				Game.crime(0.3)
			speed *= 0.7
		else:
			speed *= 0.35
		break


func _run_over(fwd: Vector3) -> void:
	var front := global_position + fwd * 1.6
	for n in get_tree().get_nodes_in_group("npc"):
		if n.dead:
			continue
		if n.global_position.distance_to(front) < 2.2:
			n.take_damage(absf(speed) * 7.0, Game.player if driver == "player" else self)
	var p := Game.player
	if driver != "player" and p and not p.dead and p.vehicle == null:
		if p.global_position.distance_to(front) < 2.0:
			p.take_damage(absf(speed) * 3.0, self)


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
		_ai_start()
		return Vector3.ZERO
	var tgt := Game.player_body()
	var to := tgt.global_position - global_position
	to.y = 0
	var d := to.length()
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
			reverse_t = 1.2
	else:
		stuck_t = 0.0
	var steer_v := _steer_to(to)
	var want := 26.0 if absf(steer_v) < 0.5 else 12.0
	return Vector3(clampf((want - speed) / 3.0, -1.0, 1.0), steer_v, 0)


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
	driver = "player"
	return true


func leave() -> void:
	driver = "none"


func exit_point() -> Vector3:
	return global_position - global_transform.basis.x * 2.2 + Vector3.UP * 0.3


# ---------------------------------------------------------------- damage

func take_damage(amount: float, src: Node, _pos = null) -> void:
	if wrecked:
		return
	health -= amount
	if health <= 0.0:
		_blow_up(src)


func _blow_up(src: Node) -> void:
	wrecked = true
	speed *= 0.3
	for p in parts:
		p.material_override = Game.mat(Color(0.12, 0.1, 0.09))
	for l in lights:
		l.visible = false
	var was_player := driver == "player"
	driver = "none"
	remove_from_group("damageable")
	var killer: Node = src
	if was_player:
		Game.player.die()
	Game.explode(global_position + Vector3.UP, 3.0, 90.0, killer)
	await get_tree().create_timer(45.0).timeout
	if is_instance_valid(self) and Game.player and global_position.distance_to(Game.player.global_position) > 60.0:
		queue_free()
