class_name HousePlans
## How each kind of old house is put together: what it looks like, and what you can stand on
## or bump into. Everything is measured from the middle of the floor, with the door on +Z.
## Houses of one kind come in a few versions, and all that share a version share its mesh.

const VERSIONS := 3
const WALL := 0.26
const FLOOR := 0.10
const ATTIC := 2.72                ## How high the upstairs floors are, by kind.
const LOFT := 2.75
const LOOKOUT := 3.0
const CABIN_RISE := 3.2
const SMITHY_RISE := 2.3
const DARK := Color(0.27, 0.20, 0.14)
const PLANK := Color(0.44, 0.33, 0.22)
const IRON := Color(0.21, 0.21, 0.23)
const STEEL := Color(0.70, 0.73, 0.77)
const LINEN := Color(0.86, 0.83, 0.75)
const HAY := Color(0.74, 0.60, 0.29)
const ROCK := Color(0.47, 0.45, 0.42)

const WALLS := [
	[Color(0.50, 0.36, 0.23), Color(0.37, 0.27, 0.19), Color(0.47, 0.38, 0.28)],
	[Color(0.47, 0.19, 0.14), Color(0.30, 0.36, 0.33), Color(0.46, 0.35, 0.24)],
	[Color(0.54, 0.52, 0.48), Color(0.50, 0.45, 0.39), Color(0.44, 0.46, 0.48)],
	[Color(0.52, 0.51, 0.47), Color(0.48, 0.44, 0.39), Color(0.44, 0.45, 0.45)],
]
const ROOFS := [
	[Color(0.40, 0.28, 0.18), Color(0.33, 0.34, 0.37), Color(0.45, 0.22, 0.15)],
	[Color(0.31, 0.28, 0.26), Color(0.40, 0.29, 0.19), Color(0.34, 0.32, 0.31)],
	[Color(0.35, 0.21, 0.17), Color(0.31, 0.33, 0.37), Color(0.38, 0.30, 0.20)],
]

static var _meshes: Dictionary[Vector3i, ArrayMesh] = {}


## The house from outside, and what's in it. Small things indoors aren't drawn from far away.
static func outside(kind: int, version: int) -> ArrayMesh:
	return _built(Vector3i(kind, version, 0))


static func inside(kind: int, version: int) -> ArrayMesh:
	return _built(Vector3i(kind, version, 1))


static func _built(key: Vector3i) -> ArrayMesh:
	if not _meshes.has(key):
		var kit := Kit.new()
		var makers: Array[Callable] = [_cabin, _barn, _smithy, _tower, _in_cabin, _in_barn, _in_smithy, _in_tower]
		makers[key.x + key.z * 4].call(kit, key.y)
		_meshes[key] = kit.join()
	return _meshes[key]


# --- What's solid ---

## Things on the ground that everyone walks around, besides the walls: where and how big.
static func obstacles(kind: int) -> Array[AABB]:
	match kind:
		Building.CABIN:
			return [_block(-2.2, -2.3, 1.7, 0.86, 0.8), _block(-2.75, 1.5, 1.1, 0.6, 2.1), _block(3.05, 0.6, 0.7, 2.6, 1.3),
				_block(-3.85, 0.0, 0.6, 1.3, 2.6), _block(-2.35, 4.55, 1.9, 0.95, 0.12), _block(2.35, 4.55, 1.9, 0.95, 0.12),
				_block(-3.3, 3.85, 0.12, 0.95, 1.4), _block(3.3, 3.85, 0.12, 0.95, 1.4)]
		Building.BARN:
			return [_block(-1.2, -3.2, 2.2, 0.86, 0.9), _block(3.3, 1.9, 1.3, 1.5, 2.4), _block(1.6, -3.3, 1.5, 0.75, 0.9),
				_block(3.2, -1.6, 1.8, 1.1, 0.12), _block(-4.75, -1.2, 0.8, 0.7, 2.2)]
		Building.SMITHY:
			return [_block(1.4, -2.1, 2.0, 0.86, 0.8), _block(-2.3, -1.9, 1.8, 1.0, 1.5), _block(-0.5, -0.9, 0.5, 0.75, 0.7),
				_block(3.0, 0.5, 0.7, 0.9, 0.9), _block(-3.1, 0.6, 0.7, 0.85, 0.7), _block(4.7, -1.6, 1.2, 0.9, 1.8)]
	return [_block(-0.6, -2.4, 1.8, 0.86, 0.8), _block(-2.4, 2.1, 0.9, 0.7, 0.9)]


## The foot of the stairs. People walk around it, but you can walk up.
static func stair_foot(kind: int) -> AABB:
	var steps := _stairs(kind)
	if steps.is_empty():
		return AABB()
	var from: Vector3 = steps[0][0]
	var to: Vector3 = steps[0][1]
	var middle := (from + to) / 2.0
	var along_x := absf(to.x - from.x) > absf(to.z - from.z)
	return _block(middle.x, middle.z, absf(to.x - from.x) if along_x else 1.0, 1.0, 1.0 if along_x else absf(to.z - from.z))


static func _block(x: float, z: float, wide: float, tall: float, deep: float) -> AABB:
	return AABB(Vector3(x - wide / 2.0, 0, z - deep / 2.0), Vector3(wide, tall, deep))


## Each flight of stairs: from, to and width.
static func _stairs(kind: int) -> Array:
	match kind:
		Building.CABIN:
			return [[Vector3(2.45, FLOOR, -2.36), Vector3(-1.05, ATTIC, -2.36), 0.98]]
		Building.BARN:
			return [[Vector3(-3.58, FLOOR, 2.9), Vector3(-3.58, LOFT, -0.6), 1.0]]
		Building.RUIN:
			return [[Vector3(2.55, FLOOR, 2.0), Vector3(2.55, LOOKOUT, -1.9), 1.0], [Vector3(-2.55, LOOKOUT, -1.9), Vector3(-2.55, Building.SHAPES[3].y, 1.9), 1.0]]
	return []


## Floors upstairs, as boxes: middle of the top, and size.
static func _floors(kind: int) -> Array:
	var up := Building.SHAPES[3].y
	match kind:
		Building.CABIN:
			return [[Vector3(0, ATTIC, 0.51), Vector3(6.74, 0.14, 4.72)], [Vector3(-2.21, ATTIC, -2.36), Vector3(2.32, 0.14, 1.02)]]
		Building.BARN:
			return [[Vector3(0, LOFT, -2.24), Vector3(8.24, 0.14, 3.28)]]
		Building.RUIN:
			return [
				[Vector3(-0.51, LOOKOUT, 0), Vector3(5.12, 0.18, 6.14)], [Vector3(2.56, LOOKOUT, -2.49), Vector3(1.02, 0.18, 1.18)], [Vector3(2.56, LOOKOUT, 2.54), Vector3(1.02, 0.18, 1.08)],
				[Vector3(0.51, up, 0), Vector3(5.12, 0.18, 6.14)], [Vector3(-2.56, up, 2.49), Vector3(1.02, 0.18, 1.18)],
			]
	return []


## Each side of the roof: its lower edge, its upper edge, and how long it is.
static func _roof(kind: int) -> Array:
	var shape := Building.SHAPES[kind]
	var x := shape.x / 2.0
	match kind:
		Building.CABIN, Building.SMITHY:
			var rise := CABIN_RISE if kind == Building.CABIN else SMITHY_RISE
			var over := 0.5
			var sides := []
			for side: float in [-1.0, 1.0]:
				sides.append([Vector2(side * (x + over), shape.y - over * rise / x + 0.10), Vector2(0, shape.y + rise + 0.10), shape.z + 1.0])
			return sides
		Building.BARN:
			var sides := []
			for side: float in [-1.0, 1.0]:
				sides.append([Vector2(side * 4.72, 3.35), Vector2(side * 3.1, 5.75), shape.z + 1.0])
				sides.append([Vector2(side * 3.22, 5.66), Vector2(0, 7.05), shape.z + 1.0])
			return sides
	return []


