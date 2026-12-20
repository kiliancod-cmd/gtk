extends CanvasLayer
## On-screen display: money, wanted stars, health and armour, weapon,
## prompts, messages, robbery progress, the police radio, the menus on the
## left (gun shop, realtor, plane shop, your stash, a dealer, the hangar, the
## interrogation room), the lock-picking game, the minimap with landmark
## icons, the big map (M), the short controls card (H) and every key (F1).
##
## Layout: money and wanted stars top right with the messages under them;
## your status card bottom left (team, health, armour, gun or vehicle, city
## safety); the minimap bottom right with where you are and the time above
## it; prompts bottom centre over the item bar, with key caps for the keys.

const MapIcons = preload("res://scripts/map_icons.gd")
const ItemBar = preload("res://scripts/item_bar.gd")
const PauseMenu = preload("res://scripts/pause_menu.gd")
const UI = preload("res://scripts/ui_style.gd")

## The short controls card (H) shown at the start.
const HELP_KEYS := [
	["W A S D", "move / drive"], ["Mouse", "look and aim"], ["Left click", "shoot   (right click: aim)"],
	["Shift / Space", "sprint / jump"], ["1 to 5", "switch weapons, pick from menus"],
	["F", "get in or out of a car"], ["E", "use, rob, sit down"], ["X", "hands up"],
	["M", "map of the city"], ["F1", "every key in the game"], ["Esc", "settings, main menu"], ["H", "hide this card"],
]
const FEED_MAX := 5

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
			["1 to 3", "Cubeburg Realty: buy a hideout"], ["1 to 5", "Cubeburg Aviation: buy a plane"],
			["1 to 4", "your hideout or a street dealer: drugs"], ["1 to 3", "private hangar"],
			["1 to 5 outside your place", "your garage: keep, respray, take out"]]],
		["SCREEN", [["M", "big map"], ["F1", "this list"], ["H", "short controls card"], ["Esc", "game menu: settings, main menu"],
			["Enter", "host: start the game (waiting room)"]]],
	],
]
const MAP_CENTER := Vector2(240.0, 170.0)   # what the big map covers (x, z) ...
const MAP_SIZE := 1240.0                    # ... and how many metres across

var money_l: Label
var stars_r: RichTextLabel
var duty_pill: PanelContainer
var duty_l: Label
var card: PanelContainer      # the status card, bottom left
var team_pill: PanelContainer
var team_l: Label
var safety_l: Label           # city safety
var safety_bar: ProgressBar
var bounty_l: Label           # the bounty on a wanted convict
var health_bar: ProgressBar
var health_n: Label
var armour_bar: ProgressBar
var weapon_l: Label
var detail_l: Label
var where_box: PanelContainer # where you are and the time, over the minimap
var place_l: Label
var clock_l: Label
var north: PanelContainer
var map_frame: PanelContainer
var prompt_box: PanelContainer
var prompt_r: RichTextLabel
var _prompt := "~"
var big_l: Label
var big_band: TextureRect
var feed: VBoxContainer
var help_l: PanelContainer
var cross: Control
var prog_box: PanelContainer
var prog_bar: ProgressBar
var prog_l: Label
var hurt: TextureRect
var map_cam: Camera3D
var map_view: SubViewport
var _map_frame := 0
var shown_money := 0.0
var online_box: PanelContainer
var online_l: Label
var _online_t := 0.0
var _place_t := 0.0
var radio_box: PanelContainer
var radio_r: RichTextLabel
var _radio := "~"
var shop_l: PanelContainer
var shop_r: RichTextLabel
var _shop := "~"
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
var _big_tw: Tween


