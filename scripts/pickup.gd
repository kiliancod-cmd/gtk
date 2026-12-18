extends Area3D
## Dropped cash. Walk over it to collect.

var amount := 50
var life := 40.0
var gfx: Node3D


func _ready() -> void:
	collision_layer = 0
	collision_mask = Game.L_CHAR
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.9
	cs.shape = sh
	add_child(cs)
	gfx = Node3D.new()
	add_child(gfx)
	Game.box(Vector3(0.5, 0.12, 0.3), Vector3.ZERO, Color(0.2, 0.75, 0.3), gfx, true)
	Game.box(Vector3(0.52, 0.04, 0.1), Vector3(0, 0.08, 0), Color(0.9, 0.95, 0.8), gfx)
	body_entered.connect(_on_body)


func _on_body(b: Node) -> void:
	if b == Game.player and not Game.player.dead:
		Game.add_money(amount, "picked up")
		queue_free()


func _process(delta: float) -> void:
	gfx.rotate_y(delta * 2.5)
	gfx.position.y = sin(Time.get_ticks_msec() / 300.0) * 0.1
	life -= delta
	if life <= 0.0:
		queue_free()
