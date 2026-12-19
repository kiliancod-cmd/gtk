extends StaticBody3D
## A destructible building made of half-metre voxels.
##
## The building is split into chunks of CH³ voxels, each with its own mesh and
## collision, so damage only rebuilds the chunks it touches. A chunk nobody has
## damaged is still a solid box, so it only meshes its outside and collides as
## a plain box. Support is checked on a coarse grid of 1 m cells: when a cell is
## emptied, anything no longer connected to the ground breaks off and falls.
## Each 1 m layer also has to carry the weight above it: when too much of a
## layer is gone, or what is left stands off to one side of the weight it holds,
## everything above it tips over towards the damage (see _check_stability).

const FallingChunk = preload("res://scripts/falling_chunk.gd")

const VS := 0.5          # voxel size in metres
const CH := 16           # chunk size in voxels

# Colour slots. AUTO means "work it out from the facade pattern".
const EMPTY := 0
const WALL := 1
const GLASS := 2
const ROOF := 3
const CORE := 4
const SHOP := 5
const TRIM := 6
const INSIDE := 7
const AUTO := 9

# Facade styles
const S_CLASSIC := 0     # pairs of windows on every floor
const S_RIBBON := 1      # long bands of glass
const S_NARROW := 2      # tall narrow windows
const S_CURTAIN := 3     # glass tower with mullions
const S_PLAIN := 4       # no windows (tanks, sheds, chimneys)
const S_HOUSE := 5       # small windows, trimmed corners
const S_ROOFING := 6     # all roof colour (stepped roofs)
const S_WAREHOUSE := 7   # roll-up doors, a row of high windows

# Per face: normal, corner offset, edge u, edge v (u x v = -normal, Godot's clockwise front faces), shade
const FACES := [
	[Vector3i(1, 0, 0), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0), 0.86],
	[Vector3i(-1, 0, 0), Vector3(0, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1), 0.86],
	[Vector3i(0, 1, 0), Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1), 1.0],
	[Vector3i(0, -1, 0), Vector3(0, 0, 0), Vector3(0, 0, 1), Vector3(1, 0, 0), 0.6],
	[Vector3i(0, 0, 1), Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(1, 0, 0), 0.76],
	[Vector3i(0, 0, -1), Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(0, 1, 0), 0.76],
]
const NEIGHBOURS := [Vector3i.ZERO, Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0),
	Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]

static var shared_mat: StandardMaterial3D
# Rebuild time shared by all buildings each frame, so a big blast is spread
# over a few frames instead of freezing the game
const FRAME_BUDGET_USEC := 7000
## While the city is being built: make no meshes yet. The city meshes every
## building at the end, on all the CPU cores at once (city.gd _mesh_buildings).
static var defer_mesh := false
var _pending: Array = []   # chunk mesh arrays worked out on a worker thread
static var _budget_frame := -1
static var _budget_used := 0

var index := -1           # position in city.buildings (the same on every computer)
var style := S_CLASSIC
var riders: Array = []    # smaller buildings standing on this one's roof
var fallen := false
var _rows := {}           # facade colours of a whole row, per face and floor line
var _rects := {}          # merged rectangles of wall pieces that repeat up the building
var paint_top := -1       # highest voxel row with a hand-painted colour (shop windows)
var sx := 2
var sy := 2
var sz := 2
var size_m := Vector3.ONE
var data := PackedByteArray()
var palette: Array = []
var aabb_min := Vector3.ZERO
var aabb_max := Vector3.ZERO
# Chunks
var ncx := 1
var ncy := 1
var ncz := 1
var touched := PackedByteArray()      # 1 = damaged or carved: mesh every voxel
var meshes: Array = []
var shapes: Array = []
var dirty := {}
# Coarse 1 m support grid: solid voxel count per 2x2x2 cell
var cw := 1
var chh := 1
var cd := 1
var ccount := PackedByteArray()
var cell_emptied := false
var emptied_cells := PackedInt32Array()
# Structure, per 1 m layer: solid cells before any damage and now, and the sums of
# their x and z (for the centre). Filled in at the first damage.
var layer_full := PackedInt32Array()
var layer_n := PackedInt32Array()
var layer_sx := PackedFloat32Array()
var layer_sz := PackedFloat32Array()
# Mesh being built
var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _ix := PackedInt32Array()
var _f := PackedVector3Array()


