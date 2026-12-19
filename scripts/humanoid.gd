extends Node3D
## A blocky person built from boxes, with a simple procedural walk cycle.
## Faces -Z. Feet at y = 0, about 1.8 m tall.
## The head, arms and legs can be knocked off (see detach()).

const Weapons = preload("res://scripts/weapons.gd")
const BLOOD := Color(0.55, 0.02, 0.03)
# Collision box of each loose part, in the part's own space: size, centre
const PART_BOX := {
	"head": [Vector3(0.34, 0.45, 0.34), Vector3(0, 0.22, 0)],
	"arm_l": [Vector3(0.15, 0.6, 0.15), Vector3(0, -0.3, 0)],
	"arm_r": [Vector3(0.15, 0.6, 0.15), Vector3(0, -0.3, 0)],
	"leg_l": [Vector3(0.2, 0.9, 0.22), Vector3(0, -0.45, 0)],
	"leg_r": [Vector3(0.2, 0.9, 0.22), Vector3(0, -0.45, 0)],
}

var body: Node3D
var head: Node3D
var arm_l: Node3D
var arm_r: Node3D
var leg_l: Node3D
var leg_r: Node3D
var gun: Node3D
var gun_id := ""
var gun_model: MeshInstance3D
var two_hand := false
var parts := {}
var gone := {}
var t := 0.0
signal step

var hands_up := false
var cuffed := false           # hands cuffed behind the back
var punch_t := 0.0            # > 0 while throwing a punch
var _gun_on := false
var _last_sin := 0.0
var aiming := false
var rest := ""                # "" standing, "sit" or "lie" (on a bench, chair, sofa or bed)


func build(shirt: Color, pants: Color, skin: Color, hair: Color, hat := Color(0, 0, 0, 0), mask := Color(0, 0, 0, 0), badge := false) -> void:
	body = Node3D.new()
	body.position.y = 0.9
	add_child(body)
	Game.box(Vector3(0.5, 0.6, 0.28), Vector3(0, 0.3, 0), shirt, body)
	# Head pivots at the neck
	head = Node3D.new()
	head.position.y = 0.6
	body.add_child(head)
	Game.box(Vector3(0.3, 0.3, 0.3), Vector3(0, 0.18, 0), skin, head)
	Game.box(Vector3(0.32, 0.1, 0.32), Vector3(0, 0.35, 0.01), hair, head)
	Game.box(Vector3(0.06, 0.05, 0.02), Vector3(-0.07, 0.2, -0.155), Color(0.1, 0.1, 0.1), head)
	Game.box(Vector3(0.06, 0.05, 0.02), Vector3(0.07, 0.2, -0.155), Color(0.1, 0.1, 0.1), head)
	if mask.a > 0.0:
		# Balaclava: covers the head, with a slit for the eyes
		Game.box(Vector3(0.33, 0.37, 0.33), Vector3(0, 0.2, 0), mask, head)
		Game.box(Vector3(0.24, 0.07, 0.02), Vector3(0, 0.2, -0.168), skin, head)
		Game.box(Vector3(0.06, 0.05, 0.02), Vector3(-0.07, 0.2, -0.174), Color(0.1, 0.1, 0.1), head)
		Game.box(Vector3(0.06, 0.05, 0.02), Vector3(0.07, 0.2, -0.174), Color(0.1, 0.1, 0.1), head)
	if hat.a > 0.0:
		Game.box(Vector3(0.34, 0.12, 0.34), Vector3(0, 0.4, 0), hat, head)
		Game.box(Vector3(0.34, 0.04, 0.16), Vector3(0, 0.35, -0.22), hat, head)
		if badge:
			Game.box(Vector3(0.07, 0.06, 0.02), Vector3(0, 0.42, -0.175), Color(0.95, 0.78, 0.25), head)
	if badge:
		# Badge, belt and radio
		Game.box(Vector3(0.08, 0.09, 0.02), Vector3(-0.13, 0.45, -0.15), Color(0.95, 0.78, 0.25), body)
		Game.box(Vector3(0.52, 0.07, 0.3), Vector3(0, 0.02, 0), Color(0.08, 0.08, 0.08), body)
		Game.box(Vector3(0.06, 0.1, 0.04), Vector3(0.13, 0.48, -0.15), Color(0.1, 0.1, 0.1), body)
	arm_l = _limb(Vector3(-0.33, 1.45, 0), Vector3(0.15, 0.6, 0.15), shirt, skin)
	arm_r = _limb(Vector3(0.33, 1.45, 0), Vector3(0.15, 0.6, 0.15), shirt, skin)
	leg_l = _limb(Vector3(-0.13, 0.9, 0), Vector3(0.2, 0.9, 0.22), pants, Color(0.15, 0.12, 0.1))
	leg_r = _limb(Vector3(0.13, 0.9, 0), Vector3(0.2, 0.9, 0.22), pants, Color(0.15, 0.12, 0.1))
	# The gun sits in the right hand; its barrel points along the arm
	gun = Node3D.new()
	gun.position = Vector3(0, -0.56, -0.02)
	gun.rotation.x = -PI / 2
	arm_r.add_child(gun)
	gun.visible = false
	parts = {"head": head, "arm_l": arm_l, "arm_r": arm_r, "leg_l": leg_l, "leg_r": leg_r}
	_draw_range(self, 140.0)


