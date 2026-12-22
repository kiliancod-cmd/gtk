extends CharacterBody3D
## The player on foot: moving, fighting, robbing, getting in and out of vehicles.
## Convicts start with their fists and buy guns at Cubeburg Arms; cops carry
## a Glock, a pump shotgun and an AR-15 (see weapons.gd). Cops don't rob anyone.
## A robber can give up (X, hands up). Handcuffed, they are walked along by
## the cop, ride in the back of the car and are booked at the station, then
## sit in the interrogation room for a while (jail.gd).
## AI officers who catch a car thief (or anyone with a low wanted level who
## isn't shooting back) try to cuff them: get away from them, fast.

const Humanoid = preload("res://scripts/humanoid.gd")
const Weapons = preload("res://scripts/weapons.gd")
const CASH_VAN: int = preload("res://scripts/car_model.gd").CASH_VAN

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
var blast_shield := false     # set while a teammate's explosion goes off
var busted_loss := 0
var _busted := false
var reloading := 0.0
var weapons: Array = []
var hands_up := false
var cuffed := false
var _burst := 0               # shots in the current burst (automatic guns)
var cuffed_by := 0            # peer id of the cop who cuffed us
var seat: Node3D = null       # the car we ride in the back of, in cuffs
var ride: Node3D = null       # a teammate's car (or plane) we ride along in, in the passenger seat
var _police_hit_t := -100.0   # when the AI police last hurt us
var _loose_t := 0.0           # how long our cop has been gone
var _stuck_t := 0.0           # walking in cuffs but not getting anywhere
var jailed := false           # sitting in the interrogation room
var death_text := ""          # what the screen says when we go down ("" = the usual)
var _grab_t := 0.0            # an AI officer is putting the cuffs on us
var _grab_seen := -100.0
var rest := {}                # the bench, chair, sofa or bed we're sitting or lying on
var _hijack_cd := 0.0         # after a failed grab at a moving car's door
const HIJACK_SPEED := 1.5     # m/s: faster than this, a driven car is (almost) impossible to take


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
	_dress()
	chute = Node3D.new()
	add_child(chute)
	Game.box(Vector3(3.2, 0.3, 2.2), Vector3(0, 4.2, 0), Color(0.95, 0.4, 0.15), chute)
	Game.box(Vector3(0.04, 2.3, 0.04), Vector3(-1.4, 3.0, 0), Color(0.9, 0.9, 0.9), chute)
	Game.box(Vector3(0.04, 2.3, 0.04), Vector3(1.4, 3.0, 0), Color(0.9, 0.9, 0.9), chute)
	chute.visible = false


## Team clothes and the team's weapons.
func _dress() -> void:
	weapons = Weapons.loadout(Net.my_team)
	wi = 0
	reloading = 0.0
	if model:
		model.queue_free()
	model = Humanoid.new()
	add_child(model)
	var shirt: Color = Net.SLOT_COLORS[Net.my_slot] if Net.active else Color(0.92, 0.32, 0.22)
	model.build_team(Net.my_team, shirt)
	model.set_weapon(weapons[0].id)
	model.set_gun(true)
	model.step.connect(_on_step)


## Switched teams in the waiting room.
func change_team() -> void:
	_dress()


func _on_step() -> void:
	if is_on_floor() and vehicle == null:
		var run := Vector2(velocity.x, velocity.z).length() > 7.0
		Sfx.play("step", global_position, -4.0 if run else -8.0, 1.1 if run else 1.0, 3.0)


func weapon() -> Dictionary:
	return weapons[wi]


