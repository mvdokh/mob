class_name ItemPlans
## How tools, weapons and other finds are put together. Each is made once and then shared.
## Things you hold point along -Z, with your hand at the origin.

const WOOD := Color(0.42, 0.27, 0.15)
const PALE_WOOD := Color(0.62, 0.46, 0.28)
const RED_WOOD := Color(0.38, 0.20, 0.11)
const STEEL := Color(0.72, 0.74, 0.77)
const EDGE := Color(0.88, 0.90, 0.92)
const IRON := Color(0.23, 0.23, 0.25)
const BRASS := Color(0.86, 0.62, 0.26)
const LEATHER := Color(0.33, 0.20, 0.12)
const DARK_LEATHER := Color(0.17, 0.12, 0.09)
const ROPE := Color(0.70, 0.58, 0.38)
const LINEN := Color(0.80, 0.74, 0.60)
const RED := Color(0.64, 0.13, 0.11)
const BLUE := Color(0.20, 0.38, 0.62)

static var _meshes: Dictionary[String, ArrayMesh] = {}


## `worn` ones are for people in the distance to carry. See Kit.join_worn().
static func item(kind: int, worn := false) -> ArrayMesh:
	var maker: Callable = {
		Items.Kind.SPEAR: _spear, Items.Kind.AXE: _axe, Items.Kind.PICKAXE: _pickaxe, Items.Kind.HAMMER: _hammer,
		Items.Kind.BOW: _bow, Items.Kind.PISTOL: _pistol, Items.Kind.RIFLE: _rifle, Items.Kind.SHOTGUN: _shotgun,
		Items.Kind.BOOTS: _boots, Items.Kind.SPYGLASS: _spyglass,
		Items.Kind.HOES: _hoes, Items.Kind.AXES: _axes, Items.Kind.HAMMERS: _hammers, Items.Kind.RIFLES: _rifles,
		Items.Kind.SUPPLIES: _supplies, Items.Kind.BULLETS: _bullets, Items.Kind.MEDKIT: _medkit,
		Items.Kind.JETPACK: _jetpack, Items.Kind.SWORD: _sword, Items.Kind.BOMBS: _bomb, Items.Kind.LAUNCHER: _launcher,
		Items.Kind.ARMOR: _armor, Items.Kind.SHIELDS: _shields,
	}[kind]
	return _made("item %d" % kind, maker, worn)


static func hoe() -> ArrayMesh:
	return _made("hoe", _hoe, true)


static func club() -> ArrayMesh:
	return _made("club", _club, true)


static func maul() -> ArrayMesh:
	return _made("maul", _maul, true)


static func long_spear() -> ArrayMesh:
	return _made("long spear", _long_spear, true)


static func shield() -> ArrayMesh:
	return _made("shield", _shield.bind(BLUE), true)


static func red_shield() -> ArrayMesh:
	return _made("red shield", _shield.bind(RED), true)


static func fist(left: bool) -> ArrayMesh:
	return _made("fist %s" % left, _fist.bind(-1.0 if left else 1.0))


static func sleeve() -> ArrayMesh:
	return _made("sleeve", _sleeve)


static func _made(called: String, maker: Callable, worn := false) -> ArrayMesh:
	if worn:
		called += " worn"
	if not _meshes.has(called):
		var kit := Kit.new()
		maker.call(kit)
		_meshes[called] = kit.join_worn() if worn else kit.join()
	return _meshes[called]


## Builds one thing as part of another.
static func _inside(kit: Kit, at: Vector3, turn: Vector3, big: float, maker: Callable) -> void:
	var before := kit.place
	kit.place = before * Transform3D(Basis.from_euler(turn) * Basis.from_scale(Vector3.ONE * big), at)
	maker.call(kit)
	kit.place = before


# --- Tools ---

static func _spear(kit: Kit) -> void:
	kit.tube([Vector3(0, 0, 0.50), Vector3(0, 0, 0.1), Vector3(0, 0, -0.6), Vector3(0, 0, -1.16)] as Array[Vector3], [0.021, 0.023, 0.021, 0.018], WOOD, 10, "handle")
	kit.turned([Vector2(0.0, -0.09), Vector2(0.012, -0.05), Vector2(0.025, 0.0), Vector2(0.026, 0.05), Vector2(0.023, 0.055)] as Array[Vector2], Vector3(0, 0, 0.51), STEEL, Vector3(-PI / 2.0, 0, 0))
	kit.wrap(-0.40, -0.06, 0.026, LEATHER, 16)
	kit.wrap(-0.86, -0.80, 0.022, ROPE, 5, Vector3.ZERO, "cloth")
	_spear_head(kit, -1.10)
	# A strip of red cloth, tied under the blade.
	for i in 2:
		kit.tube([Vector3(0.015, -0.01, -1.02), Vector3(0.03 + 0.02 * i, -0.07, -1.0 + 0.03 * i), Vector3(0.022 + 0.03 * i, -0.15, -0.98 + 0.05 * i)] as Array[Vector3], [0.012, 0.022, 0.016], RED, 4, "cloth", Vector2(1.0, 0.18), Vector3.RIGHT)


static func _spear_head(kit: Kit, z: float) -> void:
	kit.turned([Vector2(0.026, 0.0), Vector2(0.028, 0.015), Vector2(0.024, 0.02), Vector2(0.022, 0.09), Vector2(0.016, 0.13)] as Array[Vector2], Vector3(0, 0, z), STEEL.darkened(0.12), Vector3(-PI / 2.0, 0, 0))
	kit.turned([Vector2(0.027, -0.006), Vector2(0.027, 0.006)] as Array[Vector2], Vector3(0, 0, z - 0.055), BRASS, Vector3(-PI / 2.0, 0, 0), 12, "brass")
	kit.rivet(Vector3(0.022, 0, z - 0.03), Vector3.RIGHT, 0.006, EDGE)
	kit.rivet(Vector3(-0.022, 0, z - 0.03), Vector3.LEFT, 0.006, EDGE)
	kit.blade([Vector3(z - 0.10, 0.020, 0.024), Vector3(z - 0.14, 0.062, 0.022), Vector3(z - 0.18, 0.074, 0.020), Vector3(z - 0.27, 0.050, 0.014), Vector3(z - 0.36, 0.0, 0.0)] as Array[Vector3], Vector3.ZERO, STEEL)


## The one your fighters carry, standing up.
static func _long_spear(kit: Kit) -> void:
	kit.place = Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3.ZERO)
	kit.tube([Vector3(0, 0, 1.05), Vector3(0, 0, 0.0), Vector3(0, 0, -1.02)] as Array[Vector3], [0.017, 0.019, 0.016], WOOD, 7, "handle")
	kit.turned([Vector2(0.0, -0.07), Vector2(0.020, 0.0), Vector2(0.020, 0.05)] as Array[Vector2], Vector3(0, 0, 1.05), IRON, Vector3(-PI / 2.0, 0, 0), 7, "iron")
	kit.wrap(-0.12, 0.14, 0.021, LEATHER, 5)
	_spear_head(kit, -0.98)


static func _axe(kit: Kit) -> void:
	kit.tube([Vector3(0, -0.020, 0.16), Vector3(0, -0.012, 0.13), Vector3(0, 0.0, 0.04), Vector3(0, 0.004, -0.16), Vector3(0, -0.006, -0.40), Vector3(0, 0.0, -0.68)] as Array[Vector3],
		[0.028, 0.026, 0.021, 0.020, 0.021, 0.021], WOOD, 10, "handle", Vector2(0.8, 1.15))
	kit.wrap(-0.27, -0.06, 0.0245, LEATHER, 11)
	kit.wrap(-0.52, -0.47, 0.0245, ROPE, 4, Vector3.ZERO, "cloth")
	_axe_head(kit, -0.61)


static func _axe_head(kit: Kit, z: float) -> void:
	kit.block(Vector3(0.050, 0.075, 0.105), Vector3(0, 0.0, z), IRON.lightened(0.10), 0.010, Vector3.ZERO, "iron")
	kit.plate([Vector2(z + 0.040, -0.034), Vector2(z + 0.030, -0.085), Vector2(z - 0.030, -0.085), Vector2(z - 0.040, -0.034)] as Array[Vector2], 0.044, Vector3.ZERO, IRON.lightened(0.10), Vector3.ZERO, "iron", [] as Array[float], 0.006)
	# The bearded blade, and its bright edge.
	kit.plate([Vector2(z - 0.040, 0.030), Vector2(z - 0.055, 0.085), Vector2(z - 0.092, 0.135), Vector2(z - 0.045, 0.158), Vector2(z + 0.02, 0.166), Vector2(z + 0.085, 0.156), Vector2(z + 0.150, 0.130), Vector2(z + 0.075, 0.090), Vector2(z + 0.040, 0.030)] as Array[Vector2],
		0.036, Vector3.ZERO, STEEL.darkened(0.20), Vector3.ZERO, "steel", [1.0, 0.62, 0.30, 0.28, 0.28, 0.28, 0.30, 0.62, 1.0] as Array[float])
	kit.plate([Vector2(z - 0.092, 0.135), Vector2(z - 0.104, 0.158), Vector2(z - 0.050, 0.188), Vector2(z + 0.02, 0.198), Vector2(z + 0.095, 0.188), Vector2(z + 0.168, 0.152), Vector2(z + 0.150, 0.130), Vector2(z + 0.085, 0.156), Vector2(z + 0.02, 0.166), Vector2(z - 0.045, 0.158)] as Array[Vector2],
		0.0110, Vector3.ZERO, EDGE, Vector3.ZERO, "steel", [1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 1.0, 1.0, 1.0] as Array[float])
	for side: float in [-1.0, 1.0]:
		kit.rivet(Vector3(side * 0.025, 0.0, z + 0.022), Vector3(side, 0, 0), 0.007, BRASS, "brass")
		kit.rivet(Vector3(side * 0.025, 0.0, z - 0.022), Vector3(side, 0, 0), 0.007, BRASS, "brass")
	kit.block(Vector3(0.012, 0.030, 0.014), Vector3(0, 0.0, z - 0.072), PALE_WOOD, 0.002, Vector3.ZERO, "handle")


static func _pickaxe(kit: Kit) -> void:
	kit.tube([Vector3(0, -0.012, 0.17), Vector3(0, -0.006, 0.12), Vector3(0, 0, 0.0), Vector3(0, 0, -0.35), Vector3(0, 0, -0.72)] as Array[Vector3], [0.028, 0.024, 0.021, 0.022, 0.026], WOOD, 10, "handle", Vector2(0.85, 1.12))
	kit.wrap(-0.28, -0.07, 0.0245, LEATHER, 11)
	kit.block(Vector3(0.058, 0.090, 0.075), Vector3(0, 0, -0.66), IRON.lightened(0.10), 0.012, Vector3.ZERO, "iron")
	kit.turned([Vector2(0.030, -0.012), Vector2(0.033, -0.008), Vector2(0.033, 0.008), Vector2(0.030, 0.012)] as Array[Vector2], Vector3(0, 0, -0.605), BRASS, Vector3(PI / 2.0, 0, 0), 12, "brass")
	# One side is a point, the other a chisel.
	kit.tube([Vector3(0, 0.03, -0.662), Vector3(0, 0.13, -0.655), Vector3(0, 0.23, -0.630), Vector3(0, 0.315, -0.588)] as Array[Vector3], [0.030, 0.026, 0.019, 0.011], STEEL.darkened(0.22), 4, "steel", Vector2(1.0, 1.0), Vector3.RIGHT)
	kit.tube([Vector3(0, 0.315, -0.588), Vector3(0, 0.36, -0.560)] as Array[Vector3], [0.011, 0.001], EDGE, 4, "steel", Vector2.ONE, Vector3.RIGHT)
	kit.tube([Vector3(0, -0.03, -0.662), Vector3(0, -0.12, -0.655), Vector3(0, -0.21, -0.635)] as Array[Vector3], [0.030, 0.027, 0.024], STEEL.darkened(0.22), 4, "steel", Vector2.ONE, Vector3.RIGHT)
	kit.plate([Vector2(-0.655, -0.205), Vector2(-0.618, -0.205), Vector2(-0.575, -0.300), Vector2(-0.592, -0.306)] as Array[Vector2], 0.060, Vector3.ZERO, EDGE, Vector3.ZERO, "steel", [0.6, 0.6, 1.0, 1.0] as Array[float])


