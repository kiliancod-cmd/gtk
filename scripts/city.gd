extends Node3D
## Generates the city: a grid of roads with downtown towers in the middle,
## offices around them, houses on the edges and warehouses in the south-east,
## plus parks, plazas, street furniture, an airfield to the east and a
## military air base to the south (fighter jets and tanks).
## The story places: Cubeburg State Prison west of town (convicts walk out of
## its gate), the police station, two gun shops, a car dealer, houses with
## front doors to break into, three properties convicts can buy, a private
## hangar at the fenced airfield, soldiers' posts at the air base gate, the
## interrogation rooms (far off the map, like the waiting room where online
## players gather before the host starts).
## The same seed gives the same city on every computer (needed online).

const VB = preload("res://scripts/voxel_building.gd")
const Store = preload("res://scripts/store.gd")

const B := 40.0          # distance between road centres
const NB := 12           # blocks per side
const CITY := B * NB     # 480 m
const ROAD_HALF := 6.0
const LANE := 3.0
const WEST := -200.0                        # the world's west edge (the prison is out there)
const PRISON := Vector3(-125.0, 0, 240.0)    # centre of the prison yard
const PRISON_GATE := Vector3(-72.0, 0, 240.0)   # convicts walk out of the gate here
const STATION_BLOCK := Vector2i(2, 1)        # the police station fills this block
const DEALER_BLOCK := Vector2i(3, 8)         # Cubeburg Motors
const GUN_BLOCKS := [Vector2i(1, 6), Vector2i(8, 8)]   # Cubeburg Arms (one near the prison road)
const CLINIC := Vector2i(12, 12)             # sidewalk corner where the clinic patches you up
const LOBBY := Vector3(-460.0, 0, 60.0)      # the waiting room
const AVENUES := ["Harbor", "Elm", "Oak", "Pine", "Maple", "Cedar", "Center", "Birch", "Willow", "Ash", "Spruce", "Walnut", "Bay"]
const JAIL := Vector3(-460.0, 0, 170.0)     # interrogation rooms, one per convict slot
const AIR_FENCE_X := CITY + 15.0             # the airfield's fence on the city side ...
const AIR_GATE_Z := 280.0                    # ... with its main entrance off this street
const HANGAR_RECT := Rect2(CITY + 107.0, 290.0, 26.0, 30.0)   # the private hangar (x, z), open to the west
const PROPERTIES := [
	["The Shack", Vector2i(10, 9), 4000],
	["Downtown Loft", Vector2i(5, 4), 15000],
	["Hillside Villa", Vector2i(0, 10), 45000],
]
const BASE_Z := CITY + 50.0       # the air base runs from here to BASE_Z + BASE_D
const BASE_D := 230.0
const GATE_X := 240.0             # where the road from the city enters the base

const WALLS_DOWN := [Color(0.55, 0.6, 0.66), Color(0.45, 0.5, 0.55), Color(0.82, 0.8, 0.76), Color(0.35, 0.38, 0.42),
	Color(0.7, 0.74, 0.78), Color(0.62, 0.58, 0.52)]
const WALLS_MID := [Color(0.82, 0.78, 0.7), Color(0.72, 0.42, 0.33), Color(0.55, 0.6, 0.66), Color(0.9, 0.86, 0.78),
	Color(0.62, 0.55, 0.48), Color(0.85, 0.7, 0.5), Color(0.7, 0.74, 0.7), Color(0.95, 0.93, 0.9)]
const WALLS_RES := [Color(0.93, 0.75, 0.72), Color(0.75, 0.88, 0.78), Color(0.97, 0.9, 0.65), Color(0.72, 0.82, 0.93),
	Color(0.68, 0.36, 0.28), Color(0.95, 0.92, 0.85), Color(0.85, 0.78, 0.92), Color(0.6, 0.45, 0.35)]
const WALLS_IND := [Color(0.6, 0.62, 0.6), Color(0.7, 0.66, 0.58), Color(0.55, 0.42, 0.35), Color(0.5, 0.55, 0.6)]
const GLASS := [Color(0.25, 0.4, 0.55), Color(0.3, 0.5, 0.6), Color(0.2, 0.3, 0.4), Color(0.45, 0.6, 0.65),
	Color(0.3, 0.55, 0.5), Color(0.45, 0.38, 0.28)]
const ROOFS := [Color(0.35, 0.35, 0.38), Color(0.5, 0.5, 0.5), Color(0.3, 0.33, 0.3), Color(0.55, 0.3, 0.25), Color(0.28, 0.3, 0.4)]
const SHOPS := [
	["Quik Mart", Vector2i(300, 800)], ["Corner Deli", Vector2i(200, 600)],
	["Gold & Gems", Vector2i(1200, 3000)], ["Burger Barn", Vector2i(250, 700)],
	["Liquor Lot", Vector2i(400, 1000)], ["Pawn Palace", Vector2i(600, 1500)],
	["Gas & Go", Vector2i(300, 900)], ["Cubeburg Savings", Vector2i(2000, 5000)],
	["Pizza Cube", Vector2i(250, 650)], ["Pharma+", Vector2i(400, 1100)],
]
const FLOWERS := [Color(0.95, 0.3, 0.35), Color(1.0, 0.85, 0.2), Color(0.75, 0.4, 0.9), Color(1.0, 0.6, 0.8), Color(1, 1, 1)]

var rng := RandomNumberGenerator.new()
var buildings: Array = []
var plane_spots: Array = []   # [position, yaw]
var military_spots: Array = []   # [position, yaw, "jet" or "tank"]
var _shop_i := 0
var _mm := {}                 # decoration boxes, merged into one MultiMesh per colour
var _mm_nodes := {}           # ... and the MultiMesh each colour ended up in
var lamps: Array = []         # street lamps: base, collider and the boxes they are drawn with
var _lamp_body: StaticBody3D
var _lamp_shape: BoxShape3D
var _lamp_anim: Array = []    # lamps still swaying after a knock
var houses: Array = []        # {door, out, b}: front doors you can break in through
var cop_spots: Array = []     # [position, yaw] of the cruisers at the station
var dealer_spots: Array = []  # [position, yaw, sports, style, price] of the cars for sale
var booking := Rect2()        # the station's booking bay (x, z)
var properties: Array = []    # {name, price, rect (inside), door, sign}
var soldier_posts: Array = [] # [position, yaw] of the guards at the air base gate
var station_door := Vector3.ZERO


func generate(seed_value: int) -> void:
	rng.seed = seed_value
	properties.resize(PROPERTIES.size())
	_ground()
	for bx in NB:
		for bz in NB:
			_block(bx, bz)
	_markings()
	_intersections()
	_airfield()
	_airbase()
	_prison()
	_lobby()
	_hangar()
	_jail()
	_build_decor()


# ---------------------------------------------------------------- layout helpers

func intersection(p: Vector2i) -> Vector3:
	return Vector3(p.x * B, 0, p.y * B)


func nearest_intersection(pos: Vector3) -> Vector2i:
	return Vector2i(clampi(roundi(pos.x / B), 0, NB), clampi(roundi(pos.z / B), 0, NB))


