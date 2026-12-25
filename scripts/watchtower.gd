class_name Watchtower
extends Station
## One person up top shoots raiders in range and can't be reached.

const PLATFORM := 3.2


func _status() -> String:
	return ""


func _label_height() -> float:
	return 6.8 if built else 3.4  # Clears the number of whoever is up there.


func arrive(worker: Worker) -> void:
	if built:
		worker.perch(global_position + Vector3.UP * PLATFORM)


func _model(parent: Node3D) -> void:
	var wood := Color(0.45, 0.36, 0.26)
	if not built:
		Shapes.box(parent, Vector3(size.x, 0.12, size.z), Vector3(0, 0.06, 0), Color(0.47, 0.44, 0.41))
	for x: float in [-0.9, 0.9]:
		for z: float in [-0.9, 0.9]:
			var height := PLATFORM if built else 0.7
			Shapes.box(parent, Vector3(0.2, height, 0.2), Vector3(x, height / 2, z), wood)
	if built:
		Shapes.box(parent, Vector3(2.3, 0.15, 2.3), Vector3(0, PLATFORM - 0.08, 0), wood)
		for side: float in [-1.1, 1.1]:
			Shapes.box(parent, Vector3(2.3, 0.12, 0.08), Vector3(0, PLATFORM + 0.7, side), wood)
			Shapes.box(parent, Vector3(0.08, 0.12, 2.3), Vector3(side, PLATFORM + 0.7, 0), wood)
