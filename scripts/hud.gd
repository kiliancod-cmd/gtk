extends CanvasLayer
## On-screen display: money, wanted stars, health and armour, weapon,
## prompts, messages, robbery progress, the police radio, the menus on the
## left (gun shop, your stash, the hangar, the interrogation room), the
## lock-picking game, minimap and the controls card.

const HELP := """CONTROLS  (H to hide)
WASD  move / drive        Shift  sprint
Mouse  look / aim          Space  jump / handbrake
Left click  shoot / punch   Right click  aim
1-5 / wheel  switch weapons (1-5 also run the menus)
E  rob a person (stand in front of them)
Shops: walk in, aim a gun at the clerk, keep aiming
Houses: hold E at the front door to break in
Parked cars are locked: F when the pin is in the green
Cubeburg Arms: 1-5 buy guns, ammo, armour, lock pick
Dealer / airfield: E buys, F steals
Your property: 1-4 the stash.  Hangar: 1-5
X  hands up (give yourself up)
Cops: hold E to cuff a robber who gave up,
        F puts them in the car, drive to BOOKING,
        E there to interrogate them (1-4)
F  get in / out of cars, planes, jets and tanks
Plane:  Shift more power, Ctrl less power
        W nose down, S nose up, A/D turn, Q/E rudder
        Mouse looks around. Fast on the runway? Hold S
Jet:  like the plane; full power = afterburner
        Left click cannon, right click missiles
Tank:  WASD drive, mouse aims the gun, click fires
Esc  free the mouse"""

