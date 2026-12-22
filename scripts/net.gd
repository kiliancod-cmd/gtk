extends Node
## Online play for up to 6 people in two teams: up to 3 robbers and up to
## 3 cops (autoloaded as "Net").
##
## One player hosts, the others join with the host's address. Made for
## Tailscale (use the host's 100.x.y.z address), but any LAN works too.
##
## Everybody builds the same city from the same seed. Pedestrians are local to
## each player, and so is the wanted level. What is shared: the players
## themselves, the cars and planes they use, the traffic and the police (each
## player's computer drives the traffic and police around them, and everyone
## else sees copies: see "the traffic and the police" below), shots, rockets,
## explosions and every change to the buildings.
##
## Vehicles that matter to more than one player have a key. A vehicle's owner
## simulates it and sends its position; everyone else shows a copy that follows
## along. Getting into a vehicle makes you its owner.
##
## Teams come from the slot: slots 0-2 are robbers (convicts), 3-5 are cops.
## Teammates can't hurt each other.
##
## The game starts in the waiting room (phase "lobby"): players walk onto the
## red or blue side to pick a team, and the host presses Enter to start. Then
## everyone is sent to the prison gate or the police station (phase "play").
## Players who join later go straight into the city.
##
## Cops get a dispatch call for every serious crime a robber commits. A cop
## handcuffs a robber who gave up (or can barely stand), puts them in the back
## of a car and drives them to the station's booking bay. Booked or killed by
## the police, a robber loses everything; half their cash goes to the cop.
## A booked robber then sits in an interrogation room, where that cop can
## lean on them for a confession bonus (jail.gd).
##
## Also shared: who owns each property (estate.gd), and planes rolled out of
## or put away in the private hangar.

const PORT := 24565
const MAX_PLAYERS := 6
const TEAM_SIZE := 3
const VERSION := 14
const SEND_RATE := 20.0
# Robbers wear warm colours, cops are told apart by blue name tags
const SLOT_COLORS := [Color(0.92, 0.32, 0.22), Color(0.98, 0.62, 0.15), Color(0.72, 0.32, 0.88),
	Color(0.25, 0.5, 1.0), Color(0.25, 0.82, 0.95), Color(0.62, 0.72, 1.0)]
const SLOT_NAMES := ["red", "orange", "purple", "blue", "cyan", "sky blue"]
const TEAM_NAMES := {"robber": "Robbers", "cop": "Cops"}
const LOG_MAX := 30000

const RemotePlayer = preload("res://scripts/remote_player.gd")
const NPC = preload("res://scripts/npc.gd")
const AI_SEND_RANGE := 260.0     # traffic and police are sent to players this close
const HAND_OVER := 110.0         # a traffic car this close to someone else (and far from us) becomes theirs
const Weapons = preload("res://scripts/weapons.gd")

signal status(text: String)    # connection progress, for the menu
signal joined                  # the host let us in: time to load the city

var active := false
var is_host := false
var phase := "play"            # "lobby": the waiting room, before the host starts
var my_name := "Player"
var my_slot := 0
var my_team := "robber"        # chosen in the menu; online the host may put you on the other team
var team_switched := false     # the team we asked for was full
var _want_team := "robber"
var roster := {}               # peer id -> {"name": String, "slot": int}
var puppets := {}              # peer id -> RemotePlayer
var vehicles := {}             # key -> vehicle
var npcs := {}                 # key -> police officer on foot (ours and other players')
var npc_owner := {}            # key -> peer id
var _tick := 0
var world_ready := false
var applying := 0              # > 0 while applying something a peer sent (so it is not sent back)
var last_attacker := 0
var last_attack_t := -100.0
var _pending: Array[Callable] = []
var _join_log: Array = []
var _log: Array = []           # host only: every building change, for players who join later
var _send_t := 0.0
var _key_n := 0
var _wired := false


# ---------------------------------------------------------------- connecting

func host(player_name: String, team := "robber") -> String:
	var peer := ENetMultiplayerPeer.new()
	# Room for one extra, so a fifth player gets a "game is full" message instead of silence
	var err := peer.create_server(PORT, MAX_PLAYERS)
	if err != OK:
		return "Could not open port %d. Is another copy of the game already hosting?" % PORT
	_reset()
	multiplayer.multiplayer_peer = peer
	_wire()
	active = true
	is_host = true
	my_name = player_name
	my_team = team
	my_slot = 0 if team == "robber" else TEAM_SIZE
	team_switched = false
	roster = {1: {"name": player_name, "slot": my_slot}}
	phase = "lobby"
	return ""


func join(address: String, player_name: String, team := "robber") -> String:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address.strip_edges(), PORT)
	if err != OK:
		return "Could not start connecting to %s" % address
	_reset()
	multiplayer.multiplayer_peer = peer
	_wire()
	my_name = player_name
	_want_team = team
	status.emit("Connecting to %s ..." % address)
	return ""


func leave() -> void:
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_reset()


func _reset() -> void:
	active = false
	is_host = false
	phase = "play"
	roster = {}
	puppets = {}
	vehicles = {}
	world_ready = false
	applying = 0
	_pending.clear()
	_join_log = []
	_log = []
	_key_n = 0
	npcs = {}
	npc_owner = {}


func _wire() -> void:
	if _wired:
		return
	_wired = true
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_failed)
	multiplayer.server_disconnected.connect(_on_server_gone)


