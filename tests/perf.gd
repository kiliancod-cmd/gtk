extends Node
## Measures load time and the cost of destruction.
func _ready():
	var t0 := Time.get_ticks_msec()
	var main = load("res://main.tscn").instantiate()
	add_child(main)
	print("[perf] world built in ", Time.get_ticks_msec() - t0, " ms")
	await get_tree().process_frame
	var b = Game.city.buildings[0]
	for x in Game.city.buildings:
		if x.size_m.y > b.size_m.y: b = x
	var tq := Time.get_ticks_msec()
	for k in 30:
		await get_tree().process_frame
	print("[perf] normal frame: ", (Time.get_ticks_msec() - tq) / 30.0, " ms")
	var t1 := Time.get_ticks_msec()
	Game.explode(b.global_position + Vector3(b.size_m.x * 0.5, 2.0, 0), 3.4, 0.0, null)
	var t2 := Time.get_ticks_msec()
	var worst := 0
	var frames := 0
	while _dirty():
		var tf := Time.get_ticks_msec()
		await get_tree().process_frame
		worst = maxi(worst, Time.get_ticks_msec() - tf)
		frames += 1
	print("[perf] rocket explosion: ", t2 - t1, " ms, rebuilt over ", frames, " frames, worst frame ", worst, " ms")
	t1 = Time.get_ticks_msec()
	for i in 10:
		b.chip(b.global_position + Vector3(2 + i * 0.6, 6, 0), Vector3(0, 0, -1))
	await get_tree().process_frame
	print("[perf] 10 bullet hits + rebuild: ", Time.get_ticks_msec() - t1, " ms")
	# Cut the whole base -> collapse
	t1 = Time.get_ticks_msec()
	var x := 0.5
	while x < b.size_m.x:
		var z := 0.5
		while z < b.size_m.z:
			Game.city.destroy_sphere(b.global_position + Vector3(x, 1.0, z), 2.5)
			z += 2.0
		x += 2.0
	t2 = Time.get_ticks_msec()
	worst = 0
	frames = 0
	while _dirty():
		var tf := Time.get_ticks_msec()
		await get_tree().process_frame
		worst = maxi(worst, Time.get_ticks_msec() - tf)
		frames += 1
	print("[perf] base cut: ", t2 - t1, " ms, collapse+rebuild over ", frames, " frames, worst frame ", worst, " ms; falling pieces: ", Game.city.get_children().filter(func(c): return c is RigidBody3D).size())
	var tris := 0
	for bb in Game.city.buildings:
		for m in bb.meshes:
			if m.mesh: tris += m.mesh.get_faces().size() / 3
	print("[perf] building triangles: ", tris)
	get_tree().quit()


func _dirty() -> bool:
	for b in Game.city.buildings:
		if not b.dirty.is_empty():
			return true
	return false
