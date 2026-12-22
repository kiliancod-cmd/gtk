extends Node
## The story. Convicts walk out of Cubeburg State Prison with the clothes on
## their back and a few dollars. No money, no family, one way to get by:
## crime. They mug people, carjack, steal cars, hold up shops and break into
## houses. Money buys guns, armour and lock picks at Cubeburg Arms, cars at
## Cubeburg Motors and planes at the airfield.
##
## The cops patrol the city. Every serious crime goes out on the police radio
## to the cop players: what happened and where, a beam of light over the spot
## and a mark on the minimap. A cop handcuffs a robber who gave up (or can
## barely stand), puts them in the back of a car and drives them to the
## booking bay at the station. Booked, or shot dead by the police, a robber
## loses everything and is let out at the prison gate again.
##
## Online, everybody first meets in the waiting room until the host starts.
## A cop with no robber players around gets calls about AI criminals instead.
##
## Parked cars are locked: picking one is a little game (press F when the pin
## is in the green), and a slip can set off the car alarm. Supercars and
## muscle cars have much better locks (more presses, a smaller green zone, a
## faster pin) and an alarm that goes off at the first slip, louder and longer. If a police officer
## sees a car being picked or carjacked, they come to arrest the thief.
## Soldiers guard the air base gate and open fire on convicts who won't leave.
## Booked convicts sit in an interrogation room for a while first (jail.gd);
## properties, drugs and the private hangar are in estate.gd.

const NPC = preload("res://scripts/npc.gd")
const Weapons = preload("res://scripts/weapons.gd")
const Estate = preload("res://scripts/estate.gd")
const Jail = preload("res://scripts/jail.gd")
const Police = preload("res://scripts/police.gd")
const Heists = preload("res://scripts/heists.gd")
const Manhunt = preload("res://scripts/manhunt.gd")
const MAP_LAYER := 1 << 10
const START_CASH := 60
const CUFF_TIME := 1.0
const BURGLE_TIME := 4.5
const PICK_TIME := 1.8
const SCAN_TIME := 3.0         # how long the police need a good look at a plate
const SCAN_RANGE := 30.0       # and how close they must be to read it

var started := false
var incidents: Array = []      # cop: {text, place, pos, t, peer, follow, beam, label, marker}
var custody: Array = []        # cop: {peer, npc, t} people we handcuffed
var suspect: Node3D = null     # cop, no robbers online: the AI criminal on the loose
var _board: Array = []         # waiting room: title, convicts list, police list
var _board_t := 0.0
var _pad_t := 0.0
var _ask_cd := 0.0
var _report_t := {}            # robber: when each kind of call last went out
var _hold := ""                # what holding E does right now: "burgle" or "cuff"
var _hold_t := 0.0
var _hold_target = null
var _house_cd := {}            # house index -> when it has something to steal again
var _suspect_t := 25.0
var _book_t := 0.0
var _book_beam: Node3D = null
var dispatch_hook := Callable()   # tests count the radio calls
var estate: Node               # properties, drugs, the private hangar
var jail: Node                 # the interrogation rooms
var police: Node               # ranks, the quartermaster, city safety (police.gd)
var heists: Node               # the cash van and the dealers' stash (heists.gd)
var manhunt: Node              # helicopter, roadblocks, spike strips at 4-5 stars (manhunt.gd)
var pick := {}                 # picking a car's lock: {car, hits, need, pos, dir, speed, zone, width, look_t, spotted, alarm}
var _base_t := 0.0             # how long a convict has been inside the air base
var _base_warn_t := 0.0
var _base_called := false
var soldiers_angry_until := -100.0
var scan := 0.0                # how far the police got running our stolen car's plate
var _scan_seen := false
var _scan_check_t := 0.0
var _scan_shown := false


func _ready() -> void:
	estate = Estate.new()
	add_child(estate)
	jail = Jail.new()
	add_child(jail)
	police = Police.new()
	add_child(police)
	heists = Heists.new()
	add_child(heists)
	manhunt = Manhunt.new()
	add_child(manhunt)
	if Net.active and Net.phase == "lobby":
		_build_board()


# ---------------------------------------------------------------- waiting room

func _build_board() -> void:
	var c: Vector3 = Game.city.LOBBY
	for spec in [[Vector3(0, 8.3, -14.35), 62, Color(1, 0.95, 0.85)], [Vector3(-11, 4.0, -14.35), 72, Color(1, 0.6, 0.5)],
			[Vector3(11, 4.0, -14.35), 72, Color(0.6, 0.78, 1.0)]]:
		var l := Label3D.new()
		l.font_size = spec[1]
		l.pixel_size = 0.012
		l.modulate = spec[2]
		l.outline_size = 10
		l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		l.position = c + spec[0]
		Game.world.add_child(l)
		_board.append(l)
	_update_board()


func _update_board() -> void:
	if _board.is_empty():
		return
	_board[0].text = "CUBEBURG\nConvicts walk out of prison with nothing. Crime is the only way up.\nThe police answer every call, cuff them and bring them back in.\n\n%s" % (
		"You're the host: press ENTER to start" if Net.is_host else "Waiting for the host to start ...")
	var lists := {"robber": [], "cop": []}
	for id in Net.roster:
		var e: Dictionary = Net.roster[id]
		lists[Net.team_of_slot(e.slot)].append(e.name + ("  (host)" if id == 1 else ""))
	_board[1].text = "CONVICTS  %d/3\n\n%s" % [lists.robber.size(), "\n".join(lists.robber)]
	_board[2].text = "POLICE  %d/3\n\n%s" % [lists.cop.size(), "\n".join(lists.cop)]
	var short: String = police.lobby_line()
	if short != "":
		_board[2].text += "\n\n" + short


