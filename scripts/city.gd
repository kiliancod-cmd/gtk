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
const REALTY_BLOCK := Vector2i(5, 7)         # Cubeburg Realty: the three hideouts are sold here
const BANK_BLOCK := Vector2i(6, 5)           # Cubeburg Savings Bank (the vault heist)
const STASH := Rect2(118.0, -44.0, 30.0, 36.0)   # the dealers' stash: a guarded yard north of the city (x, z)
const DEALER_CORNERS := [Vector2i(10, 3), Vector2i(2, 9), Vector2i(7, 11)]   # street drug dealers (near these crossings)
const CLINIC := Vector2i(12, 12)             # sidewalk corner where the clinic patches you up
const LOBBY := Vector3(-460.0, 0, 60.0)      # the waiting room
const AVENUES := ["Harbor", "Elm", "Oak", "Pine", "Maple", "Cedar", "Center", "Birch", "Willow", "Ash", "Spruce", "Walnut", "Bay"]
const JAIL := Vector3(-460.0, 0, 170.0)     # interrogation rooms, one per convict slot
const AIR_FENCE_X := CITY + 15.0             # the airfield's fence on the city side ...
const AIR_GATE_Z := 280.0                    # ... with its main entrance off this street
const HANGAR_RECT := Rect2(CITY + 107.0, 290.0, 26.0, 30.0)   # the private hangar (x, z), open to the west
const PLANE_SHOP := Rect2(CITY + 25.0, 292.0, 22.0, 14.0)      # Cubeburg Aviation (x, z), door on the north side
const CHOP := Rect2(328.0, -42.0, 24.0, 16.0)       # Rusty's Auto: the sketchy garage north of the city (x, z)
const CHOP_ZONE := Rect2(329.0, -41.0, 22.0, 33.0)  # inside it and the yard in front: stolen cars are bought here
const PROPERTIES := [
	["The Shack", Vector2i(10, 9), 4000],
	["Downtown Loft", Vector2i(5, 4), 15000],
	["Hillside Villa", Vector2i(0, 10), 45000],
]
const COUNTRY_Z := -430.0          # Cubeburg Hills runs from the city's north wall up to here
const COUNTRY_GATES := [200.0, 440.0]   # where the country road goes through the north wall (x)
const FARM := Vector3(150.0, 0, -250.0)       # Miller's Farm (the barn)
const WINDMILL := Vector3(345.0, 0, -205.0)
const POND := Vector3(255.0, 0, -205.0)
const RANCH := Vector3(-120.0, 0, -296.0)     # Hilltop Ranch (a hypercar in the drive)
const COUNTRY_SPOTS := [["Miller's Farm", FARM, 85.0], ["the old windmill", WINDMILL, 15.0], ["Duck Pond", POND, 22.0], ["Hilltop Ranch", RANCH, 30.0]]
const TRACKS := [[Vector3(112.0, 0, -140.0), Vector3(142.0, 0, -224.0)], [Vector3(-36.0, 0, -296.0), Vector3(-104.0, 0, -292.0)]]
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
	["Gas & Go", Vector2i(300, 900)], ["Quick Cash Loans", Vector2i(2000, 5000)],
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
var chop_guy: Array = []      # [position, yaw] of the man at Rusty's
var stash_spot := Vector3.ZERO  # the crates of product in the dealers' stash
var stash_posts: Array = []   # [position, yaw] of its armed guards
var stash_crates: Node3D      # (hidden while it's been cleaned out)
var cop_spots: Array = []     # [position, yaw] of the cruisers at the station
var dealer_spots: Array = []  # [position, yaw, sports, style, price] of the cars for sale
var booking := Rect2()        # the station's booking bay (x, z)
var properties: Array = []    # {name, price, rect (inside), door, sign}
var soldier_posts: Array = [] # [position, yaw] of the guards at the air base gate
var station_door := Vector3.ZERO
var quartermaster := Vector3.ZERO     # the police shop's window at the station
var motor_pool: Array = []            # [position, yaw]: where bought police vehicles wait
var helipad := Vector3.ZERO           # on the station roof
var plane_shop_spots: Array = []   # where a plane you buy is parked, nose to the runway
var dealer_posts: Array = []       # [position, yaw] of the street drug dealers
var landmarks: Array = []          # {kind, pos, name}: what the maps show
var seats: Array = []              # {p, yaw, h, lie}: benches, chairs, sofas and beds you can use
var _seat_grid := {}               # the same seats, by 16 m square
var country_road := PackedVector3Array()   # the winding country road's centre line
var ranch_car: Array = []          # [position, yaw] of the hypercar at Hilltop Ranch
var _hills: Array = []             # [centre, radius]
var _road_cells := {}              # 4 m squares near the country road
var _rotor: Node3D                 # the windmill's sails


func generate(seed_value: int) -> void:
	rng.seed = seed_value
	properties.resize(PROPERTIES.size())
	VB.defer_mesh = true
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
	_plane_shop()
	_chop_shop()
	_dealer_stash()
	_jail()
	_dealer_posts()
	_country()
	_mesh_buildings()
	_landmarks()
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
	# (the north wall has two gaps where the country road comes through)
	var edges: Array = [WEST]
	for gx in COUNTRY_GATES:
		edges.append(gx - 8.0)
		edges.append(gx + 8.0)
	edges.append(x1)
	for k in range(0, edges.size(), 2):
		_solid(Vector3(edges[k + 1] - edges[k], 2, 1), Vector3((edges[k] + edges[k + 1]) * 0.5, 1, -50), c)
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
	var realty := Vector2i(bx, bz) == REALTY_BLOCK
	var bank := Vector2i(bx, bz) == BANK_BLOCK
	var keep := (bx == NB / 2 and bz == NB / 2) or gun_shop or realty or bank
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
		if (gun_shop or realty or bank) and north and not shop_done:
			shop_done = true
			_shop(b, Vector2i(int(b.size_m.x), int(b.size_m.z)), gun_shop, realty, bank)
		elif not shop_done and north and b.size_m.y >= 6 and rng.randf() < 0.5:
			shop_done = true
			_shop(b, Vector2i(int(b.size_m.x), int(b.size_m.z)))
		elif district == "residential":
			_front_door(b, north)


## Every building's mesh at once: worked out on all the CPU cores (each
## building on its own), then handed to the renderer and physics here.
func _mesh_buildings() -> void:
	var task := WorkerThreadPool.add_group_task(func(i: int): buildings[i].prepare_meshes(), buildings.size(), -1, true, "mesh buildings")
	WorkerThreadPool.wait_for_group_task_completion(task)
	for b in buildings:
		b.apply_meshes()
	VB.defer_mesh = false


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


func _shop(b: Node3D, sxz: Vector2i, guns := false, realty := false, bank := false) -> void:
	var info: Array = ["Cubeburg Arms", Vector2i.ZERO] if guns else (["Cubeburg Realty", Vector2i.ZERO] if realty else SHOPS[_shop_i % SHOPS.size()])
	if bank:
		info = ["Cubeburg Savings Bank", Vector2i.ZERO]
	if not guns and not realty and not bank:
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
	if realty:
		awning = Color(0.1, 0.4, 0.3)
		lbl.modulate = Color(0.6, 1.0, 0.75)
		var sub := _sign("HOMES  ·  HIDEOUTS  ·  NO QUESTIONS ASKED", b.position + Vector3(mid, 3.6, -0.12), PI, 40, Color(1, 1, 0.9), 0.01)
		sub.outline_size = 8
	if bank:
		awning = Color(0.1, 0.22, 0.18)
		lbl.modulate = Color(1.0, 0.85, 0.35)
		var bsub := _sign("SAVINGS  ·  LOANS  ·  SAFE DEPOSIT", b.position + Vector3(mid, 3.6, -0.12), PI, 40, Color(1, 0.95, 0.8), 0.01)
		bsub.outline_size = 8
		for s in [-1.0, 1.0]:
			_deco(Vector3(0.6, 4.2, 0.6), b.position + Vector3(mid + s * 4.2, 2.1, -0.35), Color(0.9, 0.88, 0.82))
	_deco(Vector3(7, 0.3, 1.4), b.position + Vector3(mid, 4.0, -0.7), awning)
	var s := Store.new()
	s.store_name = info[0]
	s.payout = info[1]
	s.guns = guns
	s.realty = realty
	s.bank = bank
	s.w = (rx1 - rx0 + 1) * 0.5
	s.d = rz1 * 0.5
	s.position = b.position + Vector3((rx0 + rx1 + 1) * 0.25, 0, (1 + rz1 + 1) * 0.25)
	add_child(s)
	landmarks.append({"kind": "bank" if bank else ("guns" if guns else ("realty" if realty else "shop")), "pos": b.position + Vector3(mid, 0, 0), "name": info[0] + (" (vault heist)" if bank else "")})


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
	# Benches beside the paths, facing them
	for s in [Vector3(-2.2, 0, 4), Vector3(2.2, 0, -4), Vector3(4, 0, 2.2), Vector3(-4, 0, -2.2)]:
		var to_path := Vector3(0, 0, -signf(s.z)) if absf(s.x) > absf(s.z) else Vector3(-signf(s.x), 0, 0)
		_bench(center + s, _facing(to_path))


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
		_bench(center + q * Vector3(5.5, 0, 0) + Vector3(0, 0, q.z * 7.0), _facing(Vector3(0, 0, -q.z)))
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


## The yaw for a bench (or chair) whose sitter looks along dir.
static func _facing(dir: Vector3) -> float:
	return atan2(-dir.x, -dir.z)


