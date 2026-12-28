class_name Watchtower
extends Station
## One person up top shoots raiders in range and can't be reached.

const PLATFORM := 3.2


func _status() -> String:
	return ""


func perched_count() -> int:
	return crew.filter(func(w) -> bool: return w.perched).size()


func arrive(worker: Worker) -> void:
	if built:
		worker.perch(global_position + Vector3.UP * PLATFORM)


func _model(parent: Node3D) -> void:
	if built:
		Kit.show(parent, VillagePlans.watchtower(PLATFORM))
		Torch.post(parent, Vector3(1.3, PLATFORM, 1.3), 1.5)
		return
	Shapes.box(parent, Vector3(size.x, 0.12, size.z), Vector3(0, 0.06, 0), Color(0.47, 0.44, 0.41))
	for x: float in [-0.9, 0.9]:
		for z: float in [-0.9, 0.9]:
			Shapes.box(parent, Vector3(0.2, 0.7, 0.2), Vector3(x, 0.35, z), Color(0.45, 0.36, 0.26))
