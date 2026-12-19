extends Node
## The interrogation rooms behind the police station.
##
## A convict who is booked doesn't walk straight out of the prison gate any
## more: they sit in an interrogation room for up to 40 seconds first. The
## cop who brought them in can follow them in (E at the booking bay) and lean
## on them: a slap, the desk lamp in their face, loud music, or a deal once
## they are cracking. Each one wears down their will to keep quiet; the
## convict mashes SPACE to hold out. If they crack, they confess and the cop
## gets a big bonus on top of the booking money. Either way the convict is let
## out at the prison gate afterwards. Bringing them in alive pays: shooting a
## convict only pays the small busted reward.
##
## With no convict players online, booked AI suspects end up in here too.
##
## The rooms are far off the map (city.gd builds them). Room = slot % 3.
## Owned by story.gd.

const NPC = preload("res://scripts/npc.gd")

const JAIL_TIME := 40.0
const ACTIONS := [   # what the cop does, how much it wears them down, cooldown (s)
	["Slap", 7.0, 0.7],
	["Desk lamp in the face", 14.0, 4.0],
	["Loud music", 18.0, 6.0],
	["Offer a deal", 35.0, 5.0],   # only works once they're cracking
]
const DEAL_BELOW := 40.0
const NPC_BONUS := 150

# Convict side: we are the one in the chair
var jailed := false
var resist := 100.0
var left := 0.0
var cop_peer := 0
var stars_then := 0
var _send_t := 0.0
var _out_t := -1.0          # counting down to being let out

# Cop side
var cells := {}             # prisoner peer (negative ids for AI suspects) -> {name, room, stars, resist, left, npc}
var visiting = null         # the cell key we are in, or null
var _cd := [0.0, 0.0, 0.0, 0.0]
var _ai_n := 0
var _lights := {}           # room -> SpotLight3D


# ---------------------------------------------------------------- the convict in the chair

## Net._book: the cop booked us. Everything is gone; off to the chair.
func lock_up(cop: int, stars: int) -> void:
	jailed = true
	resist = 100.0
	left = JAIL_TIME
	cop_peer = cop
	stars_then = stars
	_out_t = -1.0
	var p := Game.player
	p.to_jail(Game.city.jail_seat(_room_of(Net.my_slot)))
	Game.hud.big_text("INTERROGATION", 2.5)
	Game.say("You're in the interrogation room. Mash SPACE to keep your mouth shut. In %d seconds you're out." % int(JAIL_TIME))


func _room_of(slot: int) -> int:
	return slot % 3


## The cop did something to us (Net._interrogate).
func hit(action: int) -> void:
	if not jailed or _out_t >= 0.0:
		return
	var a: Array = ACTIONS[action]
	var drop: float = a[1]
	if action == 3:
		if resist < DEAL_BELOW:
			Game.say("\"Talk now and it goes easier on you.\" ... It's tempting.")
		else:
			drop = 4.0
			Game.say("\"Talk and we'll go easy on you.\" You laugh in their face.")
	resist = maxf(0.0, resist - drop)
	fx(Game.player, action, true)
	if resist <= 0.0:
		_confess()


func _confess() -> void:
	Game.hud.big_text("YOU TALKED", 2.5)
	Game.say("You cracked and told them everything.")
	if Net.active:
		Net.confessed(cop_peer, stars_then)
		Net.say_all("%s confessed" % Net.my_name)
	_out_t = 2.5


func _prisoner(delta: float) -> void:
	if _out_t >= 0.0:
		_out_t -= delta
		Game.hud.set_progress(-1.0, "")
		if _out_t < 0.0:
			_release(false)
		return
	left -= delta
	if Input.is_action_just_pressed("jump"):
		resist = minf(100.0, resist + 3.0)
	Game.hud.set_progress(resist / 100.0, "Keep your mouth shut: mash SPACE    %d s" % ceili(left))
	_send_t -= delta
	if _send_t <= 0.0 and Net.active:
		_send_t = 0.2
		Net.jail_state(cop_peer, resist, left)
	if left <= 0.0:
		Game.say("You kept your mouth shut.")
		if Net.active:
			Net.jail_state(cop_peer, resist, 0.0)
			Net.say_all("%s didn't say a word" % Net.my_name)
		_release(true)


func _release(quiet: bool) -> void:
	jailed = false
	Game.hud.set_progress(-1.0, "")
	Game.player.out_of_jail()
	if quiet:
		Game.hud.big_text("RELEASED", 2.5)


# ---------------------------------------------------------------- the cop's side