func _physics_process(delta: float) -> void:
	if dead:
		return
	if seat:
		if not is_instance_valid(seat) or seat.wrecked:
			set_seat(null)
		else:
			global_position = seat.global_position + Vector3.UP * 0.5
			return
	if vehicle:
		if not is_instance_valid(vehicle):
			vehicle = null
			_show(true)
			return
		global_position = vehicle.global_position
		if Input.is_action_just_pressed("vehicle"):
			exit_vehicle()
		elif Input.is_action_just_pressed("interact") and Game.story and not vehicle.has_method("is_plane"):
			Game.story.vehicle_interact()   # selling a stolen car at Rusty's
		elif Game.story:
			for i in 5:
				if Input.is_action_just_pressed("w%d" % (i + 1)):
					Game.story.menu_key(i)    # the garage at your hideout
					break
		return
	cooldown -= delta
	regen_wait -= delta
	_hijack_cd -= delta
	if reloading > 0.0:
		reloading -= delta
		if reloading <= 0.0:
			var rw := weapon()
			rw.loaded = mini(rw.clip, rw.ammo)
	if regen_wait <= 0.0 and health < 100.0:
		health = minf(100.0, health + 4.0 * delta)
	if not rest.is_empty():
		_resting(delta)
		return
	if ride:
		_riding()
		return

	var yaw: float = Game.cam_rig.yaw
	var input := Input.get_vector("left", "right", "forward", "back")
	var dir := Vector3(input.x, 0, input.y).rotated(Vector3.UP, yaw)
	var spd := 9.0 if Input.is_action_pressed("sprint") else 5.0
	var estate = Game.story.estate if Game.story else null
	if estate:
		spd *= estate.speed_mult()
	var lobby: bool = Net.active and Net.phase == "lobby"
	if hands_up or jailed:
		dir = Vector3.ZERO
	# An officer's hands on us: it takes them a moment, unless we get away
	if Game.now() - _grab_seen > 0.3 and _grab_t > 0.0:
		_grab_t = 0.0
		Game.hud.set_progress(-1.0, "")
	if cuffed:
		# Walked along by the cop
		dir = _escort(delta)
		spd = clampf(dir.length(), 0.0, 7.0)
		dir = dir.normalized()
		if not cuffed:
			return
	var accel := 12.0 if is_on_floor() else 3.0
	velocity.x = move_toward(velocity.x, dir.x * spd, accel * spd * delta)
	velocity.z = move_toward(velocity.z, dir.z * spd, accel * spd * delta)
	if is_on_floor():
		if fall_speed < -16.0:
			take_damage((-fall_speed - 16.0) * 6.0, null, global_position)
		fall_speed = 0.0
		if Input.is_action_just_pressed("jump") and not jailed:
			velocity.y = 6.5 * (estate.jump_mult() if estate else 1.0)
	else:
		velocity.y -= 20.0 * delta
		if parachute:
			velocity.y = maxf(velocity.y, -7.0)
		fall_speed = velocity.y
	move_and_slide()
	if is_on_floor():
		parachute = false
	chute.visible = parachute

	var free := not (hands_up or cuffed or lobby or jailed)
	aiming = free and (Input.is_action_pressed("aim") or Input.is_action_pressed("shoot"))
	if aiming:
		model.rotation.y = lerp_angle(model.rotation.y, yaw, 0.5)
	elif dir.length() > 0.1:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-dir.x, -dir.z), clampf(10.0 * delta, 0, 1))
	model.aiming = aiming
	model.animate(Vector2(velocity.x, velocity.z).length(), delta)

	model.hands_up = hands_up
	if Net.my_team == "robber" and not cuffed and not lobby and Input.is_action_just_pressed("surrender"):
		hands_up = not hands_up
		if hands_up:
			Game.say("Hands up. A cop can cuff you now (X puts them down)")
	for i in 5:
		if Input.is_action_just_pressed("w%d" % (i + 1)):
			if Game.story and Game.story.menu_key(i):
				pass    # the gun shop, the stash, the hangar or the interrogation room
			elif free:
				_select(i)
	if global_position.y < -30.0:
		take_damage(999.0, null, global_position)
	if not free:
		return
	var w := weapon()
	var want_shot: bool = Input.is_action_pressed("shoot") if w.auto else Input.is_action_just_pressed("shoot")
	if not Input.is_action_pressed("shoot"):
		_burst = 0
	if want_shot and cooldown <= 0.0 and reloading <= 0.0 and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_shoot(w)
	if Input.is_action_just_pressed("interact"):
		_interact()
	if Input.is_action_just_pressed("vehicle"):
		_try_enter()


func _input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and vehicle == null and not cuffed and not hands_up:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			_select((wi + weapons.size() - 1) % weapons.size())
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_select((wi + 1) % weapons.size())


