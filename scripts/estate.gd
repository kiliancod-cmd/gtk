extends Node
## Things you buy and keep.
##
## Properties: three places in town that convicts can buy at Cubeburg Realty
## (the Shack, the Downtown Loft, the Hillside Villa). Each belongs to one
## player at a time (online everybody sees whose it is). Inside your own place
## you can buy and take drugs, and it is a hideout: the heat dies down much
## faster in there. Drugs are made-up stuff with a short effect each (and a
## screen that wobbles). Take too much in a short time and you pass out.
## Street dealers on three corners sell the same stuff dearer, out in the
## open where a cop might see; a cop can bust them.
##
## Cubeburg Aviation, inside the airfield's main entrance, sells planes. They
## go to your bay in the private hangar if you rent one ($20,000, room for
## four, safe even when you get busted), otherwise onto the apron outside.
##
## The garage at your hideout: drive up to your own place's front door
## (the kerb out front) to put the car away (three fit, and they're safe
## when the police take everything else), take one out again, or have it
## resprayed and fixed up ($200): new colour, no longer a stolen car, and the
## police lose some interest if they're after it.
##
## Keys 1 to 5 drive the menus (like the gun shop). Owned by story.gd.

const Airplane = preload("res://scripts/plane.gd")
const GARAGE_SIZE := 3
const RESPRAY := 200
const PAINTS := [["cherry red", Color(0.72, 0.08, 0.1)], ["midnight blue", Color(0.08, 0.12, 0.35)], ["jet black", Color(0.06, 0.06, 0.07)],
	["pearl white", Color(0.92, 0.92, 0.9)], ["racing green", Color(0.08, 0.32, 0.15)], ["sunflower yellow", Color(0.92, 0.75, 0.1)],
	["gunmetal grey", Color(0.32, 0.34, 0.37)], ["candy orange", Color(0.9, 0.38, 0.08)]]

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
const STREET_PRICE := 1.5 # dealers on the street charge this much more
const DEALER_BUST := 250   # what a cop gets for busting one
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
var garage: Array = []    # cars in our hideout's garage: {kind, paint, health, name}
var _paint_i := 0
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
	if p == null or p.in_car():
		return -1
	return Game.city.property_at(p.global_position)


## Standing in front of a property's door (outside).
func _at_door() -> int:
	var p := Game.player
	if p == null or p.in_car():
		return -1
	var props: Array = Game.city.properties
	for i in props.size():
		var d: Vector3 = props[i].door + Vector3(0, 0, -1.2)
		if Vector2(p.global_position.x - d.x, p.global_position.z - d.z).length() < 2.6:
			return i
	return -1


## Front doors: locked unless the place is bought, and then they only open
## when the owner walks up to them (on every player's screen, so a friend can
## follow them in). Nobody else can get inside.
func _doors(delta: float) -> void:
	if Game.city == null:
		return
	var props: Array = Game.city.properties
	for i in props.size():
		var gate = props[i].get("gate")
		if gate == null:
			continue
		var open := false
		if owners.has(i):
			var who = Game.player_body() if owners[i] == me() else Net.puppets.get(owners[i])
			if who != null and is_instance_valid(who):
				var wp: Vector3 = who.global_position
				var d: Vector3 = props[i].door
				open = Vector2(wp.x - d.x, wp.z - d.z).length() < 3.6 and wp.y < 4.0
		var want := -1.75 if open else 0.0
		gate.rotation.y = move_toward(gate.rotation.y, want, 3.0 * delta)
		# Solid until it is well open, and again as soon as it starts closing
		var cs: CollisionShape3D = gate.get_meta("shape")
		cs.disabled = open and gate.rotation.y < -0.9
		if open != bool(gate.get_meta("open", false)):
			gate.set_meta("open", open)
			Sfx.play("door", props[i].door, -6.0, 1.0 if open else 0.8, 4.0)


## A locked property's door and the player trying it: the hint says so.
func locked_here() -> bool:
	var i := _at_door()
	return i >= 0 and not mine(i)


