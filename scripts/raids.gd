class_name Raids
extends Node3D
## Sends five raids of growing size. Before each one, smoke rises where the raiders are
## gathering, so looking around tells you where to put people. Later raids come from
## several sides at once. They can only gather on sides of home that the land leaves open.

signal announced(text: String)
signal won

enum Phase { CALM, GATHERING, FIGHT, OVER }

## Raiders in each raid, and how many sides they come from.
const RAIDS: Array[Vector2i] = [Vector2i(2, 1), Vector2i(3, 1), Vector2i(5, 1), Vector2i(8, 2), Vector2i(12, 2)]
const FIRST_CALM := 75.0
const CALM := 40.0
const GATHER := 22.0
const LOOKOUT_BONUS := 10.0        ## Extra warning if you hold high ground.

@export var world: World
@export var site: Site
@export var raider_scene: PackedScene

var enabled := true
var phase := Phase.CALM
var number := 1                    ## The current or upcoming raid, counting from 1.
var clock := FIRST_CALM
var camps: Array[Vector3] = []     ## Where this raid gathers.
var rng := RandomNumberGenerator.new()


func raiders_left() -> int:
	return get_tree().get_nodes_in_group(&"raiders").size()


## Camps your lookouts can point out. Without high ground you have to spot the smoke.
func marked_camps() -> Array[Vector3]:
	if phase == Phase.GATHERING and site.has_perk(WorldPlan.Biome.HIGHLANDS):
		return camps
	return []


func _physics_process(delta: float) -> void:
	if not enabled:
		return
	clock -= delta
	match phase:
		Phase.CALM:
			if clock <= 0.0:
				_gather()
		Phase.GATHERING:
			if clock <= 0.0:
				_attack()
		Phase.FIGHT:
			if raiders_left() == 0:
				_finish_raid()


func _gather() -> void:
	phase = Phase.GATHERING
	clock = GATHER + (LOOKOUT_BONUS if site.has_perk(WorldPlan.Biome.HIGHLANDS) else 0.0)
	camps = _pick_camps(RAIDS[number - 1].y)
	for camp in camps:
		var smoke := Smoke.new()
		smoke.position = camp
		add_child(smoke)
	announced.emit("Smoke!")


func _attack() -> void:
	phase = Phase.FIGHT
	for child in get_children():
		if child is Smoke:
			child.disperse()
	var count := RAIDS[number - 1].x
	for i in count:
		var camp := camps[i % camps.size()]
		@warning_ignore("integer_division")
		var angle := TAU * (i / camps.size()) / 5.0
		var raider: Raider = raider_scene.instantiate()
		raider.site = site
		raider.position = world.walkable_point(camp + Vector3(cos(angle), 0, sin(angle)) * 2.0)
		add_child(raider)


func _finish_raid() -> void:
	if number == RAIDS.size():
		phase = Phase.OVER
		won.emit()
		return
	number += 1
	phase = Phase.CALM
	clock = CALM


## Random open sides, as far apart from each other as the land allows.
func _pick_camps(count: int) -> Array[Vector3]:
	var free := world.plan.camps.duplicate()
	var result: Array[Vector3] = []
	while result.size() < count and not free.is_empty():
		var best: Vector3 = free[rng.randi_range(0, free.size() - 1)]
		if not result.is_empty():
			for camp: Vector3 in free:
				if _nearest_angle(camp, result) > _nearest_angle(best, result):
					best = camp
		result.append(best)
		free.erase(best)
	return result


func _nearest_angle(camp: Vector3, others: Array[Vector3]) -> float:
	var smallest := INF
	for other in others:
		smallest = minf(smallest, absf(Vector2(camp.x, camp.z).angle_to(Vector2(other.x, other.z))))
	return smallest
