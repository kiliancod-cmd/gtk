extends Node
## The police career: ranks, the quartermaster, rewards and the city safety meter.
##
## Ranks: every arrest earns merit (more for a real player than for an AI
## crook) and merit earns promotions. The rank is kept on this computer
## between games (settings.cfg, section "police").
## Quartermaster: a window on the front of the station. 1 to 5 buy gear;
## the better gear needs a higher rank.
## City safety: crimes push it down, arrests push it up, and it creeps back up
## while things are quiet. Every minute the cops on duty share a bonus that
## grows with it. Online the host keeps the one true number.
## Team balance: a cop joining while convicts outnumber the police gets a
## starting bonus.

const Car = preload("res://scripts/car.gd")
const Model = preload("res://scripts/car_model.gd")
const Heli = preload("res://scripts/heli.gd")
const FILE := "user://settings.cfg"

const RANKS := [   # name, merit needed
	["Officer", 0], ["Sergeant", 4], ["Lieutenant", 10], ["Captain", 20], ["Chief", 35],
]
## What a wanted convict is worth to the police, by stars (a real player)
const BOUNTY := [0, 300, 700, 1200, 2000, 3000]
const REAL_BOOKED := 1000      # on top of the bounty and half their cash
const SHORT_HANDED := 1000     # joining the police while they're outnumbered
const SHOP := [   # name, price, rank needed, what it is
	["Body armour", 250, 1, "armour"],
	["Ammo for your police guns", 80, 0, "ammo"],
	["Unmarked car", 2500, 2, "unmarked"],
	["SWAT van", 4000, 3, "swat"],
	["Police helicopter", 7500, 4, "heli"],
]
const PAY_EVERY := 60.0

var merit := 0
var safety := 70.0             # 0..100 %
var _pay_t := PAY_EVERY
var _send_t := 0.0
var _rise_t := 0.0
var promoted_hook := Callable()   # tests


func _ready() -> void:
	var cf := ConfigFile.new()
	if cf.load(FILE) == OK:
		merit = int(cf.get_value("police", "merit", 0))


func rank() -> int:
	var r := 0
	for i in RANKS.size():
		if merit >= RANKS[i][1]:
			r = i
	return r


func rank_name() -> String:
	return RANKS[rank()][0]


## Merit for the next rank ("" at the top).
func next_rank_text() -> String:
	var r := rank()
	if r >= RANKS.size() - 1:
		return ""
	return "%s at %d merit" % [RANKS[r + 1][0], RANKS[r + 1][1]]


## Police work done: merit, and maybe a promotion.
func earn(points: int, why: String) -> void:
	if Net.my_team != "cop" or points <= 0:
		return
	var before := rank()
	merit += points
	_save()
	Game.say("+%d merit: %s" % [points, why])
	if rank() > before:
		var unlock := ""
		for it in SHOP:
			if it[2] == rank():
				unlock = "  The quartermaster now has: %s." % it[0].to_lower()
		Game.hud.big_text("PROMOTED: %s" % rank_name().to_upper(), 3.5)
		Sfx.play_ui("cash")
		Game.say("Promoted to %s!%s" % [rank_name(), unlock])
		if promoted_hook.is_valid():
			promoted_hook.call(rank())


func _save() -> void:
	var cf := ConfigFile.new()
	cf.load(FILE)
	cf.set_value("police", "merit", merit)
	cf.save(FILE)


## The reward for booking a real convict (alive) or taking them down.
static func real_reward(loot: int, stars: int, alive: bool) -> int:
	var b: int = BOUNTY[clampi(stars, 0, 5)]
	return loot + (REAL_BOOKED + b if alive else b / 2 + 100)


# ---------------------------------------------------------------- team balance

## Called when the game starts for us: a bonus if the police are outnumbered.
func short_handed_bonus() -> void:
	if Net.my_team != "cop" or not Net.active:
		return
	var n := _team_counts()
	if n.robber > n.cop:
		Game.add_money(SHORT_HANDED, "for joining the short-handed police force")
		Game.say("The convicts outnumber the police %d to %d. Thanks for signing up, officer." % [n.robber, n.cop])


func _team_counts() -> Dictionary:
	var n := {"robber": 0, "cop": 0}
	for id in Net.roster:
		n[Net.team_of_slot(Net.roster[id].slot)] += 1
	return n


## Waiting-room board line ("" when the teams are even).
func lobby_line() -> String:
	var n := _team_counts()
	if n.robber > n.cop:
		return "POLICE SHORT-HANDED: +$%s for joining" % Game.hud._commas(SHORT_HANDED)
	return ""


# ---------------------------------------------------------------- city safety

## Something happened that makes the city safer (+) or less safe (-).
func city_event(amount: float) -> void:
	if not Net.active or Net.is_host:
		_apply(amount)
	else:
		Net.safety_event(amount)


func _apply(amount: float) -> void:
	safety = clampf(safety + amount, 0.0, 100.0)
	_send_t = 0.0


