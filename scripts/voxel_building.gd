extends StaticBody3D
## A destructible building made of 1 m voxels.
## Only faces that touch empty space are meshed. After damage, anything no
## longer connected to the ground breaks off and falls as a separate chunk.

const FallingChunk = preload("res://scripts/falling_chunk.gd")

# Colour slots
const EMPTY := 0
const WALL := 1
const GLASS := 2
const ROOF := 3
const CORE := 4
const SHOP := 5
const TRIM := 6
const INSIDE := 7

# Per face: normal, corner offset, edge u, edge v (u x v = -normal, Godot's clockwise front faces)
const FACES := [
	[Vector3i(1, 0, 0), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0), 0.86],
	[Vector3i(-1, 0, 0), Vector3(0, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1), 0.86],
	[Vector3i(0, 1, 0), Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1), 1.0],
	[Vector3i(0, -1, 0), Vector3(0, 0, 0), Vector3(0, 0, 1), Vector3(1, 0, 0), 0.6],
	[Vector3i(0, 0, 1), Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(1, 0, 0), 0.76],
	[Vector3i(0, 0, -1), Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(0, 1, 0), 0.76],
]

static var shared_mat: StandardMaterial3D

var sx := 1
var sy := 1
var sz := 1
var data := PackedByteArray()
var palette: Array = []
var mesh_inst: MeshInstance3D
var col_shape: CollisionShape3D
var dirty := false
var aabb_min := Vector3.ZERO
var aabb_max := Vector3.ZERO


func setup(size: Vector3i, wall: Color, glass: Color, roof: Color) -> void:
	sx = size.x
	sy = size.y
	sz = size.z
	palette = [Color(), wall, glass, roof, wall.darkened(0.45), Color(1.0, 0.85, 0.45), wall.lightened(0.2), Color(0.88, 0.85, 0.76)]
	data.resize(sx * sy * sz)
	for y in sy:
		for z in sz:
			for x in sx:
				var c := CORE
				var ex := x == 0 or x == sx - 1
				var ez := z == 0 or z == sz - 1
				if y == sy - 1:
					c = ROOF
				elif ex or ez:
					c = WALL
					var h := z if ex else x
					if y % 4 == 0 and y > 0:
						c = TRIM
					elif h % 3 == 1 and (y % 4 == 1 or y % 4 == 2) and not (ex and ez):
						c = GLASS
				data[_i(x, y, z)] = c
	collision_layer = Game.L_WORLD
	collision_mask = 0
	add_to_group("voxel")
	if shared_mat == null:
		shared_mat = StandardMaterial3D.new()
		shared_mat.vertex_color_use_as_albedo = true
		shared_mat.roughness = 0.9
	mesh_inst = MeshInstance3D.new()
	mesh_inst.material_override = shared_mat
	add_child(mesh_inst)
	col_shape = CollisionShape3D.new()
	add_child(col_shape)
	aabb_min = position
	aabb_max = position + Vector3(sx, sy, sz)
	rebuild()


## Paint a glowing shop window and door on the z = 0 face, ground floor.
func storefront(x0: int, x1: int) -> void:
	for y in range(1, 4):
		for x in range(maxi(x0, 1), mini(x1, sx - 1)):
			data[_i(x, y, 0)] = SHOP
	rebuild()


## Hollow out a ground-floor room (inclusive voxel ranges) with a door in the z = 0 wall.
func carve_room(x0: int, x1: int, z0: int, z1: int, h: int, dx0: int, dx1: int, dh: int) -> void:
	for y in range(0, h + 1):
		for z in range(z0 - 1, z1 + 2):
			for x in range(x0 - 1, x1 + 2):
				if not solid(x, y, z):
					continue
				var inside := x >= x0 and x <= x1 and z >= z0 and z <= z1 and y < h
				var shell := x == 0 or z == 0 or x == sx - 1 or z == sz - 1 or y == sy - 1
				if inside:
					data[_i(x, y, z)] = EMPTY
				elif not shell:
					data[_i(x, y, z)] = INSIDE
	for y in range(0, dh):
		for x in range(dx0, dx1 + 1):
			data[_i(x, y, 0)] = EMPTY
	rebuild()


func _i(x: int, y: int, z: int) -> int:
	return x + sx * (z + sz * y)


func solid(x: int, y: int, z: int) -> bool:
	if x < 0 or y < 0 or z < 0 or x >= sx or y >= sy or z >= sz:
		return false
	return data[_i(x, y, z)] != EMPTY


func _process(_delta: float) -> void:
	if dirty:
		dirty = false
		_collapse()
		rebuild()


