extends Control
## The item bar at the bottom of the screen: one slot per weapon you carry
## (number key, picture, rounds left; the one in your hands lit up), then
## your other gear: body armour, the lock pick, a cop's handcuffs.
## The gun pictures are the real gun models, drawn once into small images.

const Weapons = preload("res://scripts/weapons.gd")

const SLOT := Vector2(92, 78)
const GAP := 8.0
const GOLD := Color(1.0, 0.82, 0.3)

static var _icons := {}       # gun id -> ViewportTexture (drawn once per game)

var _sig := ""                # what the bar shows: rebuilt when this changes
var _slots: Array = []        # [{panel, count, id}]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	var p := Game.player
	if p == null:
		return
	visible = p.vehicle == null and not p.dead and not p.jailed and p.seat == null
	if not visible:
		return
	var sig := ""
	for w in p.weapons:
		sig += w.id + ","
	sig += "|%s|%s|%s" % [Game.armour > 0.0, Game.lockpick, Net.my_team == "cop"]
	if sig != _sig:
		_sig = sig
		_build(p)
	for k in _slots.size():
		var s: Dictionary = _slots[k]
		if s.has("weapon"):
			var w: Dictionary = p.weapons[s.weapon]
			var t := "Fists"
			if w.kind != "melee":
				t = "%d" % w.ammo if w.clip <= 0 else "%d/%d" % [w.loaded, w.ammo]
			if s.count.text != t:
				s.count.text = t
			var on: bool = s.weapon == p.wi
			s.style.border_color = GOLD if on else Color(1, 1, 1, 0.18)
			s.style.bg_color = Color(0.2, 0.17, 0.08, 0.82) if on else Color(0.05, 0.06, 0.09, 0.66)
			s.panel.scale = Vector2.ONE * (1.08 if on else 1.0)
		elif s.id == "armour":
			s.count.text = "%d%%" % int(Game.armour)


func _build(p: Node) -> void:
	for c in get_children():
		c.queue_free()
	_slots.clear()
	var items: Array = []
	for k in p.weapons.size():
		items.append({"weapon": k, "id": p.weapons[k].id, "key": str(k + 1) if k < 5 else ""})
	if Game.armour > 0.0:
		items.append({"id": "armour", "key": ""})
	if Game.lockpick:
		items.append({"id": "lockpick", "key": ""})
	if Net.my_team == "cop":
		items.append({"id": "cuffs", "key": ""})
	var n := items.size()
	var total := n * SLOT.x + (n - 1) * GAP + (GAP * 2.0 if items.size() > p.weapons.size() else 0.0)
	var x := -total * 0.5
	for k in n:
		var it: Dictionary = items[k]
		if k == p.weapons.size() and k > 0:
			x += GAP * 2.0      # a little gap between the guns and the gear
		var panel := Panel.new()
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.05, 0.06, 0.09, 0.66)
		st.set_corner_radius_all(8)
		st.set_border_width_all(2)
		st.border_color = Color(1, 1, 1, 0.18)
		panel.add_theme_stylebox_override("panel", st)
		panel.position = Vector2(x, 0)
		panel.size = SLOT
		panel.pivot_offset = SLOT * 0.5
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(panel)
		var pic: Control
		if it.has("weapon") and it.id != "fists":
			var tr := TextureRect.new()
			tr.texture = _gun_icon(it.id)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			pic = tr
		else:
			pic = Drawn.new()
			pic.what = it.id
		pic.position = Vector2(6, 8)
		pic.size = Vector2(SLOT.x - 12, SLOT.y - 26)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(pic)
		var key := _text(panel, it.key, 15, Color(1, 1, 1, 0.75))
		key.position = Vector2(6, 2)
		var count := _text(panel, "", 15, Color(0.95, 0.95, 0.9))
		count.position = Vector2(0, SLOT.y - 22)
		count.size = Vector2(SLOT.x - 6, 20)
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var name_t := {"armour": "Armour", "lockpick": "Lock pick", "cuffs": "Cuffs", "fists": "Fists"}
		if name_t.has(it.id) and it.id != "armour":
			count.text = name_t[it.id]
		var s := {"panel": panel, "count": count, "id": it.id, "style": st}
		if it.has("weapon"):
			s.weapon = it.weapon
		_slots.append(s)
		x += SLOT.x + GAP