func setup(size: Vector3i, wall: Color, glass: Color, roof: Color, facade := S_CLASSIC) -> void:
	style = facade
	size_m = Vector3(size)
	sx = size.x * 2
	sy = size.y * 2
	sz = size.z * 2
	palette = [Color(), wall, glass, roof, wall.darkened(0.45), Color(1.0, 0.85, 0.45), wall.lightened(0.2), Color(0.88, 0.85, 0.76)]
	data.resize(sx * sy * sz)
	data.fill(AUTO)
	cw = size.x
	chh = size.y
	cd = size.z
	ccount.resize(cw * chh * cd)
	ccount.fill(8)
	collision_layer = Game.L_WORLD
	collision_mask = 0
	add_to_group("voxel")
	if shared_mat == null:
		shared_mat = StandardMaterial3D.new()
		shared_mat.vertex_color_use_as_albedo = true
		shared_mat.roughness = 0.9
	aabb_min = position
	aabb_max = position + size_m
	ncx = ceili(float(sx) / CH)
	ncy = ceili(float(sy) / CH)
	ncz = ceili(float(sz) / CH)
	var n := ncx * ncy * ncz
	touched.resize(n)
	touched.fill(0)
	for ci in n:
		var mi := MeshInstance3D.new()
		mi.material_override = shared_mat
		add_child(mi)
		meshes.append(mi)
		var cs := CollisionShape3D.new()
		add_child(cs)
		shapes.append(cs)
		if not defer_mesh:
			_rebuild_chunk(ci)


# ---------------------------------------------------------------- voxel access

func _i(x: int, y: int, z: int) -> int:
	return x + sx * (z + sz * y)


func solid(x: int, y: int, z: int) -> bool:
	if x < 0 or y < 0 or z < 0 or x >= sx or y >= sy or z >= sz:
		return false
	return data[_i(x, y, z)] != EMPTY


func _chunk_of(x: int, y: int, z: int) -> int:
	return (x / CH) + ncx * ((z / CH) + ncz * (y / CH))


## Colour slot of a solid voxel, working out the facade pattern for AUTO voxels.
func color_index(x: int, y: int, z: int) -> int:
	var v: int = data[_i(x, y, z)]
	if v != AUTO:
		return v
	return _auto_color(x, y, z)


## The colour a voxel has by default, from the building's facade style.
func _auto_color(x: int, y: int, z: int) -> int:
	if style == S_ROOFING:
		return ROOF
	var ex := x == 0 or x == sx - 1
	var ez := z == 0 or z == sz - 1
	if y == sy - 1:
		# A parapet around the roof
		return TRIM if (ex or ez) and style != S_PLAIN else ROOF
	if not (ex or ez):
		return CORE
	var fy := y % 8
	var h := z if ex else x
	var corner := ex and ez
	match style:
		S_RIBBON:
			if fy == 0 and y > 0:
				return TRIM
			if not corner and fy >= 3 and fy <= 6 and h % 12 != 0:
				return GLASS
		S_NARROW:
			if fy == 0 and y > 0:
				return TRIM
			if not corner and h % 4 == 2 and fy >= 2 and fy <= 6:
				return GLASS
		S_CURTAIN:
			if corner or h % 8 == 0:
				return TRIM
			return WALL if fy == 0 else GLASS
		S_PLAIN:
			pass
		S_HOUSE:
			if corner or (fy == 0 and y > 0):
				return TRIM
			var hh := h % 7
			if (hh == 3 or hh == 4) and fy >= 3 and fy <= 5:
				return GLASS
		S_WAREHOUSE:
			if y >= sy - 3:
				return TRIM
			if z == 0 and not ex and h % 16 >= 4 and h % 16 < 11 and y < 9:
				return CORE
			if y >= 13 and y <= 14 and h % 6 < 3 and not corner:
				return GLASS
		_:
			if fy == 0 and y > 0:
				return TRIM
			if corner:
				return WALL
			var h6 := h % 6
			if (h6 == 2 or h6 == 3) and fy >= 3 and fy <= 6:
				return GLASS
	return WALL


