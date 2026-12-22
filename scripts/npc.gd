extends CharacterBody3D
## Pedestrians and police officers on foot.
## Pedestrians stroll the sidewalks, flee from gunfire and can be robbed.
## Officers chase the player while there is a wanted level. With a low one
## (and as long as the player isn't shooting back) they try to arrest:
## catch them and cuff them. Otherwise they shoot. They cuff a robber who
## puts their hands up.
## Soldiers (role "soldier") guard the air base gate and fire on intruders.
## Suspects (role "suspect") are AI criminals for cop players: masked, armed,
## they run or shoot it out, and give up when held at gunpoint or hurt.
## Dealers (role "dealer") stand on a street corner selling drugs (estate.gd);
## a cop can bust them.

const Humanoid = preload("res://scripts/humanoid.gd")

const SHIRTS := [Color(0.2, 0.45, 0.8), Color(0.85, 0.75, 0.2), Color(0.3, 0.65, 0.4), Color(0.9, 0.9, 0.9),
	Color(0.6, 0.25, 0.6), Color(0.15, 0.15, 0.17), Color(0.95, 0.5, 0.6), Color(0.5, 0.35, 0.25)]
const PANTS := [Color(0.2, 0.22, 0.3), Color(0.15, 0.15, 0.15), Color(0.45, 0.4, 0.3), Color(0.3, 0.35, 0.5)]
const SKINS := [Color(0.96, 0.8, 0.66), Color(0.85, 0.65, 0.48), Color(0.62, 0.43, 0.3), Color(0.42, 0.28, 0.2)]
const HAIRS := [Color(0.1, 0.08, 0.06), Color(0.35, 0.22, 0.1), Color(0.85, 0.7, 0.35), Color(0.6, 0.6, 0.6)]

var model: Node3D
var is_cop := false
var health := 50.0
var dead := false
var state := "walk"
var target := Vector3.ZERO
var cur := Vector2i.ZERO
var prev := Vector2i(-99, -99)
var speed := 1.6
var state_t := 0.0
var threat := Vector3.ZERO
var shoot_cd := 1.0
var cash := 0
var stuck_t := 0.0
var role := "ped"     # ped | clerk | suspect | soldier | dealer | guard (the dealers' stash)
var home := Vector3.ZERO      # soldier, dealer: their post
var home_yaw := 0.0
var seat_car: Node3D = null   # suspect in the back of this car
var _aim_t := 0.0
var shape: CollisionShape3D
var pool: MeshInstance3D
# People far from the player update less often and don't animate
var _near := true
var _lod_acc := 0.0
var _lod_off := 0
var net_key := ""            # online: an officer the other players see too (net.gd)
var net_puppet := false      # a copy of another player's officer: it just follows along
var _net_pos := Vector3.ZERO
var _net_yaw := 0.0
var _net_spd := 0.0
var _hit_by_me_t := -100.0


