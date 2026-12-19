extends Area3D
## A shop you can walk into and hold up.
## Walk in, point your gun at the clerk behind the counter, and keep it on
## them: they raise their hands and throw bundles of cash at you.
## Look away for too long and they duck behind the counter.
## The node sits at the centre of the room's floor; the door is on its -Z side.
## A gun shop (guns = true) can't be held up: its clerk sells guns, ammo and
## gear instead (see story.gd). Nor can the realtor (realty = true), who
## sells the three hideouts (see estate.gd).

const NPC = preload("res://scripts/npc.gd")
const Pickup = preload("res://scripts/pickup.gd")
const Model = preload("res://scripts/car_model.gd")
const Weapons = preload("res://scripts/weapons.gd")
const BUNDLES := 4

var store_name := "Shop"
var payout := Vector2i(300, 800)
var guns := false
var realty := false
var bank := false              # Cubeburg Savings: a vault behind the teller
# The bank's vault: the teller opens it at gunpoint; fill bags inside (hold E)
const BANK_BAGS := 5
const BAG_CASH := 1600
const FILL_TIME := 3.0
var vault_door: Node3D
var vault_open := false
var bags_left := 0
var _fill_t := 0.0
var _stacks: Array = []
var _zv := 0.0                 # the vault wall (local z)
var _bank_take := 0
var w := 6.0
var d := 6.0
var cooldown := 0.0
var state := "idle"            # idle | holdup
var aim_t := 0.0
var lost_t := 0.0
var throws_left := 0
var throw_t := 0.0
var total := 0
var player_in := false
var clerk: Node3D = null
var clerk_dead_t := 0.0
var alarm: AudioStreamPlayer3D
var alarm_t := 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = Game.L_CHAR
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(w - 0.2, 3.0, d - 0.2)
	cs.shape = bs
	cs.position.y = 1.5
	add_child(cs)
	add_to_group("store")
	body_entered.connect(_on_enter)
	body_exited.connect(_on_exit)
	_interior()
	# Silent until a hold-up trips it (and not every hold-up does)
	alarm = Sfx.loop(self, "alarm", -4.0, 7.0, false)


func _interior() -> void:
	if bank:
		_bank_interior()
		return
	var floor_c := Color(0.85, 0.83, 0.78)
	_box(Vector3(w, 0.04, d), Vector3(0, 0.02, 0), floor_c)
	# Checkered tiles near the door
	for i in int(w):
		_box(Vector3(0.5, 0.045, 0.5), Vector3(-w / 2 + i + 0.25, 0.02, -d / 2 + 0.25), Color(0.25, 0.25, 0.28))
	# Counter across the back with the register
	var cz := d / 2 - 2.0
	_solid(Vector3(w, 1.1, 0.8), Vector3(0, 0.55, cz), Color(0.55, 0.36, 0.22))
	_box(Vector3(w, 0.06, 0.9), Vector3(0, 1.13, cz), Color(0.85, 0.85, 0.82))
	_box(Vector3(0.6, 0.35, 0.45), Vector3(w * 0.25, 1.33, cz), Color(0.15, 0.15, 0.17))
	_box(Vector3(0.45, 0.06, 0.3), Vector3(w * 0.25, 1.53, cz - 0.05), Color(0.3, 0.9, 0.5), true)
	# Shelves of products along both side walls
	var shelf_len := cz - 1.2 - (-d / 2 + 0.6)
	if shelf_len > 0.8:
		var sz := -d / 2 + 0.6 + shelf_len / 2
		var goods := [Color(0.9, 0.2, 0.2), Color(0.2, 0.5, 0.9), Color(0.95, 0.8, 0.2), Color(0.3, 0.75, 0.35), Color(0.9, 0.5, 0.1)]
		if guns:
			goods = [Color(0.12, 0.12, 0.13), Color(0.3, 0.32, 0.35), Color(0.45, 0.3, 0.16), Color(0.33, 0.37, 0.22), Color(0.2, 0.2, 0.22)]
		elif realty:
			# Folders and little model houses
			goods = [Color(0.95, 0.95, 0.9), Color(0.75, 0.42, 0.3), Color(0.55, 0.75, 0.55), Color(0.9, 0.85, 0.6), Color(0.6, 0.7, 0.85)]
		for side in [-1.0, 1.0]:
			var x: float = side * (w / 2 - 0.35)
			_solid(Vector3(0.6, 2.0, shelf_len), Vector3(x, 1.0, sz), Color(0.4, 0.4, 0.43))
			for row in 3:
				var n := int(shelf_len / 0.4)
				for k in n:
					var c: Color = goods[(k + row * 2) % goods.size()]
					_box(Vector3(0.25, 0.3, 0.3), Vector3(x - side * 0.32, 0.55 + row * 0.6, sz - shelf_len / 2 + 0.2 + k * 0.4), c)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 3.4, 0)
	lamp.omni_range = maxf(w, d) + 2.0
	lamp.light_energy = 1.6
	lamp.light_color = Color(1.0, 0.95, 0.85)
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 45.0
	lamp.distance_fade_length = 10.0
	add_child(lamp)
	_box(Vector3(1.2, 0.08, 0.3), Vector3(0, 3.9, 0), Color(1, 1, 0.9), true)
	# All the fittings are one mesh, only drawn when you're close
	_commit()