func _remove(x: int, y: int, z: int) -> void:
	var i := _i(x, y, z)
	if data[i] == EMPTY:
		return
	if layer_n.is_empty():
		_count_layers()
	data[i] = EMPTY
	var ci := (x >> 1) + cw * ((z >> 1) + cd * (y >> 1))
	ccount[ci] -= 1
	if ccount[ci] == 0:
		cell_emptied = true
		emptied_cells.append(ci)
		_cell_gone(ci)
	# This chunk, and any neighbouring chunk that can now see into the hole
	for o in NEIGHBOURS:
		var nx: int = x + o.x
		var ny: int = y + o.y
		var nz: int = z + o.z
		if nx < 0 or ny < 0 or nz < 0 or nx >= sx or ny >= sy or nz >= sz:
			continue
		var c := _chunk_of(nx, ny, nz)
		touched[c] = 1
		dirty[c] = true


func _paint(x: int, y: int, z: int, v: int) -> void:
	if solid(x, y, z):
		paint_top = maxi(paint_top, y)
		data[_i(x, y, z)] = v
		dirty[_chunk_of(x, y, z)] = true


# ---------------------------------------------------------------- shop rooms

## Glowing shop windows on the z = 0 face (voxel coordinates, inclusive).
func storefront(x0: int, x1: int, y0: int, y1: int) -> void:
	for y in range(y0, y1 + 1):
		for x in range(maxi(x0, 1), mini(x1, sx - 2) + 1):
			_paint(x, y, 0, SHOP)
	# (meshed together with the room, see carve_room)


## Hollow out a ground-floor room (inclusive voxel ranges) with a door in the z = 0 wall.
func carve_room(x0: int, x1: int, z0: int, z1: int, h: int, dx0: int, dx1: int, dh: int) -> void:
	# Done in bulk (this runs for every shop while the city is built)
	var ya := 0
	var yb := mini(h, sy - 1)
	var za := maxi(z0 - 1, 0)
	var zb := mini(z1 + 1, sz - 1)
	var xa := maxi(x0 - 1, 0)
	var xb := mini(x1 + 1, sx - 1)
	for y in range(ya, yb + 1):
		for z in range(za, zb + 1):
			var row := sx * (z + sz * y)
			for x in range(xa, xb + 1):
				var i := row + x
				if data[i] == EMPTY:
					continue
				if x >= x0 and x <= x1 and z >= z0 and z <= z1 and y < h:
					data[i] = EMPTY
					ccount[(x >> 1) + cw * ((z >> 1) + cd * (y >> 1))] -= 1
				elif not (x == 0 or z == 0 or x == sx - 1 or z == sz - 1 or y == sy - 1):
					data[i] = INSIDE
	for y in range(0, mini(dh, sy)):
		for x in range(maxi(dx0, 0), mini(dx1, sx - 1) + 1):
			var i := _i(x, y, 0)
			if data[i] != EMPTY:
				data[i] = EMPTY
				ccount[(x >> 1) + cw * (cd * (y >> 1))] -= 1
	paint_top = maxi(paint_top, yb)
	# Every chunk that can see the room
	for cy in range(maxi(ya - 1, 0) / CH, mini(yb + 1, sy - 1) / CH + 1):
		for cz in range(maxi(za - 1, 0) / CH, mini(zb + 1, sz - 1) / CH + 1):
			for cx in range(maxi(xa - 1, 0) / CH, mini(xb + 1, sx - 1) / CH + 1):
				var c := cx + ncx * (cz + ncz * cy)
				touched[c] = 1
				dirty[c] = true
	cell_emptied = false   # a room never disconnects anything
	emptied_cells.clear()
	if defer_mesh:
		dirty.clear()      # every chunk gets meshed once, at the end
	else:
		_flush()


func _flush() -> void:
	for c in dirty.keys():
		_rebuild_chunk(c)
	dirty.clear()


# ---------------------------------------------------------------- meshing

func _process(_delta: float) -> void:
	if dirty.is_empty():
		return
	if cell_emptied:
		cell_emptied = false
		_collapse()
	var frame := Engine.get_process_frames()
	if frame != _budget_frame:
		_budget_frame = frame
		_budget_used = 0
	# Always make some progress, then stop once the frame's budget is spent
	var did_one := false
	for c in dirty.keys():
		if did_one and _budget_used >= FRAME_BUDGET_USEC:
			break
		var t := Time.get_ticks_usec()
		_rebuild_chunk(c)
		dirty.erase(c)
		_budget_used += Time.get_ticks_usec() - t
		did_one = true