func _select(i: int) -> void:
	if i == wi or i >= weapons.size():
		return
	wi = i
	reloading = 0.0
	var w := weapon()
	if w.clip > 0 and w.loaded == 0:
		w.loaded = mini(w.clip, w.ammo)
	model.set_weapon(w.id)
	cooldown = maxf(cooldown, 0.25)


## A gun from the shop (or more rounds for one we have).
func add_weapon(id: String, ammo: int) -> void:
	for k in weapons.size():
		if weapons[k].id == id:
			weapons[k].ammo += ammo
			return
	weapons.append(Weapons.make(id, ammo))
	weapons.sort_custom(func(a, b): return Weapons.ALL.find(a.id) < Weapons.ALL.find(b.id))
	for k in weapons.size():
		if weapons[k].id == id:
			wi = -1
			_select(k)


func _shoot(w: Dictionary) -> void:
	if Weapons.is_melee(w):
		_punch(w)
		return
	if w.ammo <= 0:
		Game.say("Out of ammo")
		Sfx.play("click", global_position + Vector3.UP, -4.0, 1.0, 3.0)
		cooldown = 0.5
		return
	w.ammo -= 1
	cooldown = w.rate
	var spread: float = w.spread
	if w.auto:
		# Holding the trigger down: the muzzle climbs and the shots spread out
		_burst += 1
		spread *= 1.0 + minf(_burst, 12) * 0.25
		Game.cam_rig.pitch = clampf(Game.cam_rig.pitch + 0.004, Game.cam_rig.PITCH_DOWN, Game.cam_rig.PITCH_UP)
	if w.clip > 0:
		w.loaded -= 1
		if w.loaded <= 0:
			# Break it open, two fresh shells
			reloading = w.reload
			get_tree().create_timer(0.35).timeout.connect(func(): Sfx.play("reload", global_position + Vector3.UP, -2.0, 1.0, 5.0))
	var cam: Camera3D = Game.cam_rig.cam
	var fwd := -cam.global_transform.basis.z
	var from := cam.global_position
	var far := from + fwd * 400.0
	var ex := [get_rid()]
	var muzzle := global_position + Vector3.UP * 1.4 + model.global_transform.basis.x * 0.35 + fwd * 0.5
	if ride:
		# Leaning out of the passenger window; our own car doesn't stop the shot
		ex.append(ride.get_rid())
		var flat := Vector3(fwd.x, 0, fwd.z).normalized()
		muzzle = global_position + Vector3.UP * (1.9 if ride.has_method("is_plane") else 1.25) + flat * 0.9
	var hit := Game.ray(from, far, ex)
	var aim_pt: Vector3 = hit.position if hit else far
	var d := (aim_pt - muzzle).normalized()
	var snd: String = w.sound
	if w.kind == "rocket":
		Game.spawn_rocket(muzzle + d * 0.6, d, self)
		Net.rocket(muzzle + d * 0.6, d, 70.0)
	else:
		# One ray per pellet (shotguns fire a spread of them); only the first carries the sound online
		for k in w.pellets:
			var pd: Vector3 = (d + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * spread).normalized()
			var h := Game.ray(muzzle, muzzle + pd * w.range, ex)
			var end: Vector3 = h.position if h else muzzle + pd * w.range
			if k % 2 == 0:
				Game.tracer(muzzle, end)
			Net.shot(muzzle, end, snd if k == 0 else "", not h.is_empty())
			if h:
				Game.bullet_hit(h, w.dmg, self)
		if w.has("after"):
			get_tree().create_timer(0.38).timeout.connect(func(): Sfx.play(w.after, global_position + Vector3.UP, -3.0, 1.0, 6.0))
	Game.puff(muzzle, Color(1, 0.8, 0.3), 0.3 if w.pellets > 1 else 0.18, 0.06, true)
	if w.pellets > 1:
		Game.puff(muzzle + d * 0.4, Color(0.75, 0.72, 0.68, 0.6), 0.5, 0.5)
	Sfx.play(snd, muzzle, 2.0 if w.pellets > 1 else 0.0, randf_range(0.96, 1.04), 16.0)
	Game.alert(global_position, 35.0)
	if Game.stars() >= 1:
		Game.resist_t = Game.now()   # shooting while the police are after us: no more arrest, they shoot back
	if Game.heat < 1.0:
		Game.crime(0.1)
	else:
		Game.last_crime = Game.now()
	if Game.story:
		Game.story.report("Shots fired", global_position)


