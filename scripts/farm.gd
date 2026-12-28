class_name Farm
extends Station
## Each person working here brings in one supply every few seconds. Plains grow best.
## New farms cost nothing but the time to build them.

const HARVEST_TIME := 7.0
const YIELD: Array[float] = [1.0, 0.8, 0.65, 0.65]  ## By biome.

var _harvest := 0.0


func _work(here: Array[Worker], delta: float) -> void:
	_harvest += delta * here.size() * YIELD[site.world.biome_at(global_position)] / HARVEST_TIME * (1.5 if site.has_tools(Items.Kind.HOES) else 1.0)
	if _harvest >= 1.0:
		_harvest -= 1.0
		site.earn(1)
		Shapes.popup(self, "+1", Vector3(0, 1.6, 0), Worker.ACCENT)


func _act() -> Puppet.Act:
	return Puppet.Act.HOE


func _spot(index: int) -> Vector3:
	return global_position + Vector3((index % 3 - 1) * 1.9, 0, 0.5 - (index % 2) * 0.95)


func _model(parent: Node3D) -> void:
	Shapes.box(parent, Vector3(size.x, 0.08, size.z), Vector3(0, 0.04, 0), Color(0.42, 0.34, 0.26) if built else Color(0.47, 0.44, 0.41))
	if not built:
		return
	for row in 5:
		Shapes.box(parent, Vector3(size.x - 0.4, 0.10, 0.42), Vector3(0, 0.10, (row - 2) * size.z / 5.0), Color(0.36, 0.28, 0.20))
	Shapes.crops(parent, size, 5)
	Kit.show(parent, VillagePlans.field(size))
	for side: float in [-1.0, 1.0]:
		Torch.post(parent, Vector3(size.x / 2.0 + 0.25, 0, size.z / 2.0 + 0.25) * side)