func _ready() -> void:
	add_to_group("npc")
	add_to_group("damageable")
	if is_cop and not net_puppet:
		add_to_group("cop")      # (a copy doesn't look for us, or keep our wanted level up)
	collision_layer = Game.L_CHAR
	collision_mask = Game.L_WORLD | Game.L_VEHICLE
	floor_snap_length = 0.3
	shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.8
	shape.shape = cap
	shape.position.y = 0.9
	add_child(shape)
	model = Humanoid.new()
	add_child(model)
	_lod_off = randi() % 8
	if is_cop:
		model.build(Color(0.18, 0.28, 0.55), Color(0.1, 0.12, 0.2), SKINS.pick_random(), HAIRS.pick_random(), Color(0.1, 0.12, 0.25))
		health = 80.0
		speed = 1.5
	elif role == "soldier" or role == "guard":
		add_to_group(role)
		if role == "guard":
			# Leather jackets and sunglasses-dark caps; the dealers pay them well
			model.build(Color(0.14, 0.12, 0.11), Color(0.2, 0.2, 0.24), SKINS.pick_random(), HAIRS.pick_random(), Color(0.08, 0.08, 0.09))
			health = 90.0
			cash = randi_range(150, 350)
		else:
			var olive := Color(0.32, 0.37, 0.24)
			model.build(olive, olive.darkened(0.25), SKINS.pick_random(), HAIRS.pick_random(), Color(0.27, 0.31, 0.2))
			health = 120.0
		speed = 1.6
		model.set_weapon("ar15" if role == "soldier" or randf() < 0.4 else "shotgun")
		model.set_gun(true)
		model.step.connect(_on_step)
		home = global_position
		model.rotation.y = home_yaw
		state = "guard"
		return
	elif role == "dealer":
		add_to_group("dealer")
		model.build(Color(0.35, 0.18, 0.45), Color(0.12, 0.12, 0.16), SKINS.pick_random(), HAIRS.pick_random(), Color(0.3, 0.15, 0.4))
		health = 60.0
		cash = randi_range(150, 400)
		model.set_gun(false)
		home = global_position
		model.rotation.y = home_yaw
		state = "dealer"
		return
	elif role == "suspect":
		add_to_group("suspect")
		model.build(Color(0.16, 0.16, 0.18), Color(0.12, 0.12, 0.14), SKINS.pick_random(), HAIRS.pick_random(), Color(0, 0, 0, 0), Color(0.07, 0.07, 0.08))
		health = 60.0
		speed = 1.8
		cash = randi_range(100, 300)
		model.set_weapon("glock")
		model.set_gun(true)
		model.step.connect(_on_step)
		cur = Game.city.nearest_corner(global_position)
		_pick_next()
		return
	else:
		var shirt: Color = Color(0.15, 0.55, 0.35) if role == "clerk" else SHIRTS.pick_random()
		model.build(shirt, PANTS.pick_random(), SKINS.pick_random(), HAIRS.pick_random())
		speed = randf_range(1.3, 1.9)
		cash = randi_range(15, 140)
	model.set_gun(is_cop)
	model.step.connect(_on_step)
	if role == "clerk":
		state = "clerk"
		return
	cur = Game.city.nearest_corner(global_position)
	_pick_next()


func _on_step() -> void:
	if Game.player and global_position.distance_to(Game.player.global_position) < 18.0:
		Sfx.play("step", global_position, -13.0 if state == "walk" else -8.0, 1.05, 2.5)


func _pick_next() -> void:
	var opts: Array = []
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var n: Vector2i = cur + d
		if n.x < 0 or n.y < 0 or n.x >= Game.city.lattice_n() or n.y >= Game.city.lattice_n():
			continue
		if n == prev and randf() < 0.9:
			continue
		opts.append(n)
	if opts.is_empty():
		opts.append(prev)
	var nxt: Vector2i = opts.pick_random()
	prev = cur
	cur = nxt
	target = Game.city.corner_pos(cur) + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))


## Physics ticks between updates: every tick close by, fewer far away, and
## only now and then for someone standing still out of sight.
func _lod_every() -> int:
	if Game.player == null:
		return 1
	var d2 := global_position.distance_squared_to(Game.player_body().global_position)
	if net_key != "" and Net.active:
		var o: float = Net.nearest_other(global_position)[1]
		d2 = minf(d2, o * o)     # someone else is watching
	_near = d2 < 70.0 * 70.0
	if state == "chase":
		return 1 if d2 < 50.0 * 50.0 else 2
	if state in ["clerk", "cower", "held"]:
		return 1 if d2 < 15.0 * 15.0 else 8
	if d2 < 35.0 * 35.0:
		return 1
	return 2 if d2 < 70.0 * 70.0 else 4