func lobby_hint() -> String:
	if Net.is_host:
		return "ENTER  start the game     Walk to the red or blue side to switch teams"
	return "Waiting for the host to start     Walk to the red or blue side to switch teams"


func _lobby(delta: float) -> void:
	_board_t -= delta
	if _board_t <= 0.0:
		_board_t = 0.5
		_update_board()
	_ask_cd -= delta
	var p := Game.player
	var side: String = Game.city.lobby_side(p.global_position)
	if side != "" and side != Net.my_team and _ask_cd <= 0.0:
		_pad_t += delta
		if _pad_t > 1.0:
			_pad_t = 0.0
			_ask_cd = 3.0
			Net.ask_team(side)
	else:
		_pad_t = 0.0
	if Net.is_host and Input.is_action_just_pressed("start_game"):
		Net.start_game()


## The game starts: off to the prison gate or the police station.
func begin() -> void:
	if started:
		return
	started = true
	for l in _board:
		l.queue_free()
	_board.clear()
	var p := Game.player
	if p.in_car():
		p.exit_vehicle()
	p.hands_up = false
	p.global_position = p.spawn_point()
	p.velocity = Vector3.ZERO
	Game.cam_rig.follow(p, 4.5, 1.6)
	Game.cam_rig.yaw = PI if Net.my_team == "cop" else -PI / 2
	Game.cam_rig.pitch = -0.1
	if Net.my_team == "cop":
		Game.hud.big_text("ON DUTY", 3.0)
		police.short_handed_bonus()
		Game.say("You're a Cubeburg police officer. Your cruiser is parked right here at the station.")
		Game.say("Calls come in over the radio: follow the beam of light. Make them surrender, cuff them (E), put them in the back (F) and drive them to the booking bay.")
	else:
		Game.money = START_CASH
		Game.hud.big_text("RELEASED", 3.0)
		Game.say("The gate shuts behind you. $%d, no family, no job." % START_CASH)
		Game.say("Rob people (E) with your fists, steal cars, break into houses. Guns are sold at Cubeburg Arms, down the road.")
		Game.say("If the cops corner you, X puts your hands up. Booked or shot by the police, you lose it all.")


# ---------------------------------------------------------------- every frame

func _process(delta: float) -> void:
	var p := Game.player
	if p == null:
		return
	if not started:
		if Net.active and Net.phase == "lobby":
			_lobby(delta)
		return
	_holding(delta)
	_picking(delta)
	_base(delta)
	if Net.my_team == "robber":
		_plates(delta)
	_update_incidents()
	if Net.my_team == "cop":
		_book_t -= delta
		if _book_t <= 0.0:
			_book_t = 0.25
			_check_booking()
		_update_book_beam()
		_suspects(delta)


## Holding E: breaking into a house or putting the cuffs on.
func _holding(delta: float) -> void:
	if _hold == "":
		return
	var p := Game.player
	var ok: bool = Input.is_action_pressed("interact") and not p.dead and p.in_car() == null
	var total := CUFF_TIME
	if _hold == "burgle":
		total = PICK_TIME if Game.lockpick else BURGLE_TIME
		ok = ok and _house_near() == _hold_target
	else:
		ok = ok and is_instance_valid(_hold_target) and _hold_target.global_position.distance_to(p.global_position) < 3.2 and _cuffable(_hold_target)
	if not ok:
		_hold = ""
		Game.hud.set_progress(-1.0, "")
		return
	_hold_t += delta
	Game.hud.set_progress(_hold_t / total, "Picking the lock ..." if _hold == "burgle" and Game.lockpick else ("Breaking in ..." if _hold == "burgle" else "Cuffing ..."))
	if _hold_t >= total:
		var what := _hold
		_hold = ""
		Game.hud.set_progress(-1.0, "")
		if what == "burgle":
			_burgled(_hold_target)
		else:
			_cuff(_hold_target)


# ---------------------------------------------------------------- what E and F do