## A bench facing yaw (yaw 0: you sit looking towards -z; the back is on +z).
func _bench(p: Vector3, yaw: float) -> void:
	var wood := Color(0.55, 0.38, 0.22)
	for s in [-0.45, 0.45]:
		_seat(p + Vector3(s, 0, 0).rotated(Vector3.UP, yaw), yaw, 0.5)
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
				_bench(p, _facing(out))     # looking out at the street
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
	lamps.append({"p": p, "head": p + out * 1.5 + Vector3(0, 5.5, 0), "parts": parts, "shape": cs, "down": false, "lean": 0.0, "target": 0.0, "axis": Vector3.RIGHT,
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


## An explosion (tank shell, rocket, missile) knocks over every lamp post
## close by, flung away from the blast. Every computer runs its own copy of
## the explosion, so nothing is sent.
func blast_lamps(pos: Vector3, radius: float) -> void:
	var reach := radius + 1.5
	for i in lamps.size():
		var L: Dictionary = lamps[i]
		if L.down:
			continue
		var p: Vector3 = L.p
		var d := Vector2(p.x - pos.x, p.z - pos.z)
		if d.length() < reach and pos.y < p.y + 7.0 and pos.y > p.y - 2.0:
			var away := Vector3(d.x, 0, d.y)
			if away.length() < 0.1:
				away = Vector3.RIGHT
			L.last = -10.0
			hit_lamp(i, away.normalized() * 16.0, false)


func _process(delta: float) -> void:
	if _rotor:
		_rotor.rotation.z += delta * 0.5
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
	# The quartermaster's window, west of the door
	quartermaster = Vector3(x0 + 8.0, 0, z0 + 14.2)
	_deco(Vector3(2.4, 1.4, 0.1), Vector3(x0 + 8.0, 1.6, z0 + 13.1), Color(0.55, 0.75, 0.9), true)
	_deco(Vector3(2.8, 0.12, 0.6), Vector3(x0 + 8.0, 1.0, z0 + 13.35), Color(0.35, 0.37, 0.42))
	_deco(Vector3(2.8, 0.4, 0.12), Vector3(x0 + 8.0, 2.6, z0 + 13.15), blue)
	var ql := Label3D.new()
	ql.text = "QUARTERMASTER"
	ql.font_size = 64
	ql.pixel_size = 0.008
	ql.outline_size = 8
	ql.modulate = Color(0.95, 0.97, 1.0)
	ql.position = Vector3(x0 + 8.0, 2.6, z0 + 13.23)
	add_child(ql)
	motor_pool = [Vector3(x0 + 10.0, 0.3, z0 + 26.0), PI / 2]
	# A helipad on the roof
	helipad = Vector3(x0 + 14.0, 9.05, z0 + 7.5)
	_deco(Vector3(8.0, 0.06, 8.0), helipad + Vector3(0, -0.02, 0), Color(0.22, 0.23, 0.26))
	_deco(Vector3(0.5, 0.07, 3.2), helipad + Vector3(-0.8, 0.0, 0), Color(0.95, 0.85, 0.15))
	_deco(Vector3(0.5, 0.07, 3.2), helipad + Vector3(0.8, 0.0, 0), Color(0.95, 0.85, 0.15))
	_deco(Vector3(1.6, 0.07, 0.5), helipad, Color(0.95, 0.85, 0.15))
	for k in 4:
		_deco(Vector3(0.3, 0.2, 0.3), helipad + Vector3(3.6 if k < 2 else -3.6, 0.1, 3.6 if k % 2 == 0 else -3.6), Color(1.0, 0.75, 0.2), true)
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
		[Vector3(x0 + 28.0, 0.3, z0 + 21.5), PI, true, 2, 48000],      # the hypercar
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
	if p.z < -50.0:
		for s in COUNTRY_SPOTS:
			if Vector2(p.x - s[1].x, p.z - s[1].z).length() < s[2] + 15.0:
				return s[0]
		return "Cubeburg Hills"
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


func in_chop(p: Vector3) -> bool:
	return CHOP_ZONE.has_point(Vector2(p.x, p.z)) and p.y < 4.0


func in_plane_shop(p: Vector3) -> bool:
	return PLANE_SHOP.grow(-0.3).has_point(Vector2(p.x, p.z)) and p.y < 4.0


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
	o.distance_fade_enabled = true
	o.distance_fade_begin = 50.0
	o.distance_fade_length = 10.0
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


# ---------------------------------------------------------------- the countryside

## Cubeburg Hills, north of the city: one winding country road that leaves
## the city on Maple Ave, loops through farmland, woods and hills, and comes
## back in on Willow Ave. Along it: Miller's Farm (barn, silo, fields, cows),
## an old windmill, a duck pond, and Hilltop Ranch, where a rich man keeps a
## hypercar in the drive.
func _country() -> void:
	var z1 := COUNTRY_Z
	var x0 := WEST
	var x1 := CITY + 200.0
	var depth := -50.0 - z1
	var cz := (z1 - 50.0) * 0.5
	var cx := (x0 + x1) * 0.5
	# Ground, grass, and a wall round the edge (mostly hidden behind hills)
	_solid(Vector3(x1 - x0, 1, depth), Vector3(cx, -0.5, cz), Color(0.2, 0.2, 0.22))
	_deco(Vector3(x1 - x0, 0.02, depth), Vector3(cx, 0.01, cz), Color(0.38, 0.58, 0.3))
	var c := Color(0.6, 0.6, 0.58)
	_solid(Vector3(x1 - x0, 2, 1), Vector3(cx, 1, z1), c)
	_solid(Vector3(1, 2, depth), Vector3(x0, 1, cz), c)
	_solid(Vector3(1, 2, depth), Vector3(x1, 1, cz), c)
	for k in 26:
		var s := Vector3(rng.randf_range(30, 90), 0.02, rng.randf_range(30, 90))
		_deco(s, Vector3(rng.randf_range(x0 + 40, x1 - 40), 0.012, rng.randf_range(z1 + 40, -90)), Color(0.34, 0.54 + rng.randf() * 0.06, 0.27))
	_country_road()
	_farm(FARM)
	_windmill(WINDMILL)
	_pond(POND)
	_ranch(RANCH)
	# Hills all round the edge, and a few inside
	var hills: Array = []
	var x := x0 + 20.0
	while x < x1:
		hills.append([Vector3(x + rng.randf_range(-10, 10), 0, z1 + rng.randf_range(5, 20)), rng.randf_range(32, 48)])
		x += rng.randf_range(55, 75)
	var z := -110.0
	while z > z1 + 30.0:
		hills.append([Vector3(x0 + rng.randf_range(10, 25), 0, z), rng.randf_range(28, 42)])
		hills.append([Vector3(x1 - rng.randf_range(10, 25), 0, z), rng.randf_range(28, 42)])
		z -= rng.randf_range(55, 75)
	hills.append([Vector3(510, 0, -265), 30.0])
	hills.append([Vector3(420, 0, -250), 30.0])
	hills.append([Vector3(-120, 0, -170), 30.0])
	for h in hills:
		if _road_dist(h[0]) > h[1] + 9.0 and not _near_country_spot(h[0], h[1] + 6.0):
			_hill(h[0], h[1])
	# Woods
	var trees := 0
	var tries := 0
	while trees < 230 and tries < 3000:
		tries += 1
		var p := Vector3(rng.randf_range(x0 + 15, x1 - 15), 0, rng.randf_range(z1 + 15, -62))
		if _near_road(p) or _near_country_spot(p, 6.0) or _on_hill(p):
			continue
		# clumps: mostly near another tree
		_tree(p)
		trees += 1
		for k in rng.randi_range(0, 4):
			var q := p + Vector3(rng.randf_range(-9, 9), 0, rng.randf_range(-9, 9))
			if not _near_road(q) and not _near_country_spot(q, 6.0) and not _on_hill(q):
				_tree(q)
				trees += 1
	# Welcome signs at both ends
	for gx in COUNTRY_GATES:
		var at := Vector3(gx + 9.0, 0, -58.0)
		_solid(Vector3(0.3, 2.6, 0.3), at + Vector3(-2.2, 1.3, 0), Color(0.4, 0.3, 0.2))
		_solid(Vector3(0.3, 2.6, 0.3), at + Vector3(2.2, 1.3, 0), Color(0.4, 0.3, 0.2))
		_deco(Vector3(5.6, 1.6, 0.15), at + Vector3(0, 2.6, 0), Color(0.2, 0.38, 0.22))
		_sign("CUBEBURG HILLS", at + Vector3(0, 2.75, 0.09), 0.0, 70, Color(1, 0.95, 0.8), 0.012)
		_sign("drive carefully", at + Vector3(0, 2.2, 0.09), 0.0, 40, Color(0.9, 0.9, 0.85), 0.012)


## The road's centre line: a smooth curve through these points (x, z).
const COUNTRY_PATH := [Vector2(200, -6), Vector2(200, -60), Vector2(182, -104), Vector2(132, -134), Vector2(70, -146),
	Vector2(14, -170), Vector2(-24, -214), Vector2(-40, -268), Vector2(-16, -324), Vector2(44, -360), Vector2(124, -374),
	Vector2(200, -352), Vector2(254, -306), Vector2(310, -286), Vector2(370, -310), Vector2(420, -354), Vector2(490, -374),
	Vector2(560, -350), Vector2(606, -300), Vector2(612, -236), Vector2(576, -186), Vector2(510, -160), Vector2(462, -130),
	Vector2(440, -90), Vector2(440, -50), Vector2(440, -6)]


func _country_road() -> void:
	var pts: Array = COUNTRY_PATH
	country_road = PackedVector3Array()
	for i in pts.size() - 1:
		var p0: Vector2 = pts[maxi(i - 1, 0)]
		var p1: Vector2 = pts[i]
		var p2: Vector2 = pts[i + 1]
		var p3: Vector2 = pts[mini(i + 2, pts.size() - 1)]
		var n := maxi(2, ceili(p1.distance_to(p2) / 2.5))
		for k in n:
			var t := float(k) / n
			var t2 := t * t
			var t3 := t2 * t
			var q := 0.5 * ((2.0 * p1) + (p2 - p0) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (3.0 * p1 - p0 - 3.0 * p2 + p3) * t3)
			country_road.append(Vector3(q.x, 0, q.y))
	var last: Vector2 = pts[pts.size() - 1]
	country_road.append(Vector3(last.x, 0, last.y))
	var asphalt := Color(0.25, 0.25, 0.27)
	var gravel := Color(0.48, 0.44, 0.37)
	var white := Color(0.9, 0.9, 0.88)
	var yellow := Color(0.95, 0.8, 0.2)
	var along := 0.0
	var next_post := 10.0
	for i in country_road.size() - 1:
		var a := country_road[i]
		var b := country_road[i + 1]
		var d := b - a
		var len := d.length()
		var yaw := atan2(d.x, d.z)
		var mid := (a + b) * 0.5
		var side := Vector3(d.z, 0, -d.x) / len
		_deco(Vector3(13.0, 0.03, len + 0.8), mid + Vector3(0, 0.02, 0), gravel, false, yaw)
		_deco(Vector3(10.0, 0.03, len + 0.6), mid + Vector3(0, 0.035, 0), asphalt, false, yaw)
		for s in [-1.0, 1.0]:
			_deco(Vector3(0.2, 0.02, len + 0.3), mid + side * s * 4.6 + Vector3(0, 0.055, 0), white, false, yaw)
		# Dashed yellow line down the middle
		if int(along / 3.0) % 2 == 0:
			_deco(Vector3(0.22, 0.02, len), mid + Vector3(0, 0.056, 0), yellow, false, yaw)
		# Little white posts with orange reflectors along both sides
		if along >= next_post and a.z < -64.0:
			next_post += 22.0
			for s in [-1.0, 1.0]:
				var pp: Vector3 = a + side * s * 7.2
				_deco(Vector3(0.16, 0.9, 0.16), pp + Vector3(0, 0.45, 0), Color(0.92, 0.92, 0.9))
				_deco(Vector3(0.17, 0.12, 0.17), pp + Vector3(0, 0.78, 0), Color(1.0, 0.55, 0.1), true)
		along += len
	for p in country_road:
		_stamp_road(p)
	# Gravel tracks to the farm and the ranch
	for t in TRACKS:
		var a: Vector3 = t[0]
		var b: Vector3 = t[1]
		var d := b - a
		_deco(Vector3(6.0, 0.03, d.length()), (a + b) * 0.5 + Vector3(0, 0.03, 0), Color(0.5, 0.45, 0.36), false, atan2(d.x, d.z))
		var n := ceili(d.length() / 3.0)
		for k in n + 1:
			_stamp_road(a + d * (float(k) / n))


## Marks the 4 m squares within about 10 m of the road (no trees there).
func _stamp_road(p: Vector3) -> void:
	var cx := floori(p.x / 4.0)
	var cz := floori(p.z / 4.0)
	for dx in range(-3, 4):
		for dz in range(-3, 4):
			var c := Vector2((cx + dx + 0.5) * 4.0, (cz + dz + 0.5) * 4.0)
			if c.distance_to(Vector2(p.x, p.z)) < 10.5:
				_road_cells[Vector2i(cx + dx, cz + dz)] = true


func _near_road(p: Vector3) -> bool:
	return _road_cells.has(Vector2i(floori(p.x / 4.0), floori(p.z / 4.0)))


## How far p is from the country road's centre line (flat).
func _road_dist(p: Vector3) -> float:
	var best := INF
	var q := Vector2(p.x, p.z)
	for i in range(0, country_road.size() - 1):
		var a := Vector2(country_road[i].x, country_road[i].z)
		var b := Vector2(country_road[i + 1].x, country_road[i + 1].z)
		best = minf(best, Geometry2D.get_closest_point_to_segment(q, a, b).distance_to(q))
	# and the farm and ranch tracks
	for t in TRACKS:
		var a2 := Vector2(t[0].x, t[0].z)
		var b2 := Vector2(t[1].x, t[1].z)
		best = minf(best, Geometry2D.get_closest_point_to_segment(q, a2, b2).distance_to(q) + 3.0)
	return best


func _near_country_spot(p: Vector3, margin: float) -> bool:
	for s in COUNTRY_SPOTS:
		if Vector2(p.x - s[1].x, p.z - s[1].z).length() < s[2] + margin:
			return true
	return false


func _on_hill(p: Vector3) -> bool:
	for h in _hills:
		if Vector2(p.x - h[0].x, p.z - h[0].z).length() < h[1] + 3.0:
			return true
	return false


## A blocky hill: grassy terraces, each smaller than the one below.
func _hill(at: Vector3, r: float) -> void:
	_hills.append([at, r])
	var steps := rng.randi_range(4, 7)
	var y := 0.0
	var off := Vector2.ZERO
	for k in steps:
		var f := 1.0 - float(k) / steps
		var h := rng.randf_range(1.6, 2.6)
		var sx := r * 2.0 * f * rng.randf_range(0.85, 1.0)
		var sz := r * 2.0 * f * rng.randf_range(0.7, 0.95)
		var g := Color(0.3, 0.5 + k * 0.025, 0.26).lerp(Color(0.5, 0.48, 0.4), 0.35 if k == steps - 1 and steps > 5 else 0.0)
		_solid(Vector3(sx, h, sz), at + Vector3(off.x, y + h * 0.5, off.y), g)
		y += h
		off += Vector2(rng.randf_range(-2.0, 2.0), rng.randf_range(-2.0, 2.0))
		if k == steps - 2 and rng.randf() < 0.5:
			_tree(at + Vector3(off.x, y, off.y), true)


## Miller's Farm: a red barn and a silo, the farmhouse, fields, a paddock with cows.
func _farm(f: Vector3) -> void:
	var red := Color(0.62, 0.16, 0.12)
	var white := Color(0.93, 0.91, 0.86)
	var roof := Color(0.3, 0.3, 0.33)
	# Barn, its big doors facing the yard (south)
	_solid(Vector3(14, 7, 20), f + Vector3(0, 3.5, 0), red)
	for k in 4:
		_deco(Vector3(15.0 - k * 4.0, 1.2, 21), f + Vector3(0, 7.6 + k * 1.2, 0), roof)
	_deco(Vector3(6.4, 5.8, 0.12), f + Vector3(0, 2.9, 10.04), white)
	_deco(Vector3(5.8, 5.4, 0.14), f + Vector3(0, 2.8, 10.06), red.darkened(0.25))
	_deco(Vector3(7.8, 0.3, 0.16), f + Vector3(0, 2.8, 10.1), white, false, 0.0)
	_deco(Vector3(2.4, 1.6, 0.12), f + Vector3(0, 7.8, 10.04), white)
	# Silo
	var s := f + Vector3(11.0, 0, -5.0)
	_solid(Vector3(4.6, 15, 4.6), s + Vector3(0, 7.5, 0), Color(0.75, 0.76, 0.78))
	_deco(Vector3(4.6, 15, 4.6), s + Vector3(0, 7.5, 0), Color(0.72, 0.73, 0.75), false, PI / 4)
	for k in 3:
		_deco(Vector3(4.7, 0.25, 4.7), s + Vector3(0, 3.0 + k * 4.5, 0), Color(0.55, 0.56, 0.58))
	_deco(Vector3(3.6, 1.0, 3.6), s + Vector3(0, 15.5, 0), Color(0.6, 0.62, 0.65), false, PI / 8)
	_deco(Vector3(2.0, 0.8, 2.0), s + Vector3(0, 16.4, 0), Color(0.6, 0.62, 0.65))
	# Farmhouse with a porch
	var h := f + Vector3(-27.0, 0, 6.0)
	_solid(Vector3(11, 5, 8), h + Vector3(0, 2.5, 0), white)
	for k in 3:
		_deco(Vector3(12.0 - k * 3.5, 1.0, 9.0), h + Vector3(0, 5.5 + k, 0), Color(0.55, 0.22, 0.18))
	_deco(Vector3(1.0, 2.6, 1.0), h + Vector3(3.0, 7.0, -1.5), Color(0.5, 0.35, 0.3))
	_deco(Vector3(1.3, 2.2, 0.1), h + Vector3(0, 1.1, 4.05), Color(0.35, 0.22, 0.15))
	for wx in [-3.5, 3.5]:
		_deco(Vector3(1.6, 1.4, 0.1), h + Vector3(wx, 2.6, 4.05), Color(0.25, 0.35, 0.5))
	_deco(Vector3(11, 0.3, 3.0), h + Vector3(0, 0.15, 5.5), Color(0.55, 0.42, 0.3))
	_deco(Vector3(11, 0.2, 3.2), h + Vector3(0, 3.0, 5.6), Color(0.55, 0.22, 0.18))
	for px in [-5.2, 5.2]:
		_deco(Vector3(0.2, 2.9, 0.2), h + Vector3(px, 1.45, 6.9), white)
	_bench(h + Vector3(-2.6, 0, 7.8), _facing(Vector3(0, 0, 1)))
	# Yard, hay bales, a water trough
	_deco(Vector3(48, 0.03, 18), f + Vector3(-10, 0.025, 19), Color(0.5, 0.45, 0.36))
	for k in 7:
		var b := f + Vector3(-12.0 + (k % 4) * 1.8, 0.8 + (k / 4) * 1.6, -14.0 + (k / 4) * 0.4)
		_solid(Vector3(1.6, 1.6, 1.6), b, Color(0.85, 0.74, 0.36))
	_solid(Vector3(3.0, 0.8, 1.0), f + Vector3(-16.0, 0.4, 14.0), Color(0.5, 0.5, 0.52))
	_deco(Vector3(2.7, 0.05, 0.7), f + Vector3(-16.0, 0.78, 14.0), Color(0.3, 0.45, 0.6))
	# Fields: rows of crops, wheat and dug soil
	var fields := [[Rect2(f.x + 22, f.z - 40, 50, 34), 0], [Rect2(f.x + 22, f.z + 2, 50, 26), 1],
		[Rect2(f.x - 70, f.z - 44, 36, 40), 2], [Rect2(f.x - 26, f.z - 48, 18, 30), 0]]
	for fl in fields:
		var r: Rect2 = fl[0]
		var kind: int = fl[1]
		var ctr := Vector3(r.get_center().x, 0, r.get_center().y)
		_deco(Vector3(r.size.x, 0.04, r.size.y), ctr + Vector3(0, 0.025, 0), Color(0.42, 0.3, 0.2))
		var rx := r.position.x + 1.5
		while rx < r.end.x - 1.0:
			match kind:
				0:
					_deco(Vector3(0.9, 0.45, r.size.y - 2.0), Vector3(rx, 0.24, ctr.z), Color(0.33, 0.55, 0.2))
				1:
					_deco(Vector3(1.4, 1.0, r.size.y - 2.0), Vector3(rx, 0.5, ctr.z), Color(0.86, 0.74, 0.34))
				_:
					_deco(Vector3(0.7, 0.12, r.size.y - 2.0), Vector3(rx, 0.08, ctr.z), Color(0.34, 0.24, 0.16))
			rx += 2.2 if kind != 1 else 1.6
	# Paddock with a fence and some cows
	var pad := Rect2(f.x - 70, f.z + 2, 34, 26)
	_fence(pad, Color(0.85, 0.82, 0.75))
	for k in 6:
		_cow(Vector3(pad.position.x + 5 + rng.randf() * (pad.size.x - 10), 0, pad.position.y + 5 + rng.randf() * (pad.size.y - 10)), rng.randf() * TAU)
	_sign("MILLER'S FARM", f + Vector3(0, 6.2, 10.2), 0.0, 80, Color(1, 0.97, 0.88), 0.014)


## A wooden fence round r (x, z) with a gap on the south side.
func _fence(r: Rect2, c: Color) -> void:
	var gap := 4.0
	var mx := r.get_center().x
	var runs := [[Vector2(r.position.x, r.position.y), Vector2(r.end.x, r.position.y)],
		[Vector2(r.position.x, r.position.y), Vector2(r.position.x, r.end.y)],
		[Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y)],
		[Vector2(r.position.x, r.end.y), Vector2(mx - gap / 2, r.end.y)],
		[Vector2(mx + gap / 2, r.end.y), Vector2(r.end.x, r.end.y)]]
	for run in runs:
		var a: Vector2 = run[0]
		var b: Vector2 = run[1]
		var d := b - a
		var len := d.length()
		var ctr := Vector3((a.x + b.x) * 0.5, 0, (a.y + b.y) * 0.5)
		var along_x := absf(d.x) > absf(d.y)
		_collider(Vector3(len if along_x else 0.3, 1.3, 0.3 if along_x else len), ctr + Vector3(0, 0.65, 0))
		for y in [0.55, 1.05]:
			_deco(Vector3(len if along_x else 0.1, 0.12, 0.1 if along_x else len), ctr + Vector3(0, y, 0), c)
		var n := maxi(1, int(len / 3.0))
		for k in n + 1:
			var p := a + d * (float(k) / n)
			_deco(Vector3(0.18, 1.3, 0.18), Vector3(p.x, 0.65, p.y), c.darkened(0.15))


func _cow(p: Vector3, yaw: float) -> void:
	var white := Color(0.95, 0.94, 0.9)
	var black := Color(0.1, 0.1, 0.1)
	var fwd := Vector3(sin(yaw), 0, cos(yaw))
	var side := Vector3(fwd.z, 0, -fwd.x)
	_collider(Vector3(1.2, 1.4, 1.2), p + Vector3(0, 0.7, 0))
	_deco(Vector3(1.0, 0.8, 2.0), p + Vector3(0, 1.1, 0), white, false, yaw)
	_deco(Vector3(1.02, 0.5, 0.7), p + fwd * 0.3 + Vector3(0, 1.2, 0) + side * 0.05, black, false, yaw)
	_deco(Vector3(0.6, 0.6, 0.7), p + fwd * 1.25 + Vector3(0, 1.35, 0), white, false, yaw)
	_deco(Vector3(0.5, 0.3, 0.2), p + fwd * 1.62 + Vector3(0, 1.2, 0), Color(0.9, 0.6, 0.6), false, yaw)
	for k in 4:
		var o := fwd * (0.7 if k < 2 else -0.7) + side * (0.35 if k % 2 == 0 else -0.35)
		_deco(Vector3(0.22, 0.75, 0.22), p + o + Vector3(0, 0.37, 0), white.darkened(0.1), false, yaw)


## The old windmill, its sails turning slowly.
func _windmill(w: Vector3) -> void:
	var stone := Color(0.78, 0.74, 0.66)
	for k in 5:
		var s := 7.0 - k * 0.9
		_solid(Vector3(s, 3.0, s), w + Vector3(0, 1.5 + k * 3.0, 0), stone if k % 2 == 0 else stone.darkened(0.06))
	_deco(Vector3(3.6, 2.4, 4.4), w + Vector3(0, 16.2, 0), Color(0.35, 0.25, 0.2))
	_deco(Vector3(2.4, 1.0, 3.4), w + Vector3(0, 17.8, 0), Color(0.35, 0.25, 0.2))
	_deco(Vector3(1.4, 2.2, 0.1), w + Vector3(0, 1.1, 3.56), Color(0.35, 0.22, 0.15))
	_rotor = Node3D.new()
	_rotor.position = w + Vector3(0, 16.2, 2.5)
	add_child(_rotor)
	var hub := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(0.9, 0.9, 0.6)
	hub.mesh = hm
	hub.material_override = Game.mat(Color(0.3, 0.22, 0.17))
	_rotor.add_child(hub)
	for k in 4:
		var arm := Node3D.new()
		arm.rotation.z = k * PI / 2
		_rotor.add_child(arm)
		var spar := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.3, 8.0, 0.2)
		spar.mesh = sm
		spar.position = Vector3(0, 4.2, 0)
		spar.material_override = Game.mat(Color(0.4, 0.3, 0.22))
		arm.add_child(spar)
		var sail := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(1.7, 6.0, 0.08)
		sail.mesh = cm
		sail.position = Vector3(1.0, 4.8, 0.05)
		sail.material_override = Game.mat(Color(0.93, 0.9, 0.84))
		arm.add_child(sail)