## A small cross with a dot, drawn (sharper than a "+" in a font).
class Crosshair extends Control:
	func _draw() -> void:
		var c := size * 0.5
		var dirs := [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]
		for d in dirs:
			draw_line(c + d * 5.0, c + d * 13.0, Color(0, 0, 0, 0.55), 4.0)
		for d in dirs:
			draw_line(c + d * 5.5, c + d * 12.5, Color(1, 1, 1, 0.95), 2.0)
		draw_circle(c, 2.4, Color(0, 0, 0, 0.55))
		draw_circle(c, 1.4, Color(1, 1, 1, 0.95))


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Getting hurt: the edges of the screen go red
	hurt = TextureRect.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.75, 0, 0, 0))
	g.set_color(1, Color(0.75, 0, 0, 0.9))
	g.add_point(0.55, Color(0.75, 0, 0, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.05, 1.05)
	gt.width = 256
	gt.height = 256
	hurt.texture = gt
	hurt.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hurt.stretch_mode = TextureRect.STRETCH_SCALE
	hurt.set_anchors_preset(Control.PRESET_FULL_RECT)
	hurt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hurt.modulate.a = 0.0
	root.add_child(hurt)

	flash_r = ColorRect.new()
	flash_r.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash_r.color = Color(1, 1, 1, 0)
	root.add_child(flash_r)

	# ---- top right: money, wanted stars (cops: on duty), messages
	money_l = _label(root, 40, UI.MONEY, true)
	money_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_pin(money_l, Control.PRESET_TOP_RIGHT, Vector2(-30, 14), Control.GROW_DIRECTION_BEGIN)

	stars_r = UI.rich(34)
	stars_r.autowrap_mode = TextServer.AUTOWRAP_OFF
	stars_r.add_theme_constant_override("outline_size", 6)
	stars_r.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	stars_r.custom_minimum_size = Vector2(260, 0)
	root.add_child(stars_r)
	_pin(stars_r, Control.PRESET_TOP_RIGHT, Vector2(-30, 66), Control.GROW_DIRECTION_BEGIN)

	duty_pill = _pill(root, UI.COP, "ON DUTY", 17)
	duty_l = duty_pill.get_child(0)
	_pin(duty_pill, Control.PRESET_TOP_RIGHT, Vector2(-30, 72), Control.GROW_DIRECTION_BEGIN)

	feed = VBoxContainer.new()
	feed.add_theme_constant_override("separation", 6)
	feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	feed.custom_minimum_size.x = 420
	root.add_child(feed)
	_pin(feed, Control.PRESET_TOP_RIGHT, Vector2(-30, 122), Control.GROW_DIRECTION_BEGIN)

	# ---- top centre: who's online, the police radio, alerts
	online_box = PanelContainer.new()
	online_box.add_theme_stylebox_override("panel", UI.box(Color(0.05, 0.06, 0.09, 0.62), 12, 14.0))
	online_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	online_l = _label(online_box, 15, UI.DIM)
	root.add_child(online_box)
	_pin(online_box, Control.PRESET_CENTER_TOP, Vector2(0, 8), Control.GROW_DIRECTION_BOTH)
	online_box.visible = false

	radio_box = PanelContainer.new()
	radio_box.add_theme_stylebox_override("panel", UI.box(Color(0.12, 0.03, 0.03, 0.8), 8, 12.0, Color(UI.RADIO, 0.6), 1))
	radio_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	radio_r = UI.rich(19)
	radio_r.autowrap_mode = TextServer.AUTOWRAP_OFF
	radio_box.add_child(radio_r)
	root.add_child(radio_box)
	_pin(radio_box, Control.PRESET_CENTER_TOP, Vector2(0, 46), Control.GROW_DIRECTION_BOTH)
	radio_box.visible = false

	# Cops: a real player committing a crime gets a banner, not just a line
	alert_l = _label(root, 28, Color(0.93, 0.75, 1.0), true)
	alert_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	alert_l.add_theme_stylebox_override("normal", UI.box(Color(0.2, 0.05, 0.3, 0.85), 10, 22.0, Color(0.8, 0.45, 1.0), 2))
	_pin(alert_l, Control.PRESET_CENTER_TOP, Vector2(0, 96), Control.GROW_DIRECTION_BOTH)
	alert_l.modulate.a = 0.0

	# ---- the menu on the left (shops, garage, hideout, interrogation ...)
	shop_l = PanelContainer.new()
	shop_l.add_theme_stylebox_override("panel", UI.box(Color(0.05, 0.06, 0.09, 0.88), 10, 20.0, Color(UI.GOLD, 0.35), 1))
	shop_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shop_r = UI.rich(19)
	shop_r.custom_minimum_size.x = 430
	shop_l.add_child(shop_r)
	root.add_child(shop_l)
	_pin(shop_l, Control.PRESET_CENTER_LEFT, Vector2(24, 0), Control.GROW_DIRECTION_END, Control.GROW_DIRECTION_BOTH)
	shop_l.visible = false

	# ---- bottom left: the status card
	card = PanelContainer.new()
	card.add_theme_stylebox_override("panel", UI.panel(14.0, 10))
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.custom_minimum_size.x = 340
	root.add_child(card)
	_pin(card, Control.PRESET_BOTTOM_LEFT, Vector2(24, -24), Control.GROW_DIRECTION_END, Control.GROW_DIRECTION_BEGIN)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 7)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(col)
	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 10)
	col.add_child(row1)
	team_pill = _pill(row1, UI.ROBBER, "CONVICT", 14)
	team_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	team_l = team_pill.get_child(0)
	var fill := Control.new()
	fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row1.add_child(fill)
	safety_l = _label(row1, 14, UI.DIM)
	safety_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	safety_bar = ProgressBar.new()
	safety_bar.custom_minimum_size = Vector2(64, 6)
	safety_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	safety_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.style_bar(safety_bar, UI.MONEY, 2)
	row1.add_child(safety_bar)
	bounty_l = _label(col, 16, UI.ROBBER, true)
	bounty_l.visible = false
	var hrow := HBoxContainer.new()
	hrow.add_theme_constant_override("separation", 10)
	col.add_child(hrow)
	health_bar = ProgressBar.new()
	health_bar.custom_minimum_size = Vector2(0, 14)
	health_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	health_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	health_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.style_bar(health_bar, Color(0.9, 0.26, 0.3), 4)
	hrow.add_child(health_bar)
	health_n = _label(hrow, 15, UI.TEXT, true)
	health_n.custom_minimum_size.x = 34
	health_n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	armour_bar = ProgressBar.new()
	armour_bar.custom_minimum_size = Vector2(0, 6)
	armour_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.style_bar(armour_bar, Color(0.38, 0.62, 1.0), 3)
	col.add_child(armour_bar)
	var wrow := HBoxContainer.new()
	wrow.add_theme_constant_override("separation", 10)
	col.add_child(wrow)
	weapon_l = _label(wrow, 21, UI.TEXT, true)
	detail_l = _label(wrow, 17, UI.DIM)
	detail_l.size_flags_vertical = Control.SIZE_SHRINK_END

	# ---- centre: crosshair, big text, lock picking, progress
	cross = Crosshair.new()
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cross.set_anchors_preset(Control.PRESET_CENTER)
	_place(cross, Vector2(-16, -16), Vector2(32, 32))
	root.add_child(cross)

	big_band = TextureRect.new()
	var bg := Gradient.new()
	bg.set_color(0, Color(0, 0, 0, 0))
	bg.set_color(1, Color(0, 0, 0, 0))
	bg.add_point(0.3, Color(0, 0, 0, 0.55))
	bg.add_point(0.7, Color(0, 0, 0, 0.55))
	var bt := GradientTexture2D.new()
	bt.gradient = bg
	bt.width = 256
	bt.height = 4
	big_band.texture = bt
	big_band.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	big_band.stretch_mode = TextureRect.STRETCH_SCALE
	big_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	big_band.anchor_left = 0.0
	big_band.anchor_right = 1.0
	big_band.anchor_top = 0.5
	big_band.anchor_bottom = 0.5
	big_band.offset_top = -150
	big_band.offset_bottom = -30
	big_band.modulate.a = 0.0
	root.add_child(big_band)
	big_l = _label(root, 76, UI.ROBBER, true)
	big_l.set_anchors_preset(Control.PRESET_CENTER)
	_place(big_l, Vector2(-700, -150), Vector2(1400, 120))
	big_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	big_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	big_l.add_theme_constant_override("outline_size", 10)
	big_l.pivot_offset = Vector2(700, 60)
	big_l.modulate.a = 0.0

	# Lock picking: a bar with a green zone and a pin sweeping across it
	pick_box = Control.new()
	pick_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_place(pick_box, Vector2(-220, -280), Vector2(440, 70))
	pick_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(pick_box)
	var pback := Panel.new()
	pback.add_theme_stylebox_override("panel", UI.panel(0.0, 10))
	pback.position = Vector2(-18, -10)
	pback.size = Vector2(476, 90)
	pback.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pick_box.add_child(pback)
	var back := ColorRect.new()
	back.color = Color(0.0, 0.0, 0.0, 0.6)
	back.position = Vector2(0, 38)
	back.size = Vector2(440, 22)
	pick_box.add_child(back)
	pick_zone = ColorRect.new()
	pick_zone.color = Color(0.3, 0.85, 0.35)
	pick_zone.position = Vector2(0, 38)
	pick_zone.size = Vector2(40, 22)
	pick_box.add_child(pick_zone)
	pick_pin = ColorRect.new()
	pick_pin.color = UI.GOLD
	pick_pin.position = Vector2(0, 32)
	pick_pin.size = Vector2(5, 34)
	pick_box.add_child(pick_pin)
	pick_l = _label(pick_box, 19, Color.WHITE)
	pick_l.position = Vector2(0, 2)
	pick_l.size = Vector2(440, 30)
	pick_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pick_box.visible = false

	prog_box = PanelContainer.new()
	prog_box.add_theme_stylebox_override("panel", UI.panel(16.0, 10))
	prog_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(prog_box)
	_pin(prog_box, Control.PRESET_CENTER_BOTTOM, Vector2(0, -190), Control.GROW_DIRECTION_BOTH, Control.GROW_DIRECTION_BEGIN)
	var pcol := VBoxContainer.new()
	pcol.add_theme_constant_override("separation", 8)
	prog_box.add_child(pcol)
	prog_l = _label(pcol, 19, UI.TEXT)
	prog_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prog_bar = ProgressBar.new()
	prog_bar.custom_minimum_size = Vector2(420, 12)
	prog_bar.max_value = 1.0
	UI.style_bar(prog_bar, UI.MONEY, 4)
	pcol.add_child(prog_bar)
	prog_box.visible = false

	# ---- bottom centre: what you can do here, over the item bar
	prompt_box = PanelContainer.new()
	prompt_box.add_theme_stylebox_override("panel", UI.box(Color(0.05, 0.06, 0.09, 0.72), 10, 16.0))
	prompt_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_r = UI.rich(20)
	prompt_r.autowrap_mode = TextServer.AUTOWRAP_OFF
	prompt_box.add_child(prompt_r)
	root.add_child(prompt_box)
	_pin(prompt_box, Control.PRESET_CENTER_BOTTOM, Vector2(0, -112), Control.GROW_DIRECTION_BOTH, Control.GROW_DIRECTION_BEGIN)
	prompt_box.visible = false

	# The item bar: what you carry, along the bottom
	item_bar = ItemBar.new()
	item_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_place(item_bar, Vector2(0, -92), Vector2(0, 0))
	root.add_child(item_bar)

	# ---- the controls card (H), top left
	help_l = PanelContainer.new()
	help_l.add_theme_stylebox_override("panel", UI.panel(18.0, 10))
	help_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	help_l.position = Vector2(24, 20)
	root.add_child(help_l)
	var hr := UI.rich(17)
	hr.autowrap_mode = TextServer.AUTOWRAP_OFF
	hr.custom_minimum_size.x = 380
	var ht := "[font_size=20][b][color=%s]CONTROLS[/color][/b][/font_size]\n[table=2]" % UI.hexc(UI.GOLD)
	for kv in HELP_KEYS:
		ht += "[cell]%s[/cell][cell][color=%s]   %s[/color][/cell]" % [UI.keycap(kv[0]), UI.hexc(UI.TEXT), kv[1]]
	hr.text = ht + "[/table]"
	help_l.add_child(hr)

	fps_l = _label(root, 16, Color(0.8, 1.0, 0.8))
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