static func _hammer(kit: Kit) -> void:
	kit.tube([Vector3(0, -0.010, 0.12), Vector3(0, -0.004, 0.08), Vector3(0, 0, 0.0), Vector3(0, 0, -0.18), Vector3(0, 0, -0.38)] as Array[Vector3], [0.025, 0.023, 0.019, 0.016, 0.018], PALE_WOOD, 10, "handle", Vector2(0.85, 1.15))
	kit.wrap(-0.14, 0.05, 0.0205, DARK_LEATHER, 10)
	kit.turned([Vector2(0.0, 0.016), Vector2(0.018, 0.012), Vector2(0.026, 0.0), Vector2(0.024, -0.01)] as Array[Vector2], Vector3(0, -0.010, 0.12), BRASS, Vector3(PI / 2.0, 0, 0), 12, "brass")
	var z := -0.355
	kit.block(Vector3(0.052, 0.058, 0.058), Vector3(0, 0, z), IRON.lightened(0.14), 0.009, Vector3.ZERO, "iron")
	for side: float in [-1.0, 1.0]:
		kit.block(Vector3(0.006, 0.030, 0.085), Vector3(side * 0.020, 0, z + 0.055), IRON.lightened(0.10), 0.002, Vector3.ZERO, "iron")
		kit.rivet(Vector3(side * 0.023, 0, z + 0.080), Vector3(side, 0, 0), 0.005, EDGE)
	kit.turned([Vector2(0.024, 0.020), Vector2(0.024, 0.046), Vector2(0.031, 0.048), Vector2(0.031, 0.088), Vector2(0.026, 0.0905), Vector2(0.0, 0.091)] as Array[Vector2], Vector3(0, 0, z), STEEL, Vector3(0, PI / 8.0, 0), 8)
	# The claw, split in two.
	for side: float in [-1.0, 1.0]:
		kit.tube([Vector3(side * 0.012, -0.024, z), Vector3(side * 0.014, -0.060, z + 0.004), Vector3(side * 0.016, -0.095, z + 0.024), Vector3(side * 0.018, -0.115, z + 0.052)] as Array[Vector3], [0.017, 0.014, 0.010, 0.003], STEEL, 4, "steel", Vector2(1.0, 0.8), Vector3.RIGHT)


static func _hoe(kit: Kit) -> void:
	kit.tube([Vector3(0, 0, 0.14), Vector3(0, 0, -0.45), Vector3(0, 0, -1.10)] as Array[Vector3], [0.019, 0.018, 0.016], WOOD, 7, "handle")
	kit.wrap(-0.10, 0.08, 0.021, LEATHER, 5)
	kit.turned([Vector2(0.020, -0.03), Vector2(0.021, 0.03), Vector2(0.014, 0.05)] as Array[Vector2], Vector3(0, 0, -1.08), IRON.lightened(0.1), Vector3(-PI / 2.0, 0, 0), 8, "iron")
	kit.tube([Vector3(0, 0, -1.12), Vector3(0, -0.02, -1.15), Vector3(0, -0.06, -1.14)] as Array[Vector3], 0.011, IRON.lightened(0.1), 6, "iron")
	kit.plate([Vector2(-0.075, 0.0), Vector2(0.075, 0.0), Vector2(0.095, -0.13), Vector2(-0.095, -0.13)] as Array[Vector2], 0.012, Vector3(0, -0.045, -1.135), STEEL.darkened(0.2), Vector3(0.12, PI / 2.0, 0), "steel")
	kit.plate([Vector2(-0.095, 0.0), Vector2(0.095, 0.0), Vector2(0.098, -0.035), Vector2(-0.098, -0.035)] as Array[Vector2], 0.012, Vector3(0, -0.175, -1.135), EDGE, Vector3(0.12, PI / 2.0, 0), "steel", [1.0, 1.0, 0.1, 0.1] as Array[float])


## A knotty branch with an iron band and spikes.
static func _club(kit: Kit) -> void:
	var bark := Color(0.24, 0.16, 0.11)
	kit.tube([Vector3(0, 0, 0.15), Vector3(0.006, 0.004, -0.05), Vector3(-0.004, 0, -0.26), Vector3(0.004, 0.006, -0.42), Vector3(0, 0, -0.60), Vector3(0, 0, -0.69)] as Array[Vector3], [0.030, 0.022, 0.028, 0.044, 0.064, 0.044], bark, 8, "handle")
	kit.wrap(-0.09, 0.10, 0.029, LEATHER.darkened(0.2), 5)
	for z: float in [-0.46, -0.61]:
		var wide := 0.054 if z > -0.5 else 0.069
		kit.turned([Vector2(wide - 0.004, -0.018), Vector2(wide, -0.014), Vector2(wide, 0.014), Vector2(wide - 0.004, 0.018)] as Array[Vector2], Vector3(0, 0, z), IRON, Vector3(PI / 2.0, 0, 0), 9, "iron")
	for i in 9:
		var angle := i * 2.4
		var out := Vector3(cos(angle), sin(angle), 0)
		var z := -0.50 - 0.10 * (i % 3) * 0.9
		var foot := out * (0.050 + 0.006 * (i % 3)) + Vector3(0, 0, z)
		kit.tube([foot, foot + out * 0.055 + Vector3(0, 0, -0.012)] as Array[Vector3], [0.012, 0.001], STEEL, 5, "steel")


## A block of iron on a pole, for the biggest raiders.
static func _maul(kit: Kit) -> void:
	kit.tube([Vector3(0, 0, 0.20), Vector3(0, 0, -0.30), Vector3(0, 0, -0.92)], [0.024, 0.026, 0.028], Color(0.24, 0.16, 0.11), 8, "handle")
	kit.wrap(-0.22, 0.14, 0.029, DARK_LEATHER, 9)
	kit.block(Vector3(0.18, 0.26, 0.18), Vector3(0, 0, -0.80), IRON, 0.026, Vector3.ZERO, "iron")
	for side: float in [-1.0, 1.0]:
		kit.block(Vector3(0.205, 0.062, 0.205), Vector3(0, side * 0.130, -0.80), IRON.lightened(0.12), 0.018, Vector3.ZERO, "iron")
		for i in 4:
			var out := Vector3(cos(TAU * i / 4.0 + PI / 4.0), 0, sin(TAU * i / 4.0 + PI / 4.0)) * 0.062
			kit.tube([Vector3(0, side * 0.158, -0.80) + out, Vector3(0, side * 0.215, -0.80) + out * 1.15], [0.020, 0.001], STEEL, 5, "steel")
		kit.rivet(Vector3(side * 0.090, 0.0, -0.80), Vector3(side, 0, 0), 0.022, STEEL)


# --- Weapons ---

static func _bow(kit: Kit) -> void:
	for side: float in [-1.0, 1.0]:
		kit.tube([Vector3(0, side * 0.05, -0.012), Vector3(0, side * 0.12, -0.030), Vector3(0, side * 0.24, -0.020), Vector3(0, side * 0.38, 0.030), Vector3(0, side * 0.50, 0.100), Vector3(0, side * 0.575, 0.160), Vector3(0, side * 0.625, 0.178), Vector3(0, side * 0.665, 0.165)] as Array[Vector3],
			[0.021, 0.022, 0.020, 0.018, 0.015, 0.012, 0.010, 0.006], RED_WOOD, 10, "handle", Vector2(1.15, 0.62), Vector3.BACK)
		# A pale strip of horn on the inside, cord at the bends, and tips for the string.
		kit.tube([Vector3(0, side * 0.14, -0.012), Vector3(0, side * 0.24, -0.006), Vector3(0, side * 0.38, 0.043), Vector3(0, side * 0.50, 0.110)] as Array[Vector3], [0.013, 0.013, 0.011, 0.008], LINEN, 6, "skin", Vector2(1.0, 0.5), Vector3.BACK)
		for share: Vector3 in [Vector3(0, 0.13, -0.030), Vector3(0, 0.385, 0.032), Vector3(0, 0.565, 0.152)]:
			for i in 3:
				var at := Vector3(0, side * (share.y + i * 0.010), share.z + 0.004 * i)
				kit.turned([Vector2(0.021, -0.005), Vector2(0.023, 0.0), Vector2(0.021, 0.005)] as Array[Vector2], at, ROPE.darkened(0.1 * i), Vector3(side * 0.25, 0, 0), 9, "cloth", Vector3(1.05, 1.0, 0.72))
		kit.ball(0.011, Vector3(0, side * 0.665, 0.165), LINEN, Vector3(1.0, 1.4, 1.0), 8, "skin")
		kit.tube([Vector3(0, side * 0.625, 0.180), Vector3(0, side * 0.60, 0.186), Vector3(0, 0, 0.176)] as Array[Vector3], 0.0022, LINEN, 5, "cloth")
	kit.tube([Vector3(0, -0.075, -0.014), Vector3(0, -0.03, -0.004), Vector3(0, 0.03, -0.004), Vector3(0, 0.075, -0.014)] as Array[Vector3], [0.022, 0.025, 0.024, 0.022], LEATHER, 10, "leather", Vector2(1.0, 0.9), Vector3.BACK)
	for i in 6:
		kit.turned([Vector2(0.024, -0.007), Vector2(0.0265, 0.0), Vector2(0.024, 0.007)] as Array[Vector2], Vector3(0, -0.052 + i * 0.018, -0.006), LEATHER.lightened(0.05 * (i % 2)), Vector3(0.12, 0, 0), 10, "leather")
	kit.block(Vector3(0.010, 0.006, 0.030), Vector3(0.020, 0.062, -0.02), BRASS, 0.002, Vector3.ZERO, "brass")
	kit.tube([Vector3(0, -0.035, 0.177), Vector3(0, 0.055, 0.177)] as Array[Vector3], 0.0036, RED, 6, "cloth")
	# The arrow on the string.
	kit.tube([Vector3(0, 0.012, 0.182), Vector3(0, 0.012, -0.56)] as Array[Vector3], 0.0052, PALE_WOOD, 7, "handle")
	kit.turned([Vector2(0.007, -0.012), Vector2(0.007, 0.012)] as Array[Vector2], Vector3(0, 0.012, 0.176), RED, Vector3(PI / 2.0, 0, 0), 7, "cloth")
	for i in 3:
		var turn := TAU * i / 3.0 + PI / 2.0
		kit.plate([Vector2(0.165, 0.004), Vector2(0.175, 0.026), Vector2(0.115, 0.024), Vector2(0.070, 0.004)] as Array[Vector2], 0.0016, Vector3(0, 0.012, 0), RED if i == 0 else Color(0.90, 0.88, 0.82), Vector3(0, 0, turn - PI / 2.0), "cloth")
	kit.blade([Vector3(-0.545, 0.008, 0.010), Vector3(-0.560, 0.030, 0.008), Vector3(-0.625, 0.0, 0.0)] as Array[Vector3], Vector3(0, 0.012, 0), EDGE)


static func _trigger(kit: Kit, z: float, y: float, long := 0.062, color := IRON, look := "iron") -> void:
	kit.tube([Vector3(0, y, z + long * 0.55), Vector3(0, y - 0.026, z + long * 0.42), Vector3(0, y - 0.034, z), Vector3(0, y - 0.026, z - long * 0.46), Vector3(0, y, z - long * 0.55)] as Array[Vector3], 0.0042, color, 6, look, Vector2(1.6, 0.7))
	kit.tube([Vector3(0, y + 0.004, z), Vector3(0, y - 0.012, z - 0.002), Vector3(0, y - 0.022, z - 0.010)] as Array[Vector3], [0.0040, 0.0036, 0.0026], STEEL, 6, "steel")