## Fists: whoever is right in front of us takes the hit.
func _punch(w: Dictionary) -> void:
	cooldown = w.rate
	model.punch_t = 0.22
	var yaw: float = Game.cam_rig.yaw
	model.rotation.y = yaw
	var fwd := Vector3(0, 0, -1).rotated(Vector3.UP, yaw)
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.6
	q.shape = ball
	q.transform = Transform3D(Basis(), global_position + Vector3.UP * 1.2 + fwd * 1.0)
	q.collision_mask = Game.L_CHAR | Game.L_CORPSE
	q.exclude = [get_rid()]
	var target: Node3D = null
	for h in get_world_3d().direct_space_state.intersect_shape(q, 8):
		var c = h.collider
		if c != self and c.has_method("take_damage"):
			target = c
			break
	if target == null:
		Sfx.play("throw", global_position + Vector3.UP, -10.0, 1.6, 3.0)
		return
	target.take_damage(w.dmg, self, target.global_position + Vector3.UP * 1.3)
	Sfx.play("punch", target.global_position + Vector3.UP, 0.0, randf_range(0.9, 1.1), 5.0)
	Game.alert(global_position, 10.0)
	if target.is_in_group("npc") and not target.is_in_group("suspect"):
		Game.crime(0.12)


## What E / F would do right now, for the on-screen prompt.
func hint() -> String:
	if dead:
		return ""
	if jailed:
		return Game.story.jail.hint() if Game.story else ""
	if seat:
		return "In the back of a police car, on the way to be booked"
	if ride:
		var who = Net.driver_of(ride)
		var wheel := "     E  take the wheel" if who == null else ""
		return "Riding with %s     Mouse: shoot out of the window     F  get out%s" % [who.player_name if who else "nobody (the driver got out)", wheel]
	if cuffed:
		return "You're in handcuffs"
	if vehicle:
		var vh: String = Game.story.vehicle_hint() if Game.story else ""
		var siren := "     Q  siren" if vehicle.get("police") and Net.my_team == "cop" and not vehicle.has_method("is_plane") else ""
		return (vh + "     " if vh != "" else "") + "F  get out" + siren
	if Net.active and Net.phase == "lobby":
		return Game.story.lobby_hint() if Game.story else ""
	if hands_up:
		return "Hands up: waiting for a cop to cuff you     X  put them down"
	if not rest.is_empty():
		var st: String = Game.story.hint() if Game.story else ""
		return "E  get up" + ("     " + st if st != "" else "")
	var t: String = Game.story.hint() if Game.story else ""
	var s := _store_here()
	if t != "" or Net.my_team == "cop":
		pass   # cops don't rob
	elif s:
		t = s.hint()
	elif _npc_in_front():
		t = "E  rob this person"
	if not "E  " in t:
		var seat_here := _seat_here()
		if not seat_here.is_empty():
			t = ("E  lie down" if seat_here.lie else "E  sit down") + ("     " + t if t != "" else "")
	var v := _nearest_vehicle()
	var shared := _shared_near()
	if shared and not "F " in t and (v == null or shared.global_position.distance_to(global_position) < v.global_position.distance_to(global_position)):
		t += ("     " if t != "" else "") + "F  ride along with " + Net.driver_of(shared).player_name
	elif v and not "F " in t and not _moving_driven(v):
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
	if Game.story and Game.story.interact():
		return
	if Net.my_team != "cop":
		var n := _npc_in_front()
		if n:
			n.rob(self)
			return
	var s := _seat_here()
	if not s.is_empty():
		sit_down(s)


# ---------------------------------------------------------------- sitting and lying down

## A bench, chair, sofa or bed within reach (empty if none).
func _seat_here() -> Dictionary:
	if not is_on_floor() or Game.city == null:
		return {}
	return Game.city.seat_near(global_position)


func sit_down(s: Dictionary) -> void:
	rest = s
	velocity = Vector3.ZERO
	global_position = s.p
	model.rotation.y = s.yaw
	model.aiming = false
	model.set_rest(s)
	model.set_gun(false)
	aiming = false


