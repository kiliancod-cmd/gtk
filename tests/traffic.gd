extends Node
## Traffic test: computer-driven cars giving way at a crosswalk, driving round
## a parked car and a pile of rubble, and a car hitting a lamp post.
## Run:  godot --path . res://tests/traffic.tscn          (add --headless to skip rendering)
## Pass  -- shots  after the scene to also save pictures to user://shots/

const RX := 160.0     # the test street: the road at x = 160, from z = 240 to 280
var main: Node
var shots := false
var cam: Camera3D


func _ready() -> void:
	shots = "shots" in OS.get_cmdline_user_args()
	Net.my_team = "robber"
	main = load("res://main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
	main.set_physics_process(false)   # no new traffic or pedestrians during the test
	var p = Game.player
	p.health = 100000.0
	p.global_position = Vector3(RX + 9.0, 0.2, 230.0)
	if shots:
		cam = Camera3D.new()
		cam.fov = 60.0
		Game.world.add_child(cam)
		cam.make_current()
		Game.hud.help_l.visible = false
	await _crosswalk()
	await _pedestrian()
	await _parked_car()
	await _rubble()
	await _lamp()
	print("[traffic] DONE")
	get_tree().quit()


## Remove every other car and pedestrian near the test street.
func _clear() -> void:
	for v in get_tree().get_nodes_in_group("vehicle"):
		if v.global_position.distance_to(Vector3(RX, 0, 260)) < 120.0 and v.has_method("is_car"):
			v.queue_free()
	for n in get_tree().get_nodes_in_group("npc"):
		if n.global_position.distance_to(Vector3(RX, 0, 260)) < 120.0 and n.role != "clerk":
			n.queue_free()
	await _wait(0.2)


## A traffic car at z on the test street, driving north (+z) in its lane.
func _car(z: float) -> Node3D:
	var c: Node3D = main._spawn_car(Vector3(RX - 3.0, 0.3, z), "ai", false)
	c.set_meta("keep", true)
	await _wait(0.05)
	c.at = Vector2i(4, 6)
	c.dir = Vector2i(0, 1)
	c.next_dir = Vector2i(0, 1)
	c._set_target()
	c.rotation.y = PI
	return c


func _crosswalk() -> void:
	await _clear()
	var p = Game.player
	# Stand on the far half of the crosswalk before the next intersection (z = 272.4)
	p.global_position = Vector3(RX + 3.5, 0.2, 272.4)
	var c := await _car(244.0)
	await _wait(7.0)
	print("[traffic] crosswalk: person on it -> car stopped at z=%.1f (stop line %.1f) speed %.1f state %s" % [c.global_position.z, 272.4 - 2.4 - 2.3, c.speed, c.ai_state])
	if shots:
		await _look(Vector3(RX + 8.0, 4.0, 258.0), Vector3(RX, 1.0, 270.0), "traffic_crosswalk")
	p.global_position = Vector3(RX + 9.0, 0.2, 272.4)
	await _wait(5.0)
	print("[traffic] crosswalk: person gone -> car at z=%.1f speed %.1f state %s" % [c.global_position.z, c.speed, c.ai_state])
	c.queue_free()


## A pedestrian walking across in front of a car.
func _pedestrian() -> void:
	await _clear()
	Game.player.global_position = Vector3(RX + 9.0, 0.2, 230.0)
	main._spawn_ped(Vector3(RX + 6.8, 0, 272.6))
	await _wait(0.1)
	var ped: Node3D = null
	for n in get_tree().get_nodes_in_group("npc"):
		if n.global_position.distance_to(Vector3(RX + 6.8, 0, 272.6)) < 2.0:
			ped = n
	ped.set_meta("keep", true)
	var c := await _car(252.0)
	await _wait(1.5)
	ped.state = "walk"
	ped.target = Vector3(RX - 9.0, 0, 272.6)
	ped.speed = 1.4
	var min_gap := 1e9
	var stopped := false
	for i in 120:
		await _wait(0.1)
		if not is_instance_valid(ped):
			break
		min_gap = minf(min_gap, c.global_position.distance_to(ped.global_position))
		if absf(c.speed) < 0.3 and absf(ped.global_position.x - RX) < 6.0:
			stopped = true
		if ped.global_position.x < RX - 8.0:
			break
	print("[traffic] pedestrian crossing: car waited=%s, closest %.1f m, pedestrian hurt=%s" % [stopped, min_gap, ped.health < 50.0 if is_instance_valid(ped) else "gone"])
	await _wait(4.0)
	print("[traffic] pedestrian crossing: afterwards car at z=%.1f state %s" % [c.global_position.z, c.ai_state])
	c.queue_free()
	if is_instance_valid(ped):
		ped.queue_free()


## An empty parked car in the lane: drive round it.
func _parked_car() -> void:
	await _clear()
	var parked: Node3D = main._spawn_car(Vector3(RX - 3.0, 0.3, 258.0), "none", false)
	parked.set_meta("keep", true)
	parked.rotation.y = PI
	await _wait(0.5)
	var c := await _car(244.0)
	var min_x := 1e9
	var max_x := -1e9
	var states := {}
	var t := 0.0
	var pic := false
	while t < 14.0 and c.global_position.z < 276.0:
		await _wait(0.1)
		t += 0.1
		states[c.ai_state] = true
		if c.global_position.z > 252.0:
			max_x = maxf(max_x, c.global_position.x)
		if shots and not pic and c.global_position.z > 256.0:
			pic = true
			await _look(Vector3(RX - 9.0, 6.0, 250.0), Vector3(RX, 0.5, 260.0), "traffic_pass")
	print("[traffic] parked car: got past=%s in %.1fs, pulled out to x=%.1f (lane x=%.1f), states %s, parked car moved %.1f m, back in lane x=%.1f" % [
		c.global_position.z > 266.0, t, max_x, RX - 3.0, states.keys(), parked.global_position.distance_to(Vector3(RX - 3.0, 0, 258.0)), c.global_position.x])
	c.queue_free()
	parked.queue_free()


## Rubble (a block of concrete) across the lane.
func _rubble() -> void:
	await _clear()
	var sb := StaticBody3D.new()
	sb.collision_layer = Game.L_WORLD | Game.L_DEBRIS
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.0, 1.6, 2.0)
	cs.shape = box
	sb.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = box.size
	mi.mesh = bm
	sb.add_child(mi)
	Game.world.add_child(sb)
	sb.global_position = Vector3(RX - 3.5, 0.8, 260.0)
	var c := await _car(244.0)
	var t := 0.0
	var max_x := -1e9
	var min_x := 1e9
	while t < 14.0 and c.global_position.z < 276.0:
		await _wait(0.1)
		t += 0.1
		if c.global_position.z > 252.0:
			max_x = maxf(max_x, c.global_position.x)
			min_x = minf(min_x, c.global_position.x)
	print("[traffic] rubble: min x %.1f" % min_x)
	print("[traffic] rubble: got past=%s in %.1fs, pulled out to x=%.1f, car health %.0f" % [c.global_position.z > 266.0, t, max_x, c.health])
	c.queue_free()
	sb.queue_free()


