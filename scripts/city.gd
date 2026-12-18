extends Node3D
## Generates the city: a grid of roads, blocks of voxel buildings, parks,
## shops and an airfield to the east.

const VB = preload("res://scripts/voxel_building.gd")
const Store = preload("res://scripts/store.gd")

const B := 40.0          # distance between road centres
const NB := 8            # blocks per side
const ROAD_HALF := 6.0
const LANE := 3.0

const WALLS := [
	Color(0.82, 0.78, 0.7), Color(0.72, 0.42, 0.33), Color(0.55, 0.6, 0.66),
	Color(0.9, 0.86, 0.78), Color(0.62, 0.55, 0.48), Color(0.45, 0.5, 0.55),
	Color(0.85, 0.7, 0.5), Color(0.7, 0.74, 0.7), Color(0.95, 0.93, 0.9),
]
const GLASS := [Color(0.25, 0.4, 0.55), Color(0.3, 0.5, 0.6), Color(0.2, 0.3, 0.4), Color(0.45, 0.6, 0.65)]
const ROOFS := [Color(0.35, 0.35, 0.38), Color(0.5, 0.5, 0.5), Color(0.3, 0.33, 0.3)]
const SHOPS := [
	["Quik Mart", Vector2i(300, 800)], ["Corner Deli", Vector2i(200, 600)],
	["Gold & Gems", Vector2i(1200, 3000)], ["Burger Barn", Vector2i(250, 700)],
	["Liquor Lot", Vector2i(400, 1000)], ["Pawn Palace", Vector2i(600, 1500)],
	["Gas & Go", Vector2i(300, 900)], ["Cubeburg Savings", Vector2i(2000, 5000)],
]

var rng := RandomNumberGenerator.new()
var buildings: Array = []
var plane_spots: Array = []   # [position, yaw]
var _shop_i := 0


func generate(seed_value: int) -> void:
	rng.seed = seed_value
	_ground()
	for bx in NB:
		for bz in NB:
			_block(bx, bz)
	_markings()
	_airfield()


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


func destroy_sphere(pos: Vector3, r: float) -> int:
	var total := 0
	for b in buildings:
		if not is_instance_valid(b):
			continue
		if pos.x + r < b.aabb_min.x or pos.x - r > b.aabb_max.x:
			continue
		if pos.z + r < b.aabb_min.z or pos.z - r > b.aabb_max.z:
			continue
		if pos.y - r > b.aabb_max.y:
			continue
		total += b.destroy_sphere(pos, r)
	return total


# ---------------------------------------------------------------- pieces

func _static_box(size: Vector3, pos: Vector3, c: Color) -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = Game.L_WORLD
	sb.collision_mask = 0
	sb.position = pos
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	sb.add_child(cs)
	Game.box(size, Vector3.ZERO, c, sb)
	add_child(sb)


func _ground() -> void:
	# One big asphalt slab under everything (city + airfield)
	_static_box(Vector3(560, 1, 420), Vector3(230, -0.5, 160), Color(0.2, 0.2, 0.22))
	# Low concrete walls around the edge so cars don't drive off the world
	var c := Color(0.6, 0.6, 0.58)
	_static_box(Vector3(560, 2, 1), Vector3(230, 1, -50), c)
	_static_box(Vector3(560, 2, 1), Vector3(230, 1, 370), c)
	_static_box(Vector3(1, 2, 420), Vector3(-50, 1, 160), c)
	_static_box(Vector3(1, 2, 420), Vector3(510, 1, 160), c)
	# Grass outside the road grid
	var g := Color(0.33, 0.55, 0.3)
	Game.box(Vector3(560, 0.02, 44), Vector3(230, 0.01, -28), g, self)
	Game.box(Vector3(560, 0.02, 44), Vector3(230, 0.01, 348), g, self)
	Game.box(Vector3(44, 0.02, 332), Vector3(-28, 0.01, 160), g, self)


