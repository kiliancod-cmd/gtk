extends Node
## Team test: plays as a robber, then as a cop (solo), fires every gun.
## Run:  godot --path . res://tests/teams.tscn           (add --headless to skip rendering)
## Pass  -- shots  after the scene to also save close-ups of the guns to user://shots/

const Weapons = preload("res://scripts/weapons.gd")
var shots := false


func _ready() -> void:
	shots = "shots" in OS.get_cmdline_user_args()
	for team in ["robber", "cop"]:
		Net.my_team = team
		var main: Node = load("res://main.tscn").instantiate()
		add_child(main)
		await _wait(1.0)
		await _play(team)
		main.queue_free()
		await _wait(0.5)
	print("[team] DONE")
	get_tree().quit()


func _play(team: String) -> void:
	var p = Game.player
	p.health = 100000.0
	if team == "robber":
		# Convicts start with their fists: buy the robber guns first
		for id in ["glock", "sawnoff", "rocket"]:
			p.add_weapon(id, Weapons.STATS[id].refill)
	var names: Array = p.weapons.map(func(w): return w.name)
	print("[team] %s guns: %s  spawn=%s  start car police=%s" % [team, ", ".join(names), p.global_position.snapped(Vector3.ONE), _start_car_police(p)])
	# Face the nearest building and fire every gun at it
	var b = Game.city.buildings[0]
	var bd := 1e9
	for c in Game.city.buildings:
		var d: float = (c.global_position + c.size_m * 0.5).distance_to(p.global_position)
		if d < bd:
			bd = d
			b = c
	var to: Vector3 = b.global_position + b.size_m * 0.5 - p.global_position
	Game.cam_rig.yaw = atan2(-to.x, -to.z)
	Game.cam_rig.pitch = -0.05
	await _wait(0.3)
	for i in p.weapons.size():
		p._select(i)
		var w: Dictionary = p.weapon()
		if Weapons.is_melee(w):
			continue
		var a0: int = w.ammo
		var shots_fired := 0
		for k in 3:
			p.cooldown = 0.0
			if p.reloading > 0.0:
				print("[team]   %s reloading after %d shots (loaded %d)" % [w.name, shots_fired, w.loaded])
				await _wait(w.reload + 0.1)
				print("[team]   %s reloaded: loaded %d" % [w.name, w.loaded])
			p._shoot(w)
			shots_fired += 1
			await _wait(0.15)
		print("[team]   %s: ammo %d -> %d, model in hand: %s" % [w.name, a0, w.ammo, p.model.gun_id])
		if shots:
			await _closeup(p, "t_%s_%d_%s" % [team, i, w.id])
	await _wait(1.0)
	Game.crime(2.0, "test crime")
	print("[team] %s after a crime: stars=%d  rob hint=%s" % [team, Game.stars(), "yes" if p.hint().contains("rob") else "no"])
	Game.clear_heat()
	if team == "cop" and shots:
		# An AI police officer, for comparison
		for n in get_tree().get_nodes_in_group("npc"):
			if n.is_cop:
				n.global_position = p.global_position + Vector3(2, 0, 0)
				break
		await _closeup(p, "t_cop_and_npc", 4.0)


func _start_car_police(p: Node3D) -> String:
	for v in get_tree().get_nodes_in_group("vehicle"):
		if v.has_method("is_car") and v.net_key == "" and v.has_meta("keep") and v.global_position.distance_to(p.global_position) < 15.0:
			return str(v.police)
	return "?"


## Look at the player from the side while they aim.
func _closeup(p: Node3D, name: String, dist := 2.2) -> void:
	Input.action_press("aim")
	await _wait(0.4)
	var side: Vector3 = p.model.global_transform.basis.x
	var fwd: Vector3 = -p.model.global_transform.basis.z
	var cam := Camera3D.new()
	cam.fov = 50.0
	Game.world.add_child(cam)
	cam.global_position = p.global_position + side * dist + fwd * dist * 0.5 + Vector3.UP * 1.6
	cam.look_at(p.global_position + Vector3.UP * 1.35 + fwd * 0.4)
	cam.make_current()
	Game.hud.help_l.visible = false
	await _wait(0.2)
	await _shot(name)
	Input.action_release("aim")
	cam.queue_free()
	Game.cam_rig.cam.make_current()


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("user://shots")
	get_viewport().get_texture().get_image().save_png("user://shots/%s.png" % name)