## The on-screen prompt for things only the story knows about.
func hint() -> String:
	var p := Game.player
	if not started or p.in_car():
		return ""
	var q: String = police.hint()
	if q != "":
		return q
	var hz: String = heists.hint()
	if hz != "":
		return hz
	var j: String = jail.hint()
	if j != "":
		return j
	if not pick.is_empty():
		return "Picking the lock: press F when the pin is in the green"
	if in_gun_shop():
		return "Press 1 to 5 to buy"
	if estate.in_hangar():
		return "Private hangar: press 1 to 3 (menu on the left)"
	var e: String = estate.hint()
	if e != "":
		return e
	if Net.my_team == "cop":
		var walking := _walking_custody()
		if walking.size() > 0 and _car_near():
			return "F  put %s in the back" % _custody_name(walking[0])
		var t = _cuff_target()
		if t:
			if _cuffable(t):
				return "Hold E  handcuff %s" % _who(t)
			return "%s hasn't given up. Aim at them, or wear them down" % _who(t)
		if walking.size() > 0:
			return "%s is in cuffs: get to a car, F puts them in the back" % _cap(_custody_name(walking[0]))
		return ""
	var v: Node3D = p._nearest_vehicle()
	if v and v.has_meta("price"):
		var price: int = v.get_meta("price")
		return "E  buy this %s for $%s     F  %s" % [v.kind_name(), Game.hud._commas(price), "pick the lock" if _locked(v) else "steal it"]
	if v and _locked(v):
		return ("It's a %s: a tough lock.  F  pick the lock" % v.kind_name().to_lower()) if v.sports else "It's locked.  F  pick the lock"
	var h := _house_near()
	if h >= 0:
		if _house_cd.get(h, 0.0) > Game.now():
			return "Nothing left worth taking in this house"
		return "Hold E  %s" % ("pick the lock" if Game.lockpick else "break in")
	return ""


## E was pressed. Returns true if the story used it.
func interact() -> bool:
	if not started:
		return false
	var p := Game.player
	if jail.interact() or estate.interact():
		return true
	if Net.my_team == "cop":
		var t = _cuff_target()
		if t and _cuffable(t):
			_hold = "cuff"
			_hold_t = 0.0
			_hold_target = t
			return true
		return false
	var v: Node3D = p._nearest_vehicle()
	if v and v.has_meta("price"):
		_buy_vehicle(v)
		return true
	var h := _house_near()
	if h >= 0 and _house_cd.get(h, 0.0) <= Game.now():
		_hold = "burgle"
		_hold_t = 0.0
		_hold_target = h
		return true
	return false


## F was pressed (on foot). A cop with suspects in cuffs puts them in the
## back of the nearest car. Returns true if that happened.
func seat_suspects() -> bool:
	if not started or Net.my_team != "cop":
		return false
	var walking := _walking_custody()
	var car := _car_near()
	if walking.is_empty() or car == null:
		return false
	if Net.active:
		Net.claim(car)
	var names: Array = []
	for e in walking:
		names.append(_custody_name(e))
		if e.npc:
			e.npc.seat_in(car)
		else:
			Net.seat(e.peer, car.net_key)
	Sfx.play("door", car.global_position, -2.0, 1.0, 4.0)
	Game.say("%s in the back. Drive to the booking bay at the station (follow the blue beam)." % _cap(" and ".join(names)))
	return true


# ---------------------------------------------------------------- Rusty's Auto (selling stolen cars)

## What Rusty pays for this car (0: he won't take it). Stolen cars only, and
## only a small part of what it's worth; less the more banged up it is.
func chop_price(v: Node3D) -> int:
	if v == null or not v.has_meta("stolen") or v.has_method("is_plane") or v.has_method("is_tank"):
		return 0
	var base := 500 if v.get("police") else ((3600 if v.get("style") == 2 else 1400) if v.get("sports") else 350)
	var hp: float = clampf(float(v.get("health")) / 100.0, 0.3, 1.0)
	return int(roundf(base * hp / 10.0)) * 10


## In a car at Rusty's: the hint line.
func vehicle_hint() -> String:
	var p := Game.player
	if started and p != null and p.vehicle != null and estate.garage_at() >= 0:
		return "Your garage: 1 to 5 (menu on the left)"
	if not started or p == null or p.vehicle == null or not Game.city.in_chop(p.vehicle.global_position):
		return ""
	if Net.my_team == "cop":
		return "Rusty's Auto Repair. Rusty gives you a nervous smile."
	var price := chop_price(p.vehicle)
	if price <= 0:
		return "Rusty only buys stolen cars. This one's clean."
	if absf(p.vehicle.speed) > 1.0:
		return "Rusty's Auto: stop the car to sell it"
	return "E  sell this stolen car to Rusty for $%d" % price


## E in a car at Rusty's: sell it. The car is gone, you're on foot with the cash.
func vehicle_interact() -> bool:
	var p := Game.player
	if vehicle_hint().begins_with("E  ") == false:
		return false
	var v: Node3D = p.vehicle
	var price := chop_price(v)
	p.exit_vehicle()
	if Net.active:
		Net.remove_vehicle(v)
	v.queue_free()
	Sfx.play("clang", p.global_position, -4.0, 0.8, 8.0)
	Game.add_money(price, "Rusty took the car off your hands")
	Game.say("\"Pleasure doing business. I never saw you.\"")
	return true


## A robber is getting into v: is that a theft?
func entering(v: Node3D) -> void:
	if Net.my_team != "robber":
		return
	var drv = v.ai_drv() if v.has_method("ai_drv") else v.get("driver")   # (someone else's traffic, online)
	if drv == "ai" and police_see(v.global_position):
		seen("Carjacking", v.global_position)
	var me := Net.my_id()
	var mine: bool = v.get_meta("owner", -1) == me or v.get_meta("taken", -1) == me
	var plane := v.has_method("is_plane") and not v.has_method("is_jet")
	if drv == "ai" or drv == "police":
		v.set_meta("stolen", true)     # carjacked (car.gd reports it)
	if v.has_meta("price"):
		sold(v)
		v.set_meta("stolen", true)
		Game.crime(1.0, "You took it without paying!", "%s stolen from %s" % [v.kind_name(), "the airfield" if plane else "Cubeburg Motors"], v.global_position)
	elif not mine and v.get("driver") == "none" and not v.has_method("is_jet") and not v.has_method("is_tank"):
		v.set_meta("stolen", true)
		if v.get("police"):
			if not v.deployed:
				Game.crime(1.2, "Stole a police car")
		else:
			Game.crime(0.6, "Plane theft" if plane else "Car theft", "Stolen %s" % v.kind_name().to_lower(), v.global_position)
	v.set_meta("taken", me)


