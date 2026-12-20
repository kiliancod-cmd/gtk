extends RefCounted
## Builds the look of a car out of boxes and cylinders: body, glass, lights,
## and wheels that spin and steer. Faces -Z, wheels on the ground at y = 0.
## Body styles: 0 sedan, 1 hatchback, 2 SUV, 3 pickup (regular cars and police),
## 0 wedge supercar, 1 muscle GT, 2 hypercar (sports cars; the hypercar is rare
## and never turns up at random). Special ones: police 10 SWAT
## van, police 12 unmarked muscle car (lights hidden in the grille), 11 armoured
## cash van.

const SWAT := 10
const CASH_VAN := 11
const UNMARKED := 12
const HYPER := 2       # (a sports car style)

const STYLES := 4
const SPORTS_STYLES := 2

static var _mats := {}
static var _meshes := {}


# ---------------------------------------------------------------- materials

static func paint_mat(c: Color) -> StandardMaterial3D:
	return _mat("paint" + c.to_html(), func(m: StandardMaterial3D):
		m.albedo_color = c
		m.metallic = 0.35
		m.roughness = 0.32
		m.clearcoat_enabled = true
		m.clearcoat = 0.6
		m.clearcoat_roughness = 0.15)


static func glass_mat() -> StandardMaterial3D:
	return _mat("glass", func(m: StandardMaterial3D):
		m.albedo_color = Color(0.1, 0.13, 0.17, 0.72)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.metallic = 0.5
		m.roughness = 0.04)


static func flat(c: Color, metal := 0.0, rough := 0.7) -> StandardMaterial3D:
	return _mat("flat%s%f%f" % [c.to_html(), metal, rough], func(m: StandardMaterial3D):
		m.albedo_color = c
		m.metallic = metal
		m.roughness = rough)


static func light_mat(c: Color, energy: float) -> StandardMaterial3D:
	return _mat("light%s%f" % [c.to_html(), energy], func(m: StandardMaterial3D):
		m.albedo_color = c
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = energy)


static func _mat(key: String, init: Callable) -> StandardMaterial3D:
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		init.call(m)
		_mats[key] = m
	return _mats[key]


static func chrome() -> StandardMaterial3D:
	return flat(Color(0.86, 0.86, 0.9), 1.0, 0.12)


static func black() -> StandardMaterial3D:
	return flat(Color(0.05, 0.05, 0.055), 0.0, 0.6)


static func trim() -> StandardMaterial3D:
	return flat(Color(0.12, 0.12, 0.13), 0.1, 0.5)


# ---------------------------------------------------------------- pieces

