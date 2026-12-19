extends Area3D
## Cash. Walk over it to collect. A shop clerk can throw it to you in an arc.

var amount := 50
var life := 40.0
var gfx: Node3D
# Flight when thrown
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _fly := -1.0
var _fly_time := 0.7
var on_taken := Callable()    # (heist bags: tell the other players it's gone)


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


## Throw this bundle from one point to land at another.
func launch(from: Vector3, to: Vector3, secs := 0.7) -> void:
	_from = from
	_to = to
	_fly_time = secs
	_fly = 0.0
	global_position = from


func _on_body(b: Node) -> void:
	if b == Game.player and not Game.player.dead:
		Game.add_money(amount, "picked up")
		Sfx.play_ui("cash", -6.0)
		if on_taken.is_valid():
			on_taken.call()
		queue_free()


func _process(delta: float) -> void:
	if _fly >= 0.0:
		_fly += delta / _fly_time
		var k := minf(_fly, 1.0)
		global_position = _from.lerp(_to, k) + Vector3.UP * sin(PI * k) * 1.6
		gfx.rotate_x(delta * 14.0)
		if _fly >= 1.0:
			_fly = -1.0
			gfx.rotation = Vector3.ZERO
			# Landed: pick it up if the player is standing right there
			if Game.player and global_position.distance_to(Game.player.global_position) < 1.3:
				_on_body(Game.player)
		return
	gfx.rotate_y(delta * 2.5)
	gfx.position.y = sin(Time.get_ticks_msec() / 300.0) * 0.1
	life -= delta
	if life <= 0.0:
		queue_free()