func _pond(p: Vector3) -> void:
	var water := Color(0.24, 0.42, 0.56)
	_deco(Vector3(30, 0.04, 18), p + Vector3(0, 0.03, 0), water)
	_deco(Vector3(20, 0.04, 26), p + Vector3(3, 0.03, 2), water)
	_deco(Vector3(34, 0.03, 22), p + Vector3(1, 0.022, 1), Color(0.52, 0.48, 0.36))
	for k in 18:
		var a := rng.randf() * TAU
		var q := p + Vector3(cos(a) * rng.randf_range(15, 17), 0, sin(a) * rng.randf_range(10, 13))
		_deco(Vector3(0.12, rng.randf_range(0.8, 1.5), 0.12), q + Vector3(0, 0.6, 0), Color(0.35, 0.45, 0.2))
	for k in 3:
		var d := p + Vector3(rng.randf_range(-8, 8), 0.12, rng.randf_range(-5, 5))
		_deco(Vector3(0.5, 0.3, 0.7), d, Color(0.95, 0.95, 0.9))
		_deco(Vector3(0.25, 0.25, 0.25), d + Vector3(0, 0.25, -0.3), Color(0.15, 0.4, 0.2))
	_bench(p + Vector3(0, 0, 14.0), _facing(Vector3(0, 0, -1)))


## Hilltop Ranch: a sleek white house with a pool, and a hypercar in the drive.
func _ranch(r: Vector3) -> void:
	var white := Color(0.95, 0.95, 0.94)
	_deco(Vector3(44, 0.03, 34), r + Vector3(0, 0.025, 0), Color(0.42, 0.62, 0.32))
	_solid(Vector3(18, 4.0, 11), r + Vector3(-4, 2.0, -6), white)
	_solid(Vector3(10, 3.4, 9), r + Vector3(4, 5.7, -7), white)
	_deco(Vector3(20, 0.3, 13), r + Vector3(-4, 4.15, -6), Color(0.25, 0.25, 0.27))
	_deco(Vector3(11, 0.3, 10), r + Vector3(4, 7.55, -7), Color(0.25, 0.25, 0.27))
	_deco(Vector3(14, 2.4, 0.1), r + Vector3(-5, 1.7, -0.45), Color(0.25, 0.4, 0.55))
	_deco(Vector3(8, 2.0, 0.1), r + Vector3(4, 5.6, -2.45), Color(0.25, 0.4, 0.55))
	# Pool and loungers
	_deco(Vector3(12, 0.06, 6), r + Vector3(-8, 0.04, 8), Color(0.85, 0.85, 0.82))
	_deco(Vector3(10.6, 0.07, 4.6), r + Vector3(-8, 0.045, 8), Color(0.25, 0.65, 0.85))
	for k in 2:
		_deco(Vector3(0.8, 0.35, 2.0), r + Vector3(-12.0 + k * 1.4, 0.2, 13.0), white)
	# Driveway, gate posts and the car's spot
	_deco(Vector3(14, 0.04, 9), r + Vector3(10, 0.035, 4), Color(0.55, 0.53, 0.5))
	for gz in [-1.0, 9.0]:
		_solid(Vector3(0.8, 2.2, 0.8), r + Vector3(19.5, 1.1, gz), Color(0.8, 0.78, 0.74))
	_sign("HILLTOP RANCH", r + Vector3(19.95, 2.5, 4.0), PI / 2, 60, Color(1, 0.92, 0.6), 0.012)
	ranch_car = [r + Vector3(9.0, 0.3, 4.0), -PI / 2]
	for k in 6:
		_tree(r + Vector3(-20.0 + k * 7.0, 0, -18.0))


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
	var board := _sign("Welcome. Planes for sale at Cubeburg Aviation,\non your right. Private hangar: bays for rent", Vector3(fx - 0.2, 1.6, AIR_GATE_Z + gap + 4.2), -PI / 2, 40, Color(0.2, 0.2, 0.25), 0.012)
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

## A house convicts can buy at Cubeburg Realty: walk in through the front
## door (on the street side); the stash menu works anywhere inside.
## The Shack, the Loft and the Villa each have their own layout.
func _property(x0: float, z0: float, w: float, i: int) -> void:
	var spec: Array = PROPERTIES[i]
	var r: Array = [_shack, _loft, _villa][i].call(x0, z0, w)
	var door: Vector3 = r[0]
	var rect: Rect2 = r[1]
	var h: float = r[2]
	# Name over the door, and a sign that says who owns it (estate.gd fills it in)
	_sign(spec[0], door + Vector3(0, h - 0.6, -0.25), PI, 80, Color(1, 0.95, 0.85), 0.012)
	var tag := _sign("FOR SALE\nCubeburg Realty", door + Vector3(-3.0, 1.6, -1.2), PI, 56, Color(0.55, 1.0, 0.55), 0.01)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_deco(Vector3(0.1, 1.3, 0.1), door + Vector3(-3.0, 0.65, -1.2), Color(0.5, 0.4, 0.3))
	# The garage: a painted bay at the kerb out front (estate.gd), with a sign
	var bay := Vector3(door.x + 6.0, 0, z0 - 1.1)
	for s in [-1.0, 1.0]:
		_deco(Vector3(5.6, 0.03, 0.12), bay + Vector3(0, 0.02, s * 1.25), Color(0.95, 0.95, 0.92))
		_deco(Vector3(0.12, 0.03, 2.5), bay + Vector3(s * 2.8, 0.02, 0), Color(0.95, 0.95, 0.92))
	_deco(Vector3(0.1, 2.2, 0.1), bay + Vector3(3.3, 1.1, 1.6), Color(0.3, 0.3, 0.32))
	_deco(Vector3(1.3, 0.6, 0.06), bay + Vector3(3.3, 2.0, 1.6), Color(0.15, 0.3, 0.6))
	_sign("GARAGE\nresidents only", bay + Vector3(3.3, 2.0, 1.56), PI, 34, Color(1, 1, 1), 0.01)
	properties[i] = ({"name": spec[0], "price": spec[2], "rect": rect, "door": door, "sign": tag,
		"gate": _locked_door(door, i)})


## A real front door: shut and locked for everyone; it only swings open for
## the owner (estate.gd opens it when they walk up). Hinged on its west edge.
func _locked_door(door: Vector3, i: int) -> Node3D:
	var size: Array = [[1.4, 2.4], [2.0, 2.9], [2.0, 2.8]][i]
	var w: float = size[0]
	var dh: float = size[1]
	var c: Color = [Color(0.42, 0.3, 0.2), Color(0.22, 0.24, 0.27), Color(0.55, 0.38, 0.22)][i]
	var hinge := Node3D.new()
	hinge.position = Vector3(door.x - w * 0.5, 0, door.z)
	add_child(hinge)
	var body := StaticBody3D.new()
	body.collision_layer = Game.L_WORLD
	body.collision_mask = 0
	body.position = Vector3(w * 0.5, dh * 0.5, 0)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(w, dh, 0.14)
	cs.shape = bs
	body.add_child(cs)
	hinge.add_child(body)
	Game.box(Vector3(w, dh, 0.12), Vector3.ZERO, c, body)
	# Panels, a handle and a lock on both sides
	for s in [-1.0, 1.0]:
		Game.box(Vector3(w * 0.7, dh * 0.3, 0.02), Vector3(0, dh * 0.2, s * 0.07), c.darkened(0.15), body)
		Game.box(Vector3(w * 0.7, dh * 0.3, 0.02), Vector3(0, -dh * 0.22, s * 0.07), c.darkened(0.15), body)
		Game.box(Vector3(0.16, 0.05, 0.05), Vector3(w * 0.36, -0.15, s * 0.09), Color(0.85, 0.75, 0.4), body)
		Game.box(Vector3(0.05, 0.08, 0.03), Vector3(w * 0.4, -0.02, s * 0.08), Color(0.2, 0.2, 0.2), body)
	hinge.set_meta("shape", cs)
	return hinge


# ---------------------------------------------------------------- seats

## Somewhere to sit or lie down. Sitting, p is the floor under your hips;
## lying down, it's the floor at your feet and your head points along +z
## turned by yaw. h is how high the seat (or mattress) is above p.
func _seat(p: Vector3, yaw: float, h: float, lie := false) -> void:
	var s := {"p": p, "yaw": yaw, "h": h, "lie": lie}
	seats.append(s)
	var k := Vector2i(floori(p.x / 16.0), floori(p.z / 16.0))
	if not _seat_grid.has(k):
		_seat_grid[k] = []
	_seat_grid[k].append(s)


## The nearest seat within reach of pos that nobody is using (empty if none).
func seat_near(pos: Vector3, reach := 1.5) -> Dictionary:
	var best := {}
	var bd := reach * reach
	var k0 := Vector2i(floori(pos.x / 16.0), floori(pos.z / 16.0))
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			for s in _seat_grid.get(k0 + Vector2i(dx, dz), []):
				var sp: Vector3 = s.p
				if absf(sp.y - pos.y) > 1.2:
					continue
				var d := Vector2(sp.x - pos.x, sp.z - pos.z).length_squared()
				if d < bd and not _seat_taken(sp):
					bd = d
					best = s
	return best


## The seat someone is using at pos (for showing other players sitting).
func seat_at(pos: Vector3) -> Dictionary:
	var k0 := Vector2i(floori(pos.x / 16.0), floori(pos.z / 16.0))
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			for s in _seat_grid.get(k0 + Vector2i(dx, dz), []):
				if (s.p as Vector3).distance_to(pos) < 0.3:
					return s
	return {}


func _seat_taken(sp: Vector3) -> bool:
	for id in Net.puppets:
		var pup = Net.puppets[id]
		if is_instance_valid(pup) and pup.resting and pup.global_position.distance_to(sp) < 0.4:
			return true
	return false


## A chair facing yaw (yaw 0: facing -z), with a back. You can sit on it.
func _chair(p: Vector3, yaw: float, c: Color, h := 0.48) -> void:
	var f := Vector3(0, 0, -1).rotated(Vector3.UP, yaw)
	var side := Vector3(1, 0, 0).rotated(Vector3.UP, yaw)
	_deco(Vector3(0.5, 0.07, 0.5), p + Vector3(0, h - 0.035, 0), c, false, yaw)
	_deco(Vector3(0.5, 0.55, 0.06), p - f * 0.22 + Vector3(0, h + 0.27, 0), c, false, yaw)
	for a in [-1.0, 1.0]:
		for b in [-1.0, 1.0]:
			_deco(Vector3(0.05, h - 0.07, 0.05), p + side * a * 0.2 + f * b * 0.2 + Vector3(0, (h - 0.07) * 0.5, 0), c.darkened(0.3))
	_seat(p, yaw, h)


## A sofa centred on p, its back away from where it faces (yaw 0: facing -z).
func _sofa(p: Vector3, len: float, yaw: float, c: Color) -> void:
	var f := Vector3(0, 0, -1).rotated(Vector3.UP, yaw)
	var side := Vector3(1, 0, 0).rotated(Vector3.UP, yaw)
	for k in int(len / 0.9):
		_seat(p + side * (-len * 0.5 + 0.5 + k * 0.9) - f * 0.08, yaw, 0.56)
	var turned := absf(sin(yaw)) > 0.5
	_solid(Vector3(0.9, 0.45, len) if turned else Vector3(len, 0.45, 0.9), p + Vector3(0, 0.22, 0), c)
	_deco(Vector3(len, 0.6, 0.25), p - f * 0.4 + Vector3(0, 0.7, 0), c.darkened(0.15), false, yaw)
	for s in [-1.0, 1.0]:
		_deco(Vector3(0.25, 0.3, 0.9), p + side * s * (len * 0.5 - 0.12) + Vector3(0, 0.6, 0), c.darkened(0.1), false, yaw)
	for k in int(len / 0.9):
		_deco(Vector3(0.75, 0.12, 0.7), p + side * (-len * 0.5 + 0.5 + k * 0.9) + f * 0.05 + Vector3(0, 0.5, 0), c.lightened(0.12), false, yaw)


## The stash on a table: little bags and pills in the drug colours, and scales.
func _stash(p: Vector3) -> void:
	var cs := [Color(0.3, 0.75, 0.3), Color(0.95, 0.95, 1.0), Color(0.6, 0.6, 0.65), Color(0.9, 0.3, 0.7)]
	for k in 4:
		_deco(Vector3(0.22, 0.1, 0.16), p + Vector3(-0.45 + k * 0.3, 0.05, (k % 2) * 0.12), cs[k])
	_deco(Vector3(0.3, 0.02, 0.2), p + Vector3(0.1, 0.01, -0.25), Color(0.85, 0.85, 0.8))
	_deco(Vector3(0.1, 0.08, 0.1), p + Vector3(0.1, 0.06, -0.25), Color(0.2, 0.2, 0.22))


func _tv(p: Vector3, yaw: float, wide: float) -> void:
	_deco(Vector3(wide, wide * 0.56, 0.1), p, Color(0.06, 0.06, 0.08), false, yaw)
	var f := Vector3(0, 0, -1).rotated(Vector3.UP, yaw)
	_deco(Vector3(wide - 0.15, wide * 0.56 - 0.12, 0.02), p - f * 0.06, Color(0.3, 0.5, 0.95), true, yaw)