func in_hangar() -> bool:
	var p := Game.player
	return p != null and p.in_car() == null and Game.city.in_hangar(p.global_position)


func in_plane_shop() -> bool:
	var p := Game.player
	return p != null and p.in_car() == null and Game.city.in_plane_shop(p.global_position)


func in_realty() -> bool:
	for s in get_tree().get_nodes_in_group("store"):
		if s.realty and s.player_in:
			return true
	return false


## A street dealer right next to us (still in business), if any.
func dealer_near() -> Node3D:
	var p := Game.player
	if p == null or p.in_car() or p.dead:
		return null
	for n in get_tree().get_nodes_in_group("dealer"):
		if not n.dead and n.state == "dealer" and n.global_position.distance_to(p.global_position) < 2.8:
			return n
	return null


## In our own place: the police lose track of us quickly.
func hideout() -> bool:
	var i := here()
	return i >= 0 and mine(i)


# ---------------------------------------------------------------- prompts and menus

func hint() -> String:
	if in_realty():
		return "Cubeburg Realty: press 1 to 3 to buy (menu on the left)"
	if in_plane_shop():
		return "Cubeburg Aviation: press 1 to 3 to buy a plane (menu on the left)"
	if garage_at() >= 0 and Game.player.vehicle == null:
		return "Your garage: %s (menu on the left)" % ("3 to 5 takes a car out" if garage.size() > 0 else "drive a car up here to keep it")
	var d := dealer_near()
	if d:
		if Net.my_team == "cop":
			return "E  bust the drug dealer"
		return "Drug dealer: press 1 to 4 (menu on the left)"
	var i := _at_door()
	if i < 0:
		i = here()
	if i >= 0:
		var pr: Dictionary = Game.city.properties[i]
		if mine(i):
			return "Your place: %s. Press 1 to 4 to buy and take something" % pr.name if here() == i else ""
		if owners.has(i):
			return "Locked. %s belongs to %s" % [pr.name, owner_names.get(i, "someone")]
		return "Locked. %s: for sale at Cubeburg Realty, $%s (R on the map, M)" % [pr.name, Game.hud._commas(pr.price)]
	return ""


func interact() -> bool:
	var d := dealer_near()
	if d and Net.my_team == "cop":
		d.busted()
		Game.add_money(DEALER_BUST, "Busted a drug dealer")
		Game.story.police.earn(1, "busted a dealer")
		Game.story.police.city_event(3.0)
		Game.say("The dealer's off the street. They'll be back somewhere else before long.")
		return true
	return false


## Buy property i (at the realtor's). Returns true if it is ours now.
func buy_property(i: int) -> bool:
	var pr: Dictionary = Game.city.properties[i]
	if mine(i):
		Game.say("%s is already yours" % pr.name)
		return false
	if owners.has(i):
		Game.say("%s belongs to %s" % [pr.name, owner_names.get(i, "someone")])
		Sfx.play_ui("click")
		return false
	if Net.my_team == "cop":
		Game.say("Sorry officer, our hideouts are for ... private buyers.")
		Sfx.play_ui("click")
		return false
	if Game.money < pr.price:
		Game.say("%s costs $%s. You don't have that kind of money yet." % [pr.name, Game.hud._commas(pr.price)])
		Sfx.play_ui("click")
		return false
	Game.money -= pr.price
	Sfx.play_ui("cash")
	set_owner_of(i, me(), Net.my_name if Net.active else "you")
	if Net.active:
		Net.estate_owner(i)
	Game.hud.big_text(pr.name.to_upper(), 2.5)
	Game.say("%s is yours: here are the keys. It's on your map (M). Inside, 1 to 4 opens the stash, and the police lose track of you." % pr.name)
	return true


## Menu text for the panel on the left (empty: no menu here).
func panel() -> String:
	if garage_at() >= 0:
		return _garage_menu(garage_at())
	if in_realty():
		return _realty_menu()
	if in_plane_shop():
		return _plane_menu()
	if in_hangar():
		return _hangar_menu()
	if dealer_near() and Net.my_team != "cop":
		return _drug_menu(-1)
	var i := here()
	if i >= 0 and mine(i):
		return _drug_menu(i)
	return ""