static func team_of_slot(s: int) -> String:
	return "cop" if s >= TEAM_SIZE else "robber"


## The team of another player (by peer id), "" if we don't know them.
func team_of(peer: int) -> String:
	if not roster.has(peer):
		return ""
	return team_of_slot(roster[peer].slot)


func same_team(peer: int) -> bool:
	return active and team_of(peer) == my_team


func my_id() -> int:
	return multiplayer.get_unique_id() if active else 1


func player_names() -> String:
	var names: Array = []
	for id in roster:
		names.append(roster[id].name)
	return ", ".join(names)


## Addresses other people can use to reach this computer. Tailscale ones first.
static func my_addresses() -> Dictionary:
	var ts: Array = []
	var lan: Array = []
	for a in IP.get_local_addresses():
		if not a.is_valid_ip_address() or ":" in a:
			continue
		var p := a.split(".")
		var o1 := int(p[0])
		var o2 := int(p[1])
		if o1 == 100 and o2 >= 64 and o2 <= 127:
			ts.append(a)
		elif o1 == 10 or (o1 == 192 and o2 == 168) or (o1 == 172 and o2 >= 16 and o2 <= 31):
			lan.append(a)
	return {"tailscale": ts, "lan": lan}


func _on_connected() -> void:
	_patient(1)
	status.emit("Connected. Waiting for the host ...")
	_hello.rpc_id(1, my_name, VERSION, _want_team)


func _on_failed() -> void:
	status.emit("Could not reach the host. Check the address, that Tailscale is on, and that the host is in the game.")
	leave()


func _on_server_gone() -> void:
	var was_in_game := world_ready
	leave()
	if was_in_game and Game.hud:
		Game.hud.big_text("THE HOST LEFT", 3.0)
		await get_tree().create_timer(3.0).timeout
		get_tree().change_scene_to_file("res://menu.tscn")
	else:
		status.emit("The host closed the connection.")


func _on_peer_connected(id: int) -> void:
	# The new player says hello first; the host answers. (Other players only
	# have a connection to the host, not to each other.)
	if is_host:
		_patient(id)


## Building the city takes a while on a slow computer, and the game cannot
## answer the network meanwhile. ENet normally gives up on a silent peer after
## about 5 s, which dropped players right after they joined: wait up to 40 s.
## (Someone who quits properly still disconnects at once.)
func _patient(id: int) -> void:
	var mp := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if mp == null:
		return
	var pp := mp.get_peer(id)
	if pp:
		pp.set_timeout(64, 40000, 60000)


func _on_peer_disconnected(id: int) -> void:
	print("[net] peer %d disconnected" % id)
	if roster.has(id):
		Game.say("%s left" % roster[id].name)
	roster.erase(id)
	if puppets.has(id):
		if is_instance_valid(puppets[id]):
			puppets[id].queue_free()
		puppets.erase(id)
	if Game.story:
		Game.story.estate.free_owner(id)
	# Their vehicles stay where they are and go back to the host (who keeps
	# driving their traffic and police)
	for key in vehicles:
		var v = vehicles[key]
		if is_instance_valid(v) and v.net_owner == id:
			v.net_owner = 1
			if is_host:
				if v.has_method("net_take_over"):
					var ai: bool = v.net_ai_drv != ""
					v.net_take_over(v.speed)
					if ai:
						v.set_meta("ai_shared", true)
						_watch(v)
				else:
					v.net_set_puppet(false)
	# Their police officers go with them
	for key in npc_owner.keys():
		if npc_owner[key] == id:
			var n = npcs.get(key)
			if is_instance_valid(n):
				n.queue_free()
			npcs.erase(key)
			npc_owner.erase(key)
	if is_host:
		_roster.rpc(roster)


@rpc("any_peer", "call_remote", "reliable")
func _hello(player_name: String, version: int, team: String) -> void:
	if not is_host:
		return
	var id := multiplayer.get_remote_sender_id()
	print("[host] %s is joining (%d players in the game)" % [player_name, roster.size()])
	if version != VERSION:
		_rejected.rpc_id(id, "The host has a different version of the game. Both of you need the latest version.")
		_kick_later(id)
		return
	var used: Array = []
	for pid in roster:
		used.append(roster[pid].slot)
	# A free place in the team they asked for, else in the other team
	var slot := -1
	var first := 0 if team != "cop" else TEAM_SIZE
	for k in MAX_PLAYERS:
		var s := (first + k) % MAX_PLAYERS
		if not (s in used):
			slot = s
			break
	if slot < 0:
		_rejected.rpc_id(id, "The game is full (3 robbers and 3 cops).")
		_kick_later(id)
		return
	var n := player_name.strip_edges().substr(0, 16)
	if n == "":
		n = "Player %d" % (slot + 1)
	roster[id] = {"name": n, "slot": slot}
	_welcome.rpc_id(id, slot, roster, _log, phase)
	_roster.rpc(roster)
	Game.say("%s joined" % n)


func _kick_later(id: int) -> void:
	await get_tree().create_timer(1.0).timeout
	if multiplayer.multiplayer_peer and is_host:
		multiplayer.multiplayer_peer.disconnect_peer(id)


@rpc("authority", "call_remote", "reliable")
func _rejected(reason: String) -> void:
	print("[net] rejected: ", reason)
	status.emit(reason)
	leave()