func _rebuild_chunk(ci: int) -> void:
	_apply_chunk(ci, _chunk_arrays(ci))


## Worker thread: every chunk's mesh arrays (touches nothing outside this building).
func prepare_meshes() -> void:
	_pending.resize(meshes.size())
	for ci in meshes.size():
		_pending[ci] = _chunk_arrays(ci)


## Main thread: hand the prepared arrays to the meshes and collision shapes.
func apply_meshes() -> void:
	for ci in _pending.size():
		_apply_chunk(ci, _pending[ci])
	_pending = []
	dirty.clear()


## The mesh (and collision faces) of chunk ci: [verts, normals, colours,
## indices, faces, full, x0, y0, z0, x1, y1, z1].
func _chunk_arrays(ci: int) -> Array:
	var cx := ci % ncx
	var cz := (ci / ncx) % ncz
	var cy := ci / (ncx * ncz)
	var x0 := cx * CH
	var y0 := cy * CH
	var z0 := cz * CH
	var x1 := mini(x0 + CH, sx)
	var y1 := mini(y0 + CH, sy)
	var z1 := mini(z0 + CH, sz)
	_v = PackedVector3Array()
	_n = PackedVector3Array()
	_c = PackedColorArray()
	_ix = PackedInt32Array()
	_f = PackedVector3Array()
	var full := touched[ci] == 1
	if full:
		var layer := sx * sz
		for y in range(y0, y1):
			for z in range(z0, z1):
				var row := sx * (z + sz * y)
				for x in range(x0, x1):
					var i := row + x
					if data[i] == EMPTY:
						continue
					var px := x < sx - 1 and data[i + 1] != EMPTY
					var nx := x > 0 and data[i - 1] != EMPTY
					var py := y < sy - 1 and data[i + layer] != EMPTY
					var ny := y == 0 or data[i - layer] != EMPTY
					var pz := z < sz - 1 and data[i + sx] != EMPTY
					var nz := z > 0 and data[i - sx] != EMPTY
					if px and nx and py and ny and pz and nz:
						continue
					var c := color_index(x, y, z)
					if not px: _quad(x, y, z, 0, c, 1, true)
					if not nx: _quad(x, y, z, 1, c, 1, true)
					if not py: _quad(x, y, z, 2, c, 1, true)
					if not ny: _quad(x, y, z, 3, c, 1, true)
					if not pz: _quad(x, y, z, 4, c, 1, true)
					if not nz: _quad(x, y, z, 5, c, 1, true)
	else:
		# Untouched: still a solid box, so only the outside of the building shows.
		# Patches of the same colour become one rectangle.
		if x0 == 0:
			_face_rects(1, 0, z0, z1, y0, y1)
		if x1 == sx:
			_face_rects(0, sx - 1, z0, z1, y0, y1)
		if z0 == 0:
			_face_rects(5, 0, x0, x1, y0, y1)
		if z1 == sz:
			_face_rects(4, sz - 1, x0, x1, y0, y1)
		if y1 == sy:
			_face_rects(2, sy - 1, x0, x1, z0, z1)
	return [_v, _n, _c, _ix, _f, full, x0, y0, z0, x1, y1, z1]


func _apply_chunk(ci: int, r: Array) -> void:
	var mi: MeshInstance3D = meshes[ci]
	var cs: CollisionShape3D = shapes[ci]
	var verts: PackedVector3Array = r[0]
	if verts.is_empty():
		mi.mesh = null
		cs.shape = null
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = r[1]
	arr[Mesh.ARRAY_COLOR] = r[2]
	arr[Mesh.ARRAY_INDEX] = r[3]
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mi.mesh = am
	if r[5]:
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(r[4])
		cs.shape = shape
		cs.position = Vector3.ZERO
	else:
		var x0: int = r[6]
		var y0: int = r[7]
		var z0: int = r[8]
		var x1: int = r[9]
		var y1: int = r[10]
		var z1: int = r[11]
		var bs := BoxShape3D.new()
		bs.size = Vector3(x1 - x0, y1 - y0, z1 - z0) * VS
		cs.shape = bs
		cs.position = Vector3(x0 + x1, y0 + y1, z0 + z1) * VS * 0.5