## Everything only you can bump into or stand on: a place and a size for each box.
static func surfaces(kind: int) -> Array:
	var result := []
	for floor_part in _floors(kind):
		result.append([Transform3D(Basis.IDENTITY, floor_part[0] + Vector3.DOWN * floor_part[1].y / 2.0), floor_part[1]])
	for flight in _stairs(kind):
		var from: Vector3 = flight[0]
		var to: Vector3 = flight[1]
		var angle := Basis.looking_at((to - from).normalized())
		result.append([Transform3D(angle, (from + to) / 2.0 - angle.y * 0.08), Vector3(flight[2], 0.16, from.distance_to(to) + 0.1)])
	for side in _roof(kind):
		var slope: Vector2 = side[1] - side[0]
		var middle: Vector2 = (side[0] + side[1]) / 2.0
		result.append([Transform3D(Basis(Vector3.BACK, atan2(slope.y, slope.x)), Vector3(middle.x, middle.y, 0)), Vector3(slope.length(), 0.20, side[2])])
	var shape := Building.SHAPES[kind]
	match kind:
		Building.CABIN:  # The porch roof, and a rail around the stairs.
			var slope := Vector3(0, 2.45, 5.0) - Vector3(0, 3.05, 3.0)
			result.append([Transform3D(Basis(Vector3.RIGHT, -atan2(slope.y, slope.z)), Vector3(0, 2.75, 4.0)), Vector3(shape.x + 0.6, 0.14, slope.length())])
			result.append([Transform3D(Basis.IDENTITY, Vector3(1.2, ATTIC + 0.45, -1.83)), Vector3(4.4, 0.9, 0.06)])
		Building.BARN:
			result.append([Transform3D(Basis.IDENTITY, Vector3(0.6, LOFT + 0.45, -0.62)), Vector3(7.1, 0.9, 0.06)])
		Building.RUIN:
			result.append([Transform3D(Basis.IDENTITY, Vector3(-2.02, shape.y + 0.4, -0.55)), Vector3(0.06, 0.8, 4.8)])
			result.append([Transform3D(Basis.IDENTITY, Vector3(2.02, LOOKOUT + 0.4, 0.3)), Vector3(0.06, 0.8, 3.6)])
			for turn in 4:
				var angle := Basis(Vector3.UP, turn * PI / 2.0)
				result.append([Transform3D(angle, angle * Vector3(0, shape.y + 0.3, shape.z / 2.0)), Vector3(shape.x + WALL, 0.6, WALL)])
	return result


# --- Walls and roofs ---

enum Style { LOGS, PLANKS, STONE }


## A straight wall around its openings, each [middle, width, bottom, top].
static func _wall(kit: Kit, at: Vector3, angle: float, long: float, tall: float, openings: Array, color: Color, style: Style) -> void:
	var before := kit.place
	kit.place = before * Transform3D(Basis(Vector3.UP, angle), at)
	var look := "stone" if style == Style.STONE else ""
	var from := -long / 2.0
	for hole: Array in openings:
		var left: float = hole[0] - hole[1] / 2.0
		var right: float = hole[0] + hole[1] / 2.0
		_slab(kit, from, left, 0.0, tall, color, look)
		_slab(kit, left, right, 0.0, hole[2], color, look)
		_slab(kit, left, right, hole[3], tall, color, look)
		_frame(kit, hole, style)
		from = right
	_slab(kit, from, long / 2.0, 0.0, tall, color, look)
	if style == Style.LOGS:
		for i in int(tall / 0.29) + 1:
			var up := 0.15 + i * 0.29
			for run: Array in _clear_of(openings, long, up):
				kit.round_part(0.15, 0.15, run[1] - run[0], Vector3((run[0] + run[1]) / 2.0, up, 0), color.darkened(0.10 * ((i * 7 + int(angle)) % 3)), Vector3(0, 0, PI / 2.0), 10)
				for end: float in [run[0], run[1]]:
					if absf(end) > long / 2.0:
						kit.round_part(0.12, 0.12, 0.02, Vector3(end + 0.012 * signf(end), up, 0), Color(0.68, 0.53, 0.35), Vector3(0, 0, PI / 2.0), 10)
	elif style == Style.PLANKS:
		var count := roundi(long / 0.30)
		for i in count:
			var middle := -long / 2.0 + (i + 0.5) * long / count
			var shade := color.darkened(0.16 * ((i * 5) % 4) / 3.0)
			var open: Array = openings.filter(func(hole) -> bool: return absf(middle - hole[0]) < hole[1] / 2.0)
			var runs := [[0.0, tall]] if open.is_empty() else [[0.0, open[0][2]], [open[0][3], tall]]
			for run: Array in runs:
				if run[1] - run[0] > 0.1:
					for face: float in [-1.0, 1.0]:
						kit.box(Vector3(long / count - 0.025, run[1] - run[0], 0.05), Vector3(middle, (run[0] + run[1]) / 2.0, face * WALL / 2.0), shade)
	else:  # Bigger stones along the foot and around the corners.
		for run: Array in _clear_of(openings, long, 0.1):
			kit.box(Vector3(run[1] - run[0], 0.34, WALL + 0.16), Vector3((run[0] + run[1]) / 2.0, 0.17, 0), color.darkened(0.22), Vector3.ZERO, "stone")
	kit.place = before


static func _slab(kit: Kit, from: float, to: float, low: float, high: float, color: Color, look: String) -> void:
	if to - from > 0.02 and high - low > 0.02:
		kit.box(Vector3(to - from, high - low, WALL * (1.0 if look == "stone" else 0.7)), Vector3((from + to) / 2.0, (low + high) / 2.0, 0), color, Vector3.ZERO, look)


## Posts and a lintel, and for a window also a sill, bars, shutters and a flower box.
static func _frame(kit: Kit, hole: Array, style: Style) -> void:
	var deep := WALL + (0.16 if style == Style.LOGS else 0.12)
	var tall: float = hole[3] - hole[2]
	var middle: float = (hole[2] + hole[3]) / 2.0
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.13, tall + 0.06, deep), Vector3(hole[0] + side * hole[1] / 2.0, middle, 0), DARK)
	kit.box(Vector3(hole[1] + 0.36, 0.17, deep + 0.04), Vector3(hole[0], hole[3] + 0.06, 0), DARK)
	if hole[2] <= 0.0 or hole[1] < 0.7:
		return
	kit.box(Vector3(hole[1] + 0.30, 0.08, deep + 0.12), Vector3(hole[0], hole[2], 0), DARK)
	kit.box(Vector3(0.05, tall, 0.05), Vector3(hole[0], middle, 0), DARK)
	kit.box(Vector3(hole[1], 0.05, 0.05), Vector3(hole[0], middle, 0), DARK)


## A pair of shutters folded back against the outside of a wall. `out` is which way is outside.
static func _shutters(kit: Kit, at: Vector3, angle: float, hole: Array, out: float, color: Color) -> void:
	var before := kit.place
	kit.place = before * Transform3D(Basis(Vector3.UP, angle), at)
	var wide: float = hole[1] / 2.0
	for side: float in [-1.0, 1.0]:
		var x: float = hole[0] + side * (hole[1] / 2.0 + wide / 2.0 + 0.08)
		var middle := Vector3(x, (hole[2] + hole[3]) / 2.0, out * (WALL / 2.0 + 0.10))
		for i in 3:
			kit.box(Vector3(wide / 3.0 - 0.012, hole[3] - hole[2], 0.035), middle + Vector3.RIGHT * (i - 1) * wide / 3.0, color.darkened(0.08 * (i % 2)))
		for up: float in [-0.3, 0.3]:
			kit.box(Vector3(wide, 0.07, 0.03), middle + Vector3(0, up * (hole[3] - hole[2]), out * 0.03), color.darkened(0.25))
	kit.box(Vector3(hole[1] + 0.1, 0.18, 0.22), Vector3(hole[0], hole[2] - 0.13, out * (WALL / 2.0 + 0.18)), PLANK.darkened(0.2))
	for i in 7:
		var spot := Vector3(hole[0] + (i - 3) * hole[1] / 7.0, hole[2] + 0.02 + 0.03 * (i % 2), out * (WALL / 2.0 + 0.18 + 0.04 * (i % 3 - 1)))
		kit.box(Vector3(0.11, 0.14, 0.11), spot, Color(0.24, 0.36, 0.15), Vector3(0.3 * i, i, 0))
		kit.box(Vector3.ONE * 0.075, spot + Vector3.UP * 0.10, [Color(0.80, 0.25, 0.20), Color(0.90, 0.72, 0.25), Color(0.62, 0.34, 0.62)][i % 3], Vector3(i, 0.6, i), "plain")
	kit.place = before


## The stretches of a wall at one height that have no opening in them.
static func _clear_of(openings: Array, long: float, height: float) -> Array:
	var from := -long / 2.0 - 0.20
	var result := []
	for hole: Array in openings:
		if height > hole[2] - 0.1 and height < hole[3] + 0.1:
			result.append([from, hole[0] - hole[1] / 2.0])
			from = hole[0] + hole[1] / 2.0
	result.append([from, long / 2.0 + 0.20])
	return result


static func _cover(kit: Kit, kind: int, version: int, rows: int, mossy: float) -> void:
	var color: Color = ROOFS[kind][version]
	var number := 0
	for side in _roof(kind):
		number += 1
		kit.shingles(side[0], side[1], side[2], rows, color, version * 10 + number, mossy)
		for end: float in [-1.0, 1.0]:  # Boards along the edge.
			var z: float = end * side[2] / 2.0
			kit.beam(Vector3(side[0].x, side[0].y, z), Vector3(side[1].x, side[1].y, z), Vector2(0.07, 0.24), DARK)
		kit.beam(Vector3(side[0].x, side[0].y - 0.05, -side[2] / 2.0), Vector3(side[0].x, side[0].y - 0.05, side[2] / 2.0), Vector2(0.10, 0.12), DARK)


