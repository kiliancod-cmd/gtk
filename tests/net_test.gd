extends Node
## Online test. Start a host and up to 5 clients on one computer:
##   godot --headless --path . -- host name=A nettest players=6
##   godot --headless --path . -- join=127.0.0.1 name=B nettest players=6   (and C, D)
##   godot --headless --path . -- join=127.0.0.1 name=E team=cop nettest players=6   (and F)
## A, B, C are robbers; D asks to be a robber too, finds the team full and
## becomes a cop; E and F are cops. Each copy does its part, then prints
## what it sees.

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
	while Net.puppets.size() < players - 1 and waited < 60.0:
		await _wait(0.25)
		waited += 0.25
	var names: Array = []
	for id in Net.puppets:
		names.append(Net.puppets[id].player_name)
	print("[net %s] slot %d sees %d others: %s (waited %.1fs)" % [me, Net.my_slot, Net.puppets.size(), ", ".join(names), waited])
	await _wait(2.0)
	var p = Game.player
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
			Game.explode(Game.city.buildings[5].global_position + Vector3(2, 2, -0.2), 3.4, 140.0, p)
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
			# Take start car 1 and drive it a bit, then get out
			var car = Net.vehicles["start1"]
			p.global_position = car.global_position + Vector3(0, 0.3, 2.5)
			await _wait(0.3)
			p._try_enter()
			print("[net %s] in start1: %s" % [me, p.vehicle == car])
			Input.action_press("forward")
			await _wait(2.0)
			Input.action_release("forward")
			await _wait(1.5)
			p.exit_vehicle()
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
		3:
			# Rocket hit on another building
			Game.explode(Game.city.buildings[20].global_position + Vector3(3, 1, -0.2), 3.4, 140.0, p)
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
			var b = Game.city.buildings[30]
			var to: Vector3 = b.global_position + b.size_m * 0.5 - p.global_position
			Game.cam_rig.yaw = atan2(-to.x, -to.z)
			p.global_position = b.global_position + b.size_m * 0.5 - to.normalized() * (b.size_m.length() * 0.5 + 6.0)
			p.global_position.y = 0.2
			await _wait(0.5)
			p._shoot(p.weapon())
			print("[net %s] fired the %s" % [me, p.weapon().name])
	await _wait(8.0)
	var sum := 0
	for b in Game.city.buildings:
		for c in b.ccount:
			sum += c
	var car = Net.vehicles["start1"]
	print("[net %s] voxel checksum=%d  start1 at %s puppet=%s owner=%d  my health=%.0f  team=%s money=%d dead=%s" % [me, sum, car.global_position.snapped(Vector3.ONE * 0.1), car.net_puppet, car.net_owner, p.health, Net.my_team, Game.money, p.dead])
	var tk2 = Net.vehicles["tank0"]
	var jt2 = Net.vehicles["jet0"]
	print("[net %s]   tank0 at %s turret %.2f puppet=%s   jet0 at %s speed %.0f afterburner=%s" % [me, tk2.global_position.snapped(Vector3.ONE), tk2.turret_yaw, tk2.net_puppet, jt2.global_position.snapped(Vector3.ONE), jt2.speed, jt2.afterburner])
	for id in Net.puppets:
		var pup = Net.puppets[id]
		print("[net %s]   sees %s (%s, holding %s) at %s" % [me, pup.player_name, pup.team, pup.model.gun_id, pup.global_position.snapped(Vector3.ONE * 0.1)])
	print("[net %s]   my position %s" % [me, p.global_position.snapped(Vector3.ONE * 0.1)])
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


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