## Number key k (0-based) pressed. Returns true if a menu here used it.
func key(k: int) -> bool:
	if garage_at() >= 0:
		_garage_key(k, garage_at())
		return true
	if in_realty():
		if k < Game.city.properties.size():
			buy_property(k)
		return true
	if in_plane_shop():
		if k < PLANES.size():
			buy_plane(k)
		return true
	if in_hangar():
		_hangar_key(k)
		return true
	var d := dealer_near()
	if d and Net.my_team != "cop":
		if k < DRUGS.size():
			take(k, STREET_PRICE)
			if Game.story and Game.story.police_see(d.global_position):
				Game.story.seen("Drug deal", d.global_position)
		return true
	var i := here()
	if i >= 0 and mine(i):
		if k < DRUGS.size():
			take(k)
		return true
	return false


# ---------------------------------------------------------------- the realtor and the plane shop

func _realty_menu() -> String:
	var lines: Array = ["CUBEBURG REALTY", "homes, hideouts, no questions asked", ""]
	var props: Array = Game.city.properties
	for i in props.size():
		var pr: Dictionary = props[i]
		var status := "$%s" % Game.hud._commas(pr.price)
		if mine(i):
			status = "yours"
		elif owners.has(i):
			status = "sold to %s" % owner_names.get(i, "someone")
		lines.append("%d  %s   %s\n     %s" % [i + 1, pr.name, status, Game.city.place_name(pr.door)])
	lines.append("")
	lines.append("Keep it when you're busted. Inside: a stash,")
	lines.append("and the police lose track of you fast.")
	lines.append("Your cash: $%s" % Game.hud._commas(Game.money))
	return "\n".join(lines)


func _plane_menu() -> String:
	var lines: Array = ["CUBEBURG AVIATION", ""]
	for k in PLANES.size():
		var pl: Array = PLANES[k]
		lines.append("%d  %s   $%s%s" % [k + 1, pl[0], Game.hud._commas(pl[2]), "   (faster)" if pl[3] > 1.0 else ("   (gentle)" if pl[3] < 1.0 else "")])
	lines.append("")
	if hangar and bay.size() < BAY_SIZE:
		lines.append("Delivered to your bay in the private hangar")
		lines.append("(%d/%d planes there now)" % [bay.size(), BAY_SIZE])
	else:
		lines.append("Delivered to the apron behind the shop.")
		lines.append("Rent a hangar bay to keep planes safe.")
	lines.append("Your cash: $%s" % Game.hud._commas(Game.money))
	return "\n".join(lines)


## Buy a plane of type k at Cubeburg Aviation.
func buy_plane(k: int) -> Node3D:
	var pl: Array = PLANES[k]
	var to_bay := hangar and bay.size() < BAY_SIZE
	var spot := Vector3.INF
	if not to_bay:
		for sp in Game.city.plane_shop_spots:
			var free := true
			for v in get_tree().get_nodes_in_group("vehicle"):
				if not v.wrecked and v.global_position.distance_to(sp) < 8.0:
					free = false
			if free:
				spot = sp
				break
		if spot == Vector3.INF:
			Game.say("Both stands on the apron are taken. Move a plane away first.")
			Sfx.play_ui("click")
			return null
	if Game.money < pl[2]:
		Game.say("The %s costs $%s" % [pl[0], Game.hud._commas(pl[2])])
		Sfx.play_ui("click")
		return null
	Game.money -= pl[2]
	Sfx.play_ui("cash")
	Game.hud.big_text(pl[0].to_upper(), 2.0)
	if to_bay:
		bay.append(k)
		Game.say("Your new %s is waiting in your hangar bay, next door. Roll it out there." % pl[0])
		return null
	var v := _spawn_plane(k, spot, -PI / 2)
	Game.say("Your new %s is on the apron behind the shop. F to get in; the runway is just east." % pl[0])
	return v


