class_name Building
extends Station
## An old house you can walk into. You take what you find inside. People who search it bring
## home whatever is useful to everyone, and leave the things meant for you.

enum { CABIN, BARN, SMITHY, RUIN }

const KINDS := 4
const TITLES: Array[String] = ["Cabin", "Barn", "Smithy", "Old tower"]
const SEARCH_TIME := 5.0
const WALL := 0.26
const FLOOR := 0.10
## Width along the front, height of the walls, and depth. The door is on the +Z side.
const SHAPES: Array[Vector3] = [Vector3(7.0, 2.7, 6.0), Vector3(8.5, 3.6, 8.0), Vector3(7.5, 2.8, 6.0), Vector3(6.4, 5.2, 6.4)]
const DOORS: Array[float] = [2.2, 3.4, 3.0, 2.2]
const LOOT_SPOTS := [
	[Vector3(-1.2, 0.86, -1.9), Vector3(2.3, 0.10, -1.7), Vector3(2.4, 0.10, 1.3)],
	[Vector3(-1.6, 0.86, -2.9), Vector3(2.9, 0.10, -2.6), Vector3(-3.0, 0.10, 1.2)],
	[Vector3(1.4, 0.86, -1.9), Vector3(-2.6, 0.10, 1.2), Vector3(2.7, 0.10, 0.9)],
	[Vector3(-0.6, 0.86, -2.1), Vector3(2.1, 0.10, -1.2), Vector3(-2.1, 0.10, 0.8)],
]

var kind := CABIN
var turn := 0.0                    ## Quarter turns only. Zero has the door facing +Z.
var loot: Array = []               ## What's still inside.
var known := false                 ## You've seen it, so it's on your compass.
var _search := 0.0
var _pickups: Array[Pickup] = []
var _stone: StandardMaterial3D


func _init() -> void:
	slots = 1


func setup(entry: Dictionary) -> void:
	kind = entry.kind
	turn = entry.turn
	loot = entry.loot.duplicate()
	title = TITLES[kind]
	position = entry.at
	var shape := SHAPES[kind]
	var is_sideways := absf(sin(turn)) > 0.5
	size = Vector3(shape.z, shape.y + 1.0, shape.x) if is_sideways else shape + Vector3.UP


## Turns a place in the house into a place in the world.
func inside(at: Vector3) -> Vector3:
	return global_position + at.rotated(Vector3.UP, turn)


func is_empty() -> bool:
	return loot.is_empty()


## Something here that only you can use.
func has_gift() -> bool:
	return loot.any(func(item: int) -> bool: return Items.is_for_you(item))


## Something here that people would bring home.
func has_goods() -> bool:
	return loot.any(func(item: int) -> bool: return not Items.is_for_you(item))


func mark_point() -> Vector3:
	return global_position + Vector3.UP * (SHAPES[kind].y + 2.2)


func accepts(_worker: Worker) -> bool:
	return has_goods()


func free_slots() -> int:
	return super() if has_goods() else 0


func entry_point() -> Vector3:
	return site.world.walkable_point(inside(Vector3(0, 0, SHAPES[kind].z / 2.0 + 1.6)))


func _spot(_index: int) -> Vector3:
	return site.world.walkable_point(inside(Vector3(0.2, 0, 0.2)))


func _act() -> Puppet.Act:
	return Puppet.Act.SEARCH


func _status() -> String:
	if loot.is_empty():
		return "\nEmpty"
	return "\nSomething for you inside" if has_gift() else "\nSupplies inside"


func _work(here: Array[Worker], delta: float) -> void:
	_search += delta / SEARCH_TIME
	if _search < 1.0:
		return
	_search = 0.0
	for item: int in loot.duplicate():
		if not Items.is_for_you(item):
			site.collect(item, here[0].global_position)
			remove(item)
	for w in here:
		w.dismiss()


## Takes one thing out, and its model with it.
func remove(item: int) -> void:
	loot.erase(item)
	for pickup in _pickups:
		if pickup.item == item:
			_pickups.erase(pickup)
			pickup.queue_free()
			break
	if not has_goods():
		for w in crew.duplicate():
			w.dismiss()


# --- The house itself ---