static func box(parent: Node3D, size: Vector3, pos: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var key := "b%s" % size
	if not _meshes.has(key):
		var bm := BoxMesh.new()
		bm.size = size
		_meshes[key] = bm
	var mi := MeshInstance3D.new()
	mi.mesh = _meshes[key]
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func cyl(parent: Node3D, r: float, h: float, pos: Vector3, m: Material, rot := Vector3(0, 0, PI / 2), r2 := -1.0) -> MeshInstance3D:
	var key := "c%f_%f_%f" % [r, h, r2]
	if not _meshes.has(key):
		var cm := CylinderMesh.new()
		cm.top_radius = r if r2 < 0.0 else r2
		cm.bottom_radius = r
		cm.height = h
		cm.radial_segments = 16
		cm.rings = 1
		_meshes[key] = cm
	var mi := MeshInstance3D.new()
	mi.mesh = _meshes[key]
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


## A sloped panel from point a to point b (in the y/z plane), w wide, t thick.
static func slope(parent: Node3D, a: Vector2, b: Vector2, w: float, t: float, x: float, m: Material) -> MeshInstance3D:
	# a and b are (z, y)
	var d := b - a
	var mi := box(parent, Vector3(w, t, d.length()), Vector3(x, (a.y + b.y) * 0.5, (a.x + b.x) * 0.5), m)
	mi.rotation.x = -atan2(d.y, d.x)
	return mi


## A wheel: pivot (steers) -> spin (rolls) -> tyre, rim, spokes.
static func wheel(car_root: Node3D, out: Dictionary, x: float, z: float, r: float, w: float, front: bool, rim_c: Color, caliper := Color(0, 0, 0, 0)) -> void:
	var pivot := Node3D.new()
	pivot.position = Vector3(x, r, z)
	car_root.add_child(pivot)
	var spin := Node3D.new()
	pivot.add_child(spin)
	var side := signf(x)
	cyl(spin, r, w, Vector3.ZERO, flat(Color(0.06, 0.06, 0.065), 0.0, 0.9))
	cyl(spin, r * 0.78, w + 0.01, Vector3.ZERO, flat(Color(0.03, 0.03, 0.03), 0.0, 0.8))
	var rim := flat(rim_c, 0.85, 0.25)
	cyl(spin, r * 0.66, w + 0.02, Vector3(side * 0.005, 0, 0), rim)
	cyl(spin, r * 0.5, w + 0.03, Vector3(side * 0.008, 0, 0), flat(rim_c.darkened(0.55), 0.6, 0.4))
	for k in 5:
		var a := TAU * k / 5.0
		box(spin, Vector3(0.03, r * 1.22, 0.07), Vector3(side * (w * 0.5 + 0.018), 0, 0), rim, Vector3(a, 0, 0))
	cyl(spin, r * 0.14, w + 0.06, Vector3(side * 0.02, 0, 0), chrome())
	if caliper.a > 0.0:
		box(pivot, Vector3(0.05, r * 0.5, r * 0.45), Vector3(side * (w * 0.5 - 0.02), r * 0.3, r * 0.35), flat(caliper, 0.2, 0.4))
	out.wheels.append({"pivot": pivot, "spin": spin, "front": front})


static func _lights(body: Node3D, out: Dictionary, front_z: float, back_z: float, head_y: float, tail_y: float, head_x: float, tail_x: float, head_w := 0.34, tail_w := 0.4) -> void:
	for s in [-1.0, 1.0]:
		var h := box(body, Vector3(head_w, 0.12, 0.06), Vector3(s * head_x, head_y, front_z - 0.01), light_mat(Color(1.0, 0.97, 0.88), 2.2))
		out.head.append(h)
		box(body, Vector3(head_w + 0.04, 0.16, 0.04), Vector3(s * head_x, head_y, front_z + 0.01), chrome())
		var t := box(body, Vector3(tail_w, 0.13, 0.06), Vector3(s * tail_x, tail_y, back_z + 0.01), light_mat(Color(0.6, 0.02, 0.02), 0.9))
		out.tail.append(t)
		var rv := box(body, Vector3(0.12, 0.08, 0.06), Vector3(s * (tail_x - tail_w * 0.5 - 0.08), tail_y, back_z + 0.01), flat(Color(0.85, 0.85, 0.85), 0.2, 0.3))
		out.reverse.append(rv)


static func _plates(body: Node3D, front_z: float, back_z: float, fy: float, by: float) -> void:
	var white := flat(Color(0.93, 0.93, 0.9), 0.0, 0.5)
	box(body, Vector3(0.52, 0.12, 0.02), Vector3(0, fy, front_z - 0.02), white)
	box(body, Vector3(0.52, 0.12, 0.02), Vector3(0, by, back_z + 0.02), white)


# ---------------------------------------------------------------- whole cars

## Returns {body, wheels, head, tail, reverse, beacons, painted, wheel_r, wheelbase, exhaust}
## The first car of each kind is built part by part (slow: dozens of parts
## baked into a few meshes); every later one is a copy of it, with its own
## paint. Muscle cars also keep apart by stripe colour (it depends on the paint).
static var _protos := {}


static func build(car: Node3D, sports: bool, police: bool, style: int, paint: Color) -> Dictionary:
	var key := "%s_%s_%d_%s" % [sports, police, style, paint.get_luminance() > 0.55 if sports and style == 1 else false]
	var proto: Dictionary = _protos.get(key, {})
	if not proto.is_empty() and is_instance_valid(proto.holder):
		return _copy(car, proto, paint)
	var before := car.get_child_count()
	var out := _build_new(car, sports, police, style, paint)
	# Keep a copy of everything that was added to the car, and where each part is
	var holder := Node3D.new()
	for i in range(before, car.get_child_count()):
		holder.add_child(car.get_child(i).duplicate())
	var refs := {}
	for k in ["head", "tail", "reverse", "beacons"]:
		refs[k] = out[k].map(func(n): return _index_path(car, n, before))
	refs.body = _index_path(car, out.body, before)
	refs.merged = _index_path(car, out.merged, before)
	refs.wheels = out.wheels.map(func(w): return [_index_path(car, w.pivot, before), _index_path(car, w.spin, before), w.front])
	var paint_i := -1
	var pm := paint_mat(paint)
	for i in out.merged.mesh.get_surface_count():
		if out.merged.mesh.surface_get_material(i) == pm:
			paint_i = i
	_protos[key] = {"holder": holder, "refs": refs, "paint": paint, "paint_i": paint_i, "wheel_r": out.wheel_r,
		"wheelbase": out.wheelbase, "exhaust": out.exhaust.duplicate()}
	return out


## When the game quits: free the kept copies.
static func clear_protos() -> void:
	for k in _protos:
		if is_instance_valid(_protos[k].holder):
			_protos[k].holder.free()
	_protos.clear()


## Child indices from the car down to n (the first one counted from 'first').
static func _index_path(car: Node, n: Node, first: int) -> Array:
	var path: Array = []
	while n != car:
		path.push_front(n.get_index())
		n = n.get_parent()
	path[0] -= first
	return path


static func _copy(car: Node3D, proto: Dictionary, paint: Color) -> Dictionary:
	var first := car.get_child_count()
	for c in proto.holder.get_children():
		car.add_child(c.duplicate())
	var find := func(path: Array) -> Node:
		var n: Node = car.get_child(first + path[0])
		for k in range(1, path.size()):
			n = n.get_child(path[k])
		return n
	var refs: Dictionary = proto.refs
	var out := {"painted": [], "wheel_r": proto.wheel_r, "wheelbase": proto.wheelbase, "exhaust": proto.exhaust.duplicate()}
	for k in ["head", "tail", "reverse", "beacons"]:
		out[k] = refs[k].map(func(p): return find.call(p))
	out.body = find.call(refs.body)
	out.merged = find.call(refs.merged)
	out.wheels = refs.wheels.map(func(w): return {"pivot": find.call(w[0]), "spin": find.call(w[1]), "front": w[2]})
	if proto.paint_i >= 0 and paint != proto.paint:
		out.merged.set_surface_override_material(proto.paint_i, paint_mat(paint))
	return out


static func _build_new(car: Node3D, sports: bool, police: bool, style: int, paint: Color) -> Dictionary:
	var out := {"wheels": [], "head": [], "tail": [], "reverse": [], "beacons": [], "painted": [], "exhaust": []}
	var body := Node3D.new()
	car.add_child(body)
	out.body = body
	if sports:
		if style == 1:
			_muscle(car, body, out, paint)
		elif style == HYPER:
			_hyper(car, body, out, paint)
		else:
			_wedge(car, body, out, paint)
	elif style == SWAT or style == CASH_VAN:
		_van(car, body, out, paint, style == SWAT)
	elif police and style == UNMARKED:
		_muscle(car, body, out, paint, false)
		# Lights hidden behind the grille and the rear window: you only see them when they flash
		out.beacons.append(box(body, Vector3(0.26, 0.07, 0.04), Vector3(-0.32, 0.62, -2.37), light_mat(Color(1.0, 0.08, 0.05), 4.0)))
		out.beacons.append(box(body, Vector3(0.26, 0.07, 0.04), Vector3(0.32, 0.62, -2.37), light_mat(Color(0.1, 0.3, 1.0), 4.0)))
	elif police:
		_family(car, body, out, paint, 0, true)
	else:
		_family(car, body, out, paint, style, false)
	for r in out.reverse:
		r.set_meta("off", r.material_override)
	# Bake the fixed parts into a few meshes: far fewer things to draw
	var keep := {}
	for k in ["head", "tail", "reverse", "beacons"]:
		for n in out[k]:
			keep[n] = true
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.merged = merge(body, keep)
	out.painted = []
	out.merged.visibility_range_end = 320.0
	for w in out.wheels:
		var wm := merge(w.spin, {})
		wm.visibility_range_end = 160.0
		wm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return out


## Bakes every mesh under root (except the nodes in keep and their children)
## into one mesh. Plain coloured parts share a material and keep their colour
## as vertex colours; paint, glass, glowing and textured parts keep their own.
static func merge(root: Node3D, keep: Dictionary) -> MeshInstance3D:
	var parts: Array = []
	_gather(root, Transform3D.IDENTITY, keep, parts)
	var buckets := {}
	for p in parts:
		var mi: MeshInstance3D = p[0]
		var xf: Transform3D = p[1]
		var m: Material = mi.material_override
		var key = m
		var col := Color.WHITE
		if m is StandardMaterial3D:
			var sm: StandardMaterial3D = m
			var plain: bool = not sm.emission_enabled and sm.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED 				and not sm.clearcoat_enabled and sm.albedo_texture == null
			if plain:
				key = "v%.1f_%.1f" % [snappedf(sm.metallic, 0.5), snappedf(sm.roughness, 0.25)]
				col = sm.albedo_color
		if not buckets.has(key):
			buckets[key] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array(), "m": m}
		var b: Dictionary = buckets[key]
		var arr := mi.mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var base: int = b.v.size()
		var nb := xf.basis.inverse().transposed()
		for k in verts.size():
			b.v.append(xf * verts[k])
			b.n.append((nb * norms[k]).normalized())
			b.c.append(col)
		var idx = arr[Mesh.ARRAY_INDEX]
		if idx == null or idx.size() == 0:
			for k in verts.size():
				b.i.append(base + k)
		else:
			for k in idx:
				b.i.append(base + k)
		mi.get_parent().remove_child(mi)
		mi.queue_free()
	var am := ArrayMesh.new()
	for key in buckets:
		var b: Dictionary = buckets[key]
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = b.v
		a[Mesh.ARRAY_NORMAL] = b.n
		a[Mesh.ARRAY_COLOR] = b.c
		a[Mesh.ARRAY_INDEX] = b.i
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		var mat: Material = b.m
		if key is String:
			var sm: StandardMaterial3D = b.m
			mat = _mat("vc" + key, func(nm: StandardMaterial3D):
				nm.vertex_color_use_as_albedo = true
				nm.vertex_color_is_srgb = true
				nm.metallic = sm.metallic
				nm.roughness = sm.roughness)
		am.surface_set_material(am.get_surface_count() - 1, mat)
	var out := MeshInstance3D.new()
	out.mesh = am
	root.add_child(out)
	return out