func safety_from_host(v: float) -> void:
	safety = v


func _process(delta: float) -> void:
	if Game.story == null or not Game.story.started:
		return
	# The host (or the solo game) runs the meter: quiet times make it rise
	if not Net.active or Net.is_host:
		_rise_t += delta
		if _rise_t >= 15.0:
			_rise_t = 0.0
			if Game.now() - Game.last_crime > 20.0:
				_apply(1.0)
		_send_t -= delta
		if Net.active and _send_t <= 0.0:
			_send_t = 3.0
			Net.send_safety(safety)
	if Net.my_team != "cop":
		return
	_pay_t -= delta
	if _pay_t <= 0.0:
		_pay_t = PAY_EVERY
		var pool := int(roundf(maxf(safety - 50.0, 0.0) * 20.0 / 10.0)) * 10
		if pool > 0:
			var cops: int = maxi(_team_counts().cop, 1) if Net.active else 1
			var share := int(roundf(float(pool) / cops / 10.0)) * 10
			Game.add_money(share, "city safety bonus (the city is %d%% safe%s)" % [int(safety), ", shared by %d officers" % cops if cops > 1 else ""])
		else:
			Game.say("No safety bonus this time: the city is only %d%% safe. Bring the crime down." % int(safety))


# ---------------------------------------------------------------- the quartermaster

func at_counter() -> bool:
	var p := Game.player
	return Net.my_team == "cop" and p != null and p.in_car() == null and not p.dead \
		and p.global_position.distance_to(Game.city.quartermaster) < 2.6


func panel() -> String:
	if not at_counter():
		return ""
	var lines: Array = ["POLICE QUARTERMASTER", "%s   merit %d%s" % [rank_name(), merit, ("   next: " + next_rank_text()) if next_rank_text() != "" else ""], ""]
	var r := rank()
	for k in SHOP.size():
		var it: Array = SHOP[k]
		var need: String = "" if r >= it[2] else "   (%s and up)" % RANKS[it[2]][0]
		lines.append("%d  %s   $%s%s" % [k + 1, it[0], Game.hud._commas(it[1]), need])
	lines.append("")
	lines.append("Vehicles wait in the lot; the helicopter on the roof.")
	lines.append("Your cash: $%s" % Game.hud._commas(Game.money))
	return "\n".join(lines)


func hint() -> String:
	if at_counter():
		return "Police quartermaster: 1 to 5 (menu on the left)"
	return ""


## Number key k (0-based) at the quartermaster. True if it was ours.
func key(k: int) -> bool:
	if not at_counter() or k >= SHOP.size():
		return false
	var it: Array = SHOP[k]
	if rank() < it[2]:
		Game.say("That's for %ss and up. You're a %s (%d merit; %s)." % [RANKS[it[2]][0], rank_name(), merit, next_rank_text()])
		return true
	if it[3] == "armour" and Game.armour >= 99.0:
		Game.say("Your vest is as good as new")
		return true
	if Game.money < it[1]:
		Game.say("Not enough cash: that's $%s" % Game.hud._commas(it[1]))
		return true
	Game.money -= it[1]
	Sfx.play_ui("cash")
	match it[3]:
		"armour":
			Game.armour = 100.0
			Game.say("Bought body armour")
		"ammo":
			for w in Game.player.weapons:
				if w.kind != "melee":
					w.ammo += w.refill
			Game.say("Bought ammo for your police guns")
		"unmarked", "swat":
			var c := spawn_vehicle(it[3])
			Game.say("Your %s is in the lot behind you. The siren is on Q; nobody sees it coming." % c.kind_name().to_lower() if it[3] == "unmarked" else "Your SWAT van is in the lot behind you. Heavy, slow and very hard to stop.")
		"heli":
			var h := spawn_vehicle("heli")
			Game.player.enter_vehicle(h)
			Game.say("Up on the roof. Shift climbs, Ctrl sinks, W/S forward and back, A/D turn, Q/E slide sideways.")
	return true


## A new police vehicle of ours: in the lot, or (the helicopter) on the roof.
func spawn_vehicle(what: String) -> Node3D:
	var v: Node3D
	if what == "heli":
		var h := Heli.new()
		h.position = Game.city.helipad
		h.rotation.y = PI
		v = h
	else:
		var c := Car.new()
		c.police = true
		c.style = Model.SWAT if what == "swat" else Model.UNMARKED
		c.position = Game.city.motor_pool[0]
		c.rotation.y = Game.city.motor_pool[1]
		v = c
	v.set_meta("owner", Net.my_id())
	v.set_meta("unlocked", true)
	v.set_meta("keep", true)
	Game.world.add_child(v)
	# Anything already standing on the spot is pushed out of the way
	for o in get_tree().get_nodes_in_group("vehicle"):
		if o != v and not o.has_method("is_plane") and o.global_position.distance_to(v.global_position) < 4.0:
			o.global_position += Vector3(0, 0, 6.0)
	return v