func _text(parent: Node, t: String, size: int, c: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


## A side view of the gun, drawn once into a small image (its own little world
## with a light), barrel pointing right.
func _gun_icon(id: String) -> Texture2D:
	if _icons.has(id) and is_instance_valid(_icons[id].vp):
		return _icons[id].tex
	var vp := SubViewport.new()
	vp.size = Vector2i(192, 112)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	# Kept on the HUD so the picture stays around for the whole game
	Game.hud.add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.85, 0.87, 0.9)
	env.environment.ambient_light_energy = 0.9
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.6, 0.9, 0)
	sun.light_energy = 1.6
	vp.add_child(sun)
	var gun := Weapons.model(id)
	vp.add_child(gun)
	var box: AABB = gun.mesh.get_aabb()
	box = AABB(box.position * gun.scale, box.size * gun.scale)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.size = box.size.z * 1.12
	var c := box.get_center()
	cam.position = Vector3(3.0, c.y, c.z)
	vp.add_child(cam)
	cam.look_at(c, Vector3.UP)
	cam.current = true
	_icons[id] = {"vp": vp, "tex": vp.get_texture()}
	return _icons[id].tex


## Pictures for the things that aren't guns: a fist, a vest, a lock pick,
## handcuffs. Plain shapes, drawn with lines and polygons.
class Drawn extends Control:
	var what := ""

	func _draw() -> void:
		var s := size
		var c := s * 0.5
		var u := minf(s.x, s.y) / 50.0
		match what:
			"fists":
				var skin := Color(0.93, 0.74, 0.58)
				var dark := Color(0.6, 0.42, 0.3)
				draw_rect(Rect2(c + Vector2(-13, -10) * u, Vector2(26, 24) * u), skin)
				for k in 4:
					draw_rect(Rect2(c + Vector2(-13 + k * 6.5, -16) * u, Vector2(6, 9) * u), skin)
					draw_line(c + Vector2(-13 + k * 6.5, -16) * u, c + Vector2(-13 + k * 6.5, -7) * u, dark, 1.5)
				draw_rect(Rect2(c + Vector2(-19, -6) * u, Vector2(8, 13) * u), skin)
				draw_rect(Rect2(c + Vector2(-13, -16) * u, Vector2(26, 30) * u), dark, false, 1.5)
			"armour":
				var blue := Color(0.3, 0.45, 0.75)
				var pts := PackedVector2Array([c + Vector2(-16, -18) * u, c + Vector2(-7, -18) * u, c + Vector2(0, -11) * u,
					c + Vector2(7, -18) * u, c + Vector2(16, -18) * u, c + Vector2(17, 18) * u, c + Vector2(-17, 18) * u])
				draw_colored_polygon(pts, blue)
				draw_polyline(pts + PackedVector2Array([pts[0]]), Color(0.15, 0.2, 0.35), 2.0)
				draw_rect(Rect2(c + Vector2(-11, 0) * u, Vector2(8, 7) * u), Color(0.2, 0.3, 0.55))
				draw_rect(Rect2(c + Vector2(3, 0) * u, Vector2(8, 7) * u), Color(0.2, 0.3, 0.55))
			"lockpick":
				var steel := Color(0.8, 0.82, 0.86)
				draw_line(c + Vector2(-18, 8) * u, c + Vector2(14, -8) * u, steel, 3.0 * u)
				draw_line(c + Vector2(14, -8) * u, c + Vector2(18, -14) * u, steel, 3.0 * u)
				draw_line(c + Vector2(-18, 14) * u, c + Vector2(12, 14) * u, steel, 3.0 * u)
				draw_line(c + Vector2(12, 14) * u, c + Vector2(12, 9) * u, steel, 3.0 * u)
				draw_rect(Rect2(c + Vector2(-22, 4) * u, Vector2(8, 13) * u), Color(0.25, 0.25, 0.28))
			"cuffs":
				var steel := Color(0.78, 0.8, 0.84)
				draw_arc(c + Vector2(-10, 4) * u, 9.0 * u, 0.0, TAU, 24, steel, 3.0 * u)
				draw_arc(c + Vector2(10, 4) * u, 9.0 * u, 0.0, TAU, 24, steel, 3.0 * u)
				draw_line(c + Vector2(-2, -4) * u, c + Vector2(2, -4) * u, steel, 3.0 * u)
				draw_rect(Rect2(c + Vector2(-13, -10) * u, Vector2(6, 5) * u), steel)
				draw_rect(Rect2(c + Vector2(7, -10) * u, Vector2(6, 5) * u), steel)