static func _gather(n: Node, xf: Transform3D, keep: Dictionary, parts: Array) -> void:
	for c in n.get_children():
		if keep.has(c) or not (c is Node3D) or not c.visible:
			continue
		var cx: Transform3D = xf * (c as Node3D).transform
		if c is MeshInstance3D:
			if c.mesh != null and c.material_override != null and c.get_child_count() == 0 and c.mesh.get_surface_count() == 1:
				parts.append([c, cx])
		elif c.get_class() in ["Node3D", "StaticBody3D"]:
			_gather(c, cx, keep, parts)


## Sedans, hatchbacks, SUVs, pickups and police cars share one recipe.
static func _family(car: Node3D, body: Node3D, out: Dictionary, paint: Color, style: int, police: bool) -> void:
	# length, width, body bottom, beltline, roof, windshield base, roof front, roof back, rear glass base, wheel r, wheelbase
	var p := [4.6, 1.84, 0.33, 0.92, 1.46, -0.98, -0.42, 0.72, 1.38, 0.34, 2.75]
	match style:
		1: p = [4.1, 1.78, 0.31, 0.9, 1.5, -0.78, -0.22, 1.5, 1.98, 0.32, 2.5]
		2: p = [4.7, 1.96, 0.48, 1.16, 1.88, -1.05, -0.58, 2.02, 2.27, 0.4, 2.85]
		3: p = [5.2, 1.94, 0.5, 1.14, 1.86, -1.05, -0.62, 0.0, 0.18, 0.4, 3.2]
	var L: float = p[0]
	var W: float = p[1]
	var yb: float = p[2]
	var yl: float = p[3]
	var yr: float = p[4]
	var zw: float = p[5]
	var zrf: float = p[6]
	var zrb: float = p[7]
	var zrg: float = p[8]
	var wr: float = p[9]
	var wb: float = p[10]
	var pm := paint_mat(paint)
	var fz := -L * 0.5
	var bz := L * 0.5
	var g := glass_mat()
	out.wheel_r = wr
	out.wheelbase = wb
	# Lower body, with rounded-off ends and a slightly lower hood
	out.painted.append(box(body, Vector3(W, yl - yb - 0.06, L - 0.5), Vector3(0, (yb + yl - 0.06) * 0.5, 0), pm))
	out.painted.append(box(body, Vector3(W - 0.08, yl - yb - 0.12, 0.3), Vector3(0, (yb + yl) * 0.5 - 0.06, fz + 0.15), pm))
	out.painted.append(box(body, Vector3(W - 0.08, yl - yb - 0.08, 0.3), Vector3(0, (yb + yl) * 0.5 - 0.04, bz - 0.15), pm))
	out.painted.append(slope(body, Vector2(fz + 0.05, yl - 0.13), Vector2(zw, yl - 0.02), W - 0.06, 0.08, 0, pm))
	if style != 3:
		out.painted.append(slope(body, Vector2(zrg - 0.05, yl - 0.02), Vector2(bz - 0.05, yl - 0.07), W - 0.06, 0.08, 0, pm))
	# Bumpers, grille, sills
	box(body, Vector3(W + 0.04, 0.22, 0.2), Vector3(0, yb + 0.12, fz + 0.04), trim() if style >= 2 else pm)
	box(body, Vector3(W + 0.04, 0.22, 0.2), Vector3(0, yb + 0.12, bz - 0.04), trim() if style >= 2 else pm)
	box(body, Vector3(W * 0.5, (yl - yb) * 0.35, 0.04), Vector3(0, yb + (yl - yb) * 0.55, fz - 0.01), black())
	for k in 3:
		box(body, Vector3(W * 0.5, 0.02, 0.05), Vector3(0, yb + (yl - yb) * (0.43 + k * 0.1), fz - 0.015), chrome() if style == 2 else trim())
	box(body, Vector3(W + 0.01, 0.1, L - 2.2 * wr - 0.3), Vector3(0, yb + 0.05, 0), black())
	# Wheel wells
	for z in [-wb * 0.5, wb * 0.5]:
		for s in [-1.0, 1.0]:
			box(body, Vector3(0.02, wr * 1.15, wr * 2.3), Vector3(s * (W * 0.5 + 0.002), yb + wr * 0.42, z), flat(Color(0.02, 0.02, 0.02)))
	# Cabin
	var cw := W - 0.2
	if style == 3:
		zrb = 0.15
		zrg = 0.22
	out.painted.append(box(body, Vector3(cw, 0.07, zrb - zrf), Vector3(0, yr, (zrf + zrb) * 0.5), pm))
	slope(body, Vector2(zw, yl), Vector2(zrf, yr - 0.02), cw - 0.06, 0.05, 0, g)
	slope(body, Vector2(zrb, yr - 0.02), Vector2(zrg, yl), cw - 0.06, 0.05, 0, g)
	# Side glass and pillars
	for s in [-1.0, 1.0]:
		var x: float = s * (cw * 0.5 - 0.01)
		box(body, Vector3(0.04, yr - yl - 0.06, zrb - zrf + 0.1), Vector3(x, (yl + yr) * 0.5, (zrf + zrb) * 0.5), g)
		out.painted.append(slope(body, Vector2(zw, yl), Vector2(zrf, yr), 0.07, 0.07, s * (cw * 0.5 - 0.02), pm))
		out.painted.append(slope(body, Vector2(zrb, yr), Vector2(zrg, yl), 0.09 if style != 1 else 0.14, 0.09, s * (cw * 0.5 - 0.02), pm))
		var bp: float = lerpf(zrf, zrb, 0.42 if style != 2 else 0.33)
		out.painted.append(box(body, Vector3(0.06, yr - yl, 0.1), Vector3(x, (yl + yr) * 0.5, bp), black()))
		if style == 2:
			out.painted.append(box(body, Vector3(0.06, yr - yl, 0.1), Vector3(x, (yl + yr) * 0.5, lerpf(zrf, zrb, 0.7)), black()))
		# Mirrors, door gaps and handles
		box(body, Vector3(0.18, 0.12, 0.08), Vector3(s * (W * 0.5 + 0.07), yl + 0.08, zw + 0.25), pm)
		box(body, Vector3(0.012, yl - yb - 0.12, 0.02), Vector3(s * (W * 0.5 + 0.004), (yb + yl) * 0.5 + 0.03, bp), black())
		box(body, Vector3(0.012, yl - yb - 0.12, 0.02), Vector3(s * (W * 0.5 + 0.004), (yb + yl) * 0.5 + 0.03, zw + 0.05), black())
		box(body, Vector3(0.03, 0.04, 0.16), Vector3(s * (W * 0.5 + 0.01), yl - 0.12, bp - 0.25), chrome())
		if style != 1 and style != 3:
			box(body, Vector3(0.012, yl - yb - 0.12, 0.02), Vector3(s * (W * 0.5 + 0.004), (yb + yl) * 0.5 + 0.03, zrb + 0.05), black())
			box(body, Vector3(0.03, 0.04, 0.16), Vector3(s * (W * 0.5 + 0.01), yl - 0.12, zrb - 0.25), chrome())
	# Seats and dashboard seen through the glass
	box(body, Vector3(cw - 0.15, 0.12, 0.35), Vector3(0, yl + 0.02, zw + 0.25), black())
	for s in [-0.42, 0.42]:
		box(body, Vector3(0.5, 0.55, 0.12), Vector3(s, yl + 0.2, bp_of(zrf, zrb, style) + 0.25), flat(Color(0.15, 0.13, 0.12)))
	cyl(body, 0.17, 0.03, Vector3(-0.42, yl + 0.18, zw + 0.5), black(), Vector3(PI / 2 - 0.4, 0, 0))
	if style == 3:
		# Pickup bed
		var bed_z0 := zrg + 0.15
		box(body, Vector3(W - 0.16, 0.04, bz - bed_z0 - 0.15), Vector3(0, yl - 0.18, (bed_z0 + bz) * 0.5), black())
		for s in [-1.0, 1.0]:
			out.painted.append(box(body, Vector3(0.08, 0.32, bz - bed_z0), Vector3(s * (W * 0.5 - 0.04), yl + 0.1, (bed_z0 + bz) * 0.5), pm))
		out.painted.append(box(body, Vector3(W, 0.32, 0.08), Vector3(0, yl + 0.1, bz - 0.04), pm))
		out.painted.append(box(body, Vector3(W, 0.32, 0.08), Vector3(0, yl + 0.1, bed_z0), pm))
	if style == 2:
		for s in [-1.0, 1.0]:
			box(body, Vector3(0.05, 0.05, zrb - zrf - 0.2), Vector3(s * (cw * 0.5 - 0.12), yr + 0.08, (zrf + zrb) * 0.5), trim())
		box(body, Vector3(0.6, 0.6, 0.25), Vector3(0, yb + 0.55, bz + 0.12), black())
	_lights(body, out, fz, bz, yl - 0.17, yl - 0.2, W * 0.5 - 0.27, W * 0.5 - 0.25)
	_plates(body, fz - 0.06, bz + 0.06, yb + 0.12, yb + 0.3)
	out.exhaust.append(Vector3(W * 0.3, yb + 0.05, bz + 0.05))
	cyl(body, 0.045, 0.2, Vector3(W * 0.3, yb + 0.05, bz), chrome(), Vector3(PI / 2, 0, 0))
	if police:
		# Black doors, white "POLICE", light bar on the roof
		var dark := paint_mat(Color(0.08, 0.1, 0.18))
		for s in [-1.0, 1.0]:
			out.painted.append(box(body, Vector3(0.02, yl - yb - 0.16, zrb - zw), Vector3(s * (W * 0.5 + 0.006), (yb + yl) * 0.5 + 0.02, (zw + zrb) * 0.5), dark))
			var lbl := Label3D.new()
			lbl.text = "POLICE"
			lbl.font_size = 64
			lbl.pixel_size = 0.006
			lbl.outline_size = 0
			lbl.modulate = Color(0.95, 0.95, 0.95)
			lbl.position = Vector3(s * (W * 0.5 + 0.02), (yb + yl) * 0.5 + 0.02, (zw + zrb) * 0.5)
			lbl.rotation.y = s * PI / 2
			body.add_child(lbl)
		box(body, Vector3(1.3, 0.08, 0.32), Vector3(0, yr + 0.07, zrf + 0.5), trim())
		out.beacons.append(box(body, Vector3(0.6, 0.14, 0.28), Vector3(-0.33, yr + 0.17, zrf + 0.5), light_mat(Color(1.0, 0.08, 0.05), 3.0)))
		out.beacons.append(box(body, Vector3(0.6, 0.14, 0.28), Vector3(0.33, yr + 0.17, zrf + 0.5), light_mat(Color(0.1, 0.3, 1.0), 3.0)))
		box(body, Vector3(W * 0.6, 0.3, 0.12), Vector3(0, yb + 0.28, fz - 0.12), black())
	var rim := Color(0.75, 0.76, 0.78) if style != 3 else Color(0.25, 0.25, 0.27)
	for z in [-wb * 0.5, wb * 0.5]:
		for s in [-1.0, 1.0]:
			wheel(car, out, s * (W * 0.5 - 0.1), z, wr, 0.24 if style < 2 else 0.3, z < 0.0, rim)


