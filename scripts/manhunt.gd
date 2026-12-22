extends Node
## The police go all out at four and five stars:
##  - a helicopter with a marksman circles overhead (heli.gd);
##  - roadblocks: two patrol cars parked across the road ahead of you, with
##    officers behind them, and (at five stars) a spike strip in front;
##  - a spike strip shreds the tyres: the car gets slow and hard to steer.
## Like the rest of the AI police, each wanted convict's computer runs their own;
## online the other players see it all too (net.gd).

const Heli = preload("res://scripts/heli.gd")
const Car = preload("res://scripts/car.gd")
const NPC = preload("res://scripts/npc.gd")

const ROADBLOCK_EVERY := 22.0
const ROADBLOCK_LIFE := 80.0

var heli: Node3D = null
var _t := 0.0
var _heli_t := 0.0
var _block_t := 8.0
var blocks: Array = []        # {nodes: [...], t: age, pos}


func _process(delta: float) -> void:
	if Game.story == null or not Game.story.started or Game.player == null:
		return
	for b in blocks:
		b.t += delta
	_t -= delta
	if _t > 0.0:
		return
	_t = 1.0
	_clean()
	var s := Game.stars()
	if s < 4 or Game.player.dead or Net.my_team == "cop":
		return
	_helicopter()
	_block_t -= 1.0
	if _block_t <= 0.0 and blocks.size() < 2:
		if roadblock(s >= 5):
			_block_t = ROADBLOCK_EVERY
		else:
			_block_t = 3.0


# ---------------------------------------------------------------- the helicopter

func _helicopter() -> void:
	if heli != null and is_instance_valid(heli) and not heli.wrecked:
		return
	_heli_t -= 1.0
	if heli != null and _heli_t > 0.0:
		return     # shot down: the next one takes a while
	var pp := Game.player_body().global_position
	var a := randf() * TAU
	var h := Heli.new()
	h.driver = "police"
	h.position = pp + Vector3(cos(a) * 140.0, 60.0, sin(a) * 140.0)
	h.prop_rpm = 2400.0
	Game.world.add_child(h)
	heli = h
	_heli_t = 45.0
	Game.say("POLICE HELICOPTER! A marksman is on board. Get under cover.")


# ---------------------------------------------------------------- roadblocks

## Put a roadblock on the road ahead of the player's car (or of where they
## are heading on foot). Returns false when there's no good spot.
func roadblock(spikes: bool) -> bool:
	var body := Game.player_body()
	var pos := body.global_position
	var fwd: Vector3 = -body.global_transform.basis.z
	if Game.player.in_car() == null:
		fwd = Vector3(-sin(Game.cam_rig.yaw), 0, -cos(Game.cam_rig.yaw))
	var B: float = Game.city.B
	var along_x := absf(fwd.x) > absf(fwd.z)
	var dir := signf(fwd.x if along_x else fwd.z)
	# The road we are on (or the nearest one in that direction)
	var lane := roundf((pos.z if along_x else pos.x) / B) * B
	var here := pos.x if along_x else pos.z
	# Halfway between two crossings, 70 to 110 m ahead
	var at := (floorf((here + dir * 70.0) / B) + 0.5) * B
	if dir < 0.0:
		at = (ceilf((here + dir * 70.0) / B) - 0.5) * B
	if at < 0.0 or at > Game.city.CITY:
		return false
	var c := Vector3(at, 0, lane) if along_x else Vector3(lane, 0, at)
	var across := Vector3(0, 0, 1) if along_x else Vector3(1, 0, 0)
	var toward := Vector3(-dir, 0, 0) if along_x else Vector3(0, 0, -dir)   # facing the player
	var nodes: Array = []
	for side in [-1.0, 1.0]:
		var car := Car.new()
		car.police = true
		car.driver = "none"
		car.deployed = true
		car.paint = Color(0.95, 0.95, 0.97)
		car.position = c + across * side * 2.6 + Vector3.UP * 0.3
		# Parked at an angle across the lane, nose in
		car.rotation.y = atan2(-across.x, -across.z) + side * 0.35 + (PI if side > 0 else 0.0)
		car.set_meta("roadblock", true)
		Game.world.add_child(car)
		car.siren_on = true
		nodes.append(car)
		var cop := NPC.new()
		cop.is_cop = true
		cop.position = c + across * side * 3.4 - toward * 2.5 + Vector3.UP * 0.3
		Game.world.add_child(cop)
		cop.state = "chase"
		nodes.append(cop)
	if spikes:
		var strip := Spikes.new()
		strip.position = c + toward * 18.0
		strip.rotation.y = atan2(-across.z, across.x)     # its length across the road
		Game.world.add_child(strip)
		nodes.append(strip)
	blocks.append({"nodes": nodes, "t": 0.0, "pos": c})
	Game.say("Roadblock ahead!" + ("  Watch out for the spike strip." if spikes else ""))
	return true


func _clean() -> void:
	var pp := Game.player_body().global_position
	for b in blocks.duplicate():
		var far: bool = pp.distance_to(b.pos) > 160.0
		if (b.t > ROADBLOCK_LIFE and far) or (Game.stars() < 3 and far) or b.t > ROADBLOCK_LIFE * 2.0:
			for n in b.nodes:
				if is_instance_valid(n) and not (n == Game.player.in_car()):
					n.queue_free()
			blocks.erase(b)


## A spike strip across the road: a car (other than the police's) that rolls
## over it gets its tyres shredded.
class Spikes extends Area3D:
	func _ready() -> void:
		collision_layer = 0
		collision_mask = Game.L_VEHICLE
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(12.0, 1.2, 1.0)
		cs.shape = bs
		cs.position.y = 0.6
		add_child(cs)
		Game.box(Vector3(11.5, 0.06, 0.45), Vector3(0, 0.04, 0), Color(0.12, 0.12, 0.13), self)
		for k in 23:
			Game.box(Vector3(0.08, 0.16, 0.08), Vector3(-5.5 + k * 0.5, 0.12, (k % 2) * 0.16 - 0.08), Color(0.75, 0.75, 0.78), self)
		body_entered.connect(_hit)

	func _hit(b: Node) -> void:
		if b.has_method("puncture") and not b.get("police"):
			b.puncture()