## No longer for sale (bought, stolen, or someone else drove off in it).
func sold(v: Node3D) -> void:
	if v.has_meta("price"):
		v.remove_meta("price")
	var tag := v.get_node_or_null("PriceTag")
	if tag:
		tag.queue_free()


func _buy_vehicle(v: Node3D) -> void:
	var price: int = v.get_meta("price")
	if Game.money < price:
		Game.say("You can't afford it: $%s. You could always just take it (F)." % Game.hud._commas(price))
		return
	Game.money -= price
	sold(v)
	v.set_meta("owner", Net.my_id())
	Sfx.play_ui("cash")
	Game.say("You bought the %s. It's yours, until the police take it." % v.kind_name())


## Arrested: everything bought or taken goes back.
func forget_vehicles() -> void:
	var me := Net.my_id()
	for v in get_tree().get_nodes_in_group("vehicle"):
		for k in ["owner", "taken"]:
			if v.get_meta(k, -1) == me:
				v.remove_meta(k)


# ---------------------------------------------------------------- locked cars

## A parked car nobody let us have: it has to be picked open first.
func _locked(v: Node3D) -> bool:
	if v == null or not v.has_method("is_car") or v.wrecked or Net.my_team != "robber":
		return false
	if v.driver != "none":
		return false    # somebody's driving it: that's a carjacking, not a lock
	if v.police and v.deployed:
		return false    # left with the doors open
	var me := Net.my_id()
	return not (v.get_meta("owner", -1) == me or v.get_meta("taken", -1) == me or v.has_meta("unlocked"))


## F was pressed next to v (or anywhere while picking). Returns true if
## the lock took it.
func try_steal(v: Node3D) -> bool:
	if not started or Net.my_team != "robber":
		return false
	if not pick.is_empty():
		_pick_press()
		return true
	if not _locked(v):
		return false
	var good := Game.lockpick
	var fancy: bool = v.sports
	var hyper: bool = fancy and v.style == 2     # the best lock of all
	pick = {"car": v, "hits": 0, "need": (2 if good else 3) + (1 if good and fancy else (2 if fancy else 0)) + (1 if hyper else 0), "pos": 0.0, "dir": 1.0,
		"speed": 0.95 if fancy else 0.75, "zone": randf_range(0.3, 0.85),
		"width": (0.2 if good else 0.13) * (0.6 if hyper else (0.7 if fancy else 1.0)), "look_t": 0.0, "spotted": false, "alarm": false, "fancy": fancy}
	if fancy:
		Game.say("A %s: a serious lock, and one slip sets off the alarm. Press F each time the pin is in the green (%d times)." % [v.kind_name(), pick.need])
	else:
		Game.say("It's locked. Press F each time the pin is in the green (%d times)." % pick.need)
	return true


func _picking(delta: float) -> void:
	if pick.is_empty():
		return
	var v: Node3D = pick.car
	var p := Game.player
	if not is_instance_valid(v) or v.wrecked or v.driver != "none" or p.dead or p.in_car() or p.hands_up \
			or v.global_position.distance_to(p.global_position) > 4.5:
		_pick_end()
		return
	pick.pos += pick.dir * pick.speed * delta
	if pick.pos > 1.0:
		pick.pos = 1.0
		pick.dir = -1.0
	elif pick.pos < 0.0:
		pick.pos = 0.0
		pick.dir = 1.0
	pick.look_t -= delta
	if pick.look_t <= 0.0 and not pick.spotted:
		pick.look_t = 0.5
		if police_see(v.global_position):
			pick.spotted = true
			seen("Car theft in progress", v.global_position)
	Game.hud.set_lockpick(pick.pos, pick.zone, pick.width, pick.hits, pick.need)


func _pick_press() -> void:
	var v: Node3D = pick.car
	if absf(pick.pos - pick.zone) <= pick.width * 0.5:
		pick.hits += 1
		Sfx.play("pick", v.global_position + Vector3.UP, 0.0, 1.0 + pick.hits * 0.1, 4.0)
		if pick.hits >= pick.need:
			v.set_meta("unlocked", true)
			_pick_end()
			Game.player.enter_vehicle(v)
			return
		pick.zone = randf_range(0.12, 0.88)
		pick.speed *= 1.35 if pick.fancy else 1.3
		return
	Sfx.play("click", v.global_position + Vector3.UP, -2.0, 0.6, 4.0)
	if not pick.alarm and (pick.fancy or randf() < (0.2 if Game.lockpick else 0.35)):
		pick.alarm = true
		var spot := Node3D.new()
		v.add_child(spot)
		spot.position = Vector3.UP
		Sfx.loop(spot, "car_alarm", 3.0 if pick.fancy else -1.0, 9.0)
		get_tree().create_timer(18.0 if pick.fancy else 12.0).timeout.connect(spot.queue_free)
		if pick.fancy:
			Game.crime(1.6, "The pick slipped: the %s's alarm is screaming!" % v.kind_name(), "Alarm on a %s" % v.kind_name().to_lower(), v.global_position)
		else:
			Game.crime(1.0, "The pick slipped and the car alarm went off!", "Car alarm going off", v.global_position)
	else:
		Game.say("The pick slipped")


