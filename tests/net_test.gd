extends Node
## Online test. Start a host and up to 5 clients on one computer:
##   godot --headless --path . -- host name=A nettest players=6
##   godot --headless --path . -- join=127.0.0.1 name=B nettest players=6   (and C, D)
##   godot --headless --path . -- join=127.0.0.1 name=E team=cop nettest players=6   (and F)
## A, B, C are robbers; D asks to be a robber too, finds the team full and
## becomes a cop; E and F are cops. Everybody meets in the waiting room
## (D tries to switch back to the full robber team), then the host starts.
## Each copy does its part, then prints what it sees. Cop F arrests robber C:
## cuffs, back seat, booking bay.
## With players=2, B walks over to the police side in the waiting room.

var players := 6


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("players="):
			players = int(a.substr(8))
		if a.begins_with("freeze="):
			# Act like a slow computer: hang right after joining
			print("[net %s] freezing for %s s" % [Net.my_name, a.substr(7)])
			OS.delay_msec(int(float(a.substr(7)) * 1000.0))
			print("[net %s] unfrozen, still connected=%s" % [Net.my_name, Net.active])
	var me := Net.my_name
	var waited := 0.0
	var p = Game.player
	print("[net %s] phase=%s, in the waiting room=%s" % [me, Net.phase, Game.city.lobby_side(p.global_position) != "" or p.global_position.distance_to(Game.city.LOBBY) < 25.0])
	while Net.puppets.size() < players - 1 and waited < 60.0:
		await _wait(0.25)
		waited += 0.25
	var names: Array = []
	for id in Net.puppets:
		names.append(Net.puppets[id].player_name)
	print("[net %s] slot %d sees %d others: %s (waited %.1fs)" % [me, Net.my_slot, Net.puppets.size(), ", ".join(names), waited])
	if Net.phase == "lobby":
		await _waiting_room()
	await _wait(2.0)
	# Opening round, before anyone is in a vehicle: robber A shoots everybody
	# once, cop E shoots fellow cop D. Only shots at the other team count.
	if Net.my_slot == 0 or Net.my_slot == 4:
		for id in Net.puppets:
			var pup = Net.puppets[id]
			if Net.my_slot == 0 or pup.slot == 3:
				Game.bullet_hit({"collider": pup, "position": pup.global_position + Vector3.UP, "normal": Vector3.UP}, 30.0, p)
	await _wait(1.0)
	print("[net %s] health after the opening shots: %.0f (%s)" % [me, p.health, Net.my_team])
	match Net.my_slot:
		0:
			# Blow a hole in a building, then shoot cop D twice (other team: hurts)
			# and robber B once (own team: does nothing)
			Game.explode(_building_at(Vector3(420, 0, 150)).global_position + Vector3(2, 2, -0.2), 3.4, 140.0, p)
			await _wait(4.0)
			for id in Net.puppets:
				var pup = Net.puppets[id]
				if pup.slot == 1:
					Game.bullet_hit({"collider": pup, "position": pup.global_position + Vector3.UP, "normal": Vector3.UP}, 30.0, p)
				if pup.slot == 3:
					print("[net %s] D's puppet is at %s, team %s" % [me, pup.global_position, pup.team])
					Game.bullet_hit({"collider": pup, "position": pup.global_position + Vector3.UP, "normal": Vector3.UP}, 30.0, p)
					await _wait(0.4)
					Game.bullet_hit({"collider": pup, "position": pup.global_position + Vector3.UP, "normal": Vector3.UP}, 30.0, p)
		1:
			# Steal parked car 1 and drive it a bit, then get out
			# Buy the Downtown Loft first: everyone should see it's B's
			Game.money = 20000
			for s in get_tree().get_nodes_in_group("store"):
				if s.realty:
					p.global_position = s.global_position + Vector3(0, 0.2, -1.0)
			await _wait(0.3)
			Game.story.menu_key(1)
			print("[net %s] bought the loft: mine=%s" % [me, Game.story.estate.mine(1)])
			var car = Net.vehicles["park1"]
			p.global_position = car.global_position + Vector3(0, 0.3, 2.5)
			await _wait(0.3)
			p._try_enter()   # locked: pick it
			var tries := 0
			while not Game.story.pick.is_empty() and tries < 6:
				Game.story.pick.pos = Game.story.pick.zone
				p._try_enter()
				tries += 1
			print("[net %s] in park1: %s (picked the lock)" % [me, p.vehicle == car])
			Input.action_press("forward")
			await _wait(2.0)
			Input.action_release("forward")
			await _wait(1.5)
			p.exit_vehicle()
			# Sit down on a bench and stay there: everyone should see it
			await _wait(0.5)
			for s in Game.city.seats:
				if not s.lie and s.h == 0.5:
					p.global_position = s.p + Vector3(0, 0, -0.95).rotated(Vector3.UP, s.yaw) + Vector3.UP * 0.2
					await _wait(0.5)
					p._interact()
					break
			print("[net %s] sitting on a bench: %s" % [me, not p.rest.is_empty()])
		2:
			# Chip a wall with a bullet
			var b = Game.city.buildings[10]
			b.chip(b.global_position + Vector3(2.2, 3.1, 0.0), Vector3(0, 0, -1))
			# Then take a tank, drive it, swing the turret and fire
			var tk = Net.vehicles["tank0"]
			p.global_position = tk.global_position + Vector3(3.0, 0.3, 0)
			await _wait(0.3)
			p._try_enter()
			print("[net %s] in tank0: %s" % [me, p.vehicle == tk])
			Game.cam_rig.yaw = 0.7
			Input.action_press("forward")
			await _wait(2.0)
			Input.action_release("forward")
			await _wait(2.0)
			Input.action_press("shoot")
			await _wait(0.1)
			Input.action_release("shoot")
			await _wait(1.0)
			# Out of the tank, and give up: cop F comes to arrest us
			p.exit_vehicle()
			Game.money = 900
			p.add_weapon("glock", 40)
			Game.crime(1.4, "Holding up a shop!", "Armed robbery", p.global_position)
			p.hands_up = true
			print("[net %s] hands up at %s with $%d" % [me, p.global_position.snapped(Vector3.ONE), Game.money])
			# Cop F brings us in; then the interrogation room
			var jt = Game.story.jail
			var t := 0.0
			while not jt.jailed and t < 40.0:
				await _wait(0.25)
				t += 0.25
			print("[net %s] in the interrogation room=%s money=%d at %s" % [me, jt.jailed, Game.money, p.global_position.snapped(Vector3.ONE)])
			while jt.jailed and t < 80.0:
				await _wait(0.25)
				t += 0.25
			print("[net %s] out of the interrogation room: resistance left %.0f, near the prison gate=%s" % [me, jt.resist, p.global_position.distance_to(Game.city.PRISON_GATE) < 12.0])
		3:
			# Rocket hit on another building
			Game.explode(_building_at(Vector3(380, 0, 330)).global_position + Vector3(3, 1, -0.2), 3.4, 140.0, p)
			print("[net %s] asked for robbers, got %s (switched=%s)" % [me, Net.my_team, Net.team_switched])
			# Then start up a fighter jet and roll down the runway
			var jt = Net.vehicles["jet0"]
			p.global_position = jt.global_position + jt.global_transform.basis.x * 5.0 + Vector3(0, 0.3, 0)
			await _wait(0.3)
			p._try_enter()
			print("[net %s] in jet0: %s" % [me, p.vehicle == jt])
			Input.action_press("throttle_up")
			await _wait(5.0)
			Input.action_release("throttle_up")
		4:
			# Cop E: shoot fellow cop D (does nothing), then take out robber B
			# once B is out of the car: B is busted
			for id in Net.puppets:
				var pup = Net.puppets[id]
				if pup.slot == 3:
					Game.bullet_hit({"collider": pup, "position": pup.global_position + Vector3.UP, "normal": Vector3.UP}, 30.0, p)
			await _wait(5.0)
			for id in Net.puppets:
				var pup = Net.puppets[id]
				if pup.slot == 1:
					print("[net %s] shooting B (in vehicle '%s')" % [me, pup.vkey])
					Game.bullet_hit({"collider": pup, "position": pup.global_position + Vector3.UP, "normal": Vector3.UP}, 300.0, p)
		5:
			# Cop F: fire the pump shotgun at a wall
			p._select(1)
			var b = _building_at(Vector3(300, 0, 60))
			var to: Vector3 = b.global_position + b.size_m * 0.5 - p.global_position
			Game.cam_rig.yaw = atan2(-to.x, -to.z)
			p.global_position = b.global_position + b.size_m * 0.5 - to.normalized() * (b.size_m.length() * 0.5 + 6.0)
			p.global_position.y = 0.2
			await _wait(0.5)
			p._shoot(p.weapon())
			print("[net %s] fired the %s" % [me, p.weapon().name])
			await _arrest_c()
	await _wait(8.0)
	if Net.my_slot == 2 or Net.my_slot == 5:
		pass
	elif Net.is_host:
		await _wait(32.0)    # stay up while C is brought in and questioned
	var sum := 0
	for b in Game.city.buildings:
		for c in b.ccount:
			sum += c
	var car = Net.vehicles["park1"]
	print("[net %s] voxel checksum=%d  park1 at %s puppet=%s owner=%d  my health=%.0f  team=%s money=%d dead=%s" % [me, sum, car.global_position.snapped(Vector3.ONE * 0.1), car.net_puppet, car.net_owner, p.health, Net.my_team, Game.money, p.dead])
	var tk2 = Net.vehicles["tank0"]
	var jt2 = Net.vehicles["jet0"]
	print("[net %s]   tank0 at %s turret %.2f puppet=%s   jet0 at %s speed %.0f afterburner=%s" % [me, tk2.global_position.snapped(Vector3.ONE), tk2.turret_yaw, tk2.net_puppet, jt2.global_position.snapped(Vector3.ONE), jt2.speed, jt2.afterburner])
	for id in Net.puppets:
		var pup = Net.puppets[id]
		print("[net %s]   sees %s (%s, holding %s) at %s%s" % [me, pup.player_name, pup.team, pup.model.gun_id, pup.global_position.snapped(Vector3.ONE * 0.1), ("  " + pup.model.rest + "ting") if pup.resting else ""])
	print("[net %s]   my position %s, near the prison gate=%s, radio calls heard=%d (%s)" % [me, p.global_position.snapped(Vector3.ONE * 0.1),
		p.global_position.distance_to(Game.city.PRISON_GATE) < 12.0, _calls, Game.story.dispatch_line()])
	print("[net %s]   property owners: %s" % [me, Game.story.estate.owner_names])
	if "shots" in OS.get_cmdline_user_args():
		# Look back along the row of players
		p.global_position += Vector3(6, 0, 3)
		Game.cam_rig.yaw = PI / 2 + 0.35
		Game.cam_rig.pitch = -0.1
		Game.hud.help_l.visible = false
		await _wait(1.0)
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute("user://shots")
		get_viewport().get_texture().get_image().save_png("user://shots/20_online_%s.png" % me)
	await _wait(12.0 if Net.my_slot != 0 else 16.0)
	get_tree().quit()