## A tall box van with a short nose: the SWAT van (navy, light bar, push
## bar) or the armoured cash van (grey-green, slit windows, heavy bumpers).
static func _van(car: Node3D, body: Node3D, out: Dictionary, paint: Color, swat: bool) -> void:
	var L := 5.6
	var W := 2.1
	var yb := 0.42
	var top := 2.45
	var wr := 0.42
	var wb := 3.4
	var pm := paint_mat(paint)
	var g := glass_mat()
	var fz := -L * 0.5
	var bz := L * 0.5
	var cab_z := fz + 1.9        # where the box starts
	var hood_y := 1.15
	out.wheel_r = wr
	out.wheelbase = wb
	# The box, the cab under it and the short hood
	out.painted.append(box(body, Vector3(W, top - yb, bz - cab_z), Vector3(0, (yb + top) * 0.5, (bz + cab_z) * 0.5), pm))
	out.painted.append(box(body, Vector3(W, hood_y - yb, cab_z - fz), Vector3(0, (yb + hood_y) * 0.5, (fz + cab_z) * 0.5), pm))
	out.painted.append(box(body, Vector3(W - 0.04, 0.08, cab_z - fz - 0.55), Vector3(0, top - 0.04, (fz + 0.55 + cab_z) * 0.5), pm))
	slope(body, Vector2(fz + 0.15, hood_y), Vector2(fz + 0.6, top - 0.06), W - 0.12, 0.05, 0, g)
	for s in [-1.0, 1.0]:
		box(body, Vector3(0.04, top - hood_y - 0.12, cab_z - fz - 0.75), Vector3(s * (W * 0.5 - 0.01), (hood_y + top) * 0.5 - 0.02, (fz + 0.7 + cab_z) * 0.5), g)
		out.painted.append(slope(body, Vector2(fz + 0.15, hood_y), Vector2(fz + 0.6, top - 0.04), 0.08, 0.08, s * (W * 0.5 - 0.04), pm))
		out.painted.append(box(body, Vector3(0.07, top - hood_y, 0.1), Vector3(s * (W * 0.5 - 0.02), (hood_y + top) * 0.5, cab_z - 0.03), pm))
		box(body, Vector3(0.2, 0.14, 0.08), Vector3(s * (W * 0.5 + 0.08), hood_y + 0.15, fz + 0.75), black())
		box(body, Vector3(0.012, hood_y - yb - 0.1, 0.02), Vector3(s * (W * 0.5 + 0.004), (yb + hood_y) * 0.5, cab_z - 0.06), black())
		box(body, Vector3(0.03, 0.04, 0.16), Vector3(s * (W * 0.5 + 0.01), hood_y - 0.1, cab_z - 0.3), chrome())
		# Running boards
		box(body, Vector3(0.18, 0.05, 1.0), Vector3(s * (W * 0.5 + 0.06), yb + 0.05, fz + 1.35), trim())
	# Seats and wheel seen through the windscreen
	box(body, Vector3(W - 0.3, 0.12, 0.35), Vector3(0, hood_y + 0.02, fz + 0.55), black())
	for s in [-0.45, 0.45]:
		box(body, Vector3(0.55, 0.6, 0.14), Vector3(s, hood_y + 0.25, cab_z - 0.25), flat(Color(0.12, 0.12, 0.12)))
	cyl(body, 0.19, 0.03, Vector3(-0.45, hood_y + 0.2, fz + 0.8), black(), Vector3(PI / 2 - 0.5, 0, 0))
	# Bumpers, grille, back doors
	var heavy := 0.3 if not swat else 0.24
	box(body, Vector3(W + 0.08, heavy, 0.24), Vector3(0, yb + 0.14, fz - 0.02), trim())
	box(body, Vector3(W + 0.08, heavy, 0.24), Vector3(0, yb + 0.14, bz + 0.02), trim())
	box(body, Vector3(W * 0.55, 0.4, 0.04), Vector3(0, yb + 0.5, fz - 0.01), black())
	for k in 4:
		box(body, Vector3(W * 0.55, 0.025, 0.05), Vector3(0, yb + 0.35 + k * 0.1, fz - 0.015), chrome())
	box(body, Vector3(0.02, top - yb - 0.25, 0.03), Vector3(0, (yb + top) * 0.5 + 0.05, bz + 0.005), black())
	for s in [-1.0, 1.0]:
		box(body, Vector3(0.04, 0.05, 0.2), Vector3(s * 0.15, yb + 1.0, bz + 0.03), chrome())
		box(body, Vector3(0.06, 0.12, 0.05), Vector3(s * (W * 0.5 - 0.1), top - 0.5, bz + 0.02), trim())
		box(body, Vector3(0.06, 0.12, 0.05), Vector3(s * (W * 0.5 - 0.1), yb + 0.6, bz + 0.02), trim())
	box(body, Vector3(W + 0.01, 0.12, L - 2.2 * wr - 0.4), Vector3(0, yb + 0.06, 0), black())
	for z in [-wb * 0.5 + 0.35, wb * 0.5 + 0.35]:
		for s in [-1.0, 1.0]:
			box(body, Vector3(0.02, wr * 1.15, wr * 2.3), Vector3(s * (W * 0.5 + 0.002), yb + wr * 0.4, z), flat(Color(0.02, 0.02, 0.02)))
	_lights(body, out, fz, bz, hood_y - 0.2, yb + 0.55, W * 0.5 - 0.3, W * 0.5 - 0.18)
	_plates(body, fz - 0.15, bz + 0.15, yb + 0.14, yb + 0.14)
	out.exhaust.append(Vector3(W * 0.35, yb, bz + 0.1))
	cyl(body, 0.05, 0.2, Vector3(W * 0.35, yb, bz + 0.05), chrome(), Vector3(PI / 2, 0, 0))
	if swat:
		# Push bar, light bar, SWAT / POLICE on the sides and the back
		for s in [-1.0, 1.0]:
			box(body, Vector3(0.08, 0.75, 0.08), Vector3(s * 0.55, yb + 0.5, fz - 0.28), black())
		box(body, Vector3(1.3, 0.08, 0.08), Vector3(0, yb + 0.85, fz - 0.28), black())
		box(body, Vector3(1.3, 0.08, 0.08), Vector3(0, yb + 0.25, fz - 0.28), black())
		box(body, Vector3(1.5, 0.08, 0.32), Vector3(0, top + 0.04, fz + 0.9), trim())
		out.beacons.append(box(body, Vector3(0.68, 0.14, 0.28), Vector3(-0.37, top + 0.14, fz + 0.9), light_mat(Color(1.0, 0.08, 0.05), 3.0)))
		out.beacons.append(box(body, Vector3(0.68, 0.14, 0.28), Vector3(0.37, top + 0.14, fz + 0.9), light_mat(Color(0.1, 0.3, 1.0), 3.0)))
		for s in [-1.0, 1.0]:
			_letters(body, "SWAT", 120, Vector3(s * (W * 0.5 + 0.02), yb + 1.25, 0.9), s * PI / 2, Color(0.95, 0.95, 0.95))
			_letters(body, "POLICE", 48, Vector3(s * (W * 0.5 + 0.02), yb + 0.6, 0.9), s * PI / 2, Color(0.95, 0.85, 0.3))
		_letters(body, "SWAT", 90, Vector3(0, top - 0.55, bz + 0.03), 0.0, Color(0.95, 0.95, 0.95))
	else:
		# Slit windows, an amber light, the company name
		for s in [-1.0, 1.0]:
			for z in [cab_z + 0.8, cab_z + 2.0]:
				box(body, Vector3(0.03, 0.12, 0.5), Vector3(s * (W * 0.5 + 0.005), top - 0.55, z), g)
			_letters(body, "CUBEBURG CASH", 56, Vector3(s * (W * 0.5 + 0.02), yb + 1.05, 0.9), s * PI / 2, Color(0.95, 0.78, 0.25))
			box(body, Vector3(0.04, 0.5, 2.6), Vector3(s * (W * 0.5 + 0.01), yb + 1.05, 0.9), flat(Color(0.12, 0.14, 0.13)))
		out.beacons.append(box(body, Vector3(0.3, 0.14, 0.3), Vector3(0, top + 0.1, fz + 0.9), light_mat(Color(1.0, 0.6, 0.05), 3.0)))
		_letters(body, "$", 140, Vector3(0, top - 0.75, bz + 0.03), 0.0, Color(0.95, 0.78, 0.25))
	var rim := Color(0.3, 0.3, 0.32)
	for z in [-wb * 0.5 + 0.35, wb * 0.5 + 0.35]:
		for s in [-1.0, 1.0]:
			wheel(car, out, s * (W * 0.5 - 0.12), z, wr, 0.32, z < 0.0, rim)


