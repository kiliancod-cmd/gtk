extends Node
## Screenshots of every part of the interface: the start menu, the HUD on foot
## and in a car, messages, a menu, prompts, big text, the radio (cops), the
## pause menu and settings, all keys (F1), the big map, lock picking and a
## progress bar, getting hurt, night.
##   godot --path . res://tests/ui_test.tscn -- shots     (pictures 130_ ...)

const Car = preload("res://scripts/car.gd")

var main: Node
var shots := false


func _ready() -> void:
	shots = "shots" in OS.get_cmdline_user_args()
	# The start menu
	var menu = load("res://menu.tscn").instantiate()
	add_child(menu)
	await _wait(0.8)
	print("[ui] start menu: team buttons %d, name field %s" % [menu.team_b.size(), menu.name_e != null])
	await _shot("130_start_menu")
	menu.queue_free()
	await _wait(0.2)

	Net.my_team = "robber"
	main = load("res://main.tscn").instantiate()
	add_child(main)
	await _wait(1.5)
	var p = Game.player
	var hud = Game.hud
	Game.money = 1250
	await _wait(1.0)
	print("[ui] controls card shown=%s, card team '%s'" % [hud.help_l.visible, hud.team_l.text])
	await _shot("131_start_hud")
	hud.help_l.visible = false

	# Messages, stars, big text
	Game.heat = 2.4
	Game.say("+$350 Rusty took the car off your hands")
	Game.say("\"Pleasure doing business. I never saw you.\"")
	Game.say("-$200 for the respray")
	Game.say("Siren on")
	Game.say("Siren on")
	Game.say("RADIO: Mugging, Cedar Ave & 8th St.")
	hud.big_text("STASH STOLEN", 3.0)
	await _wait(0.6)
	print("[ui] feed: %d cards (the same message twice counts up: '%s')" % [hud.feed.get_child_count(), hud.feed.get_child(hud.feed.get_child_count() - 2).get_meta("label").text])
	await _shot("132_messages")
	await _wait(3.0)

	# A menu on the left and a prompt: the hideout garage on foot
	var est = Game.story.estate
	est.set_owner_of(0, est.me(), "you")
	est.garage = [{"kind": "sedan", "paint": Color(0.7, 0.1, 0.1), "health": 100.0, "name": "Sedan"}]
	p.global_position = est.garage_spot(0) + Vector3(0, 0, 3.0)
	await _wait(0.8)
	print("[ui] menu shown=%s, prompt '%s'" % [hud.shop_l.visible, p.hint()])
	await _shot("133_menu")

	# Hurt, low health, lock picking and a progress bar
	p.health = 24.0
	hud.flash_damage()
	hud.set_lockpick(0.42, 0.55, 0.14, 1, 3)
	await _wait(0.15)
	await _shot("134_hurt_pick")
	hud.set_lockpick(-1.0, 0, 0, 0, 0)
	hud.set_progress(0.6, "Filling a bag   3 of 5")
	await _wait(0.15)
	await _shot("134b_progress")
	hud.set_progress(-1.0, "")
	p.health = 100.0

	# In a car
	var car := Car.new()
	car.position = Game.city.corner_pos(Vector2i(3, 5)) + Vector3(3.0, 0.3, 14.0)
	main.add_child(car)
	await _wait(0.3)
	p.global_position = car.global_position + Vector3(2.5, 0, 0)
	p.enter_vehicle(car)
	Input.action_press("forward")
	await _wait(2.5)
	Input.action_release("forward")
	print("[ui] in the car: '%s' '%s'" % [hud.weapon_l.text, hud.detail_l.text])
	await _shot("135_car")
	p.exit_vehicle()
	await _wait(0.5)

	# Pause menu, settings, all keys, the map
	hud.pause_menu.open()
	await _wait(0.3)
	await _shot("136_pause")
	hud.pause_menu._show_settings()
	await _wait(0.3)
	await _shot("137_settings")
	hud.pause_menu.close()
	hud.toggle_keys()
	await _wait(0.3)
	await _shot("138_keys")
	hud.toggle_keys()
	hud.toggle_map()
	await _wait(0.6)
	await _shot("139_map")
	hud.toggle_map()

	# A cop with a radio call
	Game.heat = 0.0
	Net.my_team = "cop"
	Game.story.dispatch("Armed robbery", Game.city.corner_pos(Vector2i(6, 6)), "a masked man")
	hud.big_text("ON DUTY", 3.0)
	await _wait(0.8)
	print("[ui] cop: radio shown=%s, team '%s', duty shown=%s" % [hud.radio_box.visible, hud.team_l.text, hud.duty_pill.visible])
	await _shot("140_cop")

	# Night
	Game.clock = 23.0
	await _wait(1.5)
	await _shot("141_night")
	print("[ui] DONE")
	get_tree().quit()


func _shot(name: String) -> void:
	if not shots:
		return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("user://shots")
	get_viewport().get_texture().get_image().save_png("user://shots/%s.png" % name)


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