@rpc("authority", "call_remote", "reliable")
func _welcome(slot: int, r: Dictionary, log: Array, ph: String) -> void:
	phase = ph
	my_slot = slot
	my_team = team_of_slot(slot)
	team_switched = my_team != _want_team
	roster = r
	_join_log = log
	active = true
	joined.emit()


@rpc("authority", "call_remote", "reliable")
func _roster(r: Dictionary) -> void:
	roster = r
	_apply_roster()


func _apply_roster() -> void:
	for id in puppets:
		if roster.has(id) and is_instance_valid(puppets[id]):
			puppets[id].set_info(roster[id].name, roster[id].slot)
	var me := my_id()
	if roster.has(me) and roster[me].slot != my_slot:
		# The host moved us to the other team (in the waiting room)
		my_slot = roster[me].slot
		my_team = team_of_slot(my_slot)
		if Game.player:
			Game.player.change_team()
		Game.say("You're with the %s now" % TEAM_NAMES[my_team].to_lower())


# ---------------------------------------------------------------- waiting room

## Ask the host for a place in the other team (only in the waiting room).
func ask_team(team: String) -> void:
	if not active or phase != "lobby":
		return
	if is_host:
		_team_request(1, team)
	else:
		_ask_team_rpc.rpc_id(1, team)


@rpc("any_peer", "call_remote", "reliable")
func _ask_team_rpc(team: String) -> void:
	if is_host:
		_team_request(multiplayer.get_remote_sender_id(), team)


func _team_request(id: int, team: String) -> void:
	if phase != "lobby" or not roster.has(id) or team_of(id) == team:
		return
	var used: Array = []
	for pid in roster:
		used.append(roster[pid].slot)
	var first := 0 if team == "robber" else TEAM_SIZE
	for s in range(first, first + TEAM_SIZE):
		if not (s in used):
			roster[id].slot = s
			_apply_roster()
			_roster.rpc(roster)
			say_all("%s joined the %s" % [roster[id].name, TEAM_NAMES[team].to_lower()])
			return
	var full := "The %s are full (3 at most)" % TEAM_NAMES[team].to_lower()
	if id == 1:
		Game.say(full)
	else:
		_feed.rpc_id(id, full)


## The host starts the game: everybody leaves the waiting room.
func start_game() -> void:
	if not is_host or phase != "lobby":
		return
	phase = "play"
	_start.rpc()
	if Game.story:
		Game.story.begin()


@rpc("authority", "call_remote", "reliable")
func _start() -> void:
	phase = "play"
	if world_ready and Game.story:
		Game.story.begin()


@rpc("any_peer", "call_remote", "reliable")
func _feed(text: String) -> void:
	Game.say(text)


func say_all(text: String) -> void:
	print("[feed] ", text)
	Game.say(text)
	if active:
		_feed.rpc(text)


# ---------------------------------------------------------------- world

## Called by main once the city exists.
func world_built() -> void:
	if not active:
		return
	world_ready = true
	applying += 1
	for e in _join_log:
		_apply_voxel(e)
	applying -= 1
	_join_log = []
	for c in _pending:
		c.call()
	_pending.clear()
	_ready_to_play.rpc()
	for a in OS.get_cmdline_user_args():
		if a == "nettest" or a.begins_with("nettest="):
			# (nettest=ride runs tests/ride_test.gd instead)
			var t := Node.new()
			t.set_script(load("res://tests/%s_test.gd" % (a.substr(8) if "=" in a else "net")))
			Game.world.add_child(t)


@rpc("any_peer", "call_remote", "reliable")
func _ready_to_play() -> void:
	# Someone new is in the city: tell them about the vehicles we have
	if not world_ready:
		_pending.append(_ready_to_play.bind())
		return
	var id := multiplayer.get_remote_sender_id()
	if is_host and Game.sky:
		_sky.rpc_id(id, Game.clock, Game.sky.rain_target, Game.wet)
	if Game.story:
		for i in Game.story.estate.owned_by_me():
			_estate.rpc_id(id, i, my_name)
	for key in vehicles:
		var v = vehicles[key]
		if not is_instance_valid(v) or v.net_owner != my_id():
			continue
		if v.net_claimed or v.wrecked:
			_claim.rpc_id(id, key, my_id(), kind_of(v), paint_of(v), v.global_transform, v.health)
		if v.wrecked:
			_wreck.rpc_id(id, key)
	for key in npcs:
		var n = npcs[key]
		if is_instance_valid(n) and npc_owner.get(key) == my_id() and not n.dead:
			_npc_new.rpc_id(id, key, my_id(), n.global_position, n.model.rotation.y)


func register(v: Node3D, key: String) -> void:
	v.net_key = key
	v.net_owner = 1
	vehicles[key] = v


static func kind_of(v: Node) -> String:
	if v.has_method("is_tank"):
		return "tank"
	if v.has_method("is_jet"):
		return "jet"
	if v.has_method("is_heli"):
		return "heli"
	if v.has_method("is_plane"):
		return ("plane:%d" % v.ptype) if v.ptype >= 0 else "plane"
	if v.police:
		return "police:%d" % v.style
	return ("sports:%d" if v.sports else "car:%d") % v.style


static func paint_of(v: Node) -> Color:
	return v.paint if v.get("paint") != null else Color.WHITE