static func _letters(body: Node3D, text: String, size: int, pos: Vector3, yaw: float, c: Color) -> void:
	var lbl := Label3D.new()
	lbl.text = text
	lbl.font_size = size
	lbl.pixel_size = 0.006
	lbl.outline_size = 0
	lbl.modulate = c
	lbl.position = pos
	lbl.rotation.y = yaw
	lbl.visibility_range_end = 120.0
	body.add_child(lbl)


static func bp_of(zrf: float, zrb: float, style: int) -> float:
	return lerpf(zrf, zrb, 0.42 if style != 2 else 0.33)


## Low wedge-shaped supercar with a big rear wing.
static func _wedge(car: Node3D, body: Node3D, out: Dictionary, paint: Color) -> void:
	var L := 4.5
	var W := 1.98
	var pm := paint_mat(paint)
	var g := glass_mat()
	var fz := -L * 0.5
	var bz := L * 0.5
	out.wheel_r = 0.34
	out.wheelbase = 2.65
	out.painted.append(box(body, Vector3(W, 0.36, L - 0.3), Vector3(0, 0.42, 0.05), pm))
	out.painted.append(slope(body, Vector2(fz + 0.02, 0.5), Vector2(-0.6, 0.78), W - 0.04, 0.12, 0, pm))
	out.painted.append(box(body, Vector3(W - 0.1, 0.22, 0.3), Vector3(0, 0.36, fz + 0.15), pm))
	out.painted.append(box(body, Vector3(W, 0.3, 1.7), Vector3(0, 0.72, 1.2), pm))
	# Low cabin with a long sloping back
	slope(body, Vector2(-0.6, 0.78), Vector2(-0.02, 1.15), 1.5, 0.05, 0, g)
	out.painted.append(box(body, Vector3(1.4, 0.06, 0.7), Vector3(0, 1.16, 0.33), pm))
	slope(body, Vector2(0.68, 1.15), Vector2(1.95, 0.88), 1.36, 0.05, 0, g)
	for s in [-1.0, 1.0]:
		box(body, Vector3(0.05, 0.3, 1.25), Vector3(s * 0.73, 0.98, 0.2), g)
		out.painted.append(slope(body, Vector2(-0.6, 0.78), Vector2(-0.02, 1.16), 0.07, 0.07, s * 0.74, pm))
		out.painted.append(slope(body, Vector2(0.68, 1.16), Vector2(1.95, 0.87), 0.2, 0.08, s * 0.72, pm))
		# Side air intakes, sills, mirrors
		box(body, Vector3(0.03, 0.22, 0.7), Vector3(s * (W * 0.5 + 0.005), 0.55, 0.75), black())
		for k in 3:
			box(body, Vector3(0.04, 0.02, 0.7), Vector3(s * (W * 0.5 + 0.01), 0.48 + k * 0.07, 0.75), trim())
		box(body, Vector3(0.03, 0.08, 2.0), Vector3(s * (W * 0.5 + 0.005), 0.27, 0.0), black())
		box(body, Vector3(0.18, 0.08, 0.14), Vector3(s * (W * 0.5 + 0.06), 0.86, -0.45), pm)
		box(body, Vector3(0.012, 0.3, 0.02), Vector3(s * (W * 0.5 + 0.004), 0.5, -0.55), black())
		# Wing struts
		box(body, Vector3(0.06, 0.3, 0.12), Vector3(s * 0.62, 1.0, 2.05), black())
	for z in [-1.325, 1.325]:
		for s in [-1.0, 1.0]:
			box(body, Vector3(0.02, 0.45, 0.85), Vector3(s * (W * 0.5 + 0.002), 0.4, z), flat(Color(0.02, 0.02, 0.02)))
	out.painted.append(box(body, Vector3(2.0, 0.05, 0.42), Vector3(0, 1.17, 2.1), pm))
	box(body, Vector3(0.04, 0.2, 0.46), Vector3(-1.0, 1.12, 2.1), black())
	box(body, Vector3(0.04, 0.2, 0.46), Vector3(1.0, 1.12, 2.1), black())
	# Splitter, diffuser, slim lights
	box(body, Vector3(W + 0.06, 0.04, 0.3), Vector3(0, 0.22, fz + 0.1), black())
	box(body, Vector3(W * 0.55, 0.1, 0.03), Vector3(0, 0.4, fz - 0.005), black())
	box(body, Vector3(W - 0.2, 0.14, 0.3), Vector3(0, 0.26, bz - 0.1), black())
	for k in 4:
		box(body, Vector3(0.03, 0.14, 0.3), Vector3(-0.6 + k * 0.4, 0.26, bz - 0.08), trim())
	for s in [-1.0, 1.0]:
		out.head.append(box(body, Vector3(0.42, 0.06, 0.12), Vector3(s * 0.66, 0.58, fz + 0.2), light_mat(Color(1.0, 0.97, 0.9), 2.4), Vector3(-0.38, 0, 0)))
		out.tail.append(box(body, Vector3(0.5, 0.06, 0.04), Vector3(s * 0.62, 0.78, bz + 0.0), light_mat(Color(0.6, 0.02, 0.02), 1.0)))
		out.tail.append(box(body, Vector3(0.14, 0.1, 0.04), Vector3(s * 0.88, 0.7, bz + 0.0), light_mat(Color(0.6, 0.02, 0.02), 1.0)))
		out.reverse.append(box(body, Vector3(0.12, 0.05, 0.04), Vector3(s * 0.3, 0.78, bz + 0.0), flat(Color(0.8, 0.8, 0.8), 0.2, 0.3)))
		cyl(body, 0.06, 0.18, Vector3(s * 0.14, 0.3, bz + 0.02), chrome(), Vector3(PI / 2, 0, 0))
		out.exhaust.append(Vector3(s * 0.14, 0.3, bz + 0.12))
	_plates(body, fz - 0.03, bz + 0.03, 0.32, 0.55)
	for z in [-1.325, 1.325]:
		for s in [-1.0, 1.0]:
			wheel(car, out, s * 0.86, z, 0.34, 0.3 if z < 0 else 0.34, z < 0.0, Color(0.2, 0.2, 0.22), Color(0.95, 0.75, 0.05))