var _calls := 0


## The waiting room: the host starts once everybody is there.
func _waiting_room() -> void:
	var p = Game.player
	var me := Net.my_name
	Game.story.dispatch_hook = func(): _calls += 1
	if "shots" in OS.get_cmdline_user_args() and not Net.is_host:
		Game.cam_rig.yaw = 0.0
		Game.cam_rig.pitch = -0.05
		p.global_position = Game.city.LOBBY + Vector3(0, 0.2, 10)
		Game.hud.help_l.visible = false
		await _wait(0.3)
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute("user://shots")
		get_viewport().get_texture().get_image().save_png("user://shots/21_waiting_room.png")
	if players == 2 and Net.my_slot == 1:
		# Walk over to the police side
		p.global_position = Game.city.LOBBY + Vector3(11, 0.2, 3)
		await _wait(2.5)
		print("[net %s] after standing on the blue side: team=%s slot=%d" % [me, Net.my_team, Net.my_slot])
	elif Net.my_slot == 3:
		# The convicts are full: walking over does nothing
		p.global_position = Game.city.LOBBY + Vector3(-11, 0.2, 3)
		await _wait(2.5)
		print("[net %s] after standing on the red side: team=%s slot=%d" % [me, Net.my_team, Net.my_slot])
		p.global_position = Player_lobby_point()
	else:
		await _wait(2.5)
	await _wait(1.0)
	if Net.is_host:
		Net.start_game()
	var t := 0.0
	while Net.phase == "lobby" and t < 20.0:
		await _wait(0.1)
		t += 0.1
	await _wait(0.3)
	var spot := "prison gate" if p.global_position.distance_to(Game.city.PRISON_GATE) < 8.0 else ("police station" if p.global_position.distance_to(Game.city.cop_spots[0][0]) < 20.0 else "somewhere else")
	print("[net %s] game started: %s at the %s, money=%d weapon=%s" % [me, Net.my_team, spot, Game.money, p.weapon().id])