## Anchor a control that sizes itself: at the corner or edge in preset, with
## its edge at pos, growing away from that edge.
func _pin(c: Control, preset: int, pos: Vector2, grow_h: int, grow_v := Control.GROW_DIRECTION_END) -> void:
	c.set_anchors_preset(preset)
	c.offset_left = pos.x
	c.offset_right = pos.x
	c.offset_top = pos.y
	c.offset_bottom = pos.y
	c.grow_horizontal = grow_h
	c.grow_vertical = grow_v


func _label(parent: Node, size: int, c: Color, strong := false) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", maxi(3, size / 7))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.35))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 2)
	if strong:
		l.add_theme_font_override("font", UI.bold())
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


## A coloured pill with a word on it (the team, on duty ...).
func _pill(parent: Node, c: Color, text: String, size: int) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.box(c, 5, 9.0))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_font_override("font", UI.bold())
	l.add_theme_color_override("font_color", UI.INK)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	parent.add_child(p)
	return p


func _minimap(root: Control) -> void:
	map_frame = PanelContainer.new()
	map_frame.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_place(map_frame, Vector2(-270, -270), Vector2(240, 240))
	var fs := StyleBoxFlat.new()
	fs.bg_color = Color(0, 0, 0, 0.6)
	fs.set_border_width_all(3)
	fs.border_color = Color(0.05, 0.06, 0.09, 0.92)
	fs.set_corner_radius_all(4)
	fs.shadow_color = Color(0, 0, 0, 0.35)
	fs.shadow_size = 10
	fs.set_content_margin_all(3)
	map_frame.add_theme_stylebox_override("panel", fs)
	root.add_child(map_frame)
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.custom_minimum_size = Vector2(234, 234)
	map_frame.add_child(svc)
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
	map_cam.cull_mask &= ~(1 << 11)     # no rain clouds on the map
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
	map_frame.add_child(icons)
	var arrow := _label(map_frame, 26, Color(1, 0.3, 0.2))
	arrow.text = "▲"
	arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# N on the rim, turning with the map
	north = PanelContainer.new()
	north.add_theme_stylebox_override("panel", UI.box(Color(0.05, 0.06, 0.09, 0.92), 11, 6.0, Color(1, 1, 1, 0.5), 1))
	north.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var nl := _label(north, 13, Color.WHITE, true)
	nl.text = "N"
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	north.custom_minimum_size = Vector2(22, 22)
	root.add_child(north)
	# Where you are and the time, over the minimap
	where_box = PanelContainer.new()
	where_box.add_theme_stylebox_override("panel", UI.box(Color(0.05, 0.06, 0.09, 0.78), 8, 12.0))
	where_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var wcol := VBoxContainer.new()
	wcol.add_theme_constant_override("separation", 0)
	where_box.add_child(wcol)
	place_l = _label(wcol, 16, UI.TEXT, true)
	place_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	clock_l = _label(wcol, 15, UI.DIM)
	clock_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(where_box)
	_pin(where_box, Control.PRESET_BOTTOM_RIGHT, Vector2(-30, -282), Control.GROW_DIRECTION_BEGIN, Control.GROW_DIRECTION_BEGIN)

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
	map_cam_full.cull_mask &= ~(1 << 11)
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
	keys_panel.add_theme_stylebox_override("panel", UI.box(Color(0.04, 0.05, 0.08, 0.95), 12, 28.0, Color(UI.GOLD, 0.35), 1))
	keys_panel.visible = false
	root.add_child(keys_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	keys_panel.add_child(vb)
	var head := HBoxContainer.new()
	vb.add_child(head)
	var title := _label(head, 30, UI.GOLD, true)
	title.text = "ALL KEYS"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var close := _label(head, 16, UI.DIM)
	close.text = "F1 to close"
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 40)
	vb.add_child(cols)
	# The sections, shared out over three columns of about the same length
	var secs: Array = []
	var rows := 0
	for col in KEYS:
		for sec in col:
			secs.append(sec)
			rows += sec[1].size() + 2
	var per := ceili(rows / 3.0)
	var split: Array = [[]]
	var n := 0
	for sec in secs:
		if n >= per and split.size() < 3:
			split.append([])
			n = 0
		split[split.size() - 1].append(sec)
		n += sec[1].size() + 2
	for col in split:
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 12)
		grid.add_theme_constant_override("v_separation", 3)
		cols.add_child(grid)
		for sec in col:
			var h := _label(grid, 16, UI.GOLD, true)
			h.text = sec[0]
			_label(grid, 16, Color.WHITE).text = " "
			for kv in sec[1]:
				var cap := PanelContainer.new()
				var cs := UI.box(Color(1, 1, 1, 0.12), 4, 6.0, Color(1, 1, 1, 0.18), 1)
				cs.content_margin_top = 1
				cs.content_margin_bottom = 1
				cap.add_theme_stylebox_override("panel", cs)
				cap.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
				cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
				var k := Label.new()
				k.text = kv[0]
				k.add_theme_font_size_override("font_size", 13)
				k.add_theme_font_override("font", UI.bold())
				k.add_theme_color_override("font_color", Color(0.85, 0.9, 1.0))
				cap.add_child(k)
				grid.add_child(cap)
				var v := Label.new()
				v.text = kv[1]
				v.add_theme_font_size_override("font_size", 14)
				v.add_theme_color_override("font_color", UI.TEXT)
				v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				grid.add_child(v)
			_label(grid, 6, Color.WHITE).text = " "
			_label(grid, 6, Color.WHITE).text = " "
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
	var story = Game.story
	var lobby: bool = Net.active and Net.phase == "lobby"
	var cop := Net.my_team == "cop"
	var s := Game.stars()

	# Money and stars (cops: on duty)
	shown_money = move_toward(shown_money, Game.money, maxf(absf(Game.money - shown_money) * 6.0, 40.0) * delta)
	money_l.text = "$%s" % _commas(int(shown_money))
	money_l.visible = not lobby
	stars_r.visible = not lobby and not cop
	duty_pill.visible = not lobby and cop
	if stars_r.visible:
		var flash := Game.now() - Game.last_crime < 3.0 and int(Game.now() * 4.0) % 2 == 0
		var lit := UI.hexc(Color(UI.GOLD, 0.45 if flash else 1.0))
		stars_r.text = "[right][color=%s]%s[/color][color=#ffffff40]%s[/color][/right]" % [lit, "★".repeat(s), "★".repeat(5 - s)]

	# The status card
	if cop and story:
		team_l.text = "POLICE · " + story.police.rank_name().to_upper()
	else:
		team_l.text = "POLICE" if cop else "CONVICT"
	team_pill.get_theme_stylebox("panel").bg_color = UI.COP if cop else UI.ROBBER
	var started: bool = story != null and story.started and not lobby
	safety_l.visible = started
	safety_bar.visible = started
	if started:
		var sf: float = story.police.safety
		safety_l.text = "City safety %d%%" % int(sf)
		safety_bar.value = sf
		safety_bar.get_theme_stylebox("fill").bg_color = UI.MONEY if sf >= 70.0 else (UI.GOLD if sf >= 45.0 else UI.ROBBER)
	bounty_l.visible = started and not cop and Net.active and s > 0
	if bounty_l.visible:
		bounty_l.text = "Bounty on you: $%s" % _commas(story.police.BOUNTY[s])
	health_bar.value = p.health
	health_n.text = str(int(ceilf(maxf(p.health, 0.0))))
	health_bar.get_theme_stylebox("fill").bg_color = Color(0.9, 0.26, 0.3) if p.health > 30.0 or int(Game.now() * 3.0) % 2 == 0 else Color(1.0, 0.55, 0.5)
	armour_bar.visible = Game.armour > 0.0
	armour_bar.value = Game.armour
	_weapon_text(p)

	# Where you are and the time
	where_box.visible = not lobby
	_place_t -= delta
	if _place_t <= 0.0 and Game.city:
		_place_t = 0.5
		place_l.text = Game.city.place_name(Game.player_body().global_position)
	var hh := int(Game.clock)
	clock_l.text = "%02d:%02d   %s%s" % [hh, int(fmod(Game.clock, 1.0) * 60.0), "night" if Game.darkness > 0.5 else "day", "  ·  raining" if Game.wet > 0.3 else ""]

	# Radio, menu, prompt (rebuilt only when the text changes)
	var radio: String = story.dispatch_line() if story and cop else ""
	if radio != _radio:
		_radio = radio
		radio_box.visible = radio != ""
		if radio != "":
			_set_radio(radio)
	var menu: String = story.panel() if story != null else ""
	if menu != _shop:
		_shop = menu
		shop_l.visible = menu != ""
		if menu != "":
			shop_r.text = UI.menu_bb(menu)
			shop_l.reset_size()
	var hint: String = p.hint()
	if hint != _prompt:
		_prompt = hint
		prompt_box.visible = hint.strip_edges() != ""
		if prompt_box.visible:
			prompt_r.text = "[center]%s[/center]" % UI.hint_bb(hint)

	# Boxes that size themselves to their text: shrink them back when it gets shorter
	for b in [prompt_box, radio_box, shop_l, prog_box]:
		if b.visible and b.size != b.get_combined_minimum_size():
			b.reset_size()
	flash_r.color.a = move_toward(flash_r.color.a, 0.0, delta * 0.8)
	cross.visible = (p.vehicle == null or p.vehicle.has_method("is_tank")) and not p.dead and p.ride == null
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
	hurt.modulate.a = move_toward(hurt.modulate.a, 0.0, delta * 1.2)
	fps_l.visible = Game.opt("show_fps")
	if fps_l.visible:
		fps_l.text = "%d FPS" % Engine.get_frames_per_second()
	_online_t -= delta
	if _online_t <= 0.0:
		_online_t = 1.0
		online_box.visible = Net.active
		if Net.active:
			var t := "ONLINE   ·   " + Net.player_names()
			if Net.is_host:
				var addr: Dictionary = Net.my_addresses()
				var a: Array = addr.tailscale if addr.tailscale.size() > 0 else addr.lan
				if a.size() > 0:
					t += "   ·   join address: %s" % a[0]
			online_l.text = t
	# Minimap camera hovers above the player, rotated with the view; N on the rim
	_map_frame += 1
	if _map_frame % 3 == 0:
		map_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	var body := Game.player_body()
	var yaw: float = Game.cam_rig.yaw
	map_cam.global_transform = Transform3D(
		Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -PI / 2),
		Vector3(body.global_position.x, body.global_position.y + 200.0, body.global_position.z))
	var r := map_frame.get_global_rect()
	north.position = r.get_center() + Vector2(sin(yaw), -cos(yaw)) * (r.size.x * 0.5 - 2.0) - north.size * 0.5


