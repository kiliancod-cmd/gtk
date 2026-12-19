extends Control
## Start menu: pick a team, then play alone, host an online game, or join one.
##
## Skip the menu from the command line (handy for testing):
##   godot --path . -- host name=Alice
##   godot --path . -- join=100.101.102.103 name=Bob team=cop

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


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.13, 0.17, 0.24)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	set_anchors_preset(Control.PRESET_FULL_RECT)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.custom_minimum_size = Vector2(620, 0)
	box.position = Vector2(-310, -425)
	box.add_theme_constant_override("separation", 14)
	add_child(box)

	var title := _label(box, 72, Color(1.0, 0.85, 0.3))
	title.text = "CUBEBURG"
	var sub := _label(box, 20, Color(0.8, 0.85, 0.95))
	sub.text = "Online: up to 6 players, 3 convicts against 3 cops, starting in a waiting room. Uses Tailscale, or the same Wi-Fi."
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.custom_minimum_size.x = 620

	_label(box, 20, Color.WHITE).text = "Your name"
	name_e = LineEdit.new()
	name_e.max_length = 16
	name_e.placeholder_text = "Player"
	name_e.add_theme_font_size_override("font_size", 24)
	box.add_child(name_e)

	_label(box, 20, Color.WHITE).text = "Your team"
	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 10)
	box.add_child(trow)
	var group := ButtonGroup.new()
	for t in [["robber", "Convicts", Color(1.0, 0.5, 0.4)], ["cop", "Cops", Color(0.5, 0.7, 1.0)]]:
		var b := Button.new()
		b.text = t[1]
		b.toggle_mode = true
		b.button_group = group
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 50
		b.add_theme_font_size_override("font_size", 24)
		b.add_theme_color_override("font_pressed_color", t[2])
		b.add_theme_color_override("font_hover_pressed_color", t[2])
		var id: String = t[0]
		b.pressed.connect(func(): team = id)
		trow.add_child(b)
		team_b[id] = b
	var tinfo := _label(box, 16, Color(0.7, 0.78, 0.9))
	tinfo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tinfo.custom_minimum_size.x = 620
	tinfo.text = "Convicts: out of prison with $60 and their fists. Mug, steal, rob, buy guns and cars.\n" \
		+ "Cops: Glock, pump shotgun, AR-15. Answer the radio calls, cuff robbers and book them."
	_set_team(team)

	var solo := _button(box, "Play solo")
	solo.pressed.connect(_solo)
	var host_b := _button(box, "Host an online game")
	host_b.pressed.connect(_host)

	_label(box, 20, Color.WHITE).text = "Join a friend: their Tailscale address (100.x.y.z)"
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	addr_e = LineEdit.new()
	addr_e.placeholder_text = "100.x.y.z"
	addr_e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	addr_e.add_theme_font_size_override("font_size", 24)
	addr_e.text_submitted.connect(func(_t): _join())
	row.add_child(addr_e)
	var join_b := _button(row, "Join")
	join_b.custom_minimum_size.x = 140
	join_b.pressed.connect(_join)

	status_l = _label(box, 20, Color(1.0, 0.9, 0.6))
	status_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_l.custom_minimum_size = Vector2(620, 60)

	var info := _label(box, 18, Color(0.7, 0.78, 0.9))
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var addr: Dictionary = Net.my_addresses()
	if addr.tailscale.size() > 0:
		info.text = "Your Tailscale address: %s\nIf you host, give this to your friends." % addr.tailscale[0]
	else:
		info.text = "Tailscale is not running on this computer. Install it from tailscale.com and sign in, " \
			+ "or play with friends on the same Wi-Fi."
		if addr.lan.size() > 0:
			info.text += "\nYour Wi-Fi address: %s" % addr.lan[0]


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
	b.add_theme_font_size_override("font_size", 26)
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
