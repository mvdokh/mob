class_name VillagePlans
## How the things people build are put together: huts, the spear rack, watchtowers, fields
## and tents. Like the old houses, each look is made once and shared.

const DARK := HousePlans.DARK
const PLANK := HousePlans.PLANK
const IRON := HousePlans.IRON
const STEEL := HousePlans.STEEL
const CLAY := Color(0.72, 0.64, 0.51)
const THATCH := Color(0.60, 0.47, 0.27)
const HUT_VERSIONS := 4
const SMOKE_PUFFS := 7
const SMOKE_SEEN := 130.0

static var _meshes: Dictionary[String, ArrayMesh] = {}
static var _puffs: MultiMesh


static func hut(version: int) -> ArrayMesh:
	return _made("hut %d" % version, _hut.bind(version))


static func armory() -> ArrayMesh:
	return _made("armory", _armory)


static func watchtower(platform: float) -> ArrayMesh:
	return _made("watchtower", _watchtower.bind(platform))


static func field(size: Vector3) -> ArrayMesh:
	return _made("field %s" % size, _field.bind(size))


static func tent(red: bool) -> ArrayMesh:
	return _made("tent %s" % red, _tent.bind(red))


static func _made(called: String, maker: Callable) -> ArrayMesh:
	if not _meshes.has(called):
		var kit := Kit.new()
		maker.call(kit)
		_meshes[called] = kit.join()
	return _meshes[called]


## A thin trail from a chimney or a smoke hole.
static func smoke(at: Vector3) -> MultiMeshInstance3D:
	if not _puffs:
		var card := QuadMesh.new()
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://shaders/chimney.gdshader")
		paint.set_shader_parameter("puff", Textures.puff())
		card.material = paint
		_puffs = MultiMesh.new()
		_puffs.transform_format = MultiMesh.TRANSFORM_3D
		_puffs.use_custom_data = true
		_puffs.mesh = card
		_puffs.instance_count = SMOKE_PUFFS
		for i in SMOKE_PUFFS:
			_puffs.set_instance_transform(i, Transform3D.IDENTITY)
			_puffs.set_instance_custom_data(i, Color(float(i) / SMOKE_PUFFS, 0, 0))
	var trail := MultiMeshInstance3D.new()
	trail.multimesh = _puffs
	trail.position = at
	trail.custom_aabb = AABB(Vector3(-2, -1, -2), Vector3(8, 10, 6))
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	trail.visibility_range_end = SMOKE_SEEN
	return trail