## Everything people have to walk around: middle and size of each wall and table, in the house.
func _solids() -> Array[AABB]:
	var shape := SHAPES[kind]
	var x := shape.x / 2.0
	var z := shape.z / 2.0
	var beside := (shape.x - DOORS[kind]) / 2.0
	var parts: Array[AABB] = [
		_solid(Vector3(0, 0, -z), Vector3(shape.x, shape.y, WALL)),
		_solid(Vector3(-x, 0, 0), Vector3(WALL, shape.y, shape.z)),
		_solid(Vector3(x, 0, 0), Vector3(WALL, shape.y, shape.z)),
		_solid(Vector3(-x + beside / 2.0, 0, z), Vector3(beside, shape.y, WALL)),
		_solid(Vector3(x - beside / 2.0, 0, z), Vector3(beside, shape.y, WALL)),
	]
	for item in _furniture():
		if item[1].y > 0.5:
			parts.append(_solid(item[0], item[1]))
	return parts


func _solid(at: Vector3, size_of: Vector3) -> AABB:
	return AABB(at - Vector3(size_of.x, 0, size_of.z) / 2.0, size_of)


## The same, but where they stand in the world. For the map people find their way with.
func solids() -> Array[AABB]:
	var result: Array[AABB] = []
	for part in _solids():
		var middle := inside(part.position + Vector3(part.size.x, 0, part.size.z) / 2.0)
		var is_sideways := absf(sin(turn)) > 0.5
		result.append(_solid(middle, Vector3(part.size.z, part.size.y, part.size.x) if is_sideways else part.size))
	return result


## Tables, beds and so on: where, how big, and what color.
func _furniture() -> Array:
	var wood := Color(0.40, 0.30, 0.20)
	match kind:
		CABIN:
			return [[Vector3(-1.2, 0, -2.1), Vector3(1.9, 0.86, 0.8), wood], [Vector3(-2.6, 0, 1.5), Vector3(1.1, 0.45, 2.1), Color(0.55, 0.32, 0.27)],
				[Vector3(1.0, 0, -2.45), Vector3(1.2, 1.9, 0.45), wood.darkened(0.15)]]
		BARN:
			return [[Vector3(-1.6, 0, -3.1), Vector3(2.2, 0.86, 0.9), wood], [Vector3(3.3, 0, 1.9), Vector3(1.2, 1.1, 2.2), Color(0.70, 0.56, 0.26)],
				[Vector3(1.0, 0, -3.3), Vector3(1.6, 0.6, 1.0), Color(0.72, 0.58, 0.28)], [Vector3(-3.5, 0, -1.5), Vector3(0.8, 0.9, 1.4), wood]]
		SMITHY:
			return [[Vector3(1.4, 0, -2.1), Vector3(2.0, 0.86, 0.8), wood], [Vector3(-2.3, 0, -1.9), Vector3(1.7, 1.0, 1.4), Color(0.36, 0.34, 0.33)],
				[Vector3(-0.5, 0, -0.9), Vector3(0.36, 0.62, 0.7), Color(0.20, 0.20, 0.22)]]
	return [[Vector3(-0.6, 0, -2.3), Vector3(1.8, 0.86, 0.8), wood], [Vector3(-2.3, 0, -1.9), Vector3(1.1, 0.7, 1.0), Color(0.45, 0.44, 0.42)],
		[Vector3(2.5, 0, 1.9), Vector3(0.8, 0.55, 0.9), Color(0.48, 0.46, 0.44)]]