## The gun in your hands, or the vehicle you're in: a name and the details.
func _weapon_text(p) -> void:
	var name := ""
	var detail := ""
	if p.vehicle and p.vehicle.has_method("is_plane"):
		var v: Node3D = p.vehicle
		name = v.kind_name()
		detail = "%s %d%%  ·  %d km/h  ·  %d m up" % ["rotor" if v.has_method("is_heli") else "throttle", int(v.throttle * 100.0), int(v.speed * 3.6), int(v.global_position.y)]
		if v.get("afterburner"):
			detail += "  ·  AFTERBURNER"
		if not v.has_method("is_heli") and not v.is_on_floor() and v.speed < v.stall_v + 3.0:
			detail += "  ·  STALL"
	elif p.vehicle and p.vehicle.has_method("is_tank"):
		var t: Node3D = p.vehicle
		name = "Tank"
		detail = "%d km/h  ·  %s  ·  armour %d%%" % [int(absf(t.speed) * 3.6), "gun ready" if t.reload <= 0.0 else "loading %.1f s" % t.reload, int(maxf(t.health, 0.0) / 9.0)]
	elif p.vehicle:
		var c: Node3D = p.vehicle
		name = c.kind_name()
		detail = "%d km/h  ·  %s  ·  %d rpm" % [int(absf(c.speed) * 3.6), c.gear_name(), int(roundf(c.rpm / 50.0) * 50.0)]
	elif p.ride:
		name = "Riding along"
		var w: Dictionary = p.weapon()
		detail = w.name
	else:
		var w: Dictionary = p.weapon()
		name = w.name
		if p.reloading > 0.0:
			detail = "reloading  ·  %d" % w.ammo
		elif w.kind == "melee":
			detail = ""
		elif w.clip > 0:
			detail = "%s  %d" % ["▮".repeat(w.loaded) + "▯".repeat(w.clip - w.loaded), w.ammo]
		else:
			detail = "%d" % w.ammo
	weapon_l.text = name
	detail_l.text = detail