func _pick_end() -> void:
	pick = {}
	Game.hud.set_lockpick(-1.0, 0.0, 0.0, 0, 0)


# ---------------------------------------------------------------- the police are watching

## Can a police officer (on foot, in a patrol car, or a cop player) see pos?
func police_see(pos: Vector3) -> bool:
	var eye := pos + Vector3.UP * 1.2
	# At night they see a lot less far (a street lamp right there helps them)
	var k := 1.0 - 0.45 * Game.darkness
	for c in get_tree().get_nodes_in_group("cop"):
		if not c.dead and c.global_position.distance_to(pos) < 45.0 * k and _clear(c.global_position + Vector3.UP * 1.6, eye):
			return true
	for v in get_tree().get_nodes_in_group("police_car"):
		if v.wrecked or not (v.driver == "ai" or v.driver == "police"):
			continue
		if v.global_position.distance_to(pos) < 50.0 * k and _clear(v.global_position + Vector3.UP * 1.6, eye):
			return true
	for id in Net.puppets:
		var pup = Net.puppets[id]
		if is_instance_valid(pup) and pup.team == "cop" and not pup.dead and pup.global_position.distance_to(pos) < 45.0 \
				and _clear(pup.global_position + Vector3.UP * 1.6, eye):
			return true
	return false


## Driving a stolen car while nobody is looking for us: police who get a good
## look at it (within 30 m, in plain sight, for 3 seconds) run the plate and
## come after us. Speeding past or ducking out of sight before they finish
## doesn't give them the time; the check runs down again once they lose us.
func _plates(delta: float) -> void:
	var v = Game.player.vehicle
	var hot: bool = v != null and is_instance_valid(v) and v.has_method("is_car") and not v.wrecked \
		and v.get_meta("stolen", false) and Game.stars() == 0
	_scan_check_t -= delta
	if hot and _scan_check_t <= 0.0:
		_scan_check_t = 0.2
		_scan_seen = _scanned_by(v)
	var looking: bool = hot and _scan_seen
	if looking:
		scan += delta
	else:
		scan = maxf(0.0, scan - delta * 1.5) if hot else 0.0
	if scan >= SCAN_TIME:
		scan = 0.0
		Game.crime(1.0, "Plate check: the car is stolen! The police are after you", "Stolen %s spotted" % v.kind_name().to_lower(), v.global_position)
	if scan > 0.0:
		Game.hud.set_progress(scan / SCAN_TIME, "The police are checking your plate..." if looking else "Out of sight...")
	elif _scan_shown:
		Game.hud.set_progress(-1.0, "")
	_scan_shown = scan > 0.0


## Can any police officer read v's plate from where they are?
func _scanned_by(v: Node3D) -> bool:
	var pos := v.global_position
	var eye := pos + Vector3.UP * 0.9
	for c in get_tree().get_nodes_in_group("cop"):
		if not c.dead and c.global_position.distance_to(pos) < SCAN_RANGE and _clear(c.global_position + Vector3.UP * 1.6, eye):
			return true
	for pc in get_tree().get_nodes_in_group("police_car"):
		if pc == v or pc.wrecked or not (pc.driver == "ai" or pc.driver == "police"):
			continue
		if pc.global_position.distance_to(pos) < SCAN_RANGE and _clear(pc.global_position + Vector3.UP * 1.6, eye):
			return true
	for id in Net.puppets:
		var pup = Net.puppets[id]
		if is_instance_valid(pup) and pup.team == "cop" and not pup.dead and pup.global_position.distance_to(pos) < SCAN_RANGE \
				and _clear(pup.global_position + Vector3.UP * 1.6, eye):
			return true
	return false


func _clear(a: Vector3, b: Vector3) -> bool:
	return Game.ray(a, b, [], Game.L_WORLD).is_empty()


## A cop saw us stealing: they come to arrest us.
func seen(what: String, pos: Vector3) -> void:
	Game.crime(1.0, "A cop saw that! They're coming to arrest you", what, pos)


# ---------------------------------------------------------------- the air base

func _base(delta: float) -> void:
	var pos := Game.player_body().global_position
	_base_warn_t -= delta
	var inside: bool = Game.city.in_base(pos) and pos.y < 80.0
	if Net.my_team == "cop":
		if inside and _base_warn_t <= 0.0:
			_base_warn_t = 90.0
			Game.say("SOLDIER: Officer. Go ahead.")
		return
	if inside:
		if _base_t == 0.0:
			Game.say("SOLDIER: Halt! This is a restricted area. Leave now or we open fire!")
		_base_t += delta
		if _base_t > 4.0 and not _base_called:
			_base_called = true
			Game.crime(0.5, "The soldiers open fire!", "Intruder at the air base", pos)
	else:
		_base_t = 0.0
		_base_called = false
		var gate := Vector3(Game.city.GATE_X, 0, Game.city.BASE_Z)
		if pos.distance_to(gate) < 28.0 and _base_warn_t <= 0.0 and Game.player.in_car() == null:
			_base_warn_t = 30.0
			Game.say("SOLDIER: Military base. Turn around, civilian.")