func _spawn_plane(t: int, at: Vector3, yaw: float) -> Node3D:
	var pl: Array = PLANES[t]
	var v := Airplane.new()
	v.scheme = pl[1]
	v.model_name = pl[0]
	v.boost = pl[3]
	v.position = at
	v.rotation.y = yaw
	Game.world.add_child(v)
	v.set_meta("owner", me())
	v.set_meta("keep", true)
	if Net.active:
		Net.claim(v)
	return v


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
			pr.sign.text = "FOR SALE\nCubeburg Realty"
			pr.sign.modulate = Color(0.55, 1.0, 0.55)


func owned_by_me() -> Array:
	var r: Array = []
	for i in owners:
		if owners[i] == me():
			r.append(i)
	return r


# ---------------------------------------------------------------- drugs

## The stash in property i, or a street dealer's prices (i = -1).
func _drug_menu(i: int) -> String:
	var mult := 1.0 if i >= 0 else STREET_PRICE
	var lines: Array = [Game.city.properties[i].name.to_upper() if i >= 0 else "DRUG DEALER", "the stash" if i >= 0 else "street prices, and the police might be watching", ""]
	for k in DRUGS.size():
		var d: Array = DRUGS[k]
		lines.append("%d  %s   $%d\n     %s" % [k + 1, d[1], int(d[2] * mult), d[3]])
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


func take(k: int, mult := 1.0) -> void:
	var d: Array = DRUGS[k]
	var price := int(d[2] * mult)
	if Game.money < price:
		Game.say("Not enough cash for %s ($%d)" % [d[1], price])
		Sfx.play_ui("click")
		return
	Game.money -= price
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


## Something cleared our head (death, arrest): every drug wears off at once,
## the screen goes back to normal, and the doses before don't count towards
## an overdose any more.
func sober_up() -> void:
	effects.clear()
	doses.clear()
	_hue = 0.0
	if _fx_rect:
		_fx_rect.visible = false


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
	_doors(delta)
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
		_hue = fmod(_hue + delta * 1.3, TAU)
	else:
		# back to normal colours the short way round (a second or so)
		_hue = move_toward(wrapf(_hue, -PI, PI), 0.0, delta * 2.0)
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


# ---------------------------------------------------------------- the hideout garage

## Our own place whose garage we are at (in a car at the kerb out front, or
## on foot outside the door), or -1.
func garage_at() -> int:
	var p := Game.player
	if p == null or p.dead or p.ride or p.seat or Net.my_team == "cop":
		return -1
	if p.vehicle == null and here() >= 0:
		return -1     # inside: that's the stash menu
	if p.vehicle and not p.vehicle.has_method("is_car"):
		return -1
	var pos := Game.player_body().global_position
	for i in owners:
		if mine(i):
			var g := garage_spot(i)
			if Vector2(pos.x - g.x, pos.z - g.z).length() < 9.0:
				return i
	return -1


## The kerb in front of property i, a few metres along from its door.
func garage_spot(i: int) -> Vector3:
	var door: Vector3 = Game.city.properties[i].door
	var z0: float = floorf(door.z / Game.city.B) * Game.city.B + Game.city.ROAD_HALF
	return Vector3(door.x + 6.0, 0.3, z0 - 1.1)


func _garage_menu(i: int) -> String:
	var lines: Array = ["GARAGE  (%s)" % Game.city.properties[i].name, ""]
	var v = Game.player.vehicle
	if v:
		lines.append("1  Put this %s away" % v.kind_name())
		lines.append("2  Respray and fix it up: %s   $%d" % [PAINTS[_paint_i][0], RESPRAY])
		lines.append("     (new colour: not a stolen car any more)")
	else:
		lines.append("Drive one of your cars up here to put it away or respray it.")
	lines.append("")
	for k in GARAGE_SIZE:
		if k < garage.size():
			lines.append("%d  Take out the %s" % [k + 3, garage[k].name])
		else:
			lines.append("-   (empty space)")
	lines.append("")
	lines.append("Safe here, even if the police take everything else.")
	return "