## A stone chimney with a wider top.
static func _chimney(kit: Kit, at: Vector3, wide: Vector2, top: float) -> void:
	kit.box(Vector3(wide.x, top - at.y, wide.y), Vector3(at.x, (top + at.y) / 2.0, at.z), ROCK, Vector3.ZERO, "stone")
	kit.box(Vector3(wide.x + 0.18, 0.20, wide.y + 0.18), Vector3(at.x, top - 0.05, at.z), ROCK.darkened(0.15), Vector3.ZERO, "stone")
	kit.box(Vector3(wide.x - 0.25, 0.05, wide.y - 0.25), Vector3(at.x, top + 0.06, at.z), Color(0.06, 0.06, 0.06), Vector3.ZERO, "plain")


static func _table(kit: Kit, block: AABB, color: Color) -> void:
	var at := Vector3(block.get_center().x, 0, block.get_center().z)
	var big := block.size
	for i in 4:
		kit.box(Vector3(big.x, 0.06, big.z / 4.0 - 0.012), at + Vector3(0, big.y - 0.03, (i - 1.5) * big.z / 4.0), color.darkened(0.07 * (i % 2)))
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			kit.box(Vector3(0.10, big.y - 0.05, 0.10), at + Vector3(x * (big.x / 2.0 - 0.12), big.y / 2.0, z * (big.z / 2.0 - 0.11)), color.darkened(0.25))
		kit.box(Vector3(0.06, 0.08, big.z - 0.2), at + Vector3(x * (big.x / 2.0 - 0.12), 0.25, 0), color.darkened(0.25))


static func _stool(kit: Kit, at: Vector3, color: Color) -> void:
	kit.round_part(0.21, 0.21, 0.06, at + Vector3.UP * 0.46, color, Vector3.ZERO, 12)
	for i in 3:
		var out := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 3.0)
		kit.beam(at + out * 0.20, at + out * 0.10 + Vector3.UP * 0.44, Vector2(0.05, 0.05), color.darkened(0.2))


static func _candle(kit: Kit, at: Vector3) -> void:
	kit.round_part(0.07, 0.08, 0.03, at + Vector3.UP * 0.015, Color(0.55, 0.42, 0.20))
	kit.round_part(0.025, 0.028, 0.13, at + Vector3.UP * 0.09, LINEN, Vector3.ZERO, 8)


static func _bed(kit: Kit, block: AABB, blanket: Color) -> void:
	var at := block.position + Vector3(block.size.x / 2.0, 0, 0)
	var long := block.size.z
	var wide := block.size.x
	for end: float in [0.04, long - 0.04]:
		kit.box(Vector3(wide, 0.85 if end < 1.0 else 0.6, 0.08), at + Vector3(0, 0.42 if end < 1.0 else 0.3, end), DARK.lightened(0.12))
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.07, 0.18, long), at + Vector3(side * (wide / 2.0 - 0.03), 0.30, long / 2.0), DARK.lightened(0.08))
	kit.box(Vector3(wide - 0.12, 0.20, long - 0.14), at + Vector3(0, 0.42, long / 2.0), LINEN)
	kit.box(Vector3(wide - 0.04, 0.10, long * 0.62), at + Vector3(0, 0.52, long * 0.66), blanket)
	kit.box(Vector3(wide - 0.02, 0.07, 0.16), at + Vector3(0, 0.55, long * 0.36), blanket.lightened(0.25))
	kit.box(Vector3(wide - 0.35, 0.12, 0.34), at + Vector3(0, 0.56, 0.28), LINEN, Vector3(0.12, 0, 0))


static func _chest(kit: Kit, at: Vector3, turn: float) -> void:
	var before := kit.place
	kit.place = before * Transform3D(Basis(Vector3.UP, turn), at)
	kit.box(Vector3(0.80, 0.36, 0.46), Vector3(0, 0.18, 0), PLANK.darkened(0.15))
	kit.round_part(0.23, 0.23, 0.80, Vector3(0, 0.36, 0), PLANK.darkened(0.05), Vector3(0, 0, PI / 2.0), 12)
	for x: float in [-0.30, 0.30]:
		kit.box(Vector3(0.06, 0.38, 0.48), Vector3(x, 0.19, 0), IRON)
		kit.round_part(0.24, 0.24, 0.06, Vector3(x, 0.36, 0), IRON, Vector3(0, 0, PI / 2.0), 12)
	kit.box(Vector3(0.10, 0.13, 0.04), Vector3(0, 0.33, 0.25), Color(0.62, 0.47, 0.20))
	kit.place = before


## A shelf on a wall with jars, books and bowls. It hangs along x and faces +Z.
static func _shelf(kit: Kit, at: Vector3, angle: float, wide: float, boards: int, seed_of: int) -> void:
	var before := kit.place
	kit.place = before * Transform3D(Basis(Vector3.UP, angle), at)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_of
	for board in boards:
		var up := board * 0.42
		kit.box(Vector3(wide, 0.045, 0.26), Vector3(0, up, 0.13), PLANK)
		for side: float in [-1.0, 1.0]:
			kit.beam(Vector3(side * wide * 0.42, up - 0.18, 0.02), Vector3(side * wide * 0.42, up - 0.02, 0.22), Vector2(0.04, 0.04), DARK)
		var x := -wide / 2.0 + 0.10
		while x < wide / 2.0 - 0.10:
			var pick := rng.randf()
			var color := Color.from_hsv(rng.randf_range(0.0, 0.12), rng.randf_range(0.3, 0.6), rng.randf_range(0.3, 0.6))
			if pick < 0.35:  # Books.
				for i in 4:
					var tall := rng.randf_range(0.18, 0.26)
					kit.box(Vector3(0.04, tall, 0.17), Vector3(x + i * 0.045, up + 0.02 + tall / 2.0, 0.13), Color.from_hsv(rng.randf(), 0.45, 0.42), Vector3.ZERO, "plain")
				x += 0.24
			elif pick < 0.75:
				kit.round_part(0.05, 0.07, 0.17, Vector3(x + 0.05, up + 0.11, 0.13), color, Vector3.ZERO, 10)
				kit.round_part(0.055, 0.055, 0.03, Vector3(x + 0.05, up + 0.21, 0.13), LINEN, Vector3.ZERO, 10)
				x += 0.17
			else:
				kit.round_part(0.10, 0.05, 0.08, Vector3(x + 0.08, up + 0.065, 0.13), color, Vector3.ZERO, 12)
				x += 0.24
	kit.place = before


# --- The cabin: a porch, a hearth, and a bedroom under the roof ---