## One outside face of an untouched chunk, merged greedily into rectangles.
## a runs along the face's row axis (z for X faces, x otherwise), b along the
## other one (y, or z on the roof). fixed is the face's own coordinate.
func _face_rects(f: int, fixed: int, a0: int, a1: int, b0: int, b1: int) -> void:
	var na := a1 - a0
	var nb := b1 - b0
	# A wall piece made only of repeating rows looks like the ones above and below it
	var key := -1
	if f != 2 and style != S_WAREHOUSE and b0 > 0 and b0 > paint_top and b1 < sy and b0 % 8 == 0:
		key = ((f * 4096 + a0) * 64 + na) * 64 + nb
		if _rects.has(key):
			for r in _rects[key]:
				if f <= 1:
					_quad(fixed, b0 + r[1], r[0], f, r[2], r[3], false, r[4])
				else:
					_quad(r[0], b0 + r[1], fixed, f, r[2], r[3], false, r[4])
			return
	var made: Array = []
	var cols := PackedInt32Array()
	cols.resize(na * nb)
	if f == 2:
		for j in nb:
			for i in na:
				cols[i + j * na] = color_index(a0 + i, fixed, b0 + j)
	else:
		# Walls: most rows repeat every floor, so a row's colours are worked out once
		for j in nb:
			var y := b0 + j
			var row := _side_row(f, fixed, y)
			for i in na:
				var a := a0 + i
				var d: int = data[fixed + sx * (a + sz * y)] if f <= 1 else data[a + sx * (fixed + sz * y)]
				cols[i + j * na] = row[a] if d == AUTO else d
	for j in nb:
		var i := 0
		while i < na:
			var c := cols[i + j * na]
			if c < 0:
				i += 1
				continue
			var e := i + 1
			while e < na and cols[e + j * na] == c:
				e += 1
			var h := 1
			var ok := true
			while ok and j + h < nb:
				var row := (j + h) * na
				for k in range(i, e):
					if cols[k + row] != c:
						ok = false
						break
				if ok:
					h += 1
			for jj in range(j, j + h):
				for k in range(i, e):
					cols[k + jj * na] = -1
			var a := a0 + i
			var b := b0 + j
			if key >= 0:
				made.append([a, j, c, e - i, h])
			if f <= 1:
				_quad(fixed, b, a, f, c, e - i, false, h)
			elif f == 2:
				_quad(a, fixed, b, f, c, e - i, false, h)
			else:
				_quad(a, b, fixed, f, c, e - i, false, h)
			i = e
	if key >= 0:
		_rects[key] = made


func _side_row(f: int, fixed: int, y: int) -> PackedInt32Array:
	var regular := y > 0 and y < sy - 1 and style != S_WAREHOUSE
	var key := f * 100000 + (y % 8 if regular else 8 + y)
	if _rows.has(key):
		return _rows[key]
	var w := sz if f <= 1 else sx
	var row := PackedInt32Array()
	row.resize(w)
	for a in w:
		row[a] = _auto_color(fixed, y, a) if f <= 1 else _auto_color(a, y, fixed)
	if regular:
		_rows[key] = row
	return row


## One face of voxel (x, y, z) in colour slot c, stretched over n voxels along
## the row (z for X faces, x for the others).
func _quad(x: int, y: int, z: int, f: int, c: int, n: int, with_faces: bool, m := 1) -> void:
	var fd: Array = FACES[f]
	var col: Color = palette[c] * fd[4]
	col.a = 1.0
	var p: Vector3 = (Vector3(x, y, z) + fd[1]) * VS
	var u: Vector3 = fd[2] * VS
	var v: Vector3 = fd[3] * VS
	if f == 1 or f == 4:
		v *= n
		u *= m
	else:
		u *= n
		v *= m
	var s := _v.size()
	var p1 := p + u
	var p2 := p + u + v
	var p3 := p + v
	_v.append_array([p, p1, p2, p3])
	var nn := Vector3(fd[0])
	_n.append_array([nn, nn, nn, nn])
	_c.append_array([col, col, col, col])
	_ix.append_array([s, s + 1, s + 2, s, s + 2, s + 3])
	if with_faces:
		_f.append_array([p, p1, p2, p, p2, p3])


