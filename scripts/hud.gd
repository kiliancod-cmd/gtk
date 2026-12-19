extends CanvasLayer
## On-screen display: money, wanted stars, health and armour, weapon,
## prompts, messages, robbery progress, the police radio, the menus on the
## left (gun shop, realtor, plane shop, your stash, a dealer, the hangar, the
## interrogation room), the lock-picking game, the minimap with landmark
## icons, the big map (M), the short controls card (H) and every key (F1).

const MapIcons = preload("res://scripts/map_icons.gd")
const ItemBar = preload("res://scripts/item_bar.gd")
const PauseMenu = preload("res://scripts/pause_menu.gd")

const HELP := """CONTROLS  (H to hide)     F1  every key     M  map
WASD  move / drive        Shift  sprint
Mouse  look / aim          Space  jump / handbrake
Left click  shoot / punch   Right click  aim
1-5 / wheel  switch weapons (1-5 also run the menus)
E  rob a person (stand in front of them)
Shops: walk in, aim a gun at the clerk, keep aiming
Houses: hold E at the front door to break in
Parked cars are locked: F when the pin is in the green
Cubeburg Arms: 1-5 buy guns, ammo, armour, lock pick
Car dealer: E buys, F steals.  Realtor, plane shop: 1-3
Your hideout or a street dealer: 1-4.  Hangar: 1-5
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
Helicopter:  Shift / Ctrl up / down, WASD fly, Q/E slide
Stolen car? Sell it at Rusty's Auto (S on the map): E
Cops in a police car: Q  siren and lights
Esc  game menu (settings, main menu)"""

## Every key, for the F1 screen: two columns of [heading, [key, what]...].
const KEYS := [
	[
		["ON FOOT", [["W A S D", "move"], ["Shift", "sprint"], ["Space", "jump"], ["Mouse", "look and aim"],
			["Left click", "shoot / punch (hold for the AR-15)"], ["Right click", "aim"], ["1 to 5, wheel", "switch weapons"],
			["F", "get in / out of a car, plane, jet or tank"], ["E at a seat or bed", "sit or lie down (E or a step: get up)"]]],
		["CARS", [["W / S", "gas / brake, hold S to reverse"], ["A / D", "steer"], ["Space", "handbrake"], ["F", "get out"],
			["Q", "cops: siren and lights on / off"], ["E at Rusty's Auto", "convicts: sell a stolen car"],
			["F by a teammate's car", "online: ride along (mouse shoots out of the window)"]]],
		["PLANES AND JETS", [["Shift / Ctrl", "more / less power"], ["S / W", "nose up / nose down"], ["A / D", "bank left / right"],
			["Q / E", "rudder"], ["Arrow up / down", "nose down / up too"], ["Mouse", "look around"],
			["Left click", "rockets (jet: cannon)"], ["Right click", "jet: missiles"], ["F", "bail out (jet: eject)"]]],
		["TANK", [["W A S D", "drive and turn"], ["Mouse", "aim the gun"], ["Left click", "fire"]]],
		["HELICOPTER", [["Shift / Ctrl", "climb / sink"], ["W S / A D", "fly forward and back / turn"], ["Q / E", "slide sideways"]]],
	],
	[
		["CONVICTS", [["E", "rob the person in front of you (gun out)"], ["Aim at a clerk", "hold up a shop"],
			["Hold E at a door", "break into a house"], ["F at a parked car", "pick the lock (F in the green)"],
			["X", "hands up, give yourself up"], ["Space", "hold out when questioned"],
			["Aim at the bank teller", "the vault opens: hold E inside"], ["Hold E at the crates", "the dealers' stash (cops: seize it)"]]],
		["COPS", [["Hold E", "handcuff someone who gave up"], ["F by a car", "put them in the back"],
			["E at the booking bay", "go and question them"], ["1 to 4", "in the interrogation room"],
			["E at a dealer", "bust a drug dealer"], ["1 to 5 at the counter", "station quartermaster: gear by rank"]]],
		["SHOPS AND PLACES", [["1 to 5", "Cubeburg Arms: guns, ammo, armour, lock pick"], ["E / F", "car dealer: buy / steal"],
			["1 to 3", "Cubeburg Realty: buy a hideout"], ["1 to 3", "Cubeburg Aviation: buy a plane"],
			["1 to 4", "your hideout or a street dealer: drugs"], ["1 to 5", "private hangar"],
			["1 to 5 outside your place", "your garage: keep, respray, take out"]]],
		["SCREEN", [["M", "big map"], ["F1", "this list"], ["H", "short controls card"], ["Esc", "game menu: settings, main menu"],
			["Enter", "host: start the game (waiting room)"]]],
	],
]
const MAP_CENTER := Vector2(235.0, 355.0)   # what the big map covers (x, z) ...
const MAP_SIZE := 890.0                     # ... and how many metres across