## Stand up in front of the seat (or at the foot of the bed).
func get_up() -> void:
	if rest.is_empty():
		return
	var s := rest
	rest = {}
	model.set_rest({})
	model.set_gun(true)
	var out: Vector3
	if s.lie:
		out = Vector3(0, 0, -0.85).rotated(Vector3.UP, s.yaw)
	else:
		out = Vector3(0, 0, -0.95).rotated(Vector3.UP, s.yaw)
	global_position = s.p + out + Vector3.UP * 0.1
	velocity = Vector3.ZERO


## Sitting or lying: no walking, no shooting. E, Space, F or a step gets us up;
## 1 to 5 still work in a shop or at the stash.
func _resting(delta: float) -> void:
	velocity = Vector3.ZERO
	global_position = rest.p
	model.rotation.y = rest.yaw
	model.animate(0.0, delta)
	aiming = false
	for i in 5:
		if Input.is_action_just_pressed("w%d" % (i + 1)) and Game.story:
			Game.story.menu_key(i)
	var input := Input.get_vector("left", "right", "forward", "back")
	if Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("jump") \
			or Input.is_action_just_pressed("vehicle") or input.length() > 0.5:
		get_up()


func _try_enter() -> void:
	if Game.story and Game.story.seat_suspects():
		return
	var v := _nearest_vehicle()
	var shared := _shared_near()
	if shared and (v == null or shared.global_position.distance_to(global_position) < v.global_position.distance_to(global_position)):
		if absf(shared.speed) > 3.0:
			Game.say("%s has to stop to let you in" % Net.driver_of(shared).player_name)
		else:
			ride_along(shared)
		return
	if v and v.get("style") == CASH_VAN and v.has_method("is_car"):
		Game.say("Armoured, and locked from the inside. Shoot it up until the back doors give.")
		return
	if v and _moving_driven(v) and not _grab_moving(v):
		return
	if Game.story and Game.story.try_steal(v):
		return    # locked: picking it first
	if v:
		enter_vehicle(v)


## A car someone (traffic or police) is driving, and not stopped.
func _moving_driven(v: Node3D) -> bool:
	var d = v.ai_drv() if v.has_method("ai_drv") else v.get("driver")
	return (d == "ai" or d == "police") and absf(v.speed) > HIJACK_SPEED


## Grabbing the door of a moving car: nearly always the driver locks it and
## floors it. Only a slow car gives a small chance, once every couple of seconds.
func _grab_moving(v: Node3D) -> bool:
	var chance := 0.0 if absf(v.speed) > 6.0 or _hijack_cd > 0.0 else 0.04
	_hijack_cd = 2.0
	if randf() < chance:
		return true
	Game.say("You can't get the door open while it's moving!")
	Sfx.play("door", v.global_position, -8.0, 1.3, 4.0)
	return false


# ---------------------------------------------------------------- riding along (online)

## The car (or plane) we are in, driving or riding along; null on foot.
func in_car() -> Node3D:
	return vehicle if vehicle else ride


## Can we ride along in v? A car or small plane a teammate is driving, with
## the passenger seat free. (Tanks and jets have one seat.)
static func can_ride(v: Node3D) -> bool:
	if v == null or v.wrecked or not (v.has_method("is_car") or (v.has_method("is_plane") and not v.has_method("is_jet"))):
		return false
	var d = Net.driver_of(v)
	return d != null and d.team == Net.my_team and Net.rider_of(v) == null


## The nearest teammate's car we could get into as a passenger.
func _shared_near() -> Node3D:
	if not Net.active:
		return null
	var best: Node3D = null
	var bd := 99.0
	for v in get_tree().get_nodes_in_group("vehicle"):
		var d: float = v.global_position.distance_to(global_position)
		var reach := 6.5 if v.has_method("is_plane") else 4.2
		if d < reach and d < bd and can_ride(v):
			bd = d
			best = v
	return best


## Where the passenger sits: beside the driver, on the right.
func _ride_spot(v: Node3D) -> Vector3:
	return v.global_position + v.global_transform.basis.x * 0.45


