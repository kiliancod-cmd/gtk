extends Node3D
## A blocky person built from boxes, with a simple procedural walk cycle.
## Faces -Z. Feet at y = 0, about 1.8 m tall.

var body: Node3D
var arm_l: Node3D
var arm_r: Node3D
var leg_l: Node3D
var leg_r: Node3D
var gun: Node3D
var t := 0.0
signal step

var hands_up := false
var _last_sin := 0.0
var aiming := false


func build(shirt: Color, pants: Color, skin: Color, hair: Color, hat := Color(0, 0, 0, 0)) -> void:
	body = Node3D.new()
	body.position.y = 0.9
	add_child(body)
	Game.box(Vector3(0.5, 0.6, 0.28), Vector3(0, 0.3, 0), shirt, body)
	Game.box(Vector3(0.3, 0.3, 0.3), Vector3(0, 0.78, 0), skin, body)
	Game.box(Vector3(0.32, 0.1, 0.32), Vector3(0, 0.95, 0.01), hair, body)
	Game.box(Vector3(0.06, 0.05, 0.02), Vector3(-0.07, 0.8, -0.155), Color(0.1, 0.1, 0.1), body)
	Game.box(Vector3(0.06, 0.05, 0.02), Vector3(0.07, 0.8, -0.155), Color(0.1, 0.1, 0.1), body)
	if hat.a > 0.0:
		Game.box(Vector3(0.34, 0.12, 0.34), Vector3(0, 1.0, 0), hat, body)
		Game.box(Vector3(0.34, 0.04, 0.16), Vector3(0, 0.95, -0.22), hat, body)
	arm_l = _limb(Vector3(-0.33, 1.45, 0), Vector3(0.15, 0.6, 0.15), shirt, skin)
	arm_r = _limb(Vector3(0.33, 1.45, 0), Vector3(0.15, 0.6, 0.15), shirt, skin)
	leg_l = _limb(Vector3(-0.13, 0.9, 0), Vector3(0.2, 0.9, 0.22), pants, Color(0.15, 0.12, 0.1))
	leg_r = _limb(Vector3(0.13, 0.9, 0), Vector3(0.2, 0.9, 0.22), pants, Color(0.15, 0.12, 0.1))
	gun = Node3D.new()
	gun.position = Vector3(0, -0.62, -0.08)
	arm_r.add_child(gun)
	Game.box(Vector3(0.08, 0.14, 0.32), Vector3(0, 0, -0.1), Color(0.12, 0.12, 0.13), gun)
	gun.visible = false


func _limb(pivot: Vector3, size: Vector3, c: Color, end_c: Color) -> Node3D:
	var p := Node3D.new()
	p.position = pivot
	add_child(p)
	Game.box(Vector3(size.x, size.y * 0.8, size.z), Vector3(0, -size.y * 0.4, 0), c, p)
	Game.box(Vector3(size.x, size.y * 0.2, size.z), Vector3(0, -size.y * 0.9, 0), end_c, p)
	return p


func set_gun(on: bool) -> void:
	gun.visible = on


func animate(speed: float, delta: float) -> void:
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
	arm_l.rotation = Vector3(-s * 0.8, 0, 0)
	if aiming:
		arm_r.rotation = arm_r.rotation.lerp(Vector3(PI / 2, 0, 0), 0.4)
	else:
		arm_r.rotation = Vector3(s * 0.8, 0, 0)
	body.position.y = 0.9 + absf(sin(t)) * amt * 0.05