func _physics_process(delta: float) -> void:
	if dead:
		return
	if net_puppet:
		_net_follow(delta)
		return
	if role == "suspect":
		_suspect(delta)
		return
	if role == "soldier" or role == "guard":
		_soldier(delta)
		return
	if role == "dealer":
		_dealer(delta)
		return
	_lod_acc += delta
	var every := _lod_every()
	if every > 1 and (Engine.get_physics_frames() + _lod_off) % every != 0:
		return
	delta = _lod_acc
	_lod_acc = 0.0
	state_t -= delta
	shoot_cd -= delta
	var move := Vector3.ZERO
	var spd := speed
	if is_cop and state != "chase" and Game.stars() > 0 and Game.player_alive():
		if global_position.distance_to(Game.player_body().global_position) < 90.0 * (1.0 - 0.4 * Game.darkness):
			state = "chase"
	match state:
		"clerk", "cower", "held":
			_move(Vector3.ZERO, 0.0, delta)
			return
		"walk":
			var to := target - global_position
			to.y = 0
			if to.length() < 1.0:
				_pick_next()
			move = to.normalized()
		"flee":
			var away := global_position - threat
			away.y = 0
			move = away.normalized()
			spd = 5.5
			if state_t <= 0.0:
				_resume_walk()
		"handsup":
			if state_t <= 0.0:
				model.hands_up = false
				if cash > 0:
					Game.add_money(cash, "handed over")
					cash = 0
				state = "flee"
				state_t = 8.0
				threat = Game.player.global_position
		"chase":
			_chase(delta)
			return
	_move(move, spd, delta)


func _move(move: Vector3, spd: float, delta: float) -> void:
	velocity.x = move.x * spd
	velocity.z = move.z * spd
	if not is_on_floor():
		velocity.y -= 20.0 * delta
	else:
		velocity.y = -0.5
	move_and_slide()
	if move.length() > 0.1:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-move.x, -move.z), clampf(8.0 * delta, 0, 1))
		# Walking into a wall for a while: pick somewhere else to go
		if get_real_velocity().length() < spd * 0.3:
			stuck_t += delta
			if stuck_t > 1.5:
				stuck_t = 0.0
				if state == "walk":
					var back := cur
					cur = prev
					prev = back
					target = Game.city.corner_pos(cur)
				elif state == "flee":
					threat = global_position + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
		else:
			stuck_t = 0.0
	if _near:
		model.animate(Vector2(velocity.x, velocity.z).length(), delta)


func _resume_walk() -> void:
	state = "walk"
	model.aiming = false
	cur = Game.city.nearest_corner(global_position)
	prev = Vector2i(-99, -99)
	_pick_next()


func _chase(delta: float) -> void:
	if Game.stars() == 0 or not Game.player_alive():
		_resume_walk()
		return
	var tgt := Game.player_body()
	var aim_at := tgt.global_position + Vector3.UP * 1.0
	var to := aim_at - global_position
	to.y = 0
	var d := to.length()
	if Game.player.hands_up and Game.player.in_car() == null:
		# They gave up: walk over, gun on them, and cuff them
		model.aiming = true
		_move(to.normalized() if d > 1.8 else Vector3.ZERO, 4.0, delta)
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-to.x, -to.z), 0.3)
		if d < 4.0:   # (reaching round a car in the way)
			Game.player.ai_arrest()
			_resume_walk()
		return
	# Low wanted level and they're not fighting back: arrest, don't shoot
	var p := Game.player
	var fighting: bool = Game.stars() >= 3 or Game.now() - Game.resist_t < 20.0
	if not fighting and p.in_car() == null:
		model.aiming = d < 10.0
		_move(to.normalized() if d > 1.3 else Vector3.ZERO, 5.6, delta)
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-to.x, -to.z), 0.3)
		if d < 2.0:
			p.police_grab(delta)
		return
	var move := Vector3.ZERO
	if d > 10.0:
		move = to.normalized()
	model.aiming = d < 35.0
	if not fighting:
		# A car thief driving off: no shooting into traffic
		model.aiming = false
		_move(move, 5.2, delta)
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-to.x, -to.z), 0.3)
		return
	_move(move, 5.2, delta)
	model.rotation.y = lerp_angle(model.rotation.y, atan2(-to.x, -to.z), 0.3)
	if d < 35.0 and shoot_cd <= 0.0:
		shoot_cd = randf_range(0.6, 1.2)
		var muzzle := global_position + Vector3.UP * 1.45
		var hit := Game.ray(muzzle, aim_at, [get_rid()])
		if hit and (hit.collider == tgt or hit.collider == Game.player):
			var miss := Vector3(randf_range(-1.5, 1.5), randf_range(-0.5, 1.5), randf_range(-1.5, 1.5))
			if randf() < 0.3:
				miss = Vector3.ZERO
				tgt.take_damage(7.0, self, aim_at)
			Game.tracer(muzzle, aim_at + miss, Color(1, 0.7, 0.4))
			Sfx.play("cop_shot", muzzle, -2.0, 1.08, 14.0)
			Net.shot(muzzle, aim_at + miss, "cop_shot", false)