static func _pistol(kit: Kit) -> void:
	var y := 0.045
	# Barrel with a rib and a sight.
	kit.turned([Vector2(0.0165, 0.0), Vector2(0.0150, 0.03), Vector2(0.0140, 0.17), Vector2(0.0158, 0.175), Vector2(0.0158, 0.188), Vector2(0.0110, 0.190), Vector2(0.0085, 0.186), Vector2(0.0085, 0.150)] as Array[Vector2], Vector3(0, y, -0.115), IRON, Vector3(-PI / 2.0, 0, 0), 14, "iron")
	kit.block(Vector3(0.008, 0.008, 0.180), Vector3(0, y + 0.016, -0.20), IRON.lightened(0.05), 0.002, Vector3.ZERO, "iron")
	kit.plate([Vector2(-0.275, 0.0), Vector2(-0.285, 0.014), Vector2(-0.292, 0.014), Vector2(-0.298, 0.0)] as Array[Vector2], 0.004, Vector3(0, y + 0.019, 0), BRASS, Vector3.ZERO, "brass")
	kit.turned([Vector2(0.007, 0.0), Vector2(0.007, 0.115), Vector2(0.009, 0.118), Vector2(0.009, 0.130), Vector2(0.0, 0.132)] as Array[Vector2], Vector3(0, y - 0.022, -0.12), STEEL.darkened(0.2), Vector3(-PI / 2.0, 0, 0), 8)
	# The turning part, with six rounds in it.
	kit.turned([Vector2(0.020, 0.0), Vector2(0.0245, 0.004), Vector2(0.0245, 0.046), Vector2(0.021, 0.052), Vector2(0.0, 0.052)] as Array[Vector2], Vector3(0, y - 0.006, -0.062), STEEL.darkened(0.10), Vector3(-PI / 2.0, 0, 0), 18)
	for i in 6:
		var out := Vector3(cos(TAU * i / 6.0), sin(TAU * i / 6.0), 0)
		kit.tube([Vector3(0, y - 0.006, -0.082) + out * 0.0238, Vector3(0, y - 0.006, -0.112) + out * 0.0238] as Array[Vector3], [0.0052, 0.0052], IRON.darkened(0.3), 6, "iron")
		kit.turned([Vector2(0.0056, 0.0), Vector2(0.0056, 0.004), Vector2(0.0, 0.004)] as Array[Vector2], Vector3(0, y - 0.006, -0.060) + out * 0.0150, BRASS, Vector3(PI / 2.0, 0, 0), 7, "brass")
	# Frame, hammer and guard.
	kit.plate([Vector2(-0.120, 0.062), Vector2(-0.040, 0.066), Vector2(-0.018, 0.060), Vector2(-0.004, 0.040), Vector2(0.012, 0.018), Vector2(0.004, -0.004), Vector2(-0.020, 0.002), Vector2(-0.060, 0.010), Vector2(-0.120, 0.014), Vector2(-0.120, 0.026), Vector2(-0.062, 0.024), Vector2(-0.056, 0.056), Vector2(-0.120, 0.054)] as Array[Vector2], 0.026, Vector3.ZERO, IRON.lightened(0.06), Vector3.ZERO, "iron", [] as Array[float], 0.003)
	kit.block(Vector3(0.026, 0.050, 0.012), Vector3(0, 0.038, -0.052), IRON.lightened(0.06), 0.003, Vector3.ZERO, "iron")
	kit.plate([Vector2(-0.014, 0.052), Vector2(-0.020, 0.078), Vector2(-0.006, 0.088), Vector2(0.014, 0.090), Vector2(0.012, 0.082), Vector2(0.0, 0.074), Vector2(0.0, 0.050)] as Array[Vector2], 0.010, Vector3.ZERO, STEEL, Vector3.ZERO, "steel", [] as Array[float], 0.002)
	_trigger(kit, -0.040, 0.006, 0.060, BRASS, "brass")
	# A curved wooden grip with a brass medal and butt.
	kit.tube([Vector3(0, 0.022, 0.004), Vector3(0, -0.010, 0.014), Vector3(0, -0.045, 0.030), Vector3(0, -0.080, 0.052), Vector3(0, -0.098, 0.060)] as Array[Vector3], [0.018, 0.021, 0.021, 0.025, 0.026], RED_WOOD, 12, "handle", Vector2(0.82, 1.15), Vector3.BACK)
	kit.tube([Vector3(0, -0.096, 0.059), Vector3(0, -0.108, 0.065)] as Array[Vector3], [0.027, 0.023], BRASS, 12, "brass", Vector2(0.82, 1.15), Vector3.BACK)
	for side: float in [-1.0, 1.0]:
		kit.turned([Vector2(0.0085, -0.002), Vector2(0.0085, 0.002), Vector2(0.0, 0.003)] as Array[Vector2], Vector3(side * 0.0170, -0.012, 0.015), BRASS, Vector3(0, 0, -side * PI / 2.0), 10, "brass")
		for i in 5:
			kit.block(Vector3(0.002, 0.003, 0.030), Vector3(side * 0.0172, -0.036 - i * 0.010, 0.027 + i * 0.005), RED_WOOD.darkened(0.4), 0.0005, Vector3(0.5, 0, 0), "handle")


## Stock, wrist and butt plate in one piece, for both long guns.
static func _stock(kit: Kit, wood: Color) -> void:
	kit.plate([Vector2(0.06, 0.056), Vector2(0.11, 0.034), Vector2(0.17, 0.030), Vector2(0.24, 0.040), Vector2(0.40, 0.030), Vector2(0.405, -0.095), Vector2(0.38, -0.105), Vector2(0.26, -0.062), Vector2(0.18, -0.028), Vector2(0.12, -0.016), Vector2(0.06, -0.002)] as Array[Vector2],
		0.044, Vector3.ZERO, wood, Vector3.ZERO, "handle", [] as Array[float], 0.011)
	kit.plate([Vector2(0.398, 0.036), Vector2(0.410, 0.034), Vector2(0.416, -0.030), Vector2(0.413, -0.100), Vector2(0.400, -0.104)] as Array[Vector2], 0.046, Vector3.ZERO, BRASS, Vector3.ZERO, "brass", [] as Array[float], 0.004)
	kit.tube([Vector3(0, -0.075, 0.30), Vector3(0, -0.090, 0.305), Vector3(0, -0.098, 0.318), Vector3(0, -0.092, 0.330), Vector3(0, -0.084, 0.330)] as Array[Vector3], 0.0032, IRON, 6, "iron")
	for side: float in [-1.0, 1.0]:  # Cut lines where you hold it.
		for i in 6:
			kit.block(Vector3(0.0025, 0.034, 0.0028), Vector3(side * 0.0215, 0.008, 0.112 + i * 0.010), wood.darkened(0.45), 0.0005, Vector3(0.45, 0, 0), "handle")


static func _rifle(kit: Kit) -> void:
	var y := 0.052
	_stock(kit, WOOD)
	# Barrel, the tube for bullets under it, and the bands that hold them together.
	kit.turned([Vector2(0.0175, 0.0), Vector2(0.0165, 0.10), Vector2(0.0135, 0.40), Vector2(0.0125, 0.84), Vector2(0.0140, 0.845), Vector2(0.0140, 0.862), Vector2(0.0095, 0.864), Vector2(0.0075, 0.860), Vector2(0.0075, 0.82)] as Array[Vector2], Vector3(0, y, -0.10), IRON, Vector3(-PI / 2.0, 0, 0), 14, "iron")
	kit.turned([Vector2(0.0100, 0.0), Vector2(0.0100, 0.70), Vector2(0.0115, 0.702), Vector2(0.0115, 0.716), Vector2(0.0, 0.720)] as Array[Vector2], Vector3(0, y - 0.029, -0.10), IRON.lightened(0.05), Vector3(-PI / 2.0, 0, 0), 10, "iron")
	for z: float in [-0.455, -0.76]:
		kit.block(Vector3(0.032 if z < -0.7 else 0.046, 0.060, 0.016), Vector3(0, y - 0.013, z), BRASS, 0.006, Vector3.ZERO, "brass")
	kit.plate([Vector2(-0.115, 0.038), Vector2(-0.44, 0.034), Vector2(-0.455, 0.022), Vector2(-0.45, 0.002), Vector2(-0.30, -0.006), Vector2(-0.115, -0.004)] as Array[Vector2], 0.044, Vector3.ZERO, WOOD, Vector3.ZERO, "handle", [] as Array[float], 0.010)
	for side: float in [-1.0, 1.0]:
		kit.block(Vector3(0.003, 0.010, 0.22), Vector3(side * 0.0215, 0.016, -0.28), WOOD.darkened(0.45), 0.001, Vector3.ZERO, "handle")
	# The metal middle: hammer, loading gate, screws and the lever.
	kit.plate([Vector2(-0.120, 0.070), Vector2(-0.030, 0.074), Vector2(0.035, 0.070), Vector2(0.075, 0.054), Vector2(0.078, 0.0), Vector2(0.050, -0.008), Vector2(-0.120, -0.008)] as Array[Vector2], 0.044, Vector3.ZERO, IRON.lightened(0.12), Vector3.ZERO, "iron", [] as Array[float], 0.004)
	kit.block(Vector3(0.004, 0.018, 0.044), Vector3(0.0215, 0.026, -0.010), BRASS, 0.0018, Vector3.ZERO, "brass")
	kit.block(Vector3(0.004, 0.012, 0.060), Vector3(0.0215, 0.054, -0.045), IRON.darkened(0.4), 0.0015, Vector3.ZERO, "iron")
	for spot: Vector2 in [Vector2(-0.095, 0.010), Vector2(-0.095, 0.050), Vector2(0.050, 0.014), Vector2(0.050, 0.044)]:
		for side: float in [-1.0, 1.0]:
			kit.rivet(Vector3(side * 0.022, spot.y, spot.x), Vector3(side, 0, 0), 0.0050, STEEL)
	kit.plate([Vector2(0.040, 0.066), Vector2(0.050, 0.092), Vector2(0.068, 0.100), Vector2(0.074, 0.094), Vector2(0.062, 0.084), Vector2(0.060, 0.062)] as Array[Vector2], 0.010, Vector3.ZERO, STEEL, Vector3.ZERO, "steel", [] as Array[float], 0.002)
	_trigger(kit, 0.020, -0.004, 0.066)
	kit.tube([Vector3(0, -0.034, 0.045), Vector3(0, -0.046, 0.070), Vector3(0, -0.064, 0.110), Vector3(0, -0.066, 0.145), Vector3(0, -0.046, 0.158), Vector3(0, -0.028, 0.130), Vector3(0, -0.026, 0.080), Vector3(0, -0.030, 0.045)] as Array[Vector3], 0.0048, IRON.lightened(0.08), 6, "iron", Vector2(1.5, 0.8))
	# Sights.
	kit.block(Vector3(0.020, 0.006, 0.040), Vector3(0, y + 0.018, -0.30), IRON, 0.002, Vector3.ZERO, "iron")
	for side: float in [-1.0, 1.0]:
		kit.block(Vector3(0.005, 0.012, 0.004), Vector3(side * 0.005, y + 0.026, -0.29), IRON, 0.001, Vector3.ZERO, "iron")
	kit.plate([Vector2(-0.915, 0.0), Vector2(-0.930, 0.018), Vector2(-0.938, 0.018), Vector2(-0.945, 0.0)] as Array[Vector2], 0.004, Vector3(0, y + 0.011, 0), BRASS, Vector3.ZERO, "brass")