## Empty cars pushed into lamp posts: a soft hit, a hard hit, and lots of hits.
func _lamp() -> void:
	await _clear()
	var picks: Array = []
	for i in Game.city.lamps.size():
		var lp: Vector3 = Game.city.lamps[i].p
		if absf(lp.x - (RX + 6.6)) < 0.5 and lp.z > 240.0 and lp.z < 280.0:
			picks.append(i)
	print("[traffic] lamps on the test street: %d" % picks.size())
	for i in picks:
		var lp: Vector3 = Game.city.lamps[i].p
		var h := Game.ray(lp + Vector3(-3, 1, 0), lp + Vector3(3, 1, 0), [], Game.L_WORLD)
		print("[traffic]   lamp %d at %s, shape at %s, ray hits %s" % [i, lp, Game.city.lamps[i].shape.global_position, h.get("collider")])
	var soft := await _ram(picks[0], 7.0)
	var hard := await _ram(picks[1], 17.0)
	print("[traffic] lamp, soft hit: %s" % soft)
	print("[traffic] lamp, hard hit: %s" % hard)
	# Ten 38 km/h hits on the same post must not wreck the car
	var c: Node3D = main._spawn_car(Vector3(RX - 4.0, 0.3, Game.city.lamps[picks[2]].p.z), "none", false)
	c.set_meta("keep", true)
	await _wait(0.3)
	var L: Dictionary = Game.city.lamps[picks[2]]
	for k in 10:
		c.global_position = Vector3(L.p.x - 7.0, 0.3, L.p.z + 0.3)
		c.rotation = Vector3(0, -PI / 2, 0)
		c.pv = Vector3(10.5, 0, 0)
		c.speed = 10.5
		L.last = -10.0
		await _wait(0.7)
	print("[traffic] lamp, 10 hits at 38 km/h: car health %.0f wrecked=%s, lamp leans %.0f deg, down=%s" % [c.health, c.wrecked, rad_to_deg(L.target), L.down])
	if shots:
		c.global_position = Vector3(L.p.x - 5.0, 0.3, L.p.z)
		var lp: Vector3 = Game.city.lamps[picks[1]].p
		await _look(lp + Vector3(-9.0, 4.0, -6.0), lp + Vector3(0, 1.0, 5.0), "traffic_lamp")
	c.queue_free()


## Push an empty car at lamp i at v m/s; report what happened.
func _ram(i: int, v: float) -> String:
	var L: Dictionary = Game.city.lamps[i]
	var lp: Vector3 = L.p
	var c: Node3D = main._spawn_car(Vector3(lp.x - 12.0, 0.3, lp.z + 0.2), "none", false)
	c.set_meta("keep", true)
	c.rotation.y = -PI / 2   # facing +x, at the lamp
	await _wait(0.3)
	c.global_position = Vector3(lp.x - 12.0, 0.3, lp.z + 0.2)
	c.rotation = Vector3(0, -PI / 2, 0)
	c.pv = Vector3(v, 0, 0)
	c.speed = v
	var before := 0.0
	var after := -1.0
	var contact_t := -1.0
	var t := 0.0
	while t < 4.0:
		await _wait(0.02)
		t += 0.02
		var x: float = c.global_position.x
		if contact_t < 0.0:
			if x < lp.x - 4.0:
				c.pv = Vector3(v, 0, 0)   # keep it coming at the test speed
				c.global_position.z = lp.z + 0.2
				c.rotation = Vector3(0, -PI / 2, 0)
				c.speed = v
			before = c.pv.length()
			if x > lp.x - 2.7:
				contact_t = t
		elif after < 0.0 and t > contact_t + 0.25:
			after = c.pv.length()
		if after >= 0.0 and t > contact_t + 1.0:
			break
	var r := "hit at %.0f km/h -> %.0f km/h right after, health %.0f, wrecked=%s, lamp leans %.0f deg, knocked down=%s, car went past the post=%s" % [
		before * 3.6, maxf(after, 0.0) * 3.6, c.health, c.wrecked, rad_to_deg(L.lean), L.down, c.global_position.x > lp.x + 1.0]
	c.queue_free()
	return r


func _look(from: Vector3, at: Vector3, name: String) -> void:
	cam.global_position = from
	cam.look_at(at)
	await _wait(0.15)
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("user://shots")
	get_viewport().get_texture().get_image().save_png("user://shots/%s.png" % name)


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
