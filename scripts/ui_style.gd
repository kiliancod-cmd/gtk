extends RefCounted
## The look shared by the HUD and the menus: colours, panels, a bold font,
## a theme for buttons, fields and sliders, and key caps in prompts
## ("F  get in" shows F as a little gold key).

const TEXT := Color(0.95, 0.96, 0.98)
const DIM := Color(0.66, 0.71, 0.79)
const GOLD := Color(1.0, 0.78, 0.28)
const INK := Color(0.07, 0.07, 0.09)        # dark text on gold
const MONEY := Color(0.45, 0.95, 0.52)
const COP := Color(0.42, 0.64, 1.0)
const ROBBER := Color(1.0, 0.44, 0.34)
const RADIO := Color(0.93, 0.29, 0.25)
const WARN := Color(1.0, 0.62, 0.25)
const PANEL := Color(0.05, 0.06, 0.09, 0.8)

static var _bold: Font
static var _theme: Theme
static var _seg_re: RegEx


static func bold() -> Font:
	if _bold == null:
		var f := FontVariation.new()
		f.base_font = ThemeDB.fallback_font
		f.variation_embolden = 0.85
		_bold = f
	return _bold


## A rounded box: bg colour, corner radius, padding (sides; top and bottom get
## 60% of it), and an optional border.
static func box(bg: Color, radius := 8, pad := 10.0, border := Color(0, 0, 0, 0), bw := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad * 0.6
	s.content_margin_bottom = pad * 0.6
	if bw > 0:
		s.border_color = border
		s.set_border_width_all(bw)
	s.anti_aliasing = true
	return s


## The standard dark see-through panel of the HUD.
static func panel(pad := 12.0, radius := 8) -> StyleBoxFlat:
	return box(PANEL, radius, pad, Color(1, 1, 1, 0.07), 1)


## A bar: fill colour on a dark track, both rounded.
static func style_bar(bar: ProgressBar, fill: Color, radius := 3) -> void:
	bar.show_percentage = false
	var f := box(fill, radius, 0.0)
	var b := box(Color(0, 0, 0, 0.55), radius, 0.0)
	bar.add_theme_stylebox_override("fill", f)
	bar.add_theme_stylebox_override("background", b)


static func hexc(c: Color) -> String:
	return "#" + c.to_html(true)


static func esc(t: String) -> String:
	return t.replace("[", "[lb]")


static func keycap(k: String) -> String:
	return "[bgcolor=%s][color=%s][b] %s [/b][/color][/bgcolor]" % [hexc(GOLD), hexc(INK), esc(k)]


## A prompt as rich text: every "KEY  what it does" part (the key, then two
## spaces) gets a key cap; parts are separated by three or more spaces.
static func hint_bb(text: String) -> String:
	if _seg_re == null:
		_seg_re = RegEx.create_from_string(" {3,}")
	var lines: PackedStringArray = []
	for line in text.split("\n"):
		var parts: PackedStringArray = []
		for seg in _seg_re.sub(line.strip_edges(), "\t", true).split("\t", false):
			parts.append(_seg_bb(seg))
		lines.append("[color=%s]  ·  [/color]".replace("%s", hexc(Color(1, 1, 1, 0.35))).join(parts))
	return "\n".join(lines)


static func _seg_bb(seg: String) -> String:
	var i := seg.find("  ")
	if i <= 0 or i > 18:
		return esc(seg)
	var key := seg.substr(0, i)
	var rest := seg.substr(i).strip_edges()
	if key.begins_with("Hold ") and key.length() <= 8:
		return "Hold " + keycap(key.substr(5)) + "  " + esc(rest)
	return keycap(key) + "  " + esc(rest)


## A menu (shop, garage, hideout ...) as rich text: the first line is the
## title, "1  thing" lines get a key cap, "-  thing" lines are dimmed and
## indented lines are small print.
static func menu_bb(text: String) -> String:
	var lines := text.split("\n")
	var out: PackedStringArray = []
	for n in lines.size():
		var line: String = lines[n]
		if n == 0:
			out.append("[font_size=24][b][color=%s]%s[/color][/b][/font_size]" % [hexc(GOLD), esc(line)])
			continue
		if line.length() >= 3 and line[0].is_valid_int() and line.substr(1, 2) == "  ":
			out.append(keycap(line[0]) + "  " + esc(line.substr(3)))
		elif line.begins_with("-  "):
			out.append("[color=%s]      %s[/color]" % [hexc(Color(1, 1, 1, 0.38)), esc(line.substr(1).strip_edges())])
		elif line.begins_with("  ") or line.begins_with("\t"):
			out.append("[font_size=17][color=%s]      %s[/color][/font_size]" % [hexc(DIM), esc(line.strip_edges())])
		else:
			out.append(esc(line))
	return "\n".join(out)


## A rich text label for the HUD, with the outline and key-cap padding.
static func rich(size := 20) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_font_size_override("normal_font_size", size)
	r.add_theme_font_size_override("bold_font_size", size)
	r.add_theme_font_override("bold_font", bold())
	r.add_theme_color_override("default_color", TEXT)
	r.add_theme_constant_override("text_highlight_h_padding", 4)
	r.add_theme_constant_override("text_highlight_v_padding", 1)
	r.add_theme_constant_override("line_separation", 4)
	return r


## A tick box: an outlined square, or a gold one with a dark tick.
static func _check_icon(on: bool) -> ImageTexture:
	var n := 20
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in n:
		for x in n:
			var edge := x < 2 or y < 2 or x >= n - 2 or y >= n - 2
			var corner := (x < 2 or x >= n - 2) and (y < 2 or y >= n - 2)
			if corner:
				continue
			if on:
				img.set_pixel(x, y, GOLD)
			elif edge:
				img.set_pixel(x, y, Color(1, 1, 1, 0.55))
			else:
				img.set_pixel(x, y, Color(0, 0, 0, 0.35))
	if on:
		# the tick: down-right from (5,10) to (8,13), then up-right to (15,6)
		for k in 4:
			for t in 2:
				img.set_pixel(5 + k, 10 + k + t, INK)
		for k in 8:
			for t in 2:
				img.set_pixel(8 + k, 13 - k + t, INK)
	return ImageTexture.create_from_image(img)


## The theme for the menus: buttons, text fields, sliders, check boxes.
static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.set_color("font_color", "Label", TEXT)
	var normal := box(Color(0.15, 0.17, 0.23, 0.95), 8, 18, Color(1, 1, 1, 0.08), 1)
	var hover := box(Color(0.21, 0.24, 0.32, 0.98), 8, 18, Color(GOLD, 0.7), 1)
	var pressed := box(GOLD, 8, 18)
	var disabled := box(Color(0.12, 0.13, 0.16, 0.6), 8, 18)
	var focus := box(Color(0, 0, 0, 0), 8, 18, GOLD, 2)
	focus.draw_center = false
	for k in [["normal", normal], ["hover", hover], ["pressed", pressed], ["hover_pressed", pressed], ["disabled", disabled], ["focus", focus]]:
		t.set_stylebox(k[0], "Button", k[1])
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_focus_color", "Button", TEXT)
	t.set_color("font_pressed_color", "Button", INK)
	t.set_color("font_hover_pressed_color", "Button", INK)
	t.set_color("font_disabled_color", "Button", Color(DIM, 0.5))
	var none := StyleBoxEmpty.new()
	for k in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		t.set_stylebox(k, "CheckBox", none)
	t.set_color("font_color", "CheckBox", TEXT)
	t.set_color("font_pressed_color", "CheckBox", TEXT)
	t.set_color("font_hover_color", "CheckBox", Color.WHITE)
	t.set_color("font_hover_pressed_color", "CheckBox", Color.WHITE)
	t.set_color("font_focus_color", "CheckBox", TEXT)
	t.set_icon("unchecked", "CheckBox", _check_icon(false))
	t.set_icon("checked", "CheckBox", _check_icon(true))
	t.set_constant("h_separation", "CheckBox", 10)
	t.set_stylebox("normal", "LineEdit", box(Color(0.04, 0.05, 0.08, 0.95), 8, 14, Color(1, 1, 1, 0.14), 1))
	t.set_stylebox("focus", "LineEdit", box(Color(0, 0, 0, 0), 8, 14, GOLD, 2))
	t.get_stylebox("focus", "LineEdit").draw_center = false
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("font_placeholder_color", "LineEdit", Color(DIM, 0.55))
	t.set_color("caret_color", "LineEdit", GOLD)
	var track := box(Color(1, 1, 1, 0.16), 3, 0.0)
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", box(GOLD, 3, 0.0))
	t.set_stylebox("grabber_area_highlight", "HSlider", box(GOLD.lightened(0.2), 3, 0.0))
	t.set_stylebox("panel", "PanelContainer", panel(16))
	return t