static func _shotgun(kit: Kit) -> void:
	var y := 0.050
	_stock(kit, RED_WOOD)
	for x: float in [-0.0165, 0.0165]:
		kit.turned([Vector2(0.0195, 0.0), Vector2(0.0180, 0.08), Vector2(0.0165, 0.545), Vector2(0.0172, 0.548), Vector2(0.0172, 0.560), Vector2(0.0135, 0.562), Vector2(0.0130, 0.52)] as Array[Vector2], Vector3(x, y, -0.10), IRON, Vector3(-PI / 2.0, 0, 0), 14, "iron")
		# A hammer and a trigger for each barrel.
		kit.plate([Vector2(0.010, 0.060), Vector2(0.016, 0.090), Vector2(0.040, 0.104), Vector2(0.050, 0.098), Vector2(0.036, 0.086), Vector2(0.034, 0.058)] as Array[Vector2], 0.009, Vector3(x, 0, 0), STEEL, Vector3.ZERO, "steel", [] as Array[float], 0.002)
	kit.block(Vector3(0.010, 0.007, 0.545), Vector3(0, y + 0.014, -0.375), IRON.lightened(0.10), 0.002, Vector3.ZERO, "iron")
	kit.ball(0.0045, Vector3(0, y + 0.021, -0.640), BRASS, Vector3.ONE, 8, "brass")
	kit.block(Vector3(0.068, 0.046, 0.016), Vector3(0, y - 0.004, -0.33), BRASS, 0.006, Vector3.ZERO, "brass")
	kit.plate([Vector2(-0.115, 0.034), Vector2(-0.315, 0.036), Vector2(-0.325, 0.022), Vector2(-0.30, 0.004), Vector2(-0.115, -0.006)] as Array[Vector2], 0.056, Vector3.ZERO, RED_WOOD, Vector3.ZERO, "handle", [] as Array[float], 0.012)
	for side: float in [-1.0, 1.0]:
		for i in 7:
			kit.block(Vector3(0.0025, 0.026, 0.003), Vector3(side * 0.0275, 0.016, -0.165 - i * 0.018), RED_WOOD.darkened(0.45), 0.0005, Vector3(0.45, 0, 0), "handle")
	# The hinged middle, with scrollwork.
	kit.plate([Vector2(-0.120, 0.066), Vector2(0.000, 0.068), Vector2(0.040, 0.060), Vector2(0.075, 0.052), Vector2(0.078, 0.0), Vector2(0.040, -0.010), Vector2(-0.100, -0.012), Vector2(-0.120, 0.004)] as Array[Vector2], 0.054, Vector3.ZERO, STEEL.darkened(0.15), Vector3.ZERO, "steel", [] as Array[float], 0.006)
	for side: float in [-1.0, 1.0]:
		var swirl: Array[Vector3] = []
		for i in 12:
			var angle := i * 0.75
			swirl.append(Vector3(side * 0.0275, 0.028 + sin(angle) * (0.018 - i * 0.0012), -0.030 + cos(angle) * (0.030 - i * 0.0018)))
		kit.tube(swirl, 0.0014, BRASS, 5, "brass")
		kit.rivet(Vector3(side * 0.027, 0.010, -0.095), Vector3(side, 0, 0), 0.0075, BRASS, "brass")
		kit.rivet(Vector3(side * 0.027, 0.018, 0.050), Vector3(side, 0, 0), 0.0050, IRON, "iron")
	kit.block(Vector3(0.012, 0.008, 0.050), Vector3(0, 0.072, 0.040), STEEL, 0.003, Vector3(0, 0.25, 0))
	_trigger(kit, 0.012, -0.008, 0.080)
	kit.tube([Vector3(0, -0.006, 0.030), Vector3(0, -0.022, 0.026), Vector3(0, -0.030, 0.018)] as Array[Vector3], 0.0034, STEEL, 6, "steel")
	# Spare shells in loops on the stock.
	kit.block(Vector3(0.052, 0.034, 0.120), Vector3(0, -0.006, 0.300), LEATHER, 0.008, Vector3(-0.12, 0, 0), "leather")
	for i in 4:
		var at := Vector3(0.031, -0.004 - i * 0.003, 0.262 + i * 0.026)
		kit.turned([Vector2(0.0092, -0.024), Vector2(0.0092, -0.010)] as Array[Vector2], at, BRASS, Vector3(-0.12, 0, 0), 9, "brass")
		kit.turned([Vector2(0.0084, -0.010), Vector2(0.0084, 0.026), Vector2(0.0060, 0.030), Vector2(0.0, 0.030)] as Array[Vector2], at, RED, Vector3(-0.12, 0, 0), 9, "skin")
		kit.turned([Vector2(0.0110, -0.005), Vector2(0.0110, 0.005)] as Array[Vector2], at + Vector3(0, 0.006, 0), LEATHER.darkened(0.2), Vector3(-0.12, 0, 0), 9, "leather")


static func _sword(kit: Kit) -> void:
	# The blade: a ridge, a groove down the middle and a point.
	kit.blade([Vector3(-0.100, 0.056, 0.0140), Vector3(-0.30, 0.054, 0.0130), Vector3(-0.72, 0.046, 0.0105), Vector3(-0.84, 0.040, 0.0085), Vector3(-0.93, 0.0, 0.0)] as Array[Vector3], Vector3.ZERO, STEEL.lightened(0.05))
	for side: float in [-1.0, 1.0]:
		kit.block(Vector3(0.0015, 0.011, 0.56), Vector3(side * 0.0062, 0, -0.39), STEEL.darkened(0.45), 0.0005, Vector3.ZERO, "steel")
		for i in 3:
			kit.block(Vector3(0.0015, 0.014 - i * 0.003, 0.003), Vector3(side * 0.0072, 0, -0.150 - i * 0.014), BRASS, 0.0004, Vector3.ZERO, "brass")
	# The guard curves toward the point, with a ball at each end.
	kit.tube(Kit.smooth([Vector3(0, -0.105, -0.122), Vector3(0, -0.085, -0.104), Vector3(0, -0.035, -0.092), Vector3(0, 0.035, -0.092), Vector3(0, 0.085, -0.104), Vector3(0, 0.105, -0.122)] as Array[Vector3], 2), [0.009, 0.010, 0.011, 0.0125, 0.014, 0.014, 0.014, 0.0125, 0.011, 0.010, 0.009], BRASS, 9, "brass", Vector2(1.0, 1.0), Vector3.RIGHT)
	for side: float in [-1.0, 1.0]:
		kit.ball(0.0145, Vector3(0, side * 0.108, -0.126), BRASS, Vector3.ONE, 10, "brass")
	kit.block(Vector3(0.030, 0.052, 0.026), Vector3(0, 0, -0.094), BRASS, 0.007, Vector3.ZERO, "brass")
	for side: float in [-1.0, 1.0]:
		kit.ball(0.0085, Vector3(side * 0.015, 0, -0.094), Color(0.16, 0.30, 0.62), Vector3(0.6, 1, 1), 8, "glass")
	# Leather, held by twisted wire.
	kit.tube([Vector3(0, 0, -0.080), Vector3(0, 0, -0.02), Vector3(0, 0, 0.085)] as Array[Vector3], [0.0155, 0.0185, 0.0150], DARK_LEATHER, 10, "leather", Vector2(0.82, 1.1))
	for i in 7:
		kit.turned([Vector2(0.0170, -0.0018), Vector2(0.0192, 0.0), Vector2(0.0170, 0.0018)] as Array[Vector2], Vector3(0, 0, -0.068 + i * 0.023), BRASS, Vector3(PI / 2.0 + 0.12, 0, 0), 10, "brass", Vector3(0.88, 1.0, 1.08))
	kit.turned([Vector2(0.012, 0.0), Vector2(0.018, 0.008), Vector2(0.027, 0.018), Vector2(0.029, 0.030), Vector2(0.024, 0.042), Vector2(0.012, 0.050), Vector2(0.0, 0.052)] as Array[Vector2], Vector3(0, 0, 0.080), BRASS, Vector3(PI / 2.0, 0, 0), 14, "brass")
	kit.ball(0.011, Vector3(0, 0, 0.130), Color(0.58, 0.08, 0.08), Vector3(1, 1, 0.6), 8, "glass")


static func _bomb(kit: Kit) -> void:
	var at := Vector3(0, 0.04, -0.03)
	kit.ball(0.094, at, IRON.darkened(0.15), Vector3.ONE, 24, "iron")
	# Cast in two halves, bolted together.
	kit.turned([Vector2(0.093, -0.011), Vector2(0.099, -0.007), Vector2(0.099, 0.007), Vector2(0.093, 0.011)] as Array[Vector2], at, IRON.lightened(0.10), Vector3(0.0, 0, 0.0), 24, "iron")
	for i in 8:
		var out := Vector3(cos(TAU * i / 8.0), 0, sin(TAU * i / 8.0))
		kit.rivet(at + out * 0.098, out, 0.0075, BRASS, "brass")
	kit.turned([Vector2(0.036, 0.0), Vector2(0.036, 0.010), Vector2(0.027, 0.014), Vector2(0.025, 0.032), Vector2(0.029, 0.036), Vector2(0.029, 0.044), Vector2(0.012, 0.046), Vector2(0.010, 0.036)] as Array[Vector2], at + Vector3(0, 0.084, 0), BRASS, Vector3.ZERO, 14, "brass")
	var fuse: Array[Vector3] = [at + Vector3(0, 0.115, 0), at + Vector3(0.002, 0.145, 0), at + Vector3(0.014, 0.170, 0.004), at + Vector3(0.034, 0.180, 0.008), at + Vector3(0.050, 0.172, 0.006)]
	kit.tube(fuse, 0.0062, ROPE, 7, "cloth")
	for i in 5:
		var spot := fuse[1].lerp(fuse[2], i / 4.0)
		kit.turned([Vector2(0.0060, -0.003), Vector2(0.0074, 0.0), Vector2(0.0060, 0.003)] as Array[Vector2], spot, ROPE.darkened(0.22), Vector3(0, 0, -0.5), 7, "cloth")
	kit.ball(0.0095, fuse[-1], Color(1.0, 0.50, 0.12), Vector3.ONE, 8, "glow")
	kit.ball(0.0055, fuse[-1] + Vector3(0.006, 0.003, 0), Color(1.0, 0.88, 0.50), Vector3.ONE, 7, "glow")
	# A painted warning.
	for side: float in [-1.0, 1.0]:
		kit.turned([Vector2(0.070, -0.010), Vector2(0.0785, 0.004)] as Array[Vector2], at + Vector3(0, side * 0.056, 0), RED, Vector3(0 if side < 0 else PI, 0, 0), 24, "skin")