func _plant(p: Vector3, tall := 1.2) -> void:
	_deco(Vector3(0.45, 0.45, 0.45), p + Vector3(0, 0.22, 0), Color(0.75, 0.5, 0.35))
	_deco(Vector3(0.7, tall * 0.6, 0.7), p + Vector3(0, 0.45 + tall * 0.3, 0), Color(0.25, 0.55, 0.25))
	_deco(Vector3(0.45, tall * 0.35, 0.45), p + Vector3(0, 0.45 + tall * 0.75, 0), Color(0.3, 0.62, 0.28))


## A framed picture on a wall; yaw turns it to face into the room.
func _picture(p: Vector3, yaw: float, size: Vector2, c: Color) -> void:
	var f := Vector3(0, 0, 1).rotated(Vector3.UP, yaw)
	var side := Vector3(1, 0, 0).rotated(Vector3.UP, yaw)
	_deco(Vector3(size.x + 0.12, size.y + 0.12, 0.05), p, Color(0.15, 0.12, 0.1), false, yaw)
	_deco(Vector3(size.x * 0.5, size.y, 0.02), p + f * 0.03 - side * (size.x * 0.25), c, false, yaw)
	_deco(Vector3(size.x * 0.5, size.y * 0.5, 0.02), p + f * 0.03 + side * (size.x * 0.25) + Vector3(0, size.y * 0.25, 0), Color(0.95, 0.92, 0.85), false, yaw)
	_deco(Vector3(size.x * 0.5, size.y * 0.5, 0.02), p + f * 0.03 + side * (size.x * 0.25) - Vector3(0, size.y * 0.25, 0), Color(0.95, 0.8, 0.3), false, yaw)


## The Shack: a rusty tin cabin behind a chain-link fence, with a porch,
## a car on blocks, a washing line and an outhouse. One room inside: a
## mattress behind a curtain, a sofa and a TV on a crate, a camping kitchen.
func _shack(x0: float, z0: float, _w: float) -> Array:
	var rust := Color(0.55, 0.42, 0.33)
	_deco(Vector3(22.0, 0.07, 22.0), Vector3(x0 + 14.0, 0.035, z0 + 14.0), Color(0.5, 0.45, 0.36))
	for k in 9:
		var wp := Vector3(x0 + 4.5 + fmod(k * 7.3, 19.0), 0.1, z0 + 16.0 + fmod(k * 4.1, 8.5))
		_deco(Vector3(0.9, 0.25, 0.7), wp, Color(0.4, 0.55, 0.28))   # weeds
	var xa := x0 + 8.0
	var xb := x0 + 20.0
	var za := z0 + 6.0
	var zb := z0 + 15.0
	var h := 3.2
	var mid := (xa + xb) * 0.5
	_room(xa, za, xb, zb, h, "n", 1.4, 2.4, rust, Color(0.45, 0.3, 0.22), Color(0.42, 0.34, 0.26))
	# Corrugated ribs outside, a patched roof and a stovepipe
	var x := xa + 0.4
	while x < xb - 0.2:
		if absf(x - mid) > 0.9:
			_deco(Vector3(0.12, h, 0.08), Vector3(x, h * 0.5, za - 0.24), rust.darkened(0.2))
		_deco(Vector3(0.12, h, 0.08), Vector3(x, h * 0.5, zb + 0.24), rust.darkened(0.2))
		x += 0.8
	for k in 4:
		_deco(Vector3(2.0, 0.08, 1.6), Vector3(xa + 2.0 + k * 2.8, h + 0.44, za + 1.5 + (k % 2) * 4.5), [Color(0.62, 0.36, 0.22), Color(0.5, 0.52, 0.5)][k % 2])
	_deco(Vector3(0.25, 1.6, 0.25), Vector3(xb - 2.0, h + 1.0, zb - 2.0), Color(0.2, 0.2, 0.2))
	# Porch: boards, posts, a sagging roof, an old armchair and a crate
	_deco(Vector3(xb - xa, 0.2, 2.6), Vector3(mid, 0.1, za - 1.3), Color(0.45, 0.33, 0.22))
	for s in [-1.0, 1.0]:
		_solid(Vector3(0.18, 2.6, 0.18), Vector3(mid + s * 5.5, 1.3, za - 2.4), Color(0.4, 0.3, 0.2))
	_deco(Vector3(xb - xa + 0.4, 0.15, 2.9), Vector3(mid, 2.68, za - 1.35), Color(0.5, 0.42, 0.35))
	_solid(Vector3(0.9, 0.5, 0.8), Vector3(mid - 3.6, 0.45, za - 1.2), Color(0.45, 0.5, 0.3))
	_seat(Vector3(mid - 3.6, 0, za - 1.3), 0.0, 0.7)
	_deco(Vector3(0.9, 0.7, 0.2), Vector3(mid - 3.6, 0.95, za - 0.85), Color(0.4, 0.45, 0.27))
	_solid(Vector3(0.6, 0.5, 0.6), Vector3(mid + 3.4, 0.45, za - 1.2), Color(0.55, 0.42, 0.25))
	_deco(Vector3(0.12, 0.3, 0.12), Vector3(mid + 3.3, 0.85, za - 1.2), Color(0.35, 0.55, 0.3))
	# Inside, west: a mattress on the floor behind a hanging sheet
	_deco(Vector3(1.6, 0.28, 2.2), Vector3(xa + 1.2, 0.14, zb - 1.5), Color(0.75, 0.72, 0.62))
	_seat(Vector3(xa + 1.2, 0, zb - 2.3), 0.0, 0.3, true)
	_deco(Vector3(0.7, 0.15, 0.4), Vector3(xa + 1.2, 0.35, zb - 0.6), Color(0.9, 0.9, 0.85))
	_deco(Vector3(1.4, 0.06, 1.2), Vector3(xa + 1.3, 0.31, zb - 1.8), Color(0.55, 0.25, 0.25))
	_deco(Vector3(0.5, 0.5, 0.5), Vector3(xa + 0.5, 0.25, zb - 3.0), Color(0.55, 0.42, 0.25))
	_deco(Vector3(0.08, 0.15, 0.08), Vector3(xa + 0.5, 0.58, zb - 3.0), Color(1, 0.85, 0.5), true)
	_deco(Vector3(0.05, 2.3, 3.6), Vector3(xa + 2.8, 1.25, zb - 1.9), Color(0.7, 0.65, 0.5))
	_deco(Vector3(0.06, 0.06, 4.0), Vector3(xa + 2.8, 2.45, zb - 1.9), Color(0.3, 0.3, 0.3))
	# Middle: a worn sofa, a cable-drum table with the stash, a TV on a crate
	_sofa(Vector3(mid - 0.5, 0, zb - 1.0), 2.4, 0.0, Color(0.42, 0.45, 0.3))
	_solid(Vector3(1.2, 0.6, 1.2), Vector3(mid - 0.5, 0.3, za + 4.6), Color(0.55, 0.4, 0.25))
	_stash(Vector3(mid - 0.5, 0.6, za + 4.6))
	_chair(Vector3(mid - 1.6, 0, za + 4.6), -PI / 2, Color(0.5, 0.36, 0.22))
	_chair(Vector3(mid + 0.6, 0, za + 4.6), PI / 2, Color(0.3, 0.45, 0.55))
	_solid(Vector3(0.8, 0.6, 0.6), Vector3(mid - 0.5, 0.3, za + 1.0), Color(0.55, 0.42, 0.25))
	_deco(Vector3(0.8, 0.6, 0.6), Vector3(mid - 0.5, 0.9, za + 1.0), Color(0.3, 0.3, 0.3))
	_deco(Vector3(0.6, 0.45, 0.02), Vector3(mid - 0.5, 0.92, za + 1.31), Color(0.55, 0.75, 0.6), true)
	_deco(Vector3(2.0, 0.03, 1.4), Vector3(mid - 0.5, 0.075, za + 3.4), Color(0.6, 0.22, 0.22))
	# East: a camping kitchen on crates, an old fridge, a bucket
	_solid(Vector3(0.7, 0.9, 3.0), Vector3(xb - 0.6, 0.45, za + 2.5), Color(0.52, 0.4, 0.26))
	_deco(Vector3(0.5, 0.15, 0.6), Vector3(xb - 0.6, 0.98, za + 1.6), Color(0.3, 0.3, 0.32))
	_deco(Vector3(0.3, 0.03, 0.3), Vector3(xb - 0.6, 1.07, za + 1.6), Color(0.35, 0.5, 1.0), true)
	_deco(Vector3(0.35, 0.3, 0.35), Vector3(xb - 0.6, 1.05, za + 2.8), Color(0.45, 0.45, 0.48))
	_solid(Vector3(0.8, 1.7, 0.75), Vector3(xb - 0.6, 0.85, za + 5.0), Color(0.85, 0.82, 0.7))
	_deco(Vector3(0.45, 0.4, 0.45), Vector3(xb - 1.6, 0.2, za + 0.8), Color(0.35, 0.45, 0.6))
	# Graffiti and a bare bulb on a wire
	_deco(Vector3(2.0, 0.8, 0.03), Vector3(mid + 2.0, 1.7, zb - 0.22), Color(0.85, 0.2, 0.55))
	_deco(Vector3(1.2, 0.5, 0.03), Vector3(mid + 2.6, 1.0, zb - 0.22), Color(0.2, 0.75, 0.85))
	_deco(Vector3(0.03, 0.7, 0.03), Vector3(mid - 0.5, h - 0.35, za + 4.0), Color(0.1, 0.1, 0.1))
	_deco(Vector3(0.18, 0.22, 0.18), Vector3(mid - 0.5, h - 0.8, za + 4.0), Color(1, 0.85, 0.55), true)
	_lamp_inside(Vector3(mid - 0.5, h - 1.0, za + 4.0), 1.1, Color(1, 0.8, 0.5), 9.0)
	# Yard: chain-link fence (open at the gate), a car on blocks, tyres, drums
	var fence := Color(0.6, 0.62, 0.6)
	_solid(Vector3(22.0, 1.6, 0.08), Vector3(x0 + 14.0, 0.8, z0 + 25.0), fence)
	for s in [-1.0, 1.0]:
		_solid(Vector3(0.08, 1.6, 22.0), Vector3(x0 + 14.0 + s * 11.0, 0.8, z0 + 14.0), fence)
		_solid(Vector3(9.5, 1.6, 0.08), Vector3(x0 + 14.0 + s * 6.25, 0.8, z0 + 3.0), fence)
	var pz := z0 + 3.0
	while pz <= z0 + 25.0:
		for s in [-1.0, 1.0]:
			_deco(Vector3(0.12, 1.8, 0.12), Vector3(x0 + 14.0 + s * 11.0, 0.9, pz), Color(0.45, 0.45, 0.45))
		pz += 2.75
	var car := Vector3(x0 + 21.0, 0, z0 + 20.5)
	for c in [[-1.2, -1.6], [1.2, -1.6], [-1.2, 1.6], [1.2, 1.6]]:
		_deco(Vector3(0.45, 0.45, 0.45), car + Vector3(c[0], 0.22, c[1]), Color(0.6, 0.6, 0.58))
	_solid(Vector3(2.0, 0.8, 4.2), car + Vector3(0, 0.85, 0), Color(0.45, 0.32, 0.28))
	_deco(Vector3(1.8, 0.6, 2.0), car + Vector3(0, 1.55, 0.3), Color(0.38, 0.28, 0.25))
	_deco(Vector3(1.7, 0.45, 0.05), car + Vector3(0, 1.55, -0.72), Color(0.3, 0.4, 0.45))
	_deco(Vector3(1.0, 0.06, 1.2), car + Vector3(0.2, 1.27, -1.5), Color(0.55, 0.36, 0.22))
	for k in 4:
		_deco(Vector3(0.8, 0.28, 0.8), Vector3(x0 + 5.0, 0.14 + k * 0.28, z0 + 22.5), Color(0.1, 0.1, 0.1))
	for k in 4:
		_solid(Vector3(0.6, 0.9, 0.6), Vector3(x0 + 5.0 + k * 0.8, 0.45, z0 + 20.0), Color(0.35, 0.38, 0.3) if k % 2 == 0 else Color(0.6, 0.25, 0.15))
	# Washing line, a dog kennel and an outhouse
	for s in [-1.0, 1.0]:
		_deco(Vector3(0.1, 2.0, 0.1), Vector3(mid + s * 3.0, 1.0, z0 + 18.5), Color(0.5, 0.4, 0.3))
	_deco(Vector3(6.0, 0.03, 0.03), Vector3(mid, 1.95, z0 + 18.5), Color(0.9, 0.9, 0.9))
	var cloth := [Color(0.9, 0.3, 0.3), Color(0.95, 0.95, 0.9), Color(0.3, 0.5, 0.85), Color(0.95, 0.8, 0.3)]
	for k in 4:
		_deco(Vector3(0.8, 0.7 + (k % 2) * 0.3, 0.03), Vector3(mid - 2.1 + k * 1.4, 1.55 - (k % 2) * 0.15, z0 + 18.5), cloth[k])
	_solid(Vector3(1.0, 0.9, 1.2), Vector3(x0 + 8.0, 0.45, z0 + 21.5), Color(0.55, 0.35, 0.2))
	_deco(Vector3(1.2, 0.15, 1.4), Vector3(x0 + 8.0, 0.95, z0 + 21.5), Color(0.5, 0.2, 0.15))
	_deco(Vector3(0.5, 0.5, 0.03), Vector3(x0 + 8.0, 0.35, z0 + 20.89), Color(0.08, 0.06, 0.05))
	_solid(Vector3(1.5, 2.4, 1.5), Vector3(x0 + 22.5, 1.2, z0 + 23.0), Color(0.48, 0.36, 0.24))
	_deco(Vector3(0.9, 1.9, 0.04), Vector3(x0 + 22.5, 1.0, z0 + 22.23), Color(0.4, 0.3, 0.2))
	_deco(Vector3(0.2, 0.2, 0.04), Vector3(x0 + 22.5, 1.75, z0 + 22.2), Color(0.95, 0.85, 0.4))
	return [Vector3(mid, 0, za), Rect2(xa + 0.3, za + 0.3, xb - xa - 0.6, zb - za - 0.6), h]