## Mesh arrays for a compact block of colour slots (used by falling pieces).
static func build_arrays(d: PackedByteArray, w: int, h: int, dp: int, pal: Array, offset: Vector3, vs := VS) -> Array:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for y in h:
		for z in dp:
			for x in w:
				var c: int = d[x + w * (z + dp * y)]
				if c == 0:
					continue
				var base: Color = pal[c]
				for f in FACES:
					var n: Vector3i = f[0]
					var nx := x + n.x
					var ny := y + n.y
					var nz := z + n.z
					if nx >= 0 and ny >= 0 and nz >= 0 and nx < w and ny < h and nz < dp:
						if d[nx + w * (nz + dp * ny)] != 0:
							continue
					var p: Vector3 = (Vector3(x, y, z) + f[1]) * vs + offset
					var u: Vector3 = f[2] * vs
					var v: Vector3 = f[3] * vs
					var col: Color = base * f[4]
					col.a = 1.0
					var s := verts.size()
					verts.append_array([p, p + u, p + u + v, p + v])
					var nn := Vector3(n)
					norms.append_array([nn, nn, nn, nn])
					cols.append_array([col, col, col, col])
					idx.append_array([s, s + 1, s + 2, s, s + 2, s + 3])
	return [verts, norms, cols, idx]


# ---------------------------------------------------------------- damage

## Remove all voxels within r metres of a world point. Returns how many went.
func destroy_sphere(world_pos: Vector3, r: float) -> int:
	var lp := (world_pos - global_position) / VS
	var rv := r / VS
	var x0 := maxi(0, floori(lp.x - rv))
	var x1 := mini(sx - 1, ceili(lp.x + rv))
	var y0 := maxi(0, floori(lp.y - rv))
	var y1 := mini(sy - 1, ceili(lp.y + rv))
	var z0 := maxi(0, floori(lp.z - rv))
	var z1 := mini(sz - 1, ceili(lp.z + rv))
	var removed := 0
	var r2 := rv * rv
	for y in range(y0, y1 + 1):
		for z in range(z0, z1 + 1):
			for x in range(x0, x1 + 1):
				if data[_i(x, y, z)] == EMPTY:
					continue
				var cp := Vector3(x + 0.5, y + 0.5, z + 0.5)
				if cp.distance_squared_to(lp) <= r2:
					if randf() < 0.035:
						var push := (cp - lp).normalized() * randf_range(4, 10) + Vector3.UP * 4
						Game.debris(global_position + cp * VS, palette[color_index(x, y, z)], push, 0.45)
					_remove(x, y, z)
					removed += 1
	return removed


## A bullet knocks a small bite out of the wall.
func chip(hit_pos: Vector3, normal: Vector3) -> void:
	var lp := (hit_pos - normal * 0.2 - global_position) / VS
	var hit := 0
	for y in range(floori(lp.y) - 1, floori(lp.y) + 2):
		for z in range(floori(lp.z) - 1, floori(lp.z) + 2):
			for x in range(floori(lp.x) - 1, floori(lp.x) + 2):
				if not solid(x, y, z):
					continue
				if Vector3(x + 0.5, y + 0.5, z + 0.5).distance_squared_to(lp) > 1.3:
					continue
				if hit == 0:
					Game.debris(global_position + Vector3(x + 0.5, y + 0.5, z + 0.5) * VS,
						palette[color_index(x, y, z)], normal * 3 + Vector3.UP * 2, 0.22)
				_remove(x, y, z)
				hit += 1
	if hit > 0:
		Net.voxel_op("c", index, hit_pos, normal)