func _model(parent: Node3D) -> void:
	parent.rotation.y = turn
	var shape := SHAPES[kind]
	var wall: Color = [Color(0.45, 0.34, 0.23), Color(0.46, 0.21, 0.16), Color(0.52, 0.50, 0.47), Color(0.50, 0.49, 0.46)][kind]
	var beam := Color(0.28, 0.21, 0.15)
	_stone = Shapes.masonry(wall) if kind >= SMITHY else null
	var x := shape.x / 2.0
	var z := shape.z / 2.0
	var tall := shape.y
	var shell := Node3D.new()
	parent.add_child(shell)
	Shapes.box(shell, Vector3(shape.x, FLOOR + 0.6, shape.z), Vector3(0, FLOOR / 2.0 - 0.3, 0), Color(0.42, 0.40, 0.37) if kind > BARN else Color(0.44, 0.34, 0.24))
	# Each wall with its windows: middle along the wall, width, bottom and top.
	var gap := [0.0, 1.1, 1.0, 1.9]
	var door := [0.0, DOORS[kind], 0.0, 2.35 if kind != BARN else 2.9]
	_wall(shell, Vector3(0, 0, z), 0.0, shape.x, tall, [door], wall, beam)
	_wall(shell, Vector3(0, 0, -z), 0.0, shape.x, tall, [[1.9 if kind == CABIN else 0.0, 1.1, 1.2, 2.0]] if kind != SMITHY else [], wall, beam)
	_wall(shell, Vector3(-x, 0, 0), PI / 2.0, shape.z, tall, [gap], wall, beam)
	_wall(shell, Vector3(x, 0, 0), PI / 2.0, shape.z, tall, [gap], wall, beam)
	if kind == RUIN:
		_ruin(shell, shape, wall)
	else:
		_roof(shell, shape, wall, beam)
	for item in _furniture():
		_furnish(shell, item[0], item[1], item[2])
	_details(shell, shape)
	Shapes.merge(shell)
	for part in _solids():
		var body := Shapes.body(parent, part.size, World.PROP_LAYER)
		body.position += Vector3(part.position.x + part.size.x / 2.0, 0, part.position.z + part.size.z / 2.0)
	_hang_lamp(parent, Vector3(0.4, minf(tall, 3.2) - 0.75, -0.3))
	_lay_out_loot(parent)


## A straight wall in pieces around its openings.
func _wall(shell: Node3D, at: Vector3, angle: float, length: float, tall: float, openings: Array, color: Color, beam: Color) -> void:
	var side := Node3D.new()
	side.position = at
	side.rotation.y = angle
	shell.add_child(side)
	var from := -length / 2.0
	for hole in openings:
		var left: float = hole[0] - hole[1] / 2.0
		var right: float = hole[0] + hole[1] / 2.0
		_slab(side, from, left, 0.0, tall, color)
		_slab(side, left, right, 0.0, hole[2], color)
		_slab(side, left, right, hole[3], tall, color)
		for post: float in [left, right]:
			Shapes.box(side, Vector3(0.12, hole[3] - hole[2], WALL + 0.08), Vector3(post, (hole[2] + hole[3]) / 2.0, 0), beam)
		Shapes.box(side, Vector3(hole[1] + 0.28, 0.14, WALL + 0.10), Vector3(hole[0], hole[3] + 0.05, 0), beam)
		if hole[2] > 0.0:
			Shapes.box(side, Vector3(hole[1] + 0.2, 0.08, WALL + 0.16), Vector3(hole[0], hole[2], 0), beam)
			Shapes.box(side, Vector3(0.05, hole[3] - hole[2], 0.05), Vector3(hole[0], (hole[2] + hole[3]) / 2.0, 0), beam)
		from = right
	_slab(side, from, length / 2.0, 0.0, tall, color)
	if kind == CABIN:  # Logs, one above the other.
		for i in 9:
			for hole_side: Array in _clear_of(openings, length, 0.15 + i * 0.3):
				var log_part := Shapes.cylinder(side, 0.15, 0.15, hole_side[1] - hole_side[0], Vector3((hole_side[0] + hole_side[1]) / 2.0, 0.15 + i * 0.3, 0), color.darkened(0.12 * (i % 2)))
				log_part.rotation.z = PI / 2.0
	elif kind == BARN:  # Upright planks.
		var count := roundi(length / 0.42)
		for i in count:
			var middle := -length / 2.0 + (i + 0.5) * length / count
			if openings.all(func(hole: Array) -> bool: return absf(middle - hole[0]) > hole[1] / 2.0 + 0.1):
				for face: float in [-1.0, 1.0]:
					Shapes.box(side, Vector3(0.05, tall, 0.04), Vector3(middle, tall / 2.0, face * WALL / 2.0), color.darkened(0.35))


## The stretches of a wall at one height that have no opening in them.
func _clear_of(openings: Array, length: float, height: float) -> Array:
	var from := -length / 2.0 - 0.16
	var result := []
	for hole in openings:
		if height > hole[2] - 0.1 and height < hole[3] + 0.1:
			result.append([from, hole[0] - hole[1] / 2.0])
			from = hole[0] + hole[1] / 2.0
	result.append([from, length / 2.0 + 0.16])
	return result


