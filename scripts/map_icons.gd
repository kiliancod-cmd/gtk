extends Control
## Landmark icons drawn over a map: the minimap (turns with your view, icons
## past its edge stick to the border) or the big map (M, north up).
## Each place gets a coloured disc with a letter; houses are small dots.

const KINDS := {   # kind: [colour, letter, name in the legend]
	"guns": [Color(1.0, 0.5, 0.2), "G", "Cubeburg Arms (guns)"],
	"cars": [Color(1.0, 0.82, 0.2), "C", "Cubeburg Motors (cars)"],
	"realty": [Color(0.3, 0.85, 0.5), "R", "Cubeburg Realty (hideouts)"],
	"planes": [Color(0.4, 0.75, 1.0), "A", "Cubeburg Aviation (planes)"],
	"hangar": [Color(0.55, 0.62, 0.9), "H", "Private hangar"],
	"chop": [Color(0.8, 0.5, 0.25), "S", "Rusty's Auto (sell stolen cars)"],
	"bank": [Color(1.0, 0.85, 0.3), "B", "Cubeburg Savings Bank (vault heist)"],
	"stash": [Color(0.75, 0.3, 0.9), "X", "Dealers' stash (heist, guarded)"],
	"van": [Color(1.0, 0.85, 0.3), "$", "Armoured cash van (heist)"],
	"property": [Color(0.7, 0.45, 0.95), "P", "Hideout (gold: yours)"],
	"drugs": [Color(0.95, 0.3, 0.75), "D", "Drug dealer"],
	"shop": [Color(0.35, 0.78, 0.35), "$", "Shop (hold-up)"],
	"police": [Color(0.3, 0.5, 1.0), "PD", "Police station"],
	"clinic": [Color(1.0, 0.35, 0.35), "+", "Clinic"],
	"prison": [Color(0.55, 0.55, 0.6), "J", "Prison"],
	"base": [Color(0.5, 0.6, 0.3), "M", "Air base (guarded)"],
}
const HOUSE := Color(0.85, 0.7, 0.5)
const EDGE_KINDS := ["guns", "cars", "realty", "planes", "property", "drugs", "police", "clinic", "chop", "bank", "stash", "van"]

var full := false             # the big map: north up, fixed area
var world_center := Vector2.ZERO
var world_size := 1.0         # metres across (big map)
var mini_size := 140.0        # metres across (minimap)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		queue_redraw()


## Where a world point lands on this control, and whether it is inside.
func _to_screen(p: Vector3) -> Array:
	if full:
		var u := (Vector2(p.x, p.z) - world_center) / world_size + Vector2(0.5, 0.5)
		var s := u * size
		return [s, Rect2(Vector2.ZERO, size).has_point(s)]
	var me := Game.player_body().global_position
	var yaw: float = Game.cam_rig.yaw
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var up := Vector3(-sin(yaw), 0, -cos(yaw))
	var d := p - me
	var k := size.x / mini_size
	var off := Vector2(d.dot(right), -d.dot(up)) * k
	var half := size * 0.5 - Vector2(9, 9)
	return [size * 0.5 + off, absf(off.x) <= half.x and absf(off.y) <= half.y]


func _clamp_edge(s: Vector2) -> Vector2:
	var c := size * 0.5
	var off := s - c
	var half := size * 0.5 - Vector2(9, 9)
	var f := maxf(absf(off.x) / half.x, absf(off.y) / half.y)
	return c + off / maxf(f, 1.0)


