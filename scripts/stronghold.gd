class_name Stronghold
extends Outpost
## A red camp. Beat them all and you win. Each one farther from your home is bigger, and the
## last is a fort with walls. A camp you've beaten is yours to live in.

const GUARDS: Array[int] = [9, 16, 23, 29]     ## At first. A few more as raids go by.
const GUARD_HEALTH: Array[int] = [1, 3, 4, 5]  ## On top of what others have.
const CAMP_HEALTH: Array[int] = [160, 260, 380, 600]
const TENTS: Array[int] = [3, 4, 5, 6]
const FORT := 3                    ## The level with walls.
const CAMP_ROOM := 8
const TENT_SIZE := Vector3(3.0, 2.6, 3.0)
const TENT_DISTANCE := 8.0
const FORT_TENT_DISTANCE := 10.5
const FORT_TENTS: Array[float] = [0.55, 1.02, 2.12, 2.59, 3.69, 4.16]  ## Clear of the gates.
const WALL_REACH := 16.0           ## From the fire to each wall.
const WALL := Vector2(0.7, 3.4)    ## How thick and how tall.
const GATE := 8.0

var level := 0


func _init() -> void:
	super()
	title = "Red camp"
	red = true
	known = true
	room = CAMP_ROOM


func set_level(new_level: int) -> void:
	level = new_level
	title = "Red fort" if level == FORT else "Red camp"
	full_health = CAMP_HEALTH[level]
	health = full_health


## Chiefs and brutes take more beating than the rest.
func fighters_needed() -> int:
	return mini(guard_count() + MARGIN + 1 + level, ENOUGH)


## Tents all around, except on the side facing your home.
func blockers() -> Array[Vector3]:
	var spots: Array[Vector3] = []
	var home := atan2(-global_position.x, -global_position.z)
	var count := TENTS[level]
	for i in count:
		var angle: float = FORT_TENTS[i] if level == FORT else home + lerpf(0.95, TAU - 0.95, i / float(count - 1))
		spots.append(global_position + Vector3(sin(angle), 0, cos(angle)) * (FORT_TENT_DISTANCE if level == FORT else TENT_DISTANCE))
	return spots


## The fort's walls, two for each side with a gate between them.
func walls() -> Array[AABB]:
	var found: Array[AABB] = []
	if level != FORT:
		return found
	var long := WALL_REACH - GATE / 2.0
	for side: float in [-1.0, 1.0]:
		for part: float in [-1.0, 1.0]:
			var middle := part * (GATE + long) / 2.0
			found.append(_wall(Vector3(middle, 0, side * WALL_REACH), Vector3(long, WALL.y, WALL.x)))
			found.append(_wall(Vector3(side * WALL_REACH, 0, middle), Vector3(WALL.x, WALL.y, long)))
	return found


func _wall(middle: Vector3, big: Vector3) -> AABB:
	return AABB(global_position + middle - Vector3(big.x, 0, big.z) / 2.0, big)


func _change_hands() -> void:
	title = "Your fort" if level == FORT else "Your camp"
	super()


func _model(parent: Node3D) -> void:
	super(parent)
	var cloth := RED if red else Worker.ACCENT if is_burning() else Color(0.5, 0.5, 0.5)
	for at in blockers():
		var tent := Node3D.new()
		parent.add_child(tent)
		tent.position = at - global_position
		tent.rotation.y = atan2(tent.position.x, tent.position.z)
		Kit.show(tent, VillagePlans.tent(red))
		Shapes.window(tent, Vector3(0.7, 1.3, 0.1), Vector3(0, 0.6, -1.37), 0.7)
		Torch.post(tent, Vector3(0.95, 0, -1.55))
		Shapes.body(tent, TENT_SIZE, SOLID_LAYER)
		Shapes.banner(tent, Vector3(0.7, 0.45, 0.05), Vector3(0.35, TENT_SIZE.y + 0.5, 0), cloth)
		Shapes.cylinder(tent, 0.03, 0.03, 1.2, Vector3(0, TENT_SIZE.y + 0.2, 0), Color(0.2, 0.15, 0.12))
	for wall in walls():
		_add_wall(parent, wall, cloth)


## Logs standing side by side, sharpened at the top.
func _add_wall(parent: Node3D, wall: AABB, cloth: Color) -> void:
	var middle := wall.get_center() - global_position
	middle.y = 0.0
	var holder := Node3D.new()
	holder.position = middle
	parent.add_child(holder)
	Shapes.body(holder, wall.size, SOLID_LAYER)
	var along := Vector3.RIGHT if wall.size.x > wall.size.z else Vector3.BACK
	var long := maxf(wall.size.x, wall.size.z)
	var log_mesh := CylinderMesh.new()
	log_mesh.top_radius = 0.28
	log_mesh.bottom_radius = 0.30
	log_mesh.height = WALL.y + 1.2
	log_mesh.radial_segments = 7
	log_mesh.rings = 1
	log_mesh.material = Shapes.material(Color(0.36, 0.25, 0.17))
	var tip_mesh := CylinderMesh.new()
	tip_mesh.top_radius = 0.02
	tip_mesh.bottom_radius = 0.28
	tip_mesh.height = 0.55
	tip_mesh.radial_segments = 7
	tip_mesh.rings = 1
	tip_mesh.material = Shapes.material(Color(0.55, 0.42, 0.28))
	var count := roundi(long / 0.52)
	for mesh: CylinderMesh in [log_mesh, tip_mesh]:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = mesh
		many.instance_count = count
		for i in count:
			var lean := 0.10 * sin(i * 2.3)
			var up := WALL.y / 2.0 - 0.6 if mesh == log_mesh else WALL.y + 0.27
			many.set_instance_transform(i, Transform3D(Basis(Vector3.UP, i * 1.7), along * ((i + 0.5) / count - 0.5) * long + Vector3.UP * (up + lean)))
		var shown := MultiMeshInstance3D.new()
		shown.multimesh = many
		holder.add_child(shown)
	# A banner and a torch beside each gate.
	var gate_end := along * long / 2.0 * -signf(middle.dot(along))
	Shapes.cylinder(holder, 0.06, 0.08, 6.0, gate_end + Vector3.UP * 3.0, Color(0.2, 0.15, 0.12))
	Shapes.banner(holder, Vector3(0.05, 1.5, 0.9) if along == Vector3.BACK else Vector3(0.9, 1.5, 0.05), gate_end + along * 0.55 * signf(middle.dot(along)) + Vector3.UP * 5.1, cloth)
	Torch.post(holder, gate_end + middle.normalized() * 0.9)