".join(lines)


func _garage_key(k: int, i: int) -> void:
	var v = Game.player.vehicle
	if k == 0 and v:
		put_away(v)
	elif k == 1 and v:
		respray(v)
	elif k >= 2 and k - 2 < garage.size():
		take_out(k - 2, i)


func _car_record(v: Node3D) -> Dictionary:
	return {"kind": Net.kind_of(v), "paint": v.paint, "health": v.health, "name": v.kind_name()}


func _gone(v: Node3D) -> void:
	if Game.player.vehicle == v:
		Game.player.exit_vehicle()
	if Net.active and v.net_key != "":
		Net.remove_vehicle(v)
	v.queue_free()


func put_away(v: Node3D) -> bool:
	if absf(v.speed) > 1.0:
		Game.say("Stop the car first")
		return false
	if v.get("police") and Net.my_team != "cop":
		Game.say("A police car in your garage? Somebody will come looking for it. Dump it somewhere.")
		return false
	if garage.size() >= GARAGE_SIZE:
		Game.say("The garage is full (%d cars). Take one out first." % GARAGE_SIZE)
		return false
	garage.append(_car_record(v))
	Sfx.play("door", Game.player.global_position, -2.0, 0.7, 4.0)
	Game.say("The %s is in your garage." % v.kind_name())
	_gone(v)
	return true


func _spawn_car(rec: Dictionary, at: Vector3, yaw: float) -> Node3D:
	var c: Node3D = Game.world.net_spawn_vehicle(rec.kind, rec.paint, Transform3D(Basis(Vector3.UP, yaw), at))
	c.health = rec.health
	c.set_meta("owner", me())
	return c


func take_out(k: int, i: int) -> Node3D:
	var at := garage_spot(i)
	for v in get_tree().get_nodes_in_group("vehicle"):
		if v != Game.player.vehicle and not v.wrecked and v.global_position.distance_to(at) < 4.5:
			Game.say("Something is parked in the way.")
			return null
	if Game.player.vehicle:
		Game.say("Get out of this car first (or put it away).")
		return null
	var rec: Dictionary = garage.pop_at(k)
	var c := _spawn_car(rec, at, -PI / 2)
	Net.claim(c)     # (online: everybody sees it parked there, and it's ours)
	Sfx.play("door", at, -2.0, 0.8, 4.0)
	Game.say("Your %s is out front. F to get in." % rec.name)
	return c


## A new colour (and the dents knocked out, new tyres): a different car as far
## as anyone can tell.
func respray(v: Node3D) -> Node3D:
	if absf(v.speed) > 1.0:
		Game.say("Stop the car first")
		return null
	if v.get("police") or v.has_method("is_plane"):
		Game.say("They won't touch that one.")
		return null
	if Game.money < RESPRAY:
		Game.say("A respray costs $%d" % RESPRAY)
		Sfx.play_ui("click")
		return null
	Game.money -= RESPRAY
	var rec := _car_record(v)
	rec.paint = PAINTS[_paint_i][1]
	var name: String = PAINTS[_paint_i][0]
	_paint_i = (_paint_i + 1) % PAINTS.size()
	var xf: Transform3D = v.global_transform
	_gone(v)
	var c: Node3D = Game.world.net_spawn_vehicle(rec.kind, rec.paint, xf)
	c.set_meta("owner", me())
	Game.player.enter_vehicle(c)
	Sfx.play_ui("cash")
	Sfx.play("door", c.global_position, -2.0, 0.7, 4.0)
	var hot: bool = Game.stars() > 0 and not (Game.story and Game.story.police_see(c.global_position))
	if hot:
		Game.heat = maxf(Game.heat - 1.5, 0.0)
	Game.say("Resprayed %s and fixed up. Nobody's looking for this car any more%s" % [name, "; the police lose track of you a bit" if hot else "."])
	return c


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
	var v := _spawn_plane(t, _spot(), PI / 2)   # nose to the door, towards the runway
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