static func _launcher(kit: Kit) -> void:
	var y := 0.05
	var green := Color(0.27, 0.32, 0.20)
	var lie := Vector3(-PI / 2.0, 0, 0)
	kit.turned([Vector2(0.052, -0.26), Vector2(0.056, -0.34), Vector2(0.082, -0.425), Vector2(0.090, -0.44), Vector2(0.094, -0.43), Vector2(0.070, -0.36), Vector2(0.062, -0.33), Vector2(0.062, 0.36), Vector2(0.068, 0.375), Vector2(0.068, 0.41), Vector2(0.080, 0.47), Vector2(0.086, 0.51), Vector2(0.078, 0.515), Vector2(0.058, 0.44), Vector2(0.054, 0.30)] as Array[Vector2], Vector3(0, y, -0.12), green, lie, 20, "grain")
	# The round inside, waiting.
	kit.turned([Vector2(0.050, 0.28), Vector2(0.050, 0.42), Vector2(0.040, 0.47), Vector2(0.020, 0.505), Vector2(0.0, 0.515)] as Array[Vector2], Vector3(0, y, -0.12), RED, lie, 14, "skin")
	for z: float in [-0.42, -0.16, 0.14]:
		kit.turned([Vector2(0.062, -0.016), Vector2(0.069, -0.012), Vector2(0.069, 0.012), Vector2(0.062, 0.016)] as Array[Vector2], Vector3(0, y, z), BRASS, lie, 20, "brass")
		for side: float in [-1.0, 1.0]:
			kit.rivet(Vector3(side * 0.069, y, z), Vector3(side, 0, 0), 0.007, IRON, "iron")
	for z: float in [-0.50, -0.475]:
		kit.turned([Vector2(0.0688, -0.006), Vector2(0.0692, 0.006)] as Array[Vector2], Vector3(0, y, z), Color(0.86, 0.66, 0.16), lie, 20, "skin")
	# Shoulder rest, grips and trigger.
	kit.tube([Vector3(0, -0.018, 0.02), Vector3(0, -0.026, 0.10), Vector3(0, -0.028, 0.20), Vector3(0, -0.020, 0.27)] as Array[Vector3], [0.030, 0.038, 0.038, 0.028], LEATHER, 10, "leather", Vector2(1.25, 0.6))
	kit.tube([Vector3(0, 0.0, 0.008), Vector3(0, -0.045, 0.018), Vector3(0, -0.098, 0.034)] as Array[Vector3], [0.021, 0.020, 0.024], WOOD, 10, "handle", Vector2(0.8, 1.1), Vector3.BACK)
	kit.tube([Vector3(0, 0.0, -0.32), Vector3(0, -0.040, -0.32), Vector3(0, -0.090, -0.322)] as Array[Vector3], [0.021, 0.019, 0.022], WOOD, 10, "handle", Vector2(0.85, 1.05), Vector3.BACK)
	kit.block(Vector3(0.036, 0.020, 0.11), Vector3(0, -0.012, -0.012), IRON, 0.004, Vector3.ZERO, "iron")
	kit.block(Vector3(0.036, 0.020, 0.060), Vector3(0, -0.012, -0.32), IRON, 0.004, Vector3.ZERO, "iron")
	_trigger(kit, -0.032, -0.018, 0.070)
	# A sight you look through, and a strap.
	kit.block(Vector3(0.010, 0.040, 0.010), Vector3(-0.030, y + 0.075, -0.30), IRON, 0.002, Vector3.ZERO, "iron")
	var hoop: Array[Vector3] = []
	for i in 13:
		hoop.append(Vector3(-0.030 + cos(TAU * i / 12.0) * 0.022, y + 0.117 + sin(TAU * i / 12.0) * 0.022, -0.30))
	kit.tube(hoop, 0.0032, IRON, 6, "iron")
	kit.block(Vector3(0.0022, 0.040, 0.0022), Vector3(-0.030, y + 0.117, -0.30), BRASS, 0.0005, Vector3.ZERO, "brass")
	kit.block(Vector3(0.040, 0.0022, 0.0022), Vector3(-0.030, y + 0.117, -0.30), BRASS, 0.0005, Vector3.ZERO, "brass")
	kit.block(Vector3(0.006, 0.055, 0.006), Vector3(-0.030, y + 0.080, -0.02), IRON, 0.001, Vector3.ZERO, "iron")
	kit.tube(Kit.smooth([Vector3(0.062, 0.03, -0.42), Vector3(0.085, -0.06, -0.28), Vector3(0.090, -0.10, -0.10), Vector3(0.080, -0.06, 0.08), Vector3(0.062, 0.03, 0.14)] as Array[Vector3]), 0.017, LEATHER, 4, "leather", Vector2(0.14, 1.0))


# --- Things you wear ---

static func _boots(kit: Kit) -> void:
	for side: float in [-1.0, 1.0]:
		var x := side * 0.085
		var turn := side * -0.10
		var before := kit.place
		kit.place = before * Transform3D(Basis(Vector3.UP, turn), Vector3(x, 0, 0))
		# Sole and heel, the foot, and the shaft with its folds.
		kit.tube([Vector3(0, 0.012, 0.085), Vector3(0, 0.012, 0.02), Vector3(0, 0.012, -0.07), Vector3(0, 0.014, -0.15), Vector3(0, 0.018, -0.185)] as Array[Vector3], [0.036, 0.040, 0.046, 0.042, 0.022], DARK_LEATHER, 12, "leather", Vector2(1.0, 0.26))
		kit.block(Vector3(0.070, 0.026, 0.062), Vector3(0, 0.012, 0.055), DARK_LEATHER.darkened(0.3), 0.005, Vector3.ZERO, "leather")
		kit.tube([Vector3(0, 0.060, 0.075), Vector3(0, 0.068, 0.02), Vector3(0, 0.058, -0.05), Vector3(0, 0.046, -0.11), Vector3(0, 0.038, -0.160), Vector3(0, 0.034, -0.182)] as Array[Vector3], [0.036, 0.046, 0.044, 0.041, 0.032, 0.012], LEATHER, 14, "leather", Vector2(0.96, 0.92))
		kit.turned([Vector2(0.043, 0.05), Vector2(0.046, 0.09), Vector2(0.044, 0.115), Vector2(0.049, 0.130), Vector2(0.046, 0.148), Vector2(0.052, 0.170), Vector2(0.054, 0.225), Vector2(0.058, 0.262), Vector2(0.052, 0.266), Vector2(0.047, 0.230), Vector2(0.044, 0.15)] as Array[Vector2], Vector3(0, 0, 0.035), LEATHER, Vector3(0.05, 0, 0), 16, "leather", Vector3(0.95, 1, 1.08))
		# A turned-down cuff with fleece, a strap with a buckle, and laces.
		kit.turned([Vector2(0.055, 0.235), Vector2(0.066, 0.230), Vector2(0.069, 0.250), Vector2(0.063, 0.272), Vector2(0.050, 0.272)] as Array[Vector2], Vector3(0, 0, 0.038), LINEN, Vector3(0.05, 0, 0), 14, "cloth", Vector3(0.95, 1, 1.08))
		kit.turned([Vector2(0.0495, -0.010), Vector2(0.0515, 0.0), Vector2(0.0495, 0.010)] as Array[Vector2], Vector3(0, 0.105, 0.035), DARK_LEATHER, Vector3(0.22, 0, 0), 16, "leather", Vector3(0.95, 1, 1.10))
		kit.block(Vector3(0.006, 0.026, 0.022), Vector3(side * 0.049, 0.105, 0.030), BRASS, 0.002, Vector3.ZERO, "brass")
		for i in 4:
			var at := Vector3(0, 0.098 - i * 0.012, -0.022 - i * 0.020)
			kit.tube([at + Vector3(-0.020, -0.004, 0), at + Vector3(0, 0.004, -0.002), at + Vector3(0.020, -0.004, 0)] as Array[Vector3], 0.0030, ROPE, 5, "cloth")
		kit.turned([Vector2(0.010, 0.0), Vector2(0.010, 0.012)] as Array[Vector2], Vector3(0, 0.046, 0.108), BRASS, Vector3(PI / 2.0, 0, 0), 8, "brass")
		kit.place = before


static func _spyglass(kit: Kit) -> void:
	var lie := Vector3(-PI / 2.0, 0, 0)
	kit.turned([Vector2(0.016, -0.135), Vector2(0.027, -0.132), Vector2(0.029, -0.118), Vector2(0.024, -0.105), Vector2(0.021, -0.100), Vector2(0.021, -0.030), Vector2(0.025, -0.028), Vector2(0.026, -0.016), Vector2(0.025, -0.010), Vector2(0.0255, 0.055), Vector2(0.030, 0.058), Vector2(0.031, 0.074), Vector2(0.029, 0.078)] as Array[Vector2], Vector3.ZERO, BRASS, lie, 18, "brass")
	kit.turned([Vector2(0.0300, 0.075), Vector2(0.0310, 0.080), Vector2(0.0330, 0.228), Vector2(0.0320, 0.232)] as Array[Vector2], Vector3.ZERO, LEATHER, lie, 18, "leather")
	kit.turned([Vector2(0.034, 0.228), Vector2(0.036, 0.232), Vector2(0.036, 0.246), Vector2(0.041, 0.262), Vector2(0.042, 0.290), Vector2(0.038, 0.294), Vector2(0.036, 0.282)] as Array[Vector2], Vector3.ZERO, BRASS, lie, 18, "brass")
	kit.turned([Vector2(0.036, 0.280), Vector2(0.024, 0.287), Vector2(0.0, 0.290)] as Array[Vector2], Vector3.ZERO, Color(0.20, 0.34, 0.46), lie, 18, "glass")
	kit.turned([Vector2(0.017, -0.134), Vector2(0.0, -0.130)] as Array[Vector2], Vector3.ZERO, Color(0.10, 0.14, 0.18), lie, 14, "glass")
	for i in 11:  # Stitches along the leather.
		kit.block(Vector3(0.003, 0.0015, 0.007), Vector3(0, -0.0325, -0.092 - i * 0.0125), ROPE, 0.0004, Vector3.ZERO, "cloth")
	for z: float in [-0.10, -0.215]:
		kit.tube([Vector3(0.030, 0, z), Vector3(0.042, -0.004, z), Vector3(0.044, -0.014, z), Vector3(0.034, -0.016, z)] as Array[Vector3], 0.0026, BRASS, 6, "brass")
	kit.tube(Kit.smooth([Vector3(0.041, -0.012, -0.215), Vector3(0.062, -0.030, -0.19), Vector3(0.070, -0.036, -0.155), Vector3(0.060, -0.030, -0.12), Vector3(0.041, -0.012, -0.10)] as Array[Vector3]), 0.0048, DARK_LEATHER, 6, "leather")


