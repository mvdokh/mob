class_name Armory
extends Station
## Turns a worker into a spearman, for good. Each spear costs supplies.

const SPEAR_COST := 10
const ARM_TIME := 2.5

var _progress_of: Dictionary[Worker, float] = {}  ## Only people whose spear is paid for.


func _status() -> String:
	return str(SPEAR_COST)


func is_waiting(worker: Worker) -> bool:
	return not _progress_of.has(worker)


func release(worker: Worker) -> void:
	super(worker)
	_progress_of.erase(worker)


func _work(here: Array[Worker], delta: float) -> void:
	for w in here:
		if not _progress_of.has(w):
			if site.spend(SPEAR_COST):
				_progress_of[w] = 0.0
			continue
		_progress_of[w] += delta / ARM_TIME
		if _progress_of[w] >= 1.0:
			w.arm()  # This also releases them.


func _spot(index: int) -> Vector3:
	var side := Vector3(-global_position.z, 0, global_position.x).normalized()
	return site.world.walkable_point(entry_point() + side * (index - 1) * 1.4)


func _model(parent: Node3D) -> void:
	Shapes.box(parent, Vector3(2.4, 0.15, 0.5), Vector3(0, 1.1, 0), Color(0.36, 0.27, 0.18))
	for x: float in [-1.1, 1.1]:
		Shapes.box(parent, Vector3(0.15, 1.2, 0.5), Vector3(x, 0.6, 0), Color(0.36, 0.27, 0.18))
	for i in 5:
		var x := (i - 2) * 0.42
		Shapes.cylinder(parent, 0.03, 0.03, 2.0, Vector3(x, 1.0, 0.15), Color(0.45, 0.34, 0.22))
		Shapes.cylinder(parent, 0.0, 0.09, 0.35, Vector3(x, 2.15, 0.15), Color(0.85, 0.87, 0.9))