static func _cabin(kit: Kit, version: int) -> void:
	var shape := Building.SHAPES[Building.CABIN]
	var x := shape.x / 2.0
	var z := shape.z / 2.0
	var tall := shape.y
	var color: Color = WALLS[0][version]
	var shutter: Color = [Color(0.20, 0.33, 0.35), Color(0.45, 0.20, 0.14), Color(0.28, 0.36, 0.20)][version]
	var back := [-1.9, 1.1, 1.25, 2.05]
	var side_hole := [0.3, 1.0, 1.2, 2.05]
	kit.box(Vector3(shape.x + 0.35, 0.70, shape.z + 0.35), Vector3(0, FLOOR - 0.36, 0), ROCK, Vector3.ZERO, "stone")
	_wall(kit, Vector3(0, 0, z), 0.0, shape.x, tall, [[-2.35, 0.95, 1.15, 2.0], [0.0, 2.2, 0.0, 2.35], [2.35, 0.95, 1.15, 2.0]], color, Style.LOGS)
	_wall(kit, Vector3(0, 0, -z), 0.0, shape.x, tall, [back], color, Style.LOGS)
	_wall(kit, Vector3(-x, 0, 0), PI / 2.0, shape.z, tall, [side_hole], color, Style.LOGS)
	_wall(kit, Vector3(x, 0, 0), PI / 2.0, shape.z, tall, [], color, Style.LOGS)
	_shutters(kit, Vector3(0, 0, -z), 0.0, back, -1.0, shutter)
	_shutters(kit, Vector3(-x, 0, 0), PI / 2.0, side_hole, -1.0, shutter)
	for end: float in [-1.0, 1.0]:
		kit.gable(Vector3(shape.x, CABIN_RISE, WALL * 0.7), Vector3(0, tall + CABIN_RISE / 2.0, end * z), color.darkened(0.12))
		for i in 21:
			var at := (i - 10) * shape.x / 21.0
			var up := CABIN_RISE * (1.0 - absf(at) / x) - 0.10
			if up > 0.15 and (absf(at) > 0.62 or up < 0.5):
				kit.box(Vector3(shape.x / 21.0 - 0.02, up, 0.05), Vector3(at, tall + up / 2.0, end * (z + WALL * 0.35)), color.lightened(0.05).darkened(0.12 * (i % 3) / 2.0))
		kit.box(Vector3(1.35, 0.10, 0.18), Vector3(0, tall + 0.36, end * (z + 0.12)), DARK)
		kit.box(Vector3(1.35, 0.12, 0.18), Vector3(0, tall + 1.50, end * (z + 0.12)), DARK)
		for side: float in [-0.60, 0.0, 0.60]:
			kit.box(Vector3(0.07 if side == 0.0 else 0.12, 1.1, 0.16), Vector3(side, tall + 0.93, end * (z + 0.12)), DARK)
	_cover(kit, Building.CABIN, version, 11, [0.10, 0.04, 0.22][version])
	kit.beam(Vector3(0, tall + CABIN_RISE + 0.24, -z - 0.55), Vector3(0, tall + CABIN_RISE + 0.24, z + 0.55), Vector2(0.28, 0.12), DARK)
	_chimney(kit, Vector3(x + 0.42, -0.2, 0.6), Vector2(0.72, 1.3), tall + 0.6)
	_chimney(kit, Vector3(x + 0.42, tall + 0.4, 0.6), Vector2(0.62, 0.86), tall + CABIN_RISE + 0.7)
	# The porch.
	for i in 8:
		kit.box(Vector3(shape.x + 0.1, 0.07, 0.205), Vector3(0, FLOOR - 0.02, z + 0.27 + i * 0.215), PLANK.darkened(0.08 * (i % 3)))
	kit.box(Vector3(2.6, 0.10, 0.36), Vector3(0, -0.02, z + 2.0), ROCK, Vector3.ZERO, "stone")
	for post: float in [-3.3, -1.4, 1.4, 3.3]:
		kit.box(Vector3(0.16, 2.5, 0.16), Vector3(post, 1.25, z + 1.55), DARK.lightened(0.10))
		for side: float in [-1.0, 1.0]:
			if absf(post + side * 0.4) < 3.4:
				kit.beam(Vector3(post, 2.05, z + 1.55), Vector3(post + side * 0.42, 2.46, z + 1.55), Vector2(0.09, 0.09), DARK.lightened(0.10))
	kit.beam(Vector3(-3.7, 2.52, z + 1.55), Vector3(3.7, 2.52, z + 1.55), Vector2(0.16, 0.18), DARK.lightened(0.06))
	for side: float in [-1.0, 1.0]:
		kit.fence(Vector3(side * 1.4, FLOOR, z + 1.55), Vector3(side * 3.3, FLOOR, z + 1.55), 0.85, PLANK)
		kit.fence(Vector3(side * 3.3, FLOOR, z + 0.2), Vector3(side * 3.3, FLOOR, z + 1.55), 0.85, PLANK)
	var before := kit.place
	kit.place = before * Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(0, 0, z + 1.0))
	kit.shingles(Vector2(1.0, 2.53), Vector2(-1.0, 3.13), shape.x + 0.7, 6, ROOFS[0][version], 77 + version, 0.10)
	kit.place = before
	# Around it.
	kit.firewood(Vector3(-x - 0.42, 0, 0.0), 2.5, 5)
	kit.barrel(Vector3(-2.7, FLOOR, z + 0.55), PLANK)
	kit.crate(Vector3(2.75, FLOOR, z + 0.55), 0.50, 0.3, PLANK)
	kit.box(Vector3(1.0, 0.05, 0.34), Vector3(2.0, 0.55, z + 0.38), PLANK)  # A bench.
	for side: float in [-0.4, 0.4]:
		kit.box(Vector3(0.07, 0.45, 0.30), Vector3(2.0 + side, 0.32, z + 0.38), DARK)
	kit.round_part(0.30, 0.34, 0.42, Vector3(-4.6, 0.20, 2.2), Color(0.42, 0.32, 0.21), Vector3.ZERO, 12)  # A chopping block, axe left in it.
	kit.beam(Vector3(-4.55, 0.45, 2.2), Vector3(-4.15, 0.95, 2.35), Vector2(0.04, 0.04), PLANK)
	kit.box(Vector3(0.20, 0.16, 0.035), Vector3(-4.58, 0.46, 2.19), STEEL, Vector3(0, -0.35, 0.8))
	kit.box(Vector3(1.0, 0.05, 0.5), Vector3(0, FLOOR + 0.03, z + 0.45), Color(0.45, 0.36, 0.24))  # A doormat.
	# The door, standing open.
	kit.place = before * Transform3D(Basis(Vector3.UP, -1.75), Vector3(1.0, 0, z - 0.17))
	_door(kit, 1.05, 2.25, Color(0.36, 0.25, 0.16))
	kit.place = before


## A plank door hung at the origin, reaching along -X.
static func _door(kit: Kit, wide: float, tall: float, color: Color) -> void:
	for i in 5:
		kit.box(Vector3(wide / 5.0 - 0.01, tall, 0.06), Vector3(-(i + 0.5) * wide / 5.0, FLOOR + tall / 2.0, 0), color.darkened(0.07 * (i % 2)))
	for up: float in [0.25, 0.80]:
		kit.box(Vector3(wide * 0.9, 0.08, 0.075), Vector3(-wide * 0.46, tall * up, 0), IRON)
	kit.round_part(0.05, 0.05, 0.11, Vector3(-wide + 0.12, tall * 0.48, 0), Color(0.62, 0.47, 0.20), Vector3(PI / 2.0, 0, 0), 10)


static func _in_cabin(kit: Kit, version: int) -> void:
	var z := Building.SHAPES[0].z / 2.0
	var blanket: Color = [Color(0.55, 0.22, 0.18), Color(0.22, 0.32, 0.45), Color(0.34, 0.42, 0.24)][version]
	_boards(kit, Vector3(0, FLOOR, 0), Vector2(6.7, 5.7), PLANK.lightened(0.04))
	for floor_part in _floors(Building.CABIN):
		_boards(kit, floor_part[0], Vector2(floor_part[1].x, floor_part[1].z), PLANK)
	for i in 5:  # Beams under the floor above.
		kit.box(Vector3(0.14, 0.18, 4.6), Vector3((i - 2) * 1.45, ATTIC - 0.20, 0.5), DARK)
	kit.stairs(_stairs(0)[0][0], _stairs(0)[0][1], 0.98, PLANK, 1.0)
	kit.fence(Vector3(-0.9, ATTIC, -1.83), Vector3(3.3, ATTIC, -1.83), 0.85, PLANK)
	var blocks := obstacles(Building.CABIN)
	_table(kit, blocks[0], PLANK)
	_candle(kit, Vector3(-2.8, 0.86, -2.4))
	_stool(kit, Vector3(-2.2, FLOOR, -1.6), PLANK)
	_stool(kit, Vector3(-1.2, FLOOR, -1.75), PLANK)
	_bed(kit, AABB(Vector3(-3.3, FLOOR, 0.45), Vector3(1.1, 0.6, 2.1)), blanket)
	kit.round_part(1.05, 1.05, 0.02, Vector3(0.5, FLOOR + 0.012, 0.7), blanket.darkened(0.15), Vector3.ZERO, 36, "plain")
	kit.round_part(0.80, 0.80, 0.025, Vector3(0.5, FLOOR + 0.013, 0.7), LINEN.darkened(0.35), Vector3.ZERO, 36, "plain")
	kit.round_part(0.55, 0.55, 0.03, Vector3(0.5, FLOOR + 0.014, 0.7), blanket, Vector3.ZERO, 36, "plain")
	# The hearth.
	for side: float in [-0.52, 0.52]:
		kit.box(Vector3(0.62, 1.15, 0.26), Vector3(3.05, 0.57, 0.6 + side), ROCK, Vector3.ZERO, "stone")
	kit.box(Vector3(0.10, 1.15, 0.9), Vector3(3.32, 0.57, 0.6), Color(0.10, 0.09, 0.09), Vector3.ZERO, "grain")
	kit.box(Vector3(0.80, 0.14, 1.5), Vector3(2.98, 1.22, 0.6), DARK)
	kit.box(Vector3(0.52, 1.35, 1.0), Vector3(3.10, 1.95, 0.6), ROCK, Vector3.ZERO, "stone")
	kit.box(Vector3(0.95, 0.06, 1.5), Vector3(2.80, FLOOR + 0.02, 0.6), ROCK.darkened(0.2), Vector3.ZERO, "stone")
	for i in 4:
		kit.round_part(0.055, 0.055, 0.60, Vector3(3.05 - 0.05 * (i % 2), 0.20 + 0.09 * (i / 2), 0.6 + (i % 2 - 0.5) * 0.16), Color(0.20, 0.14, 0.10), Vector3(PI / 2.0, 0.3 * (i - 1.5), 0), 7)
	kit.round_part(0.17, 0.13, 0.20, Vector3(3.0, 0.62, 0.6), IRON, Vector3.ZERO, 12)
	_candle(kit, Vector3(2.95, 1.29, 0.2))
	_candle(kit, Vector3(2.95, 1.29, 1.0))
	kit.round_part(0.09, 0.06, 0.24, Vector3(2.95, 1.41, 0.62), Color(0.30, 0.42, 0.50), Vector3.ZERO, 12)
	_shelf(kit, Vector3(-3.36, 1.45, -1.55), PI / 2.0, 1.2, 2, 5 + version)
	kit.crate(Vector3(0.15, FLOOR, -2.45), 0.55, 0.12, PLANK)
	kit.barrel(Vector3(-0.55, FLOOR, -2.5), PLANK.darkened(0.1), 0.80)
	# Upstairs.
	_bed(kit, AABB(Vector3(-2.6, ATTIC, 0.6), Vector3(1.1, 0.6, 2.05)), blanket.lightened(0.1))
	_chest(kit, Vector3(-0.9, ATTIC, 2.45), 0.0)
	kit.crate(Vector3(2.4, ATTIC, 2.3), 0.5, 0.4, PLANK)
	kit.crate(Vector3(2.1, ATTIC, 1.6), 0.38, 1.0, PLANK.darkened(0.1))
	kit.box(Vector3(1.7, 0.02, 2.4), Vector3(0.3, ATTIC + 0.012, 0.6), blanket.darkened(0.25), Vector3.ZERO, "plain")
	for i in 5:  # Rafters.
		var at := (i - 2) * 1.35
		for side: float in [-1.0, 1.0]:
			kit.beam(Vector3(side * 3.4, 3.35, at), Vector3(0, 3.4 + CABIN_RISE - 0.12, at), Vector2(0.10, 0.14), DARK)
		kit.beam(Vector3(-1.1, 5.55, at), Vector3(1.1, 5.55, at), Vector2(0.10, 0.12), DARK)


