extends RigidBody3D
## A piece of building that lost its support. It falls, tumbles, then crumbles away.

const VB = preload("res://scripts/voxel_building.gd")

var life := 7.0
var size := Vector3.ONE
var crushed := {}


## d is a compact block of colour slots, w x h x dp voxels; origin is its world-space minimum corner.
func setup(d: PackedByteArray, w: int, h: int, dp: int, pal: Array, origin: Vector3, count: int) -> void:
	collision_layer = Game.L_DEBRIS
	collision_mask = Game.L_WORLD | Game.L_VEHICLE
	size = Vector3(w, h, dp) * VB.VS
	var center := size * 0.5
	mass = maxf(count * 0.04, 5.0)
	global_position = origin + center
	var r: Array
	if count > 12000:
		# A big piece (a whole tower top) is meshed with 1 m blocks to keep it quick
		var w2 := (w + 1) / 2
		var h2 := (h + 1) / 2
		var d2 := (dp + 1) / 2
		var c2 := PackedByteArray()
		c2.resize(w2 * h2 * d2)
		for y in h2:
			for z in d2:
				for x in w2:
					var v := 0
					for o in 8:
						var xx := x * 2 + (o & 1)
						var yy := y * 2 + ((o >> 1) & 1)
						var zz := z * 2 + (o >> 2)
						if xx < w and yy < h and zz < dp:
							v = d[xx + w * (zz + dp * yy)]
							if v != 0:
								break
					c2[x + w2 * (z + d2 * y)] = v
		r = VB.build_arrays(c2, w2, h2, d2, pal, -center, VB.VS * 2.0)
	else:
		r = VB.build_arrays(d, w, h, dp, pal, -center)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = r[0]
	arr[Mesh.ARRAY_NORMAL] = r[1]
	arr[Mesh.ARRAY_COLOR] = r[2]
	arr[Mesh.ARRAY_INDEX] = r[3]
	var am := ArrayMesh.new()
	if (r[0] as PackedVector3Array).size() > 0:
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.material_override = VB.shared_mat
	add_child(mi)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size * 0.95
	cs.shape = bs
	add_child(cs)
	# A gentle random tip so towers topple instead of dropping straight down.
	angular_velocity = Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.4, 0.4))
	# A tall piece leans over its narrow side, enough to topple when it lands
	if size.y > 1.5 * minf(size.x, size.z):
		var tip := randf_range(0.7, 1.0) * (1.0 if randf() < 0.5 else -1.0)
		if size.z < size.x:
			angular_velocity.x = tip
		else:
			angular_velocity.z = tip
	linear_velocity = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))


func _physics_process(delta: float) -> void:
	life -= delta
	# Anyone caught underneath gets flattened.
	if linear_velocity.y < -4.0:
		for n in get_tree().get_nodes_in_group("damageable"):
			if crushed.has(n):
				continue
			var lp: Vector3 = n.global_position - global_position
			if absf(lp.x) < size.x * 0.5 + 0.5 and absf(lp.z) < size.z * 0.5 + 0.5 and lp.y < -size.y * 0.5 + 0.5 and lp.y > -size.y * 0.5 - 3.0:
				crushed[n] = true
				n.take_damage(200.0, null, n.global_position)
	if life <= 0.0:
		for i in 10:
			Game.puff(global_position + Vector3(randf_range(-1, 1) * size.x * 0.5, randf_range(-1, 1) * size.y * 0.5, randf_range(-1, 1) * size.z * 0.5),
				Color(0.55, 0.52, 0.48, 0.8), 2.0, 1.5)
		queue_free()