## Marble floor, a long teller counter with a gap at one end, and a steel wall
## across the back with the round vault door in it. Cash and gold inside.
func _bank_interior() -> void:
	var marble := Color(0.9, 0.88, 0.84)
	_box(Vector3(w, 0.04, d), Vector3(0, 0.02, 0), marble)
	for i in int(w):
		_box(Vector3(0.5, 0.045, 0.5), Vector3(-w / 2 + i + 0.25, 0.02, -d / 2 + 0.25), Color(0.2, 0.32, 0.26))
	_zv = d / 2 - 2.3
	var steel := Color(0.5, 0.52, 0.55)
	var gap := 0.8
	_solid(Vector3(w / 2 - gap, 3.6, 0.4), Vector3(-(w / 2 + gap) / 2, 1.8, _zv), steel)
	_solid(Vector3(w / 2 - gap, 3.6, 0.4), Vector3((w / 2 + gap) / 2, 1.8, _zv), steel)
	_solid(Vector3(gap * 2, 1.2, 0.4), Vector3(0, 3.0, _zv), steel)
	# The vault door: a thick steel slab that rolls aside along the wall
	vault_door = Node3D.new()
	vault_door.position = Vector3(-gap, 0, _zv - 0.22)
	add_child(vault_door)
	var door := StaticBody3D.new()
	door.collision_layer = Game.L_WORLD
	door.collision_mask = 0
	var dcs := CollisionShape3D.new()
	var dbs := BoxShape3D.new()
	dbs.size = Vector3(gap * 2, 2.4, 0.3)
	dcs.shape = dbs
	dcs.position = Vector3(gap, 1.2, 0)
	door.add_child(dcs)
	vault_door.add_child(door)
	Game.box(Vector3(gap * 2, 2.4, 0.3), Vector3(gap, 1.2, 0), Color(0.62, 0.64, 0.68), vault_door)
	var wheel := Game.box(Vector3(0.9, 0.9, 0.12), Vector3(gap, 1.2, -0.2), Color(0.8, 0.7, 0.3), vault_door)
	wheel.rotation.z = PI / 4
	for k in 3:
		var spoke := Game.box(Vector3(1.1, 0.08, 0.08), Vector3(gap, 1.2, -0.28), Color(0.85, 0.85, 0.88), vault_door)
		spoke.rotation.z = k * PI / 3
	for k in 4:
		Game.box(Vector3(0.12, 0.12, 0.1), Vector3(gap + (0.6 if k < 2 else -0.6), 1.2 + (0.8 if k % 2 == 0 else -0.8), -0.18), Color(0.3, 0.3, 0.32), vault_door)
	# Inside: shelves of banded cash and a pallet of gold
	var sz := (_zv + d / 2) / 2 + 0.1
	_box(Vector3(w - 0.4, 0.04, d / 2 - _zv), Vector3(0, 0.03, sz), Color(0.42, 0.44, 0.46))
	for k in BANK_BAGS:
		var stack := Node3D.new()
		var x := -w / 2 + 0.9 + k * (w - 1.8) / (BANK_BAGS - 1)
		stack.position = Vector3(x, 0, d / 2 - 0.55)
		add_child(stack)
		Game.box(Vector3(0.9, 1.6, 0.5), Vector3(0, 0.8, 0), Color(0.35, 0.36, 0.38), stack)
		for row in 3:
			Game.box(Vector3(0.75, 0.3, 0.4), Vector3(0, 0.3 + row * 0.5, -0.05), Color(0.3, 0.6, 0.32) if (k + row) % 3 != 0 else Color(0.95, 0.8, 0.2), stack, (k + row) % 3 == 0)
		_stacks.append(stack)
	# The teller counter, with a gap at the right end to get behind it
	var cz := _zv - 1.7
	var cw := w - 1.3
	_solid(Vector3(cw, 1.1, 0.7), Vector3(-w / 2 + cw / 2, 0.55, cz), Color(0.35, 0.22, 0.14))
	_box(Vector3(cw, 0.06, 0.8), Vector3(-w / 2 + cw / 2, 1.13, cz), Color(0.92, 0.9, 0.85))
	for k in int(cw / 1.5) + 1:
		_box(Vector3(0.06, 1.0, 0.06), Vector3(-w / 2 + 0.1 + k * 1.5, 1.65, cz - 0.3), Color(0.8, 0.7, 0.35))
	_box(Vector3(cw, 0.06, 0.06), Vector3(-w / 2 + cw / 2, 2.15, cz - 0.3), Color(0.8, 0.7, 0.35))
	_box(Vector3(0.5, 0.3, 0.4), Vector3(-w / 4, 1.3, cz), Color(0.15, 0.15, 0.17))
	# Rope barriers and a plant in the lobby
	for x in [-1.5, 0.0, 1.5]:
		_box(Vector3(0.1, 0.9, 0.1), Vector3(x, 0.45, cz - 2.0), Color(0.8, 0.7, 0.35))
	_box(Vector3(3.0, 0.06, 0.06), Vector3(0, 0.8, cz - 2.0), Color(0.6, 0.1, 0.12))
	_box(Vector3(0.6, 0.6, 0.6), Vector3(w / 2 - 0.6, 0.3, -d / 2 + 1.2), Color(0.55, 0.35, 0.25))
	_box(Vector3(0.8, 0.9, 0.8), Vector3(w / 2 - 0.6, 1.05, -d / 2 + 1.2), Color(0.2, 0.5, 0.25))
	var l := Label3D.new()
	l.text = "CUBEBURG SAVINGS"
	l.font_size = 64
	l.pixel_size = 0.009
	l.modulate = Color(0.95, 0.82, 0.35)
	l.outline_size = 6
	l.position = Vector3(0, 3.3, _zv - 0.22)
	l.rotation.y = PI
	add_child(l)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 3.4, -0.5)
	lamp.omni_range = maxf(w, d) + 2.0
	lamp.light_energy = 1.7
	lamp.light_color = Color(1.0, 0.95, 0.85)
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 45.0
	lamp.distance_fade_length = 10.0
	add_child(lamp)
	_box(Vector3(1.2, 0.08, 0.3), Vector3(0, 3.9, -0.5), Color(1, 1, 0.9), true)
	_commit()