var money_l: Label
var stars_l: Label
var team_l: Label
var health_bar: ProgressBar
var weapon_l: Label
var prompt_l: Label
var big_l: Label
var feed: VBoxContainer
var help_l: Label
var cross: Label
var prog_box: VBoxContainer
var prog_bar: ProgressBar
var prog_l: Label
var hurt: ColorRect
var map_cam: Camera3D
var map_view: SubViewport
var _map_frame := 0
var shown_money := 0.0
var online_l: Label
var _online_t := 0.0
var armour_bar: ProgressBar
var radio_l: Label
var shop_l: Label
var flash_r: ColorRect
var pick_box: Control
var pick_zone: ColorRect
var pick_pin: ColorRect
var pick_l: Label


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	hurt = ColorRect.new()
	hurt.color = Color(0.8, 0, 0, 0)
	hurt.set_anchors_preset(Control.PRESET_FULL_RECT)
	hurt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hurt)

	money_l = _label(root, 40, Color(0.45, 0.95, 0.5))
	money_l.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_place(money_l, Vector2(-360, 20), Vector2(330, 50))
	money_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	stars_l = _label(root, 40, Color(1, 0.85, 0.2))
	stars_l.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_place(stars_l, Vector2(-360, 70), Vector2(330, 50))
	stars_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	team_l = _label(root, 22, Color.WHITE)
	team_l.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_place(team_l, Vector2(30, -150), Vector2(500, 32))

	health_bar = ProgressBar.new()
	health_bar.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_place(health_bar, Vector2(30, -70), Vector2(300, 22))
	health_bar.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.85, 0.2, 0.25)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.55)
	health_bar.add_theme_stylebox_override("fill", fill)
	health_bar.add_theme_stylebox_override("background", bg)
	root.add_child(health_bar)

	armour_bar = ProgressBar.new()
	armour_bar.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_place(armour_bar, Vector2(30, -44), Vector2(300, 10))
	armour_bar.show_percentage = false
	var afill := StyleBoxFlat.new()
	afill.bg_color = Color(0.35, 0.6, 1.0)
	armour_bar.add_theme_stylebox_override("fill", afill)
	armour_bar.add_theme_stylebox_override("background", bg)
	root.add_child(armour_bar)

	radio_l = _label(root, 22, Color(1.0, 0.62, 0.55))
	radio_l.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_place(radio_l, Vector2(-450, 44), Vector2(900, 30))
	radio_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	shop_l = _label(root, 22, Color(1, 0.92, 0.8))
	shop_l.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	_place(shop_l, Vector2(30, -150), Vector2(440, 300))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.05, 0.04, 0.8)
	sb.set_content_margin_all(16)
	sb.set_corner_radius_all(8)
	shop_l.add_theme_stylebox_override("normal", sb)
	shop_l.visible = false

	flash_r = ColorRect.new()
	flash_r.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash_r.color = Color(1, 1, 1, 0)
	root.add_child(flash_r)

	# Lock picking: a bar with a green zone and a pin sweeping across it
	pick_box = Control.new()
	pick_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_place(pick_box, Vector2(-220, -250), Vector2(440, 70))
	pick_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(pick_box)
	var back := ColorRect.new()
	back.color = Color(0.1, 0.1, 0.12, 0.85)
	back.position = Vector2(0, 36)
	back.size = Vector2(440, 26)
	pick_box.add_child(back)
	pick_zone = ColorRect.new()
	pick_zone.color = Color(0.3, 0.85, 0.35)
	pick_zone.position = Vector2(0, 38)
	pick_zone.size = Vector2(40, 22)
	pick_box.add_child(pick_zone)
	pick_pin = ColorRect.new()
	pick_pin.color = Color(1, 0.95, 0.6)
	pick_pin.position = Vector2(0, 32)
	pick_pin.size = Vector2(5, 34)
	pick_box.add_child(pick_pin)
	pick_l = _label(pick_box, 22, Color.WHITE)
	pick_l.position = Vector2(0, 0)
	pick_l.size = Vector2(440, 30)
	pick_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pick_box.visible = false

	weapon_l = _label(root, 24, Color.WHITE)
	weapon_l.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_place(weapon_l, Vector2(30, -112), Vector2(500, 36))

	prompt_l = _label(root, 26, Color(1, 1, 0.85))
	prompt_l.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_place(prompt_l, Vector2(-400, -140), Vector2(800, 40))
	prompt_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	online_l = _label(root, 20, Color(0.85, 0.95, 1.0))
	online_l.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_place(online_l, Vector2(-450, 14), Vector2(900, 30))
	online_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	online_l.visible = false

	big_l = _label(root, 84, Color(0.95, 0.25, 0.2))
	big_l.set_anchors_preset(Control.PRESET_CENTER)
	_place(big_l, Vector2(-500, -120), Vector2(1000, 120))
	big_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	big_l.modulate.a = 0.0

	cross = _label(root, 30, Color(1, 1, 1, 0.85))
	cross.text = "+"
	cross.set_anchors_preset(Control.PRESET_CENTER)
	_place(cross, Vector2(-20, -22), Vector2(40, 40))
	cross.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	feed = VBoxContainer.new()
	feed.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_place(feed, Vector2(-460, 130), Vector2(430, 300))
	feed.alignment = BoxContainer.ALIGNMENT_BEGIN
	feed.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(feed)

	help_l = _label(root, 18, Color.WHITE)
	help_l.text = HELP
	help_l.position = Vector2(24, 20)
	var hb := StyleBoxFlat.new()
	hb.bg_color = Color(0.05, 0.06, 0.1, 0.7)
	hb.set_content_margin_all(14)
	hb.set_corner_radius_all(8)
	help_l.add_theme_stylebox_override("normal", hb)

	prog_box = VBoxContainer.new()
	prog_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_place(prog_box, Vector2(-220, -230), Vector2(440, 70))
	root.add_child(prog_box)
	prog_l = _label(prog_box, 22, Color.WHITE)
	prog_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prog_bar = ProgressBar.new()
	prog_bar.custom_minimum_size = Vector2(440, 18)
	prog_bar.show_percentage = false
	prog_bar.max_value = 1.0
	var pf := StyleBoxFlat.new()
	pf.bg_color = Color(0.4, 0.9, 0.45)
	prog_bar.add_theme_stylebox_override("fill", pf)
	prog_bar.add_theme_stylebox_override("background", bg)
	prog_box.add_child(prog_bar)
	prog_box.visible = false

	_minimap(root)
	get_tree().create_timer(25.0).timeout.connect(help_l.hide)
	Game.message.connect(_on_message)


