extends Node3D
## Third-person camera. Mouse orbits on foot; behind the vehicle when driving;
## a chase cam for planes.

var target: Node3D
var yaw := 0.0
var pitch := -0.25
var height := 1.6
var spring: SpringArm3D
var cam: Camera3D
var shake_amt := 0.0
var mouse_idle := 10.0


func _ready() -> void:
	top_level = true
	spring = SpringArm3D.new()
	spring.collision_mask = Game.L_WORLD
	spring.margin = 0.3
	var sh := SphereShape3D.new()
	sh.radius = 0.25
	spring.shape = sh
	add_child(spring)
	cam = Camera3D.new()
	cam.cull_mask &= ~(1 << 10)   # layer 11 holds minimap-only markers
	cam.fov = 70.0
	cam.far = 1500.0
	cam.current = true
	spring.add_child(cam)


func follow(t: Node3D, dist: float, h: float) -> void:
	target = t
	spring.spring_length = dist
	height = h
	spring.clear_excluded_objects()
	if t is CollisionObject3D:
		spring.add_excluded_object(t.get_rid())
	if Game.player:
		spring.add_excluded_object(Game.player.get_rid())


func shake(amount: float) -> void:
	shake_amt = maxf(shake_amt, amount)


func chase_mode() -> bool:
	return target != null and target.has_method("is_plane")


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not chase_mode():
		yaw -= e.relative.x * 0.0025
		pitch = clampf(pitch - e.relative.y * 0.0025, -1.35, 0.7)
		mouse_idle = 0.0


func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	mouse_idle += delta
	global_position = target.global_position + Vector3.UP * height
	# Over-the-shoulder on foot so the crosshair isn't blocked by the player
	if target == Game.player:
		global_position += Basis(Vector3.UP, yaw).x * 0.7
	if chase_mode():
		var tb := target.global_transform.basis
		var want := Basis(Vector3.UP, target.global_rotation.y) * Basis(Vector3.RIGHT, -0.18)
		# follow pitch and roll partly so the horizon tilts with the plane
		want = Basis(Quaternion(want).slerp(Quaternion(tb.orthonormalized()), 0.6))
		global_transform.basis = Basis(Quaternion(global_transform.basis.orthonormalized()).slerp(Quaternion(want), clampf(4.0 * delta, 0.0, 1.0)))
		var e := global_transform.basis.get_euler()
		yaw = e.y
		pitch = e.x
	else:
		if target.has_method("is_car") and mouse_idle > 1.5:
			yaw = lerp_angle(yaw, target.global_rotation.y, clampf(2.5 * delta, 0.0, 1.0))
			pitch = lerpf(pitch, -0.22, clampf(delta, 0.0, 1.0))
		rotation = Vector3(pitch, yaw, 0)
	if shake_amt > 0.0:
		cam.h_offset = randf_range(-1, 1) * shake_amt * 0.4
		cam.v_offset = randf_range(-1, 1) * shake_amt * 0.4
		shake_amt = move_toward(shake_amt, 0.0, delta * 2.0)
	else:
		cam.h_offset = 0.0
		cam.v_offset = 0.0