static func _boards(kit: Kit, top: Vector3, wide: Vector2, color: Color) -> void:
	var count := roundi(wide.y / 0.26)
	kit.box(Vector3(wide.x, 0.05, wide.y), top + Vector3.DOWN * 0.09, color.darkened(0.45))
	for i in count:
		kit.box(Vector3(wide.x, 0.07, wide.y / count - 0.012), top + Vector3(0, -0.035, (i + 0.5) * wide.y / count - wide.y / 2.0), color.darkened(0.05 * ((i * 5) % 4)))


# --- The barn: big doors, a hayloft, and a weather vane ---

## How high the barn's ends reach at this distance from the middle.
static func _barn_top(x: float) -> float:
	x = absf(x)
	return lerpf(6.95, 5.6, x / 3.1) if x < 3.1 else lerpf(5.6, 3.9, (x - 3.1) / 1.15)


static func _barn(kit: Kit, version: int) -> void:
	var shape := Building.SHAPES[Building.BARN]
	var x := shape.x / 2.0
	var z := shape.z / 2.0
	var color: Color = WALLS[1][version]
	var trim := Color(0.80, 0.77, 0.70) if version < 2 else DARK
	kit.box(Vector3(shape.x + 0.25, 0.66, shape.z + 0.25), Vector3(0, FLOOR - 0.34, 0), ROCK, Vector3.ZERO, "stone")
	_wall(kit, Vector3(0, 0, z), 0.0, shape.x, shape.y, [[0.0, 3.4, 0.0, 2.9]], color, Style.PLANKS)
	_wall(kit, Vector3(0, 0, -z), 0.0, shape.x, shape.y, [[0.0, 1.1, 1.2, 2.0]], color, Style.PLANKS)
	for side: float in [-1.0, 1.0]:
		_wall(kit, Vector3(side * x, 0, 0), PI / 2.0, shape.z, shape.y, [[-1.9, 1.0, 1.1, 1.9], [1.9, 1.0, 1.1, 1.9]], color, Style.PLANKS)
	for end: float in [-1.0, 1.0]:  # The ends, up to the bend in the roof.
		var count := 28
		for i in count:
			var at := (i + 0.5) * shape.x / count - x
			var up := _barn_top(at) - shape.y
			var is_door := absf(at) < 0.75
			var low := 1.55 if is_door else 0.0
			if up - low > 0.05:
				kit.box(Vector3(shape.x / count - 0.02, up - low, WALL), Vector3(at, shape.y + (up + low) / 2.0, end * z), color.darkened(0.16 * ((i * 5) % 4) / 3.0))
		kit.box(Vector3(1.5, 1.5, 0.10), Vector3(0, shape.y + 0.78, end * z), color.darkened(0.45))
		for side: float in [-0.75, 0.75]:
			kit.box(Vector3(0.12, 1.62, WALL + 0.10), Vector3(side, shape.y + 0.78, end * z), trim)
		for up: float in [0.0, 1.56]:
			kit.box(Vector3(1.62, 0.12, WALL + 0.10), Vector3(0, shape.y + up, end * z), trim)
		for side: float in [-1.0, 1.0]:
			kit.beam(Vector3(-0.7 * side, shape.y + 0.06, end * (z + 0.08)), Vector3(0.7 * side, shape.y + 1.5, end * (z + 0.08)), Vector2(0.10, 0.05), trim)
			kit.box(Vector3(0.20, shape.y + 0.2, 0.20), Vector3(side * x, shape.y / 2.0, end * z), trim)
		kit.box(Vector3(shape.x + 0.1, 0.16, WALL + 0.10), Vector3(0, shape.y - 0.10, end * z), trim)
	_cover(kit, Building.BARN, version, 6, [0.05, 0.16, 0.02][version])
	# The big doors, slid open along the front.
	for side: float in [-1.0, 1.0]:
		var middle := Vector3(side * 2.62, 1.48, z + 0.24)
		for i in 6:
			kit.box(Vector3(0.265, 2.75, 0.05), middle + Vector3((i - 2.5) * 0.275, 0, 0), color.lightened(0.05).darkened(0.05 * (i % 3)))
		for up: float in [-1.30, 0.0, 1.30]:
			kit.box(Vector3(1.66, 0.14, 0.06), middle + Vector3(0, up, 0.05), trim)
		for edge: float in [-0.76, 0.76]:
			kit.box(Vector3(0.14, 2.75, 0.06), middle + Vector3(edge, 0, 0.05), trim)
		for half: float in [-0.65, 0.65]:
			kit.beam(middle + Vector3(-0.72 * side, half - 0.60, 0.06), middle + Vector3(0.72 * side, half + 0.60, 0.06), Vector2(0.12, 0.04), trim)
	kit.box(Vector3(7.2, 0.08, 0.10), Vector3(0, 2.98, z + 0.26), IRON)
	# A hoist over the loft door.
	kit.beam(Vector3(0, 5.75, z - 0.2), Vector3(0, 5.75, z + 1.25), Vector2(0.16, 0.18), DARK)
	kit.round_part(0.14, 0.14, 0.08, Vector3(0, 5.52, z + 1.1), IRON, Vector3(0, 0, PI / 2.0), 12)
	kit.beam(Vector3(0, 5.45, z + 1.1), Vector3(0, 3.6, z + 1.1), Vector2(0.03, 0.03), Color(0.62, 0.52, 0.34))
	kit.round_part(0.07, 0.03, 0.14, Vector3(0, 3.55, z + 1.1), IRON)
	# A small tower on the ridge, with a weather vane.
	kit.box(Vector3(1.1, 0.95, 1.1), Vector3(0, 7.30, 0), color)
	for side in 4:
		var before := kit.place
		kit.place = before * Transform3D(Basis(Vector3.UP, side * PI / 2.0), Vector3(0, 7.30, 0))
		for i in 4:
			kit.box(Vector3(0.8, 0.05, 0.10), Vector3(0, -0.15 + i * 0.15, 0.56), trim.darkened(0.25), Vector3(0.6, 0, 0))
		kit.place = before
	kit.round_part(0.02, 0.98, 0.65, Vector3(0, 8.08, 0), ROOFS[1][version], Vector3(0, PI / 4.0, 0), 4)
	kit.round_part(0.02, 0.02, 0.9, Vector3(0, 8.75, 0), IRON)
	kit.beam(Vector3(-0.45, 8.85, 0.2), Vector3(0.45, 8.85, -0.2), Vector2(0.03, 0.03), IRON)
	kit.box(Vector3(0.36, 0.26, 0.02), Vector3(-0.28, 9.0, 0.12), IRON, Vector3(0, 0.42, 0))
	# Around it: a trough, a wheel, and hay.
	var trough := Vector3(-x - 0.5, 0, -1.2)
	kit.box(Vector3(0.62, 0.08, 2.1), trough + Vector3.UP * 0.30, PLANK)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.07, 0.38, 2.1), trough + Vector3(side * 0.31, 0.46, 0), PLANK, Vector3(0, 0, -side * 0.16))
		kit.box(Vector3(0.70, 0.62, 0.08), trough + Vector3(0, 0.31, side * 0.98), DARK)
	kit.box(Vector3(0.50, 0.02, 1.9), trough + Vector3.UP * 0.55, Color(0.18, 0.30, 0.36), Vector3.ZERO, "plain")
	_wheel(kit, Vector3(x + 0.30, 0.62, 0.2), Vector3(0, PI / 2.0, 0.18), 0.62)
	_bale(kit, Vector3(x + 0.75, 0, -2.6), 0.2)
	_bale(kit, Vector3(x + 0.80, 0, -1.5), -0.1)
	_bale(kit, Vector3(x + 0.75, 0.52, -2.1), 0.5)


static func _bale(kit: Kit, at: Vector3, turn: float) -> void:
	kit.box(Vector3(0.55, 0.52, 1.0), at + Vector3.UP * 0.26, HAY.darkened(0.06), Vector3(0, turn, 0))
	for side: float in [-0.25, 0.25]:
		kit.box(Vector3(0.565, 0.535, 0.03), at + Vector3.UP * 0.26 + Vector3(sin(turn), 0, cos(turn)) * side, Color(0.42, 0.30, 0.17), Vector3(0, turn, 0))


