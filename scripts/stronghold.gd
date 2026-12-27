class_name Stronghold
extends Outpost
## The rival's home. Beat out this fire and you win.

const CAMP_HEALTH := 300
const TENT_SIZE := Vector3(3.0, 2.6, 3.0)
const TENT_DISTANCE := 8.0


func _init() -> void:
	super()
	title = "Red camp"
	red = true
	known = true
	full_health = CAMP_HEALTH
	health = CAMP_HEALTH


## Tents on all sides but the one facing you.
func blockers() -> Array[Vector3]:
	var spots: Array[Vector3] = []
	var home := atan2(-global_position.x, -global_position.z)
	for turn: float in [0.95, 1.9, PI, -1.9, -0.95]:
		spots.append(global_position + Vector3(sin(home + turn), 0, cos(home + turn)) * TENT_DISTANCE)
	return spots


func _change_hands() -> void:
	red = false
	captured.emit()


func _model(parent: Node3D) -> void:
	super(parent)
	var hide := Color(0.34, 0.20, 0.17)
	for at in blockers():
		var tent := Node3D.new()
		parent.add_child(tent)
		tent.position = at - global_position
		tent.rotation.y = atan2(tent.position.x, tent.position.z)
		Shapes.cylinder(tent, 0.05, 1.75, TENT_SIZE.y, Vector3(0, TENT_SIZE.y / 2.0, 0), hide)
		Shapes.window(tent, Vector3(0.7, 1.3, 0.1), Vector3(0, 0.6, -1.35), 0.7)
		Torch.post(tent, Vector3(0.95, 0, -1.55))
		Shapes.body(tent, TENT_SIZE, SOLID_LAYER)
		Shapes.banner(tent, Vector3(0.7, 0.45, 0.05), Vector3(0.35, TENT_SIZE.y + 0.5, 0), RED)
		Shapes.cylinder(tent, 0.03, 0.03, 1.2, Vector3(0, TENT_SIZE.y + 0.2, 0), Color(0.2, 0.15, 0.12))
