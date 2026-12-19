extends Node
## Online test: heists with two convicts. Start a host and one client:
##   godot --headless --path . -- host name=A nettest=heist players=2
##   godot --path . -- join=127.0.0.1 name=B nettest=heist players=2 [shots]
## The host sends out the armoured cash van; B shoots it up (the host's game
## applies the damage), the doors give for both, B grabs three bags and they
## vanish for A too. Then B cleans out the dealers' stash: empty for A as well.
## Meanwhile the host makes it night and rainy: B gets the same sky.

const Model = preload("res://scripts/car_model.gd")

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
	await _wait(1.0)
	if Net.is_host:
		await _host()
	else:
		await _guest()
	print("[heist %s] DONE" % me)
	await _wait(2.0)
	get_tree().quit()


func _van() -> Node3D:
	for v in get_tree().get_nodes_in_group("vehicle"):
		if v.has_method("is_car") and v.style == Model.CASH_VAN and not v.wrecked:
			return v
	return null


func _host() -> void:
	# It's night and starting to rain, at the host's
	Game.clock = 21.5
	Game.sky.rain_target = 1.0
	Game.sky._rain_t = 9999.0
	var h = Game.story.heists
	h._van_t = 0.0
	await _wait(0.5)
	var v = h.van
	print("[heist A] van out: %s key %s" % [v != null, v.net_key if v else ""])
	var t := 0.0
	while not h._opened.has(v) and t < 30.0:
		await _wait(0.1)
		t += 0.1
	print("[heist A] doors gave after B's shots: %s, health %d, bags here %d" % [h._opened.has(v), v.health, h.bags.size()])
	t = 0.0
	while h.bags.size() > 3 and t < 20.0:
		await _wait(0.1)
		t += 0.1
	await _wait(1.0)
	var left := 0
	for b in h.bags.values():
		if is_instance_valid(b):
			left += 1
	print("[heist A] bags left here after B grabbed some: %d" % left)
	t = 0.0
	while h.stash_ready() and t < 20.0:
		await _wait(0.1)
		t += 0.1
	await _wait(0.5)
	print("[heist A] stash cleaned out by B: %s, crates shown %s" % [not h.stash_ready(), Game.city.stash_crates.visible])


func _guest() -> void:
	var h = Game.story.heists
	var p = Game.player
	var t := 0.0
	while _van() == null and t < 20.0:
		await _wait(0.1)
		t += 0.1
	var v = _van()
	print("[heist B] I see the van: %s (key %s, puppet %s, on my map %s)" % [v != null, v.net_key if v else "", v.net_puppet if v else false, Game.city.landmarks.any(func(l): return l.kind == "van")])
	await _wait(1.0)
	p.global_position = v.global_position + v.global_transform.basis.x * 4.0 + Vector3.UP * 0.4
	for k in 3:
		v.take_damage(100.0, p)
		await _wait(0.3)
	t = 0.0
	while not h._opened.has(v) and t < 10.0:
		await _wait(0.1)
		t += 0.1
	print("[heist B] doors gave: %s, bags here %d, my stars %d" % [h._opened.has(v), h.bags.size(), Game.stars()])
	await _wait(1.5)
	var m0: int = Game.money
	var n := 0
	for id in h.bags.keys():
		var b = h.bags.get(id)
		if n < 3 and b != null and is_instance_valid(b):
			p.global_position = b.global_position
			await _wait(0.35)
			n += 1
	print("[heist B] grabbed 3 bags: +$%d, %d left" % [Game.money - m0, h.bags.size()])
	if "shots" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute("user://shots")
		get_viewport().get_texture().get_image().save_png("user://shots/113_online_van.png")
	await _wait(1.0)
	h.stash_taken()
	Net.stash_taken()
	print("[heist B] cleaned out the stash")
	await _wait(3.0)
	print("[heist B] the host's time and weather here: %02d:%02d, rain coming %s, darkness %.2f" % [int(Game.clock), int(fmod(Game.clock, 1.0) * 60.0), Game.sky.rain_target > 0.0, Game.darkness])


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