static func _jetpack(kit: Kit) -> void:
	for side: float in [-1.0, 1.0]:
		var x := side * 0.130
		# A tank with a domed top, riveted bands, and a flared nozzle that still glows.
		kit.turned([Vector2(0.060, 0.155), Vector2(0.094, 0.170), Vector2(0.104, 0.195), Vector2(0.104, 0.600), Vector2(0.098, 0.640), Vector2(0.080, 0.675), Vector2(0.050, 0.700), Vector2(0.018, 0.710)] as Array[Vector2], Vector3(x, 0, 0), STEEL, Vector3.ZERO, 20)
		kit.turned([Vector2(0.1050, 0.590), Vector2(0.0995, 0.641), Vector2(0.0815, 0.677), Vector2(0.0515, 0.702), Vector2(0.020, 0.712)] as Array[Vector2], Vector3(x, 0, 0), RED, Vector3.ZERO, 20, "skin")
		kit.turned([Vector2(0.020, 0.705), Vector2(0.020, 0.725), Vector2(0.028, 0.728), Vector2(0.028, 0.742), Vector2(0.010, 0.748), Vector2(0.0, 0.748)] as Array[Vector2], Vector3(x, 0, 0), BRASS, Vector3.ZERO, 12, "brass")
		for up: float in [0.235, 0.400, 0.565]:
			kit.turned([Vector2(0.104, -0.016), Vector2(0.110, -0.012), Vector2(0.110, 0.012), Vector2(0.104, 0.016)] as Array[Vector2], Vector3(x, up, 0), BRASS, Vector3.ZERO, 20, "brass")
			for i in 6:
				var out := Vector3(cos(TAU * i / 6.0 + 0.3), 0, sin(TAU * i / 6.0 + 0.3))
				kit.rivet(Vector3(x, up, 0) + out * 0.110, out, 0.0065, IRON, "iron")
		kit.turned([Vector2(0.052, 0.160), Vector2(0.040, 0.140), Vector2(0.034, 0.120), Vector2(0.050, 0.095), Vector2(0.080, 0.040), Vector2(0.092, 0.0), Vector2(0.084, 0.0), Vector2(0.066, 0.045), Vector2(0.036, 0.090)] as Array[Vector2], Vector3(x, 0, 0), IRON.lightened(0.05), Vector3.ZERO, 18, "iron")
		kit.turned([Vector2(0.060, 0.048), Vector2(0.0, 0.075)] as Array[Vector2], Vector3(x, 0, 0), Color(1.0, 0.42, 0.12), Vector3.ZERO, 14, "glow")
		for ring: float in [0.030, 0.070]:
			kit.turned([Vector2(0.094 - ring * 0.42, -0.005), Vector2(0.098 - ring * 0.42, 0.0), Vector2(0.094 - ring * 0.42, 0.005)] as Array[Vector2], Vector3(x, ring, 0), BRASS, Vector3.ZERO, 16, "brass")
		# Fins, fuel lines and shoulder straps.
		kit.plate([Vector2(-0.030, 0.330), Vector2(0.055, 0.200), Vector2(0.060, 0.120), Vector2(0.030, 0.140), Vector2(-0.030, 0.210)] as Array[Vector2], 0.008, Vector3(x + side * 0.132, 0, 0), RED, Vector3(0, side * PI / 2.0 - PI / 2.0, 0), "skin", [] as Array[float], 0.002)
		kit.tube([Vector3(x - side * 0.045, 0.20, -0.095), Vector3(x - side * 0.060, 0.26, -0.120), Vector3(side * 0.050, 0.33, -0.095), Vector3(side * 0.035, 0.38, -0.060)] as Array[Vector3], 0.0095, IRON.lightened(0.05), 8, "iron")
		kit.tube(Kit.smooth([Vector3(x, 0.735, 0), Vector3(x - side * 0.030, 0.775, -0.010), Vector3(side * 0.050, 0.740, -0.020), Vector3(side * 0.030, 0.600, -0.030), Vector3(side * 0.030, 0.560, -0.030)] as Array[Vector3]), 0.0080, BRASS, 8, "brass")
		kit.tube(Kit.smooth([Vector3(side * 0.095, 0.66, 0.085), Vector3(side * 0.105, 0.70, 0.150), Vector3(side * 0.105, 0.62, 0.225), Vector3(side * 0.105, 0.42, 0.235), Vector3(side * 0.110, 0.26, 0.170), Vector3(side * 0.110, 0.22, 0.095)] as Array[Vector3]), 0.036, LEATHER, 4, "leather", Vector2(0.16, 1.0), Vector3.RIGHT)
		kit.block(Vector3(0.062, 0.046, 0.010), Vector3(side * 0.105, 0.50, 0.244), BRASS, 0.004, Vector3.ZERO, "brass")
		kit.block(Vector3(0.036, 0.024, 0.014), Vector3(side * 0.105, 0.50, 0.244), DARK_LEATHER, 0.002, Vector3.ZERO, "leather")
	# The frame, with a gauge, a valve and a padded back.
	kit.block(Vector3(0.130, 0.380, 0.075), Vector3(0, 0.40, 0), IRON.lightened(0.08), 0.012, Vector3.ZERO, "iron")
	kit.block(Vector3(0.200, 0.340, 0.040), Vector3(0, 0.42, 0.085), LEATHER, 0.014, Vector3.ZERO, "leather")
	for row in 4:
		kit.block(Vector3(0.170, 0.004, 0.004), Vector3(0, 0.30 + row * 0.075, 0.106), DARK_LEATHER, 0.001, Vector3.ZERO, "leather")
	var gauge := Vector3(0, 0.500, -0.040)
	kit.turned([Vector2(0.046, 0.0), Vector2(0.050, 0.006), Vector2(0.050, 0.018), Vector2(0.043, 0.022), Vector2(0.041, 0.014)] as Array[Vector2], gauge, BRASS, Vector3(-PI / 2.0, 0, 0), 20, "brass")
	kit.turned([Vector2(0.042, 0.013), Vector2(0.0, 0.013)] as Array[Vector2], gauge, Color(0.93, 0.91, 0.84), Vector3(-PI / 2.0, 0, 0), 20, "skin")
	for i in 7:
		var angle := lerpf(-2.2, 2.2, i / 6.0)
		kit.block(Vector3(0.0025, 0.007, 0.002), gauge + Vector3(sin(angle) * 0.033, cos(angle) * 0.033, -0.0145), RED if i > 4 else DARK_LEATHER, 0.0004, Vector3(0, 0, -angle), "skin")
	kit.block(Vector3(0.0035, 0.030, 0.002), gauge + Vector3(0.008, 0.010, -0.0155), RED, 0.0004, Vector3(0, 0, -0.7), "skin")
	kit.tube([Vector3(0, 0.300, -0.035), Vector3(0, 0.300, -0.070)] as Array[Vector3], 0.009, BRASS, 8, "brass")
	var wheel: Array[Vector3] = []
	for i in 13:
		wheel.append(Vector3(cos(TAU * i / 12.0) * 0.032, 0.300 + sin(TAU * i / 12.0) * 0.032, -0.070))
	kit.tube(wheel, 0.0055, RED, 7, "skin")
	for i in 3:
		var out := Vector3(cos(PI * i / 3.0), sin(PI * i / 3.0), 0) * 0.030
		kit.tube([Vector3(0, 0.300, -0.070) - out, Vector3(0, 0.300, -0.070) + out] as Array[Vector3], 0.0035, RED, 6, "skin")


static func _armor(kit: Kit) -> void:
	var stretch := Vector3(1.0, 1.0, 0.70)
	# The breastplate, with a raised rim at the neck and a ridge down the front.
	kit.turned([Vector2(0.158, 0.165), Vector2(0.166, 0.180), Vector2(0.176, 0.240), Vector2(0.196, 0.330), Vector2(0.200, 0.400), Vector2(0.182, 0.455), Vector2(0.140, 0.490), Vector2(0.105, 0.505), Vector2(0.108, 0.520), Vector2(0.098, 0.524), Vector2(0.092, 0.500)] as Array[Vector2], Vector3.ZERO, STEEL, Vector3.ZERO, 24, "steel", stretch)
	kit.turned([Vector2(0.160, 0.160), Vector2(0.171, 0.166), Vector2(0.171, 0.182), Vector2(0.164, 0.188)] as Array[Vector2], Vector3.ZERO, BRASS, Vector3.ZERO, 24, "brass", stretch)
	kit.turned([Vector2(0.104, 0.512), Vector2(0.112, 0.518), Vector2(0.108, 0.528), Vector2(0.098, 0.528)] as Array[Vector2], Vector3.ZERO, BRASS, Vector3.ZERO, 24, "brass", stretch)
	kit.tube([Vector3(0, 0.195, -0.119), Vector3(0, 0.260, -0.128), Vector3(0, 0.340, -0.140), Vector3(0, 0.410, -0.139), Vector3(0, 0.465, -0.118)] as Array[Vector3], [0.007, 0.010, 0.011, 0.010, 0.006], STEEL.lightened(0.08), 6, "steel")
	# A brass sun on the chest.
	var badge := Vector3(0, 0.385, -0.146)
	kit.turned([Vector2(0.026, 0.0), Vector2(0.026, 0.005), Vector2(0.018, 0.010), Vector2(0.0, 0.012)] as Array[Vector2], badge, BRASS, Vector3(-PI / 2.0, 0, 0), 16, "brass")
	for i in 8:
		var angle := TAU * i / 8.0
		kit.block(Vector3(0.008, 0.020, 0.005), badge + Vector3(sin(angle) * 0.038, cos(angle) * 0.038, 0.002), BRASS, 0.002, Vector3(0, 0, -angle), "brass")
	# Overlapping plates below the belt.
	for i in 3:
		var low := 0.125 - i * 0.048
		var wide := 0.168 + i * 0.012
		kit.turned([Vector2(wide + 0.010, low - 0.012), Vector2(wide + 0.013, low - 0.006), Vector2(wide, low + 0.050)] as Array[Vector2], Vector3.ZERO, STEEL.darkened(0.06 + 0.05 * i), Vector3.ZERO, 22, "steel", Vector3(1, 1, 0.74))
		for j in 6:
			var angle := TAU * (j + 0.5) / 6.0
			var out := Vector3(cos(angle), 0, sin(angle) * 0.74)
			kit.rivet(out * (wide + 0.007) + Vector3.UP * (low + 0.012), out, 0.0055, BRASS, "brass")
	kit.turned([Vector2(0.168, 0.135), Vector2(0.176, 0.140), Vector2(0.176, 0.160), Vector2(0.168, 0.165)] as Array[Vector2], Vector3.ZERO, LEATHER, Vector3.ZERO, 22, "leather", Vector3(1, 1, 0.74))
	kit.block(Vector3(0.050, 0.036, 0.010), Vector3(0, 0.150, -0.133), BRASS, 0.004, Vector3.ZERO, "brass")
	for side: float in [-1.0, 1.0]:
		# Shoulders in three layers, and straps that hold it together.
		for i in 3:
			kit.turned([Vector2(0.088 - i * 0.004, -0.030), Vector2(0.086 - i * 0.004, -0.010), Vector2(0.066, 0.030), Vector2(0.030, 0.052), Vector2(0.0, 0.058)] as Array[Vector2], Vector3(side * (0.196 + i * 0.026), 0.432 - i * 0.034, 0), STEEL.darkened(0.05 * i), Vector3(0, 0, side * (-0.42 - i * 0.22)), 16, "steel", Vector3(0.82, 1.0, 1.0))
		kit.turned([Vector2(0.076, -0.004), Vector2(0.080, 0.0), Vector2(0.076, 0.004)] as Array[Vector2], Vector3(side * 0.262, 0.346, 0), BRASS, Vector3(0, 0, side * -0.86), 16, "brass", Vector3(0.82, 1.0, 1.0))
		kit.rivet(Vector3(side * 0.212, 0.492, 0), Vector3(side * 0.4, 1, 0), 0.010, BRASS, "brass")
		kit.tube([Vector3(side * 0.105, 0.470, -0.105), Vector3(side * 0.120, 0.510, -0.030), Vector3(side * 0.120, 0.510, 0.030), Vector3(side * 0.105, 0.470, 0.105)] as Array[Vector3], 0.022, LEATHER, 4, "leather", Vector2(1.0, 0.16))
		kit.block(Vector3(0.040, 0.012, 0.030), Vector3(side * 0.114, 0.496, -0.066), BRASS, 0.003, Vector3(-0.5, 0, 0), "brass")


## Planks, a painted pattern, a steel rim and a boss. It faces +Z.
static func _shield(kit: Kit, paint: Color) -> void:
	var lie := Vector3(PI / 2.0, 0, 0)
	kit.turned([Vector2(0.0, -0.012), Vector2(0.262, -0.012), Vector2(0.262, 0.006), Vector2(0.18, 0.016), Vector2(0.0, 0.020)] as Array[Vector2], Vector3.ZERO, PALE_WOOD.darkened(0.15), lie, 22, "handle")
	for i in 8:  # Painted wedges.
		if i % 2 == 1:
			continue
		var fan: Array[Vector3] = []
		for j in 5:
			var angle := TAU * (i + j / 4.0) / 8.0
			fan.append(Vector3(cos(angle), sin(angle), 0))
		for j in 4:
			kit.tube([fan[j].lerp(fan[j + 1], 0.5) * 0.075 + Vector3(0, 0, 0.0205), fan[j].lerp(fan[j + 1], 0.5) * 0.180 + Vector3(0, 0, 0.0170), fan[j].lerp(fan[j + 1], 0.5) * 0.250 + Vector3(0, 0, 0.0085)] as Array[Vector3], [0.0108, 0.0252, 0.0348], paint, 4, "skin", Vector2(1.0, 0.10), Vector3.BACK)
	kit.turned([Vector2(0.250, -0.016), Vector2(0.274, -0.014), Vector2(0.278, 0.0), Vector2(0.270, 0.012), Vector2(0.250, 0.013)] as Array[Vector2], Vector3.ZERO, STEEL.darkened(0.15), lie, 22)
	kit.turned([Vector2(0.078, 0.016), Vector2(0.080, 0.022), Vector2(0.062, 0.026), Vector2(0.052, 0.045), Vector2(0.030, 0.062), Vector2(0.0, 0.068)] as Array[Vector2], Vector3.ZERO, STEEL, lie, 18)
	for i in 8:
		var out := Vector3(cos(TAU * (i + 0.5) / 8.0), sin(TAU * (i + 0.5) / 8.0), 0)
		kit.rivet(out * 0.264 + Vector3(0, 0, 0.012), Vector3.BACK, 0.0085, BRASS, "brass")
		if i % 2 == 0:
			kit.rivet(out * 0.070 + Vector3(0, 0, 0.024), Vector3.BACK, 0.0060, BRASS, "brass")
	kit.tube([Vector3(-0.09, 0, -0.012), Vector3(-0.04, 0, -0.045), Vector3(0.04, 0, -0.045), Vector3(0.09, 0, -0.012)] as Array[Vector3], 0.016, LEATHER, 6, "leather", Vector2(1.0, 0.4))


# --- Boxes and sacks ---

