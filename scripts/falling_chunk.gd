extends RigidBody3D
## A piece of building that lost its support. It falls, tumbles, then crumbles away.
## A toppling piece (the top of a building whose base gave way) leans over,
## smashes holes in whatever it hits on the way down and flattens anyone under it.

const VB = preload("res://scripts/voxel_building.gd")

var life := 7.0
var size := Vector3.ONE
var crushed := {}
# The building it broke off: until that building has rebuilt its collision
# shapes (a few frames) the piece waits, or the old shapes would shove it away
var src: Node = null
var _hold_t := 0.0
var _lv0 := Vector3.ZERO
var _av0 := Vector3.ZERO
var _tip_axis := Vector3.ZERO
var _tip_t := 0.0           # how much longer it gets pushed over
var _tip_up0 := Vector3.UP
var _tip_until := 0.5       # tilt (radians) past which gravity takes over
var _crumble_t := 0.0
var _smash_t := 0.0
var _boom_t := 0.0


## d is a compact block of colour slots, w x h x dp voxels; origin is its world-space minimum corner.
func setup(d: PackedByteArray, w: int, h: int, dp: int, pal: Array, origin: Vector3, count: int) -> void:
	collision_layer = Game.L_DEBRIS
	collision_mask = Game.L_WORLD | Game.L_VEHICLE
	contact_monitor = true
	max_contacts_reported = 8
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
					# Prefer the voxel nearest the outside, so the windows show on every side
					var flip := (1 if x * 2 >= w / 2 else 0) | ((1 if y * 2 >= h / 2 else 0) << 1) | ((1 if z * 2 >= dp / 2 else 0) << 2)
					for o0 in 8:
						var o := o0 ^ flip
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


## The base gave way on one side: lean over towards dir (flat, unit length).
## It keeps being shoved over until it has leaned past its tipping point (its
## weight hangs out beyond the edge it pivots on); if it gets wedged on the
## stump below, the stump crumbles under it. Then gravity does the rest.
func topple(dir: Vector3) -> void:
	_tip_axis = Vector3.UP.cross(dir).normalized()
	_tip_up0 = global_transform.basis.y
	var across := absf(dir.x) * size.x + absf(dir.z) * size.z
	_tip_until = minf(atan2(across, size.y) + 0.25, 1.2)
	_tip_t = 16.0
	angular_velocity = _tip_axis * 0.12
	linear_velocity = dir * 0.3
	life = 16.0 + size.y * 0.15
	Sfx.play("creak", global_position - Vector3.UP * size.y * 0.4, 6.0, randf_range(0.85, 1.05), 40.0)


func _physics_process(delta: float) -> void:
	if src != null:
		if _hold_t == 0.0:
			_lv0 = linear_velocity
			_av0 = angular_velocity
		if is_instance_valid(src) and not src.dirty.is_empty() and _hold_t < 2.0:
			_hold_t += delta
			freeze = true
			return
		src = null
		freeze = false
		linear_velocity = _lv0
		angular_velocity = _av0
	life -= delta
	if _tip_t > 0.0:
		_tip_t -= delta
		var tilt := global_transform.basis.y.angle_to(_tip_up0)
		if tilt > 1.35:
			_tip_t = 0.0
		else:
			if tilt < _tip_until:
				# Enough push to keep a tall piece tipping until gravity takes over
				var h := maxf(size.y, 2.0)
				var inertia := mass * (h * h + size.x * size.x) / 12.0
				apply_torque(_tip_axis * inertia * clampf(6.0 / h, 0.15, 1.2))
			# Propped up on something (the stump, the building next door)?
			# Its weight grinds through it.
			_crumble_t -= delta
			if _crumble_t <= 0.0 and angular_velocity.length() < 0.2:
				_crumble_t = 0.2
				_crumble()
	var spin := angular_velocity.length() * maxf(size.y, size.x) * 0.5
	var moving := linear_velocity.length() > 3.0 or spin > 3.0
	# Anyone caught under it or in its way gets flattened.
	if moving:
		var inv := global_transform.affine_inverse()
		for n in get_tree().get_nodes_in_group("damageable"):
			if crushed.has(n) or n == self:
				continue
			var lp: Vector3 = inv * (n.global_position + Vector3.UP * 0.8)
			if absf(lp.x) < size.x * 0.5 + 0.6 and absf(lp.y) < size.y * 0.5 + 0.9 and absf(lp.z) < size.z * 0.5 + 0.6:
				crushed[n] = true
				n.take_damage(200.0, null, n.global_position)
	_smash_t -= delta
	_boom_t -= delta
	if _smash_t <= 0.0 and (moving or size.y > 6.0):
		_smash_t = 0.1
		_smash()
	if life <= 0.0:
		for i in 10:
			Game.puff(global_position + Vector3(randf_range(-1, 1) * size.x * 0.5, randf_range(-1, 1) * size.y * 0.5, randf_range(-1, 1) * size.z * 0.5),
				Color(0.55, 0.52, 0.48, 0.8), 2.0, 1.5)
		queue_free()


## Wedged on what is left of the building below, or leaning on the one next
## door: grind it away under the piece.
func _crumble() -> void:
	if Net.active and not Net.is_host:
		return
	var st := PhysicsServer3D.body_get_direct_state(get_rid())
	if st == null:
		return
	var done := 0
	for i in st.get_contact_count():
		var col = st.get_contact_collider_object(i)
		if col == null or not col.has_method("destroy_sphere") or done >= 4:
			continue
		var at: Vector3 = st.get_contact_collider_position(i)
		var r := clampf(size.y * 0.04, 1.8, 2.8)
		col.destroy_sphere(at, r)
		Net.voxel_op("s", col.index, at, Vector3(r, 0, 0))
		Game.puff(at, Color(0.6, 0.57, 0.52, 0.85), 2.0, 1.5)
		done += 1
	if done > 0:
		Sfx.play("crash", global_position - Vector3.UP * size.y * 0.45, 2.0, randf_range(0.5, 0.7), 30.0)


## Hitting buildings knocks holes in them; hitting the ground throws up dust.
## Online only the host decides what breaks and tells everyone (the pieces
## don't fall exactly the same way on every computer).
func _smash() -> void:
	var st := PhysicsServer3D.body_get_direct_state(get_rid())
	if st == null:
		return
	var decide := not Net.active or Net.is_host
	var broke := 0
	for i in st.get_contact_count():
		var v := st.get_contact_local_velocity_at_position(i).length()
		if v < 4.0:
			continue
		var col = st.get_contact_collider_object(i)
		var at: Vector3 = st.get_contact_collider_position(i)
		if col != null and col.has_method("destroy_sphere"):
			if decide and broke < 3:
				var r := clampf(v * 0.22, 1.2, 3.2)
				col.destroy_sphere(at, r)
				Net.voxel_op("s", col.index, at, Vector3(r, 0, 0))
				broke += 1
		elif v > 6.0 and _boom_t <= 0.0:
			_boom_t = 0.6
			for k in 6:
				Game.puff(at + Vector3(randf_range(-4, 4), randf_range(0, 2), randf_range(-4, 4)), Color(0.6, 0.57, 0.52, 0.85), 3.0, 2.5)
			Sfx.play("collapse", at, 6.0, randf_range(0.85, 1.1), 45.0)
			if Game.cam_rig:
				Game.cam_rig.shake(clampf(1.0 - Game.cam_rig.global_position.distance_to(at) / 120.0, 0.0, 0.8) * clampf(size.y / 20.0, 0.3, 1.0))