## Standing inside the open vault?
func in_vault() -> bool:
	if not bank or not player_in:
		return false
	return to_local(Game.player.global_position).z > _zv + 0.25


func _solid(size: Vector3, pos: Vector3, c: Color) -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = Game.L_WORLD
	sb.collision_mask = 0
	sb.position = pos
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	sb.add_child(cs)
	add_child(sb)
	_box(size, pos, c)


# ---------------------------------------------------------------- one mesh for the fittings

const FACE_N := [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]
static var _vc_mat: StandardMaterial3D
var _bv := PackedVector3Array()
var _bn := PackedVector3Array()
var _bc := PackedColorArray()
var _bi := PackedInt32Array()


## A box of the shop's fittings: written straight into one mesh (much quicker
## than a node per box). Glowing ones stay separate to keep their glow.
func _box(size: Vector3, pos: Vector3, c: Color, glow := false) -> void:
	if glow:
		var g := Game.box(size, pos, c, self, true)
		g.visibility_range_end = 70.0
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return
	var h := size * 0.5
	for n: Vector3 in FACE_N:
		# Two axes along the face; with v = n x u the corners below run
		# clockwise seen from outside, which is Godot's front face
		var u := Vector3(n.y, n.z, n.x)
		var v := n.cross(u)
		var o := pos + n * h
		var uu := u * h
		var vv := v * h
		var s := _bv.size()
		_bv.append_array([o - uu - vv, o - uu + vv, o + uu + vv, o + uu - vv])
		_bn.append_array([n, n, n, n])
		_bc.append_array([c, c, c, c])
		_bi.append_array([s, s + 1, s + 2, s, s + 2, s + 3])


