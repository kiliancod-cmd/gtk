extends Node
## Drive test: a regular car, a police car and a sports car each floor it down a
## long straight road for 16 s, then brake and reverse. Prints acceleration,
## top speed and every gear change.  Run: godot --headless --path . res://tests/drive.tscn
func _ready():
	var main = load("res://main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(0.5).timeout
	var p = Game.player
	for kind in ["car", "police", "sports", "hyper"]:
		var c = main._spawn_car(Game.city.intersection(Vector2i(1, 1)) + Vector3(-3, 0.3, -20), "none", kind == "police", kind == "sports" or kind == "hyper", null, 2 if kind == "hyper" else (0 if kind == "sports" else -1))
		if kind == "car": c.style = 0
		c.set_meta("keep", true)     # (the traffic would clear it away: we're still far off from the last run)
		c.rotation.y = PI
		var cid: int = c.get_instance_id()   # face +z: the road along x = 40 runs to z = 480
		for v in get_tree().get_nodes_in_group("vehicle"):
			if v.get_instance_id() != cid and v.global_position.x < 60.0 and not v.has_meta('keep'):
				v.queue_free()
		await get_tree().create_timer(0.3).timeout
		p.global_position = c.global_position + Vector3(2.5, 0.2, 0)
		await get_tree().create_timer(0.2).timeout
		c.set_meta("unlocked", true)     # parked cars are locked now; skip the lock picking
		p._try_enter()
		Input.action_press("forward")
		var log := ""
		var t := 0.0
		var t100 := -1.0
		var last_gear: int = c.gear
		var shifts := ""
		while t < 16.0:
			await get_tree().physics_frame
			_clear(c)
			t += get_physics_process_delta_time()
			if c.gear != last_gear:
				shifts += " %d->%d@%dkm/h" % [last_gear, c.gear, int(c.speed * 3.6)]
				last_gear = c.gear
			if t100 < 0 and c.speed * 3.6 >= 80.0:
				t100 = t
		print("[drive] %s (%s): after 16s %d km/h gear %d rpm %d, 0-80 km/h in %.1fs, shifts:%s" % [kind, c.kind_name(), int(c.speed * 3.6), c.gear, int(c.rpm), t100, shifts])
		Input.action_release("forward")
		Input.action_press("back")
		var tb := 0.0
		var v0: float = c.speed
		while c.speed > 0.3 and tb < 10.0:
			await get_tree().physics_frame
			_clear(c)
			tb += get_physics_process_delta_time()
		var down: String = "gear now %d" % c.gear
		await get_tree().create_timer(2.0).timeout
		print("[drive]   braking from %d km/h took %.1fs (%s); after 2s more on S: speed %.1f gear %d" % [int(v0 * 3.6), tb, down, c.speed, c.gear])
		Input.action_release("back")
		p.exit_vehicle()
		await get_tree().create_timer(0.3).timeout
		c.queue_free()
	get_tree().quit()


func _clear(c):
	for v in get_tree().get_nodes_in_group("vehicle"):
		if v != c and not v.has_meta("keep") and v.global_position.distance_to(c.global_position) < 90.0:
			v.queue_free()
	for n in get_tree().get_nodes_in_group("npc"):
		if n.global_position.distance_to(c.global_position) < 40.0:
			n.queue_free()