## Should this peer apply damage to n? Vehicles other players own are handled by their owner.
func owns(n: Node) -> bool:
	if not active:
		return true
	var o = n.get("net_owner")
	if o == null or o == 0:
		return true
	return o == my_id()


func caused_by_me(src: Node) -> bool:
	var p := Game.player
	return p != null and (src == p or (p.vehicle != null and src == p.vehicle))


## The other player driving v (null if nobody else is).
func driver_of(v: Node) -> Node:
	return _in_seat(v, "")


## The other player riding along in v's passenger seat (null if it's free).
func rider_of(v: Node) -> Node:
	return _in_seat(v, "r:")


func _in_seat(v: Node, prefix: String) -> Node:
	if not active or v == null or not is_instance_valid(v) or v.net_key == "":
		return null
	for id in puppets:
		var pup = puppets[id]
		if is_instance_valid(pup) and not pup.dead and pup.vkey == prefix + v.net_key:
			return pup
	return null


func occupied_by_other(v: Node) -> bool:
	if not active or v.net_key == "":
		return false
	for id in puppets:
		if is_instance_valid(puppets[id]) and puppets[id].vkey == v.net_key:
			return true
	return false


# ---------------------------------------------------------------- sending state

func _physics_process(delta: float) -> void:
	if not active or not world_ready or Game.player == null or not is_instance_valid(Game.player):
		return
	_send_t -= delta
	if _send_t > 0.0:
		return
	_send_t = 1.0 / SEND_RATE
	var p := Game.player
	var vkey := ""
	if p.vehicle and is_instance_valid(p.vehicle):
		vkey = p.vehicle.net_key
	if p.seat and is_instance_valid(p.seat):
		vkey = "p:" + p.seat.net_key     # in the back seat (not driving it)
	if p.ride and is_instance_valid(p.ride):
		vkey = "r:" + p.ride.net_key     # riding along in the passenger seat
	# Flags: aiming, dead, parachute, wanted stars (3 bits), which weapon (3 bits),
	# hands up, handcuffed, sitting or lying down (the seat is found from the position)
	var flags: int = (1 if p.aiming else 0) | (2 if p.dead else 0) | (4 if p.parachute else 0) \
		| (Game.stars() << 3) | (maxi(Weapons.ALL.find(p.weapon().id), 0) << 6) \
		| (512 if p.hands_up else 0) | (1024 if p.cuffed else 0) | (2048 if not p.rest.is_empty() else 0)
	_pstate.rpc(p.global_position, p.model.rotation.y, Vector2(p.velocity.x, p.velocity.z).length(), flags, vkey, p.health)
	_tick += 1
	if _tick % 10 == 0 and phase != "lobby":
		_share_new()
	var half := _tick % 2 == 0
	for key in vehicles:
		var v = vehicles[key]
		if not is_instance_valid(v) or v.net_owner != my_id() or v.net_puppet or not v.net_claimed:
			continue
		var ai: bool = v.has_meta("ai_shared") and v.driver != "player"
		if ai and not half and not v.net_send_once:
			continue     # traffic and police: 10 times a second is plenty
		var moving: bool = v.driver == "player" or absf(v.speed) > 0.2 or not v.is_on_floor()
		if moving or v.net_send_once:
			v.net_send_once = false
			var thr: float = v.throttle
			var aux: Vector2 = v.net_aux() if v.has_method("net_aux") else Vector2.ZERO
			if not ai:
				_vstate.rpc(key, v.global_transform, v.speed, thr, aux)
				continue
			# Only to the players close enough to see it
			for id in puppets:
				var pup = puppets[id]
				if is_instance_valid(pup) and pup.global_position.distance_squared_to(v.global_position) < AI_SEND_RANGE * AI_SEND_RANGE:
					_vstate.rpc_id(id, key, v.global_transform, v.speed, thr, aux)
	if half:
		_send_npcs()


@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _pstate(pos: Vector3, yaw: float, spd: float, flags: int, vkey: String, health: float) -> void:
	if not world_ready:
		return
	var id := multiplayer.get_remote_sender_id()
	var pup = puppets.get(id)
	if pup == null or not is_instance_valid(pup):
		if not roster.has(id):
			return
		pup = RemotePlayer.new()
		pup.peer = id
		Game.world.add_child(pup)
		pup.global_position = pos
		pup.set_info(roster[id].name, roster[id].slot)
		puppets[id] = pup
	pup.net_update(pos, yaw, spd, flags, vkey, health)


@rpc("any_peer", "call_remote", "unreliable_ordered", 2)
func _vstate(key: String, xf: Transform3D, spd: float, thr: float, aux: Vector2) -> void:
	if not world_ready:
		return
	var v = vehicles.get(key)
	if v != null and is_instance_valid(v) and v.net_puppet:
		v.net_target(xf, spd, thr)
		if v.has_method("net_aim"):
			v.net_aim(aux)


# ---------------------------------------------------------------- vehicles

## The local player just got into v: it is ours now.
func claim(v: Node3D) -> void:
	if not active:
		return
	if v.net_key == "":
		_key_n += 1
		v.net_key = "%d_%d" % [my_id(), _key_n]
		vehicles[v.net_key] = v
	v.net_owner = my_id()
	v.net_claimed = true
	v.net_set_puppet(false)
	_claim.rpc(v.net_key, my_id(), kind_of(v), paint_of(v), v.global_transform, v.health)