## The Downtown Loft: an old brick warehouse turned into one big room with
## steel beams and factory windows. A sofa and a big TV, a kitchen with an
## island, a pool table, a bar full of bottles, a sleeping deck up the stairs
## with turntables underneath, a fire escape and a water tank outside.
func _loft(x0: float, z0: float, w: float) -> Array:
	var brick := Color(0.66, 0.32, 0.25)
	var steel := Color(0.18, 0.18, 0.2)
	_deco(Vector3(w - 2.0, 0.04, w - 2.0), Vector3(x0 + w * 0.5, 0.02, z0 + w * 0.5), Color(0.5, 0.48, 0.45))
	var xa := x0 + 4.0
	var xb := x0 + 24.0
	var za := z0 + 4.0
	var zb := z0 + 18.0
	var h := 6.0
	var mid := (xa + xb) * 0.5
	_room(xa, za, xb, zb, h, "n", 2.0, 2.9, brick, Color(0.25, 0.25, 0.27), Color(0.52, 0.52, 0.54))
	# Outside: brick piers, factory windows, a cornice, a water tank and a fire escape
	for s in [-1.0, 1.0]:
		for k in 4:
			var wx: float = mid + s * (2.6 + k * 2.1)
			_deco(Vector3(1.5, 2.2, 0.06), Vector3(wx, 4.1, za - 0.23), Color(0.6, 0.75, 0.85), true)
			_deco(Vector3(1.5, 0.08, 0.08), Vector3(wx, 4.1, za - 0.27), steel)
			_deco(Vector3(0.08, 2.2, 0.08), Vector3(wx, 4.1, za - 0.27), steel)
			_deco(Vector3(0.35, h, 0.25), Vector3(wx + 1.05, h * 0.5, za - 0.3), brick.darkened(0.12))
	_deco(Vector3(xb - xa + 0.8, 0.5, 0.6), Vector3(mid, h + 0.15, za - 0.3), brick.darkened(0.2))
	_deco(Vector3(xb - xa + 0.8, 0.5, 0.6), Vector3(mid, h + 0.15, zb + 0.3), brick.darkened(0.2))
	var tank := Vector3(xb - 4.0, h + 0.4, zb - 4.0)
	for c in [[-1, -1], [1, -1], [-1, 1], [1, 1]]:
		_deco(Vector3(0.15, 2.0, 0.15), tank + Vector3(c[0] * 1.1, 1.0, c[1] * 1.1), steel)
	_deco(Vector3(2.8, 2.4, 2.8), tank + Vector3(0, 3.2, 0), Color(0.5, 0.36, 0.25))
	_deco(Vector3(3.1, 0.6, 3.1), tank + Vector3(0, 4.6, 0), Color(0.3, 0.3, 0.32))
	for k in 2:
		var fy := 2.6 + k * 2.4
		_deco(Vector3(1.4, 0.08, 4.0), Vector3(xb + 0.9, fy, za + 6.0), steel)
		_deco(Vector3(0.06, 0.9, 4.0), Vector3(xb + 1.6, fy + 0.45, za + 6.0), steel)
	_deco(Vector3(0.5, 5.0, 0.06), Vector3(xb + 0.9, 2.5, za + 8.1), steel)
	# Front steps, an awning, planters
	_deco(Vector3(3.0, 0.15, 1.0), Vector3(mid, 0.08, za - 0.7), Color(0.6, 0.6, 0.6))
	_deco(Vector3(3.4, 0.12, 1.6), Vector3(mid, 3.2, za - 0.8), steel)
	for s in [-1.0, 1.0]:
		_solid(Vector3(0.8, 0.7, 0.8), Vector3(mid + s * 2.4, 0.35, za - 0.8), Color(0.3, 0.3, 0.32))
		_deco(Vector3(0.7, 0.6, 0.7), Vector3(mid + s * 2.4, 0.95, za - 0.8), Color(0.25, 0.55, 0.3))
	# Inside: steel beams and a duct under the roof, factory windows on the side walls
	for k in 5:
		_deco(Vector3(xb - xa, 0.35, 0.25), Vector3(mid, h - 0.35, za + 1.5 + k * 2.8), steel)
	_deco(Vector3(0.6, 0.6, zb - za), Vector3(xa + 3.0, h - 0.9, (za + zb) * 0.5), Color(0.7, 0.72, 0.75))
	for side in [xa + 0.22, xb - 0.22]:
		for k in 3:
			_deco(Vector3(0.04, 2.8, 2.8), Vector3(side, 3.4, za + 2.5 + k * 3.4), Color(0.62, 0.78, 0.9), true)
			_deco(Vector3(0.06, 0.07, 2.8), Vector3(side, 3.4, za + 2.5 + k * 3.4), steel)
	# Living corner (front west): L-sofa, rug, coffee table with the stash, a big TV
	_deco(Vector3(5.0, 0.03, 4.0), Vector3(xa + 4.0, 0.075, za + 4.5), Color(0.82, 0.78, 0.7))
	_sofa(Vector3(xa + 5.6, 0, za + 4.5), 3.2, PI / 2, Color(0.25, 0.2, 0.18))
	_sofa(Vector3(xa + 3.6, 0, za + 6.6), 2.4, 0.0, Color(0.25, 0.2, 0.18))
	_solid(Vector3(1.4, 0.4, 0.9), Vector3(xa + 3.8, 0.2, za + 4.5), Color(0.15, 0.12, 0.1))
	_stash(Vector3(xa + 3.8, 0.4, za + 4.5))
	_solid(Vector3(0.5, 0.5, 2.6), Vector3(xa + 0.5, 0.25, za + 4.5), Color(0.15, 0.15, 0.17))
	_tv(Vector3(xa + 0.3, 1.9, za + 4.5), PI / 2, 2.6)
	_plant(Vector3(xa + 0.7, 0, za + 1.0), 1.5)
	_deco(Vector3(0.06, 1.7, 0.06), Vector3(xa + 6.4, 0.85, za + 7.0), steel)
	_deco(Vector3(0.45, 0.35, 0.45), Vector3(xa + 6.4, 1.8, za + 7.0), Color(1, 0.9, 0.7), true)
	# Kitchen along the back wall, an island with stools, lights over it
	_solid(Vector3(8.0, 0.95, 0.75), Vector3(xa + 4.5, 0.47, zb - 0.6), Color(0.22, 0.22, 0.24))
	_deco(Vector3(8.0, 0.05, 0.8), Vector3(xa + 4.5, 0.97, zb - 0.6), Color(0.9, 0.9, 0.88))
	_deco(Vector3(8.0, 0.9, 0.4), Vector3(xa + 4.5, 2.4, zb - 0.4), Color(0.85, 0.85, 0.82))
	_solid(Vector3(0.9, 2.1, 0.8), Vector3(xa + 9.1, 1.05, zb - 0.6), Color(0.75, 0.77, 0.8))
	_deco(Vector3(0.7, 0.05, 0.5), Vector3(xa + 2.5, 1.0, zb - 0.6), Color(0.1, 0.1, 0.1))
	_solid(Vector3(3.2, 0.95, 1.2), Vector3(xa + 4.5, 0.47, zb - 3.4), Color(0.22, 0.22, 0.24))
	_deco(Vector3(3.3, 0.05, 1.3), Vector3(xa + 4.5, 0.97, zb - 3.4), Color(0.9, 0.9, 0.88))
	for k in 3:
		_deco(Vector3(0.4, 0.75, 0.4), Vector3(xa + 3.3 + k * 1.2, 0.38, zb - 4.4), Color(0.75, 0.55, 0.25))
		_seat(Vector3(xa + 3.3 + k * 1.2, 0, zb - 4.4), PI, 0.75)
		_deco(Vector3(0.03, 1.8, 0.03), Vector3(xa + 3.3 + k * 1.2, h - 1.3, zb - 3.4), steel)
		_deco(Vector3(0.35, 0.3, 0.35), Vector3(xa + 3.3 + k * 1.2, h - 2.3, zb - 3.4), Color(1, 0.85, 0.55), true)
	# Pool table (front east)
	var pt := Vector3(xb - 5.0, 0, za + 5.0)
	_solid(Vector3(2.4, 0.85, 1.4), pt + Vector3(0, 0.42, 0), Color(0.35, 0.2, 0.12))
	_deco(Vector3(2.1, 0.03, 1.1), pt + Vector3(0, 0.86, 0), Color(0.1, 0.5, 0.25))
	var balls := [Color(1, 1, 1), Color(0.95, 0.8, 0.1), Color(0.15, 0.3, 0.85), Color(0.85, 0.15, 0.15), Color(0.5, 0.15, 0.6), Color(0.1, 0.1, 0.1)]
	for k in balls.size():
		_deco(Vector3(0.08, 0.08, 0.08), pt + Vector3(-0.7 + k * 0.3, 0.92, -0.25 + (k % 3) * 0.25), balls[k])
	_deco(Vector3(1.4, 0.03, 0.03), pt + Vector3(0.2, 0.93, 0.4), Color(0.8, 0.65, 0.4), false, 0.3)
	_deco(Vector3(0.9, 0.05, 1.0), pt + Vector3(0, h - 1.6, 0), Color(0.1, 0.4, 0.2))
	_deco(Vector3(0.7, 0.03, 0.8), pt + Vector3(0, h - 1.65, 0), Color(1, 0.95, 0.8), true)
	# Bar along the front wall (east of the door) with glowing bottles on shelves
	_solid(Vector3(5.0, 1.1, 0.7), Vector3(xb - 3.6, 0.55, za + 1.4), Color(0.3, 0.18, 0.1))
	_deco(Vector3(5.1, 0.06, 0.8), Vector3(xb - 3.6, 1.12, za + 1.4), Color(0.12, 0.12, 0.12))
	var bottle := [Color(0.3, 0.8, 0.4), Color(0.9, 0.6, 0.2), Color(0.6, 0.2, 0.15), Color(0.85, 0.85, 0.95), Color(0.3, 0.5, 0.9)]
	for row in 2:
		_deco(Vector3(5.0, 0.06, 0.3), Vector3(xb - 3.6, 1.8 + row * 0.6, za + 0.38), Color(0.3, 0.18, 0.1))
		for k in 12:
			_deco(Vector3(0.1, 0.32, 0.1), Vector3(xb - 5.9 + k * 0.42, 2.0 + row * 0.6, za + 0.38), bottle[(k + row) % 5], true)
	for k in 3:
		_deco(Vector3(0.4, 0.8, 0.4), Vector3(xb - 5.0 + k * 1.4, 0.4, za + 2.4), Color(0.2, 0.2, 0.22))
		_seat(Vector3(xb - 5.0 + k * 1.4, 0, za + 2.4), 0.0, 0.8)
	var neon := _sign("LOFT", Vector3(xb - 3.6, 3.6, za + 0.25), 0.0, 120, Color(1.0, 0.3, 0.75), 0.02)
	neon.outline_modulate = Color(0.6, 0.0, 0.4)
	# Sleeping deck (back east) up a flight of steps, turntables underneath
	_solid(Vector3(6.0, 0.3, 4.0), Vector3(xb - 3.2, 3.0, zb - 2.2), Color(0.35, 0.25, 0.18))
	_solid(Vector3(0.25, 2.85, 0.25), Vector3(xb - 6.0, 1.42, zb - 4.0), steel)
	_deco(Vector3(4.6, 0.9, 0.06), Vector3(xb - 3.9, 3.6, zb - 4.2), steel)
	_deco(Vector3(2.2, 0.4, 2.4), Vector3(xb - 3.0, 3.35, zb - 1.6), Color(0.9, 0.9, 0.92))
	for s in [-0.5, 0.5]:
		_seat(Vector3(xb - 3.0 + s, 3.15, zb - 2.4), 0.0, 0.45, true)
	_deco(Vector3(2.2, 0.2, 1.6), Vector3(xb - 3.0, 3.6, zb - 1.9), Color(0.2, 0.25, 0.4))
	for k in 8:
		_solid(Vector3(1.2, (k + 1) * 0.375, 0.5), Vector3(xb - 0.8, (k + 1) * 0.1875, zb - 8.2 + 0.25 + k * 0.5), Color(0.35, 0.25, 0.18))
	_solid(Vector3(2.0, 0.9, 0.7), Vector3(xb - 3.5, 0.45, zb - 1.0), Color(0.15, 0.15, 0.17))
	for s in [-1.0, 1.0]:
		_deco(Vector3(0.45, 0.06, 0.45), Vector3(xb - 3.5 + s * 0.5, 0.93, zb - 1.0), Color(0.05, 0.05, 0.05))
		_solid(Vector3(0.6, 1.2, 0.6), Vector3(xb - 3.5 + s * 1.6, 0.6, zb - 0.6), Color(0.1, 0.1, 0.12))
	_lamp_inside(Vector3(xa + 4.5, h - 1.5, za + 5.0), 1.3, Color(1, 0.88, 0.7), 11.0)
	_lamp_inside(Vector3(xb - 5.0, h - 1.5, zb - 4.0), 1.2, Color(1, 0.6, 0.85), 11.0)
	return [Vector3(mid, 0, za), Rect2(xa + 0.3, za + 0.3, xb - xa - 0.6, zb - za - 0.6), h]