## Do the soldiers shoot at us?
func base_hostile() -> bool:
	if Net.my_team != "robber" or not started:
		return false
	var p := Game.player
	if p.hands_up or p.cuffed or p.seat or p.jailed:
		return false     # given up or in custody: the soldiers hold their fire
	var v = p.vehicle
	if v and (v.has_method("is_jet") or v.has_method("is_tank")):
		return true
	return _base_t > 4.0 or Game.now() < soldiers_angry_until


## A soldier got hurt by us.
func soldier_hurt() -> void:
	if Net.my_team == "robber":
		soldiers_angry_until = Game.now() + 30.0


# ---------------------------------------------------------------- menus (keys 1 to 5)

## Menu text for the panel on the left of the screen ("" = none).
func panel() -> String:
	if not started:
		return ""
	if in_gun_shop():
		return shop_menu()
	var q: String = police.panel()
	if q != "":
		return q
	var j: String = jail.panel()
	if j != "":
		return j
	return estate.panel()


## Number key i (0-based). Returns true if a menu used it.
func menu_key(i: int) -> bool:
	if not started:
		return false
	if in_gun_shop():
		shop_key(i)
		return true
	return police.key(i) or jail.key(i) or estate.key(i)


# ---------------------------------------------------------------- the gun shop

func in_gun_shop() -> bool:
	for s in get_tree().get_nodes_in_group("store"):
		if s.guns and s.player_in:
			return true
	return false


## The price list shown while you are in Cubeburg Arms.
func shop_menu() -> String:
	var lines: Array = ["CUBEBURG ARMS", ""]
	var cop := Net.my_team == "cop"
	for k in Weapons.SHOP.size():
		var it: Array = Weapons.SHOP[k]
		var nm: String = Weapons.STATS[it[0]].name
		if cop:
			lines.append("%d  %s   (police issue only)" % [k + 1, nm])
		elif _has_weapon(it[0]):
			lines.append("%d  %s ammo, %d rounds   $%s" % [k + 1, nm, it[4], Game.hud._commas(it[3])])
		else:
			lines.append("%d  %s   $%s" % [k + 1, nm, Game.hud._commas(it[1])])
	lines.append("4  Body armour   $%d%s" % [Weapons.ARMOUR_PRICE, "   (you have it)" if Game.armour >= 99.0 else ""])
	if cop:
		lines.append("5  Lock pick   (not for officers)")
	else:
		lines.append("5  Lock pick   $%d%s" % [Weapons.LOCKPICK_PRICE, "   (you have one)" if Game.lockpick else ""])
	lines.append("")
	lines.append("Your cash: $%s" % Game.hud._commas(Game.money))
	return "\n".join(lines)


func _has_weapon(id: String) -> bool:
	for w in Game.player.weapons:
		if w.id == id:
			return true
	return false


## Number key i (0-based) pressed in the gun shop.
func shop_key(i: int) -> void:
	var cop := Net.my_team == "cop"
	var price := 0
	var what := ""
	if i < Weapons.SHOP.size():
		if cop:
			Game.say("Officers carry their police issue guns")
			return
		var it: Array = Weapons.SHOP[i]
		var has := _has_weapon(it[0])
		price = it[3] if has else it[1]
		if not _pay(price):
			return
		Game.player.add_weapon(it[0], it[4] if has else it[2])
		what = ("%s ammo" if has else "a %s") % Weapons.STATS[it[0]].name
	elif i == 3:
		if Game.armour >= 99.0:
			Game.say("Your armour is as good as new")
			return
		if not _pay(Weapons.ARMOUR_PRICE):
			return
		Game.armour = 100.0
		what = "body armour"
	elif i == 4:
		if cop or Game.lockpick:
			return
		if not _pay(Weapons.LOCKPICK_PRICE):
			return
		Game.lockpick = true
		what = "a lock pick: houses open faster and quieter"
	Sfx.play_ui("cash")
	Game.say("Bought %s" % what)


func _pay(price: int) -> bool:
	if Game.money < price:
		Game.say("Not enough cash: that's $%s" % Game.hud._commas(price))
		Sfx.play_ui("click")
		return false
	Game.money -= price
	return true


# ---------------------------------------------------------------- houses

func _house_near() -> int:
	if Net.my_team != "robber":
		return -1
	var pp := Game.player.global_position
	var hs: Array = Game.city.houses
	for i in hs.size():
		var d: Vector3 = hs[i].door + hs[i].out * 0.8
		if absf(pp.x - d.x) < 1.1 and absf(pp.z - d.z) < 1.0 and absf(pp.y - d.y) < 1.5:
			return i
	return -1


