class_name Building
extends Station
## An old house you can walk into. You take what you find inside. People who search it bring
## home whatever is useful to everyone, and leave the things meant for you.

enum { CABIN, BARN, SMITHY, RUIN }

const KINDS := 4
const TITLES: Array[String] = ["Cabin", "Barn", "Smithy", "Old tower"]
const SEARCH_TIME := 5.0
const WALL := 0.26
## Width along the front, height of the walls, and depth. The door is on the +Z side.
const SHAPES: Array[Vector3] = [Vector3(7.0, 3.4, 6.0), Vector3(8.5, 3.6, 8.0), Vector3(7.5, 2.8, 6.0), Vector3(6.4, 5.6, 6.4)]
const TOPS: Array[float] = [7.4, 9.4, 7.0, 8.2]  ## Your marker floats above this.
const DOORS: Array[float] = [2.2, 3.4, 3.0, 2.2]
## The third thing in a cabin or barn is upstairs. In a tower, the best one is at the top.
const LOOT_SPOTS := [
	[Vector3(-2.0, 0.87, -2.25), Vector3(2.4, 0.12, 1.9), Vector3(0.9, 2.74, 1.0), Vector3(-0.9, 2.74, 1.1)],
	[Vector3(-1.2, 0.87, -3.1), Vector3(1.0, 0.14, 1.5), Vector3(0.3, 2.77, -2.0), Vector3(-1.2, 2.77, -2.2)],
	[Vector3(1.9, 0.87, -2.05), Vector3(-1.5, 0.14, 1.5), Vector3(2.0, 0.14, 1.9), Vector3(0.9, 0.87, -2.05)],
	[Vector3(0.7, 5.62, 0.2), Vector3(1.0, 0.14, 1.1), Vector3(-0.8, 3.02, 0.6), Vector3(-0.5, 0.87, -2.3)],
]
const INDOORS_SEEN := 48.0         ## Furniture isn't drawn from farther than this.

var kind := CABIN
var turn := 0.0                    ## Quarter turns only. Zero has the door facing +Z.
var loot: Array = []               ## What's still inside.
var known := false                 ## You've seen it, so it's on your compass.
var _search := 0.0
var _pickups: Array[Pickup] = []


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
	return global_position + Vector3.UP * TOPS[kind]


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
	if has_gift():
		return "\nSomething for you up top" if kind == RUIN and _spot_of(0) == LOOT_SPOTS[RUIN][0] else "\nSomething for you inside"
	return "\nSupplies inside"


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

## Everything people have to walk around: each wall, and whatever stands on the floor.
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
	parts.append_array(HousePlans.obstacles(kind))
	return parts


func _solid(at: Vector3, size_of: Vector3) -> AABB:
	return AABB(at - Vector3(size_of.x, 0, size_of.z) / 2.0, size_of)


## The same, but where they stand in the world. For the map people find their way with, so
## it includes the stairs, which only you can climb.
func solids() -> Array[AABB]:
	var result: Array[AABB] = []
	var parts := _solids()
	var steps := HousePlans.stair_foot(kind)
	if steps.has_volume():
		parts.append(steps)
	for part in parts:
		var middle := inside(part.position + Vector3(part.size.x, 0, part.size.z) / 2.0)
		var is_sideways := absf(sin(turn)) > 0.5
		result.append(_solid(middle, Vector3(part.size.z, part.size.y, part.size.x) if is_sideways else part.size))
	return result


func _model(parent: Node3D) -> void:
	parent.rotation.y = turn
	var version := absi(hash(position)) % HousePlans.VERSIONS
	var shape := SHAPES[kind]
	Kit.show(parent, HousePlans.outside(kind, version))
	Kit.show(parent, HousePlans.inside(kind, version), INDOORS_SEEN)
	for part in _solids():
		var body := Shapes.body(parent, part.size, World.PROP_LAYER)
		body.position += Vector3(part.position.x + part.size.x / 2.0, 0, part.position.z + part.size.z / 2.0)
	for part in HousePlans.surfaces(kind):
		var body := Shapes.body(parent, part[1], World.PROP_LAYER)
		body.transform = part[0]
	_hang_lamp(parent, [Vector3(0.4, 1.95, 0.4), Vector3(0.4, 2.6, 1.4), Vector3(0.4, 2.0, 0.6), Vector3(0.0, 2.1, 0.4)][kind])
	match kind:
		CABIN:
			_hang_lamp(parent, Vector3(0.5, 4.95, 0.6), 24.0)
			for end: float in [-1.0, 1.0]:
				Shapes.window(parent, Vector3(1.10, 1.06, 0.08), Vector3(0, shape.y + 0.93, end * (shape.z / 2.0 + 0.10)))
			_embers(parent, Vector3(3.02, 0.17, 0.6), Vector3(0.30, 0.05, 0.45))
			_add_smoke(parent, Vector3(shape.x / 2.0 + 0.42, shape.y + HousePlans.CABIN_RISE + 0.75, 0.6))
		SMITHY:
			_embers(parent, Vector3(-2.3, 0.93, -2.0), Vector3(1.30, 0.10, 1.05))
			_add_smoke(parent, Vector3(-2.3, 6.65, -2.2))
	_lay_out_loot(parent)


## Glowing coals.
func _embers(parent: Node3D, at: Vector3, big: Vector3) -> void:
	var coals := Shapes.box(parent, big, at, Color.WHITE)
	coals.mesh.material = Shapes.material(Color(1.0, 0.42, 0.10), true)
	coals.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	coals.visibility_range_end = INDOORS_SEEN


func _add_smoke(parent: Node3D, at: Vector3) -> void:
	parent.add_child(VillagePlans.smoke(at))


## Someone left a lamp burning.
func _hang_lamp(parent: Node3D, at: Vector3, seen := 45.0) -> void:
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
	light.distance_fade_begin = seen
	light.distance_fade_length = seen / 3.0
	lamp.add_child(light)


## Where the nth thing lies. Your first pistol is always on the ground floor.
func _spot_of(i: int) -> Vector3:
	return LOOT_SPOTS[kind][3 - i if kind == RUIN and i % 3 == 0 and Items.Kind.PISTOL in loot else i]


func _lay_out_loot(parent: Node3D) -> void:
	_pickups.clear()
	for i in loot.size():
		var pickup := Pickup.new()
		pickup.item = loot[i]
		pickup.house = self
		pickup.position = _spot_of(i)
		parent.add_child(pickup)
		_pickups.append(pickup)