func _set_radio(line: String) -> void:
	var parts: Array = []
	for seg in line.split("   ", false):
		seg = seg.strip_edges()
		if seg != "" and seg != "RADIO":
			parts.append(UI.esc(seg))
	var tag := "[bgcolor=%s][color=#ffffff][b] RADIO [/b][/color][/bgcolor]   " % UI.hexc(UI.RADIO)
	radio_r.text = tag + "[color=#ffffff59]  ·  [/color]".join(parts)


func _commas(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


## A message: a little card under the money, with a coloured edge (green for
## money in, orange for money out, red for the radio). The same message twice
## in a row counts up instead of stacking.
func _on_message(text: String) -> void:
	if text == "":
		return
	var n := feed.get_child_count()
	if n > 0:
		var last: Control = feed.get_child(n - 1)
		if last.get_meta("text", "") == text and not last.is_queued_for_deletion():
			var k: int = last.get_meta("count", 1) + 1
			last.set_meta("count", k)
			var ll: Label = last.get_meta("label")
			ll.text = "%s   ×%d" % [text, k]
			ll.custom_minimum_size.x = _text_w(ll.text)
			_toast_life(last, text)
			return
	var accent := Color(1, 1, 1, 0.3)
	if text.begins_with("+$"):
		accent = UI.MONEY
	elif text.begins_with("-$"):
		accent = UI.WARN
	elif text.begins_with("RADIO"):
		accent = UI.RADIO
	var pc := PanelContainer.new()
	var sb := UI.box(Color(0.05, 0.06, 0.09, 0.8), 6, 12.0)
	sb.border_width_left = 4
	sb.border_color = accent
	pc.add_theme_stylebox_override("panel", sb)
	pc.size_flags_horizontal = Control.SIZE_SHRINK_END
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 17)
	l.add_theme_color_override("font_color", UI.TEXT)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = _text_w(text)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(l)
	pc.set_meta("text", text)
	pc.set_meta("label", l)
	feed.add_child(pc)
	while feed.get_child_count() > FEED_MAX:
		var old := feed.get_child(0)
		feed.remove_child(old)
		old.queue_free()
	pc.modulate.a = 0.0
	_toast_life(pc, text)