func _burgled(i: int) -> void:
	var h: Dictionary = Game.city.houses[i]
	_house_cd[i] = Game.now() + 600.0
	var loot := randi_range(80, 420)
	Game.add_money(loot, "from the house")
	Sfx.play_ui("cash")
	var alarm_chance := 0.15 if Game.lockpick else 0.45
	if randf() < alarm_chance:
		var spot := Node3D.new()
		Game.world.add_child(spot)
		spot.global_position = h.door + Vector3.UP * 3.0
		Sfx.loop(spot, "alarm", -3.0, 7.0)
		get_tree().create_timer(14.0).timeout.connect(spot.queue_free)
		Game.crime(1.2, "The burglar alarm went off!", "Burglary, alarm ringing", h.door)
	elif randf() < 0.2:
		Game.crime(0.8, "A neighbour saw you", "Burglary reported by a neighbour", h.door)


# ---------------------------------------------------------------- the police radio

## Robber side: a crime the police hear about. Each kind goes out at most
## every 12 seconds (a gunfight is one call, not fifty).
func report(call: String, pos: Vector3) -> void:
	if Net.my_team != "robber" or not started:
		return
	if Game.now() - float(_report_t.get(call, -100.0)) < 12.0:
		return
	_report_t[call] = Game.now()
	Net.incident(call, pos)


## Cop side: a call came in.
func dispatch(text: String, pos: Vector3, who := "", peer := 0, follow: Node3D = null) -> void:
	if Net.my_team != "cop":
		return
	var place: String = Game.city.place_name(pos)
	if dispatch_hook.is_valid():
		dispatch_hook.call()
	Sfx.play_ui("radio", -2.0)
	# peer > 0: a real player did it, not one of the city's AI crooks. Say so loud.
	var real := peer > 0
	if real:
		Game.say("RADIO: REAL PLAYER %s is committing a crime! %s, %s" % [who.to_upper(), text, place])
		if Game.hud:
			Game.hud.flash_alert("REAL PLAYER: %s\n%s" % [who, text])
	else:
		Game.say("RADIO: %s, %s%s" % [text, place, (". Suspect: " + who + " (AI)") if who != "" else ""])
	for inc in incidents:
		if inc.pos.distance_to(pos) < 45.0 and inc.peer == peer:
			inc.text = text
			inc.place = place
			inc.pos = pos
			inc.t = Game.now()
			return
	var inc := {"text": text, "place": place, "pos": pos, "t": Game.now(), "peer": peer, "who": who, "follow": follow, "real": real}
	# Real players get a purple beam, AI crooks a red one
	var red := Color(0.75, 0.3, 1.0) if real else Color(1.0, 0.25, 0.2)
	inc.beam = _beam(red)
	inc.label = Label3D.new()
	inc.label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	inc.label.no_depth_test = true
	inc.label.fixed_size = true
	inc.label.pixel_size = 0.0011
	inc.label.font_size = 30
	inc.label.outline_size = 9
	inc.label.modulate = Color(0.85, 0.6, 1.0) if real else Color(1, 0.55, 0.5)
	Game.world.add_child(inc.label)
	inc.marker = Game.box(Vector3(14, 1, 14), Vector3.ZERO, red, Game.world, true)
	inc.marker.layers = MAP_LAYER
	incidents.append(inc)
	while incidents.size() > 3:
		_drop(incidents[0])


func _beam(c: Color) -> Node3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.2, 220, 1.2)
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(c.r, c.g, c.b, 0.35)
	m.no_depth_test = false
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Game.world.add_child(mi)
	return mi


func _drop(inc: Dictionary) -> void:
	for k in ["beam", "label", "marker"]:
		if is_instance_valid(inc[k]):
			inc[k].queue_free()
	incidents.erase(inc)


func _update_incidents() -> void:
	var me := Game.player_body().global_position
	for inc in incidents.duplicate():
		var f = inc.follow
		if f != null:
			if not is_instance_valid(f) or f.dead or f.state in ["cuffed", "seated"]:
				_drop(inc)
				continue
			inc.pos = f.global_position
		var d: float = Vector2(me.x - inc.pos.x, me.z - inc.pos.z).length()
		if Game.now() - inc.t > 100.0 or (d < 15.0 and f == null):
			_drop(inc)
			continue
		inc.beam.global_position = inc.pos + Vector3.UP * 110.0
		inc.label.global_position = inc.pos + Vector3.UP * 4.0
		if inc.get("real", false):
			inc.label.text = "PLAYER %s\n%s\n%d m" % [str(inc.who).to_upper(), inc.text.to_upper(), int(d)]
		else:
			inc.label.text = "%s\n%d m" % [inc.text.to_upper(), int(d)]
		inc.marker.global_position = Vector3(inc.pos.x, 60.0, inc.pos.z)


## For the HUD: the newest call and how far away it is.
func dispatch_line() -> String:
	if incidents.is_empty():
		return ""
	var inc: Dictionary = incidents[incidents.size() - 1]
	var me := Game.player_body().global_position
	var d := Vector2(me.x - inc.pos.x, me.z - inc.pos.z).length()
	if inc.get("real", false):
		return "RADIO   REAL PLAYER %s:  %s   %s   %d m" % [str(inc.who).to_upper(), inc.text, inc.place, int(d)]
	return "RADIO   %s   %s   %d m" % [inc.text, inc.place, int(d)]


# ---------------------------------------------------------------- arrests (cop side)