## A round hut of clay and timber under a thick thatched roof. The door is on -Z.
static func _hut(kit: Kit, version: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 60 + version
	var clay := CLAY.darkened(0.06 * version)
	const SIDES := 12
	kit.round_part(1.38, 1.46, 0.34, Vector3.UP * 0.12, HousePlans.ROCK, Vector3.ZERO, SIDES, "stone")
	kit.round_part(1.24, 1.28, 1.25, Vector3.UP * 0.75, clay, Vector3.ZERO, SIDES, "grain")
	for i in SIDES:
		var angle := TAU * i / SIDES
		var out := Vector3(sin(angle), 0, -cos(angle))
		if i == 0 or i == SIDES - 1 or i == 1:
			continue
		kit.beam(out * 1.29 + Vector3.UP * 0.2, out * 1.26 + Vector3.UP * 1.42, Vector2(0.09, 0.09), DARK)
	for i in SIDES:
		var a := TAU * i / SIDES
		var b := TAU * (i + 1) / SIDES
		kit.beam(Vector3(sin(a), 0, cos(a)) * 1.30 + Vector3.UP * 1.38, Vector3(sin(b), 0, cos(b)) * 1.30 + Vector3.UP * 1.38, Vector2(0.10, 0.11), DARK)
	# Thatch in layers, each hanging over the one below, with a ragged edge.
	var layers := [[1.86, 1.42, 1.22, 0.40], [1.54, 1.03, 1.55, 0.42], [1.14, 0.60, 1.92, 0.44], [0.70, 0.16, 2.32, 0.46]]
	for i in layers.size():
		var layer: Array = layers[i]
		var shade := THATCH.darkened(0.14 * (i % 2) + 0.03 * version)
		kit.round_part(layer[1], layer[0], layer[3], Vector3.UP * (layer[2] + layer[3] / 2.0), shade, Vector3(0, i * 0.2, 0), 14)
		var count := roundi(layer[0] * 13.0)
		for k in count:
			var angle := TAU * k / count + rng.randf_range(-0.05, 0.05)
			var out := Vector3(sin(angle), 0, cos(angle))
			var foot: Vector3 = out * (layer[0] + 0.02) + Vector3.UP * (layer[2] - rng.randf_range(0.02, 0.10))
			kit.beam(foot, out * lerpf(layer[0], layer[1], 0.55) + Vector3.UP * (layer[2] + layer[3] * 0.62), Vector2(0.17, 0.05), shade.darkened(rng.randf_range(-0.05, 0.22)))
	kit.round_part(0.05, 0.20, 0.26, Vector3.UP * 2.86, THATCH.darkened(0.25))
	kit.round_part(0.21, 0.21, 0.05, Vector3.UP * 2.76, Color(0.40, 0.30, 0.18))
	# The door, in a frame with a small roof of its own.
	for i in 4:
		kit.box(Vector3(0.18, 1.08, 0.05), Vector3((i - 1.5) * 0.19, 0.66, -1.31), Color(0.40, 0.28, 0.18).darkened(0.08 * (i % 2)))
	for up: float in [0.36, 0.96]:
		kit.box(Vector3(0.70, 0.06, 0.03), Vector3(0, up, -1.345), IRON)
	kit.round_part(0.035, 0.035, 0.07, Vector3(0.24, 0.66, -1.36), Color(0.62, 0.47, 0.20), Vector3(PI / 2.0, 0, 0))
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.10, 1.25, 0.16), Vector3(side * 0.44, 0.70, -1.30), DARK)
	kit.box(Vector3(1.05, 0.12, 0.18), Vector3(0, 1.28, -1.32), DARK)
	kit.box(Vector3(0.9, 0.10, 0.40), Vector3(0, 0.06, -1.60), HousePlans.ROCK, Vector3.ZERO, "grain")
	for turn: float in [-1.15, 1.15]:  # Frames and shutters around the windows.
		var before := kit.place
		kit.place = before * Transform3D(Basis(Vector3.UP, -turn), Vector3(sin(turn), 0, -cos(turn)) * 1.27 + Vector3.UP * 0.82)
		kit.box(Vector3(0.58, 0.07, 0.16), Vector3(0, 0.22, 0), DARK)
		kit.box(Vector3(0.62, 0.07, 0.22), Vector3(0, -0.22, 0), DARK)
		for side: float in [-1.0, 1.0]:
			kit.box(Vector3(0.07, 0.42, 0.14), Vector3(side * 0.25, 0, 0), DARK)
			kit.box(Vector3(0.24, 0.42, 0.04), Vector3(side * 0.41, 0, -0.05), [Color(0.25, 0.36, 0.38), Color(0.50, 0.25, 0.17), Color(0.30, 0.38, 0.22), PLANK][version], Vector3(0, side * 0.25, 0))
		kit.box(Vector3(0.035, 0.40, 0.10), Vector3.ZERO, DARK)
		kit.place = before
	# What each family keeps by the wall.
	match version:
		0:
			kit.firewood(Vector3(1.62, 0, 0.35), 1.0, 3)
			kit.barrel(Vector3(-1.28, 0, -1.05), PLANK, 0.70)
		1:
			kit.crate(Vector3(1.32, 0, -1.02), 0.44, 0.4, PLANK)
			kit.crate(Vector3(1.55, 0, -0.55), 0.34, 0.1, PLANK.darkened(0.1))
			kit.round_part(0.17, 0.12, 0.30, Vector3(-1.22, 0.15, -1.12), Color(0.60, 0.36, 0.24), Vector3.ZERO, 12)
			kit.round_part(0.13, 0.17, 0.08, Vector3(-1.22, 0.33, -1.12), Color(0.60, 0.36, 0.24), Vector3.ZERO, 12)
		2:
			for side: float in [-0.35, 0.35]:
				kit.box(Vector3(0.08, 0.36, 0.26), Vector3(-1.45 + side * 0.55, 0.18, -0.92 - side * 0.55), DARK, Vector3(0, 0.78, 0))
			kit.box(Vector3(0.95, 0.06, 0.30), Vector3(-1.45, 0.39, -0.92), PLANK, Vector3(0, 0.78, 0))
			for i in 4:  # Onions drying in a bunch.
				kit.round_part(0.05, 0.05, 0.08, Vector3(0.62, 1.12 - i * 0.09, -1.30), Color(0.72, 0.45, 0.22), Vector3.ZERO, 7)
		3:
			kit.beam(Vector3(1.05, 0, -1.25), Vector3(0.88, 1.35, -1.02), Vector2(0.035, 0.035), PLANK)
			kit.box(Vector3(0.24, 0.05, 0.05), Vector3(0.88, 1.35, -1.02), IRON)
			kit.barrel(Vector3(-1.25, 0, -1.10), PLANK.darkened(0.12), 0.62)
			kit.barrel(Vector3(-1.62, 0, -0.55), PLANK, 0.62)