func Player_lobby_point() -> Vector3:
	return Game.player.lobby_point()


## Cop F: cuff robber C, put them in the cruiser and drive to the booking bay.
func _arrest_c() -> void:
	var p = Game.player
	var me := Net.my_name
	var st = Game.story
	await _wait(6.5)
	var c = null
	for id in Net.puppets:
		if Net.puppets[id].slot == 2:
			c = Net.puppets[id]
	print("[net %s] C has hands up=%s, at %s" % [me, c.hands_up, c.global_position.snapped(Vector3.ONE)])
	p.global_position = c.global_position + Vector3(0, 0.2, 1.6)
	await _wait(0.3)
	print("[net %s] next to C: '%s'" % [me, p.hint()])
	Input.action_press("interact")
	st.interact()
	await _wait(1.4)
	Input.action_release("interact")
	await _wait(1.0)
	print("[net %s] C cuffed=%s custody=%d" % [me, c.cuffed, st.custody.size()])
	var car = Net.vehicles["start5"]
	Net.claim(car)
	car.global_position = p.global_position + Vector3(5, 0.4, 0)
	car.net_send_once = true
	await _wait(1.0)
	p.global_position = car.global_position + car.global_transform.basis.x * 2.4
	var w := 0.0
	await _wait(0.5)
	while c.global_position.distance_to(p.global_position) > 3.5 and w < 8.0:
		await _wait(0.25)
		w += 0.25
	print("[net %s] C caught up after %.1fs" % [me, w])
	print("[net %s] by the cruiser: '%s', C is %.1f m away" % [me, p.hint(), c.global_position.distance_to(p.global_position)])
	p._try_enter()
	await _wait(1.0)
	print("[net %s] C in the back=%s (vkey %s)" % [me, c.passenger, c.vkey])
	p._try_enter()
	var m0: int = Game.money
	var r: Rect2 = Game.city.booking
	car.global_position = Vector3(r.get_center().x, 0.4, r.get_center().y)
	car.net_send_once = true
	await _wait(2.5)
	print("[net %s] at the booking bay: custody=%d money %d -> %d" % [me, st.custody.size(), m0, Game.money])
	p.exit_vehicle()
	await _wait(0.5)
	print("[net %s] by the bay: '%s'" % [me, p.hint()])
	st.interact()
	await _wait(1.0)
	var pup = c
	print("[net %s] in the interrogation room: %s, C %.1f m away" % [me, st.jail.in_room(), pup.global_position.distance_to(p.global_position)])
	m0 = Game.money
	var t := 0.0
	var acts := 0
	while not st.jail.cells.is_empty() and t < 30.0:
		for k in [0, 1, 2, 3]:
			if st.jail._cd[k] <= 0.0:
				st.menu_key(k)
				acts += 1
				break
		await _wait(0.35)
		t += 0.35
	print("[net %s] after %d actions in %.1fs: confessed=%s money %d -> %d" % [me, acts, t, st.jail.cells.is_empty(), m0, Game.money])


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


## The building nearest a spot (tests blow things up away from the players).
func _building_at(pos: Vector3):
	var best = null
	for b in Game.city.buildings:
		if b.size_m.y < 6.0:
			continue
		if best == null or b.global_position.distance_to(pos) < best.global_position.distance_to(pos):
			best = b
	return best
