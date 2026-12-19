extends AnimatableBody3D
## Another player in an online game, as seen on this computer. It follows
## the positions their game sends. Shooting it hurts them on their screen.

const Humanoid = preload("res://scripts/humanoid.gd")
const Weapons = preload("res://scripts/weapons.gd")
const BOUNTY = preload("res://scripts/police.gd").BOUNTY
const MAP_LAYER := 1 << 10     # only the minimap camera renders this layer

var peer := 0
var player_name := ""
var slot := 0
var team := "robber"
var stars := 0
var vkey := ""
var dead := false
var health := 100.0
var hands_up := false
var cuffed := false
var resting := false          # sitting or lying down somewhere
var passenger := false        # riding in the back of a car (vkey "p:...")
var rider := false            # riding along in the front passenger seat (vkey "r:...")
var model: Node3D
var shape: CollisionShape3D
var tag: Label3D
var marker: MeshInstance3D
var chute: Node3D
var _target := Vector3.ZERO
var _yaw := 0.0
var _speed := 0.0
var _has := false
var _hit_cd := 0.0
var _was_dead := false


func _ready() -> void:
	add_to_group("remote_player")
	collision_layer = Game.L_CHAR
	collision_mask = 0
	sync_to_physics = false
	shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	shape.shape = cap
	shape.position.y = 0.9
	add_child(shape)
	tag = Label3D.new()
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = true
	tag.fixed_size = true
	tag.pixel_size = 0.0009
	tag.font_size = 28
	tag.outline_size = 8
	tag.position.y = 2.35
	add_child(tag)
	chute = Node3D.new()
	add_child(chute)
	Game.box(Vector3(3.2, 0.3, 2.2), Vector3(0, 4.2, 0), Color(0.95, 0.4, 0.15), chute)
	chute.visible = false


func set_info(n: String, s: int) -> void:
	player_name = n
	var new_team := Net.team_of_slot(s)
	if model != null and (s != slot or new_team != team):
		# Moved to another slot: dress again
		model.queue_free()
		marker.queue_free()
		model = null
	slot = s
	team = new_team
	var c: Color = Net.SLOT_COLORS[s % Net.SLOT_COLORS.size()]
	if model == null:
		model = Humanoid.new()
		add_child(model)
		model.build_team(team, c)
		model.set_weapon(Weapons.LOADOUT[team][0])
		model.set_gun(true)
		model.step.connect(_on_step)
		marker = Game.box(Vector3(7, 0.5, 7), Vector3(0, 40, 0), c, self, true)
		marker.layers = MAP_LAYER
	_update_tag()
	tag.modulate = c.lightened(0.35)


## Name tag: a badge for cops; for robbers, their wanted stars.
func _update_tag() -> void:
	if team == "cop":
		tag.text = "POLICE  " + player_name
	else:
		tag.text = player_name + ("  " + "★".repeat(stars) if stars > 0 else "")
		# Cops see what they're worth
		if stars > 0 and Net.my_team == "cop":
			tag.text += "\n$%s bounty" % Game.hud._commas(BOUNTY[clampi(stars, 0, 5)])


func net_update(pos: Vector3, yaw: float, spd: float, flags: int, key: String, hp: float) -> void:
	_target = pos
	_yaw = yaw
	_speed = spd
	if not _has:
		global_position = pos
		_has = true
	model.aiming = (flags & 1) != 0
	dead = (flags & 2) != 0
	chute.visible = (flags & 4) != 0
	var st := (flags >> 3) & 7
	if st != stars:
		stars = st
		_update_tag()
	model.set_weapon(Weapons.ALL[clampi((flags >> 6) & 7, 0, Weapons.ALL.size() - 1)])
	hands_up = (flags & 512) != 0
	cuffed = (flags & 1024) != 0
	model.hands_up = hands_up
	model.cuffed = cuffed
	var r := (flags & 2048) != 0
	if r != resting:
		resting = r
		model.set_rest(Game.city.seat_at(pos) if r else {})
	health = hp
	if key != vkey:
		_seat_news(vkey, key)
	vkey = key
	passenger = key.begins_with("p:")
	rider = key.begins_with("r:")
	var inside := vkey != ""
	model.visible = not inside
	shape.disabled = inside or dead
	# (a rider's name sits above the driver's)
	tag.position.y = (3.65 if rider else 3.2) if inside else 2.35


## Tell the driver when someone gets in beside them, or gets out.
func _seat_news(old: String, now: String) -> void:
	var p := Game.player
	if p == null or p.vehicle == null or p.vehicle.net_key == "":
		return
	var mine: String = "r:" + p.vehicle.net_key
	if now == mine:
		Game.say("%s got in beside you" % player_name)
		Sfx.play("door", p.vehicle.global_position, -2.0, 1.1, 4.0)
	elif old == mine and not dead:
		Game.say("%s got out" % player_name)
		Sfx.play("door", p.vehicle.global_position, -2.0, 0.95, 4.0)


func _physics_process(delta: float) -> void:
	if not _has:
		return
	_hit_cd -= delta
	var k := clampf(14.0 * delta, 0.0, 1.0)
	global_position = global_position.lerp(_target, k) if global_position.distance_to(_target) < 15.0 else _target
	model.rotation.y = lerp_angle(model.rotation.y, _yaw, k)
	if dead != _was_dead:
		_was_dead = dead
		create_tween().tween_property(model, "rotation:x", PI / 2 if dead else 0.0, 0.4)
	model.animate(0.0 if dead else _speed, delta)


func _on_step() -> void:
	if vkey == "" and global_position.distance_to(Game.cam_rig.global_position) < 25.0:
		Sfx.play("step", global_position, -7.0, 1.0, 3.0)


## Shot or blown up by us: their game applies the damage.
func take_damage(amount: float, src: Node, _pos = null) -> void:
	if dead or (vkey != "" and not passenger) or not Net.caused_by_me(src) or team == Net.my_team:
		return
	Net.hurt(peer, amount)
	_flash()


## Our car hit them.
func hit_by_car(amount: float) -> void:
	if dead or vkey != "" or _hit_cd > 0.0 or team == Net.my_team:
		return
	_hit_cd = 0.6
	Net.hurt(peer, amount)


func _flash() -> void:
	if model:
		var tw := create_tween()
		tw.tween_property(model, "scale", Vector3.ONE * 1.08, 0.05)
		tw.tween_property(model, "scale", Vector3.ONE, 0.1)