## An open shed with racks of spears, shields and a bench to sharpen them on. People come
## to its front, on both sides of the middle.
static func _armory(kit: Kit) -> void:
	for x: float in [-1.45, 1.45]:
		for z: float in [-0.55, 0.60]:
			kit.box(Vector3(0.15, 2.65 if z < 0.0 else 2.25, 0.15), Vector3(x, 1.32 if z < 0.0 else 1.12, z), DARK)
		kit.beam(Vector3(x, 2.62, -0.75), Vector3(x, 2.20, 0.80), Vector2(0.12, 0.14), DARK)
		kit.beam(Vector3(x, 1.7, -0.55), Vector3(x * 0.68, 2.45, -0.55), Vector2(0.08, 0.08), DARK)
	var before := kit.place
	kit.place = before * Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(0, 0, 0.05))
	kit.shingles(Vector2(0.95, 2.26), Vector2(-0.95, 2.78), 3.5, 6, Color(0.36, 0.25, 0.18), 12, 0.08)
	kit.place = before
	for i in 9:  # The back wall.
		kit.box(Vector3(0.30, 1.7, 0.05), Vector3((i - 4) * 0.315, 0.95, -0.58), PLANK.darkened(0.07 * (i % 3)))
	for up: float in [0.55, 1.35]:
		kit.box(Vector3(2.8, 0.09, 0.20), Vector3(0, up, 0.02), PLANK)
	for i in 7:
		var x := (i - 3) * 0.36
		kit.beam(Vector3(x, 0.02, 0.10), Vector3(x, 1.95, -0.05), Vector2(0.040, 0.040), Color(0.45, 0.34, 0.22))
		kit.round_part(0.0, 0.055, 0.30, Vector3(x, 2.09, -0.06), STEEL, Vector3(-0.08, 0, 0), 6)
		kit.round_part(0.045, 0.045, 0.06, Vector3(x, 1.92, -0.05), IRON, Vector3.ZERO, 6)
	for i in 3:
		var at := Vector3((i - 1) * 0.92, 1.05, -0.50)
		kit.round_part(0.30, 0.30, 0.05, at, [Color(0.26, 0.44, 0.66), Color(0.62, 0.47, 0.20), Color(0.26, 0.44, 0.66)][i], Vector3(PI / 2.0, 0, 0), 16)
		kit.round_part(0.32, 0.32, 0.03, at + Vector3.BACK * 0.005, IRON, Vector3(PI / 2.0, 0, 0), 16)
		kit.round_part(0.09, 0.09, 0.09, at + Vector3.BACK * 0.02, STEEL, Vector3(PI / 2.0, 0, 0), 10)
	kit.barrel(Vector3(-1.75, 0, 0.1), PLANK, 0.72)
	for i in 5:
		kit.beam(Vector3(-1.75 + 0.07 * sin(i * 2.0), 0.5, 0.1 + 0.07 * cos(i * 2.0)), Vector3(-1.75 + 0.22 * sin(i * 2.0), 1.15, 0.1 + 0.22 * cos(i * 2.0)), Vector2(0.02, 0.05), STEEL)