## We booked a convict player: they are waiting in their room.
func booked_player(peer: int) -> void:
	var pup = Net.puppets.get(peer)
	cells[peer] = {"name": pup.player_name if pup else "the convict", "room": _room_of(pup.slot if pup else 0),
		"stars": pup.stars if pup else 0, "resist": 100.0, "left": JAIL_TIME, "npc": null}


## We booked an AI suspect: into a free room they go.
func booked_npc(n: Node3D) -> void:
	var used: Array = []
	for k in cells:
		used.append(cells[k].room)
	var room := 0
	while room in used and room < 2:
		room += 1
	_ai_n += 1
	var key := -_ai_n
	n.to_jail(Game.city.jail_seat(room))
	cells[key] = {"name": "the suspect", "room": room, "stars": 1, "resist": 60.0, "left": JAIL_TIME, "npc": n}


## The convict told us how it's going (Net._jail_state).
func state_from(peer: int, r: float, l: float) -> void:
	if cells.has(peer):
		cells[peer].resist = r
		cells[peer].left = l
		if l <= 0.0:
			_done(peer, false)


## The convict talked (Net._confessed).
func confession(peer: int, stars: int) -> void:
	var who: String = cells[peer].name if cells.has(peer) else "The convict"
	var bonus := 500 + stars * 250
	Game.add_money(bonus, "%s confessed" % who)
	Game.story.police.earn(1, "a confession")
	Game.story.police.city_event(2.0)
	Game.hud.big_text("CONFESSION", 2.5)
	_done(peer, true)


func _done(key, talked: bool) -> void:
	if not cells.has(key):
		return
	var c: Dictionary = cells[key]
	if c.npc and is_instance_valid(c.npc):
		c.npc.queue_free()
	if not talked:
		Game.say("%s kept quiet and was let go" % Story_cap(c.name))
	cells.erase(key)


static func Story_cap(s: String) -> String:
	return s.substr(0, 1).to_upper() + s.substr(1)


func _cop(delta: float) -> void:
	for k in _cd.size():
		_cd[k] -= delta
	for key in cells.keys():
		var c: Dictionary = cells[key]
		if c.npc:
			# AI suspects hold out on their own, a little
			if not is_instance_valid(c.npc):
				cells.erase(key)
				continue
			c.left -= delta
			c.resist = minf(60.0, c.resist + 2.0 * delta)
			if c.left <= 0.0:
				_done(key, false)
	if visiting != null and not cells.has(visiting) and Game.player.global_position.distance_to(_exit_spot()) > 30.0:
		visiting = null


## Near the booking bay with someone waiting in a room.
func _waiting() -> Variant:
	for key in cells:
		return key
	return null


func _near_bay() -> bool:
	var p := Game.player
	if p.in_car():
		return false
	var r: Rect2 = Game.city.booking
	return r.grow(2.0).has_point(Vector2(p.global_position.x, p.global_position.z))


func in_room() -> bool:
	return Game.player.global_position.distance_to(Game.city.JAIL) < 60.0


func _exit_spot() -> Vector3:
	var room: int = cells[visiting].room if visiting != null and cells.has(visiting) else _room_here()
	return Game.city.jail_room(room) + Vector3(0, 0, 3.6)


func _room_here() -> int:
	var x: float = Game.player.global_position.x - Game.city.JAIL.x
	return clampi(roundi(x / 14.0), 0, 2)


func _target(key) -> Node3D:
	if not cells.has(key):
		return null
	var c: Dictionary = cells[key]
	if c.npc:
		return c.npc if is_instance_valid(c.npc) else null
	return Net.puppets.get(key)


# ---------------------------------------------------------------- prompts and keys (both sides)

func hint() -> String:
	if jailed:
		return "In the interrogation room. Mash SPACE to hold out"
	if Net.my_team != "cop":
		return ""
	if in_room():
		var at_door := Game.player.global_position.distance_to(_exit_spot()) < 1.8
		if at_door:
			return "E  back to the station"
		if visiting != null and cells.has(visiting):
			return "Press 1 to 4 (menu on the left)     The exit is behind you"
		return "Nobody left in here. The exit is behind you"
	var key = _waiting()
	if key != null and _near_bay():
		var c: Dictionary = cells[key]
		return "E  interrogate %s (%d s left)" % [c.name, ceili(c.left)]
	return ""


func interact() -> bool:
	if Net.my_team != "cop" or jailed:
		return false
	var p := Game.player
	if in_room():
		if p.global_position.distance_to(_exit_spot()) < 1.8:
			visiting = null
			p.global_position = Game.city.station_door + Vector3(0, 0.2, 2.0)
			p.velocity = Vector3.ZERO
			Game.cam_rig.yaw = PI
			_lights_off()
			return true
		return false
	var key = _waiting()
	if key == null or not _near_bay():
		return false
	visiting = key
	var c: Dictionary = cells[key]
	p.global_position = Game.city.jail_cop(c.room)
	p.velocity = Vector3.ZERO
	Game.cam_rig.yaw = 0.0
	Game.cam_rig.pitch = -0.2
	Game.say("%s is in the chair. Make them talk before the time runs out: 1 to 4." % Story_cap(c.name))
	return true