var money_l: Label
var stars_l: Label
var team_l: Label
var safety_l: Label           # city safety, and the bounty on a wanted convict
var clock_l: Label            # time of day and the weather, over the minimap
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
var keys_panel: PanelContainer
var map_panel: Control
var map_cam_full: Camera3D
var map_view_full: SubViewport
var map_tex: TextureRect
var _map_redraw := 0.0
var item_bar: Control
var pause_menu: CanvasLayer
var fps_l: Label
var alert_l: Label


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

	safety_l = _label(root, 18, Color(0.85, 0.88, 0.92))
	safety_l.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_place(safety_l, Vector2(30, -182), Vector2(560, 28))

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
	_place(prompt_l, Vector2(-520, -180), Vector2(1040, 80))
	prompt_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	prompt_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # long prompts wrap upwards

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

	# The item bar: what you carry, along the bottom
	item_bar = ItemBar.new()
	item_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_place(item_bar, Vector2(0, -92), Vector2(0, 0))
	root.add_child(item_bar)

	# Cops: a real player committing a crime gets a banner, not just a line
	alert_l = _label(root, 30, Color(0.9, 0.65, 1.0))
	alert_l.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_place(alert_l, Vector2(-450, 80), Vector2(900, 80))
	alert_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var ab := StyleBoxFlat.new()
	ab.bg_color = Color(0.2, 0.05, 0.3, 0.78)
	ab.set_corner_radius_all(8)
	ab.set_content_margin_all(8)
	ab.border_color = Color(0.8, 0.45, 1.0)
	ab.set_border_width_all(2)
	alert_l.add_theme_stylebox_override("normal", ab)
	alert_l.modulate.a = 0.0

	fps_l = _label(root, 18, Color(0.8, 1.0, 0.8))
	fps_l.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_place(fps_l, Vector2(8, 2), Vector2(120, 24))
	fps_l.visible = false

	pause_menu = PauseMenu.new()
	add_child(pause_menu)

	_minimap(root)
	_big_map(root)
	_keys_screen(root)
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
	clock_l = _label(root, 18, Color(0.92, 0.92, 0.95))
	clock_l.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	clock_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_place(clock_l, Vector2(-300, -302), Vector2(270, 28))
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
	var icons := MapIcons.new()
	icons.mini_size = map_cam.size
	frame.add_child(icons)
	var arrow := _label(frame, 26, Color(1, 0.3, 0.2))
	arrow.text = "▲"
	arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