func in_grid(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x <= NB and p.y <= NB


## Sidewalk "corners": pedestrians walk between these points.
func _lat(i: int) -> float:
	return floor(i / 2.0) * B + (7.5 if i % 2 == 0 else 32.5)


func corner_pos(c: Vector2i) -> Vector3:
	return Vector3(_lat(c.x), 0, _lat(c.y))


func nearest_corner(pos: Vector3) -> Vector2i:
	var r := Vector2i()
	for k in 2:
		var v := pos.x if k == 0 else pos.z
		var b := floori(v / B)
		var off := v - b * B
		var i := b * 2 + (0 if off < 20.0 else 1)
		r[k] = clampi(i, 0, NB * 2 - 1)
	return r


func lattice_n() -> int:
	return NB * 2


func destroy_sphere(pos: Vector3, r: float) -> int:
	var total := 0
	for b in buildings:
		if not is_instance_valid(b):
			continue
		if pos.x + r < b.aabb_min.x or pos.x - r > b.aabb_max.x:
			continue
		if pos.z + r < b.aabb_min.z or pos.z - r > b.aabb_max.z:
			continue
		if pos.y - r > b.aabb_max.y or pos.y + r < b.aabb_min.y:
			continue
		total += b.destroy_sphere(pos, r)
	return total


func _district(bx: int, bz: int) -> String:
	if bx >= NB - 3 and bz >= NB - 5:
		return "industrial"
	var c := Vector2(bx + 0.5, bz + 0.5) * B
	var d := c.distance_to(Vector2(CITY * 0.5, CITY * 0.5)) / (CITY * 0.5)
	if d < 0.34:
		return "downtown"
	if d > 0.74:
		return "residential"
	return "midtown"


# ---------------------------------------------------------------- pieces

## A decoration box (no collision). Thousands of these become a few MultiMeshes.
## Returns [colour key, instance index, transform] so it can be moved later.
func _deco(size: Vector3, pos: Vector3, c: Color, glow := false, yaw := 0.0) -> Array:
	var key := "%s_%s" % [c.to_html(), glow]
	if not _mm.has(key):
		_mm[key] = {"color": c, "glow": glow, "xf": []}
	var basis := Basis(Vector3.UP, yaw) * Basis.from_scale(size)
	var xf := Transform3D(basis, pos)
	_mm[key].xf.append(xf)
	return [key, _mm[key].xf.size() - 1, xf]


func _collider(size: Vector3, pos: Vector3) -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = Game.L_WORLD
	sb.collision_mask = 0
	sb.position = pos
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	sb.add_child(cs)
	add_child(sb)


func _solid(size: Vector3, pos: Vector3, c: Color) -> void:
	_collider(size, pos)
	_deco(size, pos, c)


func _build_decor() -> void:
	var unit := BoxMesh.new()
	for key in _mm:
		var e: Dictionary = _mm[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = unit
		mm.instance_count = e.xf.size()
		for i in e.xf.size():
			mm.set_instance_transform(i, e.xf[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = Game.mat(e.color, e.glow)
		add_child(mmi)
		_mm_nodes[key] = mm
	_mm.clear()


func _ground() -> void:
	var x1 := CITY + 200.0
	var w := x1 - WEST
	var z1 := BASE_Z + BASE_D
	var d := z1 + 50.0
	var cx := (WEST + x1) * 0.5
	var cz := (z1 - 50.0) * 0.5
	# One big asphalt slab under everything (city, airfield and air base)
	_solid(Vector3(w, 1, d), Vector3(cx, -0.5, cz), Color(0.2, 0.2, 0.22))
	# Low concrete walls around the edge so cars don't drive off the world
	var c := Color(0.6, 0.6, 0.58)
	_solid(Vector3(w, 2, 1), Vector3(cx, 1, -50), c)
	_solid(Vector3(w, 2, 1), Vector3(cx, 1, z1), c)
	_solid(Vector3(1, 2, d), Vector3(WEST, 1, cz), c)
	_solid(Vector3(1, 2, d), Vector3(x1, 1, cz), c)
	# Grass outside the road grid
	var g := Color(0.33, 0.55, 0.3)
	_deco(Vector3(CITY + 56, 0.02, 44), Vector3(CITY * 0.5 - 22, 0.01, -28), g)
	_deco(Vector3(CITY + 56, 0.02, 44), Vector3(CITY * 0.5 - 22, 0.01, CITY + 28), g)
	_deco(Vector3(44, 0.02, CITY - 12), Vector3(-28, 0.01, CITY * 0.5), g)
	# ... and all the open country out west, where the prison stands
	_deco(Vector3(-50.0 - WEST, 0.02, d), Vector3((WEST - 50.0) * 0.5, 0.01, cz), Color(0.4, 0.55, 0.3))


## Military air base south of the city: a fence with a guarded gate, hangars,
## an apron with fighter jets and tanks, and a long runway running east-west.
func _airbase() -> void:
	var x0 := -50.0
	var x1 := CITY + 200.0
	var mid := (x0 + x1) * 0.5
	var olive := Color(0.36, 0.4, 0.3)
	var concrete := Color(0.55, 0.55, 0.52)
	# Grass over the whole base, then the paved parts on top
	_deco(Vector3(x1 - x0, 0.02, BASE_D), Vector3(mid, 0.01, BASE_Z + BASE_D * 0.5), Color(0.38, 0.52, 0.3))
	# Fence along the city side, with a gate where the road comes in
	var fence := Color(0.45, 0.47, 0.45)
	for seg in [[x0, GATE_X - 9.0], [GATE_X + 9.0, x1]]:
		var len: float = seg[1] - seg[0]
		var cxs: float = (seg[0] + seg[1]) * 0.5
		_solid(Vector3(len, 2.6, 0.3), Vector3(cxs, 1.3, BASE_Z), fence)
		_deco(Vector3(len, 0.12, 0.5), Vector3(cxs, 2.7, BASE_Z), Color(0.3, 0.3, 0.3))
		var px: float = seg[0] + 2.0
		while px < seg[1]:
			_deco(Vector3(0.18, 3.0, 0.18), Vector3(px, 1.5, BASE_Z + 0.2), Color(0.3, 0.32, 0.3))
			px += 6.0
	# The west side used to be the edge of the world: fence it off too
	_solid(Vector3(0.3, 2.6, BASE_D), Vector3(x0, 1.3, BASE_Z + BASE_D * 0.5), fence)
	# Soldiers guard the gate: two at the barrier, two by the huts
	soldier_posts = [
		[Vector3(GATE_X - 4.5, 0.2, BASE_Z + 2.5), 0.0], [Vector3(GATE_X + 4.5, 0.2, BASE_Z + 2.5), 0.0],
		[Vector3(GATE_X - 12.0, 0.2, BASE_Z - 6.5), 0.0], [Vector3(GATE_X + 12.0, 0.2, BASE_Z - 6.5), 0.0],
	]
	# Road from the city's southern street to the gate, and through it
	_deco(Vector3(12, 0.03, BASE_Z - CITY + 20.0), Vector3(GATE_X, 0.025, (CITY + BASE_Z + 20.0) * 0.5 + 3.0), Color(0.2, 0.2, 0.22))
	for s in [-1.0, 1.0]:
		# Guard huts and a raised barrier
		_solid(Vector3(3, 3, 3), Vector3(GATE_X + s * 12.0, 1.5, BASE_Z - 3.0), Color(0.82, 0.8, 0.72))
		_deco(Vector3(3.4, 0.25, 3.4), Vector3(GATE_X + s * 12.0, 3.1, BASE_Z - 3.0), olive)
		_deco(Vector3(1.6, 0.9, 0.05), Vector3(GATE_X + s * 12.0, 1.9, BASE_Z - 4.52), Color(0.3, 0.45, 0.55))
	_deco(Vector3(0.3, 7.0, 0.3), Vector3(GATE_X - 7.5, 4.0, BASE_Z - 0.6), Color(0.85, 0.15, 0.12), false, 0.0)
	for k in 6:
		_deco(Vector3(0.32, 0.9, 0.32), Vector3(GATE_X - 7.5, 1.0 + k * 1.2, BASE_Z - 0.6), Color(0.95, 0.95, 0.95) if k % 2 == 0 else Color(0.85, 0.15, 0.12))
	var sign := Label3D.new()
	sign.text = "CUBEBURG AIR BASE\nRESTRICTED AREA"
	sign.font_size = 120
	sign.pixel_size = 0.02
	sign.modulate = Color(1, 0.95, 0.85)
	sign.outline_size = 12
	sign.position = Vector3(GATE_X, 9.0, BASE_Z - 4.0)
	sign.rotation.y = PI
	sign.double_sided = false
	add_child(sign)
	# Apron in front of the hangars
	var apron_z := BASE_Z + 48.0
	_deco(Vector3(330, 0.03, 70), Vector3(GATE_X, 0.025, apron_z), concrete)
	for k in 12:
		_deco(Vector3(0.3, 0.035, 70), Vector3(GATE_X - 165.0 + k * 30.0, 0.03, apron_z), Color(0.5, 0.5, 0.47))
	# Runway: 40 m wide, the full width of the base
	var rz := BASE_Z + 165.0
	_deco(Vector3(x1 - x0 - 20.0, 0.04, 40), Vector3(mid, 0.03, rz), Color(0.15, 0.15, 0.16))
	var x := x0 + 40.0
	while x < x1 - 40.0:
		_deco(Vector3(16, 0.05, 0.8), Vector3(x, 0.04, rz), Color(0.95, 0.95, 0.95))
		x += 32.0
	for s in [-1.0, 1.0]:
		_deco(Vector3(x1 - x0 - 30.0, 0.05, 0.6), Vector3(mid, 0.04, rz + s * 18.5), Color(0.95, 0.95, 0.95))
		# Threshold stripes at both ends
		var tx: float = mid + s * (x1 - x0 - 50.0) * 0.5
		for k in 8:
			_deco(Vector3(14, 0.05, 1.6), Vector3(tx, 0.04, rz - 15.0 + k * 4.3), Color(0.95, 0.95, 0.95))
		# Edge lights
		var lx := x0 + 20.0
		while lx < x1 - 15.0:
			_deco(Vector3(0.3, 0.3, 0.3), Vector3(lx, 0.15, rz + s * 21.0), Color(1.0, 0.85, 0.4), true)
			lx += 25.0
	for e in [[x0 + 45.0, "09"], [x1 - 45.0, "27"]]:
		var num := Label3D.new()
		num.text = e[1]
		num.font_size = 256
		num.pixel_size = 0.04
		num.modulate = Color(0.95, 0.95, 0.95)
		num.outline_size = 0
		num.position = Vector3(e[0], 0.08, rz)
		num.rotation = Vector3(-PI / 2, -PI / 2 if e[1] == "09" else PI / 2, 0)
		add_child(num)
	# Taxiways from the apron down to the runway
	for tx in [GATE_X - 110.0, GATE_X + 110.0]:
		_deco(Vector3(20, 0.035, rz - 20.0 - (apron_z + 35.0)), Vector3(tx, 0.028, (rz - 20.0 + apron_z + 35.0) * 0.5), Color(0.22, 0.22, 0.23))
		var ty := apron_z + 36.0
		while ty < rz - 21.0:
			_deco(Vector3(0.4, 0.04, 3.0), Vector3(tx, 0.035, ty), Color(0.95, 0.8, 0.15))
			ty += 6.0
	# Hangars, barracks, a control tower and a radar on the north side
	var hangar_c := [Color(0.42, 0.45, 0.38), Color(0.5, 0.5, 0.46)]
	var hz := BASE_Z + 6.0
	for i in 2:
		var hx := GATE_X - 160.0 + i * 40.0
		_new_building(Vector3(hx, 0, hz), Vector3i(32, 11, 26), hangar_c[i], Color(0.25, 0.3, 0.32), Color(0.3, 0.33, 0.3), VB.S_WAREHOUSE)
	for i in 2:
		var hx := GATE_X + 50.0 + i * 40.0
		_new_building(Vector3(hx, 0, hz), Vector3i(32, 11, 26), hangar_c[(i + 1) % 2], Color(0.25, 0.3, 0.32), Color(0.3, 0.33, 0.3), VB.S_WAREHOUSE)
	_new_building(Vector3(x0 + 8.0, 0, hz + 2.0), Vector3i(26, 7, 12), Color(0.78, 0.74, 0.62), Color(0.3, 0.38, 0.42), Color(0.35, 0.3, 0.28), VB.S_HOUSE)
	_new_building(Vector3(x0 + 8.0, 0, hz + 22.0), Vector3i(26, 7, 12), Color(0.74, 0.72, 0.62), Color(0.3, 0.38, 0.42), Color(0.35, 0.3, 0.28), VB.S_HOUSE)
	var tower := _new_building(Vector3(x1 - 70.0, 0, BASE_Z + 100.0), Vector3i(5, 20, 5), Color(0.8, 0.8, 0.76), Color(0.3, 0.4, 0.45), Color(0.4, 0.4, 0.42), VB.S_PLAIN)
	_rider(tower, -2, -2, Vector3i(9, 4, 9), Color(0.8, 0.8, 0.76), Color(0.25, 0.45, 0.55), Color(0.3, 0.3, 0.32), VB.S_CURTAIN)
	_solid(Vector3(1.2, 6, 1.2), Vector3(x1 - 30.0, 3, BASE_Z + 20.0), Color(0.6, 0.6, 0.6))
	_deco(Vector3(7, 3.5, 0.4), Vector3(x1 - 30.0, 7.5, BASE_Z + 20.0), Color(0.85, 0.85, 0.85), false, 0.5)
	# Fuel tanks, sandbags, crates
	for i in 3:
		_new_building(Vector3(x1 - 45.0 + (i % 2) * 12.0, 0, BASE_Z + 45.0 + i * 12.0), Vector3i(8, 6, 8), Color(0.75, 0.75, 0.7), Color(0.3, 0.3, 0.3), Color(0.6, 0.6, 0.58), VB.S_PLAIN)
	for k in 10:
		var bx := GATE_X - 20.0 + (k % 5) * 10.0
		_solid(Vector3(3.0, 0.9, 1.0), Vector3(bx, 0.45, BASE_Z + 18.0 + (k / 5) * 26.0), Color(0.7, 0.62, 0.45))
	for k in 6:
		_solid(Vector3(1.6, 1.6, 1.6), Vector3(GATE_X + 145.0 + (k % 3) * 1.8, 0.8 + (k / 3) * 1.6, BASE_Z + 75.0), olive)
	# Parking: jets on the apron and one waiting at the end of the runway, tanks by the gate
	military_spots = [
		[Vector3(x0 + 30.0, 0, rz), -PI / 2, "jet"],
		[Vector3(GATE_X - 70.0, 0, apron_z + 6.0), PI, "jet"],
		[Vector3(GATE_X + 22.0, 0, BASE_Z + 30.0), 0.0, "tank"],
		[Vector3(GATE_X + 34.0, 0, BASE_Z + 30.0), 0.0, "tank"],
	]


# ---------------------------------------------------------------- blocks

func _block(bx: int, bz: int) -> void:
	var x0 := bx * B + ROAD_HALF
	var z0 := bz * B + ROAD_HALF
	var w := B - ROAD_HALF * 2.0   # 28
	var center := Vector3(x0 + w * 0.5, 0, z0 + w * 0.5)
	var district := _district(bx, bz)
	var gun_shop := Vector2i(bx, bz) in GUN_BLOCKS
	var keep := (bx == NB / 2 and bz == NB / 2) or gun_shop
	_deco(Vector3(w, 0.05, w), center + Vector3(0, 0.025, 0), Color(0.62, 0.62, 0.6))
	if Vector2i(bx, bz) == STATION_BLOCK:
		_station(x0, z0, w)
		return
	if Vector2i(bx, bz) == DEALER_BLOCK:
		_dealer(x0, z0, w)
		return
	for i in PROPERTIES.size():
		if Vector2i(bx, bz) == PROPERTIES[i][1]:
			_street_furniture(x0, z0, w, district)
			_property(x0, z0, w, i)
			return
	_street_furniture(x0, z0, w, district)
	var r := rng.randf()
	if not keep and district != "industrial" and r < 0.08:
		_park(center, w)
		return
	if not keep and (district == "downtown" or district == "midtown") and r < 0.13:
		_plaza(center, w)
		return
	# Lot area inside the sidewalk ring
	var lx := int(x0 + 3)
	var lz := int(z0 + 3)
	var lw := 22
	var lots: Array = []
	var pick := rng.randf()
	var layout := 0
	match district:
		"downtown":
			layout = 0 if pick < 0.55 else (1 if pick < 0.9 else 2)
		"residential":
			layout = 2 if pick < 0.65 else 1
		"industrial":
			layout = 0 if pick < 0.6 else 1
		_:
			layout = 0 if pick < 0.3 else (1 if pick < 0.7 else 2)
	if layout == 0:
		lots.append(Rect2i(lx, lz, lw, lw))
	elif layout == 1:
		lots.append(Rect2i(lx, lz, lw, 10))
		lots.append(Rect2i(lx, lz + 12, lw, 10))
	else:
		lots.append(Rect2i(lx, lz, 10, 10))
		lots.append(Rect2i(lx + 12, lz, 10, 10))
		lots.append(Rect2i(lx, lz + 12, 10, 10))
		lots.append(Rect2i(lx + 12, lz + 12, 10, 10))
	if district == "residential":
		# Lawns around the houses
		_deco(Vector3(lw, 0.07, lw), Vector3(lx + lw * 0.5, 0.035, lz + lw * 0.5), Color(0.38, 0.6, 0.32))
	var dist := Vector2(center.x, center.z).distance_to(Vector2(CITY * 0.5, CITY * 0.5)) / (CITY * 0.5)
	var shop_done := district == "industrial"
	for lot in lots:
		var b := _lot_building(lot, district, dist)
		var north: bool = lot.position.y == lz
		# Buildings on the north edge of the block can hold a shop facing the street
		if gun_shop and north and not shop_done:
			shop_done = true
			_shop(b, Vector2i(int(b.size_m.x), int(b.size_m.z)), true)
		elif not shop_done and north and b.size_m.y >= 6 and rng.randf() < 0.5:
			shop_done = true
			_shop(b, Vector2i(int(b.size_m.x), int(b.size_m.z)))
		elif district == "residential":
			_front_door(b, north)


func _new_building(pos: Vector3, size: Vector3i, wall: Color, glass: Color, roof: Color, facade: int) -> Node3D:
	var b := VB.new()
	b.position = pos
	add_child(b)
	b.setup(size, wall, glass, roof, facade)
	b.index = buildings.size()
	buildings.append(b)
	return b


## Something standing on b's roof, at (ox, oz) metres from its corner.
func _rider(b: Node3D, ox: int, oz: int, size: Vector3i, wall: Color, glass: Color, roof: Color, facade: int) -> Node3D:
	var r := _new_building(b.position + Vector3(ox, b.size_m.y, oz), size, wall, glass, roof, facade)
	b.riders.append(r)
	return r


func _lot_building(lot: Rect2i, district: String, dist: float) -> Node3D:
	var shrink := 2 if district == "residential" else 1
	var sxz := Vector2i(lot.size.x - rng.randi_range(0, shrink), lot.size.y - rng.randi_range(0, shrink))
	var pos := Vector3(lot.position.x, 0, lot.position.y)
	var glass: Color = GLASS[rng.randi() % GLASS.size()]
	var roof: Color = ROOFS[rng.randi() % ROOFS.size()]
	var b: Node3D
	match district:
		"downtown":
			var h := maxi(26, int(lerpf(82.0, 42.0, dist / 0.34) * rng.randf_range(0.6, 1.1)))
			var wall: Color = WALLS_DOWN[rng.randi() % WALLS_DOWN.size()]
			var facade: int = [VB.S_CURTAIN, VB.S_CURTAIN, VB.S_RIBBON, VB.S_CLASSIC, VB.S_NARROW][rng.randi() % 5]
			b = _tower(pos, sxz, h, wall, glass, roof, facade)
		"midtown":
			var h := maxi(10, int(lerpf(40.0, 14.0, (dist - 0.34) / 0.4) * rng.randf_range(0.6, 1.15)))
			var wall: Color = WALLS_MID[rng.randi() % WALLS_MID.size()]
			var facade: int = [VB.S_CLASSIC, VB.S_CLASSIC, VB.S_RIBBON, VB.S_NARROW, VB.S_CURTAIN][rng.randi() % 5]
			b = _tower(pos, sxz, h, wall, glass, roof, facade)
		"residential":
			var h := rng.randi_range(6, 13)
			var wall: Color = WALLS_RES[rng.randi() % WALLS_RES.size()]
			var facade: int = [VB.S_HOUSE, VB.S_HOUSE, VB.S_NARROW, VB.S_CLASSIC][rng.randi() % 4]
			b = _new_building(pos, Vector3i(sxz.x, h, sxz.y), wall, glass, roof, facade)
			if sxz.y >= 6 and rng.randf() < 0.55:
				_stepped_roof(b, roof)
			elif rng.randf() < 0.3:
				_rider(b, 1, 1, Vector3i(2, 1, 2), Color(0.8, 0.8, 0.8), glass, roof, VB.S_PLAIN)
		_:
			var h := rng.randi_range(8, 12)
			var wall: Color = WALLS_IND[rng.randi() % WALLS_IND.size()]
			b = _new_building(pos, Vector3i(sxz.x, h, sxz.y), wall, glass, Color(0.4, 0.42, 0.42), VB.S_WAREHOUSE)
			if rng.randf() < 0.45:
				var ch := rng.randi_range(10, 18)
				_rider(b, sxz.x - 3, sxz.y - 3, Vector3i(2, ch, 2), Color(0.55, 0.3, 0.24), glass, Color(0.15, 0.15, 0.15), VB.S_PLAIN)
			for i in rng.randi_range(1, 3):
				_rider(b, rng.randi_range(1, maxi(1, sxz.x - 4)), rng.randi_range(1, maxi(1, sxz.y / 2 - 2)),
					Vector3i(2, 1, 2), Color(0.7, 0.72, 0.72), glass, roof, VB.S_PLAIN)
	return b


## An office building or tower, sometimes stepping back as it rises, with things on the roof.
func _tower(pos: Vector3, sxz: Vector2i, h: int, wall: Color, glass: Color, roof: Color, facade: int) -> Node3D:
	var tiers: Array = []
	if h >= 30 and mini(sxz.x, sxz.y) >= 14 and rng.randf() < 0.6:
		var hb := int(h * rng.randf_range(0.45, 0.65))
		tiers.append([0, hb])
		var rest := h - hb
		var inset := rng.randi_range(2, 3)
		if rest > 22 and mini(sxz.x, sxz.y) - inset * 2 >= 12 and rng.randf() < 0.5:
			var h2 := int(rest * 0.6)
			tiers.append([inset, h2])
			tiers.append([inset + rng.randi_range(2, 3), rest - h2])
		else:
			tiers.append([inset, rest])
	else:
		tiers.append([0, h])
	var base: Node3D = null
	var top: Node3D = null
	var total_in := 0
	for t in tiers:
		var size := Vector3i(sxz.x - t[0] * 2, t[1], sxz.y - t[0] * 2)
		if top == null:
			top = _new_building(pos, size, wall, glass, roof, facade)
			base = top
		else:
			var step: int = t[0] - total_in
			top = _rider(top, step, step, size, wall, glass, roof, facade)
		total_in = t[0]
	_roof_details(top, wall, glass, roof, h)
	return base


func _roof_details(b: Node3D, wall: Color, glass: Color, roof: Color, h: int) -> void:
	var w := int(b.size_m.x)
	var d := int(b.size_m.z)
	if w < 6 or d < 6:
		return
	var r := rng.randf()
	if h >= 45 and r < 0.45:
		# A spire
		_rider(b, w / 2 - 1, d / 2 - 1, Vector3i(2, rng.randi_range(6, 14), 2), Color(0.85, 0.86, 0.88), glass, Color(0.9, 0.2, 0.2), VB.S_PLAIN)
	elif r < 0.75:
		# Machine room
		var mw := maxi(3, int(w * rng.randf_range(0.3, 0.5)))
		var md := maxi(3, int(d * rng.randf_range(0.3, 0.5)))
		_rider(b, rng.randi_range(1, w - mw - 1), rng.randi_range(1, d - md - 1), Vector3i(mw, rng.randi_range(2, 4), md),
			wall.darkened(0.15), glass, roof, VB.S_PLAIN)
	if h < 40 and rng.randf() < 0.4:
		# Wooden water tank
		_rider(b, rng.randi_range(1, w - 4), rng.randi_range(1, d - 4), Vector3i(3, 3, 3), Color(0.5, 0.34, 0.2), glass, Color(0.3, 0.22, 0.15), VB.S_PLAIN)
	for i in rng.randi_range(0, 2):
		_rider(b, rng.randi_range(1, w - 3), rng.randi_range(1, d - 3), Vector3i(2, 1, 2), Color(0.78, 0.8, 0.8), glass, roof, VB.S_PLAIN)


## A stepped "pitched" roof on a house: three narrowing layers.
func _stepped_roof(b: Node3D, roof: Color) -> void:
	var w := int(b.size_m.x)
	var d := int(b.size_m.z)
	var top := b
	var i := 0
	while d >= 2 and i < 4:
		top = _rider(top, 0, 0 if i == 0 else 1, Vector3i(w, 1, d), roof, roof, roof, VB.S_ROOFING)
		d -= 2
		i += 1


func _shop(b: Node3D, sxz: Vector2i, guns := false) -> void:
	var info: Array = ["Cubeburg Arms", Vector2i.ZERO] if guns else SHOPS[_shop_i % SHOPS.size()]
	if not guns:
		_shop_i += 1
	var mid := sxz.x / 2.0
	# Everything below is in half-metre voxels
	var vx := sxz.x * 2
	var vz := sxz.y * 2
	var vm := vx / 2
	b.storefront(vm - 6, vm + 5, 2, 7)
	# Walk-in room behind the shop window, with a 3 m wide door
	var rx0 := maxi(1, vm - 9)
	var rx1 := mini(vx - 2, vm + 8)
	var rz1 := mini(vz - 2, 17)
	b.carve_room(rx0, rx1, 1, rz1, 8, vm - 3, vm + 2, 6)
	var lbl := Label3D.new()
	lbl.text = info[0]
	lbl.font_size = 96
	lbl.pixel_size = 0.012
	lbl.modulate = Color(1, 0.95, 0.6)
	lbl.outline_size = 18
	lbl.outline_modulate = Color(0.15, 0.05, 0.1)
	lbl.position = b.position + Vector3(mid, 4.8, -0.08)
	lbl.rotation.y = PI
	add_child(lbl)
	var awning: Color = Color(0.12, 0.12, 0.13) if guns else [Color(0.75, 0.15, 0.2), Color(0.15, 0.45, 0.3), Color(0.15, 0.3, 0.6), Color(0.85, 0.55, 0.1)][_shop_i % 4]
	if guns:
		lbl.modulate = Color(1, 0.55, 0.3)
	_deco(Vector3(7, 0.3, 1.4), b.position + Vector3(mid, 4.0, -0.7), awning)
	var s := Store.new()
	s.store_name = info[0]
	s.payout = info[1]
	s.guns = guns
	s.w = (rx1 - rx0 + 1) * 0.5
	s.d = rz1 * 0.5
	s.position = b.position + Vector3((rx0 + rx1 + 1) * 0.25, 0, (1 + rz1 + 1) * 0.25)
	add_child(s)


# ---------------------------------------------------------------- parks and plazas

func _park(center: Vector3, w: float) -> void:
	var g := w - 6.0
	_deco(Vector3(g, 0.08, g), center + Vector3(0, 0.04, 0), Color(0.35, 0.6, 0.3))
	var path := Color(0.78, 0.72, 0.6)
	_deco(Vector3(g, 0.1, 2.4), center + Vector3(0, 0.05, 0), path)
	_deco(Vector3(2.4, 0.1, g), center + Vector3(0, 0.05, 0), path)
	# One quarter may hold a pond
	var pond_q := rng.randi_range(0, 3) if rng.randf() < 0.5 else -1
	var quads := [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(-1, 0, 1), Vector3(1, 0, 1)]
	for qi in 4:
		var qc: Vector3 = center + quads[qi] * (g * 0.25 + 0.6)
		if qi == pond_q:
			_deco(Vector3(7.5, 0.14, 7.5), qc + Vector3(0, 0.07, 0), Color(0.55, 0.55, 0.52))
			_deco(Vector3(6.5, 0.16, 6.5), qc + Vector3(0, 0.08, 0), Color(0.25, 0.48, 0.7))
			continue
		for i in rng.randi_range(1, 3):
			_tree(qc + Vector3(rng.randf_range(-3, 3), 0, rng.randf_range(-3, 3)))
		if rng.randf() < 0.6:
			var fc: Color = FLOWERS[rng.randi() % FLOWERS.size()]
			_deco(Vector3(2.2, 0.3, 1.2), qc + Vector3(rng.randf_range(-2, 2), 0.15, rng.randf_range(-2, 2)), fc)
	for s in [Vector3(-2.2, 0, 4), Vector3(2.2, 0, -4), Vector3(4, 0, 2.2), Vector3(-4, 0, -2.2)]:
		_bench(center + s, 0.0 if absf(s.x) > absf(s.z) else PI / 2)


func _plaza(center: Vector3, w: float) -> void:
	var p := w - 2.0
	_deco(Vector3(p, 0.08, p), center + Vector3(0, 0.04, 0), Color(0.82, 0.78, 0.7))
	_deco(Vector3(p - 4, 0.09, p - 4), center + Vector3(0, 0.045, 0), Color(0.74, 0.7, 0.64))
	# Fountain
	var stone := Color(0.8, 0.8, 0.78)
	for s in [Vector3(0, 0, -4), Vector3(0, 0, 4)]:
		_solid(Vector3(8.6, 0.8, 0.6), center + s + Vector3(0, 0.4, 0), stone)
	for s in [Vector3(-4, 0, 0), Vector3(4, 0, 0)]:
		_solid(Vector3(0.6, 0.8, 8.6), center + s + Vector3(0, 0.4, 0), stone)
	_deco(Vector3(7.4, 0.5, 7.4), center + Vector3(0, 0.3, 0), Color(0.3, 0.55, 0.75))
	_solid(Vector3(1.2, 2.6, 1.2), center + Vector3(0, 1.3, 0), stone)
	_deco(Vector3(3.0, 0.3, 3.0), center + Vector3(0, 2.4, 0), stone)
	_deco(Vector3(2.4, 0.25, 2.4), center + Vector3(0, 2.6, 0), Color(0.4, 0.65, 0.85))
	# Trees in planters at the corners, benches facing the fountain
	for q in [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(-1, 0, 1), Vector3(1, 0, 1)]:
		var c: Vector3 = center + q * 8.5
		_deco(Vector3(2.6, 0.6, 2.6), c + Vector3(0, 0.3, 0), Color(0.55, 0.5, 0.45))
		_tree(c + Vector3(0, 0.5, 0))
		_bench(center + q * Vector3(5.5, 0, 0) + Vector3(0, 0, q.z * 7.0), 0.0)
	for i in 6:
		var fc: Color = FLOWERS[rng.randi() % FLOWERS.size()]
		var a := TAU * i / 6.0
		_deco(Vector3(1.2, 0.35, 1.2), center + Vector3(cos(a), 0, sin(a)) * 10.5 + Vector3(0, 0.2, 0), fc)


func _tree(p: Vector3, solid := true) -> void:
	var kind := rng.randi() % 3
	var leaf := Color(0.25, 0.5 + rng.randf() * 0.15, 0.22)
	var trunk := Color(0.42, 0.3, 0.2)
	match kind:
		0:
			# Round
			var h := rng.randf_range(2.5, 4.0)
			_trunk(Vector3(0.6, h, 0.6), p + Vector3(0, h * 0.5, 0), trunk, solid)
			_deco(Vector3(3, 2.2, 3), p + Vector3(0, h + 0.9, 0), leaf)
			_deco(Vector3(2, 1.2, 2), p + Vector3(0, h + 2.4, 0), leaf.lightened(0.1))
		1:
			# Pine
			var dark := Color(0.15, 0.38 + rng.randf() * 0.1, 0.2)
			_trunk(Vector3(0.5, 2.0, 0.5), p + Vector3(0, 1.0, 0), trunk, solid)
			for i in 4:
				var s := 3.4 - i * 0.8
				_deco(Vector3(s, 1.1, s), p + Vector3(0, 2.0 + i * 1.0, 0), dark)
		_:
			# Tall and thin
			var h := rng.randf_range(2.0, 3.0)
			_trunk(Vector3(0.45, h, 0.45), p + Vector3(0, h * 0.5, 0), trunk, solid)
			_deco(Vector3(1.6, 4.5, 1.6), p + Vector3(0, h + 2.0, 0), leaf.darkened(0.1))


func _trunk(size: Vector3, pos: Vector3, c: Color, solid: bool) -> void:
	if solid:
		_solid(size, pos, c)
	else:
		_deco(size, pos, c)


func _bench(p: Vector3, yaw: float) -> void:
	var wood := Color(0.55, 0.38, 0.22)
	_deco(Vector3(1.8, 0.1, 0.5), p + Vector3(0, 0.45, 0), wood, false, yaw)
	_deco(Vector3(1.8, 0.4, 0.08), p + Vector3(0, 0.75, 0) + Vector3(0, 0, 0.22).rotated(Vector3.UP, yaw), wood, false, yaw)
	for s in [-0.75, 0.75]:
		_deco(Vector3(0.08, 0.45, 0.45), p + Vector3(s, 0.22, 0).rotated(Vector3.UP, yaw), Color(0.2, 0.2, 0.22), false, yaw)


# ---------------------------------------------------------------- streets

## Lamps, benches, bins, hydrants and trees along the four sides of a block.
func _street_furniture(x0: float, z0: float, w: float, district: String) -> void:
	# Each side: start corner, direction along the side, direction towards the road
	var sides := [
		[Vector3(x0, 0, z0), Vector3(1, 0, 0), Vector3(0, 0, -1)],
		[Vector3(x0, 0, z0 + w), Vector3(1, 0, 0), Vector3(0, 0, 1)],
		[Vector3(x0, 0, z0), Vector3(0, 0, 1), Vector3(-1, 0, 0)],
		[Vector3(x0 + w, 0, z0), Vector3(0, 0, 1), Vector3(1, 0, 0)],
	]
	for s in sides:
		var start: Vector3 = s[0]
		var along: Vector3 = s[1]
		var out: Vector3 = s[2]
		var curb: Vector3 = start - out * 0.6
		for t in [4.0, 14.0, 24.0]:
			_lamp(curb + along * t, out)
		for t in [9.0, 19.0]:
			var p: Vector3 = start - out * 2.5 + along * t
			var r := rng.randf()
			if district == "residential":
				if r < 0.7:
					_tree(p, false)
			elif r < 0.25:
				_bench(p, atan2(out.x, out.z))
			elif r < 0.45:
				_deco(Vector3(0.5, 0.9, 0.5), p + Vector3(0, 0.45, 0), Color(0.2, 0.35, 0.25))
				_deco(Vector3(0.56, 0.08, 0.56), p + Vector3(0, 0.92, 0), Color(0.15, 0.25, 0.18))
			elif r < 0.6:
				_deco(Vector3(0.3, 0.7, 0.3), p + Vector3(0, 0.35, 0), Color(0.85, 0.15, 0.12))
				_deco(Vector3(0.5, 0.12, 0.16), p + Vector3(0, 0.5, 0), Color(0.85, 0.15, 0.12), false, atan2(along.x, along.z))
			elif r < 0.7 and district == "downtown":
				var nc: Color = [Color(0.15, 0.3, 0.7), Color(0.85, 0.2, 0.2), Color(0.95, 0.75, 0.1)][rng.randi() % 3]
				_deco(Vector3(0.5, 1.1, 0.45), p + Vector3(0, 0.55, 0), nc)


func _lamp(p: Vector3, out: Vector3) -> void:
	var pole := Color(0.22, 0.23, 0.25)
	var parts: Array = []
	parts.append(_deco(Vector3(0.16, 6.0, 0.16), p + Vector3(0, 3.0, 0), pole))
	var arm := p + out * 0.8 + Vector3(0, 5.95, 0)
	parts.append(_deco(Vector3(0.12, 0.12, 1.7), arm, pole, false, atan2(out.x, out.z)))
	parts.append(_deco(Vector3(0.45, 0.16, 0.7), p + out * 1.5 + Vector3(0, 5.85, 0), Color(1.0, 0.95, 0.75), true, atan2(out.x, out.z)))
	# Solid: all the poles share one static body, one thin box each
	if _lamp_body == null:
		_lamp_body = StaticBody3D.new()
		_lamp_body.name = "LampPoles"
		_lamp_body.collision_layer = Game.L_WORLD
		_lamp_body.collision_mask = 0
		_lamp_body.set_meta("lamps", true)
		add_child(_lamp_body)
		_lamp_shape = BoxShape3D.new()
		_lamp_shape.size = Vector3(0.3, 6.0, 0.3)
	var cs := CollisionShape3D.new()
	cs.shape = _lamp_shape
	cs.position = p + Vector3(0, 3.0, 0)
	cs.set_meta("lamp", lamps.size())
	_lamp_body.add_child(cs)
	lamps.append({"p": p, "parts": parts, "shape": cs, "down": false, "lean": 0.0, "target": 0.0, "axis": Vector3.RIGHT,
		"wob": 0.0, "t": 0.0, "last": -10.0})


## Which lamp a collision with the lamp body was (-1 if it was something else).
func lamp_index(col: Object, shape_idx: int) -> int:
	if col != _lamp_body or _lamp_body == null:
		return -1
	var owner_id := _lamp_body.shape_find_owner(shape_idx)
	var cs = _lamp_body.shape_owner_get_owner(owner_id)
	return cs.get_meta("lamp", -1) if cs else -1


## A vehicle knocked lamp i while moving at velocity v: it bends over a bit
## (more the harder it was hit), sways and clangs; above about 40 km/h it is
## knocked flat and the car carries on. Returns false when it was already hit
## a moment ago (so one bump only counts once) or is already lying down.
func hit_lamp(i: int, v: Vector3, send := true) -> bool:
	if i < 0 or i >= lamps.size():
		return false
	var L: Dictionary = lamps[i]
	var now := Time.get_ticks_msec() * 0.001
	if now - L.last < 0.6 or L.down:
		return false
	L.last = now
	var hv := Vector3(v.x, 0, v.z)
	var sp := hv.length()
	if sp < 0.5:
		return false
	var ax := Vector3.UP.cross(hv / sp)
	if L.target < 0.05:
		L.axis = ax
	if sp > 11.0:
		# Knocked flat, lying across the sidewalk
		L.down = true
		L.axis = ax
		L.target = 1.5
		L.wob = 0.03
		L.shape.set_deferred("disabled", true)
	else:
		L.target = minf(L.target + sp * 0.03, 0.7)
		L.wob = clampf(sp * 0.012, 0.04, 0.2)
	L.t = 0.0
	if not _lamp_anim.has(i):
		_lamp_anim.append(i)
	Sfx.play("clang", L.p + Vector3.UP * 1.0, clampf(sp * 0.5 - 4.0, -6.0, 5.0), randf_range(0.9, 1.1), 10.0)
	if L.down:
		Sfx.play("crash", L.p + Vector3.UP * 0.5, -6.0, 1.4, 8.0)
	if send:
		Net.lamp(i, hv)
	return true


func _process(delta: float) -> void:
	if _lamp_anim.is_empty():
		return
	for k in range(_lamp_anim.size() - 1, -1, -1):
		var i: int = _lamp_anim[k]
		var L: Dictionary = lamps[i]
		L.t += delta
		L.lean = lerpf(L.lean, L.target, 1.0 - exp(-delta * (3.5 if L.down else 14.0)))
		var a: float = L.lean + L.wob * exp(-L.t * 2.5) * sin(L.t * 17.0)
		var tilt := Transform3D(Basis(L.axis, a), L.p) * Transform3D(Basis.IDENTITY, -L.p)
		for part in L.parts:
			var mm: MultiMesh = _mm_nodes.get(part[0])
			if mm:
				mm.set_instance_transform(part[1], tilt * part[2])
		if L.t > 2.5:
			_lamp_anim.remove_at(k)


func _markings() -> void:
	var yellow := Color(0.95, 0.8, 0.2)
	for k in NB + 1:
		for seg in NB:
			var t := seg * B + ROAD_HALF + 1.5
			while t < (seg + 1) * B - ROAD_HALF - 1.5:
				# along z (road at x = k*B) and along x (road at z = k*B)
				_deco(Vector3(0.25, 0.03, 2.5), Vector3(k * B, 0.02, t), yellow)
				_deco(Vector3(2.5, 0.03, 0.25), Vector3(t, 0.02, k * B), yellow)
				t += 5.0


## Crosswalks and traffic lights.
func _intersections() -> void:
	var white := Color(0.92, 0.92, 0.9)
	for ix in NB + 1:
		for iz in NB + 1:
			var c := intersection(Vector2i(ix, iz))
			for side in [-1.0, 1.0]:
				for i in 10:
					var off := -5.4 + i * 1.2
					if c.z + side * 7.6 > 0.0 and c.z + side * 7.6 < CITY:
						_deco(Vector3(0.6, 0.03, 2.4), c + Vector3(off, 0.025, side * 7.6), white)
					if c.x + side * 7.6 > 0.0 and c.x + side * 7.6 < CITY:
						_deco(Vector3(2.4, 0.03, 0.6), c + Vector3(side * 7.6, 0.025, off), white)
			# Traffic lights on two corners
			for q in [Vector2(1, 1), Vector2(-1, -1)]:
				var p := c + Vector3(q.x * 6.6, 0, q.y * 6.6)
				if p.x < 0.0 or p.z < 0.0 or p.x > CITY or p.z > CITY:
					continue
				_traffic_light(p, Vector3(-q.x, 0, 0), Vector3(0, 0, -q.y))


func _traffic_light(p: Vector3, face_a: Vector3, face_b: Vector3) -> void:
	var pole := Color(0.18, 0.18, 0.2)
	_deco(Vector3(0.18, 4.2, 0.18), p + Vector3(0, 2.1, 0), pole)
	for f in [face_a, face_b]:
		var h: Vector3 = p + Vector3(0, 3.5, 0) + f * 0.25
		_deco(Vector3(0.35, 1.0, 0.35), h, Color(0.1, 0.1, 0.1))
		var lit := rng.randi() % 2
		_deco(Vector3(0.22, 0.22, 0.05), h + Vector3(0, 0.3, 0) + f * 0.18, Color(0.95, 0.15, 0.1) if lit == 0 else Color(0.3, 0.08, 0.06), lit == 0, atan2(f.x, f.z))
		_deco(Vector3(0.22, 0.22, 0.05), h + Vector3(0, -0.3, 0) + f * 0.18, Color(0.2, 0.95, 0.3) if lit == 1 else Color(0.06, 0.25, 0.08), lit == 1, atan2(f.x, f.z))


func _airfield() -> void:
	var ax := CITY + 75.0
	var g := Color(0.36, 0.58, 0.3)
	_deco(Vector3(176, 0.02, CITY + 90), Vector3(CITY + 98, 0.01, CITY * 0.5), g)
	_deco(Vector3(30, 0.04, CITY + 40), Vector3(ax, 0.02, CITY * 0.5), Color(0.16, 0.16, 0.17))
	var z := -15.0
	while z < CITY + 15.0:
		_deco(Vector3(0.6, 0.06, 6), Vector3(ax, 0.03, z), Color(0.95, 0.95, 0.95))
		z += 14.0
	var lbl := Label3D.new()
	lbl.text = "CUBEBURG AIRFIELD"
	lbl.font_size = 160
	lbl.pixel_size = 0.03
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = Vector3(ax + 45, 18, 60)
	add_child(lbl)
	# Hangars and a control tower
	_new_building(Vector3(ax + 30, 0, 30), Vector3i(24, 10, 26), Color(0.6, 0.62, 0.6), Color(0.3, 0.4, 0.45), Color(0.45, 0.2, 0.2), VB.S_WAREHOUSE)
	_new_building(Vector3(ax + 30, 0, 140), Vector3i(24, 10, 26), Color(0.62, 0.6, 0.55), Color(0.3, 0.4, 0.45), Color(0.4, 0.4, 0.42), VB.S_WAREHOUSE)
	var tower := _new_building(Vector3(ax + 40, 0, 95), Vector3i(4, 18, 4), Color(0.85, 0.85, 0.82), Color(0.3, 0.4, 0.45), Color(0.4, 0.4, 0.42), VB.S_PLAIN)
	_rider(tower, -2, -2, Vector3i(8, 4, 8), Color(0.85, 0.85, 0.82), Color(0.3, 0.5, 0.6), Color(0.3, 0.3, 0.32), VB.S_CURTAIN)
	_airfield_fence()
	plane_spots = [
		[Vector3(ax, 0, 10), PI],
		[Vector3(ax + 17, 0, 70), PI],
		[Vector3(ax + 17, 0, 110), PI],
		[Vector3(ax + 17, 0, 190), PI],
	]


# ---------------------------------------------------------------- story places

## A front door on the street side of a house: robbers can break in here.
func _front_door(b: Node3D, north: bool) -> void:
	var z: float = b.position.z - 0.07 if north else b.position.z + b.size_m.z + 0.07
	var door := Vector3(b.position.x + b.size_m.x * 0.5, 0, z)
	_deco(Vector3(1.2, 2.2, 0.1), door + Vector3(0, 1.1, 0), Color(0.42, 0.26, 0.15))
	_deco(Vector3(1.5, 0.12, 0.2), door + Vector3(0, 2.25, 0), Color(0.9, 0.88, 0.82))
	_deco(Vector3(0.1, 0.1, 0.16), door + Vector3(0.42, 1.05, 0), Color(0.85, 0.7, 0.3))
	houses.append({"door": door, "out": Vector3(0, 0, -1 if north else 1), "b": b})


## Cubeburg State Prison: high walls, watchtowers, cell blocks, and a barred
## gate in the east wall. A road runs from the gate into town.
func _prison() -> void:
	var c := PRISON
	var hx := 45.0
	var hz := 50.0
	var h := 7.0
	var gap := 6.0
	var wall := Color(0.66, 0.64, 0.6)
	var steel := Color(0.3, 0.32, 0.35)
	var wire := Color(0.78, 0.78, 0.8)
	_deco(Vector3(hx * 2, 0.03, hz * 2), c + Vector3(0, 0.015, 0), Color(0.56, 0.53, 0.48))
	_deco(Vector3(14, 0.05, 24), c + Vector3(-12, 0.03, 0), Color(0.62, 0.35, 0.25))
	for seg in [[Vector3(hx * 2 + 1, h, 1), Vector3(0, 0, -hz)], [Vector3(hx * 2 + 1, h, 1), Vector3(0, 0, hz)],
			[Vector3(1, h, hz * 2), Vector3(-hx, 0, 0)],
			[Vector3(1, h, hz - gap), Vector3(hx, 0, -(hz + gap) * 0.5)], [Vector3(1, h, hz - gap), Vector3(hx, 0, (hz + gap) * 0.5)]]:
		var size: Vector3 = seg[0]
		var at: Vector3 = c + seg[1]
		_solid(size, at + Vector3(0, h * 0.5, 0), wall)
		# Razor wire along the top
		_deco(Vector3(size.x + 0.2, 0.5, size.z + 0.2), at + Vector3(0, h + 0.3, 0), wire)
		_deco(Vector3(size.x * 0.98 + 0.1, 0.12, size.z * 0.98 + 0.1), at + Vector3(0, h + 0.7, 0), wire.darkened(0.3))
	# The gate: steel bars, shut for good behind you
	_collider(Vector3(0.6, h - 1.0, gap * 2), c + Vector3(hx, (h - 1.0) * 0.5, 0))
	for k in 13:
		_deco(Vector3(0.14, h - 1.0, 0.14), c + Vector3(hx, (h - 1.0) * 0.5, -gap + k), steel)
	for y in [1.0, 3.2, 5.6]:
		_deco(Vector3(0.24, 0.24, gap * 2), c + Vector3(hx, y, 0), steel)
	for sgn in [-1.0, 1.0]:
		_solid(Vector3(5, 9, 4), c + Vector3(hx + 1.0, 4.5, sgn * (gap + 2.0)), Color(0.58, 0.56, 0.52))
		_deco(Vector3(5.6, 0.4, 4.6), c + Vector3(hx + 1.0, 9.2, sgn * (gap + 2.0)), steel)
		_deco(Vector3(0.1, 1.0, 2.4), c + Vector3(hx + 3.55, 5.5, sgn * (gap + 2.0)), Color(0.25, 0.35, 0.45))
	# Watchtowers at the corners, searchlights on top
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var tp := c + Vector3(sx * hx, 0, sz * hz)
			_solid(Vector3(3, 12, 3), tp + Vector3(0, 6, 0), wall.darkened(0.1))
			_deco(Vector3(5, 2.4, 5), tp + Vector3(0, 13.2, 0), Color(0.22, 0.3, 0.36))
			_deco(Vector3(6, 0.4, 6), tp + Vector3(0, 14.6, 0), steel)
			_deco(Vector3(0.6, 0.5, 0.6), tp + Vector3(0, 15.1, 0), Color(1, 0.95, 0.7), true)
	# Cell blocks and the office (voxel buildings: they can be blown apart)
	_new_building(c + Vector3(-38, 0, -42), Vector3i(30, 10, 14), Color(0.72, 0.7, 0.64), Color(0.2, 0.22, 0.25), Color(0.45, 0.45, 0.45), VB.S_NARROW)
	_new_building(c + Vector3(-38, 0, 28), Vector3i(30, 10, 14), Color(0.72, 0.7, 0.64), Color(0.2, 0.22, 0.25), Color(0.45, 0.45, 0.45), VB.S_NARROW)
	_new_building(c + Vector3(8, 0, -14), Vector3i(16, 7, 28), Color(0.8, 0.78, 0.72), Color(0.25, 0.3, 0.36), Color(0.4, 0.4, 0.42), VB.S_CLASSIC)
	var sign := Label3D.new()
	sign.text = "CUBEBURG STATE PRISON"
	sign.font_size = 110
	sign.pixel_size = 0.016
	sign.modulate = Color(0.95, 0.92, 0.85)
	sign.outline_size = 14
	sign.position = c + Vector3(hx + 3.75, 10.6, 0)
	sign.rotation.y = PI / 2
	add_child(sign)
	_deco(Vector3(0.3, 2.6, 27.0), c + Vector3(hx + 3.4, 10.6, 0), Color(0.18, 0.2, 0.24))
	# The road into town, with a dashed centre line, and a bus stop by the gate
	var x_a := c.x + hx
	var x_b := -6.0
	_deco(Vector3(x_b - x_a, 0.04, 12), Vector3((x_a + x_b) * 0.5, 0.03, c.z), Color(0.2, 0.2, 0.22))
	var x := x_a + 4.0
	while x < x_b - 2.0:
		_deco(Vector3(3, 0.05, 0.2), Vector3(x, 0.04, c.z), Color(0.95, 0.85, 0.3))
		x += 7.0
	_bench(Vector3(x_a + 12.0, 0, c.z - 7.5), PI)
	_deco(Vector3(0.12, 2.6, 0.12), Vector3(x_a + 15.0, 1.3, c.z - 7.4), steel)
	_deco(Vector3(0.9, 0.6, 0.06), Vector3(x_a + 15.0, 2.4, c.z - 7.4), Color(0.15, 0.4, 0.75))


## The police station: offices along the north side, a parking lot for the
## cruisers, and the booking bay where suspects are brought in.
func _station(x0: float, z0: float, w: float) -> void:
	var b := _new_building(Vector3(x0 + 2, 0, z0 + 2), Vector3i(24, 9, 11), Color(0.84, 0.86, 0.9), Color(0.2, 0.3, 0.45), Color(0.3, 0.32, 0.4), VB.S_CLASSIC)
	var blue := Color(0.15, 0.3, 0.75)
	for face in [[z0 + 13.06, 0.0], [z0 + 1.94, PI]]:
		_deco(Vector3(24, 0.6, 0.1), Vector3(x0 + 14, 6.2, face[0]), blue)
		var l := Label3D.new()
		l.text = "CUBEBURG POLICE"
		l.font_size = 110
		l.pixel_size = 0.016
		l.modulate = Color(0.9, 0.95, 1.0)
		l.outline_size = 14
		l.outline_modulate = Color(0.05, 0.1, 0.3)
		l.position = Vector3(x0 + 14, 7.7, face[0] + (0.05 if face[1] == 0.0 else -0.05))
		l.rotation.y = face[1]
		add_child(l)
	# Parking lot with bays for the cruisers
	_deco(Vector3(w, 0.06, 15), Vector3(x0 + w * 0.5, 0.03, z0 + 20.5), Color(0.24, 0.24, 0.26))
	for k in 4:
		_deco(Vector3(0.15, 0.07, 5.5), Vector3(x0 + 1 + k * 6, 0.035, z0 + 21), Color(0.92, 0.92, 0.92))
	cop_spots.clear()
	for k in 3:
		cop_spots.append([Vector3(x0 + 4 + k * 6, 0.3, z0 + 21), PI])
	# The booking bay by the back door
	booking = Rect2(x0 + 20, z0 + 13, 8.5, 15.5)
	var yellow := Color(0.95, 0.78, 0.1)
	_deco(Vector3(8, 0.07, 0.3), Vector3(x0 + 24, 0.04, z0 + 13.4), yellow)
	_deco(Vector3(0.3, 0.07, 14.6), Vector3(x0 + 20.15, 0.04, z0 + 20.7), yellow)
	_deco(Vector3(0.3, 0.07, 14.6), Vector3(x0 + 27.85, 0.04, z0 + 20.7), yellow)
	for k in 6:
		_deco(Vector3(7.4, 0.068, 0.5), Vector3(x0 + 24, 0.038, z0 + 15.5 + k * 2.4), yellow.darkened(0.35), false, 0.6)
	var bl := Label3D.new()
	bl.text = "BOOKING"
	bl.font_size = 120
	bl.pixel_size = 0.014
	bl.modulate = yellow
	bl.outline_size = 10
	bl.rotation.x = -PI / 2
	bl.position = Vector3(x0 + 24, 0.09, z0 + 25.5)
	add_child(bl)
	station_door = Vector3(x0 + 24, 0, z0 + 13.1)
	_deco(Vector3(2.6, 2.6, 0.12), station_door + Vector3(0, 1.3, 0), Color(0.22, 0.28, 0.38))
	_deco(Vector3(2.4, 0.3, 0.3), station_door + Vector3(0, 2.8, 0.1), blue, true)
	# Flag pole on the corner
	_deco(Vector3(0.14, 9, 0.14), Vector3(x0 + 1.0, 4.5, z0 + 27.0), Color(0.8, 0.8, 0.82))
	_deco(Vector3(0.05, 1.2, 1.9), Vector3(x0 + 1.0, 8.2, z0 + 26.0), blue)


## Cubeburg Motors: a glass showroom and a lot of cars with price tags.
func _dealer(x0: float, z0: float, w: float) -> void:
	_new_building(Vector3(x0 + 2, 0, z0 + 2), Vector3i(12, 5, 9), Color(0.92, 0.92, 0.94), Color(0.35, 0.55, 0.7), Color(0.3, 0.3, 0.32), VB.S_CURTAIN)
	_deco(Vector3(w - 1, 0.06, w - 1), Vector3(x0 + w * 0.5, 0.03, z0 + w * 0.5), Color(0.33, 0.33, 0.35))
	var l := Label3D.new()
	l.text = "CUBEBURG MOTORS"
	l.font_size = 110
	l.pixel_size = 0.018
	l.modulate = Color(1, 0.85, 0.3)
	l.outline_size = 14
	l.position = Vector3(x0 + 21, 6.5, z0 + 27.5)
	add_child(l)
	_deco(Vector3(0.2, 6.0, 0.2), Vector3(x0 + 21, 3.0, z0 + 27.4), Color(0.3, 0.3, 0.32))
	# Bunting over the lot
	var fc := [Color(0.9, 0.15, 0.15), Color(1, 0.85, 0.1), Color(0.15, 0.45, 0.95), Color(0.95, 0.95, 0.95)]
	for k in 24:
		_deco(Vector3(0.5, 0.5, 0.05), Vector3(x0 + 1.0 + k * 1.15, 4.2 - sin(k / 23.0 * PI) * 0.8, z0 + 14.0), fc[k % 4], false, 0.0)
	dealer_spots = [
		[Vector3(x0 + 4.0, 0.3, z0 + 21.5), PI, true, 0, 14000],
		[Vector3(x0 + 10.0, 0.3, z0 + 21.5), PI, true, 1, 9500],
		[Vector3(x0 + 16.0, 0.3, z0 + 21.5), PI, false, 2, 3200],
		[Vector3(x0 + 22.0, 0.3, z0 + 21.5), PI, false, 0, 2200],
		[Vector3(x0 + 21.0, 0.3, z0 + 7.0), -PI / 2, false, 1, 1600],
	]


## The waiting room: a closed hall far off the map where online players
## gather until the host starts. Convicts on the red side, police on the blue.
func _lobby() -> void:
	var c := LOBBY
	var wallc := Color(0.78, 0.76, 0.72)
	_solid(Vector3(44, 1, 30), c + Vector3(0, -0.5, 0), Color(0.36, 0.35, 0.34))
	_solid(Vector3(44, 9, 1), c + Vector3(0, 4.5, -15), wallc)
	_solid(Vector3(44, 9, 1), c + Vector3(0, 4.5, 15), wallc)
	_solid(Vector3(1, 9, 30), c + Vector3(-22, 4.5, 0), wallc)
	_solid(Vector3(1, 9, 30), c + Vector3(22, 4.5, 0), wallc)
	_solid(Vector3(44, 1, 30), c + Vector3(0, 9.5, 0), Color(0.25, 0.25, 0.27))
	_deco(Vector3(43, 1.2, 0.1), c + Vector3(0, 0.6, -14.45), Color(0.3, 0.32, 0.35))
	for pad in [[-11.0, Color(0.62, 0.2, 0.14), "CONVICTS"], [11.0, Color(0.16, 0.3, 0.68), "POLICE"]]:
		_deco(Vector3(16, 0.04, 16), c + Vector3(pad[0], 0.02, 3), pad[1])
		var l := Label3D.new()
		l.text = pad[2]
		l.font_size = 140
		l.pixel_size = 0.02
		l.modulate = Color(1, 1, 1, 0.9)
		l.rotation.x = -PI / 2
		l.position = c + Vector3(pad[0], 0.06, 9)
		add_child(l)
	for x in [-16.0, -6.0, 6.0, 16.0]:
		_bench(c + Vector3(x, 0, 13.5), 0.0)
	for x in [-12.0, 0.0, 12.0]:
		var o := OmniLight3D.new()
		o.position = c + Vector3(x, 7.5, 0)
		o.omni_range = 22.0
		o.light_energy = 1.6
		o.light_color = Color(1, 0.96, 0.88)
		add_child(o)
		_deco(Vector3(3, 0.12, 0.5), c + Vector3(x, 8.95, 0), Color(1, 0.97, 0.9), true)


## Which half of the waiting room a point is in: "robber", "cop" or "".
func lobby_side(p: Vector3) -> String:
	var d := p - LOBBY
	if absf(d.z - 3.0) > 8.0 or absf(d.x) > 19.0:
		return ""
	if d.x < -3.0:
		return "robber"
	if d.x > 3.0:
		return "cop"
	return ""


## A street address for the police radio: "Oak Ave & 5th St".
func place_name(p: Vector3) -> String:
	if p.x < -50.0:
		return "Cubeburg State Prison" if p.x < PRISON.x + 50.0 else "the prison road"
	if p.z > BASE_Z - 4.0:
		return "the air base"
	if p.x > CITY + 30.0:
		return "the airfield"
	var ix := clampi(roundi(p.x / B), 0, NB)
	var iz := clampi(roundi(p.z / B), 0, NB)
	return "%s Ave & %s St" % [AVENUES[ix], _ordinal(iz + 1)]


static func _ordinal(n: int) -> String:
	var suf := "th"
	if n % 100 < 11 or n % 100 > 13:
		suf = ["th", "st", "nd", "rd", "th", "th", "th", "th", "th", "th"][n % 10]
	return "%d%s" % [n, suf]


func in_booking(p: Vector3) -> bool:
	return booking.has_point(Vector2(p.x, p.z))


func in_base(p: Vector3) -> bool:
	return p.z > BASE_Z + 0.5 and p.x > -50.0


func in_hangar(p: Vector3) -> bool:
	return HANGAR_RECT.has_point(Vector2(p.x, p.z)) and p.y < 9.0


## Which property a point is inside (-1: none).
func property_at(p: Vector3) -> int:
	for i in properties.size():
		if properties[i].rect.has_point(Vector2(p.x, p.z)) and p.y < 4.0:
			return i
	return -1


# ---------------------------------------------------------------- walk-in rooms

## Four walls and a roof (static, can't be blown up) from (xa, za) to (xb, zb),
## with an opening in one wall ("n" = the low-z wall, "w" = the low-x wall).
func _room(xa: float, za: float, xb: float, zb: float, h: float, side: String, door_w: float, door_h: float,
		wall: Color, roof: Color, floor_c: Color) -> void:
	var cx := (xa + xb) * 0.5
	var cz := (za + zb) * 0.5
	var wx := xb - xa
	var wz := zb - za
	_deco(Vector3(wx, 0.06, wz), Vector3(cx, 0.03, cz), floor_c)
	_solid(Vector3(wx + 0.5, 0.4, wz + 0.5), Vector3(cx, h + 0.2, cz), roof)
	# Walls without the door
	if side != "n":
		_solid(Vector3(wx, h, 0.4), Vector3(cx, h * 0.5, za), wall)
	_solid(Vector3(wx, h, 0.4), Vector3(cx, h * 0.5, zb), wall)
	if side != "w":
		_solid(Vector3(0.4, h, wz), Vector3(xa, h * 0.5, cz), wall)
	_solid(Vector3(0.4, h, wz), Vector3(xb, h * 0.5, cz), wall)
	if side == "n":
		var part := (wx - door_w) * 0.5
		_solid(Vector3(part, h, 0.4), Vector3(xa + part * 0.5, h * 0.5, za), wall)
		_solid(Vector3(part, h, 0.4), Vector3(xb - part * 0.5, h * 0.5, za), wall)
		_solid(Vector3(door_w, h - door_h, 0.4), Vector3(cx, (h + door_h) * 0.5, za), wall)
	elif side == "w":
		var part := (wz - door_w) * 0.5
		_solid(Vector3(0.4, h, part), Vector3(xa, h * 0.5, za + part * 0.5), wall)
		_solid(Vector3(0.4, h, part), Vector3(xa, h * 0.5, zb - part * 0.5), wall)
		_solid(Vector3(0.4, h - door_h, door_w), Vector3(xa, (h + door_h) * 0.5, cz), wall)


func _lamp_inside(p: Vector3, energy := 1.2, c := Color(1, 0.9, 0.75), r := 9.0) -> void:
	var o := OmniLight3D.new()
	o.position = p
	o.omni_range = r
	o.light_energy = energy
	o.light_color = c
	add_child(o)


func _sign(text: String, p: Vector3, yaw: float, size := 90, c := Color(1, 0.95, 0.8), px := 0.014) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = px
	l.modulate = c
	l.outline_size = 12
	l.position = p
	l.rotation.y = yaw
	add_child(l)
	return l


# ---------------------------------------------------------------- the airfield's fence and entrance

func _airfield_fence() -> void:
	var fx := AIR_FENCE_X
	var fence := Color(0.5, 0.52, 0.5)
	var gap := 7.0
	for seg in [[-49.5, AIR_GATE_Z - gap], [AIR_GATE_Z + gap, BASE_Z - 0.3]]:
		var len: float = seg[1] - seg[0]
		var cz: float = (seg[0] + seg[1]) * 0.5
		_solid(Vector3(0.3, 2.6, len), Vector3(fx, 1.3, cz), fence)
		_deco(Vector3(0.5, 0.12, len), Vector3(fx, 2.7, cz), Color(0.32, 0.32, 0.32))
		var pz: float = seg[0] + 2.0
		while pz < seg[1]:
			_deco(Vector3(0.18, 3.0, 0.18), Vector3(fx - 0.2, 1.5, pz), Color(0.32, 0.34, 0.32))
			pz += 6.0
	# Access road from the street to the hangars (it crosses the runway)
	var road := Color(0.2, 0.2, 0.22)
	var rx0 := CITY + 6.0
	var rx1 := HANGAR_RECT.position.x
	_deco(Vector3(CITY + 60.0 - rx0, 0.035, 12), Vector3((rx0 + CITY + 60.0) * 0.5, 0.025, AIR_GATE_Z), road)
	_deco(Vector3(rx1 - CITY + 90.0, 0.035, 12), Vector3((CITY + 90.0 + rx1) * 0.5, 0.025, AIR_GATE_Z), road)
	var x := rx0 + 3.0
	while x < rx1 - 2.0:
		if x < CITY + 58.0 or x > CITY + 92.0:
			_deco(Vector3(3, 0.045, 0.2), Vector3(x, 0.035, AIR_GATE_Z), Color(0.95, 0.85, 0.3))
		x += 7.0
	# Gatehouses either side, a striped barrier (up) and an arch with the name
	for s in [-1.0, 1.0]:
		var gz: float = AIR_GATE_Z + s * (gap + 2.2)
		_solid(Vector3(3.2, 3.0, 3.2), Vector3(fx + 2.0, 1.5, gz), Color(0.9, 0.9, 0.86))
		_deco(Vector3(3.8, 0.3, 3.8), Vector3(fx + 2.0, 3.15, gz), Color(0.15, 0.3, 0.55))
		_deco(Vector3(0.05, 1.0, 2.0), Vector3(fx + 0.38, 1.9, gz), Color(0.3, 0.45, 0.55))
		_solid(Vector3(0.5, 7.5, 0.5), Vector3(fx - 1.0, 3.75, AIR_GATE_Z + s * (gap - 0.3)), Color(0.85, 0.85, 0.85))
		# Flags
		_deco(Vector3(0.1, 8.5, 0.1), Vector3(fx - 3.5, 4.25, AIR_GATE_Z + s * (gap + 5.0)), Color(0.8, 0.8, 0.82))
		_deco(Vector3(0.05, 1.1, 1.8), Vector3(fx - 3.5, 7.8, AIR_GATE_Z + s * (gap + 5.0) - 0.9), Color(0.15, 0.35, 0.75) if s < 0 else Color(0.85, 0.2, 0.15))
	_deco(Vector3(0.7, 1.0, gap * 2.0 + 0.4), Vector3(fx - 1.0, 7.0, AIR_GATE_Z), Color(0.15, 0.3, 0.55))
	_sign("CUBEBURG AIRFIELD  ·  MAIN ENTRANCE", Vector3(fx - 1.38, 7.0, AIR_GATE_Z), -PI / 2, 64, Color(1, 1, 1), 0.012)
	_sign("CUBEBURG AIRFIELD  ·  MAIN ENTRANCE", Vector3(fx - 0.62, 7.0, AIR_GATE_Z), PI / 2, 64, Color(1, 1, 1), 0.012)
	var bar := Color(0.95, 0.95, 0.95)
	for k in 6:
		_deco(Vector3(0.22, 0.9, 0.22), Vector3(fx + 0.6, 1.6 + k * 0.9, AIR_GATE_Z - gap + 0.8), bar if k % 2 == 0 else Color(0.85, 0.15, 0.12))
	var board := _sign("Welcome. Planes for sale on the apron.\nPrivate hangar: bays for rent", Vector3(fx - 0.2, 1.6, AIR_GATE_Z + gap + 4.2), -PI / 2, 40, Color(0.2, 0.2, 0.25), 0.012)
	board.outline_size = 0
	_deco(Vector3(0.1, 1.2, 3.2), Vector3(fx - 0.12, 1.6, AIR_GATE_Z + gap + 4.2), Color(0.95, 0.95, 0.9))


## The private hangar next to the access road: bays for rent, buy planes and
## keep them here (see estate.gd).
func _hangar() -> void:
	var r := HANGAR_RECT
	var xa := r.position.x
	var za := r.position.y
	var xb := r.end.x
	var zb := r.end.y
	_room(xa, za, xb, zb, 10.0, "w", 26.0, 7.5, Color(0.62, 0.66, 0.7), Color(0.32, 0.36, 0.42), Color(0.5, 0.5, 0.5))
	# Apron in front, a door frame and the name
	_deco(Vector3(16, 0.04, 30), Vector3(xa - 8.0, 0.02, (za + zb) * 0.5), Color(0.55, 0.55, 0.52))
	_deco(Vector3(0.6, 0.6, 30), Vector3(xa - 0.3, 7.8, (za + zb) * 0.5), Color(0.95, 0.75, 0.15))
	_sign("PRIVATE HANGAR", Vector3(xa - 0.35, 8.9, (za + zb) * 0.5), -PI / 2, 110, Color(1, 0.95, 0.8), 0.02)
	# Inside: yellow bay lines, an office desk with a terminal, toolboxes, lights
	for k in 3:
		_deco(Vector3(22, 0.07, 0.25), Vector3(xa + 12.0, 0.04, za + 7.5 + k * 7.5), Color(0.95, 0.8, 0.15))
	_solid(Vector3(3.0, 1.0, 1.2), Vector3(xb - 3.0, 0.5, za + 3.0), Color(0.35, 0.3, 0.28))
	_deco(Vector3(0.8, 0.6, 0.1), Vector3(xb - 3.0, 1.35, za + 2.75), Color(0.3, 0.8, 1.0), true)
	for k in 3:
		_solid(Vector3(1.0, 1.2, 0.6), Vector3(xb - 1.0, 0.6, zb - 4.0 - k * 1.3), Color(0.8, 0.15, 0.12))
	for k in 2:
		_lamp_inside(Vector3(xa + 8.0 + k * 10.0, 8.5, (za + zb) * 0.5), 1.4, Color(1, 0.97, 0.9), 18.0)


# ---------------------------------------------------------------- properties

## A house convicts can buy: walk in through the front door (on the street
## side), stash on the table. Shack, loft and villa look different.
func _property(x0: float, z0: float, w: float, i: int) -> void:
	var spec: Array = PROPERTIES[i]
	var looks := [
		[Color(0.55, 0.42, 0.33), Color(0.45, 0.3, 0.22), Color(0.4, 0.33, 0.27)],     # rusty shack
		[Color(0.66, 0.32, 0.25), Color(0.18, 0.18, 0.2), Color(0.5, 0.36, 0.25)],     # brick loft
		[Color(0.95, 0.94, 0.9), Color(0.75, 0.42, 0.3), Color(0.85, 0.82, 0.76)],     # white villa
	]
	var wall: Color = looks[i][0]
	var roof: Color = looks[i][1]
	var floor_c: Color = looks[i][2]
	var xa := x0 + 6.0
	var xb := x0 + 22.0
	var za := z0 + 3.0
	var zb := z0 + 15.0
	var h := 4.0 if i < 2 else 4.6
	# Yard first
	_deco(Vector3(w - 2.0, 0.07, w - 2.0), Vector3(x0 + w * 0.5, 0.035, z0 + w * 0.5), Color(0.38, 0.6, 0.32) if i == 2 else Color(0.5, 0.48, 0.4))
	_room(xa, za, xb, zb, h, "n", 2.2, 2.8, wall, roof, floor_c)
	var door := Vector3((xa + xb) * 0.5, 0, za)
	# Furniture: sofa, table with the stash, a TV, a rug, a lamp
	var mid := (xa + xb) * 0.5
	_deco(Vector3(6, 0.03, 4), Vector3(mid, 0.075, za + 7.0), [Color(0.6, 0.2, 0.2), Color(0.25, 0.3, 0.5), Color(0.75, 0.65, 0.4)][i])
	_solid(Vector3(4.0, 0.8, 1.2), Vector3(mid, 0.4, zb - 1.0), Color(0.3, 0.32, 0.38))
	_deco(Vector3(4.0, 0.7, 0.3), Vector3(mid, 1.15, zb - 0.45), Color(0.3, 0.32, 0.38))
	_solid(Vector3(2.4, 0.6, 1.2), Vector3(mid, 0.3, za + 7.5), Color(0.4, 0.28, 0.18))
	for k in 3:
		_deco(Vector3(0.35, 0.2, 0.25), Vector3(mid - 0.6 + k * 0.6, 0.7, za + 7.5), [Color(0.3, 0.7, 0.3), Color(0.9, 0.9, 0.95), Color(0.85, 0.3, 0.6)][k])
	_deco(Vector3(2.4, 1.4, 0.15), Vector3(xa + 0.4, 1.6, za + 7.5), Color(0.08, 0.08, 0.1), false, PI / 2)
	_deco(Vector3(0.05, 1.2, 2.2), Vector3(xa + 0.5, 1.6, za + 7.5), Color(0.3, 0.5, 0.9), true)
	if i == 0:
		_deco(Vector3(1.0, 0.6, 2.0), Vector3(xb - 1.2, 0.3, za + 2.0), Color(0.45, 0.45, 0.4))   # old mattress
		for k in 4:
			_solid(Vector3(0.6, 0.9, 0.6), Vector3(x0 + 3.0 + k * 1.8, 0.45, z0 + 20.0), Color(0.35, 0.38, 0.3))   # junk drums
	elif i == 1:
		_deco(Vector3(0.12, 3.0, 9.0), Vector3(xb - 0.25, 2.0, za + 6.0), Color(0.75, 0.85, 0.95), true)   # tall window glow
		_solid(Vector3(2.0, 1.0, 0.7), Vector3(xb - 2.0, 0.5, za + 2.0), Color(0.15, 0.15, 0.17))     # bar
	else:
		_deco(Vector3(10, 0.1, 6), Vector3(x0 + w * 0.5, 0.06, z0 + 21.5), Color(0.25, 0.65, 0.9))      # pool
		_deco(Vector3(10.6, 0.12, 0.3), Vector3(x0 + w * 0.5, 0.07, z0 + 18.35), Color(0.9, 0.9, 0.88))
		_solid(Vector3(2.0, 0.5, 1.0), Vector3(xb - 2.0, 0.25, za + 3.0), Color(0.95, 0.95, 0.95))      # white sofa
		_tree(Vector3(x0 + 3.0, 0, z0 + 21.0))
		_tree(Vector3(x0 + 25.0, 0, z0 + 21.0))
	_lamp_inside(Vector3(mid, h - 0.6, za + 6.0), 1.3, Color(1, 0.85, 0.65) if i < 2 else Color(1, 0.95, 0.9))
	_deco(Vector3(0.6, 0.1, 0.6), Vector3(mid, h - 0.05, za + 6.0), Color(1, 0.95, 0.8), true)
	# Name over the door, and a sign that says who owns it (estate.gd fills it in)
	_sign(spec[0], door + Vector3(0, h - 0.6, -0.25), PI, 80, Color(1, 0.95, 0.85), 0.012)
	var tag := _sign("FOR SALE\n$%d" % spec[2], door + Vector3(-3.0, 1.6, -1.2), PI, 64, Color(0.55, 1.0, 0.55), 0.01)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_deco(Vector3(0.1, 1.3, 0.1), door + Vector3(-3.0, 0.65, -1.2), Color(0.5, 0.4, 0.3))
	properties[i] = ({"name": spec[0], "price": spec[2], "rect": Rect2(xa + 0.3, za + 0.3, xb - xa - 0.6, zb - za - 0.6),
		"door": door, "sign": tag})


# ---------------------------------------------------------------- the interrogation rooms

## Three bare rooms side by side, far off the map. A booked convict sits in
## room (slot % 3); the cop who brought them in can come and lean on them.
func _jail() -> void:
	for i in 3:
		var c := jail_room(i)
		_solid(Vector3(10, 1, 10), c + Vector3(0, -0.5, 0), Color(0.3, 0.3, 0.32))
		_room(c.x - 4.5, c.z - 4.5, c.x + 4.5, c.z + 4.5, 3.6, "", 0.0, 0.0, Color(0.6, 0.62, 0.6), Color(0.2, 0.2, 0.22), Color(0.4, 0.4, 0.42))
		# Table, two chairs, the "mirror", a speaker and the exit door
		_solid(Vector3(1.6, 0.8, 1.0), c + Vector3(-2.6, 0.4, 0), Color(0.35, 0.33, 0.3))
		_deco(Vector3(0.6, 0.06, 0.4), c + Vector3(-2.6, 0.83, 0.1), Color(0.92, 0.92, 0.9))
		_deco(Vector3(0.5, 0.5, 0.5), c + Vector3(0, 0.25, -2.0), Color(0.25, 0.25, 0.27))
		_deco(Vector3(5.0, 1.6, 0.08), c + Vector3(0, 1.9, -4.25), Color(0.12, 0.14, 0.18))
		_solid(Vector3(0.7, 1.0, 0.6), c + Vector3(3.6, 0.5, -3.6), Color(0.1, 0.1, 0.12))
		_deco(Vector3(0.5, 0.5, 0.05), c + Vector3(3.6, 0.6, -3.28), Color(0.3, 0.3, 0.32))
		_deco(Vector3(1.3, 2.3, 0.08), c + Vector3(0, 1.15, 4.25), Color(0.4, 0.42, 0.45))
		_sign("EXIT", c + Vector3(0, 2.6, 4.2), PI, 60, Color(0.4, 1.0, 0.5), 0.01)
		_sign("CUBEBURG POLICE  ·  INTERROGATION %d" % (i + 1), c + Vector3(0, 3.0, -4.2), 0.0, 48, Color(0.9, 0.9, 0.85), 0.01)
		_lamp_inside(c + Vector3(0, 3.1, 0), 1.0, Color(0.95, 1.0, 0.9), 8.0)
		_deco(Vector3(1.2, 0.08, 0.3), c + Vector3(0, 3.35, 0), Color(0.95, 1.0, 0.9), true)


func jail_room(i: int) -> Vector3:
	return JAIL + Vector3(i * 14.0, 0, 0)


## Where the prisoner sits (facing the cop) and where the cop stands.
func jail_seat(i: int) -> Vector3:
	return jail_room(i) + Vector3(0, 0.1, -1.2)


func jail_cop(i: int) -> Vector3:
	return jail_room(i) + Vector3(0, 0.1, 1.6)