## Hypercar: a long, very low carbon tub with a bubble canopy, a roof scoop,
## big side pods, a tall rear wing and full-width light bars.
static func _hyper(car: Node3D, body: Node3D, out: Dictionary, paint: Color) -> void:
	var L := 4.8
	var W := 2.06
	var pm := paint_mat(paint)
	var g := glass_mat()
	var carbon := flat(Color(0.05, 0.05, 0.06), 0.3, 0.35)
	var fz := -L * 0.5
	var bz := L * 0.5
	out.wheel_r = 0.35
	out.wheelbase = 2.75
	# Carbon lower tub, painted upper body
	box(body, Vector3(W - 0.04, 0.16, L - 0.2), Vector3(0, 0.25, 0.02), carbon)
	out.painted.append(box(body, Vector3(W, 0.26, L - 0.5), Vector3(0, 0.45, 0.15), pm))
	# Long low nose
	out.painted.append(slope(body, Vector2(fz + 0.02, 0.36), Vector2(-0.95, 0.6), W - 0.1, 0.12, 0, pm))
	box(body, Vector3(W + 0.1, 0.04, 0.42), Vector3(0, 0.17, fz + 0.2), carbon)
	box(body, Vector3(0.9, 0.1, 0.04), Vector3(0, 0.32, fz + 0.01), black())
	# Bubble canopy
	slope(body, Vector2(-0.95, 0.6), Vector2(-0.2, 1.06), 1.3, 0.05, 0, g)
	out.painted.append(box(body, Vector3(1.16, 0.06, 0.55), Vector3(0, 1.07, 0.06), pm))
	slope(body, Vector2(0.33, 1.06), Vector2(1.05, 0.78), 1.18, 0.05, 0, g)
	# Roof scoop and the spine over the engine
	out.painted.append(box(body, Vector3(0.36, 0.2, 0.5), Vector3(0, 1.2, 0.18), pm))
	box(body, Vector3(0.26, 0.12, 0.03), Vector3(0, 1.22, -0.08), black())
	out.painted.append(slope(body, Vector2(0.43, 1.28), Vector2(1.95, 0.8), 0.2, 0.08, 0, pm))
	box(body, Vector3(1.2, 0.04, 0.9), Vector3(0, 0.79, 1.55), carbon)
	for s in [-1.0, 1.0]:
		# Side glass, side pods with big intakes, mirrors on stalks
		box(body, Vector3(0.05, 0.28, 1.0), Vector3(s * 0.64, 0.86, -0.05), g)
		out.painted.append(slope(body, Vector2(-0.95, 0.6), Vector2(-0.2, 1.07), 0.07, 0.07, s * 0.66, pm))
		out.painted.append(box(body, Vector3(0.36, 0.34, 1.9), Vector3(s * (W * 0.5 - 0.18), 0.72, 0.95), pm))
		box(body, Vector3(0.05, 0.3, 0.75), Vector3(s * (W * 0.5 + 0.005), 0.58, 0.35), black())
		for k in 4:
			box(body, Vector3(0.06, 0.02, 0.75), Vector3(s * (W * 0.5 + 0.01), 0.47 + k * 0.07, 0.35), carbon)
		box(body, Vector3(0.04, 0.08, 2.3), Vector3(s * (W * 0.5 + 0.005), 0.22, 0.0), carbon)
		box(body, Vector3(0.22, 0.07, 0.12), Vector3(s * (W * 0.5 + 0.1), 0.86, -0.55), pm)
		box(body, Vector3(0.12, 0.03, 0.03), Vector3(s * (W * 0.5 + 0.0), 0.84, -0.55), carbon)
		# Swan-neck wing pylons
		box(body, Vector3(0.06, 0.5, 0.14), Vector3(s * 0.5, 1.05, 2.12), carbon)
		# Wheel arch openings
		for z in [-1.375, 1.375]:
			box(body, Vector3(0.02, 0.42, 0.88), Vector3(s * (W * 0.5 + 0.002), 0.42, z), flat(Color(0.02, 0.02, 0.02)))
	# The rear wing
	out.painted.append(box(body, Vector3(2.0, 0.05, 0.46), Vector3(0, 1.32, 2.18), pm))
	box(body, Vector3(2.0, 0.03, 0.2), Vector3(0, 1.38, 2.36), carbon)
	box(body, Vector3(0.04, 0.26, 0.56), Vector3(-1.0, 1.28, 2.18), carbon)
	box(body, Vector3(0.04, 0.26, 0.56), Vector3(1.0, 1.28, 2.18), carbon)
	# Diffuser with big fins
	box(body, Vector3(W - 0.16, 0.18, 0.32), Vector3(0, 0.26, bz - 0.1), black())
	for k in 6:
		box(body, Vector3(0.03, 0.2, 0.36), Vector3(-0.75 + k * 0.3, 0.26, bz - 0.06), carbon)
	# Light bars front and back
	out.head.append(box(body, Vector3(W - 0.3, 0.04, 0.08), Vector3(0, 0.52, fz + 0.32), light_mat(Color(1.0, 0.97, 0.9), 2.6), Vector3(-0.3, 0, 0)))
	for s in [-1.0, 1.0]:
		out.head.append(box(body, Vector3(0.3, 0.05, 0.1), Vector3(s * 0.72, 0.5, fz + 0.36), light_mat(Color(1.0, 0.97, 0.9), 2.6), Vector3(-0.3, 0, 0)))
		out.reverse.append(box(body, Vector3(0.14, 0.04, 0.04), Vector3(s * 0.4, 0.55, bz - 0.24), flat(Color(0.8, 0.8, 0.8), 0.2, 0.3)))
	out.tail.append(box(body, Vector3(W - 0.12, 0.05, 0.04), Vector3(0, 0.64, bz - 0.24), light_mat(Color(0.6, 0.02, 0.02), 1.0)))
	# Two big centre exhausts
	for x in [-0.13, 0.13]:
		cyl(body, 0.08, 0.2, Vector3(x, 0.44, bz - 0.2), chrome(), Vector3(PI / 2, 0, 0))
		out.exhaust.append(Vector3(x, 0.44, bz - 0.06))
	_plates(body, fz - 0.03, bz - 0.1, 0.3, 0.4)
	for z in [-1.375, 1.375]:
		for s in [-1.0, 1.0]:
			wheel(car, out, s * 0.89, z, 0.35, 0.32 if z < 0 else 0.38, z < 0.0, Color(0.12, 0.12, 0.13), Color(0.55, 1.0, 0.1))