## The big map (M): the whole world seen from high above, north up, with
## every landmark, the players and a legend.
func _big_map(root: Control) -> void:
	map_panel = Control.new()
	map_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	map_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_panel.visible = false
	root.add_child(map_panel)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.04, 0.06, 0.88)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_panel.add_child(dim)
	var sv := SubViewport.new()
	sv.size = Vector2i(1024, 1024)
	sv.render_target_update_mode = SubViewport.UPDATE_DISABLED
	sv.positional_shadow_atlas_size = 0
	map_view_full = sv
	map_panel.add_child(sv)
	map_cam_full = Camera3D.new()
	map_cam_full.projection = Camera3D.PROJECTION_ORTHOGONAL
	map_cam_full.size = MAP_SIZE
	map_cam_full.near = 1.0
	map_cam_full.far = 700.0
	map_cam_full.environment = map_cam.environment
	map_cam_full.transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(MAP_CENTER.x, 400.0, MAP_CENTER.y))
	sv.add_child(map_cam_full)
	map_tex = TextureRect.new()
	map_tex.texture = sv.get_texture()
	map_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	map_tex.stretch_mode = TextureRect.STRETCH_SCALE
	map_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_panel.add_child(map_tex)
	var icons := MapIcons.new()
	icons.full = true
	icons.world_center = MAP_CENTER
	icons.world_size = MAP_SIZE
	icons.set_anchors_preset(Control.PRESET_FULL_RECT)
	map_tex.add_child(icons)
	var title := _label(map_panel, 30, Color.WHITE)
	title.text = "CUBEBURG          M  close"
	title.position = Vector2(40, 24)
	# Legend
	var lines: Array = []
	for k in MapIcons.KINDS:
		lines.append(k)
	var legend := Control.new()
	legend.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_place(legend, Vector2(-330, 90), Vector2(300, 560))
	legend.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_panel.add_child(legend)
	legend.draw.connect(func():
		var font := ThemeDB.fallback_font
		var y := 0.0
		for k in lines:
			var spec: Array = MapIcons.KINDS[k]
			if k == "shop":
				legend.draw_circle(Vector2(12, y + 12), 4.5, Color(0, 0, 0))
				legend.draw_circle(Vector2(12, y + 12), 3.2, spec[0])
				legend.draw_string(font, Vector2(32, y + 18), spec[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(1, 1, 1))
				y += 30.0
				continue
			legend.draw_circle(Vector2(12, y + 12), 11.0, Color(0, 0, 0))
			legend.draw_circle(Vector2(12, y + 12), 9.5, spec[0])
			var s: String = spec[1]
			legend.draw_string(font, Vector2(12 - font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x * 0.5, y + 17), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.05, 0.05, 0.08))
			legend.draw_string(font, Vector2(32, y + 18), spec[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(1, 1, 1))
			y += 30.0
		legend.draw_rect(Rect2(Vector2(9, y + 9), Vector2(6, 6)), MapIcons.HOUSE)
		legend.draw_string(font, Vector2(32, y + 18), "House you can break into", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(1, 1, 1))
		y += 30.0
		legend.draw_colored_polygon(PackedVector2Array([Vector2(12, y + 2), Vector2(20, y + 20), Vector2(12, y + 15), Vector2(4, y + 20)]), Color(1, 0.25, 0.2))
		legend.draw_string(font, Vector2(32, y + 18), "You", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(1, 1, 1)))


## F1: every key in the game.
func _keys_screen(root: Control) -> void:
	keys_panel = PanelContainer.new()
	keys_panel.set_anchors_preset(Control.PRESET_CENTER)
	keys_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ks := StyleBoxFlat.new()
	ks.bg_color = Color(0.04, 0.05, 0.09, 0.93)
	ks.set_content_margin_all(26)
	ks.set_corner_radius_all(10)
	ks.border_color = Color(1, 1, 1, 0.25)
	ks.set_border_width_all(2)
	keys_panel.add_theme_stylebox_override("panel", ks)
	keys_panel.visible = false
	root.add_child(keys_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	keys_panel.add_child(vb)
	var head := _label(vb, 30, Color(1, 0.9, 0.5))
	head.text = "ALL KEYS          F1  close"
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 48)
	vb.add_child(cols)
	for col in KEYS:
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 18)
		grid.add_theme_constant_override("v_separation", 2)
		cols.add_child(grid)
		for sec in col:
			var h := _label(grid, 17, Color(1, 0.75, 0.4))
			h.text = sec[0]
			var gap := _label(grid, 17, Color.WHITE)
			gap.text = " "
			for kv in sec[1]:
				var k := _label(grid, 15, Color(0.7, 0.85, 1.0))
				k.text = kv[0]
				var v := _label(grid, 15, Color.WHITE)
				v.text = kv[1]
			var sp := _label(grid, 8, Color.WHITE)
			sp.text = " "
			var sp2 := _label(grid, 8, Color.WHITE)
			sp2.text = " "
	keys_panel.resized.connect(func():
		keys_panel.position = (get_viewport().get_visible_rect().size - keys_panel.size) * 0.5)


func toggle_map() -> void:
	map_panel.visible = not map_panel.visible
	if map_panel.visible:
		keys_panel.visible = false
		_map_redraw = 0.0
		_layout_map()


