extends Control
## Start menu: pick a team, then play alone, host an online game, or join one.
##
## Skip the menu from the command line (handy for testing):
##   godot --path . -- host name=Alice
##   godot --path . -- join=100.101.102.103 name=Bob team=cop

const UI = preload("res://scripts/ui_style.gd")
const SETTINGS := "user://settings.cfg"

var name_e: LineEdit
var addr_e: LineEdit
var status_l: Label
var team_b := {}               # "robber" / "cop" -> its toggle button
var team := "robber"
var buttons: Array[Button] = []
var _waiting := 0.0


const GAME_SCENE := "res://main.tscn"


func _ready() -> void:
	# Start loading the game (all its scripts) right away, in the background,
	# so pressing Play only has to build the city
	ResourceLoader.load_threaded_request(GAME_SCENE, "", true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Net.status.connect(_on_status)
	Net.joined.connect(_on_joined)
	_build()
	_load_settings()
	_auto_start()


## A night skyline along the bottom of the start menu, with lit windows.
class Skyline extends Control:
	func _draw() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var w := size.x
		var h := size.y
		for layer in 2:
			var x := -20.0
			var shade := Color(0.09, 0.12, 0.19) if layer == 0 else Color(0.05, 0.07, 0.12)
			while x < w:
				var bw := rng.randf_range(50.0, 130.0)
				var bh := rng.randf_range(90.0, 330.0) * (0.75 if layer == 0 else 0.55) + (60.0 if layer == 0 else 0.0)
				draw_rect(Rect2(x, h - bh, bw - 6.0, bh), shade)
				if layer == 1:
					var wy := h - bh + 14.0
					while wy < h - 16.0:
						var wx := x + 9.0
						while wx < x + bw - 20.0:
							if rng.randf() < 0.28:
								draw_rect(Rect2(wx, wy, 7.0, 9.0), Color(1.0, 0.82, 0.45, rng.randf_range(0.35, 0.85)))
							wx += 15.0
						wy += 18.0
				x += bw
		draw_rect(Rect2(0, h - 4.0, w, 4.0), Color(UI.GOLD, 0.5))


func _build() -> void:
	theme = UI.theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := TextureRect.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.16, 0.2, 0.32))
	g.set_color(1, Color(0.05, 0.06, 0.1))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0.5, 0.0)
	gt.fill_to = Vector2(0.5, 1.0)
	bg.texture = gt
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var sky := Skyline.new()
	sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sky)

	var outer := VBoxContainer.new()
	outer.set_anchors_preset(Control.PRESET_CENTER)
	outer.grow_horizontal = Control.GROW_DIRECTION_BOTH
	outer.grow_vertical = Control.GROW_DIRECTION_BOTH
	outer.add_theme_constant_override("separation", 6)
	add_child(outer)

	var title := _label(outer, 86, UI.GOLD)
	title.text = "CUBEBURG"
	title.add_theme_font_override("font", UI.bold())
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	title.add_theme_constant_override("shadow_offset_y", 5)
	var sub := _label(outer, 19, UI.DIM)
	sub.text = "A voxel city of convicts and cops.  Solo, or online with up to 6 players."

	var card := PanelContainer.new()
	var cs := UI.box(Color(0.05, 0.06, 0.09, 0.9), 14, 30.0, Color(1, 1, 1, 0.08), 1)
	cs.content_margin_top = 24
	cs.content_margin_bottom = 26
	cs.shadow_color = Color(0, 0, 0, 0.35)
	cs.shadow_size = 20
	card.add_theme_stylebox_override("panel", cs)
	card.custom_minimum_size.x = 660
	outer.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	card.add_child(box)

	_caption(box, "YOUR NAME")
	name_e = LineEdit.new()
	name_e.max_length = 16
	name_e.placeholder_text = "Player"
	name_e.add_theme_font_size_override("font_size", 22)
	box.add_child(name_e)

	_caption(box, "YOUR SIDE")
	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 12)
	box.add_child(trow)
	var group := ButtonGroup.new()
	for t in [["robber", "CONVICTS", UI.ROBBER, "Out of prison with $60 and your fists.\nMug, steal, rob, buy guns and cars."],
			["cop", "COPS", UI.COP, "Glock, shotgun and AR-15.\nAnswer the radio, cuff convicts, book them."]]:
		var b := Button.new()
		b.toggle_mode = true
		b.button_group = group
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 104
		b.add_theme_font_size_override("font_size", 15)
		b.text = ""
		var c: Color = t[2]
		var on := UI.box(Color(c, 0.22), 10, 14.0, c, 2)
		var off := UI.box(Color(0.12, 0.14, 0.19, 0.95), 10, 14.0, Color(1, 1, 1, 0.08), 1)
		var hov := UI.box(Color(0.17, 0.19, 0.25, 0.98), 10, 14.0, Color(c, 0.6), 1)
		b.add_theme_stylebox_override("normal", off)
		b.add_theme_stylebox_override("hover", hov)
		b.add_theme_stylebox_override("pressed", on)
		b.add_theme_stylebox_override("hover_pressed", on)
		var inner := VBoxContainer.new()
		inner.set_anchors_preset(Control.PRESET_FULL_RECT)
		inner.alignment = BoxContainer.ALIGNMENT_CENTER
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_theme_constant_override("separation", 4)
		b.add_child(inner)
		var head := _label(inner, 24, c)
		head.text = t[1]
		head.add_theme_font_override("font", UI.bold())
		head.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var info := _label(inner, 14, UI.DIM)
		info.text = t[3]
		info.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var id: String = t[0]
		b.pressed.connect(func(): team = id)
		trow.add_child(b)
		team_b[id] = b
	_set_team(team)

	var prow := HBoxContainer.new()
	prow.add_theme_constant_override("separation", 12)
	box.add_child(prow)
	var solo := _button(prow, "Play solo")
	solo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	solo.add_theme_stylebox_override("normal", UI.box(UI.GOLD, 8, 18.0))
	solo.add_theme_stylebox_override("hover", UI.box(UI.GOLD.lightened(0.15), 8, 18.0))
	solo.add_theme_color_override("font_color", UI.INK)
	solo.add_theme_color_override("font_hover_color", UI.INK)
	solo.add_theme_color_override("font_focus_color", UI.INK)
	solo.add_theme_font_override("font", UI.bold())
	solo.pressed.connect(_solo)
	var host_b := _button(prow, "Host online")
	host_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host_b.pressed.connect(_host)

	_caption(box, "JOIN A FRIEND  (their Tailscale address, 100.x.y.z)")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	addr_e = LineEdit.new()
	addr_e.placeholder_text = "100.x.y.z"
	addr_e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	addr_e.add_theme_font_size_override("font_size", 22)
	addr_e.text_submitted.connect(func(_t): _join())
	row.add_child(addr_e)
	var join_b := _button(row, "Join")
	join_b.custom_minimum_size.x = 150
	join_b.pressed.connect(_join)

	status_l = _label(box, 18, UI.GOLD)
	status_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_l.custom_minimum_size = Vector2(600, 26)

	var info := _label(outer, 15, Color(UI.DIM, 0.85))
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size.x = 660
	var addr: Dictionary = Net.my_addresses()
	if addr.tailscale.size() > 0:
		info.text = "Your Tailscale address: %s   ·   if you host, give this to your friends." % addr.tailscale[0]
	else:
		info.text = "Tailscale is not running on this computer. Install it from tailscale.com and sign in, " \
			+ "or play with friends on the same Wi-Fi."
		if addr.lan.size() > 0:
			info.text += "   Your Wi-Fi address: %s" % addr.lan[0]


