extends Node
## Online test: the traffic and the police are shared. Start a host and one client:
##   godot --headless --path . -- host name=A nettest=share players=2
##   godot --path . -- join=127.0.0.1 name=B team=robber nettest=share players=2 [shots]
## Both convicts start at the prison gate. Each sees the other's traffic. A
## gets three stars: B sees A's police cars (siren on) and the officers on foot
## that come after A, and shoots one of them down. Then A goes far away, and
## A's traffic around B is handed over to B's computer.

var me := ""


func _ready() -> void:
	me = Net.my_name
	var waited := 0.0
	while Net.puppets.size() < 1 and waited < 60.0:
		await _wait(0.25)
		waited += 0.25
	if Net.phase == "lobby":
		await _wait(3.0)
		if Net.is_host:
			Net.start_game()
		while Net.phase == "lobby":
			await _wait(0.1)
	await _wait(4.0)
	var other: int = Net.puppets.keys()[0]
	_traffic("at the gate", other)
	if Net.is_host:
		await _host(other)
	else:
		await _client(other)
	print("[share %s] DONE" % me)
	await _wait(2.0)
	get_tree().quit()


## How many of the cars around me are mine, and how many are copies of the other player's.
func _traffic(when: String, other: int) -> void:
	var mine := 0
	var theirs := 0
	var their_police := 0
	var near := 0
	for v in get_tree().get_nodes_in_group("vehicle"):
		if not v.has_method("is_car") or v.net_key == "" or not v.has_meta("ai_shared") and not v.net_puppet:
			continue
		if v.net_owner == Net.my_id() and v.has_meta("ai_shared"):
			mine += 1
		elif v.net_puppet and v.net_owner == other and v.net_ai_drv != "":
			theirs += 1
			if v.net_ai_drv == "police":
				their_police += 1
			if v.global_position.distance_to(Game.player.global_position) < 150.0:
				near += 1
	print("[share %s] %s: my traffic and police %d, copies of theirs %d (%d within 150 m, %d police chasing)" % [me, when, mine, theirs, near, their_police])


func _host(other: int) -> void:
	var p = Game.player
	await _wait(2.0)
	Game.heat = 3.2
	Game.last_crime = Game.now()
	print("[share A] three stars")
	# Two officers on foot come running (as they do from a roadblock)
	for side in [-1.0, 1.0]:
		var cop := preload("res://scripts/npc.gd").new()
		cop.is_cop = true
		cop.position = p.global_position + Vector3(side * 12.0, 0.3, 18.0)
		Game.world.add_child(cop)
		cop.state = "chase"
	await _wait(14.0)
	Game.last_crime = Game.now()
	var chasing := 0
	for v in get_tree().get_nodes_in_group("police_car"):
		if v.driver == "police":
			chasing += 1
	var shared_cops := 0
	for k in Net.npcs:
		if Net.npc_owner[k] == Net.my_id():
			shared_cops += 1
	print("[share A] police cars after me: %d, my officers on foot the others see: %d (stars %d, team %s, started %s, police cars in all %d, cops %d)" % [chasing, shared_cops, Game.stars(), Net.my_team, Game.story.started, get_tree().get_nodes_in_group("police_car").size(), get_tree().get_nodes_in_group("cop").size()])
	_where("A")
	await _wait(8.0)
	var down := 0
	for k in Net.npcs:
		if Net.npc_owner[k] == Net.my_id() and Net.npcs[k].dead:
			down += 1
	print("[share A] of my officers, %d are down (B shot one)" % down)
	# Now off far away (back in the city, 400 m east): my traffic by B goes to B
	Game.heat = 0.0
	await _wait(2.0)
	p.global_position = p.global_position + Vector3(0, 0, -420)
	await _wait(6.0)
	var gave := 0
	for k in Net.vehicles:
		var v = Net.vehicles[k]
		if is_instance_valid(v) and k.begins_with("%d_" % Net.my_id()) and v.net_owner == other:
			gave += 1
	print("[share A] went 420 m away: %d of my traffic cars are B's now" % gave)
	await _wait(6.0)


func _client(other: int) -> void:
	var p = Game.player
	await _wait(17.0)
	_traffic("with A wanted", other)
	var sirens := 0
	for v in get_tree().get_nodes_in_group("police_car"):
		if v.net_puppet and v.net_owner == other and v.siren_active():
			sirens += 1
	var cops: Array = []
	for k in Net.npcs:
		if Net.npc_owner[k] == other and is_instance_valid(Net.npcs[k]):
			cops.append(Net.npcs[k])
	print("[share B] A's police cars with the siren going: %d; A's officers on foot I can see: %d" % [sirens, cops.size()])
	_where("B")
	if "shots" in OS.get_cmdline_user_args():
		Game.hud.help_l.visible = false
		var target: Node3D = cops[0] if cops.size() > 0 else null
		for v in get_tree().get_nodes_in_group("police_car"):
			if v.net_puppet and v.net_owner == other:
				target = v
				break
		if target:
			var to: Vector3 = target.global_position - p.global_position
			Game.cam_rig.yaw = atan2(-to.x, -to.z)
			Game.cam_rig.pitch = -0.15
			p.global_position = target.global_position - to.normalized() * 14.0 + Vector3.UP * 0.3
			await _wait(1.0)
			var img := get_viewport().get_texture().get_image()
			DirAccess.make_dir_recursive_absolute("user://shots")
			img.save_png("user://shots/140_friends_police.png")
	if cops.size() > 0:
		var c = cops[0]
		c.take_damage(500.0, p, c.global_position + Vector3.UP * 1.4)
		await _wait(1.5)
		print("[share B] shot one of A's officers: down on my screen=%s, wanted stars now %d" % [c.dead, Game.stars()])
	else:
		await _wait(1.5)
	Game.heat = 0.0
	await _wait(14.0)
	var mine := 0
	for k in Net.vehicles:
		var v = Net.vehicles[k]
		if is_instance_valid(v) and k.begins_with("%d_" % other) and v.net_owner == Net.my_id() and not v.net_puppet:
			mine += 1
	print("[share B] after A left: %d of A's traffic cars are driven by my computer now" % mine)
	_traffic("after A left", other)


## A few shared cars and where they are, to compare between the two computers.
func _where(who: String) -> void:
	var keys := Net.vehicles.keys()
	keys.sort()
	var out: Array = []
	for k in keys:
		var v = Net.vehicles[k]
		if is_instance_valid(v) and v.has_method("is_car") and v.get("police") and not k.begins_with("start"):
			out.append("%s (%.0f, %.0f)" % [k, v.global_position.x, v.global_position.z])
		if out.size() >= 3:
			break
	print("[share %s] police cars: %s" % [who, ", ".join(out)])


func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout
