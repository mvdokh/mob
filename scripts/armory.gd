class_name Armory
extends Station
## Turns a worker into a spearman, for good.

const ARM_TIME := 4.0

var _progress_of: Dictionary[Worker, float] = {}


func _status() -> String:
	return ""


func _act() -> Puppet.Act:
	return Puppet.Act.TEND


func release(worker: Worker) -> void:
	super(worker)
	_progress_of.erase(worker)


func _work(here: Array[Worker], delta: float) -> void:
	for w in here:
		_progress_of[w] = _progress_of.get(w, 0.0) + delta / ARM_TIME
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
	Torch.post(parent, Vector3(1.6, 0, 0))