func _caption(parent: Node, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_font_override("font", UI.bold())
	l.add_theme_color_override("font_color", UI.DIM)
	parent.add_child(l)


func _label(parent: Node, size: int, c: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l


func _button(parent: Node, text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 23)
	b.custom_minimum_size.y = 54
	parent.add_child(b)
	buttons.append(b)
	return b


func _set_team(t: String) -> void:
	team = t if t == "cop" else "robber"
	team_b[team].button_pressed = true


func _player_name() -> String:
	var n := name_e.text.strip_edges()
	return n if n != "" else "Player"


func _solo() -> void:
	_save_settings()
	Net.leave()
	Net.my_team = team
	Net.team_switched = false
	_play()


func _host() -> void:
	_save_settings()
	var err := Net.host(_player_name(), team)
	if err != "":
		status_l.text = err
		return
	_play()


func _join() -> void:
	var a := addr_e.text.strip_edges()
	if not a.is_valid_ip_address():
		status_l.text = "Type the host's address, like 100.101.102.103"
		return
	_save_settings()
	var err := Net.join(a, _player_name(), team)
	if err != "":
		status_l.text = err
		return
	_waiting = 12.0
	_lock(true)


func _process(delta: float) -> void:
	if _waiting > 0.0:
		_waiting -= delta
		if _waiting <= 0.0 and not Net.active:
			Net.leave()
			_on_status("No answer from %s. Check the address, that Tailscale is on for both of you, and that the host is in the game." % addr_e.text)


func _lock(on: bool) -> void:
	for b in buttons:
		b.disabled = on


func _on_status(text: String) -> void:
	print("[menu] ", text)
	status_l.text = text
	if not text.begins_with("Connect"):
		_waiting = 0.0
		_lock(false)


func _on_joined() -> void:
	_waiting = 0.0
	_play()


## Show a message while the city is built (that takes a few seconds).
func _play() -> void:
	_lock(true)
	status_l.text = "Building the city ..."
	await get_tree().process_frame
	await get_tree().process_frame
	var scene = ResourceLoader.load_threaded_get(GAME_SCENE)
	if scene is PackedScene:
		get_tree().change_scene_to_packed(scene)
	else:
		get_tree().change_scene_to_file(GAME_SCENE)


func _load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(SETTINGS) == OK:
		name_e.text = cf.get_value("player", "name", "")
		addr_e.text = cf.get_value("player", "last_host", "")
		_set_team(cf.get_value("player", "team", "robber"))


func _save_settings() -> void:
	var cf := ConfigFile.new()
	cf.load(SETTINGS)     # keep the game options (Esc menu) that live in the same file
	cf.set_value("player", "name", name_e.text.strip_edges())
	cf.set_value("player", "last_host", addr_e.text.strip_edges())
	cf.set_value("player", "team", team)
	cf.save(SETTINGS)


func _auto_start() -> void:
	var host := false
	var join_ip := ""
	for a in OS.get_cmdline_user_args():
		if a == "host":
			host = true
		elif a.begins_with("join="):
			join_ip = a.substr(5)
		elif a.begins_with("name="):
			name_e.text = a.substr(5)
		elif a.begins_with("team="):
			_set_team(a.substr(5))
	if host:
		_host.call_deferred()
	elif join_ip != "":
		addr_e.text = join_ip
		_join.call_deferred()