## The Hillside Villa: white walls, a big glass front and a red tile roof.
## A living room with a fireplace, a dining table for six, a bedroom, a
## kitchen; out the back a pool with loungers, a hot tub, palms and hedges.
func _villa(x0: float, z0: float, w: float) -> Array:
	var white := Color(0.95, 0.94, 0.9)
	var wood := Color(0.55, 0.38, 0.24)
	_deco(Vector3(w - 2.0, 0.04, w - 2.0), Vector3(x0 + w * 0.5, 0.02, z0 + w * 0.5), Color(0.38, 0.6, 0.32))
	var xa := x0 + 3.0
	var xb := x0 + 25.0
	var za := z0 + 3.5
	var zb := z0 + 15.5
	var h := 4.2
	var mid := (xa + xb) * 0.5
	var split := za + 7.0
	_room(xa, za, xb, zb, h, "n", 2.0, 2.8, white, Color(0.75, 0.42, 0.3), Color(0.85, 0.8, 0.72))
	# Outside: a deep roof overhang, glass on both sides of the door, wood panels, lamps
	_deco(Vector3(xb - xa + 2.0, 0.25, zb - za + 2.0), Vector3(mid, h + 0.45, (za + zb) * 0.5), Color(0.72, 0.38, 0.27))
	for s in [-1.0, 1.0]:
		_deco(Vector3(6.5, 2.6, 0.06), Vector3(mid + s * 5.0, 1.6, za - 0.23), Color(0.6, 0.78, 0.88), true)
		for k in 4:
			_deco(Vector3(0.08, 2.6, 0.1), Vector3(mid + s * (1.75 + k * 2.15), 1.6, za - 0.27), Color(0.2, 0.2, 0.22))
		_deco(Vector3(1.6, h, 0.1), Vector3(mid + s * 9.6, h * 0.5, za - 0.26), wood)
		_deco(Vector3(0.2, 0.3, 0.2), Vector3(mid + s * 1.4, 2.6, za - 0.35), Color(1, 0.95, 0.8), true)
	_deco(Vector3(2.4, 0.1, 3.0), Vector3(mid, 0.05, za - 1.5), Color(0.75, 0.72, 0.68))
	# Inside walls: front rooms / back rooms, and bedroom / kitchen
	_solid(Vector3(mid - 1.0 - xa, h, 0.2), Vector3((xa + mid - 1.0) * 0.5, h * 0.5, split), white)
	_solid(Vector3(xb - mid - 1.0, h, 0.2), Vector3((xb + mid + 1.0) * 0.5, h * 0.5, split), white)
	_solid(Vector3(0.2, h, zb - split - 1.6), Vector3(mid, h * 0.5, (split + 1.6 + zb) * 0.5), white)
	# Living room (front west): white L-sofa, glass table with the stash, fireplace, art
	_deco(Vector3(5.0, 0.03, 3.6), Vector3(xa + 4.5, 0.075, za + 3.5), Color(0.55, 0.6, 0.65))
	_sofa(Vector3(xa + 4.5, 0, za + 5.6), 3.6, 0.0, Color(0.93, 0.93, 0.9))
	_sofa(Vector3(xa + 7.0, 0, za + 3.4), 2.2, PI / 2, Color(0.93, 0.93, 0.9))
	_solid(Vector3(1.6, 0.4, 0.9), Vector3(xa + 4.5, 0.2, za + 3.6), Color(0.7, 0.85, 0.9))
	_stash(Vector3(xa + 4.5, 0.4, za + 3.6))
	_solid(Vector3(0.6, 1.4, 2.4), Vector3(xa + 0.5, 0.7, za + 3.6), Color(0.6, 0.58, 0.55))
	_deco(Vector3(0.1, 0.55, 1.4), Vector3(xa + 0.82, 0.5, za + 3.6), Color(1.0, 0.5, 0.15), true)
	_deco(Vector3(0.3, 2.8, 1.2), Vector3(xa + 0.35, 2.8, za + 3.6), Color(0.6, 0.58, 0.55))
	_picture(Vector3(xa + 0.24, 2.6, za + 1.2), PI / 2, Vector2(1.4, 1.0), Color(0.2, 0.45, 0.8))
	_solid(Vector3(2.6, 0.5, 0.45), Vector3(xa + 4.5, 0.25, za + 0.45), wood)
	_tv(Vector3(xa + 4.5, 1.35, za + 0.35), 0.0, 2.2)
	_plant(Vector3(xa + 0.8, 0, za + 6.2), 1.4)
	# Dining (front east): a table for six under a chandelier, a sideboard
	var dt := Vector3(xb - 5.0, 0, za + 3.6)
	_solid(Vector3(3.0, 0.78, 1.3), dt + Vector3(0, 0.39, 0), wood)
	for k in 3:
		for s in [-1.0, 1.0]:
			_chair(dt + Vector3(-1.0 + k, 0, s * 1.0), 0.0 if s > 0.0 else PI, Color(0.85, 0.82, 0.75))
	for k in 3:
		_deco(Vector3(0.2, 0.25, 0.2), dt + Vector3(-1.0 + k, 0.9, 0), Color(0.95, 0.95, 1.0))
	_deco(Vector3(1.2, 0.25, 0.5), dt + Vector3(0, h - 0.9, 0), Color(1, 0.9, 0.6), true)
	_deco(Vector3(0.03, 0.6, 0.03), dt + Vector3(0, h - 0.4, 0), Color(0.75, 0.65, 0.3))
	_solid(Vector3(0.6, 0.9, 2.6), Vector3(xb - 0.5, 0.45, za + 3.6), wood)
	_picture(Vector3(xb - 0.24, 2.4, za + 3.6), -PI / 2, Vector2(1.8, 1.1), Color(0.85, 0.35, 0.25))
	_plant(Vector3(xb - 0.8, 0, za + 6.2), 1.6)
	# Bedroom (back west): a big bed, nightstands with lamps, a wardrobe
	var bed := Vector3(xa + 3.5, 0, zb - 1.6)
	_solid(Vector3(2.4, 0.55, 2.6), bed + Vector3(0, 0.27, 0), Color(0.3, 0.22, 0.16))
	_deco(Vector3(2.3, 0.25, 2.4), bed + Vector3(0, 0.65, -0.05), Color(0.97, 0.97, 0.97))
	for s in [-0.55, 0.55]:
		_seat(bed + Vector3(s, 0, -0.75), 0.0, 0.8, true)
	_deco(Vector3(2.3, 0.12, 1.4), bed + Vector3(0, 0.8, -0.5), Color(0.75, 0.2, 0.25))
	_deco(Vector3(2.6, 1.3, 0.15), bed + Vector3(0, 0.9, 1.25), Color(0.3, 0.22, 0.16))
	for s in [-1.0, 1.0]:
		_deco(Vector3(0.7, 0.15, 0.35), bed + Vector3(s * 0.6, 0.85, 0.95), Color(0.95, 0.95, 0.95))
		_solid(Vector3(0.5, 0.55, 0.5), bed + Vector3(s * 1.6, 0.27, 0.9), wood)
		_deco(Vector3(0.25, 0.35, 0.25), bed + Vector3(s * 1.6, 0.75, 0.9), Color(1, 0.9, 0.7), true)
	_solid(Vector3(2.4, 2.4, 0.7), Vector3(xa + 1.6, 1.2, split + 0.5), wood)
	_deco(Vector3(3.0, 0.03, 2.0), bed + Vector3(0, 0.08, -2.2), Color(0.85, 0.8, 0.7))
	# Kitchen (back east): counters on two walls, an island, a fridge
	_solid(Vector3(xb - mid - 0.6, 0.95, 0.7), Vector3((mid + xb) * 0.5 + 0.2, 0.47, zb - 0.6), Color(0.9, 0.9, 0.9))
	_deco(Vector3(xb - mid - 0.6, 0.05, 0.75), Vector3((mid + xb) * 0.5 + 0.2, 0.97, zb - 0.6), Color(0.25, 0.25, 0.27))
	_solid(Vector3(0.7, 0.95, 2.4), Vector3(xb - 0.6, 0.47, zb - 2.6), Color(0.9, 0.9, 0.9))
	_solid(Vector3(0.9, 2.1, 0.8), Vector3(xb - 0.6, 1.05, split + 0.7), Color(0.75, 0.77, 0.8))
	_solid(Vector3(2.4, 0.95, 1.0), Vector3(mid + 4.5, 0.47, zb - 2.8), Color(0.55, 0.38, 0.24))
	_deco(Vector3(2.5, 0.05, 1.1), Vector3(mid + 4.5, 0.97, zb - 2.8), Color(0.25, 0.25, 0.27))
	_deco(Vector3(0.6, 0.35, 0.4), Vector3(mid + 4.0, 1.15, zb - 2.8), Color(0.9, 0.55, 0.2))
	_lamp_inside(Vector3(xa + 5.0, h - 0.6, za + 3.5), 1.2, Color(1, 0.93, 0.85), 9.0)
	_lamp_inside(Vector3(xb - 5.0, h - 0.6, za + 3.5), 1.1, Color(1, 0.9, 0.75), 9.0)
	_lamp_inside(Vector3(mid, h - 0.6, zb - 2.5), 1.0, Color(1, 0.9, 0.8), 9.0)
	# Out the back: a pool with a tiled edge, loungers, umbrellas, a hot tub, palms, hedges
	var pool := Vector3(x0 + 12.0, 0, z0 + 21.5)
	_deco(Vector3(11.0, 0.12, 5.6), pool + Vector3(0, 0.06, 0), Color(0.92, 0.92, 0.88))
	_deco(Vector3(10.0, 0.13, 4.6), pool + Vector3(0, 0.07, 0), Color(0.2, 0.65, 0.92), true)
	_deco(Vector3(0.6, 0.6, 0.06), pool + Vector3(5.3, 0.4, -1.5), Color(0.85, 0.85, 0.88))
	for k in 3:
		var lp := Vector3(x0 + 5.0 + k * 2.2, 0, z0 + 17.6)
		_deco(Vector3(0.8, 0.3, 1.9), lp + Vector3(0, 0.25, 0), Color(0.95, 0.95, 0.95))
		_seat(lp + Vector3(0, 0, -0.95), 0.0, 0.45, true)
		_deco(Vector3(0.8, 0.5, 0.15), lp + Vector3(0, 0.55, 0.85), Color(0.95, 0.95, 0.95))
		_deco(Vector3(0.7, 0.06, 1.6), lp + Vector3(0, 0.42, -0.05), [Color(0.95, 0.5, 0.2), Color(0.2, 0.6, 0.85), Color(0.95, 0.85, 0.3)][k])
	for s in [0.0, 1.0]:
		var up := Vector3(x0 + 6.0 + s * 12.0, 0, z0 + 25.0)
		_deco(Vector3(0.08, 2.4, 0.08), up + Vector3(0, 1.2, 0), Color(0.9, 0.9, 0.9))
		_deco(Vector3(2.4, 0.15, 2.4), up + Vector3(0, 2.4, 0), Color(0.9, 0.3, 0.25) if s == 0.0 else Color(0.95, 0.95, 0.9))
	var tub := Vector3(x0 + 21.5, 0, z0 + 22.0)
	_solid(Vector3(2.4, 0.7, 2.4), tub + Vector3(0, 0.35, 0), wood)
	_deco(Vector3(2.0, 0.05, 2.0), tub + Vector3(0, 0.71, 0), Color(0.4, 0.8, 0.95), true)
	_deco(Vector3(1.2, 0.9, 0.7), Vector3(x0 + 4.0, 0.45, z0 + 24.5), Color(0.2, 0.2, 0.22))
	for p in [Vector3(x0 + 2.5, 0, z0 + 18.0), Vector3(x0 + 25.5, 0, z0 + 18.0), Vector3(x0 + 25.0, 0, z0 + 26.0)]:
		_trunk(Vector3(0.35, 5.0, 0.35), p + Vector3(0, 2.5, 0), Color(0.55, 0.42, 0.28), true)
		for a in 5:
			var dir := Vector3(1, 0, 0).rotated(Vector3.UP, a * TAU / 5.0)
			_deco(Vector3(2.4, 0.12, 0.6), p + Vector3(0, 5.0, 0) + dir * 1.1, Color(0.2, 0.55, 0.25), false, a * TAU / 5.0)
	var hedge := Color(0.18, 0.42, 0.2)
	_solid(Vector3(w - 3.0, 1.3, 0.8), Vector3(x0 + w * 0.5, 0.65, z0 + 27.0), hedge)
	for s in [-1.0, 1.0]:
		_solid(Vector3(0.8, 1.3, 10.0), Vector3(x0 + w * 0.5 + s * 13.0, 0.65, z0 + 22.0), hedge)
	for p in [Vector3(x0 + 9.0, 0, z0 + 18.5), Vector3(x0 + 17.0, 0, z0 + 18.5)]:
		_deco(Vector3(0.12, 1.1, 0.12), p + Vector3(0, 0.55, 0), Color(0.2, 0.2, 0.22))
		_deco(Vector3(0.3, 0.3, 0.3), p + Vector3(0, 1.2, 0), Color(1, 0.92, 0.7), true)
	_villa_details(x0, z0, w, xa, xb, za, zb, h, split, pool, tub, dt, bed)
	return [Vector3(mid, 0, za), Rect2(xa + 0.3, za + 0.3, xb - xa - 0.6, zb - za - 0.6), h]