@rpc("any_peer", "call_remote", "reliable")
func _claim(key: String, owner: int, kind: String, paint: Color, xf: Transform3D, health: float) -> void:
	if not world_ready:
		_pending.append(_claim.bind(key, owner, kind, paint, xf, health))
		return
	var v = vehicles.get(key)
	var fresh := false
	if v == null or not is_instance_valid(v):
		v = Game.world.net_spawn_vehicle(kind, paint, xf)
		v.net_key = key
		vehicles[key] = v
		fresh = true
	v.health = health
	v.net_owner = owner
	v.net_claimed = true
	if owner == my_id():
		v.net_set_puppet(false)
		return
	# Somebody else took it (if we were sitting in it, we are out). Not for sale any more.
	if Game.player and Game.player.vehicle == v:
		Game.player.exit_vehicle()
	if Game.story:
		Game.story.sold(v)
	v.net_set_puppet(true)
	if fresh:
		v.global_transform = xf
	v.net_target(xf, 0.0, 0.0)


# ---------------------------------------------------------------- the traffic and the police
#
# Each computer drives the traffic and police around its own player, as in a
# solo game. Online every one of those cars (and the police helicopter, and
# officers on foot once they're after someone) is shared as soon as it shows
# up: the others get a copy that follows along. A traffic car that drives off
# far from its owner and close to another player is handed over to that
# player's computer. The owner removes it once nobody is near.

## New traffic and police here: share them.
func _share_new() -> void:
	for v in get_tree().get_nodes_in_group("vehicle"):
		if v.net_key != "" or v.wrecked:
			continue
		var d = v.get("driver")
		if d == "ai" or d == "police" or (v.get("police") == true and v.get("deployed") == true):
			claim(v)
			v.set_meta("ai_shared", true)
			v.net_send_once = true
			_watch(v)
	for n in get_tree().get_nodes_in_group("cop"):
		if n.net_key == "" and not n.dead and n.role == "ped" and n.state == "chase":
			share_npc(n)


func _watch(v: Node) -> void:
	if not v.tree_exiting.is_connected(_ai_gone):
		v.tree_exiting.connect(_ai_gone.bind(v))


## One of ours went away (out of everybody's sight): everybody drops it.
func _ai_gone(v: Node) -> void:
	if not active or not world_ready or v.net_owner != my_id() or v.net_puppet:
		return
	if vehicles.get(v.net_key) == v:
		vehicles.erase(v.net_key)
		_unspawn.rpc(v.net_key)


## The nearest other player to pos: [peer id, distance] (distance 1e9 if alone).
func nearest_other(pos: Vector3) -> Array:
	var best := [0, 1e9]
	for id in puppets:
		var pup = puppets[id]
		if is_instance_valid(pup):
			var d: float = pup.global_position.distance_to(pos)
			if d < best[1]:
				best = [id, d]
	return best


## Hand one of our traffic cars over to another player's computer.
func give(v: Node3D, to: int) -> void:
	v.net_ai_drv = v.driver if v.driver == "ai" or v.driver == "police" else ""
	v.net_owner = to
	v.net_set_puppet(true)
	_give.rpc(v.net_key, to, v.speed)


@rpc("any_peer", "call_remote", "reliable")
func _give(key: String, owner: int, spd: float) -> void:
	var v = vehicles.get(key)
	if v == null or not is_instance_valid(v):
		return
	v.net_owner = owner
	if owner == my_id():
		v.net_take_over(spd)
		v.set_meta("ai_shared", true)
		_watch(v)


## A police officer on foot started chasing us: the others see them too.
func share_npc(n: Node3D) -> void:
	_key_n += 1
	var key := "n%d_%d" % [my_id(), _key_n]
	n.net_key = key
	npcs[key] = n
	npc_owner[key] = my_id()
	n.tree_exiting.connect(_npc_left.bind(n))
	_npc_new.rpc(key, my_id(), n.global_position, n.model.rotation.y)


@rpc("any_peer", "call_remote", "reliable")
func _npc_new(key: String, owner: int, pos: Vector3, yaw: float) -> void:
	if not world_ready:
		_pending.append(_npc_new.bind(key, owner, pos, yaw))
		return
	if npcs.has(key) and is_instance_valid(npcs[key]):
		return
	var n := NPC.new()
	n.is_cop = true
	n.net_puppet = true
	n.net_key = key
	n.position = pos
	Game.world.add_child(n)
	n.model.rotation.y = yaw
	n.net_set(pos, yaw, 0.0, 0)
	npcs[key] = n
	npc_owner[key] = owner


func _send_npcs() -> void:
	var keys := PackedStringArray()
	var data := PackedFloat32Array()
	for key in npcs:
		var n = npcs[key]
		if npc_owner.get(key) != my_id() or not is_instance_valid(n) or n.dead:
			continue
		var p: Vector3 = n.global_position
		var flags: int = (1 if n.model.aiming else 0) | (2 if n.model.hands_up else 0)
		keys.append(key)
		data.append_array([p.x, p.y, p.z, n.model.rotation.y, Vector2(n.velocity.x, n.velocity.z).length(), float(flags)])
	if keys.size() > 0:
		_nstate.rpc(keys, data)


