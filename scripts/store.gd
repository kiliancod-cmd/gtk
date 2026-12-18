extends Area3D
## A shop you can rob: stand in front of it, press E with a weapon out,
## and stay inside the zone until the register is empty.

const ROB_TIME := 6.0

var store_name := "Shop"
var payout := Vector2i(300, 800)
var cooldown := 0.0
var robbing := false
var progress := 0.0
var player_in := false


func _ready() -> void:
	collision_layer = 0
	collision_mask = Game.L_CHAR
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(7, 3, 4)
	cs.shape = bs
	cs.position.y = 1.5
	add_child(cs)
	add_to_group("store")
	body_entered.connect(_on_enter)
	body_exited.connect(_on_exit)


func _on_enter(b: Node) -> void:
	if b == Game.player:
		player_in = true


func _on_exit(b: Node) -> void:
	if b == Game.player:
		player_in = false


func can_rob() -> bool:
	return cooldown <= 0.0 and not robbing


func start_robbery() -> void:
	robbing = true
	progress = 0.0
	Game.crime(2.0, "Robbing %s!" % store_name)
	Game.alert(global_position, 25.0)


func _process(delta: float) -> void:
	cooldown -= delta
	if not robbing:
		return
	if not player_in or Game.player.dead or Game.player.vehicle:
		robbing = false
		Game.hud.set_progress(-1.0, "")
		Game.say("Robbery failed: you left %s" % store_name)
		return
	progress += delta / ROB_TIME
	Game.hud.set_progress(progress, "Emptying the register at %s..." % store_name)
	if progress >= 1.0:
		robbing = false
		cooldown = 180.0
		Game.hud.set_progress(-1.0, "")
		Game.add_money(randi_range(payout.x, payout.y), "from %s" % store_name)
