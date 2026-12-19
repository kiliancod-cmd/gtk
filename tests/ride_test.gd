extends Node
## Online test: two convicts share a car. Start a host and one client:
##   godot --headless --path . -- host name=A nettest=ride players=2
##   godot --path . -- join=127.0.0.1 name=B nettest=ride players=2 [shots]
## A gets in parked car 1 and B rides along. A drives off with B beside them;
## B shoots out of the window (across the car: the car mustn't be hit), gets
## out and back in. Then A gets out and B slides over and drives.

var me := ""
var said: Array = []


func _ready() -> void:
	me = Net.my_name
	Game.message.connect(func(t): said.append(t))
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
	var car = Net.vehicles["park1"]
	if Net.is_host:
		await _driver(car)
	else:
		await _rider(car)
	print("[ride %s] DONE" % me)
	await _wait(2.0)
	get_tree().quit()


func _driver(car) -> void:
	var p = Game.player
	car.set_meta("unlocked", true)
	p.global_position = car.global_position - car.global_transform.basis.x * 2.4 + Vector3.UP * 0.3
	await _wait(0.3)
	p.enter_vehicle(car)
	print("[ride A] driving park1: %s" % (p.vehicle == car))
	var t := 0.0
	while Net.rider_of(car) == null and t < 20.0:
		await _wait(0.1)
		t += 0.1
	var r = Net.rider_of(car)
	print("[ride A] rider: %s (after %.1f s), told: %s" % [r.player_name if r else "none", t, said.filter(func(x): return "beside you" in x)])
	await _wait(1.0)
	var start: Vector3 = car.global_position
	Input.action_press("forward")
	await _wait(3.0)
	Input.action_release("forward")
	Input.action_press("back")
	await _wait(1.6)
	Input.action_release("back")
	await _wait(1.0)
	print("[ride A] drove %.0f m with %s beside me" % [start.distance_to(car.global_position), Net.rider_of(car).player_name if Net.rider_of(car) else "nobody"])
	# B shoots, gets out and back in
	await _wait(6.0)
	print("[ride A] car health after B's shots out of the window: %.0f" % car.health)
	p.exit_vehicle()
	print("[ride A] got out; on foot=%s" % (p.vehicle == null))
	t = 0.0
	while car.net_owner != Net.puppets.keys()[0] and t < 15.0:
		await _wait(0.1)
		t += 0.1
	var at: Vector3 = car.global_position
	await _wait(4.0)
	print("[ride A] B took the wheel: owner is B=%s, puppet=%s, car moved %.0f m while B drove" % [car.net_owner == Net.puppets.keys()[0], car.net_puppet, at.distance_to(car.global_position)])


func _rider(car) -> void:
	var p = Game.player
	p.add_weapon("glock", 30)
	var t := 0.0
	while Net.driver_of(car) == null and t < 20.0:
		await _wait(0.1)
		t += 0.1
	p.global_position = car.global_position + car.global_transform.basis.x * 2.6 + Vector3.UP * 0.3
	await _wait(0.3)
	print("[ride B] next to A's car: hint '%s'" % p.hint())
	p._try_enter()
	await _wait(0.3)
	print("[ride B] riding=%s, vehicle=%s, hint '%s'" % [p.ride == car, p.vehicle, p.hint()])
	await _wait(1.0)
	var start: Vector3 = car.global_position
	await _wait(3.5)
	print("[ride B] car moved %.0f m; I'm %.2f m from my seat, hidden=%s" % [start.distance_to(car.global_position), p.global_position.distance_to(p._ride_spot(car)), not p.visible])
	await _shot("90_riding")
	await _wait(2.5)
	# Shoot out of the window, across the car (to the driver's side)
	Game.cam_rig.yaw = car.global_rotation.y + PI / 2
	Game.cam_rig.pitch = -0.05
	await _wait(0.2)
	var ammo: int = p.weapon().ammo
	for k in 3:
		p.cooldown = 0.0
		p._shoot(p.weapon())
		await _wait(0.3)
	print("[ride B] fired %d shots out of the window (weapon %s)" % [ammo - p.weapon().ammo, p.weapon().id])
	await _shot("91_drive_by")
	# Out and back in
	p.exit_vehicle()
	await _wait(0.3)
	var side: float = (p.global_position - car.global_position).dot(car.global_transform.basis.x)
	print("[ride B] got out: ride=%s, visible=%s, on the passenger side=%s (%.1f m)" % [p.ride, p.visible, side > 1.0, side])
	p._try_enter()
	await _wait(0.3)
	print("[ride B] back in: %s" % (p.ride == car))
	# Wait for A to get out, then take the wheel
	t = 0.0
	while Net.driver_of(car) != null and t < 15.0:
		await _wait(0.1)
		t += 0.1
	await _wait(0.2)
	print("[ride B] A got out: hint '%s'" % p.hint())
	Input.action_press("interact")
	await _wait(0.1)
	Input.action_release("interact")
	await _wait(0.3)
	print("[ride B] took the wheel: driving=%s, ride=%s, owner me=%s" % [p.vehicle == car, p.ride, car.net_owner == Net.my_id()])
	Input.action_press("forward")
	await _wait(3.0)
	Input.action_release("forward")


func _shot(name: String) -> void:
	if not "shots" in OS.get_cmdline_user_args():
		return
	Game.hud.help_l.visible = false
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("user://shots")
	get_viewport().get_texture().get_image().save_png("user://shots/%s.png" % name)


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
