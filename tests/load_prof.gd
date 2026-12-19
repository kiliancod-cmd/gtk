extends Node
## Where the loading time goes: the city step by step, then the rest of main.
##   godot --path . res://tests/load_prof.tscn
const City = preload("res://scripts/city.gd")


func _ready() -> void:
	var t := Time.get_ticks_usec()
	var c = City.new()
	add_child(c)
	Game.city = c
	c.rng.seed = 20261218
	c.properties.resize(c.PROPERTIES.size())
	c.VB.defer_mesh = true
	var steps := ["_ground", "BLOCKS", "_markings", "_intersections", "_airfield", "_airbase", "_prison", "_lobby",
		"_hangar", "_plane_shop", "_chop_shop", "_jail", "_dealer_posts", "_mesh_buildings", "_landmarks", "_build_decor"]
	for s in steps:
		var t1 := Time.get_ticks_usec()
		if s == "BLOCKS":
			for bx in c.NB:
				for bz in c.NB:
					c._block(bx, bz)
		else:
			c.call(s)
		print("[prof] %-16s %6.0f ms" % [s, (Time.get_ticks_usec() - t1) / 1000.0])
	print("[prof] city total     %6.0f ms" % ((Time.get_ticks_usec() - t) / 1000.0))
	c.queue_free()
	await get_tree().process_frame
	var t2 := Time.get_ticks_usec()
	var ps = load("res://main.tscn")
	print("[prof] load main.tscn %6.0f ms" % ((Time.get_ticks_usec() - t2) / 1000.0))
	var main = ps.instantiate()
	add_child(main)
	print("[prof] whole main._ready %6.0f ms" % ((Time.get_ticks_usec() - t2) / 1000.0))
	var t3 := Time.get_ticks_usec()
	await get_tree().process_frame
	print("[prof] first frame    %6.0f ms" % ((Time.get_ticks_usec() - t3) / 1000.0))
	t3 = Time.get_ticks_usec()
	await get_tree().process_frame
	await get_tree().process_frame
	print("[prof] next 2 frames  %6.0f ms" % ((Time.get_ticks_usec() - t3) / 1000.0))
	get_tree().quit()