func hold_up() -> void:
	state = "held"
	model.hands_up = true


func cower() -> void:
	state = "cower"
	model.hands_up = true


func face(p: Vector3) -> void:
	var to := p - global_position
	model.rotation.y = lerp_angle(model.rotation.y, atan2(-to.x, -to.z), 0.2)


func panic(from: Vector3) -> void:
	if role == "clerk":
		if not dead and state == "clerk":
			cower()
		return
	if dead or is_cop or state == "handsup" or role == "soldier" or role == "dealer" or role == "guard":
		return
	if role == "suspect":
		if state == "walk":
			state = "flee"
			state_t = 20.0
		return
	state = "flee"
	threat = from
	state_t = randf_range(6.0, 10.0)


func rob(_robber: Node) -> void:
	if dead or is_cop or state == "handsup" or role == "clerk" or role == "dealer":
		return
	state = "handsup"
	state_t = 1.8
	model.hands_up = true
	model.rotation.y = atan2(-(Game.player.global_position - global_position).x, -(Game.player.global_position - global_position).z)
	Game.crime(1.0, "Mugging")


func calm_down() -> void:
	if dead:
		return
	if role == "clerk":
		state = "clerk"
		model.hands_up = false
		return
	_resume_walk()


func take_damage(amount: float, src: Node, pos = null) -> void:
	if state == "seated" or state == "jailed":
		return    # in the back of a police car, or in the interrogation room
	if dead:
		_hit_corpse(amount, src, pos)
		return
	if net_puppet:
		# Another player's officer: their computer works out what it does to them
		if pos is Vector3 and amount < 60.0:
			model.splatter(pos, Vector3.ZERO, 2)
		if src == Game.player or (src != null and src == Game.player.vehicle):
			_hit_by_me_t = Game.now()
			Game.resist_t = Game.now()
			if Game.stars() == 0:
				Game.crime(1.0, "Assaulting an officer")
		Net.npc_damage(self, amount, pos)
		return
	if pos is Vector3 and amount < 60.0:
		model.splatter(pos, Vector3.ZERO, 2)
	health -= amount
	if src == Game.player or (src != null and src == Game.player.vehicle):
		if is_cop:
			Game.resist_t = Game.now()
		if is_cop and Game.stars() == 0:
			Game.crime(1.0, "Assaulting an officer")
		if role == "soldier" and Game.story:
			Game.story.soldier_hurt()
		if role == "guard" and Game.story:
			Game.story.heists.guards_hurt()
	if health <= 0.0:
		_die(src)
		_gore(amount, src, pos)
		if net_key != "":
			Net.npc_died(self, amount, pos)
	elif not is_cop:
		panic(src.global_position if src is Node3D else global_position)


