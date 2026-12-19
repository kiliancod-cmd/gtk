extends RefCounted
## The guns: what each team carries, how each gun behaves, how it looks,
## and what the gun shop sells.
##
## Cops:      Glock, pump shotgun, AR-15 (issued by the department)
## Convicts:  fists. Cubeburg Arms sells them a Glock, a sawed-off double
##            barrel and a rocket launcher, plus ammo and body armour
##
## Models are low-poly: a handful of boxes and six-sided tubes with flat
## shading, baked into one mesh per gun (vertex colours, one draw call) and
## shared by everyone holding that gun. Gun space: the hand grips the origin,
## the barrel points along -Z, the top of the gun is +Y, sizes in metres
## (drawn a bit larger than life to match the chunky people).

const LOADOUT := {
	"cop": ["glock", "shotgun", "ar15"],
	"robber": ["fists"],
}
# Every weapon has a number, so other players can be told which one you hold
const ALL := ["fists", "glock", "sawnoff", "rocket", "shotgun", "ar15"]
# Cubeburg Arms: [id, price of the gun, rounds that come with it, price of a box of ammo, rounds in a box]
const SHOP := [
	["glock", 250, 51, 40, 51],
	["sawnoff", 900, 20, 60, 20],
	["rocket", 5000, 4, 800, 4],
]
const ARMOUR_PRICE := 350
const LOCKPICK_PRICE := 200

# pellets: projectiles per shot. clip: shots before a reload (0 = no reloading).
# after: sound played a moment after the shot (racking the pump).
const STATS := {
	"fists": {"name": "Fists", "dmg": 16.0, "rate": 0.45, "auto": false, "ammo": 0, "spread": 0.0,
		"kind": "melee", "pellets": 1, "range": 2.1, "sound": "punch", "refill": 0, "two_hand": false},
	"glock": {"name": "Glock", "dmg": 30.0, "rate": 0.2, "auto": false, "ammo": 170, "spread": 0.007,
		"kind": "hit", "pellets": 1, "range": 300.0, "sound": "glock", "refill": 85, "two_hand": false},
	"shotgun": {"name": "Shotgun", "dmg": 13.0, "rate": 0.85, "auto": false, "ammo": 48, "spread": 0.045,
		"kind": "hit", "pellets": 9, "range": 70.0, "sound": "shotgun", "after": "pump", "refill": 24, "two_hand": true},
	"ar15": {"name": "AR-15", "dmg": 28.0, "rate": 0.11, "auto": false, "ammo": 300, "spread": 0.006,
		"kind": "hit", "pellets": 1, "range": 400.0, "sound": "ar15", "refill": 150, "two_hand": true},
	"sawnoff": {"name": "Sawed-off", "dmg": 14.0, "rate": 0.2, "auto": false, "ammo": 40, "spread": 0.09,
		"kind": "hit", "pellets": 10, "range": 40.0, "sound": "sawnoff", "clip": 2, "reload": 1.4, "refill": 20, "two_hand": true},
	"rocket": {"name": "Rocket launcher", "dmg": 140.0, "rate": 0.9, "auto": false, "ammo": 30, "spread": 0.0,
		"kind": "rocket", "pellets": 1, "range": 400.0, "sound": "rocket", "refill": 10, "two_hand": true},
}

const SCALE := 1.5
const BLACK := Color(0.11, 0.11, 0.12)
const GREY := Color(0.24, 0.25, 0.27)
const STEEL := Color(0.36, 0.37, 0.4)
const BLUED := Color(0.18, 0.2, 0.24)
const WOOD := Color(0.5, 0.29, 0.14)
const OLIVE := Color(0.33, 0.37, 0.22)

static var _meshes := {}
static var _mat: StandardMaterial3D


## What a team starts with, each a fresh copy (ammo is per player).
static func loadout(team: String) -> Array:
	var r: Array = []
	for id in LOADOUT[team]:
		r.append(make(id))
	return r


static func make(id: String, ammo := -1) -> Dictionary:
	var w: Dictionary = STATS[id].duplicate()
	w.id = id
	w.clip = w.get("clip", 0)
	w.reload = w.get("reload", 0.0)
	w.loaded = w.clip
	if ammo >= 0:
		w.ammo = ammo
	return w


static func is_melee(w: Dictionary) -> bool:
	return w.kind == "melee"


static func material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.roughness = 0.55
		_mat.metallic = 0.35
	return _mat


static func mesh(id: String) -> ArrayMesh:
	if not _meshes.has(id):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(-1)          # flat shading: every face keeps its own normal
		match id:
			"glock":
				_glock(st)
			"shotgun":
				_shotgun(st)
			"ar15":
				_ar15(st)
			"sawnoff":
				_sawnoff(st)
			_:
				_launcher(st)
		st.generate_normals()
		_meshes[id] = st.commit()
	return _meshes[id]