func ride_along(v: Node3D) -> void:
	get_up()
	ride = v
	velocity = Vector3.ZERO
	_show(false)
	Sfx.play("door", v.global_position, -2.0, 1.1, 4.0)
	if v.has_method("is_plane"):
		Game.cam_rig.follow(v, 16.0, 3.0)
	else:
		Game.cam_rig.follow(v, 7.5, 1.8)
	Game.cam_rig.yaw = v.global_rotation.y
	var d = Net.driver_of(v)
	Game.say("Riding along with %s. Aim with the mouse and shoot out of the window; F gets you out." % (d.player_name if d else "them"))


## Out of the passenger side (in the air: with a parachute).
func leave_ride() -> void:
	var v := ride
	ride = null
	velocity = Vector3.ZERO
	fall_speed = 0.0
	if is_instance_valid(v):
		var out: Vector3 = v.to_local(v.exit_point())
		out.x = -out.x
		global_position = v.to_global(out)
		parachute = v.has_method("is_plane") and not v.is_on_floor()
		if parachute:
			Game.say("Parachute open!")
		Sfx.play("door", v.global_position, -2.0, 0.95, 4.0)
	_show(true)
	Game.cam_rig.follow(self, 4.5, 1.6)


## In the passenger seat: we go where the car goes. The mouse aims, 1 to 5
## pick a gun, the trigger shoots out of the window (no punching from in here).
func _riding() -> void:
	var v := ride
	if not is_instance_valid(v) or v.wrecked:
		leave_ride()
		return
	global_position = _ride_spot(v)
	velocity = Vector3.ZERO
	aiming = Input.is_action_pressed("aim") or Input.is_action_pressed("shoot")
	for i in 5:
		if Input.is_action_just_pressed("w%d" % (i + 1)):
			_select(i)
	var w := weapon()
	var want_shot: bool = Input.is_action_pressed("shoot") if w.auto else Input.is_action_just_pressed("shoot")
	if not Input.is_action_pressed("shoot"):
		_burst = 0
	if want_shot and not Weapons.is_melee(w) and cooldown <= 0.0 and reloading <= 0.0 and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_shoot(w)
	if Input.is_action_just_pressed("vehicle"):
		leave_ride()
	elif Input.is_action_just_pressed("interact") and Net.driver_of(v) == null:
		# The driver got out: slide over and take the wheel
		ride = null
		enter_vehicle(v)
		if vehicle != v:
			ride = v


func enter_vehicle(v: Node3D) -> void:
	if Game.story:
		Game.story.entering(v)
	if v.enter(self):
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
	if ride:
		leave_ride()
		return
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
	if ride and src != ride:
		return     # the car keeps it off us (its own damage reaches us, see car.gd)
	if blast_shield or seat or jailed:
		return
	get_up()
	if Game.story:
		amount *= Game.story.estate.damage_mult()
	if src != null and (src.get("is_cop") == true or (src.get("police") == true and src.get("driver") == "police")):
		_police_hit_t = Game.now()
	if Game.armour > 0.0:
		# The vest takes most of it until it is worn through
		var soak := minf(Game.armour, amount * 0.7)
		Game.armour -= soak
		amount -= soak
	health -= amount
	regen_wait = 6.0
	if Game.hud:
		Game.hud.flash_damage()
	if health <= 0.0:
		die()


func die() -> void:
	if dead:
		return
	get_up()
	dead = true
	health = 0.0
	if vehicle and is_instance_valid(vehicle):
		var v := vehicle
		vehicle = null
		v.leave()
		global_position = v.global_position + Vector3.UP
	if ride:
		if is_instance_valid(ride):
			global_position = ride.global_position + Vector3.UP
		ride = null
	seat = null
	cuffed = false
	hands_up = false
	model.cuffed = false
	model.hands_up = false
	_show(true)
	shape.disabled = true
	parachute = false
	chute.visible = false
	var tw := create_tween()
	tw.tween_property(model, "rotation:x", PI / 2, 0.4)
	_busted = Net.my_team == "robber" and (_killed_by_cop() or Game.now() - _police_hit_t < 6.0)
	Net.report_death(_busted)
	Game.hud.big_text("BUSTED" if _busted else (death_text if death_text != "" else "FLATTENED"), 3.5)
	death_text = ""
	_grab_t = 0.0
	if Game.story:
		Game.story.estate.sober_up()
	await get_tree().create_timer(4.0).timeout
	_respawn()


