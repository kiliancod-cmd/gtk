extends Node
## Things you buy and keep.
##
## Properties: three places in town that convicts can buy (the Shack, the
## Downtown Loft, the Hillside Villa). Each belongs to one player at a time
## (online everybody sees whose it is). Inside your own place you can buy and
## take drugs, and it is a hideout: the heat dies down much faster in there.
## Drugs are made-up stuff with a short effect each (and a screen that
## wobbles). Take too much in a short time and you pass out.
##
## The private hangar at the airfield: rent a bay ($20,000), buy planes there
## and keep up to four of them. Planes in your bay are safe even when you get
## busted; a plane you leave outside is not.
##
## Keys 1 to 5 drive the menus (like the gun shop). Owned by story.gd.

const Airplane = preload("res://scripts/plane.gd")

const HANGAR_PRICE := 20000
const BAY_SIZE := 4
const PLANES := [   # name, paint scheme, price, engine power
	["Trainer", 3, 18000, 0.9],
	["Tourer", 1, 25000, 1.0],
	["Sport", 2, 40000, 1.3],
]
const DRUGS := [    # id, name, price, what it does, how long (s)
	["green", "Green", 40, "heals you, slows you down a bit", 40.0],
	["rush", "Rush", 150, "you run a lot faster", 60.0],
	["numb", "Numb", 250, "bullets hurt half as much", 60.0],
	["rainbow", "Rainbow", 400, "the world melts and you jump like a cat", 45.0],
]
const OVERDOSE := 4        # this many doses within OD_WINDOW and you pass out
const OD_WINDOW := 120.0

const FX_SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float wobble = 0.0;
uniform float hue = 0.0;
uniform float sat = 1.0;
uniform float dark = 0.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform float tint_amt = 0.0;