## Dress for a team: cops in navy with cap and badge, robbers in a balaclava
## and a shirt of their own colour.
func build_team(team: String, colour: Color) -> void:
	if team == "cop":
		build(Color(0.17, 0.24, 0.42), Color(0.1, 0.12, 0.2), Color(0.93, 0.74, 0.58), Color(0.22, 0.13, 0.08), Color(0.1, 0.13, 0.26), Color(0, 0, 0, 0), true)
	else:
		build(colour, Color(0.16, 0.17, 0.2), Color(0.93, 0.74, 0.58), Color(0.22, 0.13, 0.08), Color(0, 0, 0, 0), Color(0.08, 0.08, 0.09))


## Don't draw people further away than this (they are tiny by then anyway).
func _draw_range(n: Node, d: float) -> void:
	for c in n.get_children():
		if c is GeometryInstance3D:
			c.visibility_range_end = d
		_draw_range(c, d)


func _limb(pivot: Vector3, size: Vector3, c: Color, end_c: Color) -> Node3D:
	var p := Node3D.new()
	p.position = pivot
	add_child(p)
	Game.box(Vector3(size.x, size.y * 0.8, size.z), Vector3(0, -size.y * 0.4, 0), c, p)
	Game.box(Vector3(size.x, size.y * 0.2, size.z), Vector3(0, -size.y * 0.9, 0), end_c, p)
	return p


func set_gun(on: bool) -> void:
	if on and gun_id == "":
		set_weapon("glock")
	_gun_on = on
	gun.visible = on and gun_id != "fists"


## Hold this gun (see weapons.gd).
func set_weapon(id: String) -> void:
	if id == gun_id:
		return
	gun_id = id
	if gun_model:
		gun_model.queue_free()
		gun_model = null
	if id == "fists":
		# Bare hands: nothing to hold
		two_hand = false
		gun.visible = false
		return
	gun.visible = _gun_on
	gun_model = Weapons.model(id)
	gun_model.visibility_range_end = 60.0
	gun_model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gun.add_child(gun_model)
	two_hand = Weapons.STATS[id].two_hand


func animate(speed: float, delta: float) -> void:
	if rest == "sit":
		# Thighs forward, hands on the knees
		leg_l.rotation = leg_l.rotation.lerp(Vector3(1.25, 0, 0.05), 0.3)
		leg_r.rotation = leg_r.rotation.lerp(Vector3(1.25, 0, -0.05), 0.3)
		arm_l.rotation = arm_l.rotation.lerp(Vector3(0.5, 0, 0.12), 0.3)
		arm_r.rotation = arm_r.rotation.lerp(Vector3(0.5, 0, -0.12), 0.3)
		body.position.y = 0.9
		return
	if rest == "lie":
		leg_l.rotation = leg_l.rotation.lerp(Vector3(0, 0, 0.04), 0.3)
		leg_r.rotation = leg_r.rotation.lerp(Vector3(0, 0, -0.04), 0.3)
		arm_l.rotation = arm_l.rotation.lerp(Vector3(0, 0, 0.15), 0.3)
		arm_r.rotation = arm_r.rotation.lerp(Vector3(0, 0, -0.15), 0.3)
		body.position.y = 0.9
		return
	t += delta * (2.0 + speed * 1.6)
	var amt := clampf(speed / 5.0, 0.0, 1.0) * 0.8
	var raw := sin(t)
	var s := raw * amt
	if amt > 0.12 and signf(raw) != signf(_last_sin):
		step.emit()
	_last_sin = raw
	leg_l.rotation.x = s
	leg_r.rotation.x = -s
	if hands_up:
		arm_l.rotation = arm_l.rotation.lerp(Vector3(PI * 0.95, 0, 0.2), 0.2)
		arm_r.rotation = arm_r.rotation.lerp(Vector3(PI * 0.95, 0, -0.2), 0.2)
		return
	if cuffed:
		arm_l.rotation = arm_l.rotation.lerp(Vector3(-0.45, 0, -0.3), 0.2)
		arm_r.rotation = arm_r.rotation.lerp(Vector3(-0.45, 0, 0.3), 0.2)
		return
	if punch_t > 0.0:
		punch_t -= delta
		arm_r.rotation = arm_r.rotation.lerp(Vector3(PI / 2, 0, 0.15), 0.6)
		arm_l.rotation = Vector3(-s * 0.8, 0, 0)
		return
	if aiming and two_hand and gun.visible:
		# Support hand reaches across to the front of a long gun
		arm_l.rotation = arm_l.rotation.lerp(Vector3(PI / 2 - 0.05, 0, 0.62), 0.4)
	else:
		arm_l.rotation = Vector3(-s * 0.8, 0, 0)
	if aiming:
		arm_r.rotation = arm_r.rotation.lerp(Vector3(PI / 2, 0, 0), 0.4)
	else:
		arm_r.rotation = Vector3(s * 0.8, 0, 0)
	body.position.y = 0.9 + absf(sin(t)) * amt * 0.05