static func build_arrays(d: PackedByteArray, w: int, h: int, dp: int, pal: Array, offset: Vector3) -> Array:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var faces := PackedVector3Array()
	for y in h:
		for z in dp:
			for x in w:
				var c: int = d[x + w * (z + dp * y)]
				if c == 0:
					continue
				var base: Color = pal[c]
				# Small per-voxel variation keeps big walls from looking flat
				var jitter := 1.0 - float((x * 7 + y * 13 + z * 5) % 5) * 0.025
				for f in FACES:
					var n: Vector3i = f[0]
					var nx := x + n.x
					var ny := y + n.y
					var nz := z + n.z
					if ny < 0:
						continue
					if nx >= 0 and ny >= 0 and nz >= 0 and nx < w and ny < h and nz < dp:
						if d[nx + w * (nz + dp * ny)] != 0:
							continue
					var p: Vector3 = Vector3(x, y, z) + f[1] + offset
					var u: Vector3 = f[2]
					var v: Vector3 = f[3]
					var col: Color = base * (f[4] * jitter)
					col.a = 1.0
					var s := verts.size()
					var p1 := p + u
					var p2 := p + u + v
					var p3 := p + v
					verts.append_array([p, p1, p2, p3])
					var nn := Vector3(n)
					norms.append_array([nn, nn, nn, nn])
					cols.append_array([col, col, col, col])
					idx.append_array([s, s + 1, s + 2, s, s + 2, s + 3])
					faces.append_array([p, p1, p2, p, p2, p3])
	return [verts, norms, cols, idx, faces]


func rebuild() -> void:
	var r := build_arrays(data, sx, sy, sz, palette, Vector3.ZERO)
	var verts: PackedVector3Array = r[0]
	if verts.is_empty():
		mesh_inst.mesh = null
		col_shape.shape = null
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = r[1]
	arr[Mesh.ARRAY_COLOR] = r[2]
	arr[Mesh.ARRAY_INDEX] = r[3]
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh_inst.mesh = am
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(r[4])
	col_shape.shape = shape


## Remove all voxels within radius r of a world point. Returns how many went.
func destroy_sphere(world_pos: Vector3, r: float) -> int:
	var lp := world_pos - global_position
	var x0 := maxi(0, floori(lp.x - r))
	var x1 := mini(sx - 1, ceili(lp.x + r))
	var y0 := maxi(0, floori(lp.y - r))
	var y1 := mini(sy - 1, ceili(lp.y + r))
	var z0 := maxi(0, floori(lp.z - r))
	var z1 := mini(sz - 1, ceili(lp.z + r))
	var removed := 0
	var r2 := r * r
	for y in range(y0, y1 + 1):
		for z in range(z0, z1 + 1):
			for x in range(x0, x1 + 1):
				var i := _i(x, y, z)
				var c: int = data[i]
				if c == EMPTY:
					continue
				var cp := Vector3(x + 0.5, y + 0.5, z + 0.5)
				if cp.distance_squared_to(lp) <= r2:
					data[i] = EMPTY
					removed += 1
					if randf() < 0.22:
						var push := (cp - lp).normalized() * randf_range(4, 10) + Vector3.UP * 4
						Game.debris(global_position + cp, palette[c], push, 0.7)
	if removed > 0:
		dirty = true
	return removed


## A bullet knocks out a single voxel.
func chip(hit_pos: Vector3, normal: Vector3) -> void:
	var lp := hit_pos - normal * 0.5 - global_position
	var x := floori(lp.x)
	var y := floori(lp.y)
	var z := floori(lp.z)
	if not solid(x, y, z):
		return
	var c: int = data[_i(x, y, z)]
	if c == CORE and randf() < 0.5:
		return
	data[_i(x, y, z)] = EMPTY
	Game.debris(global_position + Vector3(x, y, z) + Vector3.ONE * 0.5, palette[c], normal * 3 + Vector3.UP * 2, 0.5)
	dirty = true


## Flood fill from the ground; whatever is not reached breaks off and falls.
func _collapse() -> void:
	var n := data.size()
	var seen := PackedByteArray()
	seen.resize(n)
	var queue := PackedInt32Array()
	for z in sz:
		for x in sx:
			var i := _i(x, 0, z)
			if data[i] != EMPTY:
				seen[i] = 1
				queue.append(i)
	var head := 0
	var plane := sx * sz
	while head < queue.size():
		var i := queue[head]
		head += 1
		var x := i % sx
		var z := (i / sx) % sz
		var y := i / plane
		for k in 6:
			var j := -1
			if k == 0 and x > 0:
				j = i - 1
			elif k == 1 and x < sx - 1:
				j = i + 1
			elif k == 2 and z > 0:
				j = i - sx
			elif k == 3 and z < sz - 1:
				j = i + sx
			elif k == 4 and y > 0:
				j = i - plane
			elif k == 5 and y < sy - 1:
				j = i + plane
			if j >= 0 and seen[j] == 0 and data[j] != EMPTY:
				seen[j] = 1
				queue.append(j)
	if queue.size() == _count_solid():
		return
	# Move every unreached voxel into a falling chunk.
	var loose := PackedByteArray()
	loose.resize(n)
	var count := 0
	var lo := Vector3i(sx, sy, sz)
	var hi := Vector3i(-1, -1, -1)
	for i in n:
		if data[i] != EMPTY and seen[i] == 0:
			loose[i] = data[i]
			data[i] = EMPTY
			count += 1
			var p := Vector3i(i % sx, i / plane, (i / sx) % sz)
			lo = Vector3i(mini(lo.x, p.x), mini(lo.y, p.y), mini(lo.z, p.z))
			hi = Vector3i(maxi(hi.x, p.x), maxi(hi.y, p.y), maxi(hi.z, p.z))
	if count == 0:
		return
	var chunk := FallingChunk.new()
	get_parent().add_child(chunk)
	chunk.setup(loose, sx, sy, sz, palette, global_position, lo, hi + Vector3i.ONE, count)


func _count_solid() -> int:
	var c := 0
	for v in data:
		if v != EMPTY:
			c += 1
	return c