## Crossed timbers, a railed platform, a ladder and a small roof.
static func _watchtower(kit: Kit, platform: float) -> void:
	var wood := Color(0.45, 0.35, 0.25)
	for x: float in [-0.95, 0.95]:
		for z: float in [-0.95, 0.95]:
			kit.beam(Vector3(x * 1.14, 0, z * 1.14), Vector3(x, platform, z), Vector2(0.20, 0.20), wood)
			kit.beam(Vector3(x, platform, z), Vector3(x, platform + 2.25, z), Vector2(0.13, 0.13), wood.darkened(0.1))
			kit.box(Vector3(0.42, 0.22, 0.42), Vector3(x * 1.14, 0.08, z * 1.14), HousePlans.ROCK, Vector3.ZERO, "grain")
	for side in 4:
		var before := kit.place
		kit.place = before * Transform3D(Basis(Vector3.UP, side * PI / 2.0), Vector3.ZERO)
		for way: float in [-1.0, 1.0]:
			kit.beam(Vector3(-1.05 * way, 0.35, 1.05), Vector3(0.98 * way, platform - 0.35, 0.98), Vector2(0.10, 0.07), wood.darkened(0.15))
		kit.beam(Vector3(-1.0, platform - 0.22, 1.0), Vector3(1.0, platform - 0.22, 1.0), Vector2(0.14, 0.16), wood)
		kit.fence(Vector3(-1.12, platform, 1.12), Vector3(1.12, platform, 1.12), 0.78, wood)
		for i in 7:
			if side != 0 or i < 2 or i > 4:
				kit.box(Vector3(0.24, 0.52, 0.035), Vector3((i - 3) * 0.32, platform + 0.36, 1.13), wood.darkened(0.08 * (i % 3)))
		kit.place = before
	for i in 8:
		kit.box(Vector3(2.4, 0.08, 0.28), Vector3(0, platform - 0.05, (i - 3.5) * 0.30), wood.lightened(0.05).darkened(0.08 * (i % 3)))
	for i in 4:
		kit.round_part([1.30, 0.92, 0.52, 0.04][i], [1.78, 1.38, 0.98, 0.56][i], 0.32, Vector3.UP * (platform + 2.28 + i * 0.27), THATCH.darkened(0.12 * (i % 2)), Vector3(0, PI / 4.0, 0), 4)
	for side: float in [-0.24, 0.24]:
		kit.beam(Vector3(side, 0, 1.72), Vector3(side, platform + 0.75, 1.14), Vector2(0.07, 0.07), wood)
	for i in 10:
		var share := (i + 0.7) / 11.5
		kit.box(Vector3(0.52, 0.045, 0.045), Vector3(0, (platform + 0.75) * share, lerpf(1.72, 1.14, share)), wood.darkened(0.15))