@rpc("any_peer", "call_remote", "unreliable_ordered", 4)
func _nstate(keys: PackedStringArray, data: PackedFloat32Array) -> void:
	if not world_ready:
		return
	for i in keys.size():
		var n = npcs.get(keys[i])
		if n != null and is_instance_valid(n) and n.net_puppet and not n.dead:
			var k := i * 6
			n.net_set(Vector3(data[k], data[k + 1], data[k + 2]), data[k + 3], data[k + 4], int(data[k + 5]))


## We hit another player's officer: their computer works out what happens.
func npc_damage(n: Node3D, amount: float, pos) -> void:
	if active and npc_owner.has(n.net_key):
		_ndamage.rpc_id(npc_owner[n.net_key], n.net_key, amount, pos if pos is Vector3 else Vector3.ZERO, pos is Vector3)


@rpc("any_peer", "call_remote", "reliable")
func _ndamage(key: String, amount: float, pos: Vector3, has_pos: bool) -> void:
	var n = npcs.get(key)
	if n != null and is_instance_valid(n) and not n.net_puppet:
		n.take_damage(amount, null, pos if has_pos else null)


func npc_died(n: Node3D, amount: float, pos) -> void:
	if active and npc_owner.get(n.net_key) == my_id():
		_ndead.rpc(n.net_key, amount, pos if pos is Vector3 else Vector3.ZERO, pos is Vector3)


@rpc("any_peer", "call_remote", "reliable")
func _ndead(key: String, amount: float, pos: Vector3, has_pos: bool) -> void:
	var n = npcs.get(key)
	if n != null and is_instance_valid(n) and n.net_puppet and not n.dead:
		n.net_die(amount, pos if has_pos else null)


func _npc_left(n: Node) -> void:
	if not active or not world_ready:
		return
	var key: String = n.net_key
	if npc_owner.get(key) == my_id() and npcs.get(key) == n:
		npcs.erase(key)
		npc_owner.erase(key)
		_ngone.rpc(key)


@rpc("any_peer", "call_remote", "reliable")
func _ngone(key: String) -> void:
	var n = npcs.get(key)
	npcs.erase(key)
	npc_owner.erase(key)
	if n != null and is_instance_valid(n) and not n.dead:
		n.queue_free()


func vehicle_wrecked(v: Node3D) -> void:
	if active and v.net_key != "" and v.net_owner == my_id():
		_wreck.rpc(v.net_key)


@rpc("any_peer", "call_remote", "reliable")
func _wreck(key: String) -> void:
	if not world_ready:
		_pending.append(_wreck.bind(key))
		return
	var v = vehicles.get(key)
	if v != null and is_instance_valid(v) and not v.wrecked:
		if Game.player and (Game.player.vehicle == v or Game.player.ride == v):
			Game.player.die()
		v.net_wreck()


## Damage we did to a vehicle somebody else owns: the owner applies it.
func vehicle_damage(v: Node3D, amount: float) -> void:
	if active and v.net_key != "":
		_vdamage.rpc_id(v.net_owner, v.net_key, amount)


@rpc("any_peer", "call_remote", "reliable")
func _vdamage(key: String, amount: float) -> void:
	var v = vehicles.get(key)
	if v != null and is_instance_valid(v) and v.net_owner == my_id():
		last_attacker = multiplayer.get_remote_sender_id()
		last_attack_t = Game.now()
		v.take_damage(amount, null)


# ---------------------------------------------------------------- players

func hurt(peer: int, amount: float) -> void:
	if active:
		_hurt.rpc_id(peer, amount)


@rpc("any_peer", "call_remote", "reliable")
func _hurt(amount: float) -> void:
	if not world_ready or Game.player == null:
		return
	if same_team(multiplayer.get_remote_sender_id()):
		return
	last_attacker = multiplayer.get_remote_sender_id()
	last_attack_t = Game.now()
	Game.player.take_damage(amount, null)


## The local player died: tell everyone who did it. A robber taken out by
## a cop player is busted: half their cash goes to that cop.
func report_death(busted: bool) -> void:
	if not active:
		return
	var who := my_name
	if Game.now() - last_attack_t < 6.0 and roster.has(last_attacker):
		var killer: String = roster[last_attacker].name
		if busted and team_of(last_attacker) == "cop":
			say_all("%s busted %s" % [killer, who])
			_bounty.rpc_id(last_attacker, int(Game.money * 0.5), who, Game.stars(), false)
		else:
			say_all("%s took out %s" % [killer, who])
	elif busted:
		say_all("The police took down %s" % who)
	else:
		say_all("%s got flattened" % who)
	last_attacker = 0


## We (a cop) busted a robber: half their loot, plus a reward for each wanted
## star. Bringing them in alive pays better than shooting them.
@rpc("any_peer", "call_remote", "reliable")
func _bounty(loot: int, who: String, stars: int, alive := false) -> void:
	# A real player: worth several times an AI crook, more the more wanted they were
	var reward: int = Game.story.police.real_reward(loot, stars, alive)
	Game.add_money(reward, ("Booked %s (real player, %d stars)" if alive else "Busted %s (real player, %d stars)") % [who, stars])
	Game.story.police.earn(3 if alive else 1, ("booked " if alive else "took down ") + who)
	Game.story.police.city_event(10.0 if alive else 4.0)
	if Game.hud:
		Game.hud.big_text(("BOOKED %s" if alive else "BUSTED %s") % who.to_upper(), 2.5)


