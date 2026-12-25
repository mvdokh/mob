class_name Farm
extends Station
## Each person working here brings in one supply every few seconds. Plains grow best.

const HARVEST_TIME := 3.0
const YIELD: Array[float] = [1.0, 0.8, 0.65, 0.65]  ## By biome.

var _harvest := 0.0


func _work(here: Array[Worker], delta: float) -> void:
	_harvest += delta * here.size() * YIELD[site.world.biome_at(global_position)] / HARVEST_TIME
	if _harvest >= 1.0:
		_harvest -= 1.0
		site.earn(1)
		Shapes.popup(self, "+1", Vector3(0, 1.6, 0), Worker.ACCENT)


func _spot(index: int) -> Vector3:
	return global_position + Vector3(-1.4 if index % 2 == 0 else 1.4, 0, 0)


func _model(parent: Node3D) -> void:
	Shapes.box(parent, Vector3(size.x, 0.08, size.z), Vector3(0, 0.04, 0), Color(0.42, 0.34, 0.26) if built else Color(0.47, 0.44, 0.41))
	if not built:
		return
	for row in 5:
		var z := (row - 2) * 0.95
		Shapes.box(parent, Vector3(size.x - 0.6, 0.35, 0.3), Vector3(0, 0.22, z), Color(0.56, 0.62, 0.32))