func _commit() -> void:
	if _vc_mat == null:
		_vc_mat = StandardMaterial3D.new()
		_vc_mat.vertex_color_use_as_albedo = true
		_vc_mat.vertex_color_is_srgb = true
		_vc_mat.roughness = 0.85
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _bv
	a[Mesh.ARRAY_NORMAL] = _bn
	a[Mesh.ARRAY_COLOR] = _bc
	a[Mesh.ARRAY_INDEX] = _bi
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	am.surface_set_material(0, _vc_mat)
	var m := MeshInstance3D.new()
	m.mesh = am
	m.visibility_range_end = 70.0
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	_bv = PackedVector3Array()
	_bn = PackedVector3Array()
	_bc = PackedColorArray()
	_bi = PackedInt32Array()


func _on_enter(b: Node) -> void:
	if b == Game.player:
		player_in = true


func _on_exit(b: Node) -> void:
	if b == Game.player:
		player_in = false


func can_rob() -> bool:
	return cooldown <= 0.0 and state == "idle" and _clerk_ok()


func _clerk_ok() -> bool:
	return clerk != null and is_instance_valid(clerk) and not clerk.dead


## Text for the on-screen prompt while the player is inside.
func hint() -> String:
	if bank and state == "vault":
		if in_vault():
			return "Hold E: fill a bag with cash (%d left)" % bags_left
		return "The vault is open: get in there and fill your bags!"
	if state == "holdup" or Net.my_team == "cop" or guns or realty:
		return ""
	if not _clerk_ok():
		return ""
	if Game.player and Weapons.is_melee(Game.player.weapon()):
		return "You need a gun to hold up %s. Cubeburg Arms sells them." % store_name
	if cooldown > 0.0:
		return "The vault is empty. Come back later." if bank else "The register is empty. Come back later."
	if bank:
		return "Point your gun at the teller to rob the bank. The alarm WILL go off: every cop in town comes."
	return "Point your gun at the clerk (hold right click) to rob %s" % store_name


func _aimed_at_clerk() -> bool:
	var p := Game.player
	if not player_in or p.dead or p.in_car() or not p.aiming or not _clerk_ok() or Net.my_team == "cop" or guns or realty:
		return false
	if Weapons.is_melee(p.weapon()):
		return false
	var cam: Camera3D = Game.cam_rig.cam
	var to: Vector3 = clerk.global_position + Vector3.UP * 1.2 - cam.global_position
	return (-cam.global_transform.basis.z).dot(to.normalized()) > 0.97


func _process(delta: float) -> void:
	cooldown -= delta
	_ensure_clerk(delta)
	if alarm_t > 0.0:
		alarm_t -= delta
		if alarm_t <= 0.0:
			alarm.stop()
	if state == "idle":
		if can_rob() and _aimed_at_clerk():
			aim_t += delta
			Game.hud.set_progress(aim_t / 0.8, "Hands up!")
			if aim_t >= 0.8:
				_start()
		elif aim_t > 0.0:
			aim_t = 0.0
			Game.hud.set_progress(-1.0, "")
		return
	if state == "vault":
		_vault(delta)
		return
	# Hold-up in progress
	if not _clerk_ok():
		_finish("The clerk is down. No more cash from this register.")
		return
	if not player_in or Game.player.dead:
		_finish("You ran out of %s before the register was empty." % store_name)
		return
	var aimed := _aimed_at_clerk()
	lost_t = 0.0 if aimed else lost_t + delta
	if lost_t > 3.0:
		clerk.cower()
		_finish("You looked away. The clerk ducked behind the counter.")
		return
	clerk.face(Game.player.global_position)
	throw_t -= delta
	if throw_t <= 0.0 and lost_t < 1.0:
		_throw()
	Game.hud.set_progress(1.0 - float(throws_left) / BUNDLES, "Keep your gun on the clerk!")
	if throws_left <= 0:
		clerk.cower()
		_finish("You emptied the register at %s!" % store_name)


func _start() -> void:
	if bank:
		_start_bank()
		return
	state = "holdup"
	aim_t = 0.0
	lost_t = 0.0
	throws_left = BUNDLES
	throw_t = 0.7
	total = randi_range(payout.x, payout.y)
	clerk.hold_up()
	# About half the time the clerk manages to hit the alarm button
	if randf() < 0.5:
		alarm.play()
		alarm_t = 9999.0
		Game.crime(2.0, "Holding up %s! The alarm went off!" % store_name, "Armed robbery at %s, alarm ringing" % store_name, global_position)
	else:
		alarm_t = 0.0
		Game.crime(1.4, "Holding up %s!" % store_name, "Armed robbery at %s" % store_name, global_position)
	Game.alert(global_position, 25.0)