func _slab(side: Node3D, from: float, to: float, low: float, high: float, color: Color) -> void:
	if to - from > 0.02 and high - low > 0.02:
		var part := Shapes.box(side, Vector3(to - from, high - low, WALL), Vector3((from + to) / 2.0, (low + high) / 2.0, 0), color)
		if _stone:
			part.mesh.material = _stone


func _roof(shell: Node3D, shape: Vector3, wall: Color, beam: Color) -> void:
	var rise := shape.x * 0.30
	var half := shape.x / 2.0 + 0.45
	var pitch := atan2(rise, shape.x / 2.0)
	var cover: Color = [Color(0.42, 0.33, 0.20), Color(0.30, 0.27, 0.25), Color(0.33, 0.20, 0.16)][kind]
	var long := half / cos(pitch)
	for side: float in [-1.0, 1.0]:
		var plane := Shapes.box(shell, Vector3(long, 0.14, shape.z + 0.9), Vector3(side * half / 2.0, shape.y + rise - half / 2.0 * tan(pitch) + 0.10, 0), cover)
		plane.rotation.z = -side * pitch
		for i in 5:  # Battens, so the roof isn't a bare board.
			var along := (i + 0.5) / 5.0
			var batten := Shapes.box(shell, Vector3(0.10, 0.07, shape.z + 0.96), Vector3(side * half * along, shape.y + rise - half * along * tan(pitch) + 0.21, 0), cover.darkened(0.25))
			batten.rotation.z = -side * pitch
	for end: float in [-1.0, 1.0]:
		var gable := PrismMesh.new()
		gable.size = Vector3(shape.x, rise, WALL)
		Shapes.add(shell, gable, Vector3(0, shape.y + rise / 2.0, end * shape.z / 2.0), _stone if _stone else Shapes.material(wall.darkened(0.08)))
	Shapes.box(shell, Vector3(0.22, 0.18, shape.z + 1.0), Vector3(0, shape.y + rise + 0.14, 0), beam)
	for i in 3:  # Rafters you see from inside.
		Shapes.box(shell, Vector3(shape.x, 0.16, 0.16), Vector3(0, shape.y - 0.05, (i - 1) * shape.z * 0.32), beam)


## The top has fallen in, and stones lie about.
func _ruin(shell: Node3D, shape: Vector3, wall: Color) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(position)
	for side in 4:
		for i in 7:
			var along := (i - 3) * shape.x / 7.0
			var height := rng.randf_range(0.0, 1.5)
			if height > 0.25:
				var spot := Vector3(along, shape.y + height / 2.0, shape.z / 2.0).rotated(Vector3.UP, side * PI / 2.0)
				var piece := Shapes.box(shell, Vector3(shape.x / 7.0, height, WALL), spot, wall)
				piece.rotation.y = side * PI / 2.0
				piece.mesh.material = _stone
	for corner in 4:
		var at := Vector3(shape.x / 2.0, 0, shape.z / 2.0).rotated(Vector3.UP, corner * PI / 2.0)
		Shapes.box(shell, Vector3(0.7, shape.y * 0.8, 0.7), at + Vector3.UP * shape.y * 0.4, wall).mesh.material = _stone
	for i in 9:
		var out := Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU) * rng.randf_range(4.6, 6.2)
		var stone := Shapes.box(shell, Vector3.ONE * rng.randf_range(0.25, 0.6), out + Vector3.UP * 0.1, wall.darkened(0.1))
		stone.rotation = Vector3(rng.randf(), rng.randf(), rng.randf()) * 3.0
	for i in 2:
		Shapes.box(shell, Vector3(0.2, 0.2, shape.z), Vector3((i - 0.5) * 2.4, 3.3, 0), Color(0.30, 0.23, 0.17)).rotation.x = 0.08 * (i * 2 - 1)


func _furnish(shell: Node3D, at: Vector3, big: Vector3, color: Color) -> void:
	if is_equal_approx(big.y, 0.86):  # A table.
		Shapes.box(shell, Vector3(big.x, 0.07, big.z), at + Vector3.UP * (big.y - 0.035), color)
		for x: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				Shapes.box(shell, Vector3(0.09, big.y, 0.09), at + Vector3(x * (big.x / 2.0 - 0.1), big.y / 2.0, z * (big.z / 2.0 - 0.1)), color.darkened(0.2))
	else:
		Shapes.box(shell, big, at + Vector3.UP * big.y / 2.0, color)