## Check what was attached to the cells that were just emptied. From each
## neighbour, search for the ground, trying downward moves first (in a standing
## building that takes a few dozen steps). Anything that cannot reach the ground
## breaks off.
func _collapse() -> void:
	var plane := cw * cd
	var n := ccount.size()
	var mark := PackedInt32Array()     # which search visited a cell
	mark.resize(n)
	var grounded := PackedByteArray()
	grounded.resize(n)
	var seeds := PackedInt32Array()
	for e in emptied_cells:
		var ex := e % cw
		var ez := (e / cw) % cd
		var ey := e / plane
		if ey < chh - 1: seeds.append(e + plane)
		if ey > 0: seeds.append(e - plane)
		if ex > 0: seeds.append(e - 1)
		if ex < cw - 1: seeds.append(e + 1)
		if ez > 0: seeds.append(e - cw)
		if ez < cd - 1: seeds.append(e + cw)
	emptied_cells.clear()
	var search := 0
	for s in seeds:
		if ccount[s] == 0 or grounded[s] == 1 or mark[s] != 0:
			continue
		search += 1
		var seen := PackedInt32Array([s])
		var stack := PackedInt32Array([s])
		mark[s] = search
		var found := false
		while not stack.is_empty():
			var i := stack[stack.size() - 1]
			stack.resize(stack.size() - 1)
			if i < plane:
				found = true
				break
			var x := i % cw
			var z := (i / cw) % cd
			var y := i / plane
			# Pushed last = tried first: down, then sideways, then up
			var nb := PackedInt32Array()
			if y < chh - 1: nb.append(i + plane)
			if x > 0: nb.append(i - 1)
			if x < cw - 1: nb.append(i + 1)
			if z > 0: nb.append(i - cw)
			if z < cd - 1: nb.append(i + cw)
			nb.append(i - plane)
			for j in nb:
				if ccount[j] > 0 and mark[j] != search:
					if grounded[j] == 1:
						found = true
						break
					mark[j] = search
					seen.append(j)
					stack.append(j)
			if found:
				break
		if found:
			for i in seen:
				grounded[i] = 1
		else:
			_break_off(seen)
	_check_stability()
	_check_riders()


## How much of each layer is standing (done once, when the building is first hit).
func _count_layers() -> void:
	layer_full.resize(chh)
	layer_n.resize(chh)
	layer_sx.resize(chh)
	layer_sz.resize(chh)
	var plane := cw * cd
	for y in chh:
		var n := 0
		var ax := 0.0
		var az := 0.0
		for z in cd:
			for x in cw:
				if ccount[y * plane + z * cw + x] > 0:
					n += 1
					ax += x + 0.5
					az += z + 0.5
		layer_full[y] = n
		layer_n[y] = n
		layer_sx[y] = ax
		layer_sz[y] = az


func _cell_gone(ci: int) -> void:
	if layer_n.is_empty():
		return
	var plane := cw * cd
	var y := ci / plane
	layer_n[y] -= 1
	layer_sx[y] -= (ci % cw) + 0.5
	layer_sz[y] -= ((ci / cw) % cd) + 0.5


## Can every layer still carry what is above it? Look for the lowest layer that
## can't: most of it gone, or the weight above leaning out past what is left.
## Everything above that layer breaks off in one piece and tips towards the damage.
## Only uses the voxel data, so every computer online comes to the same answer.
func _check_stability() -> void:
	if fallen or layer_n.is_empty() or chh < 4:
		return
	var plane := cw * cd
	var above_n := 0
	var above_x := 0.0
	var above_z := 0.0
	var fail_y := -1
	var lean := Vector2.ZERO
	for y in range(chh - 2, -1, -1):
		above_n += layer_n[y + 1]
		above_x += layer_sx[y + 1]
		above_z += layer_sz[y + 1]
		var n := layer_n[y]
		var full := layer_full[y]
		if above_n < 6 or n == 0 or full == 0:
			continue
		var frac := float(n) / full
		if frac >= 0.75:
			continue
		var load_c := Vector2(above_x, above_z) / above_n
		var held_c := Vector2(layer_sx[y], layer_sz[y]) / n
		var fails := frac < 0.3
		if not fails:
			# The weight above must sit well inside what is left of this layer
			var lo := Vector2(cw, cd)
			var hi := Vector2(-1, -1)
			for z in cd:
				for x in cw:
					if ccount[y * plane + z * cw + x] > 0:
						lo = Vector2(minf(lo.x, x), minf(lo.y, z))
						hi = Vector2(maxf(hi.x, x + 1), maxf(hi.y, z + 1))
			var mid := (lo + hi) * 0.5
			var half := (hi - lo) * 0.5 * 0.75
			fails = absf(load_c.x - mid.x) > half.x or absf(load_c.y - mid.y) > half.y
		if fails:
			fail_y = y
			lean = load_c - held_c
	if fail_y < 0:
		return
	if lean.length() < 0.3:
		lean = Vector2(1, 0).rotated(float(index % 8) * PI / 4.0)
	var cells := PackedInt32Array()
	for i in range((fail_y + 1) * plane, ccount.size()):
		if ccount[i] > 0:
			cells.append(i)
	var piece = _break_off(cells)
	if piece:
		piece.topple(Vector3(lean.x, 0, lean.y).normalized())
	_check_riders()


