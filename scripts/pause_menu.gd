extends CanvasLayer
## The game menu (Esc): resume, settings, back to the start menu, or quit.
## Alone the game pauses behind it; online the world keeps going.

const UI = preload("res://scripts/ui_style.gd")

var root: Control
var panel: PanelContainer
var main_box: VBoxContainer
var settings_box: VBoxContainer
var title_l: Label
var _sliders := {}


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UI.theme()
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.62)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)

	panel = PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	var sb := UI.box(Color(0.06, 0.07, 0.1, 0.96), 14, 34.0, Color(UI.GOLD, 0.45), 1)
	sb.content_margin_top = 26
	sb.content_margin_bottom = 30
	sb.shadow_color = Color(0, 0, 0, 0.4)
	sb.shadow_size = 24
	panel.add_theme_stylebox_override("panel", sb)
	root.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	panel.add_child(col)
	title_l = Label.new()
	title_l.add_theme_font_size_override("font_size", 38)
	title_l.add_theme_font_override("font", UI.bold())
	title_l.add_theme_color_override("font_color", UI.GOLD)
	title_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title_l)

	main_box = VBoxContainer.new()
	main_box.add_theme_constant_override("separation", 10)
	col.add_child(main_box)
	_button(main_box, "Resume", close)
	_button(main_box, "Settings", _show_settings)
	_button(main_box, "Key bindings (F1)", func():
		close()
		Game.hud.toggle_keys())
	_button(main_box, "Back to the main menu", _to_main_menu)
	_button(main_box, "Quit the game", func(): get_tree().quit())

	settings_box = VBoxContainer.new()
	settings_box.add_theme_constant_override("separation", 10)
	col.add_child(settings_box)
	_slider("volume", "Volume", 0.0, 1.0, 0.05, func(v): return "%d%%" % int(roundf(v * 100.0)))
	_slider("sens", "Mouse sensitivity", 0.3, 2.5, 0.05, func(v): return "%.2fx" % v)
	_slider("fov", "Field of view", 55.0, 100.0, 1.0, func(v): return "%d°" % int(v))
	_check("invert_y", "Invert mouse up/down")
	_check("fullscreen", "Full screen")
	_check("shadows", "Shadows (off: faster)")
	_check("show_fps", "Show frames per second")
	_button(settings_box, "Back", _show_main)

	panel.resized.connect(func():
		panel.position = (root.get_viewport_rect().size - panel.size) * 0.5)
	visible = false


func is_open() -> bool:
	return visible


func open() -> void:
	visible = true
	_show_main()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if not Net.active:
		get_tree().paused = true


func close() -> void:
	visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if not visible:
			open()
		elif settings_box.visible:
			_show_main()
		else:
			close()


func _show_main() -> void:
	title_l.text = "PAUSED" if not Net.active else "GAME MENU"
	main_box.visible = true
	settings_box.visible = false
	_fit()


func _show_settings() -> void:
	title_l.text = "SETTINGS"
	main_box.visible = false
	settings_box.visible = true
	_fit()


## Shrink the panel to what's showing and keep it in the middle.
func _fit() -> void:
	panel.reset_size()
	panel.position = (root.get_viewport_rect().size - panel.size) * 0.5


## Leave this game: online that means disconnecting.
func _to_main_menu() -> void:
	get_tree().paused = false
	if Net.active:
		Net.leave()
	Game.forget_world()
	get_tree().change_scene_to_file("res://menu.tscn")


func _button(parent: Node, text: String, f: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(400, 50)
	b.add_theme_font_size_override("font_size", 21)
	b.pressed.connect(f)
	parent.add_child(b)
	return b


func _slider(key: String, text: String, lo: float, hi: float, step: float, fmt: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	settings_box.add_child(row)
	var l := Label.new()
	l.text = text
	l.custom_minimum_size = Vector2(200, 0)
	l.add_theme_font_size_override("font_size", 19)
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.custom_minimum_size = Vector2(200, 30)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.value = float(Game.opt(key))
	row.add_child(s)
	var v := Label.new()
	v.custom_minimum_size = Vector2(70, 0)
	v.add_theme_font_size_override("font_size", 19)
	v.text = fmt.call(s.value)
	row.add_child(v)
	s.value_changed.connect(func(x: float):
		v.text = fmt.call(x)
		Game.set_option(key, x))
	_sliders[key] = s


func _check(key: String, text: String) -> void:
	var c := CheckBox.new()
	c.text = text
	c.add_theme_font_size_override("font_size", 19)
	c.button_pressed = bool(Game.opt(key))
	c.toggled.connect(func(on: bool): Game.set_option(key, on))
	settings_box.add_child(c)