func _die(src: Node) -> void:
	dead = true
	model.hands_up = false
	model.aiming = false
	# The body can still be shot (and pulled apart), but nobody bumps into it
	collision_layer = Game.L_CORPSE
	collision_mask = 0
	var box := BoxShape3D.new()
	box.size = Vector3(0.6, 0.4, 1.9)
	shape.shape = box
	shape.rotation.y = model.rotation.y
	shape.position = Vector3(0, 0.3, 0.9).rotated(Vector3.UP, model.rotation.y)
	var tw := create_tween()
	tw.tween_property(model, "rotation:x", PI / 2, 0.35)
	tw.parallel().tween_property(model, "position:y", 0.15, 0.35)
	# Blood pool spreading under the body
	pool = Game.box(Vector3(1.6, 0.02, 2.2), shape.position * Vector3(1, 0, 1) + Vector3(0, 0.04, 0), Humanoid.BLOOD.darkened(0.25), self)
	pool.rotation.y = model.rotation.y
	pool.scale = Vector3(0.15, 1, 0.15)
	create_tween().tween_property(pool, "scale", Vector3.ONE, 4.0).set_ease(Tween.EASE_OUT)
	if role == "suspect" and Net.my_team == "cop" and (src == Game.player or (src != null and src == Game.player.vehicle)):
		Game.add_money(120, "Suspect down")
	if src == Game.player or (src != null and src == Game.player.vehicle):
		if role == "soldier":
			Game.crime(1.5, "Soldier down!", "Soldier killed at the air base")
		elif role == "guard":
			pass    # nobody calls the police about the dealers' muscle
		else:
			Game.crime(1.5 if is_cop else 1.0, "Officer down!" if is_cop else "")
	if cash > 0:
		Game.spawn_cash(global_position, cash)
		cash = 0
	await get_tree().create_timer(30.0).timeout
	queue_free()


# ---------------------------------------------------------------- online copies

func net_set(pos: Vector3, yaw: float, spd: float, flags: int) -> void:
	_net_pos = pos
	_net_yaw = yaw
	_net_spd = spd
	model.aiming = flags & 1 != 0
	model.hands_up = flags & 2 != 0


func _net_follow(delta: float) -> void:
	if global_position.distance_to(_net_pos) > 8.0:
		global_position = _net_pos
	else:
		global_position = global_position.lerp(_net_pos, clampf(12.0 * delta, 0.0, 1.0))
	model.rotation.y = lerp_angle(model.rotation.y, _net_yaw, clampf(12.0 * delta, 0.0, 1.0))
	if Game.player and global_position.distance_squared_to(Game.player_body().global_position) < 70.0 * 70.0:
		model.animate(_net_spd, delta)


## The other player's computer says this officer is down.
func net_die(amount: float, pos) -> void:
	health = 0.0
	_die(null)
	_gore(amount, null, pos)
	if Game.now() - _hit_by_me_t < 3.0:
		Game.crime(1.5, "Officer down!")


## What comes off when someone dies, depending on what killed them.
func _gore(amount: float, src: Node, pos) -> void:
	var from := global_position
	if pos is Vector3:
		from = pos
	elif src is Node3D:
		from = src.global_position
	var away := global_position + Vector3.UP - from
	away = away.normalized() if away.length() > 0.1 else Vector3.UP
	if amount >= 60.0:
		# Explosion or a fast car: several parts fly off
		var n := clampi(int(amount / 45.0), 1, 4)
		var opts: Array = model.attached()
		opts.shuffle()
		for i in mini(n, opts.size()):
			model.detach(opts[i], away * randf_range(6.0, 11.0) + Vector3.UP * 4.0)
	elif pos is Vector3:
		# A bullet: the part it hit may come off
		var part: String = model.part_at(pos)
		if part == "head" and randf() < 0.85:
			model.detach(part, away * 5.0 + Vector3.UP * 3.0)
		elif part != "" and randf() < 0.5:
			model.detach(part, away * 4.0)


## Shooting or blowing up a body pulls it apart further.
func _hit_corpse(amount: float, src: Node, pos) -> void:
	if amount >= 60.0:
		_gore(amount, src, pos)
		return
	if pos is Vector3:
		var part: String = model.part_at(pos)
		var away: Vector3 = (pos - (src.global_position if src is Node3D else pos + Vector3.UP)).normalized()
		if part != "":
			model.detach(part, away * 4.0 + Vector3.UP * 2.0)
		else:
			model.splatter(pos, away, 3)


# ---------------------------------------------------------------- AI criminals