## Anything standing on the roof falls if nothing under it is left.
func _check_riders() -> void:
	if riders.is_empty():
		return
	var top := (chh - 1) * cw * cd
	for r in riders:
		if not is_instance_valid(r) or r.fallen:
			continue
		var x0 := clampi(floori(r.position.x - position.x), 0, cw - 1)
		var z0 := clampi(floori(r.position.z - position.z), 0, cd - 1)
		var x1 := clampi(ceili(r.position.x + r.size_m.x - position.x) - 1, 0, cw - 1)
		var z1 := clampi(ceili(r.position.z + r.size_m.z - position.z) - 1, 0, cd - 1)
		var held := false
		for z in range(z0, z1 + 1):
			for x in range(x0, x1 + 1):
				if ccount[top + x + z * cw] > 0:
					held = true
					break
			if held:
				break
		if not held:
			r.fall_all()


## The whole building breaks off (what it stood on is gone).
func fall_all() -> void:
	if fallen:
		return
	fallen = true
	var cells := PackedInt32Array()
	for i in ccount.size():
		if ccount[i] > 0:
			cells.append(i)
	if not cells.is_empty():
		_break_off(cells)
	_check_riders()


## Move a set of coarse cells out of the building into a falling piece.
func _break_off(cells: PackedInt32Array) -> Node:
	var plane := cw * cd
	var lo := Vector3i(sx, sy, sz)
	var hi := Vector3i(-1, -1, -1)
	var corners: Array[Vector3i] = []
	for i in cells:
		var c := Vector3i((i % cw) * 2, (i / plane) * 2, ((i / cw) % cd) * 2)
		corners.append(c)
		lo = Vector3i(mini(lo.x, c.x), mini(lo.y, c.y), mini(lo.z, c.z))
		hi = Vector3i(maxi(hi.x, c.x + 1), maxi(hi.y, c.y + 1), maxi(hi.z, c.z + 1))
	var w := hi.x - lo.x + 1
	var h := hi.y - lo.y + 1
	var dp := hi.z - lo.z + 1
	var block := PackedByteArray()
	block.resize(w * h * dp)
	var count := 0
	for k in corners.size():
		var c := corners[k]
		for oy in 2:
			for oz in 2:
				for ox in 2:
					var x: int = c.x + ox
					var y: int = c.y + oy
					var z: int = c.z + oz
					var i := _i(x, y, z)
					if data[i] == EMPTY:
						continue
					block[(x - lo.x) + w * ((z - lo.z) + dp * (y - lo.y))] = color_index(x, y, z)
					data[i] = EMPTY
					count += 1
		if ccount[cells[k]] > 0:
			_cell_gone(cells[k])
		ccount[cells[k]] = 0
		# The cell's chunk, and the chunks next to it that can now see the gap
		for o in NEIGHBOURS:
			var nx: int = c.x + (2 if o.x > 0 else o.x)
			var ny: int = c.y + (2 if o.y > 0 else o.y)
			var nz: int = c.z + (2 if o.z > 0 else o.z)
			if nx < 0 or ny < 0 or nz < 0 or nx >= sx or ny >= sy or nz >= sz:
				continue
			var ch := _chunk_of(nx, ny, nz)
			touched[ch] = 1
			dirty[ch] = true
	if count == 0:
		return null
	var chunk := FallingChunk.new()
	chunk.src = self
	get_parent().add_child(chunk)
	chunk.setup(block, w, h, dp, palette, global_position + Vector3(lo) * VS, count)
	return chunk