static func _wheel(kit: Kit, at: Vector3, turn: Vector3, wide: float) -> void:
	var before := kit.place
	kit.place = before * Transform3D(Basis.from_euler(turn), at)
	for i in 12:
		var a := i * TAU / 12.0
		var b := (i + 1) * TAU / 12.0
		kit.beam(Vector3(cos(a), sin(a), 0) * wide, Vector3(cos(b), sin(b), 0) * wide, Vector2(0.08, 0.08), PLANK.darkened(0.1))
		if i % 2 == 0:
			kit.beam(Vector3.ZERO, Vector3(cos(a), sin(a), 0) * wide, Vector2(0.05, 0.05), PLANK)
	kit.round_part(0.10, 0.10, 0.16, Vector3.ZERO, IRON, Vector3(PI / 2.0, 0, 0), 10)
	kit.place = before


static func _in_barn(kit: Kit, version: int) -> void:
	var shape := Building.SHAPES[Building.BARN]
	var z := shape.z / 2.0
	kit.box(Vector3(shape.x - 0.3, 0.03, shape.z - 0.3), Vector3(0, FLOOR, 0), Color(0.40, 0.32, 0.22))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4 + version
	for i in 90:
		kit.box(Vector3(rng.randf_range(0.3, 0.7), 0.012, 0.03), Vector3(rng.randf_range(-3.9, 3.9), FLOOR + 0.022, rng.randf_range(-3.7, 3.7)), HAY.darkened(rng.randf_range(0.0, 0.3)), Vector3(0, rng.randf() * TAU, 0))
	_boards(kit, _floors(1)[0][0], Vector2(8.2, 3.28), PLANK)
	for i in 4:
		kit.box(Vector3(8.2, 0.18, 0.14), Vector3(0, LOFT - 0.22, -3.6 + i * 0.95), DARK)
	for x: float in [-2.6, 1.0, 3.9]:  # Posts that carry the loft.
		kit.box(Vector3(0.20, LOFT - 0.1, 0.20), Vector3(x, LOFT / 2.0, -0.68), DARK)
		for side: float in [-1.0, 1.0]:
			kit.beam(Vector3(x, 2.0, -0.68), Vector3(x + side * 0.5, LOFT - 0.2, -0.68), Vector2(0.10, 0.10), DARK)
	kit.stairs(_stairs(1)[0][0], _stairs(1)[0][1], 1.0, PLANK, 1.0)
	kit.fence(Vector3(-2.95, LOFT, -0.62), Vector3(4.05, LOFT, -0.62), 0.85, PLANK)
	_table(kit, obstacles(Building.BARN)[0], PLANK)
	for at: Array in [[Vector3(3.0, 0.1, 1.2), 0.0], [Vector3(3.05, 0.1, 2.3), 0.05], [Vector3(3.6, 0.1, 1.2), 0.0], [Vector3(3.62, 0.1, 2.3), -0.05], [Vector3(3.3, 0.62, 1.7), 0.1],
			[Vector3(1.6, 0.1, -3.3), PI / 2.0], [Vector3(2.0, LOFT, -3.3), 0.1], [Vector3(2.7, LOFT, -3.25), -0.05], [Vector3(3.3, LOFT, -3.3), 0.0], [Vector3(2.4, LOFT + 0.52, -3.3), 0.3], [Vector3(3.0, LOFT, -2.1), 1.3], [Vector3(-2.2, LOFT, -3.2), 0.2]]:
		_bale(kit, at[0], at[1])
	kit.fence(Vector3(2.35, 0.1, -1.6), Vector3(4.05, 0.1, -1.6), 1.05, PLANK)  # A stall.
	for i in 3:
		kit.barrel(Vector3(-3.7, 0.1, -3.4 + i * 0.68), PLANK.darkened(0.08 * i))
	_wheel(kit, Vector3(-2.9, 0.72, -3.72), Vector3(-0.12, 0, 0), 0.60)
	# Tools hanging by the door.
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(1.5, 0.10, 0.06), Vector3(side * 2.9, 1.85, z - 0.18), DARK)
		for i in 4:
			var at := Vector3(side * 2.9 + (i - 1.5) * 0.36, 1.85, z - 0.24)
			kit.beam(at, at + Vector3.DOWN * 1.45, Vector2(0.035, 0.035), PLANK)
			kit.box([Vector3(0.24, 0.05, 0.03), Vector3(0.16, 0.26, 0.02), Vector3(0.30, 0.03, 0.03), Vector3(0.05, 0.22, 0.03)][i], at + Vector3.DOWN * 1.45, IRON.lightened(0.2))
	for i in 5:  # Rafters.
		var at := (i - 2) * 1.85
		for side: float in [-1.0, 1.0]:
			kit.beam(Vector3(side * 4.15, 3.6, at), Vector3(side * 3.05, 5.45, at), Vector2(0.12, 0.16), DARK)
			kit.beam(Vector3(side * 3.05, 5.45, at), Vector3(0, 6.80, at), Vector2(0.12, 0.16), DARK)
		kit.beam(Vector3(-3.05, 5.42, at), Vector3(3.05, 5.42, at), Vector2(0.12, 0.14), DARK)


# --- The smithy: a forge under a hood, an anvil, and racks of metal ---

static func _smithy(kit: Kit, version: int) -> void:
	var shape := Building.SHAPES[Building.SMITHY]
	var x := shape.x / 2.0
	var z := shape.z / 2.0
	var color: Color = WALLS[2][version]
	var hole := [0.5, 1.0, 1.05, 1.9]
	kit.box(Vector3(shape.x + 0.3, 0.68, shape.z + 0.3), Vector3(0, FLOOR - 0.35, 0), color.darkened(0.2), Vector3.ZERO, "stone")
	_wall(kit, Vector3(0, 0, z), 0.0, shape.x, shape.y, [[0.0, 3.0, 0.0, 2.35]], color, Style.STONE)
	_wall(kit, Vector3(0, 0, -z), 0.0, shape.x, shape.y, [[1.4, 1.2, 1.25, 2.05]], color, Style.STONE)
	_wall(kit, Vector3(-x, 0, 0), PI / 2.0, shape.z, shape.y, [[-1.2, 0.9, 1.05, 1.9]], color, Style.STONE)
	_wall(kit, Vector3(x, 0, 0), PI / 2.0, shape.z, shape.y, [hole], color, Style.STONE)
	_shutters(kit, Vector3(x, 0, 0), PI / 2.0, hole, 1.0, Color(0.30, 0.22, 0.16))
	for end: float in [-1.0, 1.0]:
		kit.gable(Vector3(shape.x, SMITHY_RISE, WALL), Vector3(0, shape.y + SMITHY_RISE / 2.0, end * z), Color(0.72, 0.66, 0.55), "grain")
		kit.beam(Vector3(-x, shape.y + 0.05, end * (z + 0.10)), Vector3(x, shape.y + 0.05, end * (z + 0.10)), Vector2(0.10, 0.20), DARK)
		kit.beam(Vector3(0, shape.y, end * (z + 0.10)), Vector3(0, shape.y + SMITHY_RISE - 0.1, end * (z + 0.10)), Vector2(0.18, 0.10), DARK)
		for side: float in [-1.0, 1.0]:
			kit.beam(Vector3(side * 1.9, shape.y + 0.1, end * (z + 0.10)), Vector3(side * 0.05, shape.y + SMITHY_RISE * 0.72, end * (z + 0.10)), Vector2(0.14, 0.08), DARK)
			for up in 7:  # Bigger stones at the corners, long and short by turns.
				kit.box(Vector3(0.52 if up % 2 else 0.36, 0.38, 0.36 if up % 2 else 0.52), Vector3(side * x, 0.2 + up * 0.40, end * z), color.darkened(0.14), Vector3.ZERO, "grain")
	_cover(kit, Building.SMITHY, version, 9, [0.12, 0.03, 0.20][version])
	kit.beam(Vector3(0, shape.y + SMITHY_RISE + 0.24, -z - 0.55), Vector3(0, shape.y + SMITHY_RISE + 0.24, z + 0.55), Vector2(0.26, 0.12), DARK)
	_chimney(kit, Vector3(-2.3, 2.6, -2.2), Vector2(1.0, 1.0), 6.6)
	# A sign with an anvil on it.
	kit.beam(Vector3(2.3, 2.55, z), Vector3(2.3, 2.55, z + 1.15), Vector2(0.08, 0.08), IRON)
	kit.beam(Vector3(2.3, 2.15, z + 0.1), Vector3(2.3, 2.53, z + 0.7), Vector2(0.05, 0.05), IRON)
	kit.box(Vector3(0.06, 0.62, 0.80), Vector3(2.3, 2.10, z + 0.68), PLANK)
	for face: float in [-0.04, 0.04]:
		kit.box(Vector3(0.02, 0.12, 0.44), Vector3(2.3 + face, 2.20, z + 0.68), IRON)
		kit.box(Vector3(0.02, 0.12, 0.16), Vector3(2.3 + face, 2.08, z + 0.66), IRON)
		kit.box(Vector3(0.02, 0.07, 0.30), Vector3(2.3 + face, 1.98, z + 0.66), IRON)
	for back: float in [0.35, 1.0]:
		kit.beam(Vector3(2.3, 2.42, z + back), Vector3(2.3, 2.55, z + back), Vector2(0.02, 0.02), IRON)
	# Coal and logs beside it, under a lean-to.
	for at: float in [-2.5, -0.7]:
		kit.box(Vector3(0.14, 2.0, 0.14), Vector3(x + 1.45, 1.0, at), DARK)
	kit.beam(Vector3(x + 1.45, 2.0, -2.7), Vector3(x + 1.45, 2.0, -0.5), Vector2(0.14, 0.14), DARK)
	var before := kit.place
	kit.place = before * Transform3D(Basis.IDENTITY, Vector3(x + 0.85, 0, -1.6))
	kit.shingles(Vector2(0.85, 2.02), Vector2(-0.80, 2.60), 2.6, 5, ROOFS[2][version], 31 + version, 0.1)
	kit.place = before
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	for i in 46:
		var out := Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU) * sqrt(rng.randf()) * 0.75
		kit.box(Vector3.ONE * rng.randf_range(0.12, 0.24), Vector3(x + 0.95, 0.05 + (0.75 - out.length()) * 0.7, -1.6) + out, Color(0.09, 0.09, 0.10), Vector3(rng.randf(), rng.randf(), rng.randf()) * 3.0, "grain")
	kit.firewood(Vector3(-x - 0.44, 0, 1.3), 1.6, 4)
	kit.barrel(Vector3(3.2, 0, z + 0.55), PLANK)
	for i in 3:
		kit.round_part(0.34, 0.34, 0.04, Vector3(-2.6 + i * 0.12, 0.36, z + 0.24 + i * 0.05), IRON.lightened(0.1), Vector3(PI / 2.0 - 0.22, 0, 0), 14)