func _details(shell: Node3D, shape: Vector3) -> void:
	var wood := Color(0.40, 0.30, 0.20)
	match kind:
		CABIN:
			Shapes.box(shell, Vector3(1.0, 0.16, 0.5), Vector3(-2.6, 0.52, 0.75), Color(0.85, 0.82, 0.74))  # Pillow.
			for i in 3:
				Shapes.box(shell, Vector3(1.1, 0.04, 0.40), Vector3(1.0, 0.5 + i * 0.5, -2.23), wood)
				Shapes.cylinder(shell, 0.07, 0.09, 0.2, Vector3(0.7 + i * 0.25, 0.62 + i * 0.5, -2.15), Color(0.50, 0.33, 0.24))
			Shapes.box(shell, Vector3(2.4, 0.02, 1.7), Vector3(0.7, FLOOR + 0.01, 0.5), Color(0.48, 0.18, 0.15))  # Rug.
			Shapes.box(shell, Vector3(0.9, 1.4, 0.9), Vector3(shape.x / 2.0 - 0.6, shape.y + 1.5, -1.6), Color(0.45, 0.42, 0.40))
		BARN:
			for i in 14:
				var straw := Shapes.box(shell, Vector3(0.9, 0.015, 0.05), Vector3(sin(i * 2.4) * 2.8, FLOOR + 0.01, cos(i * 1.7) * 2.6), Color(0.74, 0.62, 0.32))
				straw.rotation.y = i * 1.1
			for i in 3:
				Shapes.cylinder(shell, 0.30, 0.26, 0.8, Vector3(-3.5, 0.5, 0.3 + i * 0.72), wood.darkened(0.1 * i))
		SMITHY:
			Shapes.box(shell, Vector3(0.62, 0.16, 0.26), Vector3(-0.5, 0.70, -0.9), Color(0.24, 0.24, 0.27))  # Anvil.
			Shapes.box(shell, Vector3(1.3, 1.9, 1.0), Vector3(-2.3, 2.0, -2.1), Color(0.40, 0.37, 0.35))
			Shapes.box(shell, Vector3(0.8, 2.2, 0.8), Vector3(-2.3, 3.6, -2.2), Color(0.40, 0.37, 0.35))
			for i in 4:
				var rod := Shapes.cylinder(shell, 0.02, 0.02, 1.4, Vector3(3.3, 0.8, -1.9 + i * 0.25), Color(0.55, 0.57, 0.60))
				rod.rotation.z = -0.25
		RUIN:
			Shapes.box(shell, Vector3(1.6, 0.05, 1.6), Vector3(1.2, FLOOR + 0.02, 0.4), Color(0.33, 0.39, 0.22))  # Moss.


## Someone left a lamp burning.
func _hang_lamp(parent: Node3D, at: Vector3) -> void:
	var lamp := Node3D.new()
	lamp.position = at
	parent.add_child(lamp)
	Shapes.cylinder(lamp, 0.10, 0.12, 0.05, Vector3(0, -0.12, 0), Color(0.18, 0.17, 0.17))
	Shapes.cylinder(lamp, 0.02, 0.13, 0.10, Vector3(0, 0.16, 0), Color(0.18, 0.17, 0.17))
	Shapes.cylinder(lamp, 0.07, 0.07, 0.20, Vector3.ZERO, Color(1.0, 0.80, 0.42), true)
	Shapes.cylinder(lamp, 0.008, 0.008, 0.7, Vector3(0, 0.55, 0), Color(0.18, 0.17, 0.17))
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.76, 0.46)
	light.light_energy = 1.7
	light.omni_range = 7.5
	light.omni_attenuation = 1.1
	light.distance_fade_enabled = true
	light.distance_fade_begin = 45.0
	light.distance_fade_length = 15.0
	lamp.add_child(light)


func _lay_out_loot(parent: Node3D) -> void:
	_pickups.clear()
	for i in loot.size():
		var pickup := Pickup.new()
		pickup.item = loot[i]
		pickup.house = self
		pickup.position = LOOT_SPOTS[kind][i]
		parent.add_child(pickup)
		_pickups.append(pickup)