## The teller puts their hands up and opens the vault. The alarm always goes off.
func _start_bank() -> void:
	state = "vault"
	aim_t = 0.0
	bags_left = BANK_BAGS
	_fill_t = 0.0
	_bank_take = 0
	clerk.hold_up()
	alarm.play()
	alarm_t = 9999.0
	vault_open = true
	create_tween().tween_property(vault_door, "position:x", 0.85, 3.0).set_trans(Tween.TRANS_SINE)
	Sfx.play("clang", vault_door.global_position + Vector3.UP, 2.0, 0.6, 12.0)
	Game.crime(3.2, "BANK ROBBERY! The teller opens the vault. The alarm is ringing all over town.", "BANK ROBBERY at Cubeburg Savings: the vault is open", global_position)
	if Game.story:
		Game.story.police.city_event(-10.0)
	Game.alert(global_position, 40.0)


## Robbing the vault: hold E inside to fill a bag at a time.
func _vault(delta: float) -> void:
	if not player_in or Game.player.dead:
		_end_bank("You left the bank with $%s from the vault." % Game.hud._commas(_bank_take) if _bank_take > 0 else "You left the bank empty-handed.")
		return
	if _clerk_ok():
		clerk.face(Game.player.global_position)
	if in_vault() and Input.is_action_pressed("interact"):
		_fill_t += delta
		Game.hud.set_progress(_fill_t / FILL_TIME, "Filling a bag ...")
		if _fill_t >= FILL_TIME:
			_fill_t = 0.0
			bags_left -= 1
			_bank_take += BAG_CASH
			Game.add_money(BAG_CASH, "a bag of cash from the vault")
			Sfx.play_ui("cash")
			var s: Node3D = _stacks[bags_left]
			s.get_child(1).visible = false
			s.get_child(2).visible = false
			s.get_child(3).visible = false
			Game.crime(0.3)
			if bags_left <= 0:
				Game.hud.set_progress(-1.0, "")
				_end_bank("The vault is empty: $%s in your bags. Now get away!" % Game.hud._commas(_bank_take))
	elif _fill_t > 0.0:
		_fill_t = 0.0
		Game.hud.set_progress(-1.0, "")


func _end_bank(msg: String) -> void:
	state = "idle"
	cooldown = 600.0
	alarm_t = randf_range(20.0, 40.0)
	Game.hud.set_progress(-1.0, "")
	Game.say(msg)
	if _clerk_ok():
		clerk.cower()
	# The vault shuts again a little later, and is filled back up
	await get_tree().create_timer(25.0).timeout
	if not is_instance_valid(self):
		return
	vault_open = false
	create_tween().tween_property(vault_door, "position:x", -0.8, 3.0)
	for s in _stacks:
		for k in range(1, 4):
			s.get_child(k).visible = true


func _throw() -> void:
	var amount := total / BUNDLES
	if throws_left == 1:
		amount = total - amount * (BUNDLES - 1)
	throws_left -= 1
	throw_t = 1.1
	var from: Vector3 = clerk.global_position + Vector3.UP * 1.6
	var p := Game.player.global_position
	var land := Vector3(p.x, p.y + 0.4, p.z)
	var cash := Pickup.new()
	cash.amount = amount
	Game.world.add_child(cash)
	cash.launch(from, land, 0.55)
	Sfx.play("throw", from, -4.0, 1.0, 4.0)


func _finish(msg: String) -> void:
	state = "idle"
	cooldown = 180.0 if throws_left < BUNDLES else 30.0
	if alarm.playing:
		alarm_t = randf_range(8.0, 20.0)
	Game.hud.set_progress(-1.0, "")
	Game.say(msg)


func _ensure_clerk(delta: float) -> void:
	if _clerk_ok():
		return
	if Game.world == null or Game.player == null:
		return
	if clerk != null:
		# Replace a dead or removed clerk later, out of the player's sight
		clerk_dead_t += delta
		if clerk_dead_t < 90.0 or player_in or Game.player.global_position.distance_to(global_position) < 40.0:
			return
	clerk_dead_t = 0.0
	clerk = NPC.new()
	clerk.role = "clerk"
	clerk.position = global_position + Vector3(0, 0.05, (_zv - 0.85) if bank else d / 2 - 0.8)
	Game.world.add_child(clerk)