## A suspect's mind: hang around until a cop shows up, then run or shoot it
## out. Held at gunpoint (or badly hurt) they give up and can be cuffed.
func _suspect(delta: float) -> void:
	state_t -= delta
	shoot_cd -= delta
	var p := Game.player
	match state:
		"jailed":
			velocity = Vector3.ZERO
			return
		"seated":
			if not is_instance_valid(seat_car) or seat_car.wrecked:
				# The car is gone: out on the road, still in cuffs
				state = "cuffed"
				visible = true
				shape.set_deferred("disabled", false)
				return
			global_position = seat_car.global_position + Vector3.UP * 0.3
			return
		"cuffed":
			var to := p.global_position - global_position
			to.y = 0
			var d := to.length()
			if p.in_car() == null and d > 25.0:
				global_position = p.global_position - to.normalized() * 2.0
				return
			_move(to.normalized() if d > 2.0 and p.in_car() == null else Vector3.ZERO, clampf(d * 1.6, 1.5, 7.0), delta)
			return
		"surrender":
			_move(Vector3.ZERO, 0.0, delta)
			face(p.global_position)
			if state_t <= 0.0:
				# Nobody came to cuff them: off again
				model.hands_up = false
				state = "flee"
				state_t = 15.0
			return
	var body := Game.player_body()
	var cop_d := global_position.distance_to(body.global_position)
	var held: bool = Net.my_team == "cop" and not p.dead and p.in_car() == null and p.aiming and cop_d < 25.0 and _in_sights()
	_aim_t = _aim_t + delta if held else maxf(_aim_t - delta, 0.0)
	if health <= 25.0 or (_aim_t > 1.0 and (randf() < 0.7 or health < 40.0)):
		_surrender()
		return
	if _aim_t > 1.0:
		_aim_t = 0.0
		state = "fight"
	if state == "walk" and cop_d < 30.0 and Net.my_team == "cop":
		state = "flee" if randf() < 0.6 else "fight"
		state_t = 20.0
	match state:
		"walk":
			var to := target - global_position
			to.y = 0
			if to.length() < 1.0:
				_pick_next()
			_move(to.normalized(), speed, delta)
		"flee":
			var away := global_position - body.global_position
			away.y = 0
			_move(away.normalized(), 5.2, delta)
			if cop_d > 80.0 and state_t <= 0.0:
				_resume_walk()
		"fight":
			var to := body.global_position - global_position
			to.y = 0
			model.aiming = cop_d < 35.0
			_move(to.normalized() if cop_d > 12.0 else Vector3.ZERO, 4.5, delta)
			model.rotation.y = lerp_angle(model.rotation.y, atan2(-to.x, -to.z), 0.3)
			if cop_d > 55.0:
				state = "flee"
				state_t = 10.0
			elif cop_d < 35.0 and shoot_cd <= 0.0:
				shoot_cd = randf_range(0.8, 1.4)
				var muzzle := global_position + Vector3.UP * 1.45
				var aim_at := body.global_position + Vector3.UP
				var hit := Game.ray(muzzle, aim_at, [get_rid()])
				var miss := Vector3(randf_range(-1.5, 1.5), randf_range(-0.5, 1.5), randf_range(-1.5, 1.5))
				if hit and (hit.collider == body or hit.collider == p) and randf() < 0.3:
					miss = Vector3.ZERO
					body.take_damage(6.0, self, aim_at)
				Game.tracer(muzzle, aim_at + miss, Color(1, 0.7, 0.4))
				Sfx.play("glock", muzzle, -2.0, 1.0, 14.0)
				Game.alert(global_position, 30.0)
		_:
			_resume_walk()


## Is the cop's gun pointed at us?
func _in_sights() -> bool:
	var cam: Camera3D = Game.cam_rig.cam
	var to: Vector3 = global_position + Vector3.UP * 1.2 - cam.global_position
	return (-cam.global_transform.basis.z).dot(to.normalized()) > 0.96


func _surrender() -> void:
	state = "surrender"
	state_t = 30.0
	_aim_t = 0.0
	model.aiming = false
	model.hands_up = true
	if Game.player.global_position.distance_to(global_position) < 40.0:
		Game.say("The suspect gives up. Walk up and hold E to cuff him.")


