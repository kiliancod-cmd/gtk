extends RigidBody3D
## A piece of building that lost its support. It falls, tumbles, then crumbles away.

const VB = preload("res://scripts/voxel_building.gd")

var life := 7.0
var size := Vector3.ONE
var crushed := {}


func setup(d: PackedByteArray, w: int, h: int, dp: int, pal: Array, origin: Vector3, lo: Vector3i, hi: Vector3i, count: int) -> void:
	collision_layer = Game.L_DEBRIS
	collision_mask = Game.L_WORLD | Game.L_VEHICLE
	size = Vector3(hi - lo)
	var center := Vector3(lo) + size * 0.5
	mass = maxf(count * 0.3, 5.0)
	global_position = origin + center
	var r := VB.build_arrays(d, w, h, dp, pal, -center)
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