func _text_w(text: String) -> float:
	return minf(ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 4.0, 390.0)


func _toast_life(pc: Control, text: String) -> void:
	var old: Tween = pc.get_meta("tween") if pc.has_meta("tween") else null
	if old and old.is_valid():
		old.kill()
	var tw := create_tween()
	tw.tween_property(pc, "modulate:a", 1.0, 0.15)
	tw.tween_interval(clampf(3.5 + text.length() * 0.03, 4.0, 8.0))
	tw.tween_property(pc, "modulate:a", 0.0, 0.6)
	tw.tween_callback(pc.queue_free)
	pc.set_meta("tween", tw)


func flash_damage() -> void:
	hurt.modulate.a = 0.75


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
	pick_l.text = "Picking the lock   %s   F  in the green" % ("●".repeat(hits) + "○".repeat(need - hits))


const BAD_NEWS := ["BUSTED", "UNDER ARREST", "TYRES SHREDDED", "THE HOST LEFT", "YOU TALKED", "FLATTENED", "WASTED", "DEAD", "KILLED"]
const POLICE_NEWS := ["ON DUTY", "BOOKED", "PROMOTED", "SUSPECT BOOKED", "STASH SEIZED", "CONFESSION", "INTERROGATION"]


## Big words across the middle of the screen, on a dark band. Red for bad
## news, blue for police business, gold for everything else.
func big_text(text: String, secs: float) -> void:
	var c := UI.GOLD
	for w in BAD_NEWS:
		if text.begins_with(w) or text.contains(w):
			c = UI.ROBBER
	for w in POLICE_NEWS:
		if text.begins_with(w):
			c = UI.COP
	big_l.text = text
	big_l.add_theme_color_override("font_color", c)
	if _big_tw and _big_tw.is_valid():
		_big_tw.kill()
	big_l.scale = Vector2.ONE * 1.18
	_big_tw = create_tween()
	_big_tw.set_parallel(true)
	_big_tw.tween_property(big_l, "modulate:a", 1.0, 0.2)
	_big_tw.tween_property(big_band, "modulate:a", 1.0, 0.2)
	_big_tw.tween_property(big_l, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_big_tw.chain().tween_interval(secs)
	_big_tw.chain().tween_property(big_l, "modulate:a", 0.0, 0.5)
	_big_tw.parallel().tween_property(big_band, "modulate:a", 0.0, 0.5)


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
	if prog_l.text != text:
		prog_l.text = text
		prog_box.reset_size()