## Fences at the corners of the crops, and someone made of straw.
static func _field(kit: Kit, size: Vector3) -> void:
	var x := size.x / 2.0 + 0.30
	var z := size.z / 2.0 + 0.30
	for corner_x: float in [-1.0, 1.0]:
		for corner_z: float in [-1.0, 1.0]:
			var post := Vector3(corner_x * x, 0, corner_z * z)
			kit.fence(post, post - Vector3(corner_x * 1.3, 0, 0), 0.62, PLANK)
			kit.fence(post, post - Vector3(0, 0, corner_z * 1.1), 0.62, PLANK)
	var at := Vector3(size.x * 0.32, 0, -size.z * 0.30)
	kit.beam(at, at + Vector3.UP * 1.75, Vector2(0.07, 0.07), DARK)
	kit.beam(at + Vector3(-0.62, 1.28, 0), at + Vector3(0.62, 1.34, 0), Vector2(0.06, 0.06), DARK)
	kit.round_part(0.17, 0.25, 0.62, at + Vector3.UP * 1.12, Color(0.32, 0.38, 0.50), Vector3.ZERO, 8, "plain")
	for side: float in [-1.0, 1.0]:
		kit.round_part(0.09, 0.08, 0.46, at + Vector3(side * 0.36, 1.31, 0), Color(0.32, 0.38, 0.50), Vector3(0, 0, PI / 2.0), 8, "plain")
		for i in 4:
			kit.beam(at + Vector3(side * 0.58, 1.31, 0), at + Vector3(side * 0.76, 1.20 + i * 0.06, (i - 1.5) * 0.05), Vector2(0.02, 0.02), HousePlans.HAY)
	kit.round_part(0.15, 0.13, 0.27, at + Vector3.UP * 1.58, Color(0.72, 0.60, 0.40), Vector3.ZERO, 10)
	kit.round_part(0.30, 0.30, 0.03, at + Vector3.UP * 1.72, HousePlans.HAY.darkened(0.2), Vector3(0.08, 0, 0.05), 12)
	kit.round_part(0.05, 0.17, 0.24, at + Vector3.UP * 1.84, HousePlans.HAY.darkened(0.2), Vector3(0.08, 0, 0.05), 10)
	kit.barrel(Vector3(-x - 0.45, 0, z - 0.3), PLANK, 0.70)


## Hides over long poles, with a laced doorway on -Z, and plunder piled beside it.
static func _tent(kit: Kit, red: bool) -> void:
	var hide := Color(0.44, 0.27, 0.20) if red else Color(0.52, 0.42, 0.30)
	var tall := Stronghold.TENT_SIZE.y
	const SIDES := 10
	for i in SIDES:
		var a := TAU * i / SIDES + PI / SIDES
		var out := Vector3(sin(a), 0, cos(a))
		kit.beam(out * 1.78, out * -0.22 + Vector3.UP * (tall + 0.45), Vector2(0.06, 0.06), DARK)
	kit.round_part(0.95, 1.70, tall * 0.45, Vector3.UP * tall * 0.225, hide, Vector3.ZERO, SIDES, "grain")
	kit.round_part(0.12, 0.97, tall * 0.52, Vector3.UP * tall * 0.70, hide.lightened(0.05), Vector3.ZERO, SIDES, "grain")
	kit.round_part(0.99, 1.10, 0.10, Vector3.UP * tall * 0.45, hide.darkened(0.35), Vector3.ZERO, SIDES, "grain")
	kit.round_part(1.72, 1.76, 0.10, Vector3.UP * 0.06, hide.darkened(0.4), Vector3.ZERO, SIDES, "grain")
	for side: float in [-1.0, 1.0]:  # Flaps tied back.
		kit.box(Vector3(0.34, 1.35, 0.05), Vector3(side * 0.50, 0.66, -1.42), hide.darkened(0.15), Vector3(0.36, side * 0.5, side * 0.10), "grain")
		for i in 3:
			kit.box(Vector3(0.16, 0.16, 0.02), Vector3(side * 1.02, 0.5 + i * 0.36, -1.12 + i * 0.15), hide.darkened(0.45), Vector3(0.4, side * -0.7, 0.5 * i), "grain")
	kit.crate(Vector3(-1.55, 0, -1.15), 0.50, 0.5, PLANK.darkened(0.2))
	kit.barrel(Vector3(-1.95, 0, -0.55), PLANK.darkened(0.25), 0.72)
	if red:  # Sharp stakes facing out, and spears in the ground.
		for i in 4:
			var a := 0.9 + i * 0.42
			var out := Vector3(sin(a), 0, cos(a))
			kit.beam(out * 1.9, out * 2.55 + Vector3.UP * 0.95, Vector2(0.10, 0.10), DARK)
		for i in 2:
			kit.beam(Vector3(1.45 + i * 0.22, 0, -1.35), Vector3(1.55 + i * 0.30, 1.75, -1.25), Vector2(0.035, 0.035), PLANK)
			kit.round_part(0.0, 0.05, 0.26, Vector3(1.56 + i * 0.305, 1.86, -1.245), STEEL, Vector3.ZERO, 6)