## A street dealer: hangs about on the corner, keeps an eye on whoever comes close.
func _dealer(delta: float) -> void:
	var p := Game.player_body()
	var d := global_position.distance_to(p.global_position)
	_near = d < 60.0
	velocity = Vector3(0, velocity.y - 9.8 * delta, 0)
	move_and_slide()
	if state == "busted":
		state_t -= delta
		if state_t <= 0.0:
			queue_free()
		return
	var want := home_yaw
	if d < 9.0:
		var to := p.global_position - global_position
		want = atan2(-to.x, -to.z)
	model.rotation.y = lerp_angle(model.rotation.y, want, clampf(4.0 * delta, 0.0, 1.0))
	if _near:
		model.animate(0.0, delta)


## A cop caught us dealing: hands up, then we're taken away.
func busted() -> void:
	state = "busted"
	state_t = 2.5
	model.hands_up = true
	model.cuffed = false


func cuff(_cop: Node) -> void:
	state = "cuffed"
	model.hands_up = false
	model.aiming = false
	model.cuffed = true
	model.set_gun(false)


func seat_in(car: Node3D) -> void:
	state = "seated"
	seat_car = car
	visible = false
	shape.set_deferred("disabled", true)


## Booked: sitting in the interrogation room, cuffed.
func to_jail(at: Vector3) -> void:
	state = "jailed"
	seat_car = null
	visible = true
	shape.set_deferred("disabled", false)
	global_position = at
	model.rotation = Vector3(0, PI, 0)
	model.cuffed = true
	model.hands_up = false
	model.set_gun(false)
	if _near:
		model.animate(0.0, 0.016)


# ---------------------------------------------------------------- soldiers

## Stand guard at the post. A convict who won't leave the base (or takes a
## jet or a tank, or shoots at us) gets shot at.
func _soldier(delta: float) -> void:
	shoot_cd -= delta
	var tgt := Game.player_body()
	var hostile: bool = Game.story != null and Game.player_alive() \
		and (Game.story.heists.guards_hostile() if role == "guard" else Game.story.base_hostile())
	var guard := role == "guard"
	var aim_at := tgt.global_position + Vector3.UP * 1.0
	var to := aim_at - global_position
	to.y = 0
	var d := to.length()
	var move := Vector3.ZERO
	_near = d < 70.0
	if hostile and d < 110.0:
		model.aiming = true
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-to.x, -to.z), 0.3)
		# Go after them a little way, never far from the post
		if d > (14.0 if guard else 30.0) and home.distance_to(global_position) < (22.0 if guard else 35.0):
			move = to.normalized()
		_move(move, 4.5, delta)
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-to.x, -to.z), 0.3)
		if shoot_cd <= 0.0 and d < (55.0 if guard else 90.0):
			shoot_cd = randf_range(0.6, 1.1) if guard else randf_range(0.35, 0.6)
			var muzzle := global_position + Vector3.UP * 1.45
			var hit := Game.ray(muzzle, aim_at, [get_rid()])
			if hit and (hit.collider == tgt or hit.collider == Game.player):
				var miss := Vector3(randf_range(-2, 2), randf_range(-0.5, 2), randf_range(-2, 2))
				if randf() < 0.35:
					miss = Vector3.ZERO
					tgt.take_damage((7.0 if guard else 9.0) if tgt == Game.player else 14.0, self, aim_at)
				Game.tracer(muzzle, aim_at + miss, Color(1, 0.8, 0.45))
				Sfx.play("ar15" if model.gun_id == "ar15" else "shotgun", muzzle, -1.0, 1.05, 18.0)
		return
	model.aiming = false
	var back := home - global_position
	back.y = 0
	if back.length() > 1.0:
		_move(back.normalized(), 3.0, delta)
	else:
		_move(Vector3.ZERO, 0.0, delta)
		model.rotation.y = lerp_angle(model.rotation.y, home_yaw, clampf(4.0 * delta, 0, 1))