## Long-hood GT with racing stripes and a hood scoop.
static func _muscle(car: Node3D, body: Node3D, out: Dictionary, paint: Color, stripes := true) -> void:
	var L := 4.7
	var W := 1.95
	var pm := paint_mat(paint)
	var g := glass_mat()
	var fz := -L * 0.5
	var bz := L * 0.5
	out.wheel_r = 0.35
	out.wheelbase = 2.8
	var stripe_c := Color(0.06, 0.06, 0.07) if paint.get_luminance() > 0.55 else Color(0.96, 0.96, 0.96)
	var st := paint_mat(stripe_c)
	out.painted.append(box(body, Vector3(W, 0.52, L - 0.2), Vector3(0, 0.56, 0), pm))
	out.painted.append(box(body, Vector3(W - 0.06, 0.06, 2.05), Vector3(0, 0.85, -1.25), pm))
	out.painted.append(box(body, Vector3(0.5, 0.1, 0.7), Vector3(0, 0.92, -1.2), pm))
	box(body, Vector3(0.4, 0.07, 0.03), Vector3(0, 0.92, -1.56), black())
	out.painted.append(box(body, Vector3(W - 0.06, 0.06, 0.95), Vector3(0, 0.86, 1.85), pm))
	out.painted.append(box(body, Vector3(W - 0.04, 0.1, 0.12), Vector3(0, 0.93, 2.28), pm))
	for s in ([-1.0, 1.0] if stripes else []):
		out.painted.append(box(body, Vector3(0.2, 0.012, L - 0.1), Vector3(s * 0.16, 0.885, 0), st))
	# Cabin set back behind the long hood
	slope(body, Vector2(-0.24, 0.86), Vector2(0.2, 1.3), 1.5, 0.05, 0, g)
	out.painted.append(box(body, Vector3(1.5, 0.06, 0.8), Vector3(0, 1.31, 0.6), pm))
	slope(body, Vector2(1.0, 1.3), Vector2(1.42, 0.88), 1.42, 0.05, 0, g)
	for s in [-1.0, 1.0]:
		box(body, Vector3(0.05, 0.4, 1.25), Vector3(s * 0.75, 1.07, 0.55), g)
		out.painted.append(slope(body, Vector2(-0.24, 0.86), Vector2(0.2, 1.31), 0.07, 0.07, s * 0.76, pm))
		out.painted.append(slope(body, Vector2(1.0, 1.31), Vector2(1.42, 0.87), 0.22, 0.08, s * 0.72, pm))
		box(body, Vector3(0.18, 0.1, 0.12), Vector3(s * (W * 0.5 + 0.06), 0.95, -0.1), chrome())
		box(body, Vector3(0.012, 0.42, 0.02), Vector3(s * (W * 0.5 + 0.004), 0.58, -0.18), black())
		box(body, Vector3(0.012, 0.42, 0.02), Vector3(s * (W * 0.5 + 0.004), 0.58, 1.1), black())
		box(body, Vector3(0.03, 0.04, 0.16), Vector3(s * (W * 0.5 + 0.01), 0.74, 0.85), chrome())
		box(body, Vector3(0.03, 0.12, 0.5), Vector3(s * (W * 0.5 + 0.005), 0.55, 1.5), black())
	for z in [-1.4, 1.4]:
		for s in [-1.0, 1.0]:
			box(body, Vector3(0.02, 0.5, 0.88), Vector3(s * (W * 0.5 + 0.002), 0.45, z), flat(Color(0.02, 0.02, 0.02)))
	# Chrome bumpers, a wide black grille with round lights
	box(body, Vector3(W + 0.06, 0.16, 0.14), Vector3(0, 0.34, fz - 0.02), chrome())
	box(body, Vector3(W + 0.06, 0.16, 0.14), Vector3(0, 0.34, bz + 0.02), chrome())
	box(body, Vector3(W - 0.2, 0.26, 0.04), Vector3(0, 0.6, fz + 0.09), black())
	for s in [-1.0, 1.0]:
		out.head.append(cyl(body, 0.11, 0.06, Vector3(s * 0.66, 0.6, fz + 0.08), light_mat(Color(1.0, 0.96, 0.85), 2.2), Vector3(PI / 2, 0, 0)))
		out.tail.append(box(body, Vector3(0.6, 0.12, 0.04), Vector3(s * 0.55, 0.72, bz + 0.1), light_mat(Color(0.6, 0.02, 0.02), 1.0)))
		out.reverse.append(box(body, Vector3(0.12, 0.1, 0.04), Vector3(s * 0.12, 0.72, bz + 0.1), flat(Color(0.8, 0.8, 0.8), 0.2, 0.3)))
		cyl(body, 0.055, 0.22, Vector3(s * 0.7, 0.26, bz + 0.05), chrome(), Vector3(PI / 2, 0, 0))
		out.exhaust.append(Vector3(s * 0.7, 0.26, bz + 0.18))
	_plates(body, fz - 0.1, bz + 0.1, 0.34, 0.5)
	for z in [-1.4, 1.4]:
		for s in [-1.0, 1.0]:
			wheel(car, out, s * 0.86, z, 0.35, 0.3 if z < 0 else 0.36, z < 0.0, Color(0.8, 0.8, 0.82), Color(0.85, 0.1, 0.08))