## The finishing touches on the Hillside Villa, inside and out.
func _villa_details(x0: float, z0: float, w: float, xa: float, xb: float, za: float, zb: float, h: float,
		split: float, pool: Vector3, tub: Vector3, dt: Vector3, bed: Vector3) -> void:
	var mid := (xa + xb) * 0.5
	var white := Color(0.95, 0.94, 0.9)
	var wood := Color(0.55, 0.38, 0.24)
	var stone := Color(0.86, 0.82, 0.74)
	var tile := Color(0.72, 0.38, 0.27)
	var glass := Color(0.55, 0.72, 0.82)
	var warm := Color(1, 0.88, 0.6)
	# --- The roof: a hipped tile roof in three steps, a ridge, and a chimney
	for k in 3:
		var shrink := 2.0 + k * 4.0
		_deco(Vector3(xb - xa + 2.0 - shrink, 0.45, zb - za + 2.0 - shrink), Vector3(mid, h + 0.8 + k * 0.45, (za + zb) * 0.5),
			tile.darkened(0.05 * k))
		# a darker line of tiles along each step's edge
		_deco(Vector3(xb - xa + 2.1 - shrink, 0.08, 0.14), Vector3(mid, h + 0.6 + k * 0.45, za - 1.0 + shrink * 0.5), tile.darkened(0.25))
		_deco(Vector3(xb - xa + 2.1 - shrink, 0.08, 0.14), Vector3(mid, h + 0.6 + k * 0.45, zb + 1.0 - shrink * 0.5), tile.darkened(0.25))
	_deco(Vector3(xb - xa - 12.0, 0.3, 1.0), Vector3(mid, h + 2.3, (za + zb) * 0.5), tile.darkened(0.3))
	_deco(Vector3(1.0, 2.4, 1.4), Vector3(xa + 0.6, h + 1.4, za + 3.6), stone)
	_deco(Vector3(1.2, 0.15, 1.6), Vector3(xa + 0.6, h + 2.65, za + 3.6), Color(0.3, 0.3, 0.32))
	# --- Out front: a low stone wall with a lit gate, flower beds, a mailbox
	var fz := z0 + 1.0
	for seg in [[x0 + 1.0, mid - 1.6], [mid + 1.6, x0 + w - 1.0]]:
		var a: float = seg[0]
		var b: float = seg[1]
		_solid(Vector3(b - a, 0.7, 0.4), Vector3((a + b) * 0.5, 0.35, fz), stone)
		_deco(Vector3(b - a + 0.1, 0.08, 0.5), Vector3((a + b) * 0.5, 0.74, fz), stone.darkened(0.12))
	for s in [-1.0, 1.0]:
		var gp := Vector3(mid + s * 1.9, 0, fz)
		_solid(Vector3(0.6, 1.4, 0.6), gp + Vector3(0, 0.7, 0), stone.darkened(0.06))
		_deco(Vector3(0.35, 0.35, 0.35), gp + Vector3(0, 1.6, 0), warm, true)
		# Flower beds along the house front
		var bed_w := mid - 1.6 - xa
		var bc := Vector3(mid + s * (1.6 + bed_w * 0.5), 0, za - 0.9)
		_deco(Vector3(bed_w, 0.12, 1.1), bc + Vector3(0, 0.06, 0), Color(0.35, 0.25, 0.17))
		_deco(Vector3(bed_w + 0.1, 0.14, 0.08), bc + Vector3(0, 0.07, -0.58), stone)
		var n := int(bed_w / 0.7)
		for k in n:
			var fx: float = bc.x - bed_w * 0.5 + 0.35 + k * 0.7
			_deco(Vector3(0.3, 0.35, 0.3), Vector3(fx, 0.3, bc.z + (0.2 if k % 2 == 0 else -0.2)), Color(0.25, 0.5, 0.22))
			_deco(Vector3(0.2, 0.15, 0.2), Vector3(fx, 0.52, bc.z + (0.2 if k % 2 == 0 else -0.2)), FLOWERS[(k + (0 if s < 0 else 2)) % FLOWERS.size()])
	_deco(Vector3(0.1, 1.1, 0.1), Vector3(mid + 2.6, 0.55, fz - 0.4), Color(0.25, 0.25, 0.27))
	_deco(Vector3(0.45, 0.35, 0.6), Vector3(mid + 2.6, 1.25, fz - 0.4), Color(0.15, 0.3, 0.2))
	_deco(Vector3(0.8, 0.06, 2.2), Vector3(mid, 0.05, fz + 1.3), Color(0.75, 0.72, 0.68))
	# --- Windows on the sides and the back (glass, frame and sill, inside and out)
	var wins := [[Vector3(xa, 1.9, split + 3.0), true, 2.0], [Vector3(xb, 1.9, zb - 2.6), true, 1.8],
		[Vector3(xa + 7.5, 1.9, zb), false, 2.0], [Vector3(mid - 3.0, 1.9, za + 0.0), false, 0.0]]
	for wn in wins:
		var c: Vector3 = wn[0]
		var on_x: bool = wn[1]
		var ww: float = wn[2]
		if ww <= 0.0:
			continue
		for side in [-1.0, 1.0]:
			var off := Vector3(side * 0.22, 0, 0) if on_x else Vector3(0, 0, side * 0.22)
			var gsz := Vector3(0.04, 1.3, ww) if on_x else Vector3(ww, 1.3, 0.04)
			_deco(gsz, c + off, glass)
			var fr := Vector3(0.08, 0.1, ww + 0.2) if on_x else Vector3(ww + 0.2, 0.1, 0.08)
			_deco(fr, c + off * 1.15 + Vector3(0, 0.7, 0), Color(0.3, 0.3, 0.32))
			_deco(fr, c + off * 1.15 + Vector3(0, -0.7, 0), Color(0.3, 0.3, 0.32))
	# Wall lamps on the back
	for lx in [xa + 4.5, mid + 4.5]:
		_deco(Vector3(0.25, 0.35, 0.2), Vector3(lx, 2.7, zb + 0.32), warm, true)
	# --- Living room: a bookshelf, a floor lamp, a rug pattern
	var shelf := Vector3(xa + 8.7, 0, split - 0.32)
	_solid(Vector3(2.2, 2.2, 0.4), shelf + Vector3(0, 1.1, 0), wood.darkened(0.15))
	var book_c := [Color(0.7, 0.15, 0.15), Color(0.15, 0.3, 0.6), Color(0.9, 0.8, 0.3), Color(0.2, 0.5, 0.3), Color(0.9, 0.9, 0.85), Color(0.4, 0.25, 0.5)]
	for row in 4:
		_deco(Vector3(2.1, 0.05, 0.42), shelf + Vector3(0, 0.3 + row * 0.5, -0.02), wood)
		var bx := -0.95
		var k := 0
		while bx < 0.9:
			var bw: float = 0.08 + float((row * 7 + k * 3) % 4) * 0.025
			var bh: float = 0.3 + float((row + k) % 3) * 0.05
			_deco(Vector3(bw, bh, 0.3), shelf + Vector3(bx + bw * 0.5, 0.33 + row * 0.5 + bh * 0.5, -0.06), book_c[(row * 5 + k) % book_c.size()])
			bx += bw + 0.015
			k += 1
			if k % 9 == 8:
				bx += 0.25     # a gap, and a little vase
				_deco(Vector3(0.12, 0.22, 0.12), shelf + Vector3(bx - 0.13, 0.44 + row * 0.5, -0.06), Color(0.2, 0.55, 0.6))
	var fl := Vector3(xa + 6.6, 0, za + 6.0)
	_deco(Vector3(0.05, 1.6, 0.05), fl + Vector3(0, 0.8, 0), Color(0.2, 0.2, 0.22))
	_deco(Vector3(0.45, 0.35, 0.45), fl + Vector3(0, 1.7, 0), Color(1, 0.93, 0.78), true)
	_deco(Vector3(0.35, 0.04, 0.35), fl + Vector3(0, 0.03, 0), Color(0.2, 0.2, 0.22))
	_deco(Vector3(4.2, 0.035, 0.25), Vector3(xa + 4.5, 0.08, za + 2.2), Color(0.8, 0.8, 0.82))
	_deco(Vector3(4.2, 0.035, 0.25), Vector3(xa + 4.5, 0.08, za + 4.8), Color(0.8, 0.8, 0.82))
	# --- Dining: plates and glasses, a wine rack
	for k in 3:
		for s in [-1.0, 1.0]:
			_deco(Vector3(0.32, 0.02, 0.32), dt + Vector3(-1.0 + k, 0.8, s * 0.42), Color(0.97, 0.97, 0.97))
			_deco(Vector3(0.06, 0.16, 0.06), dt + Vector3(-0.75 + k, 0.87, s * 0.3), Color(0.85, 0.9, 0.95))
	var rack := Vector3(xb - 3.2, 0, split - 0.3)
	_solid(Vector3(1.4, 1.9, 0.4), rack + Vector3(0, 0.95, 0), wood.darkened(0.25))
	for r in 5:
		for c in 5:
			_deco(Vector3(0.12, 0.12, 0.05), rack + Vector3(-0.5 + c * 0.25, 0.3 + r * 0.32, -0.21), Color(0.35, 0.05, 0.1) if (r + c) % 3 != 0 else Color(0.15, 0.3, 0.12))
	# --- Bedroom: a dresser with a mirror, an armchair with a reading lamp
	var dr := Vector3(mid - 0.45, 0, split + 3.2)
	_solid(Vector3(0.55, 0.9, 1.6), dr + Vector3(0, 0.45, 0), Color(0.92, 0.9, 0.85))
	for k in 3:
		_deco(Vector3(0.04, 0.02, 1.4), dr + Vector3(-0.28, 0.2 + k * 0.28, 0), Color(0.7, 0.6, 0.4))
	_deco(Vector3(0.05, 1.0, 0.8), dr + Vector3(0.18, 1.6, 0), Color(0.75, 0.85, 0.9), true)
	_deco(Vector3(0.07, 1.1, 0.9), dr + Vector3(0.21, 1.6, 0), Color(0.7, 0.6, 0.4))
	_chair(Vector3(xa + 7.0, 0, split + 1.3), PI * 0.75, Color(0.75, 0.2, 0.25))
	_deco(Vector3(0.05, 1.4, 0.05), Vector3(xa + 7.9, 0.7, split + 0.8), Color(0.2, 0.2, 0.22))
	_deco(Vector3(0.35, 0.3, 0.35), Vector3(xa + 7.9, 1.5, split + 0.8), Color(1, 0.9, 0.75), true)
	# --- Kitchen: a hob and range hood, wall cabinets, a sink, stools at the island, pendant lights
	var hob := Vector3(mid + 2.4, 1.0, zb - 0.6)
	_deco(Vector3(0.9, 0.03, 0.55), hob, Color(0.08, 0.08, 0.09))
	for k in 4:
		_deco(Vector3(0.18, 0.035, 0.18), hob + Vector3(-0.22 + (k % 2) * 0.44, 0.01, -0.13 + (k / 2) * 0.26), Color(0.35, 0.1, 0.08))
	_deco(Vector3(1.0, 0.45, 0.6), hob + Vector3(0, 1.3, 0.05), Color(0.75, 0.77, 0.8))
	_deco(Vector3(0.35, 1.2, 0.3), hob + Vector3(0, 2.1, 0.15), Color(0.75, 0.77, 0.8))
	_deco(Vector3(xb - mid - 4.4, 0.7, 0.35), Vector3((mid + 3.2 + xb - 1.2) * 0.5, 2.1, zb - 0.38), Color(0.92, 0.92, 0.9))
	_deco(Vector3(0.5, 0.04, 0.8), Vector3(xb - 0.6, 0.98, zb - 2.6), Color(0.6, 0.62, 0.65))
	_deco(Vector3(0.05, 0.35, 0.05), Vector3(xb - 0.25, 1.15, zb - 2.6), Color(0.8, 0.8, 0.82))
	_deco(Vector3(0.25, 0.05, 0.05), Vector3(xb - 0.37, 1.32, zb - 2.6), Color(0.8, 0.8, 0.82))
	for sx in [mid + 3.9, mid + 5.1]:
		var st := Vector3(sx, 0, zb - 3.75)
		_deco(Vector3(0.06, 0.7, 0.06), st + Vector3(0, 0.35, 0), Color(0.2, 0.2, 0.22))
		_deco(Vector3(0.42, 0.08, 0.42), st + Vector3(0, 0.74, 0), Color(0.3, 0.3, 0.32))
		_seat(st, _facing(Vector3(0, 0, 1)), 0.78)
		_deco(Vector3(0.02, 1.0, 0.02), Vector3(sx, h - 0.5, zb - 2.8), Color(0.2, 0.2, 0.22))
		_deco(Vector3(0.3, 0.25, 0.3), Vector3(sx, h - 1.1, zb - 2.8), warm, true)
	# --- Out the back: decking, a dining table, a diving board, pool steps and
	# lights, a flamingo float, string lights, a barbecue on the go
	_deco(Vector3(xb - xa, 0.06, 1.0), Vector3(mid, 0.04, zb + 0.7), wood.lightened(0.1))
	var od := Vector3(x0 + 21.5, 0, z0 + 17.6)
	_solid(Vector3(2.0, 0.75, 0.9), od + Vector3(0, 0.375, 0), Color(0.92, 0.92, 0.9))
	for k in 2:
		for s in [-1.0, 1.0]:
			_chair(od + Vector3(-0.5 + k, 0, s * 0.8), 0.0 if s > 0.0 else PI, Color(0.3, 0.3, 0.32))
	_deco(Vector3(0.4, 0.3, 0.4), od + Vector3(0, 0.9, 0), Color(0.9, 0.6, 0.2))
	var board := pool + Vector3(-5.0, 0, 0)
	_solid(Vector3(0.8, 0.5, 0.8), board + Vector3(-1.0, 0.25, 0), Color(0.85, 0.85, 0.88))
	_deco(Vector3(2.4, 0.08, 0.5), board + Vector3(0.3, 0.55, 0), Color(0.2, 0.55, 0.85))
	for k in 3:
		_deco(Vector3(0.45, 0.04, 1.6), pool + Vector3(4.75 - k * 0.45, 0.12 - k * 0.0, 0), Color(0.85, 0.95, 1.0))
	for s in [-1.0, 1.0]:
		for k in 3:
			_deco(Vector3(0.2, 0.06, 0.04), pool + Vector3(-3.0 + k * 3.0, 0.1, s * 2.32), Color(0.7, 0.95, 1.0), true)
	var fla := pool + Vector3(1.5, 0.16, 0.6)
	for a in 6:
		var d := Vector3(cos(a * TAU / 6.0), 0, sin(a * TAU / 6.0)) * 0.5
		_deco(Vector3(0.35, 0.18, 0.35), fla + d, Color(1.0, 0.5, 0.7))
	_deco(Vector3(0.15, 0.7, 0.15), fla + Vector3(0.5, 0.4, 0), Color(1.0, 0.5, 0.7))
	_deco(Vector3(0.3, 0.15, 0.15), fla + Vector3(0.62, 0.8, 0), Color(1.0, 0.5, 0.7))
	_deco(Vector3(0.12, 0.08, 0.1), fla + Vector3(0.8, 0.77, 0), Color(0.1, 0.1, 0.1))
	var sl := z0 + 19.2
	for s in [-1.0, 1.0]:
		_deco(Vector3(0.1, 3.2, 0.1), Vector3(mid + s * 11.0, 1.6, sl), Color(0.25, 0.22, 0.2))
	for k in 23:
		var t := float(k) / 22.0
		_deco(Vector3(0.14, 0.18, 0.14), Vector3(mid - 11.0 + t * 22.0, 3.05 - sin(t * PI) * 0.45, sl), warm, true)
	_deco(Vector3(1.0, 0.04, 0.5), Vector3(x0 + 4.0, 0.92, z0 + 24.5), Color(0.35, 0.35, 0.37))
	_deco(Vector3(0.8, 0.03, 0.4), Vector3(x0 + 4.0, 0.9, z0 + 24.5), Color(1.0, 0.4, 0.1), true)
	_deco(Vector3(1.0, 0.5, 0.06), Vector3(x0 + 4.0, 1.15, z0 + 24.78), Color(0.2, 0.2, 0.22))
	# Garden: stepping stones round the pool, flower pots by the hot tub
	for k in 5:
		_deco(Vector3(0.7, 0.05, 0.7), Vector3(x0 + 19.0 + (k % 2) * 0.4, 0.03, z0 + 19.0 + k * 1.4), Color(0.75, 0.72, 0.68))
	for p in [tub + Vector3(-1.8, 0, -1.4), tub + Vector3(1.8, 0, -1.4)]:
		_deco(Vector3(0.6, 0.5, 0.6), p + Vector3(0, 0.25, 0), Color(0.75, 0.45, 0.3))
		_deco(Vector3(0.7, 0.4, 0.7), p + Vector3(0, 0.7, 0), Color(0.25, 0.5, 0.25))
		_deco(Vector3(0.25, 0.2, 0.25), p + Vector3(0, 0.95, 0), FLOWERS[0])


# ---------------------------------------------------------------- Cubeburg Aviation

## The plane shop just inside the airfield's main entrance: a showroom with
## a model plane, posters and a counter; bought planes wait on the apron behind.
func _plane_shop() -> void:
	var r := PLANE_SHOP
	var xa := r.position.x
	var za := r.position.y
	var xb := r.end.x
	var zb := r.end.y
	var cx := (xa + xb) * 0.5
	var blue := Color(0.15, 0.3, 0.6)
	_room(xa, za, xb, zb, 5.0, "n", 3.0, 3.0, Color(0.92, 0.93, 0.95), blue, Color(0.82, 0.82, 0.8))
	_deco(Vector3(xb - xa + 4.0, 0.04, 6.2), Vector3(cx, 0.02, za - 3.0), Color(0.55, 0.55, 0.52))
	for s in [-1.0, 1.0]:
		_deco(Vector3(7.0, 2.6, 0.06), Vector3(cx + s * 6.0, 1.7, za - 0.23), Color(0.6, 0.78, 0.92), true)
	_deco(Vector3(xb - xa, 1.0, 0.3), Vector3(cx, 4.4, za - 0.4), blue)
	_sign("CUBEBURG AVIATION", Vector3(cx, 4.45, za - 0.58), PI, 90, Color(1, 1, 1), 0.013)
	_sign("PLANES FOR SALE", Vector3(cx, 3.35, za - 0.3), PI, 46, Color(1, 0.85, 0.3), 0.012)
	# Showroom: a model plane on a plinth, posters with the planes, a counter
	var mp := Vector3(cx, 0, za + 6.0)
	_solid(Vector3(2.0, 0.8, 2.0), mp + Vector3(0, 0.4, 0), Color(0.3, 0.3, 0.33))
	_deco(Vector3(3.2, 0.55, 0.55), mp + Vector3(0, 1.6, 0), Color(0.95, 0.95, 0.95))
	_deco(Vector3(0.6, 0.08, 4.4), mp + Vector3(0.3, 1.9, 0), Color(0.85, 0.2, 0.15))
	_deco(Vector3(0.4, 0.6, 0.06), mp + Vector3(-1.5, 2.0, 0), Color(0.85, 0.2, 0.15))
	_deco(Vector3(0.3, 0.06, 1.4), mp + Vector3(-1.5, 1.65, 0), Color(0.85, 0.2, 0.15))
	_deco(Vector3(0.06, 0.8, 0.12), mp + Vector3(1.65, 1.6, 0), Color(0.15, 0.15, 0.15))
	_deco(Vector3(0.12, 0.6, 0.12), mp + Vector3(0, 1.0, 0), Color(0.6, 0.6, 0.62))
	var names := [["TRAINER", Color(0.95, 0.75, 0.2)], ["TOURER", Color(0.2, 0.5, 0.9)], ["SPORT", Color(0.85, 0.2, 0.2)]]
	for k in 3:
		var pp := Vector3(xa + 4.0 + k * 7.0, 2.3, zb - 0.24)
		_deco(Vector3(3.0, 1.8, 0.04), pp, names[k][1])
		_deco(Vector3(2.0, 0.3, 0.02), pp + Vector3(0, 0.1, -0.04), Color(1, 1, 1))
		_sign(names[k][0], pp + Vector3(0, -0.55, -0.06), PI, 48, Color(1, 1, 1), 0.01)
	_solid(Vector3(4.0, 1.05, 0.8), Vector3(xb - 4.0, 0.52, zb - 2.6), blue)
	_deco(Vector3(4.1, 0.06, 0.9), Vector3(xb - 4.0, 1.07, zb - 2.6), Color(0.9, 0.9, 0.9))
	_deco(Vector3(0.6, 0.45, 0.05), Vector3(xb - 4.5, 1.35, zb - 2.5), Color(0.3, 0.8, 1.0), true)
	_plant(Vector3(xa + 0.8, 0, za + 1.0), 1.3)
	_plant(Vector3(xb - 0.8, 0, za + 1.0), 1.3)
	for k in 2:
		_lamp_inside(Vector3(xa + 6.0 + k * 10.0, 4.3, (za + zb) * 0.5), 1.3, Color(1, 0.97, 0.92), 12.0)
	# The apron behind, with two numbered stands
	_deco(Vector3(xb - xa + 14.0, 0.04, 30.0), Vector3(cx + 5.0, 0.02, zb + 16.0), Color(0.55, 0.55, 0.52))
	plane_shop_spots = []
	for k in 2:
		var sp := Vector3(cx + 2.0, 0.05, zb + 9.0 + k * 14.0)
		plane_shop_spots.append(sp)
		_deco(Vector3(9.0, 0.06, 0.3), sp + Vector3(0, 0.0, -5.5), Color(0.95, 0.8, 0.15))
		var num := _sign("%d" % (k + 1), sp + Vector3(-4.0, 0.07, 0), 0.0, 200, Color(0.95, 0.8, 0.15), 0.01)
		num.rotation = Vector3(-PI / 2, 0, 0)


# ---------------------------------------------------------------- street dealers and the maps

func _dealer_posts() -> void:
	dealer_posts = []
	for c in DEALER_CORNERS:
		dealer_posts.append([intersection(c) + Vector3(7.6, 0, 7.6), PI * 0.75])


## Everything the minimap and the big map (M) mark.
func _landmarks() -> void:
	landmarks.append({"kind": "police", "pos": station_door, "name": "Police station"})
	landmarks.append({"kind": "cars", "pos": Vector3(DEALER_BLOCK.x * B + 20.0, 0, DEALER_BLOCK.y * B + 20.0), "name": "Cubeburg Motors"})
	landmarks.append({"kind": "clinic", "pos": corner_pos(CLINIC), "name": "Clinic"})
	landmarks.append({"kind": "prison", "pos": PRISON_GATE, "name": "Prison"})
	landmarks.append({"kind": "planes", "pos": Vector3(PLANE_SHOP.get_center().x, 0, PLANE_SHOP.position.y), "name": "Cubeburg Aviation"})
	landmarks.append({"kind": "hangar", "pos": Vector3(HANGAR_RECT.position.x, 0, HANGAR_RECT.get_center().y), "name": "Private hangar"})
	landmarks.append({"kind": "chop", "pos": Vector3(CHOP.get_center().x, 0, CHOP.end.y), "name": "Rusty's Auto"})
	landmarks.append({"kind": "stash", "pos": Vector3(STASH.get_center().x, 0, STASH.end.y), "name": "Dealers' stash (heist, guarded)"})
	landmarks.append({"kind": "base", "pos": Vector3(GATE_X, 0, BASE_Z), "name": "Air base"})
	for i in properties.size():
		landmarks.append({"kind": "property", "pos": properties[i].door, "name": properties[i].name, "i": i})
	for d in dealer_posts:
		landmarks.append({"kind": "drugs", "pos": d[0], "name": "Drug dealer"})


# ---------------------------------------------------------------- Rusty's Auto (the chop shop)

