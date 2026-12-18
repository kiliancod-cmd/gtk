extends Node
## Online test. Start a host and up to 3 clients on one computer:
##   godot --headless --path . -- host name=A nettest players=4
##   godot --headless --path . -- join=127.0.0.1 name=B nettest players=4   (and C, D)
## Each copy does its part, then prints what it sees.

var players := 4


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("players="):
			players = int(a.substr(8))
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
	match Net.my_slot:
		0:
			# Blow a hole in a building, then shoot player B twice
			Game.explode(Game.city.buildings[5].global_position + Vector3(2, 2, -0.2), 3.4, 140.0, p)
			await _wait(4.0)
			for id in Net.puppets:
				var pup = Net.puppets[id]
				if pup.slot == 1:
					print("[net %s] B's puppet is at %s, in vehicle '%s'" % [me, pup.global_position, pup.vkey])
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
			# Then start up a fighter jet and roll down the runway
			var jt = Net.vehicles["jet0"]
			p.global_position = jt.global_position + jt.global_transform.basis.x * 5.0 + Vector3(0, 0.3, 0)
			await _wait(0.3)
			p._try_enter()
			print("[net %s] in jet0: %s" % [me, p.vehicle == jt])
			Input.action_press("throttle_up")
			await _wait(5.0)
			Input.action_release("throttle_up")
	await _wait(8.0)
	var sum := 0
	for b in Game.city.buildings:
		for c in b.ccount:
			sum += c
	var car = Net.vehicles["start1"]
	print("[net %s] voxel checksum=%d  start1 at %s puppet=%s owner=%d  my health=%.0f" % [me, sum, car.global_position.snapped(Vector3.ONE * 0.1), car.net_puppet, car.net_owner, p.health])
	var tk2 = Net.vehicles["tank0"]
	var jt2 = Net.vehicles["jet0"]
	print("[net %s]   tank0 at %s turret %.2f puppet=%s   jet0 at %s speed %.0f afterburner=%s" % [me, tk2.global_position.snapped(Vector3.ONE), tk2.turret_yaw, tk2.net_puppet, jt2.global_position.snapped(Vector3.ONE), jt2.speed, jt2.afterburner])
	for id in Net.puppets:
		var pup = Net.puppets[id]
		print("[net %s]   sees %s at %s" % [me, pup.player_name, pup.global_position.snapped(Vector3.ONE * 0.1)])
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