# ---------------------------------------------------------------- city safety (police.gd)

func safety_event(amount: float) -> void:
	if active:
		_safety_event.rpc_id(1, amount)


@rpc("any_peer", "call_remote", "reliable")
func _safety_event(amount: float) -> void:
	if is_host and Game.story:
		Game.story.police._apply(amount)


func send_safety(v: float) -> void:
	_safety.rpc(v)


@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _safety(v: float) -> void:
	if world_ready and Game.story:
		Game.story.police.safety_from_host(v)


# ---------------------------------------------------------------- police work

## A crime the local robber just committed: every cop gets the call.
func incident(text: String, pos: Vector3) -> void:
	if active:
		_incident.rpc(text, pos, my_name)


@rpc("any_peer", "call_remote", "reliable")
func _incident(text: String, pos: Vector3, who: String) -> void:
	if world_ready and my_team == "cop" and phase == "play" and Game.story:
		Game.story.dispatch(text, pos, who, multiplayer.get_remote_sender_id())


## Handcuff (or free) a robber player.
func cuff(peer: int, on: bool) -> void:
	if active:
		_cuff.rpc_id(peer, on)


@rpc("any_peer", "call_remote", "reliable")
func _cuff(on: bool) -> void:
	var cop := multiplayer.get_remote_sender_id()
	if world_ready and Game.player and team_of(cop) == "cop" and my_team == "robber":
		Game.player.set_cuffed(on, cop)


## Put a handcuffed robber in the back of the vehicle with this key ("" = out).
func seat(peer: int, key: String) -> void:
	if active:
		_seat.rpc_id(peer, key)


@rpc("any_peer", "call_remote", "reliable")
func _seat(key: String) -> void:
	var cop := multiplayer.get_remote_sender_id()
	if world_ready and Game.player and team_of(cop) == "cop" and my_team == "robber":
		Game.player.set_seat(vehicles.get(key) if key != "" else null)


## The cop brought this robber into the booking bay.
func book(peer: int) -> void:
	if active:
		_book.rpc_id(peer)


@rpc("any_peer", "call_remote", "reliable")
func _book() -> void:
	var cop := multiplayer.get_remote_sender_id()
	if not world_ready or Game.player == null or team_of(cop) != "cop" or my_team != "robber":
		return
	say_all("%s booked %s" % [roster[cop].name if roster.has(cop) else "The police", my_name])
	var stars := Game.stars()
	_bounty.rpc_id(cop, int(Game.money * 0.5), my_name, stars, true)
	Game.story.jail.lock_up(cop, stars)


## The cop leans on the robber in the interrogation room (action 0-3).
func interrogate(peer: int, action: int) -> void:
	if active:
		_interrogate.rpc_id(peer, action)


@rpc("any_peer", "call_remote", "reliable")
func _interrogate(action: int) -> void:
	var cop := multiplayer.get_remote_sender_id()
	if world_ready and Game.story and team_of(cop) == "cop":
		Game.story.jail.hit(clampi(action, 0, 3))


## The robber in the chair tells the cop how it's going.
func jail_state(cop: int, resist: float, left: float) -> void:
	if active and roster.has(cop):
		_jail_state.rpc_id(cop, resist, left)


@rpc("any_peer", "call_remote", "unreliable_ordered", 4)
func _jail_state(resist: float, left: float) -> void:
	if world_ready and Game.story:
		Game.story.jail.state_from(multiplayer.get_remote_sender_id(), resist, left)


func confessed(cop: int, stars: int) -> void:
	if active and roster.has(cop):
		_confessed.rpc_id(cop, stars)


@rpc("any_peer", "call_remote", "reliable")
func _confessed(stars: int) -> void:
	if world_ready and Game.story and my_team == "cop":
		Game.story.jail.confession(multiplayer.get_remote_sender_id(), clampi(stars, 0, 5))


# ---------------------------------------------------------------- property and the hangar

## We bought property i: everyone sees it's ours.
func estate_owner(i: int) -> void:
	if active:
		_estate.rpc(i, my_name)


@rpc("any_peer", "call_remote", "reliable")
func _estate(i: int, who: String) -> void:
	if not world_ready:
		_pending.append(_estate.bind(i, who))
		return
	if Game.story and i >= 0 and i < Game.city.properties.size():
		Game.story.estate.set_owner_of(i, multiplayer.get_remote_sender_id(), who)


# ---------------------------------------------------------------- time and weather

func send_sky(clock: float, target: float, wet: float) -> void:
	if active and is_host:
		_sky.rpc(clock, target, wet)


@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _sky(clock: float, target: float, wet: float) -> void:
	if Game.sky:
		Game.sky.from_host(clock, target, wet)


# ---------------------------------------------------------------- heists

## The cash van's back doors gave (the host's van): bags for everybody.
func van_opened(key: String) -> void:
	if active:
		_van_opened.rpc(key)


@rpc("any_peer", "call_remote", "reliable")
func _van_opened(key: String) -> void:
	if not world_ready:
		_pending.append(_van_opened.bind(key))
		return
	var v = vehicles.get(key)
	if v != null and is_instance_valid(v) and Game.story:
		Game.story.heists.open_van(v)


## We grabbed a bag of cash: it's gone for the others.
func bag_taken(id: String) -> void:
	if active:
		_bag_taken.rpc(id)


