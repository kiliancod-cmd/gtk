extends Node3D
## A rocket (or a tank shell): flies straight, explodes on the first thing it touches.

var velocity := Vector3.ZERO
var shell := false          # tank shell: no smoke trail, a bigger blast
var blast := 3.4
var dmg := 140.0
var shooter: Node = null
var visual_only := false    # another player's rocket: theirs decides where it explodes
var life := 5.0
var _smoke_t := 0.0


func _ready() -> void:
	if shell:
		blast = 4.3
		dmg = 230.0
		Game.box(Vector3(0.16, 0.16, 0.5), Vector3.ZERO, Color(0.25, 0.22, 0.15), self)
		Game.box(Vector3(0.1, 0.1, 1.6), Vector3(0, 0, 1.0), Color(1.0, 0.8, 0.4), self, true)
	else:
		Game.box(Vector3(0.18, 0.18, 0.7), Vector3.ZERO, Color(0.3, 0.32, 0.3), self)
		Game.box(Vector3(0.14, 0.14, 0.2), Vector3(0, 0, 0.42), Color(1.0, 0.6, 0.1), self, true)
	var l := OmniLight3D.new()
	l.light_color = Color(1, 0.6, 0.2)
	l.light_energy = 2.0
	l.omni_range = 6.0
	add_child(l)


func _physics_process(delta: float) -> void:
	life -= delta
	var from := global_position
	var to := from + velocity * delta
	var exclude := []
	if shooter is CollisionObject3D:
		exclude.append(shooter.get_rid())
	if shooter and shooter.get("vehicle") and shooter.vehicle is CollisionObject3D:
		exclude.append(shooter.vehicle.get_rid())
	if shooter and shooter.get("ride") and shooter.ride is CollisionObject3D:
		exclude.append(shooter.ride.get_rid())    # fired from the passenger seat
	var hit := Game.ray(from, to, exclude)
	if hit or life <= 0.0 or to.y < -2.0:
		var at: Vector3 = hit.position if hit else to
		if not visual_only:
			Game.explode(at, blast, dmg, shooter)
		queue_free()
		return
	global_position = to
	_smoke_t -= delta
	if _smoke_t <= 0.0 and not shell:
		_smoke_t = 0.04
		Game.puff(from, Color(0.8, 0.8, 0.8, 0.6), 0.35, 0.8)