func _place(c: Control, pos: Vector2, size: Vector2) -> void:
	c.offset_left = pos.x
	c.offset_top = pos.y
	c.offset_right = pos.x + size.x
	c.offset_bottom = pos.y + size.y


func _label(parent: Node, size: int, c: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", maxi(4, size / 6))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _minimap(root: Control) -> void:
	var frame := PanelContainer.new()
	frame.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_place(frame, Vector2(-270, -270), Vector2(240, 240))
	var fs := StyleBoxFlat.new()
	fs.bg_color = Color(0, 0, 0, 0.6)
	fs.set_border_width_all(3)
	fs.border_color = Color(0.95, 0.95, 0.95, 0.8)
	fs.set_content_margin_all(3)
	frame.add_theme_stylebox_override("panel", fs)
	root.add_child(frame)
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.custom_minimum_size = Vector2(234, 234)
	frame.add_child(svc)
	var sv := SubViewport.new()
	sv.size = Vector2i(234, 234)
	# The minimap is a second camera: draw it every third frame, without
	# shadows, fog or ambient occlusion
	sv.render_target_update_mode = SubViewport.UPDATE_ONCE
	sv.positional_shadow_atlas_size = 0
	map_view = sv
	svc.add_child(sv)
	map_cam = Camera3D.new()
	map_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	map_cam.size = 140.0
	map_cam.far = 900.0
	var menv := Environment.new()
	menv.background_mode = Environment.BG_COLOR
	menv.background_color = Color(0.55, 0.7, 0.5)
	menv.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	menv.ambient_light_color = Color(0.9, 0.9, 0.9)
	menv.ambient_light_energy = 1.0
	map_cam.environment = menv
	sv.add_child(map_cam)
	var arrow := _label(frame, 26, Color(1, 0.3, 0.2))
	arrow.text = "▲"
	arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func _process(delta: float) -> void:
	var p := Game.player
	if p == null:
		return
	shown_money = move_toward(shown_money, Game.money, maxf(absf(Game.money - shown_money) * 6.0, 40.0) * delta)
	money_l.text = "$%s" % _commas(int(shown_money))
	var s := Game.stars()
	var flash := Game.now() - Game.last_crime < 3.0 and int(Game.now() * 4.0) % 2 == 0
	var lobby: bool = Net.active and Net.phase == "lobby"
	team_l.text = "POLICE" if Net.my_team == "cop" else "CONVICT"
	team_l.add_theme_color_override("font_color", Color(0.45, 0.65, 1.0) if Net.my_team == "cop" else Color(1.0, 0.45, 0.35))
	money_l.visible = not lobby
	stars_l.visible = not lobby
	armour_bar.visible = Game.armour > 0.0
	armour_bar.value = Game.armour
	var story = Game.story
	radio_l.text = story.dispatch_line() if story and Net.my_team == "cop" else ""
	var menu: String = story.panel() if story != null else ""
	shop_l.visible = menu != ""
	if shop_l.visible:
		shop_l.text = menu
		shop_l.size.y = 0.0
	flash_r.color.a = move_toward(flash_r.color.a, 0.0, delta * 0.8)
	if lobby:
		stars_l.text = ""
	elif Net.my_team == "cop":
		stars_l.text = "ON DUTY"
		stars_l.add_theme_color_override("font_color", Color(0.45, 0.65, 1.0))
	else:
		stars_l.text = "★".repeat(s) + "☆".repeat(5 - s)
		stars_l.modulate = Color(1, 1, 1, 0.35 if flash else 1.0)
	health_bar.value = p.health
	cross.visible = (p.vehicle == null or p.vehicle.has_method("is_tank")) and not p.dead
	if p.vehicle and p.vehicle.has_method("is_plane"):
		var v: Node3D = p.vehicle
		var stall := "   STALL" if not v.is_on_floor() and v.speed < v.stall_v + 3.0 else ""
		var ab := "   AFTERBURNER" if v.get("afterburner") else ""
		weapon_l.text = "%s   throttle %d%%   %d km/h   altitude %d m%s%s" % [v.kind_name(), int(v.throttle * 100.0), int(v.speed * 3.6), int(v.global_position.y), ab, stall]
	elif p.vehicle and p.vehicle.has_method("is_tank"):
		var t: Node3D = p.vehicle
		var gun := "gun ready" if t.reload <= 0.0 else "loading %.1f s" % t.reload
		weapon_l.text = "Tank   %d km/h   %s   armour %d%%" % [int(absf(t.speed) * 3.6), gun, int(maxf(t.health, 0.0) / 9.0)]
	elif p.vehicle:
		var c: Node3D = p.vehicle
		weapon_l.text = "%s   %d km/h   %s   %d rpm" % [c.kind_name(), int(absf(c.speed) * 3.6), c.gear_name(), int(roundf(c.rpm / 50.0) * 50.0)]
	else:
		var w: Dictionary = p.weapon()
		if p.reloading > 0.0:
			weapon_l.text = "%s   reloading   %d" % [w.name, w.ammo]
		elif w.kind == "melee":
			weapon_l.text = w.name
		elif w.clip > 0:
			weapon_l.text = "%s   %s   %d" % [w.name, "▮".repeat(w.loaded) + "▯".repeat(w.clip - w.loaded), w.ammo]
		else:
			weapon_l.text = "%s   %d" % [w.name, w.ammo]
	prompt_l.text = p.hint()
	if Input.is_action_just_pressed("help"):
		help_l.visible = not help_l.visible
	hurt.color.a = move_toward(hurt.color.a, 0.0, delta * 1.2)
	_online_t -= delta
	if _online_t <= 0.0:
		_online_t = 1.0
		online_l.visible = Net.active
		if Net.active:
			var t := "ONLINE   " + Net.player_names()
			if Net.is_host:
				var addr: Dictionary = Net.my_addresses()
				var a: Array = addr.tailscale if addr.tailscale.size() > 0 else addr.lan
				if a.size() > 0:
					t += "      join address: %s" % a[0]
			online_l.text = t
	# Minimap camera hovers above the player, rotated with the view
	_map_frame += 1
	if _map_frame % 3 == 0:
		map_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	var body := Game.player_body()
	map_cam.global_transform = Transform3D(
		Basis(Vector3.UP, Game.cam_rig.yaw) * Basis(Vector3.RIGHT, -PI / 2),
		Vector3(body.global_position.x, body.global_position.y + 200.0, body.global_position.z))


func _commas(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


func _on_message(text: String) -> void:
	if text == "":
		return
	var l := _label(feed, 22, Color.WHITE)
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 430
	if feed.get_child_count() > 6:
		feed.get_child(0).queue_free()
	var tw := create_tween()
	tw.tween_interval(4.0)
	tw.tween_property(l, "modulate:a", 0.0, 1.0)
	tw.tween_callback(l.queue_free)


func flash_damage() -> void:
	hurt.color.a = 0.35


## The whole screen lights up in colour c, then fades.
func flash(c: Color, a: float) -> void:
	flash_r.color = Color(c.r, c.g, c.b, a)


## The lock-picking game (pos < 0 hides it). All positions 0..1.
func set_lockpick(pos: float, zone: float, width: float, hits: int, need: int) -> void:
	pick_box.visible = pos >= 0.0
	if pos < 0.0:
		return
	pick_zone.position.x = (zone - width * 0.5) * 440.0
	pick_zone.size.x = width * 440.0
	pick_pin.position.x = pos * 440.0 - 2.5
	pick_l.text = "Picking the lock   %s   F when the pin is in the green" % ("●".repeat(hits) + "○".repeat(need - hits))


func big_text(text: String, secs: float) -> void:
	big_l.text = text
	var tw := create_tween()
	tw.tween_property(big_l, "modulate:a", 1.0, 0.3)
	tw.tween_interval(secs)
	tw.tween_property(big_l, "modulate:a", 0.0, 0.6)


func set_progress(v: float, text: String) -> void:
	prog_box.visible = v >= 0.0
	prog_bar.value = v
	prog_l.text = text