## Planks with gaps, corner posts, iron corners, rope handles and straw.
static func _box(kit: Kit, size: Vector3, wood: Color, straw := true) -> void:
	var rows := 3
	var tall := size.y / rows
	kit.block(Vector3(size.x, 0.022, size.z), Vector3(0, 0.014, 0), wood.darkened(0.3), 0.003, Vector3.ZERO, "handle")
	for row in rows:
		for side: float in [-1.0, 1.0]:
			var shade := wood.darkened(0.06 * ((row + (1 if side > 0 else 0)) % 3))
			kit.block(Vector3(size.x, tall - 0.007, 0.024), Vector3(0, tall * (row + 0.5) + 0.004, side * size.z / 2.0), shade, 0.004, Vector3.ZERO, "handle")
			kit.block(Vector3(0.024, tall - 0.007, size.z), Vector3(side * size.x / 2.0, tall * (row + 0.5) + 0.004, 0), shade.darkened(0.08), 0.004, Vector3.ZERO, "handle")
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var corner := Vector3(x * size.x / 2.0, 0, z * size.z / 2.0)
			kit.block(Vector3(0.034, size.y - 0.01, 0.034), corner * 0.955 + Vector3.UP * size.y / 2.0, wood.darkened(0.25), 0.004, Vector3.ZERO, "handle")
			for up: float in [0.05, size.y - 0.045]:
				kit.block(Vector3(0.075, 0.050, 0.006), corner + Vector3(-x * 0.022, up, z * 0.014), IRON.lightened(0.05), 0.002, Vector3.ZERO, "iron")
				kit.block(Vector3(0.006, 0.050, 0.075), corner + Vector3(x * 0.014, up, -z * 0.022), IRON.lightened(0.05), 0.002, Vector3.ZERO, "iron")
				kit.rivet(corner + Vector3(-x * 0.040, up, z * 0.018), Vector3(0, 0, z), 0.006, STEEL)
	for side: float in [-1.0, 1.0]:
		var x := side * (size.x / 2.0 + 0.014)
		kit.tube([Vector3(x, size.y * 0.68, -0.075), Vector3(x + side * 0.030, size.y * 0.52, -0.055), Vector3(x + side * 0.038, size.y * 0.44, 0), Vector3(x + side * 0.030, size.y * 0.52, 0.055), Vector3(x, size.y * 0.68, 0.075)] as Array[Vector3], 0.011, ROPE, 7, "cloth")
	if not straw:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	kit.block(Vector3(size.x * 0.94, 0.03, size.z * 0.92), Vector3(0, size.y * 0.62, 0), Color(0.70, 0.56, 0.28), 0.01, Vector3.ZERO, "cloth")
	for i in 70:
		var at := Vector3(rng.randf_range(-0.46, 0.46) * size.x, size.y * 0.65 + rng.randf_range(0.0, 0.03), rng.randf_range(-0.44, 0.44) * size.z)
		kit.block(Vector3(rng.randf_range(0.08, 0.18), 0.004, 0.006), at, Color(0.80, 0.66, 0.34).darkened(rng.randf_range(0.0, 0.3)), 0.001, Vector3(0, rng.randf() * PI, rng.randf_range(-0.25, 0.25)), "cloth")


static func _hoes(kit: Kit) -> void:
	_box(kit, Vector3(0.95, 0.30, 0.5), PALE_WOOD)
	for i in 4:
		_inside(kit, Vector3(-0.30 + 0.02 * i, 0.285 + 0.02 * (i % 2), -0.165 + i * 0.11), Vector3(0, -PI / 2.0 + 0.05 * (i - 1.5), PI * 0.5 + 0.2 * (i % 2)), 0.62, _hoe)


static func _axes(kit: Kit) -> void:
	_box(kit, Vector3(0.95, 0.30, 0.5), PALE_WOOD)
	for i in 4:
		var flip := i % 2 == 1
		_inside(kit, Vector3(0.22 if flip else -0.22, 0.27 + 0.022 * (i % 2), -0.165 + i * 0.11), Vector3(0, (PI / 2.0 if flip else -PI / 2.0) + 0.06 * (i - 1.5), 0.30), 0.80, _axe)


static func _hammers(kit: Kit) -> void:
	_box(kit, Vector3(0.95, 0.30, 0.5), PALE_WOOD)
	for i in 6:
		_inside(kit, Vector3(-0.34 + (i % 3) * 0.27, 0.27 + 0.012 * (i % 2), -0.12 + (i / 3) * 0.24), Vector3(0, -PI / 2.0 + 0.25 * ((i % 3) - 1), 1.35), 0.92, _hammer)


static func _rifles(kit: Kit) -> void:
	_box(kit, Vector3(0.95, 0.30, 0.5), Color(0.34, 0.33, 0.21))
	for i in 4:
		_inside(kit, Vector3(-0.20, 0.275 + 0.010 * (i % 2), -0.165 + i * 0.11), Vector3(0, -PI / 2.0 + 0.03 * (i - 1.5), 1.35), 0.72, _rifle)
	for x: float in [-0.36, 0.30]:  # Racks that keep them apart.
		kit.block(Vector3(0.035, 0.060, 0.46), Vector3(x, 0.262, 0), WOOD, 0.006, Vector3.ZERO, "handle")


static func _shields(kit: Kit) -> void:
	_box(kit, Vector3(0.95, 0.30, 0.5), PALE_WOOD)
	for i in 4:
		_inside(kit, Vector3(-0.27 + i * 0.18, 0.36, 0.01 * (i % 2)), Vector3(0.0, PI / 2.0 if i > 1 else -PI / 2.0, 0.0) + Vector3(-0.14, 0, 0), 0.92, _shield.bind(BLUE if i % 2 == 0 else Color(0.80, 0.62, 0.22)))


static func _sack(kit: Kit, at: Vector3, big: float, lean: float, color: Color) -> void:
	var before := kit.place
	kit.place = before * Transform3D(Basis.from_euler(Vector3(lean, lean * 3.0, lean * 0.6)) * Basis.from_scale(Vector3.ONE * big), at)
	kit.turned([Vector2(0.0, 0.004), Vector2(0.115, 0.0), Vector2(0.155, 0.030), Vector2(0.172, 0.095), Vector2(0.160, 0.180), Vector2(0.128, 0.250), Vector2(0.078, 0.300), Vector2(0.040, 0.322)] as Array[Vector2], Vector3.ZERO, color, Vector3.ZERO, 14, "cloth", Vector3(1.0, 1.0, 0.86))
	for i in 9:  # Folds that gather at the neck.
		var out := Vector3(cos(TAU * i / 9.0), 0, sin(TAU * i / 9.0) * 0.86)
		kit.tube([out * 0.150 + Vector3.UP * 0.185, out * 0.112 + Vector3.UP * 0.262, out * 0.062 + Vector3.UP * 0.306, out * 0.036 + Vector3.UP * 0.326] as Array[Vector3], [0.003, 0.012, 0.011, 0.006], color.darkened(0.12), 6, "cloth")
	kit.turned([Vector2(0.036, 0.322), Vector2(0.058, 0.356), Vector2(0.074, 0.378), Vector2(0.066, 0.384), Vector2(0.040, 0.360), Vector2(0.0, 0.352)] as Array[Vector2], Vector3.ZERO, color.lightened(0.06), Vector3.ZERO, 11, "cloth")
	for i in 3:
		kit.turned([Vector2(0.034, -0.007), Vector2(0.044, 0.0), Vector2(0.034, 0.007)] as Array[Vector2], Vector3(0, 0.313 + i * 0.010, 0), ROPE.darkened(0.12 * (i % 2)), Vector3(0.08, 0, 0.05 * i), 11, "cloth")
	kit.tube([Vector3(0.040, 0.322, 0.010), Vector3(0.075, 0.300, 0.030), Vector3(0.108, 0.250, 0.045)] as Array[Vector3], 0.005, ROPE, 6, "cloth")
	kit.block(Vector3(0.070, 0.070, 0.004), Vector3(0.02, 0.120, -0.147), color.darkened(0.25), 0.001, Vector3(-0.08, 0, 0.15), "cloth")  # A patch.
	kit.place = before


static func _supplies(kit: Kit) -> void:
	_sack(kit, Vector3(-0.19, 0, -0.02), 1.0, 0.04, LINEN.darkened(0.12))
	_sack(kit, Vector3(0.17, 0, -0.15), 0.86, -0.06, LINEN.darkened(0.25))
	# A basket of vegetables and bread.
	var basket := Vector3(0.17, 0, 0.18)
	for i in 6:
		var wide := 0.118 + i * 0.009
		kit.turned([Vector2(wide - 0.006, -0.012), Vector2(wide + 0.006, 0.0), Vector2(wide - 0.006, 0.012)] as Array[Vector2], basket + Vector3.UP * (0.014 + i * 0.024), PALE_WOOD.darkened(0.12 * (i % 2)), Vector3.ZERO, 16, "handle")
	kit.turned([Vector2(0.118, 0.004), Vector2(0.0, 0.006)] as Array[Vector2], basket, WOOD, Vector3.ZERO, 14, "handle")
	kit.turned([Vector2(0.158, 0.105), Vector2(0.0, 0.118)] as Array[Vector2], basket, Color(0.30, 0.22, 0.13), Vector3.ZERO, 14, "cloth")
	kit.tube(Kit.smooth([basket + Vector3(-0.165, 0.13, 0), basket + Vector3(-0.13, 0.26, 0), basket + Vector3(0, 0.31, 0), basket + Vector3(0.13, 0.26, 0), basket + Vector3(0.165, 0.13, 0)] as Array[Vector3]), 0.010, PALE_WOOD.darkened(0.2), 7, "handle", Vector2.ONE, Vector3.BACK)
	for i in 4:
		var at := basket + Vector3(-0.075 + i * 0.030, 0.150 + 0.010 * (i % 2), -0.055 + 0.018 * i)
		kit.tube([at + Vector3(0.0, 0.0, 0.080), at + Vector3(0, 0.012, 0), at + Vector3(0.01, 0.020, -0.060)] as Array[Vector3], [0.003, 0.016, 0.020], Color(0.86, 0.42, 0.10), 8, "skin")
		for j in 3:
			kit.tube([at + Vector3(0.01, 0.022, -0.062), at + Vector3(0.01 + (j - 1) * 0.020, 0.045, -0.105)] as Array[Vector3], [0.005, 0.002], Color(0.28, 0.46, 0.14), 5, "cloth")
	for spot: Vector3 in [Vector3(0.075, 0.150, 0.045), Vector3(0.030, 0.160, 0.085)]:
		kit.ball(0.036, basket + spot, Color(0.66, 0.12, 0.09), Vector3(1, 0.9, 1), 12, "skin")
		kit.tube([basket + spot + Vector3.UP * 0.028, basket + spot + Vector3(0.006, 0.048, 0)] as Array[Vector3], 0.0025, WOOD, 5, "handle")
	kit.ball(0.060, basket + Vector3(-0.050, 0.155, 0.075), Color(0.72, 0.46, 0.20), Vector3(1.25, 0.68, 0.85), 14, "cloth", Vector3(0, 0.5, 0))
	for i in 3:
		kit.block(Vector3(0.006, 0.006, 0.062), basket + Vector3(-0.085 + i * 0.032, 0.193, 0.075 - i * 0.010), Color(0.86, 0.66, 0.38), 0.002, Vector3(0, 0.9, 0), "cloth")