func _draw() -> void:
	if Game.city == null or Game.player == null:
		return
	var font := ThemeDB.fallback_font
	var fs := 15 if full else 12
	var r := 10.0 if full else 7.5
	# Houses you can break into (robbers): small dots, only the ones in view
	if Net.my_team == "robber":
		for h in Game.city.houses:
			var hs: Array = _to_screen(h.door)
			if hs[1]:
				draw_rect(Rect2(hs[0] - Vector2(2, 2), Vector2(4, 4)), HOUSE)
	var estate = Game.story.estate if Game.story else null
	# Shops first (small, underneath), then the places that matter
	var order: Array = Game.city.landmarks.filter(func(l): return l.kind == "shop")
	order.append_array(Game.city.landmarks.filter(func(l): return l.kind != "shop"))
	for lm in order:
		var kind: String = lm.kind
		var spec: Array = KINDS[kind]
		var c: Color = spec[0]
		if kind == "property" and estate and estate.mine(lm.i):
			c = Color(1.0, 0.82, 0.25)
		var lpos: Vector3 = lm.pos
		if lm.has("node"):
			# Something that moves (the cash van)
			if not is_instance_valid(lm.node):
				continue
			lpos = lm.node.global_position
		var sp: Array = _to_screen(lpos)
		var at: Vector2 = sp[0]
		var a := 1.0
		if not sp[1]:
			if full or kind not in EDGE_KINDS:
				continue
			at = _clamp_edge(at)
			a = 0.7
		var rr := r if kind != "shop" else r * 0.8
		if full and kind == "shop":
			# On the big map, shops are little green dots: the "$" badges hid the streets
			draw_circle(at, 4.5, Color(0, 0, 0, 0.7))
			draw_circle(at, 3.2, c)
			continue
		draw_circle(at, rr + 1.5, Color(0, 0, 0, 0.7 * a))
		draw_circle(at, rr, Color(c.r, c.g, c.b, a))
		var txt: String = spec[1]
		var tfs := fs if txt.length() == 1 else fs - 3
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs).x
		draw_string(font, at + Vector2(-tw * 0.5, tfs * 0.36), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs, Color(0.05, 0.05, 0.08, a))
		if full and kind != "shop":
			draw_string_outline(font, at + Vector2(r + 4, 5), lm.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color(0, 0, 0, 0.8))
			draw_string(font, at + Vector2(r + 4, 5), lm.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1))
	if not full:
		return
	# The big map also shows the other players, police calls, and you
	for id in Net.puppets:
		var pup = Net.puppets[id]
		if not is_instance_valid(pup):
			continue
		var ps: Array = _to_screen(pup.global_position)
		var pc := Color(0.35, 0.55, 1.0) if pup.team == "cop" else Color(1.0, 0.4, 0.3)
		draw_circle(ps[0], 6.0, Color(0, 0, 0))
		draw_circle(ps[0], 4.5, pc)
		draw_string_outline(font, ps[0] + Vector2(8, 5), pup.player_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color(0, 0, 0))
		draw_string(font, ps[0] + Vector2(8, 5), pup.player_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, pc)
	if Game.story and Net.my_team == "cop":
		for inc in Game.story.incidents:
			var isp: Array = _to_screen(inc.pos)
			draw_circle(isp[0], 9.0, Color(1, 0.2, 0.15))
			draw_string(font, isp[0] + Vector2(-3, 6), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1))
		if not Game.story.custody.is_empty():
			var b: Rect2 = Game.city.booking
			var bs: Array = _to_screen(Vector3(b.get_center().x, 0, b.get_center().y))
			draw_circle(bs[0], 9.0, Color(0.3, 0.55, 1.0))
			draw_string(font, bs[0] + Vector2(-5, 6), "B", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1))
	var me: Array = _to_screen(Game.player_body().global_position)
	var yaw: float = Game.cam_rig.yaw
	var f := Vector2(-sin(yaw), -cos(yaw))
	var sd := Vector2(-f.y, f.x)
	var tip: Vector2 = me[0] + f * 13.0
	var pts := PackedVector2Array([tip, me[0] - f * 8.0 + sd * 8.0, me[0] - f * 4.0, me[0] - f * 8.0 - sd * 8.0])
	draw_colored_polygon(pts, Color(1, 0.25, 0.2))
	draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(0, 0, 0), 2.0)