## A ready-to-use model of a gun.
static func model(id: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(id)
	mi.material_override = material()
	mi.scale = Vector3.ONE * SCALE
	return mi


# ---------------------------------------------------------------- the guns

static func _glock(st: SurfaceTool) -> void:
	_box(st, Vector3(0.03, 0.034, 0.19), Vector3(0, 0.05, -0.075), GREY)            # slide
	_box(st, Vector3(0.031, 0.006, 0.05), Vector3(0, 0.05, -0.03), BLACK)           # ejection port
	_box(st, Vector3(0.028, 0.022, 0.16), Vector3(0, 0.024, -0.07), BLACK)          # frame
	_box(st, Vector3(0.006, 0.01, 0.01), Vector3(0, 0.072, -0.16), BLACK)           # front sight
	_box(st, Vector3(0.02, 0.01, 0.01), Vector3(0, 0.072, 0.01), BLACK)             # rear sight
	_box(st, Vector3(0.03, 0.11, 0.048), Vector3(0, -0.035, 0.004), BLACK, Vector3(0.28, 0, 0))   # grip
	_box(st, Vector3(0.008, 0.008, 0.045), Vector3(0, -0.002, -0.06), BLACK)        # trigger guard
	_box(st, Vector3(0.006, 0.02, 0.006), Vector3(0, 0.005, -0.04), GREY)           # trigger
	_tube(st, 0.007, 0.007, 0.01, Vector3(0, 0.052, -0.172), BLACK, 6)              # muzzle


static func _shotgun(st: SurfaceTool) -> void:
	_tube(st, 0.013, 0.013, 0.52, Vector3(0, 0.05, -0.43), BLUED, 6)              # barrel
	_tube(st, 0.012, 0.012, 0.42, Vector3(0, 0.022, -0.38), BLACK, 6)             # magazine tube
	_box(st, Vector3(0.042, 0.04, 0.16), Vector3(0, 0.025, -0.33), BLACK)           # pump
	for k in 4:
		_box(st, Vector3(0.044, 0.004, 0.012), Vector3(0, 0.046, -0.39 + k * 0.035), GREY)   # pump grooves
	_box(st, Vector3(0.042, 0.065, 0.2), Vector3(0, 0.04, -0.07), BLACK)            # receiver
	_box(st, Vector3(0.008, 0.012, 0.01), Vector3(0, 0.062, -0.685), STEEL)         # bead sight
	_box(st, Vector3(0.03, 0.1, 0.045), Vector3(0, -0.035, 0.03), BLACK, Vector3(0.35, 0, 0))     # pistol grip
	_box(st, Vector3(0.008, 0.008, 0.06), Vector3(0, 0.0, -0.03), BLACK)            # trigger guard
	_box(st, Vector3(0.036, 0.05, 0.28), Vector3(0, 0.0, 0.19), BLACK, Vector3(0.12, 0, 0))       # stock
	_box(st, Vector3(0.038, 0.075, 0.025), Vector3(0, -0.02, 0.33), GREY)           # butt pad


static func _ar15(st: SurfaceTool) -> void:
	_box(st, Vector3(0.034, 0.045, 0.2), Vector3(0, 0.045, -0.03), BLACK)           # upper receiver
	_box(st, Vector3(0.028, 0.035, 0.15), Vector3(0, 0.008, -0.02), GREY)           # lower receiver
	_box(st, Vector3(0.022, 0.012, 0.48), Vector3(0, 0.074, -0.17), BLACK)          # top rail
	for k in 10:
		_box(st, Vector3(0.024, 0.006, 0.01), Vector3(0, 0.082, -0.37 + k * 0.045), GREY)   # rail teeth
	_tube(st, 0.026, 0.026, 0.3, Vector3(0, 0.045, -0.28), BLACK, 6)              # handguard
	_tube(st, 0.008, 0.008, 0.16, Vector3(0, 0.045, -0.5), BLUED, 6)              # barrel
	_tube(st, 0.012, 0.012, 0.04, Vector3(0, 0.045, -0.58), BLACK, 6)             # flash hider
	_box(st, Vector3(0.008, 0.05, 0.012), Vector3(0, 0.09, -0.4), BLACK)            # front sight post
	_box(st, Vector3(0.024, 0.028, 0.035), Vector3(0, 0.094, 0.03), BLACK)          # rear sight
	_box(st, Vector3(0.024, 0.13, 0.06), Vector3(0, -0.07, -0.07), GREY, Vector3(-0.18, 0, 0))    # magazine
	_box(st, Vector3(0.028, 0.09, 0.036), Vector3(0, -0.04, 0.05), BLACK, Vector3(0.38, 0, 0))    # pistol grip
	_box(st, Vector3(0.008, 0.008, 0.06), Vector3(0, -0.015, 0.0), BLACK)           # trigger guard
	_tube(st, 0.016, 0.016, 0.16, Vector3(0, 0.03, 0.15), BLACK, 6)               # buffer tube
	_box(st, Vector3(0.036, 0.075, 0.13), Vector3(0, 0.005, 0.27), BLACK)           # stock
	_box(st, Vector3(0.038, 0.08, 0.02), Vector3(0, 0.005, 0.34), GREY)             # butt pad


static func _sawnoff(st: SurfaceTool) -> void:
	for s in [-1.0, 1.0]:
		_tube(st, 0.015, 0.015, 0.3, Vector3(s * 0.0155, 0.045, -0.25), BLUED, 6)   # barrels
		_tube(st, 0.009, 0.009, 0.005, Vector3(s * 0.0155, 0.045, -0.402), Color(0.02, 0.02, 0.02), 6)  # bores
	_box(st, Vector3(0.006, 0.006, 0.28), Vector3(0, 0.062, -0.25), BLUED)          # rib
	_box(st, Vector3(0.05, 0.03, 0.15), Vector3(0, 0.017, -0.19), WOOD)             # forend
	_box(st, Vector3(0.05, 0.06, 0.1), Vector3(0, 0.035, -0.05), STEEL)             # action
	_box(st, Vector3(0.012, 0.018, 0.02), Vector3(0, 0.074, -0.015), STEEL)         # top lever
	for s in [-1.0, 1.0]:
		_box(st, Vector3(0.008, 0.016, 0.012), Vector3(s * 0.012, 0.07, 0.01), BLUED)  # hammers
	_box(st, Vector3(0.04, 0.11, 0.055), Vector3(0, -0.035, 0.035), WOOD, Vector3(0.45, 0, 0))  # sawn-down grip
	_box(st, Vector3(0.008, 0.008, 0.05), Vector3(0, -0.002, -0.02), BLUED)         # trigger guard


static func _launcher(st: SurfaceTool) -> void:
	_tube(st, 0.05, 0.05, 0.95, Vector3(0, 0.11, -0.1), OLIVE, 6)                 # tube
	_tube(st, 0.062, 0.062, 0.05, Vector3(0, 0.11, -0.56), Color(0.2, 0.22, 0.14), 6)    # front ring
	_tube(st, 0.075, 0.03, 0.2, Vector3(0, 0.11, -0.69), Color(0.42, 0.44, 0.3), 6)      # warhead
	_tube(st, 0.03, 0.005, 0.12, Vector3(0, 0.11, -0.85), Color(0.42, 0.44, 0.3), 6)     # nose
	_tube(st, 0.05, 0.075, 0.16, Vector3(0, 0.11, 0.45), Color(0.2, 0.22, 0.14), 6)      # flared back end
	_box(st, Vector3(0.03, 0.1, 0.045), Vector3(0, 0.01, 0.0), BLACK, Vector3(0.3, 0, 0))   # grip
	_box(st, Vector3(0.03, 0.09, 0.04), Vector3(0, 0.03, -0.3), BLACK, Vector3(0.2, 0, 0))  # front grip
	_box(st, Vector3(0.008, 0.008, 0.05), Vector3(0, 0.035, -0.03), BLACK)          # trigger guard
	_box(st, Vector3(0.02, 0.06, 0.06), Vector3(-0.055, 0.15, -0.15), BLACK)        # sight
	_box(st, Vector3(0.015, 0.015, 0.012), Vector3(-0.055, 0.185, -0.15), Color(0.6, 0.7, 0.8))


# ---------------------------------------------------------------- building blocks

## A box, optionally tilted by the euler angles rot.
static func _box(st: SurfaceTool, size: Vector3, c: Vector3, col: Color, rot := Vector3.ZERO) -> void:
	var b := Basis.from_euler(rot)
	var h := size * 0.5
	var p: Array = []
	for i in 8:
		p.append(c + b * Vector3(h.x * (1 if i & 1 else -1), h.y * (1 if i & 2 else -1), h.z * (1 if i & 4 else -1)))
	# Faces as quads, corners counter-clockwise seen from outside
	for f in [[0, 2, 3, 1], [4, 5, 7, 6], [0, 1, 5, 4], [2, 6, 7, 3], [0, 4, 6, 2], [1, 3, 7, 5]]:
		_quad(st, p[f[0]], p[f[1]], p[f[2]], p[f[3]], col)


## A tube along Z with `sides` flat sides (a cone if r1 != r2), centred at c.
## r1 is the radius at the back (+Z end), r2 at the front.
static func _tube(st: SurfaceTool, r1: float, r2: float, length: float, c: Vector3, col: Color, sides := 6) -> void:
	var back := c + Vector3(0, 0, length * 0.5)
	var front := c - Vector3(0, 0, length * 0.5)
	for i in sides:
		var a0 := TAU * i / sides + PI / sides
		var a1 := TAU * (i + 1) / sides + PI / sides
		var d0 := Vector3(cos(a0), sin(a0), 0)
		var d1 := Vector3(cos(a1), sin(a1), 0)
		_quad(st, back + d1 * r1, back + d0 * r1, front + d0 * r2, front + d1 * r2, col)
		_tri(st, back, back + d0 * r1, back + d1 * r1, col)
		if r2 > 0.0005:
			_tri(st, front, front + d1 * r2, front + d0 * r2, col)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	_tri(st, a, b, c, col)
	_tri(st, a, c, d, col)


## Godot treats clockwise triangles (seen from outside) as the front, so
## the counter-clockwise corners above are added in reverse.
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	st.set_color(col)
	st.add_vertex(a)
	st.set_color(col)
	st.add_vertex(c)
	st.set_color(col)
	st.add_vertex(b)