## Was the last hit from a cop player? (A broke robber is still busted.)
func _killed_by_cop() -> bool:
	return Net.active and Game.now() - Net.last_attack_t < 6.0 and Net.team_of(Net.last_attacker) == "cop"


## Where this player starts: convicts outside the prison gate, cops by
## their cruiser at the station (teammates stand side by side).
static func spawn_point() -> Vector3:
	var k := (Net.my_slot if Net.active else 0) % Net.TEAM_SIZE
	if Net.my_team == "cop":
		var spot: Array = Game.city.cop_spots[k]
		return spot[0] + Vector3(0, -0.1, -4.6)
	return Game.city.PRISON_GATE + Vector3(0, 0.2, (k - 1) * 1.8)


## In the waiting room: on your team's side of the hall.
static func lobby_point() -> Vector3:
	var k := Net.my_slot % Net.TEAM_SIZE
	return Game.city.LOBBY + Vector3((-11.0 if Net.my_team == "robber" else 11.0) + (k - 1) * 2.0, 0.1, 2.0)


## After an ordinary death: robbers wake up at the clinic downtown.
func _wake_point() -> Vector3:
	if Net.my_team == "cop":
		return spawn_point()
	return Game.city.corner_pos(Game.city.CLINIC) + Vector3(((Net.my_slot if Net.active else 0) % Net.TEAM_SIZE) * 1.6, 0.2, 0)


## Arrested or killed by the police: cash, guns, armour, lock pick and
## vehicles are gone.
func _lose_everything() -> void:
	Game.money = 0
	Game.armour = 0.0
	Game.lockpick = false
	Game.clear_heat()
	if Game.story:
		Game.story.estate.sober_up()
	weapons = Weapons.loadout(Net.my_team)
	wi = 0
	reloading = 0.0
	model.set_weapon(weapons[0].id)
	model.set_gun(true)
	if Game.story:
		Game.story.forget_vehicles()
	for c in get_tree().get_nodes_in_group("cop"):
		c.calm_down()


## The cop (player) put the cuffs on us, or took them off.
func set_cuffed(on: bool, cop := 0) -> void:
	if dead or on == cuffed:
		return
	get_up()
	cuffed = on
	cuffed_by = cop
	_loose_t = 0.0
	hands_up = false
	model.hands_up = false
	model.cuffed = on
	model.set_gun(not on)
	if on:
		if in_car():
			exit_vehicle()
		Sfx.play("cuffs", global_position + Vector3.UP, 0.0, 1.0, 5.0)
		Game.hud.big_text("UNDER ARREST", 2.5)
		Game.say("You're in handcuffs. The cop will put you in a car and book you at the station.")
	elif seat:
		set_seat(null)


## In the back of the cop's car (null: out of it).
func set_seat(v: Node3D) -> void:
	if v == seat:
		return
	var old := seat
	seat = v
	if v and in_car():
		exit_vehicle()
	_show(v == null)
	if v:
		Game.cam_rig.follow(v, 7.5, 1.8)
		Sfx.play("door", v.global_position, -2.0, 1.0, 4.0)
	else:
		if is_instance_valid(old):
			global_position = old.exit_point()
		velocity = Vector3.ZERO
		Game.cam_rig.follow(self, 4.5, 1.6)


## Walking in cuffs: follow the cop who has us. If they go down or leave us
## behind, we slip out of the cuffs.
func _escort(delta: float) -> Vector3:
	var cop = Net.puppets.get(cuffed_by)
	var gone: bool = cop == null or not is_instance_valid(cop) or cop.dead
	var to := Vector3.ZERO
	if not gone:
		to = cop.global_position - global_position
		to.y = 0
		gone = to.length() > 35.0
	_loose_t = _loose_t + delta if gone else 0.0
	if _loose_t > 6.0:
		set_cuffed(false)
		Game.say("Nobody's watching you: you slip out of the cuffs!")
		return Vector3.ZERO
	if gone or to.length() < 2.2:
		_stuck_t = 0.0
		return Vector3.ZERO
	# Stuck behind something: the cop pulls us round it
	_stuck_t = _stuck_t + delta if to.length() > 4.0 and Vector2(velocity.x, velocity.z).length() < 1.0 else 0.0
	if _stuck_t > 0.8:
		_stuck_t = 0.0
		global_position = cop.global_position - to.normalized() * 1.6 + Vector3.UP * 0.2
		return Vector3.ZERO
	return to.normalized() * clampf(to.length() * 1.5, 2.0, 7.0)