vec3 hue_shift(vec3 c, float a) {
	const vec3 k = vec3(0.57735);
	float ca = cos(a);
	return c * ca + cross(k, c) * sin(a) + k * dot(k, c) * (1.0 - ca);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	uv.x += sin(uv.y * 11.0 + TIME * 2.1) * 0.007 * wobble;
	uv.y += cos(uv.x * 9.0 + TIME * 1.6) * 0.007 * wobble;
	vec3 c = texture(screen_tex, uv).rgb;
	if (wobble > 0.5) {
		// colour fringes
		c.r = texture(screen_tex, uv + vec2(0.004 * wobble, 0.0)).r;
		c.b = texture(screen_tex, uv - vec2(0.004 * wobble, 0.0)).b;
	}
	c = hue_shift(c, hue);
	float g = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(g), c, sat);
	c = mix(c, c * tint.rgb, tint_amt);
	float v = distance(SCREEN_UV, vec2(0.5));
	c *= 1.0 - dark * smoothstep(0.3, 0.75, v);
	COLOR = vec4(c, 1.0);
}
"""

var owners := {}          # property index -> peer id that owns it
var owner_names := {}
var hangar := false       # we rent a bay
var bay: Array = []       # plane types (index into PLANES) parked in our bay
var effects := {}         # drug id -> seconds left
var doses: Array = []     # when we took each recent dose
var _fx_layer: CanvasLayer
var _fx_mat: ShaderMaterial
var _fx_rect: ColorRect
var _hue := 0.0


func _ready() -> void:
	_fx_layer = CanvasLayer.new()
	_fx_layer.layer = 0
	add_child(_fx_layer)
	_fx_rect = ColorRect.new()
	_fx_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fx_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = FX_SHADER
	_fx_mat = ShaderMaterial.new()
	_fx_mat.shader = sh
	_fx_rect.material = _fx_mat
	_fx_rect.visible = false
	_fx_layer.add_child(_fx_rect)


# ---------------------------------------------------------------- where are we

func me() -> int:
	return Net.my_id() if Net.active else 1


func mine(i: int) -> bool:
	return owners.get(i, -1) == me()


## The property we are standing in (-1: none).
func here() -> int:
	var p := Game.player
	if p == null or p.vehicle:
		return -1
	return Game.city.property_at(p.global_position)


## Standing in front of a property's door (outside).
func _at_door() -> int:
	var p := Game.player
	if p == null or p.vehicle:
		return -1
	var props: Array = Game.city.properties
	for i in props.size():
		var d: Vector3 = props[i].door + Vector3(0, 0, -1.2)
		if Vector2(p.global_position.x - d.x, p.global_position.z - d.z).length() < 2.6:
			return i
	return -1


func in_hangar() -> bool:
	var p := Game.player
	return p != null and p.vehicle == null and Game.city.in_hangar(p.global_position)


## In our own place: the police lose track of us quickly.
func hideout() -> bool:
	var i := here()
	return i >= 0 and mine(i)


# ---------------------------------------------------------------- prompts and menus

func hint() -> String:
	var i := _at_door()
	if i < 0:
		i = here()
	if i >= 0:
		var pr: Dictionary = Game.city.properties[i]
		if mine(i):
			return "Your place: %s. Press 1 to 4 to buy and take something" % pr.name if here() == i else ""
		if owners.has(i):
			return "%s belongs to %s" % [pr.name, owner_names.get(i, "someone")]
		if Net.my_team == "cop":
			return "%s is for sale (to civilians, not officers on duty)" % pr.name
		return "E  buy %s for $%s" % [pr.name, Game.hud._commas(pr.price)]
	return ""


func interact() -> bool:
	var i := _at_door()
	if i < 0:
		i = here()
	if i < 0 or owners.has(i) or Net.my_team == "cop":
		return false
	var pr: Dictionary = Game.city.properties[i]
	if Game.money < pr.price:
		Game.say("%s costs $%s. You don't have that kind of money yet." % [pr.name, Game.hud._commas(pr.price)])
		Sfx.play_ui("click")
		return true
	Game.money -= pr.price
	Sfx.play_ui("cash")
	set_owner_of(i, me(), Net.my_name if Net.active else "you")
	if Net.active:
		Net.estate_owner(i)
	Game.hud.big_text(pr.name.to_upper(), 2.5)
	Game.say("%s is yours. Walk in: press 1 to 4 for the stash. The police lose track of you in here." % pr.name)
	return true


## Menu text for the panel on the left (empty: no menu here).
func panel() -> String:
	if in_hangar():
		return _hangar_menu()
	var i := here()
	if i >= 0 and mine(i):
		return _drug_menu(i)
	return ""


## Number key k (0-based) pressed. Returns true if a menu here used it.
func key(k: int) -> bool:
	if in_hangar():
		_hangar_key(k)
		return true
	var i := here()
	if i >= 0 and mine(i):
		if k < DRUGS.size():
			take(k)
		return true
	return false


# ---------------------------------------------------------------- owners (shared online)

func set_owner_of(i: int, peer: int, who: String) -> void:
	owners[i] = peer
	owner_names[i] = who
	var tag: Label3D = Game.city.properties[i].sign
	if peer == me():
		tag.text = "YOUR PLACE"
		tag.modulate = Color(1.0, 0.85, 0.3)
	else:
		tag.text = "SOLD\n%s" % who
		tag.modulate = Color(1.0, 0.6, 0.5)


## A player left: their places are back on the market.
func free_owner(peer: int) -> void:
	for i in owners.keys():
		if owners[i] == peer:
			owners.erase(i)
			owner_names.erase(i)
			var pr: Dictionary = Game.city.properties[i]
			pr.sign.text = "FOR SALE\n$%s" % Game.hud._commas(pr.price)
			pr.sign.modulate = Color(0.55, 1.0, 0.55)


func owned_by_me() -> Array:
	var r: Array = []
	for i in owners:
		if owners[i] == me():
			r.append(i)
	return r


# ---------------------------------------------------------------- drugs

func _drug_menu(i: int) -> String:
	var lines: Array = [Game.city.properties[i].name.to_upper(), "the stash", ""]
	for k in DRUGS.size():
		var d: Array = DRUGS[k]
		lines.append("%d  %s   $%d\n     %s" % [k + 1, d[1], d[2], d[3]])
	lines.append("")
	var recent := _recent_doses()
	if recent >= 2:
		lines.append("Careful: %d doses in the last two minutes" % recent)
	lines.append("Your cash: $%s" % Game.hud._commas(Game.money))
	return "\n".join(lines)


func _recent_doses() -> int:
	var n := 0
	for t in doses:
		if Game.now() - t < OD_WINDOW:
			n += 1
	return n


func take(k: int) -> void:
	var d: Array = DRUGS[k]
	if Game.money < d[2]:
		Game.say("Not enough cash for %s ($%d)" % [d[1], d[2]])
		Sfx.play_ui("click")
		return
	Game.money -= d[2]
	doses.append(Game.now())
	while doses.size() > 8:
		doses.pop_front()
	effects[d[0]] = d[4]
	Sfx.play_ui("cash")
	Sfx.play("throw", Game.player.global_position + Vector3.UP, -6.0, 0.6, 3.0)
	Game.say("You took some %s: %s" % [d[1], d[3]])
	if _recent_doses() >= OVERDOSE:
		_overdose()


func _overdose() -> void:
	effects.clear()
	doses.clear()
	Game.say("Way too much. Everything goes dark ...")
	Game.player.death_text = "OVERDOSE"
	Game.player.die()


## Something cleared our head (death, arrest).
func sober_up() -> void:
	effects.clear()


func has(id: String) -> bool:
	return effects.get(id, 0.0) > 0.0


func speed_mult() -> float:
	var m := 1.0
	if has("rush"):
		m *= 1.45
	if has("green"):
		m *= 0.88
	return m


func damage_mult() -> float:
	return 0.5 if has("numb") else 1.0


func jump_mult() -> float:
	return 1.6 if has("rainbow") else 1.0


func _process(delta: float) -> void:
	for id in effects.keys():
		effects[id] -= delta
		if effects[id] <= 0.0:
			effects.erase(id)
			Game.say("The %s wears off" % id.capitalize())
	var p := Game.player
	if p and not p.dead and has("green") and p.health < 100.0:
		p.health = minf(100.0, p.health + 2.5 * delta)
	# What the screen looks like
	var wobble := 0.0
	var sat := 1.0
	var dark := 0.0
	var tint_amt := 0.0
	var tint := Color(1, 1, 1)
	if has("green"):
		wobble = maxf(wobble, 0.4)
		sat = 1.35
		tint = Color(0.8, 1.0, 0.75)
		tint_amt = 0.35
	if has("rush"):
		wobble = maxf(wobble, 0.25)
		sat *= 1.3
		if p and p.velocity.length() > 6.0:
			Game.cam_rig.shake(0.08)
	if has("numb"):
		sat *= 0.45
		dark = 0.55
	if has("rainbow"):
		wobble = 1.4
		_hue += delta * 1.3
	else:
		_hue = move_toward(_hue, 0.0, delta * 2.0)
	var on := wobble > 0.0 or sat != 1.0 or dark > 0.0 or absf(_hue) > 0.001
	_fx_rect.visible = on
	if on:
		_fx_mat.set_shader_parameter("wobble", wobble)
		_fx_mat.set_shader_parameter("hue", _hue)
		_fx_mat.set_shader_parameter("sat", sat)
		_fx_mat.set_shader_parameter("dark", dark)
		_fx_mat.set_shader_parameter("tint", tint)
		_fx_mat.set_shader_parameter("tint_amt", tint_amt)


# ---------------------------------------------------------------- the private hangar

func _hangar_menu() -> String:
	var lines: Array = ["PRIVATE HANGAR", ""]
	if not hangar:
		lines.append("1  Rent a bay here   $%s" % Game.hud._commas(HANGAR_PRICE))
		lines.append("     room for %d planes of your own," % BAY_SIZE)
		lines.append("     safe even when the police take everything else")
	else:
		for k in PLANES.size():
			var pl: Array = PLANES[k]
			lines.append("%d  Buy a %s   $%s%s" % [k + 1, pl[0], Game.hud._commas(pl[2]), "   (faster)" if pl[3] > 1.0 else ""])
		lines.append("4  Roll out a plane%s" % ("" if bay.is_empty() else ": the %s" % PLANES[bay[0]][0]))
		lines.append("5  Put away the plane parked in here")
		lines.append("")
		var names: Array = []
		for t in bay:
			names.append(PLANES[t][0])
		lines.append("In your bay (%d/%d): %s" % [bay.size(), BAY_SIZE, ", ".join(names) if names.size() > 0 else "nothing yet"])
	lines.append("Your cash: $%s" % Game.hud._commas(Game.money))
	return "\n".join(lines)


func _hangar_key(k: int) -> void:
	if not hangar:
		if k != 0:
			return
		if Game.money < HANGAR_PRICE:
			Game.say("A bay costs $%s" % Game.hud._commas(HANGAR_PRICE))
			Sfx.play_ui("click")
			return
		Game.money -= HANGAR_PRICE
		hangar = true
		Sfx.play_ui("cash")
		Game.say("You rent a bay in the private hangar. Buy planes here (1 to 3) and keep them safe.")
		return
	if k < PLANES.size():
		if bay.size() >= BAY_SIZE:
			Game.say("Your bay is full (%d planes)" % BAY_SIZE)
			return
		var pl: Array = PLANES[k]
		if Game.money < pl[2]:
			Game.say("The %s costs $%s" % [pl[0], Game.hud._commas(pl[2])])
			Sfx.play_ui("click")
			return
		Game.money -= pl[2]
		bay.append(k)
		Sfx.play_ui("cash")
		Game.say("A new %s is waiting in your bay. Press 4 to roll it out." % pl[0])
	elif k == 3:
		roll_out()
	elif k == 4:
		store()


## Where a plane is parked inside the hangar, facing the door.
func _spot() -> Vector3:
	var r: Rect2 = Game.city.HANGAR_RECT
	return Vector3(r.position.x + 13.0, 0.05, r.get_center().y)


func roll_out() -> Node3D:
	if bay.is_empty():
		Game.say("There are no planes in your bay. Buy one first (1 to 3).")
		return null
	for v in get_tree().get_nodes_in_group("vehicle"):
		if not v.wrecked and v.global_position.distance_to(_spot()) < 9.0:
			Game.say("Something is parked in the way. Move it out first.")
			return null
	var t: int = bay.pop_front()
	var pl: Array = PLANES[t]
	var v := Airplane.new()
	v.scheme = pl[1]
	v.model_name = pl[0]
	v.boost = pl[3]
	v.position = _spot()
	v.rotation.y = PI / 2   # nose to the door, towards the runway
	Game.world.add_child(v)
	v.set_meta("owner", me())
	v.set_meta("keep", true)
	if Net.active:
		Net.claim(v)
	Sfx.play_ui("cash", -12.0)
	Game.say("Your %s is out. F to get in; taxi out to the runway." % pl[0])
	return v


func store() -> void:
	var best: Node3D = null
	for v in get_tree().get_nodes_in_group("vehicle"):
		if v.has_method("is_plane") and not v.has_method("is_jet") and not v.wrecked and Game.city.in_hangar(v.global_position):
			if v.get_meta("owner", -1) == me():
				best = v
				break
	if best == null:
		Game.say("Park one of your own planes in here first (one you bought)")
		return
	if bay.size() >= BAY_SIZE:
		Game.say("Your bay is full")
		return
	var t := 1
	for k in PLANES.size():
		if PLANES[k][0] == best.model_name:
			t = k
	bay.append(t)
	if Net.active:
		Net.remove_vehicle(best)
	best.queue_free()
	Sfx.play("door", Game.player.global_position, -2.0, 0.7, 4.0)
	Game.say("The %s is in your bay, safe and sound" % PLANES[t][0])