func panel() -> String:
	if Net.my_team != "cop" or visiting == null or not cells.has(visiting) or not in_room():
		return ""
	var c: Dictionary = cells[visiting]
	var bars := int(round(c.resist / 10.0))
	var lines: Array = ["INTERROGATION", Story_cap(c.name), "",
		"Holding out  " + "█".repeat(bars) + "░".repeat(10 - bars), "Time left  %d s" % ceili(c.left), ""]
	for k in ACTIONS.size():
		var a: Array = ACTIONS[k]
		lines.append("%d  %s%s" % [k + 1, a[0], "" if _cd[k] <= 0.0 else "   ..."])
	lines.append("")
	lines.append("A deal only works once they're cracking.")
	lines.append("If they talk: $%d bonus" % (300 + int(c.stars) * 150 if not c.npc else NPC_BONUS))
	return "\n".join(lines)


## Number key k in the room. Returns true if used.
func key(k: int) -> bool:
	if Net.my_team != "cop" or visiting == null or not cells.has(visiting) or not in_room():
		return false
	if k >= ACTIONS.size() or _cd[k] > 0.0:
		return true
	var t := _target(visiting)
	if t == null or t.global_position.distance_to(Game.player.global_position) > 4.0:
		Game.say("Get closer")
		return true
	_cd[k] = ACTIONS[k][2]
	var c: Dictionary = cells[visiting]
	fx(t, k, false)
	if c.npc:
		var drop: float = ACTIONS[k][1]
		if k == 3 and c.resist >= DEAL_BELOW:
			drop = 4.0
			Game.say("The suspect laughs at your offer")
		c.resist = maxf(0.0, c.resist - drop)
		if c.resist <= 0.0:
			Game.add_money(NPC_BONUS, "The suspect confessed")
			Game.story.police.earn(1, "a confession")
			Game.hud.big_text("CONFESSION", 2.5)
			_done(visiting, true)
	else:
		Net.interrogate(visiting, k)
	return true


# ---------------------------------------------------------------- what it looks and sounds like

## Play the effect of action k on whoever is in the chair (node t).
## me: we are the one in the chair (shake our screen).
func fx(t: Node3D, k: int, me: bool) -> void:
	var at := t.global_position + Vector3.UP * 1.5
	match k:
		0:
			Sfx.play("punch", at, 3.0, 1.45, 6.0)
			var m = t.get("model")
			if m:
				var tw := create_tween()
				tw.tween_property(m, "rotation:y", m.rotation.y + 0.7, 0.06)
				tw.tween_property(m, "rotation:y", m.rotation.y, 0.35)
			if me:
				Game.cam_rig.shake(0.5)
				Game.hud.flash_damage()
		1:
			var room := _room_here()
			_lamp(room, 3.5)
			if me:
				Game.hud.flash(Color(1, 1, 0.92), 0.85)
		2:
			var spot := Node3D.new()
			Game.world.add_child(spot)
			spot.global_position = at
			Sfx.loop(spot, "boombox", 6.0, 8.0)
			get_tree().create_timer(4.0).timeout.connect(spot.queue_free)
			if me:
				Game.cam_rig.shake(0.25)
		3:
			Sfx.play("click", at, -2.0, 0.8, 4.0)


func _lamp(room: int, secs: float) -> void:
	var l: SpotLight3D = _lights.get(room)
	if l == null:
		l = SpotLight3D.new()
		l.light_energy = 9.0
		l.spot_range = 6.0
		l.spot_angle = 22.0
		l.light_color = Color(1, 1, 0.9)
		Game.world.add_child(l)
		var from: Vector3 = Game.city.jail_room(room) + Vector3(-2.4, 1.2, 0.3)
		l.look_at_from_position(from, Game.city.jail_seat(room) + Vector3.UP * 1.5)
		_lights[room] = l
	l.visible = true
	Sfx.play("click", l.global_position, -4.0, 1.3, 4.0)
	get_tree().create_timer(secs).timeout.connect(func(): if is_instance_valid(l): l.visible = false)


func _lights_off() -> void:
	for r in _lights:
		_lights[r].visible = false


func _process(delta: float) -> void:
	if Game.player == null:
		return
	if jailed:
		_prisoner(delta)
	elif Net.my_team == "cop":
		_cop(delta)