## Sit or lie down on seat s (see city.gd _seat), or stand up again (empty).
## Lying down, the whole body tips back so the head points along +z.
func set_rest(s: Dictionary) -> void:
	if s.is_empty():
		rest = ""
		position = Vector3.ZERO
		rotation.x = 0.0
		return
	rest = "lie" if s.lie else "sit"
	if s.lie:
		position = Vector3(0, s.h + 0.15, 0)
		rotation.x = PI / 2
	else:
		position = Vector3(0, s.h - 0.9, 0)
		rotation.x = 0.0


# ---------------------------------------------------------------- dismemberment

## Which part a world-space point is on ("" for the torso).
func part_at(world_pos: Vector3) -> String:
	var l := to_local(world_pos)
	if l.y > 1.5:
		return "head"
	if l.y > 0.9 and absf(l.x) > 0.25:
		return "arm_l" if l.x < 0.0 else "arm_r"
	if l.y <= 0.9:
		return "leg_l" if l.x < 0.0 else "leg_r"
	return ""


func attached() -> Array:
	var r: Array = []
	for k in parts:
		if not gone.has(k):
			r.append(k)
	return r


## Knock a part off: it flies away as its own physics piece, with blood.
func detach(part: String, push: Vector3) -> void:
	if not parts.has(part) or gone.has(part):
		return
	gone[part] = true
	var src: Node3D = parts[part]
	var xf := src.global_transform
	src.visible = false
	var rb := RigidBody3D.new()
	rb.collision_layer = Game.L_DEBRIS
	rb.collision_mask = Game.L_WORLD
	rb.mass = 4.0 if part.begins_with("leg") else 2.5
	var piece := src.duplicate()
	piece.visible = true
	piece.transform = Transform3D.IDENTITY
	rb.add_child(piece)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = PART_BOX[part][0]
	cs.shape = bs
	cs.position = PART_BOX[part][1]
	rb.add_child(cs)
	# A bloody end where it came off
	var cut_y: float = 0.0
	Game.box(Vector3(bs.size.x * 1.02, 0.05, bs.size.z * 1.02), Vector3(0, cut_y, 0), BLOOD, rb)
	Game.world.add_child(rb)
	rb.global_transform = xf
	rb.linear_velocity = push + Vector3(randf_range(-1.5, 1.5), randf_range(1.0, 3.0), randf_range(-1.5, 1.5))
	rb.angular_velocity = Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
	var timer := Timer.new()
	timer.wait_time = 30.0
	timer.one_shot = true
	timer.autostart = true
	timer.timeout.connect(rb.queue_free)
	rb.add_child(timer)
	# Stump on the body
	var stump := Game.box(Vector3(bs.size.x * 1.05, 0.06, bs.size.z * 1.05), Vector3.ZERO, BLOOD, src.get_parent())
	stump.position = src.position + Vector3(0, -0.02 if part != "head" else 0.02, 0)
	splatter(xf.origin, push)


## A spray of blood cubes and a red mist.
func splatter(at: Vector3, push: Vector3, amount := 7) -> void:
	for i in amount:
		Game.debris(at, BLOOD.lightened(randf() * 0.15), push * 0.4 + Vector3(randf_range(-3, 3), randf_range(1, 5), randf_range(-3, 3)), randf_range(0.07, 0.14))
	Game.puff(at, Color(0.6, 0.0, 0.0, 0.7), 0.35, 0.5)
