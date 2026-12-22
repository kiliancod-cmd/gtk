extends Node3D
## Third-person camera. Mouse orbits on foot; behind the vehicle when driving;
## a chase cam for planes (the mouse looks around it, and the view swings
## back behind the plane once you leave the mouse alone).

const PITCH_UP := 1.25        # how far up you can look (and aim) on foot: high enough for a helicopter overhead
const PITCH_DOWN := -1.35

var target: Node3D
var yaw := 0.0
var pitch := -0.25
var height := 1.6
var spring: SpringArm3D
var cam: Camera3D
var shake_amt := 0.0
var mouse_idle := 10.0
var look_yaw := 0.0          # in a plane: how far the mouse turned the view
var look_pitch := 0.0
var _chase_basis := Basis()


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
	cam.fov = float(Game.opt("fov"))
	cam.far = 1500.0
	cam.current = true
	spring.add_child(cam)


func follow(t: Node3D, dist: float, h: float) -> void:
	target = t
	_chase_basis = global_transform.basis
	look_yaw = 0.0
	look_pitch = 0.0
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
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		# Mouse sensitivity and up/down inverting come from the options (Esc menu)
		var s: float = Game.opt("sens")
		var dy: float = e.relative.y * (-1.0 if Game.opt("invert_y") else 1.0)
		if chase_mode():
			look_yaw = wrapf(look_yaw - e.relative.x * 0.0035 * s, -PI, PI)
			look_pitch = clampf(look_pitch - dy * 0.0035 * s, -1.2, 0.9)
		else:
			yaw -= e.relative.x * 0.0025 * s
			pitch = clampf(pitch - dy * 0.0025 * s, PITCH_DOWN, PITCH_UP)
		mouse_idle = 0.0


func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	mouse_idle += delta
	global_position = target.global_position + Vector3.UP * height
	# Over-the-shoulder on foot so the crosshair isn't blocked by the player
	if target == Game.player:
		# Looking steeply up (at a helicopter): further over the shoulder and a bit
		# higher, so we look past our own back rather than into it
		var up_k := clampf((pitch - 0.5) / (PITCH_UP - 0.5), 0.0, 1.0)
		global_position += Basis(Vector3.UP, yaw).x * (0.7 + 0.55 * up_k) + Vector3.UP * 0.45 * up_k
	if chase_mode():
		var tb := target.global_transform.basis
		var want := Basis(Vector3.UP, target.global_rotation.y) * Basis(Vector3.RIGHT, -0.18)
		# follow pitch and roll partly so the horizon tilts with the plane
		want = Basis(Quaternion(want).slerp(Quaternion(tb.orthonormalized()), 0.6))
		_chase_basis = Basis(Quaternion(_chase_basis.orthonormalized()).slerp(Quaternion(want), clampf(4.0 * delta, 0.0, 1.0)))
		# The mouse turns the view around the plane; let go and it swings back behind
		if mouse_idle > 2.0:
			look_yaw = lerp_angle(look_yaw, 0.0, clampf(2.0 * delta, 0.0, 1.0))
			look_pitch = lerpf(look_pitch, 0.0, clampf(2.0 * delta, 0.0, 1.0))
		global_transform.basis = _chase_basis * Basis(Vector3.UP, look_yaw) * Basis(Vector3.RIGHT, look_pitch)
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
