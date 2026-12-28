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
	Kit.show(parent, VillagePlans.armory())
	Torch.post(parent, Vector3(2.2, 0, 0.2))
