extends Node
## Heists: big money, and the police hear about it. (The bank vault is in
## store.gd.)
##
## The armoured cash van: every few minutes one leaves the depot and drives
## around town ($ on the map). Shoot it up or ram it until the back doors give,
## and six bags of cash spill out. Online the host drives it and everybody
## sees the same van and the same bags (the first to grab a bag gets it).
## The dealers' stash: a guarded yard north of the city. Get past the armed
## guards and hold E at the crates: a convict sells the product for $5,000,
## a cop seizes it ($1,500, merit, and the city gets safer). It takes a
## while before the dealers have restocked.

const Pickup = preload("res://scripts/pickup.gd")
const NPC = preload("res://scripts/npc.gd")
const Model = preload("res://scripts/car_model.gd")

const VAN_FIRST := 90.0        # the first van this long after the start
const VAN_EVERY := 300.0       # then a new one this long after the last is gone
const VAN_MAX_LIFE := 420.0
const VAN_OPENS := 180.0       # health at which its back doors give (of 450)
const VAN_BAGS := 6
const VAN_BAG := 800
const STASH_CASH := 5000
const STASH_SEIZE := 1500
const STASH_TIME := 6.0
const STASH_REFILL := 480.0

var van: Node3D = null         # the host's (or solo game's) van
var _van_t := VAN_FIRST
var _van_life := 0.0
var _opened := {}              # vehicles whose doors are open (any computer)
var _van_hit_t := -100.0
var _scan_t := 0.0
var _lm := {}                  # van -> its map landmark
var bags := {}                 # id -> Pickup
var stash_empty_until := -1.0
var _stash_hold := 0.0
var guards_angry_until := -100.0
var _guard_t := 3.0
var _crates_shown := true


func _process(delta: float) -> void:
	if Game.story == null or not Game.story.started or Game.world == null:
		return
	if not Net.active or Net.is_host:
		_run_van(delta)
	_scan_t -= delta
	if _scan_t <= 0.0:
		_scan_t = 1.0
		_scan_vans()
	_guards(delta)
	_stash(delta)


# ---------------------------------------------------------------- the cash van

func _run_van(delta: float) -> void:
	if van != null and not is_instance_valid(van):
		van = null
	if van == null:
		_van_t -= delta
		if _van_t <= 0.0:
			_spawn_van()
		return
	_van_life += delta
	var opened := _opened.has(van)
	if not opened and (van.health <= VAN_OPENS or van.wrecked):
		open_van(van)
		if Net.active:
			Net.van_opened(van.net_key)
		opened = true
		_van_life = maxf(_van_life, VAN_MAX_LIFE - 150.0)
	var far: bool = van.global_position.distance_to(Game.player_body().global_position) > 150.0
	if _van_life > VAN_MAX_LIFE and (far or opened):
		_remove_van()


func _spawn_van() -> void:
	var c: Node3D = Game.world.spawn_cash_van(_robber_focus())
	if c == null:
		_van_t = 10.0
		return
	van = c
	_van_life = 0.0
	if Net.active:
		Net.claim(c)
		Net.say_all("RADIO CHATTER: an armoured cash van is out on its rounds ($ on the map)")
	else:
		Game.say("An armoured cash van is out on its rounds ($ on the map). Shoot it up until the back doors give.")


func _remove_van() -> void:
	if Net.active and van.net_key != "":
		Net.remove_vehicle(van)
	else:
		van.queue_free()
	van = null
	_van_t = VAN_EVERY


## Where a robber is (the van is sent their way): us, or another player.
func _robber_focus() -> Vector3:
	if Net.my_team == "robber" or not Net.active:
		return Game.player_body().global_position
	for id in Net.puppets:
		var pup = Net.puppets[id]
		if is_instance_valid(pup) and pup.team == "robber" and not pup.dead:
			return pup.global_position
	return Game.player_body().global_position


## The local player hurt a cash van (car.gd).
func van_hit(v: Node3D) -> void:
	if Net.my_team != "robber" or Game.now() - _van_hit_t < 8.0 or _opened.has(v):
		return
	_van_hit_t = Game.now()
	Game.crime(2.2, "Robbing the armoured van!", "Armoured cash van under attack", v.global_position)


## The back doors give: bags of cash fall out (every computer).
func open_van(v: Node3D) -> void:
	if v == null or not is_instance_valid(v) or _opened.has(v):
		return
	_opened[v] = true
	if not v.wrecked:
		# The crew slams on the brakes and bails out
		v.driver = "none"
		v.engine_on = false
		v.speed = 0.0
		v.velocity = Vector3.ZERO
	Sfx.play("clang", v.global_position + Vector3.UP, 4.0, 0.7, 20.0)
	# The doors hang open: dark inside
	Game.box(Vector3(1.9, 1.75, 0.06), Vector3(0, 1.5, 2.87), Color(0.06, 0.06, 0.07), v.body)
	for s in [-1.0, 1.0]:
		var hinge := Node3D.new()
		hinge.position = Vector3(s * 1.05, 0.0, 2.85)
		v.body.add_child(hinge)
		Game.box(Vector3(1.0, 1.9, 0.08), Vector3(-s * 0.5, 1.45, 0), Color(0.3, 0.34, 0.31), hinge)
		hinge.rotation.y = s * 1.8
	for k in VAN_BAGS:
		var id := "%s_%d" % [v.net_key if v.net_key != "" else str(v.get_instance_id()), k]
		var bag := Pickup.new()
		bag.amount = VAN_BAG
		bag.life = 150.0
		bag.on_taken = func(): _bag_taken(id, true)
		Game.world.add_child(bag)
		bag.gfx.scale = Vector3.ONE * 1.7
		var land: Vector3 = v.global_transform * Vector3(randf_range(-1.6, 1.6), 0.4, 3.6 + randf_range(0.0, 2.2))
		bag.launch(v.global_transform * Vector3(0, 1.2, 2.6), land, 0.6)
		bags[id] = bag
	if Net.my_team == "robber" and v.global_position.distance_to(Game.player_body().global_position) < 60.0:
		Game.hud.big_text("THE DOORS GAVE!", 2.0)
		Game.say("Bags of cash on the road: grab them before the police get here.")