## A run-down garage on the grass north of the city, door to the south. Drive
## a stolen car in (or onto the yard in front) and Rusty pays a little for it,
## no questions asked (story.gd). Grimy walls, a car lift, a half stripped car,
## tyres, oil drums and a hand-painted CASH FOR CARS board by the road.
## The dealers' stash: a fenced yard with a gate on the road, a shed at the
## back with the crates of product, a container and a floodlight. Armed
## guards (heists.gd) watch it.
func _dealer_stash() -> void:
	var xa := STASH.position.x
	var xb := STASH.end.x
	var za := STASH.position.y
	var zb := STASH.end.y
	var mid := (xa + xb) * 0.5
	var fence := Color(0.55, 0.57, 0.58)
	_deco(Vector3(xb - xa, 0.05, zb - za), Vector3(mid, 0.025, (za + zb) * 0.5), Color(0.38, 0.37, 0.35))
	_deco(Vector3(8.0, 0.05, 2.0), Vector3(mid, 0.03, zb + 1.0), Color(0.38, 0.37, 0.35))
	# Fence: posts, rails and an invisible wall; the gate on the south side
	var gate := 7.0
	var runs := [[Vector3(xa, 0, za), Vector3(xb, 0, za)], [Vector3(xa, 0, za), Vector3(xa, 0, zb)], [Vector3(xb, 0, za), Vector3(xb, 0, zb)],
		[Vector3(xa, 0, zb), Vector3(mid - gate / 2, 0, zb)], [Vector3(mid + gate / 2, 0, zb), Vector3(xb, 0, zb)]]
	for r in runs:
		var a: Vector3 = r[0]
		var b: Vector3 = r[1]
		var len := a.distance_to(b)
		var c := (a + b) * 0.5
		var along_x := absf(b.x - a.x) > 0.1
		_collider(Vector3(len if along_x else 0.15, 2.6, 0.15 if along_x else len), c + Vector3.UP * 1.3)
		for y in [0.4, 1.3, 2.3]:
			_deco(Vector3(len if along_x else 0.06, 0.06, 0.06 if along_x else len), c + Vector3.UP * y, fence)
		_deco(Vector3(len if along_x else 0.03, 1.9, 0.03 if along_x else len), c + Vector3.UP * 1.35, Color(0.48, 0.5, 0.5, 1.0))
		for k in int(len / 3.0) + 1:
			_deco(Vector3(0.1, 2.6, 0.1), a.lerp(b, k * 3.0 / len) + Vector3.UP * 1.3, fence.darkened(0.3))
	# Razor wire on top
	_deco(Vector3(xb - xa, 0.25, 0.25), Vector3(mid, 2.75, za), Color(0.7, 0.7, 0.72))
	# The shed at the back: open front, crates inside
	var sh := Rect2(mid - 7.0, za + 2.0, 14.0, 10.0)
	var h := 4.0
	var wall := Color(0.4, 0.36, 0.32)
	_solid(Vector3(sh.size.x, h, 0.4), Vector3(mid, h * 0.5, sh.position.y), wall)
	_solid(Vector3(0.4, h, sh.size.y), Vector3(sh.position.x, h * 0.5, sh.get_center().y), wall)
	_solid(Vector3(0.4, h, sh.size.y), Vector3(sh.end.x, h * 0.5, sh.get_center().y), wall)
	_solid(Vector3(4.0, h, 0.4), Vector3(sh.position.x + 2.0, h * 0.5, sh.end.y), wall)
	_solid(Vector3(4.0, h, 0.4), Vector3(sh.end.x - 2.0, h * 0.5, sh.end.y), wall)
	_solid(Vector3(sh.size.x + 0.6, 0.3, sh.size.y + 0.6), Vector3(mid, h + 0.15, sh.get_center().y), Color(0.28, 0.27, 0.27))
	_deco(Vector3(10.0, 1.2, 0.15), Vector3(mid, h + 0.9, sh.end.y + 0.1), Color(0.18, 0.17, 0.16))
	var sg := _sign("B&A WAREHOUSING", Vector3(mid, h + 0.9, sh.end.y + 0.2), 0.0, 70, Color(0.85, 0.8, 0.7), 0.012)
	sg.outline_size = 8
	_lamp_inside(Vector3(mid, h - 0.6, sh.get_center().y), 1.4, Color(1.0, 0.85, 0.6), 12.0)
	stash_spot = Vector3(mid, 0, sh.position.y + 2.2)
	stash_crates = Node3D.new()
	add_child(stash_crates)
	for k in 9:
		var cp := stash_spot + Vector3(-3.0 + (k % 5) * 1.5, 0.45 + floorf(k / 5.0) * 0.9, -0.6 + floorf(k / 5.0) * 0.2)
		Game.box(Vector3(1.2, 0.85, 1.0), cp, Color(0.55, 0.42, 0.25), stash_crates)
		Game.box(Vector3(0.9, 0.1, 0.7), cp + Vector3(0, 0.45, 0), Color(0.92, 0.92, 0.88), stash_crates)
	_solid(Vector3(3.0, 0.9, 1.2), stash_spot + Vector3(3.6, 0.45, 2.5), Color(0.3, 0.3, 0.32))   # a table
	for k in 6:
		_deco(Vector3(0.3, 0.12, 0.2), stash_spot + Vector3(2.6 + k * 0.35, 0.96, 2.5), Color(0.95, 0.95, 0.9))
	# A container and the dealers' van in the yard, a floodlight on a pole
	_solid(Vector3(2.5, 2.6, 6.0), Vector3(xa + 3.0, 1.3, za + 20.0), Color(0.6, 0.18, 0.12))
	for k in 8:
		_deco(Vector3(2.55, 2.3, 0.08), Vector3(xa + 3.0, 1.3, za + 17.3 + k * 0.75), Color(0.5, 0.14, 0.1))
	_solid(Vector3(2.0, 2.2, 5.0), Vector3(xb - 4.0, 1.1, za + 22.0), Color(0.85, 0.85, 0.82))
	_deco(Vector3(1.8, 0.9, 0.06), Vector3(xb - 4.0, 1.5, za + 19.48), Color(0.15, 0.18, 0.22))
	_deco(Vector3(0.2, 6.0, 0.2), Vector3(xb - 1.5, 3.0, zb - 1.5), Color(0.3, 0.3, 0.3))
	_deco(Vector3(0.8, 0.4, 0.5), Vector3(xb - 1.9, 6.0, zb - 1.9), Color(1.0, 0.95, 0.8), true)
	stash_posts = [
		[Vector3(mid - 5.0, 0, zb - 1.5), PI], [Vector3(mid + 5.0, 0, zb - 1.5), PI],
		[Vector3(mid - 6.0, 0, sh.end.y + 3.0), PI * 0.85], [Vector3(mid + 4.5, 0, sh.end.y + 6.0), PI * 1.2],
	]


func _chop_shop() -> void:
	var xa := CHOP.position.x
	var xb := CHOP.end.x
	var za := CHOP.position.y
	var zb := CHOP.end.y
	var mid := (xa + xb) * 0.5
	var h := 5.0
	var door_w := 9.0
	var door_h := 4.2
	var wall := Color(0.52, 0.5, 0.44)
	var grime := Color(0.3, 0.29, 0.26)
	var rust := Color(0.5, 0.32, 0.2)
	# Yard: cracked concrete with oil stains, from the road up to the door
	_deco(Vector3(xb - xa + 4.0, 0.05, 20.0), Vector3(mid, 0.025, zb + 9.5), Color(0.42, 0.41, 0.39))
	for k in 6:
		_deco(Vector3(1.4 + fmod(k * 0.7, 1.2), 0.06, 1.0 + fmod(k * 0.9, 1.1)), Vector3(xa + 3.0 + k * 3.4, 0.03, zb + 2.0 + fmod(k * 5.3, 14.0)), Color(0.14, 0.14, 0.15))
	# The building
	_deco(Vector3(xb - xa, 0.06, zb - za), Vector3(mid, 0.03, (za + zb) * 0.5), Color(0.36, 0.36, 0.35))
	_solid(Vector3(xb - xa + 0.6, 0.4, zb - za + 0.6), Vector3(mid, h + 0.2, (za + zb) * 0.5), Color(0.3, 0.3, 0.32))
	_solid(Vector3(xb - xa, h, 0.4), Vector3(mid, h * 0.5, za), wall)
	_solid(Vector3(0.4, h, zb - za), Vector3(xa, h * 0.5, (za + zb) * 0.5), wall)
	_solid(Vector3(0.4, h, zb - za), Vector3(xb, h * 0.5, (za + zb) * 0.5), wall)
	var part := (xb - xa - door_w) * 0.5
	_solid(Vector3(part, h, 0.4), Vector3(xa + part * 0.5, h * 0.5, zb), wall)
	_solid(Vector3(part, h, 0.4), Vector3(xb - part * 0.5, h * 0.5, zb), wall)
	_solid(Vector3(door_w, h - door_h, 0.4), Vector3(mid, (h + door_h) * 0.5, zb), wall)
	# Dirt streaks, a rolled-up shutter and rust patches on the front
	_deco(Vector3(door_w + 0.2, 0.5, 0.5), Vector3(mid, door_h + 0.25, zb + 0.1), Color(0.42, 0.44, 0.45))
	for k in 5:
		_deco(Vector3(0.5 + fmod(k * 0.4, 0.6), 0.9 + fmod(k * 0.7, 1.4), 0.05), Vector3(xa + 1.0 + k * (part - 1.0) / 2.0 + (0.0 if k < 3 else door_w), 0.8 + fmod(k * 1.3, 2.0), zb + 0.23), grime)
	_deco(Vector3(xb - xa + 0.6, 0.3, 0.6), Vector3(mid, h + 0.35, zb + 0.1), rust)
	# Name over the door and a board by the road
	# A faded board on the roof with the name
	_deco(Vector3(13.0, 1.7, 0.2), Vector3(mid, h + 1.25, zb - 0.6), Color(0.22, 0.2, 0.18))
	for s in [-1.0, 1.0]:
		_deco(Vector3(0.18, 1.2, 0.18), Vector3(mid + s * 5.5, h + 0.6, zb - 0.8), Color(0.3, 0.3, 0.3))
	var name_s := _sign("RUSTY'S AUTO REPAIR", Vector3(mid, h + 1.25, zb - 0.45), 0.0, 90, Color(0.95, 0.75, 0.3), 0.012)
	name_s.outline_size = 14
	for s in [-1.0, 1.0]:
		_deco(Vector3(0.15, 2.6, 0.15), Vector3(xb + 2.2 + s * 1.6, 1.3, zb + 15.0), Color(0.35, 0.27, 0.18))
	_deco(Vector3(4.0, 1.6, 0.12), Vector3(xb + 2.2, 2.2, zb + 15.0), Color(0.85, 0.82, 0.72))
	_sign("CASH FOR CARS
no papers needed", Vector3(xb + 2.2, 2.2, zb + 15.08), 0.0, 72, Color(0.75, 0.1, 0.08), 0.01)
	# Inside: fluorescent tubes, a two-post lift with a car up on it
	for x in [mid - 5.0, mid + 5.0]:
		_deco(Vector3(0.2, 0.08, 3.0), Vector3(x, h - 0.1, (za + zb) * 0.5), Color(0.95, 0.97, 1.0), true)
	_lamp_inside(Vector3(mid, h - 0.8, (za + zb) * 0.5), 1.6, Color(0.9, 0.95, 1.0), 16.0)
	var lift := Vector3(xa + 5.0, 0, za + 7.0)
	for s in [-1.0, 1.0]:
		_solid(Vector3(0.35, 3.6, 0.35), lift + Vector3(s * 1.6, 1.8, 0), Color(0.75, 0.35, 0.1))
		_deco(Vector3(0.12, 0.12, 2.6), lift + Vector3(s * 1.2, 1.7, 0), Color(0.3, 0.3, 0.3))
	_deco(Vector3(1.9, 0.6, 4.2), lift + Vector3(0, 2.1, 0), Color(0.2, 0.35, 0.55))         # the car up there
	_deco(Vector3(1.6, 0.5, 2.0), lift + Vector3(0, 2.6, 0.3), Color(0.18, 0.3, 0.5))
	for k in 4:
		_deco(Vector3(0.25, 0.65, 0.65), lift + Vector3(-0.85 if k < 2 else 0.85, 1.75, -1.4 if k % 2 == 0 else 1.4), Color(0.08, 0.08, 0.08))
	# A stripped car on blocks: no doors, no wheels, bonnet open
	var shell := Vector3(xb - 5.5, 0, za + 6.0)
	_solid(Vector3(1.9, 0.7, 4.4), shell + Vector3(0, 0.75, 0), Color(0.55, 0.12, 0.1))
	_deco(Vector3(1.6, 0.55, 2.0), shell + Vector3(0, 1.35, 0.3), Color(0.45, 0.1, 0.08))
	_deco(Vector3(1.7, 0.06, 1.2), shell + Vector3(0, 1.6, -1.9), Color(0.55, 0.12, 0.1), false, 0.0)
	for k in 4:
		_deco(Vector3(0.5, 0.4, 0.5), shell + Vector3(-0.7 if k < 2 else 0.7, 0.2, -1.4 if k % 2 == 0 else 1.4), Color(0.5, 0.5, 0.48))
	# Car doors and bumpers leaning on the wall, tyre stacks, oil drums
	for k in 4:
		_deco(Vector3(0.12, 1.1, 1.3), Vector3(xb - 0.35, 0.6, za + 11.0 + k * 0.4), [Color(0.55, 0.12, 0.1), Color(0.2, 0.35, 0.55), Color(0.9, 0.9, 0.88), Color(0.1, 0.1, 0.1)][k])
	for t in [Vector3(xa + 1.0, 0, za + 13.5), Vector3(xa + 2.0, 0, za + 14.2), Vector3(xb + 1.6, 0, zb + 3.0), Vector3(xa - 1.6, 0, zb + 5.0)]:
		for k in 4:
			_deco(Vector3(0.75, 0.24, 0.75), t + Vector3(0, 0.13 + k * 0.25, 0), Color(0.08, 0.08, 0.08))
	for d in [Vector3(xa + 1.0, 0, za + 1.0), Vector3(xa + 1.9, 0, za + 1.0), Vector3(xb + 1.5, 0, zb + 6.5)]:
		_solid(Vector3(0.6, 0.9, 0.6), d + Vector3(0, 0.45, 0), [Color(0.15, 0.3, 0.6), rust][int(d.x) % 2])
	# Workbench and a tool wall at the back
	_solid(Vector3(5.0, 0.9, 0.9), Vector3(mid + 2.0, 0.45, za + 0.7), Color(0.4, 0.3, 0.2))
	_deco(Vector3(5.0, 1.6, 0.06), Vector3(mid + 2.0, 1.9, za + 0.24), Color(0.25, 0.3, 0.28))
	for k in 9:
		_deco(Vector3(0.08, 0.35 + fmod(k * 0.13, 0.3), 0.05), Vector3(mid + 0.0 + k * 0.5, 1.9, za + 0.28), Color(0.7, 0.7, 0.72))
	_deco(Vector3(0.6, 0.5, 0.4), Vector3(mid + 1.0, 1.15, za + 0.7), Color(0.75, 0.1, 0.1))   # toolbox
	# A wreck out on the yard and a pile of scrap
	_solid(Vector3(1.9, 1.1, 4.3), Vector3(xa - 1.5, 0.55, zb + 11.0), Color(0.35, 0.3, 0.25))
	_deco(Vector3(1.5, 0.15, 1.8), Vector3(xa - 1.5, 1.2, zb + 11.3), Color(0.3, 0.25, 0.2), false, 0.3)
	for k in 7:
		_deco(Vector3(0.6 + fmod(k * 0.5, 1.0), 0.3, 0.4 + fmod(k * 0.3, 0.6)), Vector3(xb + 3.0 + fmod(k * 0.8, 2.0), 0.15 + floorf(k / 3.0) * 0.3, zb + 9.0 + fmod(k * 0.9, 2.0)), [rust, grime, Color(0.5, 0.5, 0.5)][k % 3], false, k * 0.6)
	chop_guy = [Vector3(mid + 1.5, 0, za + 2.4), PI]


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