@rpc("any_peer", "call_remote", "reliable")
func _bag_taken(id: String) -> void:
	if Game.story:
		Game.story.heists.bag_gone(id)


## The dealers' stash was cleaned out (by a robber) or seized (by a cop).
func stash_taken() -> void:
	if active:
		_stash_taken.rpc()


@rpc("any_peer", "call_remote", "reliable")
func _stash_taken() -> void:
	if Game.story:
		Game.story.heists.stash_taken()


## A vehicle went into the hangar: gone for everybody.
func remove_vehicle(v: Node3D) -> void:
	if active and v.net_key != "":
		vehicles.erase(v.net_key)
		_unspawn.rpc(v.net_key)


@rpc("any_peer", "call_remote", "reliable")
func _unspawn(key: String) -> void:
	var v = vehicles.get(key)
	vehicles.erase(key)
	if v != null and is_instance_valid(v):
		if Game.player and Game.player.in_car() == v:
			Game.player.exit_vehicle()
		v.queue_free()


# ---------------------------------------------------------------- shots and explosions

func shot(from: Vector3, to: Vector3, sound: String, hit: bool) -> void:
	if active:
		_shot.rpc(from, to, sound, hit)


@rpc("any_peer", "call_remote", "unreliable", 3)
func _shot(from: Vector3, to: Vector3, sound: String, hit: bool) -> void:
	if not world_ready:
		return
	Game.tracer(from, to)
	if sound != "":
		Game.puff(from, Color(1, 0.8, 0.3), 0.18, 0.06, true)
		Sfx.play(sound, from, 0.0, 1.0, 16.0)
	if hit:
		Game.puff(to, Color(1, 0.9, 0.5), 0.25, 0.12, true)
		Sfx.play("impact", to, -8.0, 1.0, 4.0)


func rocket(pos: Vector3, dir: Vector3, speed: float, sound := "rocket") -> void:
	if active:
		_rocket.rpc(pos, dir, speed, sound)


@rpc("any_peer", "call_remote", "reliable")
func _rocket(pos: Vector3, dir: Vector3, speed: float, sound: String) -> void:
	if not world_ready:
		return
	# Just for show: the shooter's own rocket decides where the explosion is
	var shell := sound == "tank_gun"
	Game.spawn_rocket(pos, dir, null, speed, true, shell)
	Sfx.play(sound, pos, 8.0 if shell else 0.0, 1.0, 30.0 if shell else 16.0)


func explode(pos: Vector3, radius: float, dmg: float) -> void:
	if not active:
		return
	if is_host:
		_add_log(["e", pos, radius])
	_explode.rpc(pos, radius, dmg)


@rpc("any_peer", "call_remote", "reliable")
func _explode(pos: Vector3, radius: float, dmg: float) -> void:
	if is_host:
		_add_log(["e", pos, radius])
	if not world_ready:
		_pending.append(_explode_now.bind(pos, radius, dmg, multiplayer.get_remote_sender_id()))
		return
	_explode_now(pos, radius, dmg, multiplayer.get_remote_sender_id())


func _explode_now(pos: Vector3, radius: float, dmg: float, from_peer: int) -> void:
	var friendly := same_team(from_peer)
	if Game.player and Game.player.global_position.distance_to(pos) < radius * 2.4 and not friendly:
		last_attacker = from_peer
		last_attack_t = Game.now()
	applying += 1
	# A teammate's rocket blows up walls and cars, but not us
	if Game.player:
		Game.player.blast_shield = friendly
	Game.explode(pos, radius, dmg, null, true)
	if Game.player:
		Game.player.blast_shield = false
	applying -= 1


## A vehicle bent a lamp post: bend it everywhere.
func lamp(i: int, v: Vector3) -> void:
	if active:
		_lamp.rpc(i, v)


@rpc("any_peer", "call_remote", "reliable")
func _lamp(i: int, v: Vector3) -> void:
	if world_ready and Game.city:
		Game.city.hit_lamp(i, v, false)


## A building lost some voxels here: do the same everywhere.
func voxel_op(op: String, building: int, a: Vector3, b: Vector3) -> void:
	if not active or applying > 0:
		return
	if is_host:
		_add_log([op, building, a, b])
	_voxel.rpc(op, building, a, b)


@rpc("any_peer", "call_remote", "reliable")
func _voxel(op: String, building: int, a: Vector3, b: Vector3) -> void:
	if is_host:
		_add_log([op, building, a, b])
	if not world_ready:
		_pending.append(_apply_voxel_now.bind([op, building, a, b]))
		return
	_apply_voxel_now([op, building, a, b])


func _apply_voxel_now(e: Array) -> void:
	applying += 1
	_apply_voxel(e)
	applying -= 1


func _apply_voxel(e: Array) -> void:
	var city := Game.city
	if city == null:
		return
	match e[0]:
		"e":
			city.destroy_sphere(e[1], e[2])
		"c", "s":
			var i: int = e[1]
			if i < 0 or i >= city.buildings.size() or not is_instance_valid(city.buildings[i]):
				return
			if e[0] == "c":
				city.buildings[i].chip(e[2], e[3])
			else:
				city.buildings[i].destroy_sphere(e[2], e[3].x)


func _add_log(e: Array) -> void:
	_log.append(e)
	if _log.size() > LOG_MAX:
		_log = _log.slice(_log.size() - LOG_MAX)