## The robber (player or AI) standing right in front of us, if any.
func _cuff_target():
	var p := Game.player
	var best = null
	var bd := 2.8
	for id in Net.puppets:
		var pup = Net.puppets[id]
		if not is_instance_valid(pup) or pup.team != "robber" or pup.dead or pup.cuffed or pup.vkey != "":
			continue
		var d: float = pup.global_position.distance_to(p.global_position)
		if d < bd:
			bd = d
			best = pup
	for n in get_tree().get_nodes_in_group("suspect"):
		if n.dead or n.state in ["cuffed", "seated"]:
			continue
		var d: float = n.global_position.distance_to(p.global_position)
		if d < bd:
			bd = d
			best = n
	return best


func _cuffable(t) -> bool:
	if t.is_in_group("suspect"):
		return not t.dead and (t.state == "surrender" or t.health <= 25.0)
	return not t.dead and not t.cuffed and (t.hands_up or t.health <= 30.0)


func _who(t) -> String:
	return "the suspect" if t.is_in_group("suspect") else t.player_name


func _cuff(t) -> void:
	Sfx.play("cuffs", t.global_position + Vector3.UP, 0.0, 1.0, 5.0)
	if t.is_in_group("suspect"):
		t.cuff(Game.player)
		custody.append({"peer": 0, "npc": t, "t": Game.now()})
	else:
		Net.cuff(t.peer, true)
		custody.append({"peer": t.peer, "npc": null, "t": Game.now()})
	Game.say("%s is in handcuffs. Get them into a car (F) and to the booking bay." % _cap(_who(t)))


## People we cuffed who are still on foot.
func _walking_custody() -> Array:
	var r: Array = []
	var pp := Game.player.global_position
	for e in custody:
		var n: Node3D = e.npc if e.npc else Net.puppets.get(e.peer)
		if n == null or not is_instance_valid(n) or n.global_position.distance_to(pp) > 9.0:
			continue
		if e.npc and e.npc.state == "cuffed":
			r.append(e)
		elif not e.npc and n.cuffed and not n.passenger:
			r.append(e)
	return r


static func _cap(s: String) -> String:
	return s.substr(0, 1).to_upper() + s.substr(1)


func _custody_name(e: Dictionary) -> String:
	if e.npc:
		return "the suspect"
	var pup = Net.puppets.get(e.peer)
	return pup.player_name if pup else "the suspect"


func _car_near() -> Node3D:
	var pp := Game.player.global_position
	var best: Node3D = null
	var bd := 5.5
	for v in get_tree().get_nodes_in_group("vehicle"):
		if not v.has_method("is_car") or v.wrecked or Net.occupied_by_other(v):
			continue
		var d: float = v.global_position.distance_to(pp)
		if d < bd:
			bd = d
			best = v
	return best


func _check_booking() -> void:
	var city = Game.city
	var cop_in: bool = city.in_booking(Game.player_body().global_position)
	for e in custody.duplicate():
		if e.npc:
			var n = e.npc
			if not is_instance_valid(n) or n.dead:
				custody.erase(e)
				continue
			var at: Vector3 = n.seat_car.global_position if n.state == "seated" and is_instance_valid(n.seat_car) else n.global_position
			if cop_in and city.in_booking(at):
				custody.erase(e)
				Game.add_money(350, "Booked the suspect")
				police.earn(1, "booked a suspect")
				police.city_event(6.0)
				Game.hud.big_text("SUSPECT BOOKED", 2.5)
				jail.booked_npc(n)
				Game.say("The suspect is in the interrogation room. E here to go and make them talk.")
			continue
		var pup = Net.puppets.get(e.peer)
		if pup == null or not is_instance_valid(pup) or pup.dead or (not pup.cuffed and Game.now() - e.t > 4.0):
			custody.erase(e)
			continue
		if cop_in and pup.cuffed and city.in_booking(pup.global_position):
			custody.erase(e)
			Net.book(e.peer)
			jail.booked_player(e.peer)
			Game.say("%s is in the interrogation room. E here to go and make them talk." % pup.player_name)


## A blue beam over the booking bay while we have someone in cuffs.
func _update_book_beam() -> void:
	var want := not custody.is_empty()
	if want and _book_beam == null:
		_book_beam = _beam(Color(0.3, 0.55, 1.0))
		var r: Rect2 = Game.city.booking
		_book_beam.global_position = Vector3(r.get_center().x, 110.0, r.get_center().y)
	elif not want and _book_beam:
		_book_beam.queue_free()
		_book_beam = null


# ---------------------------------------------------------------- AI criminals

## A cop with no robber players to chase gets calls about AI criminals.
func _suspects(delta: float) -> void:
	if suspect and is_instance_valid(suspect) and not suspect.dead and suspect.state != "seated":
		return
	for id in Net.puppets:
		var pup = Net.puppets[id]
		if is_instance_valid(pup) and pup.team == "robber":
			return
	_suspect_t -= delta
	if _suspect_t > 0.0:
		return
	_suspect_t = randf_range(45.0, 75.0)
	var pos: Vector3 = Game.world._random_corner_far(110.0, 240.0)
	var n := NPC.new()
	n.role = "suspect"
	n.position = pos
	Game.world.add_child(n)
	suspect = n
	police.city_event(-5.0)
	var call: String = ["Mugging", "Shots fired", "Armed robbery", "Car break-in", "Assault"].pick_random()
	dispatch(call, pos, "a masked man", 0, n)