static func _bullets(kit: Kit) -> void:
	var tin := Color(0.30, 0.33, 0.21)
	var size := Vector3(0.30, 0.150, 0.19)
	kit.block(Vector3(size.x, 0.012, size.z), Vector3(0, 0.008, 0), tin.darkened(0.3), 0.003, Vector3.ZERO, "grain")
	for side: float in [-1.0, 1.0]:
		kit.block(Vector3(size.x, size.y, 0.010), Vector3(0, size.y / 2.0, side * size.z / 2.0), tin, 0.003, Vector3.ZERO, "grain")
		kit.block(Vector3(0.010, size.y, size.z), Vector3(side * size.x / 2.0, size.y / 2.0, 0), tin.darkened(0.08), 0.003, Vector3.ZERO, "grain")
		kit.tube([Vector3(side * 0.152, 0.095, -0.040), Vector3(side * 0.170, 0.072, -0.030), Vector3(side * 0.170, 0.072, 0.030), Vector3(side * 0.152, 0.095, 0.040)] as Array[Vector3], 0.0045, IRON, 6, "iron")
	kit.turned([Vector2(0.007, -0.13), Vector2(0.007, 0.13)] as Array[Vector2], Vector3(0, size.y, size.z / 2.0 + 0.004), IRON, Vector3(0, 0, PI / 2.0), 8, "iron")
	kit.block(Vector3(size.x + 0.012, 0.012, size.z + 0.012), Vector3(0, size.y - 0.052, size.z / 2.0 + 0.090), tin.lightened(0.04), 0.003, Vector3(0.62, 0, 0), "grain")  # The lid, open.
	kit.block(Vector3(0.050, 0.050, 0.008), Vector3(0, 0.105, -size.z / 2.0 - 0.006), BRASS, 0.003, Vector3.ZERO, "brass")
	kit.block(Vector3(0.12, 0.040, 0.002), Vector3(0, 0.045, -size.z / 2.0 - 0.006), Color(0.86, 0.70, 0.28), 0.0005, Vector3.ZERO, "skin")
	kit.block(Vector3(size.x * 0.94, 0.070, size.z * 0.90), Vector3(0, 0.055, 0), WOOD, 0.002, Vector3.ZERO, "handle")
	for i in 28:
		_round(kit, Vector3((i % 7 - 3) * 0.038, 0.090, (floorf(i / 7.0) - 1.5) * 0.040), Vector3.ZERO)
	_round(kit, Vector3(-0.115, 0.011, -0.145), Vector3(PI / 2.0, 0.6, 0))
	_round(kit, Vector3(-0.060, 0.011, -0.170), Vector3(PI / 2.0, -0.5, 0))
	_round(kit, Vector3(0.130, 0.011, -0.150), Vector3(PI / 2.0, 1.9, 0))


static func _round(kit: Kit, at: Vector3, turn: Vector3) -> void:
	kit.turned([Vector2(0.0125, 0.0), Vector2(0.0125, 0.004), Vector2(0.0105, 0.006), Vector2(0.0110, 0.048), Vector2(0.0085, 0.054)] as Array[Vector2], at, BRASS, turn, 9, "brass")
	kit.turned([Vector2(0.0084, 0.052), Vector2(0.0078, 0.062), Vector2(0.0045, 0.074), Vector2(0.0, 0.079)] as Array[Vector2], at, Color(0.62, 0.36, 0.22), turn, 9, "brass")


static func _medkit(kit: Kit) -> void:
	var white := Color(0.88, 0.86, 0.80)
	kit.block(Vector3(0.38, 0.150, 0.21), Vector3(0, 0.085, 0), white, 0.018, Vector3.ZERO, "leather")
	kit.block(Vector3(0.39, 0.075, 0.22), Vector3(0, 0.200, 0), white.lightened(0.2), 0.020, Vector3.ZERO, "leather")
	kit.block(Vector3(0.384, 0.010, 0.214), Vector3(0, 0.162, 0), IRON, 0.003, Vector3.ZERO, "iron")
	for face: float in [-1.0, 1.0]:
		kit.block(Vector3(0.104, 0.034, 0.008), Vector3(0, 0.090, face * 0.106), RED, 0.003, Vector3.ZERO, "skin")
		kit.block(Vector3(0.034, 0.104, 0.008), Vector3(0, 0.090, face * 0.106), RED, 0.003, Vector3.ZERO, "skin")
	kit.block(Vector3(0.100, 0.006, 0.032), Vector3(-0.09, 0.239, 0), RED, 0.002, Vector3.ZERO, "skin")
	kit.block(Vector3(0.032, 0.006, 0.100), Vector3(-0.09, 0.239, 0), RED, 0.002, Vector3.ZERO, "skin")
	for x: float in [-0.120, 0.120]:
		kit.block(Vector3(0.040, 0.050, 0.012), Vector3(x, 0.165, -0.110), BRASS, 0.004, Vector3.ZERO, "brass")
		kit.block(Vector3(0.020, 0.024, 0.016), Vector3(x, 0.158, -0.112), BRASS.darkened(0.3), 0.003, Vector3.ZERO, "brass")
		kit.block(Vector3(0.030, 0.236, 0.228), Vector3(x * 1.32, 0.120, 0), LEATHER, 0.012, Vector3.ZERO, "leather")
	kit.tube([Vector3(-0.055, 0.236, 0), Vector3(-0.050, 0.272, 0), Vector3(0, 0.284, 0), Vector3(0.050, 0.272, 0), Vector3(0.055, 0.236, 0)] as Array[Vector3], [0.008, 0.010, 0.012, 0.010, 0.008], LEATHER, 8, "leather")
	for x: float in [-0.185, 0.185]:
		for z: float in [-0.100, 0.100]:
			kit.block(Vector3(0.030, 0.030, 0.030), Vector3(x, 0.020, z), BRASS, 0.008, Vector3.ZERO, "brass")
	# Bandages and a bottle beside it.
	var roll := Vector3(0.05, 0.034, -0.175)
	for i in 4:
		var wide := 0.034 - i * 0.008
		kit.turned([Vector2(wide, -0.030 - i * 0.001), Vector2(wide, 0.030 + i * 0.001), Vector2(0.0, 0.031 + i * 0.001)] as Array[Vector2], roll, Color(0.92, 0.90, 0.84).darkened(0.10 * (i % 2)), Vector3(0, 0.4, PI / 2.0), 14, "cloth")
	kit.tube([roll + Vector3(0, -0.032, -0.01), roll + Vector3(-0.01, -0.032, -0.06), roll + Vector3(-0.03, -0.031, -0.10)] as Array[Vector3], 0.030, Color(0.92, 0.90, 0.84), 4, "cloth", Vector2(1.0, 0.06))
	kit.turned([Vector2(0.022, 0.0), Vector2(0.024, 0.004), Vector2(0.024, 0.055), Vector2(0.010, 0.072), Vector2(0.010, 0.086)] as Array[Vector2], Vector3(-0.09, 0, -0.165), Color(0.32, 0.16, 0.06), Vector3.ZERO, 14, "glass")
	kit.turned([Vector2(0.0245, 0.016), Vector2(0.0245, 0.044)] as Array[Vector2], Vector3(-0.09, 0, -0.165), Color(0.92, 0.88, 0.76), Vector3.ZERO, 14, "cloth")
	kit.turned([Vector2(0.011, 0.084), Vector2(0.011, 0.100), Vector2(0.0, 0.102)] as Array[Vector2], Vector3(-0.09, 0, -0.165), PALE_WOOD, Vector3.ZERO, 9, "handle")


# --- Your own hands ---

const SKIN := Color(0.72, 0.50, 0.37)


## A hand closed around a handle that runs along -Z. The arm comes in from +Z, a little below.
## `side` is 1 for the right hand and -1 for the left.
static func _fist(kit: Kit, side: float) -> void:
	# The back of the hand, and the heel of the palm.
	kit.tube([Vector3(side * 0.030, -0.030, 0.060), Vector3(side * 0.036, -0.012, 0.030), Vector3(side * 0.037, 0.002, 0.0), Vector3(side * 0.032, 0.012, -0.030)] as Array[Vector3], [0.030, 0.037, 0.039, 0.031], SKIN, 12, "skin", Vector2(0.58, 1.06), Vector3.UP)
	kit.ball(0.030, Vector3(side * 0.016, -0.034, 0.036), SKIN, Vector3(0.95, 0.75, 1.25), 12, "skin")
	# Four fingers curling under and back up the other side.
	for i in 4:
		var z := -0.036 + i * 0.0225
		var thick: float = [0.0110, 0.0118, 0.0114, 0.0100][i]
		var reach: float = [0.94, 1.0, 0.97, 0.86][i]
		var knuckle := Vector3(side * 0.041, 0.020 - i * 0.003, z)
		var path: Array[Vector3] = [knuckle + Vector3(-side * 0.010, -0.006, 0.004), knuckle, Vector3(side * 0.043, -0.010, z - 0.002), Vector3(side * 0.030, -0.031 * reach, z - 0.003), Vector3(side * 0.004, -0.037 * reach, z - 0.002), Vector3(-side * 0.019, -0.031 * reach, z), Vector3(-side * 0.026 * reach, -0.013, z + 0.001)]
		kit.tube(path, [thick, thick * 1.12, thick, thick * 1.08, thick * 0.96, thick * 0.94, thick * 0.80], SKIN.darkened(0.03 * (i % 2)), 9, "skin")
		kit.ball(thick * 0.82, path[-1], SKIN, Vector3.ONE, 8, "skin")
		kit.ball(thick * 1.10, knuckle, SKIN.lerp(Color(0.80, 0.44, 0.36), 0.22), Vector3(0.75, 1.0, 1.0), 8, "skin")
		kit.block(Vector3(0.0030, 0.0105, 0.0095), path[-1] + Vector3(-side * 0.0085, -0.002, 0), Color(0.90, 0.74, 0.66), 0.0013, Vector3.ZERO, "skin")
	# The thumb lies across the top.
	kit.tube([Vector3(side * 0.030, 0.000, 0.044), Vector3(side * 0.022, 0.026, 0.026), Vector3(side * 0.006, 0.034, 0.004), Vector3(-side * 0.010, 0.031, -0.018), Vector3(-side * 0.017, 0.026, -0.032)] as Array[Vector3], [0.017, 0.0155, 0.0130, 0.0125, 0.0100], SKIN, 10, "skin")
	kit.ball(0.0102, Vector3(-side * 0.0175, 0.0255, -0.033), SKIN, Vector3.ONE, 8, "skin")
	kit.block(Vector3(0.0115, 0.0030, 0.0135), Vector3(-side * 0.0145, 0.0365, -0.030), Color(0.90, 0.74, 0.66), 0.0013, Vector3(0.25, side * 0.5, side * 0.25), "skin")
	kit.turned([Vector2(0.0128, -0.0035), Vector2(0.0142, 0.0), Vector2(0.0128, 0.0035)] as Array[Vector2], Vector3(side * 0.041, -0.009, 0.0085), BRASS, Vector3(0.1, 0, 0), 11, "brass")


## From the wrist back along +Z: skin, a laced leather guard, and a rolled shirt.
static func _sleeve(kit: Kit) -> void:
	var cloth := Color(0.33, 0.38, 0.30)
	kit.tube([Vector3(0, 0, -0.030), Vector3(0, 0, 0.020), Vector3(0, 0, 0.090)] as Array[Vector3], [0.027, 0.027, 0.032], SKIN, 14, "skin", Vector2(0.92, 1.05))
	kit.tube([Vector3(0, 0, 0.045), Vector3(0, 0, 0.055), Vector3(0, 0, 0.14), Vector3(0, 0, 0.215), Vector3(0, 0, 0.225)] as Array[Vector3], [0.031, 0.036, 0.040, 0.046, 0.042], LEATHER, 16, "leather", Vector2(0.94, 1.05))
	for z: float in [0.060, 0.208]:
		kit.turned([Vector2(0.037 + (z - 0.06) * 0.055, -0.006), Vector2(0.0395 + (z - 0.06) * 0.055, 0.0), Vector2(0.037 + (z - 0.06) * 0.055, 0.006)] as Array[Vector2], Vector3(0, 0, z), DARK_LEATHER, Vector3(PI / 2.0, 0, 0), 16, "leather", Vector3(0.96, 1, 1.07))
	for i in 5:
		var z := 0.082 + i * 0.026
		var up := 0.0400 + i * 0.0014
		for side: float in [-1.0, 1.0]:
			kit.tube([Vector3(side * 0.013, up, z), Vector3(-side * 0.013, up, z + 0.024)] as Array[Vector3], 0.0022, ROPE, 5, "cloth")
			kit.rivet(Vector3(side * 0.014, up - 0.001, z), Vector3(side * 0.25, 1, 0), 0.0038, BRASS, "brass")
	kit.turned([Vector2(0.044, 0.210), Vector2(0.058, 0.212), Vector2(0.063, 0.226), Vector2(0.060, 0.244), Vector2(0.056, 0.250), Vector2(0.062, 0.262), Vector2(0.059, 0.282), Vector2(0.057, 0.330), Vector2(0.062, 0.372), Vector2(0.060, 0.420), Vector2(0.066, 0.480), Vector2(0.068, 0.62)] as Array[Vector2], Vector3.ZERO, cloth, Vector3(PI / 2.0, 0, 0), 18, "cloth")