func _bag_taken(id: String, by_me: bool) -> void:
	var b = bags.get(id)
	bags.erase(id)
	if by_me:
		Net.bag_taken(id)
		Game.crime(0.4)
	elif b != null and is_instance_valid(b):
		b.queue_free()


## Another player picked up a bag.
func bag_gone(id: String) -> void:
	_bag_taken(id, false)


## Keep a $ on the map over every cash van in town.
func _scan_vans() -> void:
	for v in _lm.keys():
		if not is_instance_valid(v) or v.wrecked or _opened.has(v):
			Game.city.landmarks.erase(_lm[v])
			_lm.erase(v)
	for v in get_tree().get_nodes_in_group("vehicle"):
		if v.has_method("is_car") and v.style == Model.CASH_VAN and not v.wrecked and not _opened.has(v) and not _lm.has(v):
			var lm := {"kind": "van", "pos": v.global_position, "node": v, "name": "Armoured cash van"}
			_lm[v] = lm
			Game.city.landmarks.append(lm)


# ---------------------------------------------------------------- the dealers' stash

func stash_ready() -> bool:
	return Game.now() >= stash_empty_until


func _near_stash() -> bool:
	var p := Game.player
	return p != null and p.in_car() == null and not p.dead and p.global_position.distance_to(Game.city.stash_spot) < 3.2


func hint() -> String:
	if not _near_stash():
		return ""
	if not stash_ready():
		return "Cleaned out. The dealers will restock in a few minutes."
	if Net.my_team == "cop":
		return "Hold E: seize the dealers' stash"
	return "Hold E: load up the dealers' product (worth $%s)" % Game.hud._commas(STASH_CASH)


func _stash(delta: float) -> void:
	var show := stash_ready()
	if show != _crates_shown:
		_crates_shown = show
		Game.city.stash_crates.visible = show
	if not show or not _near_stash() or not Input.is_action_pressed("interact"):
		if _stash_hold > 0.0:
			_stash_hold = 0.0
			Game.hud.set_progress(-1.0, "")
		return
	_stash_hold += delta
	Game.hud.set_progress(_stash_hold / STASH_TIME, "Seizing the stash ..." if Net.my_team == "cop" else "Loading up ...")
	guards_angry_until = Game.now() + 30.0
	if _stash_hold < STASH_TIME:
		return
	_stash_hold = 0.0
	Game.hud.set_progress(-1.0, "")
	stash_taken()
	Net.stash_taken()
	if Net.my_team == "cop":
		Game.add_money(STASH_SEIZE, "seized the dealers' stash")
		Game.story.police.earn(2, "seized a drug stash")
		Game.story.police.city_event(8.0)
		Game.hud.big_text("STASH SEIZED", 2.5)
	else:
		Game.add_money(STASH_CASH, "the dealers' product, sold on")
		Game.crime(2.0, "You cleaned out the dealers' stash!", "Drug stash robbed at B&A Warehousing", Game.city.stash_spot)
		Game.hud.big_text("STASH STOLEN", 2.5)


## The stash was emptied (by us or by anyone online).
func stash_taken() -> void:
	stash_empty_until = Game.now() + STASH_REFILL


# ---------------------------------------------------------------- the stash's guards

## Do the guards shoot at us? Inside the yard, or for a while after we hurt
## one of them or started on the crates.
func guards_hostile() -> bool:
	var p := Game.player
	if p == null or p.dead or p.jailed or p.seat:
		return false
	if Game.now() < guards_angry_until:
		return true
	var pos := Game.player_body().global_position
	return Game.city.STASH.grow(1.0).has_point(Vector2(pos.x, pos.z))


func guards_hurt() -> void:
	guards_angry_until = Game.now() + 40.0


## Guards back at their posts, once nobody's looking.
func _guards(delta: float) -> void:
	_guard_t -= delta
	if _guard_t > 0.0:
		return
	_guard_t = 5.0
	var pp := Game.player_body().global_position
	if pp.distance_to(Game.city.stash_spot) < 110.0 and get_tree().get_nodes_in_group("guard").size() > 0:
		return
	for post in Game.city.stash_posts:
		var manned := false
		for n in get_tree().get_nodes_in_group("guard"):
			if n.home.distance_to(post[0]) < 1.0:
				if n.dead:
					n.queue_free()
				else:
					manned = true
		if not manned:
			var g := NPC.new()
			g.role = "guard"
			g.home_yaw = post[1]
			g.position = post[0]
			Game.world.add_child(g)