## The cop drove us into the booking bay (or an AI officer cuffed us).
func booked() -> void:
	if in_car():
		exit_vehicle()
	seat = null
	cuffed = false
	hands_up = false
	model.cuffed = false
	model.hands_up = false
	_show(true)
	_lose_everything()
	health = 100.0
	global_position = spawn_point()
	velocity = Vector3.ZERO
	Game.cam_rig.follow(self, 4.5, 1.6)
	Game.cam_rig.yaw = -PI / 2
	Game.hud.big_text("BOOKED", 3.0)
	Game.say("Booked. They took your cash, your guns and your wheels. A few weeks later the gate opens again.")


## Off to the interrogation room (the cop booked us): everything is gone.
func to_jail(at: Vector3) -> void:
	get_up()
	if in_car():
		exit_vehicle()
	seat = null
	cuffed = false
	hands_up = false
	model.cuffed = true
	model.hands_up = false
	_show(true)
	_lose_everything()
	model.set_gun(false)
	health = 100.0
	jailed = true
	global_position = at
	velocity = Vector3.ZERO
	model.rotation = Vector3(0, PI, 0)
	Game.cam_rig.follow(self, 3.2, 1.6)
	Game.cam_rig.yaw = PI
	Game.cam_rig.pitch = -0.25


## Let out of the interrogation room: to the prison gate.
func out_of_jail() -> void:
	jailed = false
	model.cuffed = false
	model.set_gun(true)
	global_position = spawn_point()
	velocity = Vector3.ZERO
	Game.cam_rig.follow(self, 4.5, 1.6)
	Game.cam_rig.yaw = -PI / 2
	Game.say("A few weeks later the gate opens again. No cash, no guns, no wheels.")


## An AI officer has hold of us (called every frame they do). If they
## manage it for long enough, we're arrested.
func police_grab(delta: float) -> void:
	if dead or vehicle or jailed or cuffed:
		return
	get_up()
	if Game.now() - _grab_seen > 0.3:
		Game.say("POLICE! You're under arrest!")
	_grab_seen = Game.now()
	_grab_t += delta
	Game.hud.set_progress(_grab_t / 1.5, "A cop is cuffing you! Run!")
	if _grab_t >= 1.5:
		_grab_t = 0.0
		Game.hud.set_progress(-1.0, "")
		ai_arrest(true)


## Hands up in front of an AI officer (or caught by one: force).
func ai_arrest(force := false) -> void:
	if dead or not (hands_up or force):
		return
	Sfx.play("cuffs", global_position + Vector3.UP, 0.0, 1.0, 5.0)
	if Net.active:
		Net.say_all("The police arrested %s" % Net.my_name)
	booked()


func _respawn() -> void:
	var busted := _busted
	var lost := 0 if busted else int(Game.money * 0.1)
	_busted = false
	if busted:
		_lose_everything()
	else:
		Game.money -= lost
		Game.clear_heat()
		for c in get_tree().get_nodes_in_group("cop"):
			c.calm_down()
	global_position = spawn_point() if busted else _wake_point()
	velocity = Vector3.ZERO
	model.rotation = Vector3.ZERO
	health = 100.0
	dead = false
	_show(true)
	Game.cam_rig.follow(self, 4.5, 1.6)
	reloading = 0.0
	for w in weapons:
		if Net.my_team == "cop":
			w.ammo = maxi(w.ammo, w.refill)   # the department restocks its officers
		w.loaded = mini(w.clip, w.ammo)
	if busted:
		Game.say("Busted! The police took everything you had. Back out at the prison gate with nothing.")
		Game.cam_rig.yaw = -PI / 2
	else:
		Game.say("Patched up at the clinic. Medical bill: $%d" % lost)