static func _in_smithy(kit: Kit, version: int) -> void:
	var x := Building.SHAPES[2].x / 2.0
	for i in 5:
		for j in 6:
			kit.box(Vector3(1.40, 0.05, 0.93), Vector3((i - 2) * 1.44, FLOOR, (j - 2.5) * 0.96), ROCK.darkened(0.06 * ((i * 3 + j) % 4)), Vector3.ZERO, "grain")
	_table(kit, obstacles(Building.SMITHY)[0], PLANK.darkened(0.15))
	# The forge, its hood and the bellows.
	var forge := Vector3(-2.3, 0, -1.95)
	kit.box(Vector3(1.8, 0.86, 1.5), forge + Vector3.UP * 0.43, ROCK, Vector3.ZERO, "stone")
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.22, 0.20, 1.5), forge + Vector3(side * 0.79, 0.94, 0), ROCK.darkened(0.15), Vector3.ZERO, "stone")
	kit.box(Vector3(1.4, 0.20, 0.22), forge + Vector3(0, 0.94, 0.64), ROCK.darkened(0.15), Vector3.ZERO, "stone")
	kit.round_part(0.55, 1.12, 0.95, forge + Vector3(0, 2.25, -0.1), IRON.lightened(0.06), Vector3(0, PI / 4.0, 0), 4)
	kit.box(Vector3(0.95, 1.2, 0.95), forge + Vector3(0, 3.2, -0.2), ROCK, Vector3.ZERO, "stone")
	for side: float in [-0.72, 0.72]:
		kit.beam(forge + Vector3(side, 0.95, 0.60), forge + Vector3(side, 1.85, 0.60), Vector2(0.07, 0.07), IRON)
	kit.box(Vector3(0.50, 0.10, 0.85), Vector3(-1.05, 0.72, -2.2), Color(0.40, 0.24, 0.15), Vector3(0.14, PI / 2.0, 0))
	kit.box(Vector3(0.50, 0.10, 0.85), Vector3(-1.05, 0.98, -2.2), Color(0.40, 0.24, 0.15), Vector3(-0.14, PI / 2.0, 0))
	# The anvil on its block.
	kit.round_part(0.27, 0.31, 0.50, Vector3(-0.5, 0.33, -0.9), Color(0.38, 0.28, 0.18), Vector3.ZERO, 12)
	kit.box(Vector3(0.30, 0.09, 0.22), Vector3(-0.5, 0.62, -0.9), IRON)
	kit.box(Vector3(0.18, 0.10, 0.14), Vector3(-0.5, 0.70, -0.9), IRON)
	kit.box(Vector3(0.52, 0.12, 0.22), Vector3(-0.5, 0.80, -0.9), IRON.lightened(0.10))
	kit.round_part(0.01, 0.09, 0.26, Vector3(-0.88, 0.81, -0.9), IRON.lightened(0.10), Vector3(0, 0, PI / 2.0), 10)
	kit.beam(Vector3(-0.42, 0.90, -0.92), Vector3(-0.05, 0.93, -0.80), Vector2(0.035, 0.035), PLANK)
	kit.box(Vector3(0.09, 0.09, 0.19), Vector3(-0.42, 0.91, -0.92), IRON, Vector3(0, 0.3, 0))
	# A grindstone, and water to cool things in.
	kit.round_part(0.38, 0.38, 0.12, Vector3(3.0, 0.72, 0.5), ROCK.lightened(0.1), Vector3(0, 0, PI / 2.0), 18, "grain")
	for side: float in [-0.16, 0.16]:
		for lean: float in [-0.3, 0.3]:
			kit.beam(Vector3(3.0 + side, 0.1, 0.5 + lean), Vector3(3.0 + side, 0.76, 0.5), Vector2(0.06, 0.06), DARK)
	kit.beam(Vector3(2.74, 0.72, 0.5), Vector3(3.2, 0.72, 0.5), Vector2(0.04, 0.04), IRON)
	kit.barrel(Vector3(-3.1, FLOOR, 0.6), PLANK.darkened(0.15), 0.78)
	kit.round_part(0.25, 0.25, 0.01, Vector3(-3.1, 0.82, 0.6), Color(0.16, 0.26, 0.32), Vector3.ZERO, 12, "plain")
	# Swords, axes and a shield on the wall.
	kit.box(Vector3(0.05, 0.12, 2.0), Vector3(x - 0.17, 1.75, -1.65), DARK)
	for i in 5:
		var at := Vector3(x - 0.24, 1.72, -2.45 + i * 0.40)
		if i % 2 == 0:
			kit.box(Vector3(0.012, 0.85, 0.055), at + Vector3.DOWN * 0.40, STEEL)
			kit.box(Vector3(0.03, 0.035, 0.20), at + Vector3.UP * 0.04, Color(0.62, 0.47, 0.20))
			kit.round_part(0.018, 0.018, 0.16, at + Vector3.UP * 0.13, DARK)
		else:
			kit.beam(at + Vector3.UP * 0.12, at + Vector3.DOWN * 0.68, Vector2(0.035, 0.035), PLANK)
			kit.box(Vector3(0.02, 0.17, 0.18), at + Vector3(0, -0.56, 0.08), STEEL)
	var red: Color = [Color(0.55, 0.16, 0.13), Color(0.16, 0.28, 0.46), Color(0.24, 0.38, 0.20)][version]
	kit.round_part(0.40, 0.40, 0.05, Vector3(0.1, 1.95, -2.83), red, Vector3(PI / 2.0, 0, 0), 18)
	kit.round_part(0.12, 0.12, 0.10, Vector3(0.1, 1.95, -2.80), STEEL, Vector3(PI / 2.0, 0, 0), 12)
	# Rods, horseshoes and hanging tongs.
	for i in 6:
		kit.beam(Vector3(3.35, 0.1, 1.55 + i * 0.16), Vector3(3.55, 1.6 + 0.12 * (i % 3), 1.5 + i * 0.16), Vector2(0.03, 0.03), STEEL.darkened(0.3 * (i % 2)))
	kit.beam(forge + Vector3(-0.8, 1.70, 0.62), forge + Vector3(0.8, 1.70, 0.62), Vector2(0.03, 0.03), IRON)
	for i in 4:
		kit.beam(forge + Vector3(-0.55 + i * 0.36, 1.70, 0.64), forge + Vector3(-0.52 + i * 0.36, 1.20, 0.66), Vector2(0.025, 0.025), STEEL.darkened(0.35))
	for i in 3:
		kit.beam(Vector3(-x, 2.75, (i - 1) * 1.9), Vector3(x, 2.75, (i - 1) * 1.9), Vector2(0.18, 0.18), DARK)
		for side: float in [-1.0, 1.0]:
			kit.beam(Vector3(side * 3.6, 2.8, (i - 1) * 1.9), Vector3(0, 2.8 + SMITHY_RISE - 0.1, (i - 1) * 1.9), Vector2(0.10, 0.14), DARK)


# --- The old tower: steps up to a lookout ---