func toggle_keys() -> void:
	keys_panel.visible = not keys_panel.visible
	if keys_panel.visible:
		map_panel.visible = false
		keys_panel.reset_size()
		keys_panel.position = (get_viewport().get_visible_rect().size - keys_panel.size) * 0.5


func _layout_map() -> void:
	var vs := get_viewport().get_visible_rect().size
	var side := minf(vs.y - 110.0, vs.x - 420.0)
	map_tex.position = Vector2(maxf(40.0, (vs.x - 380.0 - side) * 0.5), 80.0)
	map_tex.size = Vector2(side, side)


func _process(delta: float) -> void:
	var p := Game.player
	if p == null:
		return
	shown_money = move_toward(shown_money, Game.money, maxf(absf(Game.money - shown_money) * 6.0, 40.0) * delta)
	money_l.text = "$%s" % _commas(int(shown_money))
	var s := Game.stars()
	var flash := Game.now() - Game.last_crime < 3.0 and int(Game.now() * 4.0) % 2 == 0
	var lobby: bool = Net.active and Net.phase == "lobby"
	team_l.text = ("POLICE   " + Game.story.police.rank_name().to_upper()) if Net.my_team == "cop" and Game.story else ("POLICE" if Net.my_team == "cop" else "CONVICT")
	safety_l.visible = Game.story != null and Game.story.started and not lobby
	if safety_l.visible:
		var sf: float = Game.story.police.safety
		var line := "City safety %d%%" % int(sf)
		if Net.my_team == "robber" and Net.active and s > 0:
			line += "     Bounty on you: $%s" % _commas(Game.story.police.BOUNTY[s])
		safety_l.text = line
		safety_l.add_theme_color_override("font_color", Color(0.5, 0.9, 0.55) if sf >= 70.0 else (Color(0.95, 0.85, 0.4) if sf >= 45.0 else Color(1.0, 0.45, 0.35)))
	clock_l.visible = not lobby
	var hh := int(Game.clock)
	var night := Game.darkness > 0.5
	clock_l.text = "%s%02d:%02d  %s" % ["Raining   " if Game.wet > 0.3 else "", hh, int(fmod(Game.clock, 1.0) * 60.0), "night" if night else "day"]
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
		if v.has_method("is_heli"):
			stall = ""
		var ab := "   AFTERBURNER" if v.get("afterburner") else ""
		weapon_l.text = "%s   %s %d%%   %d km/h   altitude %d m%s%s" % [v.kind_name(), "rotor" if v.has_method("is_heli") else "throttle", int(v.throttle * 100.0), int(v.speed * 3.6), int(v.global_position.y), ab, stall]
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
	if Input.is_action_just_pressed("map"):
		toggle_map()
	if Input.is_action_just_pressed("keys"):
		toggle_keys()
	if map_panel.visible:
		# The picture itself only needs drawing now and then (buildings fall down)
		_map_redraw -= delta
		if _map_redraw <= 0.0:
			_map_redraw = 4.0
			map_view_full.render_target_update_mode = SubViewport.UPDATE_ONCE
	hurt.color.a = move_toward(hurt.color.a, 0.0, delta * 1.2)
	fps_l.visible = Game.opt("show_fps")
	if fps_l.visible:
		fps_l.text = "%d FPS" % Engine.get_frames_per_second()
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


func menu_open() -> bool:
	return pause_menu != null and pause_menu.is_open()


## A big purple banner for a while (cops: a real player is up to something).
func flash_alert(text: String) -> void:
	alert_l.text = text
	alert_l.size.y = 0.0
	var tw := create_tween()
	tw.tween_property(alert_l, "modulate:a", 1.0, 0.2)
	for k in 3:
		tw.tween_property(alert_l, "modulate:a", 0.55, 0.35)
		tw.tween_property(alert_l, "modulate:a", 1.0, 0.35)
	tw.tween_interval(3.0)
	tw.tween_property(alert_l, "modulate:a", 0.0, 0.8)
	Sfx.play_ui("radio", 2.0)


func set_progress(v: float, text: String) -> void:
	prog_box.visible = v >= 0.0
	prog_bar.value = v
	prog_l.text = text