func _block(bx: int, bz: int) -> void:
	var x0 := bx * B + ROAD_HALF
	var z0 := bz * B + ROAD_HALF
	var w := B - ROAD_HALF * 2.0   # 28
	var center := Vector3(x0 + w * 0.5, 0, z0 + w * 0.5)
	var dist := Vector2(center.x, center.z).distance_to(Vector2(NB * B * 0.5, NB * B * 0.5)) / (NB * B * 0.6)
	var park := rng.randf() < 0.12 and not (bx == 4 and bz == 4)
	Game.box(Vector3(w, 0.05, w), center + Vector3(0, 0.025, 0), Color(0.62, 0.62, 0.6), self)
	if park:
		Game.box(Vector3(w - 6, 0.08, w - 6), center + Vector3(0, 0.04, 0), Color(0.35, 0.6, 0.3), self)
		for i in 7:
			_tree(center + Vector3(rng.randf_range(-9, 9), 0, rng.randf_range(-9, 9)))
		return
	# Lot area inside the sidewalk ring
	var lx := int(x0 + 3)
	var lz := int(z0 + 3)
	var lw := 22
	var lots: Array = []
	var layout := rng.randi_range(0, 2)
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
	var tall := lerpf(46.0, 10.0, clampf(dist, 0.0, 1.0))
	var shop_done := false
	for lot in lots:
		var sxz := Vector2i(lot.size.x - rng.randi_range(0, 2), lot.size.y - rng.randi_range(0, 2))
		var h := maxi(6, int(tall * rng.randf_range(0.5, 1.15)))
		var b := VB.new()
		b.position = Vector3(lot.position.x, 0, lot.position.y)
		add_child(b)
		b.setup(Vector3i(sxz.x, h, sxz.y), WALLS[rng.randi() % WALLS.size()],
			GLASS[rng.randi() % GLASS.size()], ROOFS[rng.randi() % ROOFS.size()])
		b.index = buildings.size()
		buildings.append(b)
		# Buildings on the north edge of the block can hold a shop facing the street
		if not shop_done and lot.position.y == lz and rng.randf() < 0.55:
			shop_done = true
			_shop(b, sxz)


func _shop(b: Node3D, sxz: Vector2i) -> void:
	var info: Array = SHOPS[_shop_i % SHOPS.size()]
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
	Game.box(Vector3(7, 0.3, 1.4), b.position + Vector3(mid, 4.0, -0.7), Color(0.75, 0.15, 0.2), self)
	var s := Store.new()
	s.store_name = info[0]
	s.payout = info[1]
	s.w = (rx1 - rx0 + 1) * 0.5
	s.d = rz1 * 0.5
	s.position = b.position + Vector3((rx0 + rx1 + 1) * 0.25, 0, (1 + rz1 + 1) * 0.25)
	add_child(s)


func _tree(p: Vector3) -> void:
	var h := rng.randf_range(2.5, 4.0)
	_static_box(Vector3(0.6, h, 0.6), p + Vector3(0, h * 0.5, 0), Color(0.42, 0.3, 0.2))
	var leaf := Color(0.25, 0.5 + rng.randf() * 0.15, 0.22)
	Game.box(Vector3(3, 2.2, 3), p + Vector3(0, h + 0.9, 0), leaf, self)
	Game.box(Vector3(2, 1.2, 2), p + Vector3(0, h + 2.4, 0), leaf.lightened(0.1), self)


func _markings() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = Vector3(0.25, 0.03, 2.5)
	mm.mesh = bm
	var xforms: Array = []
	for k in NB + 1:
		for seg in NB:
			var start := seg * B + ROAD_HALF + 1.5
			var t := start
			while t < (seg + 1) * B - ROAD_HALF - 1.5:
				# along z (road at x = k*B) and along x (road at z = k*B)
				xforms.append(Transform3D(Basis(), Vector3(k * B, 0.02, t)))
				xforms.append(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(t, 0.02, k * B)))
				t += 5.0
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = Game.mat(Color(0.95, 0.8, 0.2))
	add_child(mmi)


func _airfield() -> void:
	var g := Color(0.36, 0.58, 0.3)
	Game.box(Vector3(170, 0.02, 400), Vector3(415, 0.01, 160), g, self)
	Game.box(Vector3(30, 0.04, 360), Vector3(395, 0.02, 160), Color(0.16, 0.16, 0.17), self)
	var z := -5.0
	while z < 335.0:
		Game.box(Vector3(0.6, 0.06, 6), Vector3(395, 0.03, z), Color(0.95, 0.95, 0.95), self)
		z += 14.0
	var lbl := Label3D.new()
	lbl.text = "CUBEBURG AIRFIELD"
	lbl.font_size = 160
	lbl.pixel_size = 0.03
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = Vector3(440, 18, 60)
	add_child(lbl)
	# Hangar
	var hb := VB.new()
	hb.position = Vector3(425, 0, 30)
	add_child(hb)
	hb.setup(Vector3i(24, 10, 26), Color(0.6, 0.62, 0.6), Color(0.3, 0.4, 0.45), Color(0.45, 0.2, 0.2))
	hb.index = buildings.size()
	buildings.append(hb)
	plane_spots = [
		[Vector3(395, 0, 10), PI],
		[Vector3(412, 0, 70), PI],
		[Vector3(412, 0, 110), PI],
	]


func lattice_n() -> int:
	return NB * 2