static func _tower(kit: Kit, version: int) -> void:
	var shape := Building.SHAPES[Building.RUIN]
	var half := shape.x / 2.0
	var color: Color = WALLS[3][version]
	var rng := RandomNumberGenerator.new()
	rng.seed = 90 + version
	kit.box(Vector3(shape.x + 0.5, 0.7, shape.z + 0.5), Vector3(0, FLOOR - 0.36, 0), color.darkened(0.25), Vector3.ZERO, "stone")
	_wall(kit, Vector3(0, 0, half), 0.0, shape.x, shape.y, [[-2.0, 0.34, 3.6, 4.7], [0.0, 2.2, 0.0, 2.35], [2.0, 0.34, 3.6, 4.7]], color, Style.STONE)
	_wall(kit, Vector3(0, 0, -half), 0.0, shape.x, shape.y, [[-1.3, 0.34, 1.1, 2.2], [0.9, 0.34, 3.6, 4.7]], color, Style.STONE)
	for side: float in [-1.0, 1.0]:
		_wall(kit, Vector3(side * half, 0, 0), PI / 2.0, shape.z, shape.y, [[-1.0, 0.34, 1.6, 2.6], [1.0, 0.34, 3.9, 4.9]], color, Style.STONE)
	for i in 7:  # An arch of stones over the door.
		var angle := PI * (i + 0.5) / 7.0
		kit.box(Vector3(0.34, 0.50, WALL + 0.20), Vector3(cos(angle) * 1.32, 2.15 + sin(angle) * 0.62, half), color.lightened(0.10).darkened(0.12 * (i % 2)), Vector3(0, 0, angle - PI / 2.0), "grain")
	for turn in 4:
		var before := kit.place
		kit.place = before * Transform3D(Basis(Vector3.UP, turn * PI / 2.0), Vector3.ZERO)
		# Buttresses that step in toward the top.
		var corner := Vector3(half, 0, half)
		kit.box(Vector3(0.95, 2.4, 0.95), corner + Vector3.UP * 1.2, color.darkened(0.06), Vector3.ZERO, "stone")
		kit.box(Vector3(0.75, 2.2, 0.75), corner + Vector3.UP * 3.4, color.darkened(0.03), Vector3.ZERO, "stone")
		kit.box(Vector3(1.0, 0.12, 1.0), corner + Vector3.UP * 2.42, color.lightened(0.08), Vector3.ZERO, "grain")
		# The parapet stands out on small brackets, and some of its teeth are gone.
		kit.box(Vector3(shape.x + 0.7, 0.24, 0.40), Vector3(0, shape.y - 0.08, half + 0.08), color.darkened(0.12), Vector3.ZERO, "grain")
		for i in 8:
			kit.box(Vector3(0.20, 0.32, 0.26), Vector3((i - 3.5) * 0.86, shape.y - 0.34, half + 0.20), color.darkened(0.2), Vector3.ZERO, "grain")
		kit.box(Vector3(shape.x + 0.45, 0.55, 0.28), Vector3(0, shape.y + 0.27, half + 0.06), color, Vector3.ZERO, "stone")
		for i in 6:
			var tall := 0.62 if rng.randf() > 0.25 else rng.randf_range(0.0, 0.3)
			if tall > 0.08:
				kit.box(Vector3(0.62, tall, 0.30), Vector3((i - 2.5) * 1.15, shape.y + 0.55 + tall / 2.0, half + 0.06), color.darkened(0.08 * (i % 2)), Vector3.ZERO, "stone")
			if tall > 0.5:
				kit.box(Vector3(0.70, 0.08, 0.38), Vector3((i - 2.5) * 1.15, shape.y + 0.58 + tall, half + 0.06), color.lightened(0.06), Vector3.ZERO, "grain")
		# Ivy.
		for vine in 4:
			var x := rng.randf_range(-half, half)
			if turn == 0 and absf(x) < 1.7:
				continue
			var up := 0.0
			var top := rng.randf_range(1.4, 5.4)
			while up < top:
				x += rng.randf_range(-0.16, 0.16)
				var wide := rng.randf_range(0.16, 0.34)
				kit.box(Vector3(wide, wide * 0.8, 0.05), Vector3(x, up, half + 0.17 + rng.randf_range(0.0, 0.07)), Color(0.20, 0.32, 0.13).lightened(rng.randf_range(0.0, 0.12)), Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5), rng.randf() * 3.0))
				up += wide * 0.42
		kit.place = before
	# A flag on top, and stones lying about.
	kit.round_part(0.03, 0.05, 3.2, Vector3(half - 0.1, shape.y + 1.6, -half + 0.1), DARK)
	for i in 9:
		var cloth: Color = [Color(0.58, 0.20, 0.16), Color(0.20, 0.34, 0.50), Color(0.62, 0.48, 0.18)][version]
		kit.box(Vector3(0.18, 0.80 - 0.05 * (i % 3) - i * 0.03, 0.03), Vector3(half - 0.20 - i * 0.165, shape.y + 2.70 - i * 0.02, -half + 0.1 + sin(i * 0.9) * 0.08), cloth.darkened(0.10 * (i % 2)), Vector3(0, cos(i * 0.9) * 0.4, 0), "plain")
	for i in 12:
		var out := Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU) * rng.randf_range(4.6, 6.0)
		if out.z < 2.0 or absf(out.x) > 2.4:
			kit.box(Vector3.ONE * rng.randf_range(0.22, 0.55), out + Vector3.UP * 0.08, color.darkened(0.1), Vector3(rng.randf(), rng.randf(), rng.randf()) * 3.0, "grain")


static func _in_tower(kit: Kit, version: int) -> void:
	var color: Color = WALLS[3][version]
	var up := Building.SHAPES[3].y
	kit.box(Vector3(6.1, 0.05, 6.1), Vector3(0, FLOOR, 0), color.darkened(0.3), Vector3.ZERO, "stone")
	for part in _floors(Building.RUIN):
		if part[0].y < up - 0.1:
			_boards(kit, part[0], Vector2(part[1].x, part[1].z), PLANK)
		else:
			kit.box(part[1], part[0] + Vector3.DOWN * part[1].y / 2.0, color.darkened(0.12), Vector3.ZERO, "stone")
	for i in 5:
		kit.box(Vector3(5.0, 0.20, 0.18), Vector3(-0.5, LOOKOUT - 0.27, (i - 2) * 1.35), DARK)
		kit.box(Vector3(5.0, 0.20, 0.18), Vector3(0.5, up - 0.27, (i - 2) * 1.35), DARK)
	kit.stairs(_stairs(3)[0][0], _stairs(3)[0][1], 1.0, color, 0.0, "grain")
	kit.stairs(_stairs(3)[1][0], _stairs(3)[1][1], 1.0, PLANK, 1.0)
	kit.fence(Vector3(2.02, LOOKOUT, -1.45), Vector3(2.02, LOOKOUT, 2.05), 0.8, PLANK)
	kit.fence(Vector3(-2.02, up, -2.9), Vector3(-2.02, up, 1.8), 0.8, PLANK)
	_table(kit, obstacles(Building.RUIN)[0], PLANK)
	_candle(kit, Vector3(-1.2, 0.86, -2.5))
	_stool(kit, Vector3(-0.5, FLOOR, -1.65), PLANK)
	kit.crate(Vector3(-2.4, FLOOR, 2.1), 0.62, 0.25, PLANK)
	kit.crate(Vector3(-2.45, FLOOR + 0.62, 2.15), 0.40, 0.7, PLANK.darkened(0.12))
	kit.barrel(Vector3(-2.6, FLOOR, -2.6), PLANK)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12 + version
	for i in 40:  # Moss and dead leaves blown in through the door.
		var out := Vector3(rng.randf_range(-1.6, 1.6), 0, rng.randf_range(-0.6, 2.8))
		kit.box(Vector3(rng.randf_range(0.10, 0.30), 0.02, rng.randf_range(0.08, 0.22)), out + Vector3.UP * (FLOOR + 0.032), [Color(0.27, 0.34, 0.16), Color(0.40, 0.29, 0.15)][i % 2], Vector3(0, rng.randf() * TAU, 0))
	# The guards slept and ate on the floor above.
	_bed(kit, AABB(Vector3(0.4, LOOKOUT, 0.7), Vector3(1.05, 0.6, 2.0)), Color(0.42, 0.35, 0.24))
	_chest(kit, Vector3(-0.6, LOOKOUT, 2.6), 0.0)
	_shelf(kit, Vector3(-0.6, LOOKOUT + 1.0, -2.98), 0.0, 1.6, 2, 40 + version)
	_stool(kit, Vector3(0.9, LOOKOUT, -2.3), PLANK)
	for i in 4:
		kit.beam(Vector3(1.5 + i * 0.14, LOOKOUT, 2.98), Vector3(1.46 + i * 0.14, LOOKOUT + 1.75, 3.04), Vector2(0.035, 0.035), PLANK)
		kit.round_part(0.0, 0.05, 0.22, Vector3(1.46 + i * 0.14, LOOKOUT + 1.85, 3.03), STEEL)
	# A spyglass on legs, up top.
	for i in 3:
		var out := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 3.0 + 0.4)
		kit.beam(Vector3(2.2, up, 2.2) + out * 0.42, Vector3(2.2, up + 1.15, 2.2), Vector2(0.05, 0.05), DARK)
	kit.beam(Vector3(2.0, up + 1.14, 2.0), Vector3(2.75, up + 1.30, 2.75), Vector2(0.10, 0.10), Color(0.62, 0.47, 0.20))
